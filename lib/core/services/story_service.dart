import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_service.dart';
import 'chat_service.dart';
import 'notification_service.dart';
import 'wadiq_api_service.dart';

enum StoryAudienceScope {
  everyone,
  followers,
  specific,
  exclude,
}

class StoryPrivacySetting {
  StoryAudienceScope scope;
  Set<String> specificUsers;
  Set<String> excludedUsers;

  StoryPrivacySetting({
    this.scope = StoryAudienceScope.followers,
    Set<String>? specificUsers,
    Set<String>? excludedUsers,
  })  : specificUsers = specificUsers ?? {},
        excludedUsers = excludedUsers ?? {};

  String get label {
    switch (scope) {
      case StoryAudienceScope.everyone:
        return 'الجميع';
      case StoryAudienceScope.followers:
        return 'المتابعين';
      case StoryAudienceScope.specific:
        return 'أشخاص محددين (${specificUsers.length})';
      case StoryAudienceScope.exclude:
        return 'استثناء أشخاص (${excludedUsers.length})';
    }
  }

  bool allowsUser(String viewerUsername, {required bool isFollower}) {
    final clean = viewerUsername.replaceAll('@', '').trim().toLowerCase();
    switch (scope) {
      case StoryAudienceScope.everyone:
        return true;
      case StoryAudienceScope.followers:
        return isFollower;
      case StoryAudienceScope.specific:
        return specificUsers.map((e) => e.toLowerCase()).contains(clean);
      case StoryAudienceScope.exclude:
        return isFollower && !excludedUsers.map((e) => e.toLowerCase()).contains(clean);
    }
  }

  Map<String, dynamic> toMap() => {
        'scope': scope.name,
        'specificUsers': specificUsers.toList(),
        'excludedUsers': excludedUsers.toList(),
      };

  factory StoryPrivacySetting.fromMap(Map<String, dynamic>? map,
      {StoryAudienceScope fallback = StoryAudienceScope.followers}) {
    if (map == null) return StoryPrivacySetting(scope: fallback);
    final scopeName = map['scope']?.toString() ?? fallback.name;
    final parsedScope = StoryAudienceScope.values.firstWhere(
      (s) => s.name == scopeName,
      orElse: () => fallback,
    );
    return StoryPrivacySetting(
      scope: parsedScope,
      specificUsers: Set<String>.from((map['specificUsers'] as List?)?.map((e) => e.toString()) ?? []),
      excludedUsers: Set<String>.from((map['excludedUsers'] as List?)?.map((e) => e.toString()) ?? []),
    );
  }
}

class StoryGlobalSettings {
  StoryPrivacySetting view;
  StoryPrivacySetting reply;
  StoryPrivacySetting comment;
  StoryPrivacySetting save;
  StoryPrivacySetting share;

  StoryGlobalSettings({
    StoryPrivacySetting? view,
    StoryPrivacySetting? reply,
    StoryPrivacySetting? comment,
    StoryPrivacySetting? save,
    StoryPrivacySetting? share,
  })  : view = view ?? StoryPrivacySetting(scope: StoryAudienceScope.followers),
        reply = reply ?? StoryPrivacySetting(scope: StoryAudienceScope.followers),
        comment = comment ?? StoryPrivacySetting(scope: StoryAudienceScope.followers),
        save = save ?? StoryPrivacySetting(scope: StoryAudienceScope.followers),
        share = share ?? StoryPrivacySetting(scope: StoryAudienceScope.followers);

  Map<String, dynamic> toMap() => {
        'view': view.toMap(),
        'reply': reply.toMap(),
        'comment': comment.toMap(),
        'save': save.toMap(),
        'share': share.toMap(),
      };

  factory StoryGlobalSettings.fromMap(Map<String, dynamic>? map) {
    if (map == null) return StoryGlobalSettings();
    return StoryGlobalSettings(
      view: StoryPrivacySetting.fromMap(map['view'] as Map<String, dynamic>?),
      reply: StoryPrivacySetting.fromMap(map['reply'] as Map<String, dynamic>?),
      comment: StoryPrivacySetting.fromMap(map['comment'] as Map<String, dynamic>?),
      save: StoryPrivacySetting.fromMap(map['save'] as Map<String, dynamic>?),
      share: StoryPrivacySetting.fromMap(map['share'] as Map<String, dynamic>?),
    );
  }
}

class StoryViewerRecord {
  final String username;
  final String name;
  final String? avatarUrl;
  final bool isFollower;
  bool hasLiked;
  final DateTime viewedAt;

  StoryViewerRecord({
    required this.username,
    required this.name,
    this.avatarUrl,
    this.isFollower = true,
    this.hasLiked = false,
    required this.viewedAt,
  });

