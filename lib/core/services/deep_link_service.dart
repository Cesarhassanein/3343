import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'post_service.dart';
import 'reel_service.dart';
import 'story_service.dart';
import 'chat_service.dart';
import '../../features/feed/presentation/screens/post_detail_screen.dart';
import '../../features/community/presentation/screens/story_viewer_screen.dart';
import '../../features/profile/presentation/screens/user_profile_screen.dart';
import '../../features/chat/presentation/screens/chat_room_screen.dart';
import '../../features/reels/presentation/screens/reels_screen.dart';

class DeepLinkService {
  DeepLinkService._();
  static final DeepLinkService instance = DeepLinkService._();

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<Uri>? _sub;
  String? _lastHandledUri;

  Future<void> init() async {
    if (kIsWeb) {
      final base = Uri.base;
      if (base.queryParameters.containsKey('post') ||
          base.queryParameters.containsKey('reel') ||
          base.queryParameters.containsKey('story') ||
          base.queryParameters.containsKey('join') ||
          base.queryParameters.containsKey('u')) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          handleUri(base);
        });
      }
      return;
    }

    try {
      final appLinks = AppLinks();
      final initial = await appLinks.getInitialLink();
      if (initial != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          handleUri(initial);
        });
      }
      _sub ??= appLinks.uriLinkStream.listen((uri) {
        handleUri(uri);
      });
    } catch (_) {}
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }

  Future<void> openLink(BuildContext context, String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) return;
    await handleUri(uri, fallbackContext: context);
  }

  Future<void> handleUri(Uri uri, {BuildContext? fallbackContext}) async {
    // Skip OAuth callback (handled by AuthService)
    if (uri.scheme == 'com.wadiq.app.wadiq' && uri.host == 'login-callback') return;
    if (uri.queryParameters.containsKey('code') && uri.queryParameters.containsKey('state')) return;

    final rawStr = uri.toString();
    if (_lastHandledUri == rawStr) return;
    _lastHandledUri = rawStr;
    Future.delayed(const Duration(seconds: 2), () {
      if (_lastHandledUri == rawStr) _lastHandledUri = null;
    });

    final nav = navigatorKey.currentState;
    final ctx = fallbackContext ?? navigatorKey.currentContext;
    if (ctx == null && nav == null) return;

    void pushScreen(Widget screen) {
      if (nav != null) {
        nav.push(MaterialPageRoute(builder: (_) => screen));
      } else if (ctx != null && ctx.mounted) {
        Navigator.push(ctx, MaterialPageRoute(builder: (_) => screen));
      }
    }

    void showMsg(String msg) {
      if (ctx != null && ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(msg)));
      }
    }

    final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    String? type;
    String? target;

    if (uri.queryParameters['post'] != null) {
      type = 'post';
      target = uri.queryParameters['post'];
    } else if (uri.queryParameters['reel'] != null) {
      type = 'reel';
      target = uri.queryParameters['reel'];
    } else if (uri.queryParameters['story'] != null) {
      type = 'story';
      target = uri.queryParameters['story'];
    } else if (uri.queryParameters['join'] != null) {
      type = 'join';
      target = uri.queryParameters['join'];
    } else if (uri.queryParameters['u'] != null) {
      type = 'u';
      target = uri.queryParameters['u'];
    } else if (uri.scheme == 'com.wadiq.app.wadiq' && uri.host.isNotEmpty) {
      type = uri.host;
      target = segs.isNotEmpty ? segs.first : null;
    } else if (segs.isNotEmpty) {
      if (segs.first.startsWith('@')) {
        type = 'c';
        target = segs.first.substring(1);
      } else if (segs.length >= 2) {
        type = segs[0];
        target = segs[1];
      }
    }

    if (type == null || target == null || target.isEmpty) return;

    switch (type) {
      case 'post':
        final posts = await PostService.instance.fetchPosts();
        final match = posts.where((p) => p.id == target).toList();
        if (match.isNotEmpty) {
          pushScreen(PostDetailScreen(post: match.first));
        } else {
          showMsg('تعذر العثور على المنشور المطلوب أو تم حذفه.');
        }
        break;

      case 'reel':
        final reels = await ReelService.instance.fetchReels();
        if (reels.isNotEmpty) {
          pushScreen(const ReelsScreen());
        } else {
          showMsg('تعذر العثور على مقطع الريلز.');
        }
        break;

      case 'story':
        await StoryService.instance.ensureLoaded();
        final groups = StoryService.instance.getVisibleStoryGroups(const {});
        final gIdx = groups.indexWhere((g) =>
            g.username.toLowerCase() == target!.toLowerCase() ||
            g.stories.any((s) => s.id == target));
        if (groups.isNotEmpty) {
          pushScreen(StoryViewerScreen(
            groups: groups,
            initialGroupIndex: gIdx >= 0 ? gIdx : 0,
          ));
        } else {
          showMsg('انتهت صلاحية هذه القصة أو لم تعد متوفرة.');
        }
        break;

      case 'u':
        final cleanUser = target.replaceAll('@', '').trim();
        pushScreen(UserProfileScreen(
          name: cleanUser,
          handle: '@$cleanUser',
          avatarChar: cleanUser.isNotEmpty ? cleanUser[0].toUpperCase() : 'و',
        ));
        break;

      case 'c':
      case 'join':
        final cleanTarget = target.replaceAll('@', '').trim();
        final remote = await ChatService.instance.searchRemoteChannelsAndGroups(cleanTarget);
        if (remote.isNotEmpty) {
          final joined = await ChatService.instance.joinConversation(remote.first);
          pushScreen(ChatRoomScreen(
            conversationId: joined.id,
            title: joined.name,
            subtitle: joined.isChannel ? 'قناة' : 'مجموعة',
            avatarChar: joined.name.isNotEmpty ? joined.name[0] : 'و',
            isChannel: joined.isChannel,
            avatarUrl: joined.avatarUrl,
          ));
        } else {
          // Try opening as direct user profile if not a channel/group
          pushScreen(UserProfileScreen(
            name: cleanTarget,
            handle: '@$cleanTarget',
            avatarChar: cleanTarget.isNotEmpty ? cleanTarget[0].toUpperCase() : 'و',
          ));
        }
        break;
    }
  }
}
