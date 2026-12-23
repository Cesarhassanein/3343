import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'supabase_config.dart';
import 'auth_service.dart';
import 'notification_service.dart';
import 'wadiq_api_service.dart';
import 'chat_service.dart';

class PostModel {
  final String id;
  final String authorName;
  final String authorUsername;
  final String authorRole;
  String? authorAvatar;
  final String content;
  final List<String> mediaUrls;
  final String? pollQuestion;
  final List<String> pollOptions;
  final Map<int, int> pollVotes;
  int? userVotedOption;
  int likesCount;
  int commentsCount;
  int repostsCount;
  int bookmarksCount;
  bool isLiked;
  bool isBookmarked;
  bool isReposted;
  bool isFollowedPost;
  String? userReaction; // 'like', 'love', 'insightful', 'clap', 'laugh', 'sad'
  final List<Map<String, dynamic>> commentsList;
  final bool hasAiLabel;
  final DateTime createdAt;
  final DateTime expiresAt;

  PostModel({
    required this.id,
    required this.authorName,
    required this.authorUsername,
    this.authorRole = 'طالب',
    this.authorAvatar,
    required this.content,
    this.mediaUrls = const [],
    this.pollQuestion,
    this.pollOptions = const [],
    Map<int, int>? pollVotes,
    this.userVotedOption,
    this.likesCount = 0,
    this.commentsCount = 0,
    this.repostsCount = 0,
    this.bookmarksCount = 0,
    this.isLiked = false,
    this.isBookmarked = false,
    this.isReposted = false,
    this.isFollowedPost = false,
    this.userReaction,
    List<Map<String, dynamic>>? commentsList,
    this.hasAiLabel = false,
    required this.createdAt,
    required this.expiresAt,
  })  : pollVotes = pollVotes ?? {},
        commentsList = commentsList ?? [];

  String get reactionEmoji {
    switch (userReaction) {
      case 'love':
        return '❤️';
      case 'insightful':
        return '💡';
      case 'clap':
        return '👏';
      case 'laugh':
        return '😂';
      case 'sad':
        return '😢';
      case 'like':
      default:
        return '👍';
    }
  }

  String get reactionLabel {
    switch (userReaction) {
      case 'love':
        return 'حب';
      case 'insightful':
        return 'مفيد';
      case 'clap':
        return 'تصفيق';
      case 'laugh':
        return 'مضحك';
      case 'sad':
        return 'حزين';
      case 'like':
      default:
        return 'إعجاب';
    }
  }

  int get totalPollVotes => pollVotes.values.fold(0, (sum, count) => sum + count);

  int getVotesForOption(int index) => pollVotes[index] ?? 0;

  double getPercentageForOption(int index) {
    final total = totalPollVotes;
    if (total == 0) return 0.0;
    return (getVotesForOption(index) / total);
  }

  Duration get remainingTime => expiresAt.difference(DateTime.now());
  int get daysLeft => remainingTime.inDays > 0 ? remainingTime.inDays : (isExpired ? 0 : 1);
  int get daysRemaining => daysLeft;
  bool get canRenew => remainingTime.inHours <= 24 && !isExpired;
  bool get isExpired => DateTime.now().isAfter(expiresAt);

  Map<String, dynamic> toMap() => {
    'id': id,
    'author_name': authorName,
    'author_username': authorUsername,
    'author_avatar': authorAvatar,
    'content': content,
    'media_urls': mediaUrls,
    'poll_question': pollQuestion,
    'poll_options': pollOptions,
    'likes_count': likesCount,
    'comments_count': commentsCount,
    'reposts_count': repostsCount,
    'bookmarks_count': bookmarksCount,
    'user_reaction': userReaction,
    'has_ai_label': hasAiLabel,
    'created_at': createdAt.toIso8601String(),
    'expires_at': expiresAt.toIso8601String(),
  };

  factory PostModel.fromMap(Map<String, dynamic> map) {
    final mediaList = (map['media_urls'] as List<dynamic>? ?? []).map((e) => e.toString()).toList();
    final pollList = (map['poll_options'] as List<dynamic>? ?? []).map((e) => e.toString()).toList();
    final created = DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now();
    final expires = DateTime.tryParse(map['expires_at']?.toString() ?? '') ?? created.add(const Duration(days: 10));

    Map<int, int> votes = {};
    if (map['poll_votes'] is Map) {
      (map['poll_votes'] as Map).forEach((k, v) {
        final keyInt = int.tryParse(k.toString());
        final valInt = int.tryParse(v.toString());
        if (keyInt != null && valInt != null) votes[keyInt] = valInt;
      });
    }

    return PostModel(
      id: map['id']?.toString() ?? '',
      authorName: map['author_name']?.toString() ?? 'مستخدم ودق',
      authorUsername: map['author_username']?.toString() ?? 'user',
      authorRole: map['author_role']?.toString() ?? 'طالب',
      authorAvatar: map['author_avatar']?.toString() ?? map['avatar_url']?.toString(),
      content: map['content']?.toString() ?? '',
      mediaUrls: mediaList,
      pollQuestion: map['poll_question']?.toString(),
      pollOptions: pollList,
      pollVotes: votes,
      likesCount: (map['likes_count'] as num?)?.toInt() ?? 0,
      commentsCount: (map['comments_count'] as num?)?.toInt() ?? 0,
      repostsCount: (map['reposts_count'] as num?)?.toInt() ?? 0,
      bookmarksCount: (map['bookmarks_count'] as num?)?.toInt() ?? 0,
      userReaction: map['user_reaction']?.toString(),
      hasAiLabel: map['has_ai_label'] == true || map['has_ai_label']?.toString() == 'true',
      createdAt: created,
      expiresAt: expires,
    );
  }
}

