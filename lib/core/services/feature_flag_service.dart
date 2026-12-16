import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'wadiq_api_service.dart';

class FeatureFlagService extends ChangeNotifier {
  FeatureFlagService._();
  static final FeatureFlagService instance = FeatureFlagService._();

  final Map<String, bool> _flags = {
    'messaging': true,
    'posts': true,
    'reels': true,
    'publishing': true,
    'groups': true,
    'channels': true,
  };

  bool isEnabled(String key) => _flags[key] ?? true;

  String disabledMessage(String key) => 'هذه الميزة متوقفة مؤقتاً من قبل الإدارة.';

  Future<void> refresh() async {
    try {
      final res = await http
          .get(Uri.parse('${WadiqApiService.instance.baseUrl}/api/features'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['flags'] is Map) {
          final raw = Map<String, dynamic>.from(json['flags'] as Map);
          for (final entry in raw.entries) {
            _flags[entry.key] = entry.value != false;
          }
          notifyListeners();
        }
      }
    } catch (_) {}
  }
}