  Map<String, dynamic> toMap() => {
        'username': username,
        'name': name,
        'avatarUrl': avatarUrl,
        'isFollower': isFollower,
        'hasLiked': hasLiked,
        'viewedAt': viewedAt.toIso8601String(),
      };

  factory StoryViewerRecord.fromMap(Map<String, dynamic> map) => StoryViewerRecord(
        username: map['username']?.toString() ?? '',
        name: map['name']?.toString() ?? '',
        avatarUrl: map['avatarUrl']?.toString(),
        isFollower: map['isFollower'] != false,
        hasLiked: map['hasLiked'] == true,
        viewedAt: DateTime.tryParse(map['viewedAt']?.toString() ?? '') ?? DateTime.now(),
      );
}

class UserStoryGroup {
  final String username;
  final String displayName;
  final String? avatarUrl;
  final List<StoryModel> stories;

  UserStoryGroup({
    required this.username,
    required this.displayName,
    this.avatarUrl,
    required this.stories,
  });
}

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

  List<String> mentions;
  bool commentsEnabled;
  List<StoryViewerRecord> viewers;
  List<Map<String, dynamic>> comments;
  int sharesCount;
  int forwardNavCount;
  int exitNavCount;
  int nextUserNavCount;
  int backNavCount;
  int followsFromStory;
  int profileVisitsFromStory;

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
    List<String>? mentions,
    this.commentsEnabled = true,
    List<StoryViewerRecord>? viewers,
    List<Map<String, dynamic>>? comments,
    this.sharesCount = 0,
    this.forwardNavCount = 0,
    this.exitNavCount = 0,
    this.nextUserNavCount = 0,
    this.backNavCount = 0,
    this.followsFromStory = 0,
    this.profileVisitsFromStory = 0,
  })  : mentions = mentions ?? [],
        viewers = viewers ?? [],
        comments = comments ?? [];

  bool get isExpired => !isHighlight && DateTime.now().isAfter(expiresAt);

  int get totalViews => viewers.length;
  int get totalReactions => viewers.where((v) => v.hasLiked).length + comments.length;
  int get likesCount => viewers.where((v) => v.hasLiked).length;
  int get followerViewersCount => viewers.where((v) => v.isFollower).length;
  int get nonFollowerViewersCount => viewers.where((v) => !v.isFollower).length;
  int get followerReactionsCount => viewers.where((v) => v.isFollower && v.hasLiked).length;
  int get nonFollowerReactionsCount => viewers.where((v) => !v.isFollower && v.hasLiked).length;
  int get totalNavigations => forwardNavCount + exitNavCount + nextUserNavCount + backNavCount;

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
        'mentions': mentions,
        'commentsEnabled': commentsEnabled,
        'viewers': viewers.map((v) => v.toMap()).toList(),
        'comments': comments,
        'sharesCount': sharesCount,
        'forwardNavCount': forwardNavCount,
        'exitNavCount': exitNavCount,
        'nextUserNavCount': nextUserNavCount,
        'backNavCount': backNavCount,
        'followsFromStory': followsFromStory,
        'profileVisitsFromStory': profileVisitsFromStory,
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
        mentions: (map['mentions'] as List?)?.map((e) => e.toString()).toList() ?? [],
        commentsEnabled: map['commentsEnabled'] != false,
        viewers: (map['viewers'] as List?)
                ?.whereType<Map>()
                .map((m) => StoryViewerRecord.fromMap(Map<String, dynamic>.from(m)))
                .toList() ??
            [],
        comments: (map['comments'] as List?)
                ?.whereType<Map>()
                .map((m) => Map<String, dynamic>.from(m))
                .toList() ??
            [],
        sharesCount: (map['sharesCount'] as num?)?.toInt() ?? 0,
        forwardNavCount: (map['forwardNavCount'] as num?)?.toInt() ?? 0,
        exitNavCount: (map['exitNavCount'] as num?)?.toInt() ?? 0,
        nextUserNavCount: (map['nextUserNavCount'] as num?)?.toInt() ?? 0,
        backNavCount: (map['backNavCount'] as num?)?.toInt() ?? 0,
        followsFromStory: (map['followsFromStory'] as num?)?.toInt() ?? 0,
        profileVisitsFromStory: (map['profileVisitsFromStory'] as num?)?.toInt() ?? 0,
      );
}

class StoryService extends ChangeNotifier {
  StoryService._();
  static final StoryService instance = StoryService._();

  static const String _prefsKey = 'wadiq_user_stories_v2';
  static const String _legacyPrefsKey = 'wadiq_user_stories_v1';
  static const String _settingsKey = 'wadiq_story_settings_v1';
  static const String _savedStoriesKey = 'wadiq_saved_story_ids_v1';