class PostService {
  PostService._();
  static final PostService instance = PostService._();

  static const String _localPostsKey = 'wadiq_local_posts_v1';
  static const String _cachedFeedKey = 'wadiq_cached_feed_v1';
  final ValueNotifier<int> postsVersion = ValueNotifier<int>(0);
  final List<PostModel> _localPosts = [];
  final List<PostModel> _cachedFeedPosts = [];
  List<PostModel> get cachedFeedPosts => List.unmodifiable(_cachedFeedPosts);
  final Set<String> _likedPostIds = {};
  final Set<String> _bookmarkedPostIds = {};
  final Set<String> _repostedPostIds = {};
  final Set<String> _followedPostIds = {};
  final Set<String> _followedUsernames = {};
  final Set<String> _hiddenPostIds = {};
  final Set<String> _interestedPostIds = {};
  final Set<String> _blockedUsernames = {};
  final Set<String> _seenPostIds = {};

  final Map<String, int> _postLikesCountOverrides = {};
  final Map<String, int> _postRepostsCountOverrides = {};
  final Map<String, int> _postBookmarksCountOverrides = {};
  final Map<String, String> _postUserReactions = {};

  bool _preferencesLoaded = false;

  Set<String> get followedUsernames => Set.unmodifiable(_followedUsernames);
  Set<String> get seenPostIds => Set.unmodifiable(_seenPostIds);
  Set<String> get hiddenPostIds => Set.unmodifiable(_hiddenPostIds);
  Set<String> get blockedUsernames => Set.unmodifiable(_blockedUsernames);

  Future<void> _loadPreferences() async {
    if (_preferencesLoaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final localRaw = prefs.getString(_localPostsKey);
      if (localRaw != null && localRaw.isNotEmpty) {
        final decoded = jsonDecode(localRaw) as List<dynamic>;
        _localPosts.clear();
        for (final item in decoded) {
          if (item is Map) {
            _localPosts.add(PostModel.fromMap(Map<String, dynamic>.from(item)));
          }
        }
      }
      final liked = prefs.getStringList('wadiq_liked_posts');
      if (liked != null) _likedPostIds.addAll(liked);

      final bookmarked = prefs.getStringList('wadiq_bookmarked_posts');
      if (bookmarked != null) _bookmarkedPostIds.addAll(bookmarked);

      final reposted = prefs.getStringList('wadiq_reposted_posts');
      if (reposted != null) _repostedPostIds.addAll(reposted);

      final followed = prefs.getStringList('wadiq_followed_posts');
      if (followed != null) _followedPostIds.addAll(followed);

      final users = prefs.getStringList('wadiq_followed_users');
      if (users != null) _followedUsernames.addAll(users);

      final hidden = prefs.getStringList('wadiq_hidden_posts');
      if (hidden != null) _hiddenPostIds.addAll(hidden);

      final interested = prefs.getStringList('wadiq_interested_posts');
      if (interested != null) _interestedPostIds.addAll(interested);

      final blocked = prefs.getStringList('wadiq_blocked_users');
      if (blocked != null) _blockedUsernames.addAll(blocked);

      // Overrides
      final likesJson = prefs.getString('wadiq_post_likes_counts');
      if (likesJson != null) {
        final decoded = jsonDecode(likesJson) as Map<String, dynamic>;
        decoded.forEach((k, v) => _postLikesCountOverrides[k] = (v as num).toInt());
      }

      final repostsJson = prefs.getString('wadiq_post_reposts_counts');
      if (repostsJson != null) {
        final decoded = jsonDecode(repostsJson) as Map<String, dynamic>;
        decoded.forEach((k, v) => _postRepostsCountOverrides[k] = (v as num).toInt());
      }

      final bookmarksJson = prefs.getString('wadiq_post_bookmarks_counts');
      if (bookmarksJson != null) {
        final decoded = jsonDecode(bookmarksJson) as Map<String, dynamic>;
        decoded.forEach((k, v) => _postBookmarksCountOverrides[k] = (v as num).toInt());
      }

      final cachedRaw = prefs.getString(_cachedFeedKey);
      if (cachedRaw != null && cachedRaw.isNotEmpty) {
        final decoded = jsonDecode(cachedRaw) as List<dynamic>;
        _cachedFeedPosts
          ..clear()
          ..addAll(decoded.whereType<Map>().map((m) => PostModel.fromMap(Map<String, dynamic>.from(m))));
      }

      final reactionsJson = prefs.getString('wadiq_post_reactions');
      if (reactionsJson != null) {
        final decoded = jsonDecode(reactionsJson) as Map<String, dynamic>;
        decoded.forEach((k, v) => _postUserReactions[k] = v.toString());
      }

      _preferencesLoaded = true;
    } catch (_) {}
  }

