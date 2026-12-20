import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_service.dart';
import 'chat_service.dart';
import 'wadiq_api_service.dart';

class StoryModel {
  final String id;
  final String authorUsername;
  final String authorName;
  final String? authorAvatar;
  final String text;
  final String? mediaUrl;
  final bool isHighlight;
  final String? highlightTitle;
  final DateTime createdAt;
  final DateTime expiresAt;

  StoryModel({
    required this.id,
    required this.authorUsername,
    required this.authorName,
    this.authorAvatar,
    required this.text,
    this.mediaUrl,
    this.isHighlight = false,
    this.highlightTitle,
    required this.createdAt,
    required this.expiresAt,
  });

  bool get isExpired => !isHighlight && DateTime.now().isAfter(expiresAt);

  Map<String, dynamic> toMap() => {
        'id': id,
        'authorUsername': authorUsername,
        'authorName': authorName,
        'authorAvatar': authorAvatar,
        'text': text,
        'mediaUrl': mediaUrl,
        'isHighlight': isHighlight,
        'highlightTitle': highlightTitle,
        'createdAt': createdAt.toIso8601String(),
        'expiresAt': expiresAt.toIso8601String(),
      };

  factory StoryModel.fromMap(Map<String, dynamic> map) => StoryModel(
        id: map['id']?.toString() ?? '',
        authorUsername: map['authorUsername']?.toString() ?? '',
        authorName: map['authorName']?.toString() ?? '',
        authorAvatar: map['authorAvatar']?.toString(),
        text: map['text']?.toString() ?? '',
        mediaUrl: map['mediaUrl']?.toString(),
        isHighlight: map['isHighlight'] == true,
        highlightTitle: map['highlightTitle']?.toString(),
        createdAt: DateTime.tryParse(map['createdAt']?.toString() ?? '') ?? DateTime.now(),
        expiresAt: DateTime.tryParse(map['expiresAt']?.toString() ?? '') ??
            DateTime.now().add(const Duration(hours: 24)),
      );
}

class StoryService extends ChangeNotifier {
  StoryService._();
  static final StoryService instance = StoryService._();

  static const String _prefsKey = 'wadiq_user_stories_v1';
  final List<StoryModel> _stories = [];
  bool _loaded = false;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _stories.clear();
        for (final item in decoded) {
          final s = StoryModel.fromMap(Map<String, dynamic>.from(item as Map));
          if (!s.isExpired) {
            _stories.add(s);
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode(_stories.map((s) => s.toMap()).toList()),
      );
    } catch (_) {}
  }

  List<StoryModel> getAllActiveStories() {
    return _stories.where((s) => !s.isExpired).toList();
  }

  List<StoryModel> getUserActiveStories(String username) {
    final clean = username.replaceAll('@', '').trim().toLowerCase();
    return _stories
        .where((s) => !s.isExpired && s.authorUsername.toLowerCase() == clean)
        .toList();
  }

  List<StoryModel> getUserHighlights(String username) {
    final clean = username.replaceAll('@', '').trim().toLowerCase();
    return _stories
        .where((s) => s.isHighlight && s.authorUsername.toLowerCase() == clean)
        .toList();
  }

  Future<StoryModel> addStory({
    required String text,
    Uint8List? imageBytes,
    bool isHighlight = false,
    String? highlightTitle,
  }) async {
    await ensureLoaded();
    final user = AuthService.instance.currentUser;
    String? uploadedUrl;

    if (imageBytes != null && imageBytes.isNotEmpty) {
      uploadedUrl = await WadiqApiService.instance.uploadImageBytes(
        imageBytes,
        fileName: 'story_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ownerUsername: user.username,
      );
      if ((uploadedUrl == null || uploadedUrl.isEmpty) && imageBytes.length <= 2 * 1024 * 1024) {
        uploadedUrl = 'data:image/jpeg;base64,${base64Encode(imageBytes)}';
      }
    }

    if (text.trim().isEmpty && (uploadedUrl == null || uploadedUrl.isEmpty)) {
      throw StateError('تعذر حفظ القصة لعدم توفر نص أو صورة صالحة');
    }

    final now = DateTime.now();
    final story = StoryModel(
      id: 'story_${now.millisecondsSinceEpoch}',
      authorUsername: user.username.replaceAll('@', '').trim().toLowerCase(),
      authorName: user.fullName,
      authorAvatar: user.avatarUrl,
      text: text.trim(),
      mediaUrl: uploadedUrl,
      isHighlight: isHighlight,
      highlightTitle: highlightTitle?.trim(),
      createdAt: now,
      expiresAt: now.add(const Duration(hours: 24)),
    );

    _stories.insert(0, story);
    await _save();
    notifyListeners();

    WadiqApiService.instance.logTelegramEvent(
      channelKey: isHighlight ? TelegramStorageChannels.profileStories : TelegramStorageChannels.stories24h,
      summary: isHighlight ? 'قصة مثبتة في البروفايل' : 'قصة جديدة (24 ساعة)',
      actor: user.username,
      payload: story.toMap(),
    );

    return story;
  }

  Future<void> deleteStory(String id) async {
    _stories.removeWhere((s) => s.id == id);
    await _save();
    notifyListeners();
  }
}