  final List<StoryModel> _stories = [];
  final Set<String> _savedStoryIds = {};
  StoryGlobalSettings settings = StoryGlobalSettings();
  bool _loaded = false;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey) ?? prefs.getString(_legacyPrefsKey);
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

      final settingsRaw = prefs.getString(_settingsKey);
      if (settingsRaw != null && settingsRaw.isNotEmpty) {
        settings = StoryGlobalSettings.fromMap(
          Map<String, dynamic>.from(jsonDecode(settingsRaw) as Map),
        );
      }

      final savedIds = prefs.getStringList(_savedStoriesKey);
      if (savedIds != null) {
        _savedStoryIds
          ..clear()
          ..addAll(savedIds);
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

  Future<void> saveSettings(StoryGlobalSettings newSettings) async {
    settings = newSettings;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_settingsKey, jsonEncode(settings.toMap()));
    } catch (_) {}
  }

  bool isStorySaved(String id) => _savedStoryIds.contains(id);

  List<StoryModel> getSavedStories() {
    return _stories.where((s) => _savedStoryIds.contains(s.id)).toList();
  }

  Future<void> toggleSaveStory(StoryModel story) async {
    if (_savedStoryIds.contains(story.id)) {
      _savedStoryIds.remove(story.id);
    } else {
      _savedStoryIds.add(story.id);
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_savedStoriesKey, _savedStoryIds.toList());
    } catch (_) {}

    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.savedItems,
      summary: _savedStoryIds.contains(story.id) ? 'حفظ قصة' : 'إزالة قصة من المحفوظات',
      actor: AuthService.instance.currentUser.username,
      payload: {'type': 'story', 'storyId': story.id, 'saved': _savedStoryIds.contains(story.id)},
    );
  }

  List<StoryModel> getAllActiveStories() {
    return _stories.where((s) => !s.isExpired).toList();
  }

  /// Returns grouped stories (ONE circle per user) strictly visible ONLY to followers
  /// (and the owner themselves), respecting global view privacy settings.
  List<UserStoryGroup> getVisibleStoryGroups(Set<String> followedUsernames) {
    final myUsername = AuthService.instance.currentUser.username.replaceAll('@', '').trim().toLowerCase();
    final followedLower = followedUsernames.map((e) => e.replaceAll('@', '').trim().toLowerCase()).toSet();

    final Map<String, List<StoryModel>> grouped = {};
    for (final s in _stories) {
      if (s.isExpired) continue;
      final author = s.authorUsername.replaceAll('@', '').trim().toLowerCase();
      final isOwner = author == myUsername;
      final isFollowingAuthor = followedLower.contains(author);

      // 1.1: Story does NOT appear to anyone unless they follow the author (or own it)
      if (!isOwner && !isFollowingAuthor) continue;

      if (!isOwner && !settings.view.allowsUser(myUsername, isFollower: isFollowingAuthor)) {
        continue;
      }

      grouped.putIfAbsent(author, () => []).add(s);
    }

    final groups = <UserStoryGroup>[];
    grouped.forEach((author, list) {
      list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      final latest = list.last;
      groups.add(
        UserStoryGroup(
          username: latest.authorUsername,
          displayName: latest.authorName,
          avatarUrl: latest.authorAvatar,
          stories: list,
        ),
      );
    });
    return groups;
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
    List<String> mentions = const [],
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
      if ((uploadedUrl == null || uploadedUrl.isEmpty) && imageBytes.length <= 5 * 1024 * 1024) {
        uploadedUrl = 'data:image/jpeg;base64,${base64Encode(imageBytes)}';
      }
    }

    if (text.trim().isEmpty && (uploadedUrl == null || uploadedUrl.isEmpty)) {
      throw StateError('تعذر حفظ القصة لعدم توفر نص أو صورة صالحة');
    }

    final cleanMentions = mentions
        .map((m) => m.replaceAll('@', '').trim().toLowerCase())
        .where((m) => m.isNotEmpty)
        .toSet()
        .toList();

    final now = DateTime.now();
    final story = StoryModel(
      id: 'story_${now.millisecondsSinceEpoch}',
      authorUsername: user.username.replaceAll('@', '').trim().toLowerCase(),
      authorName: user.fullName,
      authorAvatar: user.avatarUrl,
      text: text.trim(),
      mediaUrl: uploadedUrl,
      mentions: cleanMentions,
      isHighlight: isHighlight,
      highlightTitle: highlightTitle?.trim(),
      createdAt: now,
      expiresAt: now.add(const Duration(hours: 24)),
    );

    _stories.insert(0, story);
    await _save();
    notifyListeners();

    for (final m in cleanMentions) {
      NotificationService.instance.sendNotificationToUser(
        targetUsername: m,
        type: 'story_mention',
        title: 'تم ذكرك في قصة',
        body: 'ذكرك @${user.username} في قصته على ودق.',
        targetType: 'story',
        targetId: story.id,
      );
    }

    WadiqApiService.instance.logTelegramEvent(
      channelKey: isHighlight ? TelegramStorageChannels.profileStories : TelegramStorageChannels.stories24h,
      summary: isHighlight ? 'قصة مثبتة في البروفايل' : 'قصة جديدة (24 ساعة)',
      actor: user.username,
      payload: story.toMap(),
    );

    return story;
  }

  Future<void> recordView(StoryModel story, {required bool isFollower}) async {
    final user = AuthService.instance.currentUser;
    final clean = user.username.replaceAll('@', '').trim().toLowerCase();
    if (clean == story.authorUsername.toLowerCase()) return;
    final exists = story.viewers.any((v) => v.username.toLowerCase() == clean);
    if (!exists) {
      story.viewers.insert(
        0,
        StoryViewerRecord(
          username: clean,
          name: user.fullName,
          avatarUrl: user.avatarUrl,
          isFollower: isFollower,
          viewedAt: DateTime.now(),
        ),
      );
      await _save();
      notifyListeners();
    }
  }

  Future<bool> toggleLikeStory(StoryModel story, {required bool isFollower}) async {
    final user = AuthService.instance.currentUser;
    final clean = user.username.replaceAll('@', '').trim().toLowerCase();
    final idx = story.viewers.indexWhere((v) => v.username.toLowerCase() == clean);
    bool nowLiked = true;
    if (idx != -1) {
      story.viewers[idx].hasLiked = !story.viewers[idx].hasLiked;
      nowLiked = story.viewers[idx].hasLiked;
    } else {
      story.viewers.insert(
        0,
        StoryViewerRecord(
          username: clean,
          name: user.fullName,
          avatarUrl: user.avatarUrl,
          isFollower: isFollower,
          hasLiked: true,
          viewedAt: DateTime.now(),
        ),
      );
    }
    await _save();
    notifyListeners();
    return nowLiked;
  }

  bool isLikedByCurrentUser(StoryModel story) {
    final clean = AuthService.instance.currentUser.username.replaceAll('@', '').trim().toLowerCase();
    return story.viewers.any((v) => v.username.toLowerCase() == clean && v.hasLiked);
  }

  Future<void> addComment(StoryModel story, String text) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty || !story.commentsEnabled) return;
    final user = AuthService.instance.currentUser;
    story.comments.add({
      'id': 'sc_${DateTime.now().millisecondsSinceEpoch}',
      'username': user.username,
      'name': user.fullName,
      'avatarUrl': user.avatarUrl,
      'text': cleanText,
      'createdAt': DateTime.now().toIso8601String(),
    });
    await _save();
    notifyListeners();
  }

  Future<void> updateMentions(StoryModel story, Set<String> mentionedUsernames) async {
    story.mentions = mentionedUsernames
        .map((e) => e.replaceAll('@', '').trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    await _save();
    notifyListeners();

    final actor = AuthService.instance.currentUser.username;
    for (final m in story.mentions) {
      NotificationService.instance.sendNotificationToUser(
        targetUsername: m,
        type: 'story_mention',
        title: 'تم ذكرك في قصة',
        body: 'ذكرك @$actor في قصته.',
        targetType: 'story',
        targetId: story.id,
      );
    }
  }

  Future<void> toggleCommentsEnabled(StoryModel story) async {
    story.commentsEnabled = !story.commentsEnabled;
    await _save();
    notifyListeners();
  }

  Future<void> recordShare(StoryModel story) async {
    story.sharesCount += 1;
    await _save();
    notifyListeners();
  }

  Future<void> recordNavigation(StoryModel story, String kind) async {
    switch (kind) {
      case 'forward':
        story.forwardNavCount += 1;
        break;
      case 'exit':
        story.exitNavCount += 1;
        break;
      case 'next_user':
        story.nextUserNavCount += 1;
        break;
      case 'back':
        story.backNavCount += 1;
        break;
    }
    await _save();
  }

  Future<void> recordFollowFromStory(StoryModel story) async {
    story.followsFromStory += 1;
    await _save();
  }

  Future<void> recordProfileVisitFromStory(StoryModel story) async {
    story.profileVisitsFromStory += 1;
    await _save();
  }

  Future<void> deleteStory(String id) async {
    _stories.removeWhere((s) => s.id == id);
    _savedStoryIds.remove(id);
    await _save();
    notifyListeners();
  }
}