  Future<void> _saveLikedPosts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('wadiq_liked_posts', _likedPostIds.toList());
      await prefs.setString('wadiq_post_likes_counts', jsonEncode(_postLikesCountOverrides));
      await prefs.setString('wadiq_post_reactions', jsonEncode(_postUserReactions));
    } catch (_) {}
  }

  Future<void> _saveBookmarkedPosts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('wadiq_bookmarked_posts', _bookmarkedPostIds.toList());
    } catch (_) {}
  }

  Future<void> _saveRepostedPosts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('wadiq_reposted_posts', _repostedPostIds.toList());
      await prefs.setString('wadiq_post_reposts_counts', jsonEncode(_postRepostsCountOverrides));
    } catch (_) {}
  }

  Future<void> _saveFollowedUsers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('wadiq_followed_users', _followedUsernames.toList());
    } catch (_) {}
  }

  Future<void> _saveHiddenPosts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('wadiq_hidden_posts', _hiddenPostIds.toList());
    } catch (_) {}
  }

  Future<void> _saveInterestedPosts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('wadiq_interested_posts', _interestedPostIds.toList());
    } catch (_) {}
  }

  Future<void> _saveBlockedUsers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('wadiq_blocked_users', _blockedUsernames.toList());
    } catch (_) {}
  }

  void markPostAsSeen(String postId) {
    _seenPostIds.add(postId);
  }

  void markNotInterested(String postId) {
    _hiddenPostIds.add(postId);
    _saveHiddenPosts();
    WadiqApiService.instance.sendRecommendationSignal(
      userId: AuthService.instance.currentUser.username,
      type: 'not_interested',
      itemId: postId,
    );
  }

  void markInterested(String postId) {
    _interestedPostIds.add(postId);
    _saveInterestedPosts();
  }

  void blockUser(String username) {
    final clean = username.replaceAll('@', '').trim().toLowerCase();
    _blockedUsernames.add(clean);
    _saveBlockedUsers();
  }

  bool isUserBlocked(String username) {
    final clean = username.replaceAll('@', '').trim().toLowerCase();
    return _blockedUsernames.contains(clean);
  }

  bool isPostHidden(String postId) {
    return _hiddenPostIds.contains(postId);
  }

  List<PostModel> applySeenFilter(List<PostModel> posts) {
    final nonBlocked = posts.where((p) => !_blockedUsernames.contains(p.authorUsername.toLowerCase()) && !_hiddenPostIds.contains(p.id)).toList();
    if (nonBlocked.length <= 5) return nonBlocked;
    final unseen = nonBlocked.where((p) => !_seenPostIds.contains(p.id)).toList();
    if (unseen.length < 3) return nonBlocked;
    return unseen;
  }

  bool isUserFollowed(String username) => _followedUsernames.contains(username.replaceAll('@', '').trim().toLowerCase());

  void toggleFollowUser(String username) {
    final clean = username.replaceAll('@', '').trim().toLowerCase();
    if (_followedUsernames.contains(clean)) {
      _followedUsernames.remove(clean);
    } else {
      _followedUsernames.add(clean);
      NotificationService.instance.sendNotificationToUser(
        targetUsername: clean,
        type: 'follow',
        title: 'متابعة جديدة',
        body: 'بدأ @${AuthService.instance.currentUser.username} بمتابعتك.',
        targetType: 'user',
        targetId: clean,
      );
    }
    _saveFollowedUsers();
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.follows,
      summary: _followedUsernames.contains(clean) ? 'متابعة @$clean' : 'إلغاء متابعة @$clean',
      actor: AuthService.instance.currentUser.username,
      payload: {'target': clean, 'following': _followedUsernames.contains(clean)},
    );
  }

  Future<List<PostModel>> getCachedPostsInstant() async {
    await _loadPreferences();
    if (_cachedFeedPosts.isNotEmpty) {
      return _cachedFeedPosts
          .where((p) => !_blockedUsernames.contains(p.authorUsername.toLowerCase()) && !_hiddenPostIds.contains(p.id))
          .toList();
    }
    return List<PostModel>.from(_localPosts);
  }

  Future<List<PostModel>> fetchPosts() async {
    await _loadPreferences();

    List<PostModel> serverPosts = [];
    try {
      final srvList = await WadiqApiService.instance.fetchPostsFromServer();
      if (srvList.isNotEmpty) {
        serverPosts = srvList.map((m) => PostModel.fromMap(m)).toList();
      }
    } catch (_) {}

    final client = SupabaseConfig.client;
    if (serverPosts.isEmpty && client != null) {
      try {
        final res = await client
            .from('posts')
            .select('*')
            .order('created_at', ascending: false);

        serverPosts = (res as List<dynamic>)
            .map((item) => PostModel.fromMap(item as Map<String, dynamic>))
            .toList();
      } catch (e) {
        debugPrint('Error fetching posts from Supabase: $e');
      }
    }

    if (serverPosts.isNotEmpty) {
      try {
        final Map<String, PostModel> merged = {};
        for (var p in _localPosts) {
          merged[p.id] = p;
        }
        for (var p in serverPosts) {
          merged[p.id] = p;
        }
        final combined = merged.values.toList();
        combined.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        final me = AuthService.instance.currentUser;
        for (var p in combined) {
          if ((p.authorAvatar == null || p.authorAvatar!.isEmpty) &&
              p.authorUsername.toLowerCase() == me.username.toLowerCase() &&
              me.avatarUrl != null &&
              me.avatarUrl!.isNotEmpty) {
            p.authorAvatar = me.avatarUrl;
          }
          p.isLiked = _likedPostIds.contains(p.id);
          p.isBookmarked = _bookmarkedPostIds.contains(p.id);
          p.isFollowedPost = _followedPostIds.contains(p.id);
          p.isReposted = _repostedPostIds.contains(p.id);

          // Apply authoritative local overrides for like/repost counters
          if (_postLikesCountOverrides.containsKey(p.id)) {
            p.likesCount = _postLikesCountOverrides[p.id]!;
          } else if (p.isLiked && p.likesCount == 0) {
            p.likesCount = 1;
          }

          if (_postRepostsCountOverrides.containsKey(p.id)) {
            p.repostsCount = _postRepostsCountOverrides[p.id]!;
          } else if (p.isReposted && p.repostsCount == 0) {
              p.repostsCount = 1;
            }

            if (_postBookmarksCountOverrides.containsKey(p.id)) {
              p.bookmarksCount = _postBookmarksCountOverrides[p.id]!;
            } else if (p.isBookmarked && p.bookmarksCount == 0) {
              p.bookmarksCount = 1;
            }

            if (_postUserReactions.containsKey(p.id)) {
              p.userReaction = _postUserReactions[p.id];
            } else if (p.isLiked) {
              p.userReaction = 'like';
            }

            if (p.authorAvatar == null || p.authorAvatar!.isEmpty) {
              final myUser = AuthService.instance.currentUser;
              if (p.authorUsername.toLowerCase() == myUser.username.toLowerCase()) {
                p.authorAvatar = myUser.avatarUrl;
              }
            }

            // Asynchronously load persisted comments from backend
            WadiqApiService.instance.getPostComments(p.id).then((loadedComments) {
              if (loadedComments.isNotEmpty) {
                p.commentsList.clear();
                p.commentsList.addAll(loadedComments);
                p.commentsCount = loadedComments.length;
              }
            });
          }

          // Batch fetch avatars from profiles for posts missing authorAvatar
          final missingAuthors = combined
              .where((p) => (p.authorAvatar == null || p.authorAvatar!.isEmpty) && p.authorUsername.isNotEmpty)
              .map((p) => p.authorUsername.toLowerCase())
              .toSet()
              .toList();

          if (missingAuthors.isNotEmpty && client != null) {
            try {
              final profilesRes = await client
                  .from('profiles')
                  .select('username, avatar_url')
                  .filter('username', 'in', missingAuthors);

              final Map<String, String> authorAvatarMap = {};
              for (final prof in (profilesRes as List<dynamic>)) {
                final un = prof['username']?.toString().toLowerCase() ?? '';
                final av = prof['avatar_url']?.toString() ?? '';
                if (un.isNotEmpty && av.isNotEmpty) {
                  authorAvatarMap[un] = av;
                }
              }

              for (final post in combined) {
                if (post.authorAvatar == null || post.authorAvatar!.isEmpty) {
                  final un = post.authorUsername.toLowerCase();
                  if (authorAvatarMap.containsKey(un)) {
                    post.authorAvatar = authorAvatarMap[un];
                  }
                }
              }
            } catch (_) {}
          }

          // Filter out blocked users and hidden posts
          final visible = combined.where((p) => !_blockedUsernames.contains(p.authorUsername.toLowerCase()) && !_hiddenPostIds.contains(p.id)).toList();

          // Personalize order using Wadiq Recommendation Engine
          try {
            final rankedIds = await WadiqApiService.instance.fetchRecommendedPostIds(me.username);
            if (rankedIds.isNotEmpty) {
              final rankIndex = <String, int>{};
              for (int i = 0; i < rankedIds.length; i++) {
                rankIndex[rankedIds[i]] = i;
              }
              visible.sort((a, b) {
                final ia = rankIndex[a.id];
                final ib = rankIndex[b.id];
                if (ia != null && ib != null) return ia.compareTo(ib);
                if (ia != null) return -1;
                if (ib != null) return 1;
                return b.createdAt.compareTo(a.createdAt);
              });
            }
          } catch (_) {}

          _cachedFeedPosts
            ..clear()
            ..addAll(visible.take(30));
          SharedPreferences.getInstance().then((prefs) {
            prefs.setString(_cachedFeedKey, jsonEncode(_cachedFeedPosts.take(25).map((e) => e.toMap()).toList()));
          }).catchError((_) {});
          return visible;
      } catch (e) {
        debugPrint('Error fetching posts from Supabase: $e');
      }
    }

    final local = List<PostModel>.from(_localPosts);
    for (var p in local) {
      p.isLiked = _likedPostIds.contains(p.id);
      p.isBookmarked = _bookmarkedPostIds.contains(p.id);
      p.isFollowedPost = _followedPostIds.contains(p.id);
      p.isReposted = _repostedPostIds.contains(p.id);

      if (_postLikesCountOverrides.containsKey(p.id)) {
        p.likesCount = _postLikesCountOverrides[p.id]!;
      } else if (p.isLiked && p.likesCount == 0) {
        p.likesCount = 1;
      }

      if (_postRepostsCountOverrides.containsKey(p.id)) {
        p.repostsCount = _postRepostsCountOverrides[p.id]!;
      }

      if (_postBookmarksCountOverrides.containsKey(p.id)) {
        p.bookmarksCount = _postBookmarksCountOverrides[p.id]!;
      } else if (p.isBookmarked && p.bookmarksCount == 0) {
        p.bookmarksCount = 1;
      } else if (p.isReposted && p.repostsCount == 0) {
        p.repostsCount = 1;
      }

      if (_postUserReactions.containsKey(p.id)) {
        p.userReaction = _postUserReactions[p.id];
      }
    }
    return local.where((p) => !_blockedUsernames.contains(p.authorUsername.toLowerCase()) && !_hiddenPostIds.contains(p.id)).toList();
  }

  List<PostModel> filterFollowedPosts(List<PostModel> allPosts) {
    return allPosts.where((p) =>
      _followedUsernames.contains(p.authorUsername.toLowerCase()) &&
      !_blockedUsernames.contains(p.authorUsername.toLowerCase()) &&
      !_hiddenPostIds.contains(p.id)
    ).toList();
  }

  Future<List<PostModel>> fetchPostsByUser(String username) async {
    final clean = username.replaceAll('@', '').trim().toLowerCase();
    final all = await fetchPosts();
    return all.where((p) => p.authorUsername.toLowerCase() == clean).toList();
  }

  List<PostModel> fetchSavedPosts(List<PostModel> allPosts) {
    return allPosts.where((p) => _bookmarkedPostIds.contains(p.id) || p.isBookmarked).toList();
  }

  Future<bool> createPost({
    required String content,
    List<String> mediaUrls = const [],
    String? pollQuestion,
    List<String> pollOptions = const [],
    bool hasAiLabel = false,
  }) async {
    final user = AuthService.instance.currentUser;
    final now = DateTime.now();
    final expires = now.add(const Duration(days: 10));

    Map<int, int> initialVotes = {};
    if (pollOptions.isNotEmpty) {
      for (int i = 0; i < pollOptions.length; i++) {
        initialVotes[i] = 0;
      }
    }

    final newPost = PostModel(
      id: 'post_${now.millisecondsSinceEpoch}',
      authorName: user.fullName,
      authorUsername: user.username,
      authorRole: user.role,
      authorAvatar: user.avatarUrl,
      content: content,
      mediaUrls: mediaUrls,
      pollQuestion: pollQuestion,
      pollOptions: pollOptions,
      pollVotes: initialVotes,
      hasAiLabel: hasAiLabel,
      createdAt: now,
      expiresAt: expires,
    );

    PostModel savedPost = newPost;
    final serverPost = await WadiqApiService.instance.createPostOnServer(
      content: content,
      mediaUrls: mediaUrls,
      pollQuestion: pollQuestion,
      pollOptions: pollOptions,
    );
    if (serverPost != null) {
      savedPost = PostModel.fromMap(serverPost);
    } else {
      final client = SupabaseConfig.client;
      if (client != null) {
        try {
          final uuidRegex = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
          final payload = <String, dynamic>{
            if (uuidRegex.hasMatch(user.id)) 'author_id': user.id,
            'author_name': user.fullName,
            'author_username': user.username,
            'author_avatar': user.avatarUrl,
            'content': content,
            'media_urls': mediaUrls,
            'poll_question': pollQuestion,
            'poll_options': pollOptions,
            'created_at': now.toIso8601String(),
            'expires_at': expires.toIso8601String(),
          };
          await client.from('posts').insert(payload);
        } catch (e) {
          debugPrint('Error inserting post to Supabase (saving locally): $e');
        }
      }
    }

    _localPosts.insert(0, savedPost);
    try {
      final prefs = await SharedPreferences.getInstance();
      final serialized = _localPosts.take(40).map((p) => {
        'id': p.id,
        'author_name': p.authorName,
        'author_username': p.authorUsername,
        'author_role': p.authorRole,
        'author_avatar': p.authorAvatar,
        'content': p.content,
        'media_urls': p.mediaUrls,
        'poll_question': p.pollQuestion,
        'poll_options': p.pollOptions,
        'likes_count': p.likesCount,
        'comments_count': p.commentsCount,
        'reposts_count': p.repostsCount,
        'has_ai_label': p.hasAiLabel,
        'created_at': p.createdAt.toIso8601String(),
        'expires_at': p.expiresAt.toIso8601String(),
      }).toList();
      await prefs.setString(_localPostsKey, jsonEncode(serialized));
    } catch (_) {}
    postsVersion.value++;

    // Archive post text & media into Telegram Channels (#5 posts, #30 postImages, #31 postVideos)
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.posts,
      summary: 'منشور جديد من @${user.username}',
      actor: user.username,
      payload: {
        'id': newPost.id,
        'author': user.username,
        'content': content,
        'mediaUrls': mediaUrls,
        'pollQuestion': pollQuestion,
      },
    );
    for (final m in mediaUrls) {
      final isVid = m.toLowerCase().contains('.mp4') || m.toLowerCase().contains('video');
      WadiqApiService.instance.logTelegramEvent(
        channelKey: isVid ? TelegramStorageChannels.postVideos : TelegramStorageChannels.postImages,
        summary: isVid ? 'فيديو منشور' : 'صورة منشور',
        actor: user.username,
        payload: {'postId': newPost.id, 'url': m},
      );
    }

    return true;
  }

  Future<bool> editPost(String postId, String newContent) async {
    final clean = newContent.trim();
    if (clean.isEmpty) return false;
    final user = AuthService.instance.currentUser;
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        await client
            .from('posts')
            .update({'content': clean})
            .eq('id', postId)
            .eq('author_username', user.username);
      } catch (e) {
        debugPrint('Edit post error: $e');
        return false;
      }
    }
    final idx = _localPosts.indexWhere((p) => p.id == postId && p.authorUsername.toLowerCase() == user.username.toLowerCase());
    if (idx != -1) {
      final old = _localPosts[idx];
      _localPosts[idx] = PostModel(
        id: old.id,
        authorName: old.authorName,
        authorUsername: old.authorUsername,
        authorRole: old.authorRole,
        authorAvatar: old.authorAvatar,
        content: clean,
        mediaUrls: old.mediaUrls,
        pollQuestion: old.pollQuestion,
        pollOptions: old.pollOptions,
        pollVotes: old.pollVotes,
        likesCount: old.likesCount,
        commentsCount: old.commentsCount,
        repostsCount: old.repostsCount,
        createdAt: old.createdAt,
        expiresAt: old.expiresAt,
      );
    }
    return true;
  }

  Future<bool> deletePost(String postId) async {
    final user = AuthService.instance.currentUser;
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        await client
            .from('posts')
            .delete()
            .eq('id', postId)
            .eq('author_username', user.username);
      } catch (e) {
        debugPrint('Delete post error: $e');
        return false;
      }
    }
    _localPosts.removeWhere((p) => p.id == postId && p.authorUsername.toLowerCase() == user.username.toLowerCase());
    return true;
  }

  Future<List<PostModel>> fetchFollowingPosts() async {
    final all = await fetchPosts();
    final followed = _followedUsernames.map((u) => u.toLowerCase()).toSet();
    return all.where((p) => followed.contains(p.authorUsername.toLowerCase())).toList();
  }

  void votePoll(PostModel post, int optionIndex) {
    if (post.userVotedOption != null) return;
    post.userVotedOption = optionIndex;
    post.pollVotes[optionIndex] = (post.pollVotes[optionIndex] ?? 0) + 1;

    NotificationService.instance.addNotification(
      type: 'post_update',
      title: 'تصويت في استطلاع رأي',
      body: 'تم تسجيل تصويتك في الاستطلاع: "${post.pollQuestion}"',
      targetType: 'post',
      targetId: post.id,
    );
  }

  void toggleLike(PostModel post, {String reaction = 'like'}) {
    final user = AuthService.instance.currentUser;

    if (post.isLiked && post.userReaction == reaction) {
      // Toggle off / unlike
      post.isLiked = false;
      post.userReaction = null;
      post.likesCount = (post.likesCount - 1).clamp(0, 999999);
      _likedPostIds.remove(post.id);
      _postUserReactions.remove(post.id);
    } else if (post.isLiked && post.userReaction != reaction) {
      // Switch reaction without changing count
      post.userReaction = reaction;
      _postUserReactions[post.id] = reaction;
    } else {
      // New like/reaction
      post.isLiked = true;
      post.userReaction = reaction;
      post.likesCount += 1;
      _likedPostIds.add(post.id);
      _postUserReactions[post.id] = reaction;

      NotificationService.instance.sendNotificationToUser(
        targetUsername: post.authorUsername,
        type: 'like',
        title: 'تفاعل جديد مع منشورك ${post.reactionEmoji}',
        body: 'تفاعل @${user.username} بـ (${post.reactionLabel}) مع منشورك الأكاديمي.',
        targetType: 'post',
        targetId: post.id,
      );
    }

    _postLikesCountOverrides[post.id] = post.likesCount;
    _saveLikedPosts();

    // Call backend API
    WadiqApiService.instance.reactToPost(post.id, reaction);
    WadiqApiService.instance.sendRecommendationSignal(
      userId: user.username,
      type: post.isLiked ? 'like' : 'unlike',
      itemId: post.id,
      targetUserId: post.authorUsername,
    );
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.postInteractions,
      summary: post.isLiked ? 'تفاعل ($reaction) على منشور' : 'إلغاء تفاعل على منشور',
      actor: user.username,
      payload: {'postId': post.id, 'reaction': reaction, 'liked': post.isLiked, 'likesCount': post.likesCount},
    );

    final client = SupabaseConfig.client;
    if (client != null) {
      client
          .from('posts')
          .update({'likes_count': post.likesCount})
          .eq('id', post.id)
          .then((_) {}, onError: (_) {});
    }
  }

  void toggleBookmark(PostModel post) {
    post.isBookmarked = !post.isBookmarked;
    post.bookmarksCount = (post.bookmarksCount + (post.isBookmarked ? 1 : -1)).clamp(0, 999999);
    if (post.isBookmarked) {
      _bookmarkedPostIds.add(post.id);
    } else {
      _bookmarkedPostIds.remove(post.id);
    }
    _postBookmarksCountOverrides[post.id] = post.bookmarksCount;
    _saveBookmarkedPosts();
    if (post.isBookmarked) {
      WadiqApiService.instance.sendRecommendationSignal(
        userId: AuthService.instance.currentUser.username,
        type: 'bookmark',
        itemId: post.id,
        targetUserId: post.authorUsername,
      );
    }
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString('wadiq_post_bookmarks_counts', jsonEncode(_postBookmarksCountOverrides));
    }).catchError((_) {});
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.savedItems,
      summary: post.isBookmarked ? 'حفظ منشور' : 'إزالة منشور من المحفوظات',
      actor: AuthService.instance.currentUser.username,
      payload: {'type': 'post', 'postId': post.id, 'saved': post.isBookmarked},
    );
  }

  void toggleRepost(PostModel post) {
    final user = AuthService.instance.currentUser;
    post.isReposted = !post.isReposted;
    post.repostsCount = (post.repostsCount + (post.isReposted ? 1 : -1)).clamp(0, 999999);

    if (post.isReposted) {
      _repostedPostIds.add(post.id);
      NotificationService.instance.sendNotificationToUser(
        targetUsername: post.authorUsername,
        type: 'repost',
        title: 'إعادة نشر لمنشورك 🔄',
        body: 'أعاد @${user.username} نشر منشورك الأكاديمي في مساره.',
        targetType: 'post',
        targetId: post.id,
      );
    } else {
      _repostedPostIds.remove(post.id);
    }

    _postRepostsCountOverrides[post.id] = post.repostsCount;
    _saveRepostedPosts();
    if (post.isReposted) {
      WadiqApiService.instance.sendRecommendationSignal(
        userId: user.username,
        type: 'repost',
        itemId: post.id,
        targetUserId: post.authorUsername,
      );
    }

    // Call backend API
    WadiqApiService.instance.repostPost(post.id);

    final client = SupabaseConfig.client;
    if (client != null) {
      client
          .from('posts')
          .update({'reposts_count': post.repostsCount})
          .eq('id', post.id)
          .then((_) {}, onError: (_) {});
    }
  }

  void toggleFollowPost(PostModel post) {
    post.isFollowedPost = !post.isFollowedPost;
    if (post.isFollowedPost) {
      _followedPostIds.add(post.id);
      NotificationService.instance.addNotification(
        type: 'post_update',
        title: 'متابعة المنشور',
        body: 'ستصلك إشعارات وتنبيهات بأي تعليقات أو تفاعلات جديدة على هذا المنشور.',
        targetType: 'post',
        targetId: post.id,
      );
    } else {
      _followedPostIds.remove(post.id);
    }
  }

  void toggleCommentVote(PostModel post, Map<String, dynamic> comment, String voteType) {
    final bool isDislike = voteType == 'dislike';
    if (isDislike) {
      final wasDisliked = comment['isDisliked'] == true;
      comment['isDisliked'] = !wasDisliked;
      comment['dislikesCount'] = ((comment['dislikesCount'] ?? 0) as int) + (!wasDisliked ? 1 : -1);
      if ((comment['dislikesCount'] as int) < 0) comment['dislikesCount'] = 0;

      if (!wasDisliked && comment['isLiked'] == true) {
        comment['isLiked'] = false;
        comment['likesCount'] = (((comment['likesCount'] ?? 1) as int) - 1).clamp(0, 999999);
      }
    } else {
      final wasLiked = comment['isLiked'] == true;
      comment['isLiked'] = !wasLiked;
      comment['likesCount'] = ((comment['likesCount'] ?? 0) as int) + (!wasLiked ? 1 : -1);
      if ((comment['likesCount'] as int) < 0) comment['likesCount'] = 0;

      if (!wasLiked && comment['isDisliked'] == true) {
        comment['isDisliked'] = false;
        comment['dislikesCount'] = (((comment['dislikesCount'] ?? 1) as int) - 1).clamp(0, 999999);
      }
    }

    final commentId = comment['id']?.toString() ?? '';
    if (commentId.isNotEmpty) {
      WadiqApiService.instance.voteComment(commentId, voteType);
    }
  }

  void setCommentReaction(Map<String, dynamic> comment, String reaction) {
    comment['userReaction'] = reaction;
    if (comment['isLiked'] != true) {
      comment['isLiked'] = true;
      comment['likesCount'] = ((comment['likesCount'] ?? 0) as int) + 1;
    }
    final commentId = comment['id']?.toString() ?? '';
    if (commentId.isNotEmpty) {
      WadiqApiService.instance.voteComment(commentId, 'like');
    }
  }

  void addComment(
    PostModel post, {
    required String text,
    String? replyToAuthor,
    String? parentCommentId,
  }) {
    final user = AuthService.instance.currentUser;
    post.commentsCount += 1;
    final nowId = 'comment_${DateTime.now().millisecondsSinceEpoch}';

    final commentData = {
      'id': nowId,
      'author': user.fullName.isNotEmpty ? user.fullName : user.username,
      'username': user.username,
      'avatarUrl': user.avatarUrl,
      'author_avatar': user.avatarUrl,
      'role': user.role,
      'time': 'الآن',
      'text': text.trim(),
      'replyTo': replyToAuthor,
      'parentCommentId': parentCommentId,
      'likesCount': 0,
      'dislikesCount': 0,
      'isLiked': false,
      'isDisliked': false,
      'replies': <Map<String, dynamic>>[],
    };

    if (parentCommentId != null) {
      final parent = post.commentsList.firstWhere(
        (c) => c['id']?.toString() == parentCommentId,
        orElse: () => <String, dynamic>{},
      );
      if (parent.isNotEmpty) {
        if (parent['replies'] == null) {
          parent['replies'] = <Map<String, dynamic>>[];
        }
        (parent['replies'] as List).add(commentData);
      } else {
        post.commentsList.add(commentData);
      }
    } else {
      post.commentsList.add(commentData);
    }

    // Save permanently in Backend comments store & Telegram Channel #17 (postComments)
    WadiqApiService.instance.addPostComment(post.id, commentData);
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.postComments,
      summary: 'تعليق جديد على منشور',
      actor: user.username,
      payload: {
        'postId': post.id,
        'commentId': nowId,
        'author': user.username,
        'text': text.trim(),
        'replyTo': replyToAuthor,
      },
    );

    // Direct Supabase insert fallback
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final uuidRegex = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
        final userIdValid = uuidRegex.hasMatch(user.id);
        final postIdValid = uuidRegex.hasMatch(post.id);
        if (postIdValid) {
          client.from('comments').insert({
            'post_id': post.id,
            'user_id': userIdValid ? user.id : null,
            'author_name': user.fullName.isNotEmpty ? user.fullName : user.username,
            'author_username': user.username,
            'author_avatar': user.avatarUrl ?? '',
            'content': text.trim(),
          }).then((_) {}, onError: (_) {});
        }
      } catch (_) {}

      client
          .from('posts')
          .update({'comments_count': post.commentsCount})
          .eq('id', post.id)
          .then((_) {}, onError: (_) {});
    }

    // Send real notification to author
    NotificationService.instance.sendNotificationToUser(
      targetUsername: post.authorUsername,
      type: 'comment',
      title: 'تعليق جديد على منشورك',
      body: 'علّق ${user.fullName} (@${user.username}) على منشورك: "$text"',
      targetType: 'post',
      targetId: post.id,
    );
  }

  Future<bool> renewPost(String postId) async {
    final client = SupabaseConfig.client;
    final newExpiresAt = DateTime.now().add(const Duration(days: 10));
    if (client == null) return false;
    try {
      await client
          .from('posts')
          .update({'expires_at': newExpiresAt.toIso8601String()})
          .eq('id', postId);
      return true;
    } catch (e) {
      debugPrint('Renew post error: $e');
      return false;
    }
  }
}
