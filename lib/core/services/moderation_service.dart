import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_service.dart';
import 'supabase_config.dart';
import 'wadiq_api_service.dart';
import 'chat_service.dart';

class ModerationService {
  ModerationService._();
  static final ModerationService instance = ModerationService._();

  static const String _localReportsKey = 'wadiq_moderation_reports_v1';

  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String reason,
    required String assignedTeam,
  }) async {
    const allowedTypes = {
      'post',
      'reel',
      'story',
      'message',
      'user',
      'conversation',
      'channel',
    };
    if (!allowedTypes.contains(targetType)) {
      throw ArgumentError('نوع المحتوى المُبلّغ عنه غير صالح.');
    }
    final cleanId = targetId.trim();
    if (cleanId.isEmpty) {
      throw ArgumentError('معرّف المحتوى غير صالح.');
    }

    final currentUser = AuthService.instance.currentUser;
    final reporterName = currentUser.username.isNotEmpty ? currentUser.username : 'guest';

    // 1. Send to backend /api/reports
    final apiOk = await WadiqApiService.instance.submitReport(
      targetType: targetType,
      targetId: cleanId,
      reason: reason,
      assignedTeam: assignedTeam,
      reporter: reporterName,
    );

    // 2. Also insert into Supabase moderation_reports when authenticated & UUID
    final client = SupabaseConfig.client;
    final supaUser = client?.auth.currentUser;
    final uuidPattern = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    );
    bool supaOk = false;
    if (client != null && supaUser != null && uuidPattern.hasMatch(cleanId)) {
      try {
        await client.from('moderation_reports').insert({
          'reported_by': supaUser.id,
          'target_type': targetType,
          'target_id': cleanId,
          'reason': reason,
          'team_assigned': assignedTeam,
        });
        supaOk = true;
      } catch (error) {
        debugPrint('Supabase moderation_reports insert skipped: $error');
      }
    }

    // 3. Persist locally as guaranteed audit record
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getString(_localReportsKey);
      final list = existing != null && existing.isNotEmpty
          ? List<dynamic>.from(jsonDecode(existing) as List)
          : <dynamic>[];
      list.insert(0, {
        'targetType': targetType,
        'targetId': cleanId,
        'reason': reason,
        'assignedTeam': assignedTeam,
        'reporter': reporterName,
        'createdAt': DateTime.now().toIso8601String(),
      });
      await prefs.setString(_localReportsKey, jsonEncode(list.take(100).toList()));
    } catch (_) {}

    // 4. Archive into Telegram moderation channel
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.moderationReports,
      summary: 'بلاغ جديد ($targetType)',
      actor: reporterName,
      payload: {
        'targetType': targetType,
        'targetId': cleanId,
        'reason': reason,
        'team': assignedTeam,
        'apiOk': apiOk,
        'supaOk': supaOk,
      },
    );
  }
}
