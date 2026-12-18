import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/post_service.dart';
import '../../../../core/services/story_service.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import '../../../profile/presentation/screens/user_profile_screen.dart';
import '../../../reels/presentation/screens/reels_screen.dart';
import '../../../notifications/presentation/screens/notifications_screen.dart';
import '../../../settings/presentation/screens/settings_screen.dart';
import '../../../settings/presentation/screens/security_sessions_screen.dart';
import '../../../feed/presentation/screens/saved_posts_screen.dart';
import '../../../feed/presentation/screens/post_detail_screen.dart';
import '../../../shell/presentation/widgets/create_modal_sheet.dart';
import '../../../creation/presentation/screens/facebook_post_composer_screen.dart';
import '../../../creation/presentation/screens/tiktok_camera_screen.dart';
import '../../../creation/presentation/widgets/creation_permission_sheet.dart';

/// "الرئيسية" screen matching the user's exact reference screenshot:
/// Top [+ 🔔] on right & [=] on left, "منشورات | الريلز" switcher,
/// rounded-rect "+ قصتك" & story cards, and full-bleed rounded feed cards
/// extending smoothly behind the frosted bottom navigation bar.
class CommunityScreen extends StatefulWidget {
  final bool isTabActive;
  final ValueChanged<bool>? onReelsModeChanged;

  const CommunityScreen({
    super.key,
    required this.isTabActive,
    this.onReelsModeChanged,
  });

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  static const Color _brightGreen = Color(0xFF1EE37E);

  int _selectedSubTab = 0; // 0: منشورات, 1: الريلز
  bool _loadingPosts = true;
  List<PostModel> _posts = [];
  bool _showTopBar = true;
  double _lastScrollOffset = 0;

  @override
  void initState() {
    super.initState();
    _loadHomeData();
  }

  Future<void> _loadHomeData() async {
    await StoryService.instance.ensureLoaded();
    final posts = await PostService.instance.fetchPosts();
    if (!mounted) return;
    setState(() {
      _posts = posts;
      _loadingPosts = false;
    });
  }

  void _selectSubTab(int idx) {
    if (_selectedSubTab == idx) return;
    setState(() => _selectedSubTab = idx);
    widget.onReelsModeChanged?.call(idx == 1);
  }

  void _openCreate() {
    CreationPermissionsSheet.showIfNeeded(
      context,
      onProceed: () {
        CreateModalSheet.show(
          context,
          onStoryTap: _openQuickStoryComposer,
          onReelTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TikTokCameraScreen(isStoryMode: false)),
            ).then((_) => _loadHomeData());
          },
          onPostTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const FacebookPostComposerScreen()),
            ).then((_) => _loadHomeData());
          },
        );
      },
    );
  }

  Future<void> _openQuickStoryComposer() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      await StoryService.instance.addStory(text: '', imageBytes: bytes);
      if (mounted) setState(() {});
    }
  }

  void _openStoryViewer(List<StoryModel> stories, int initialIdx) {
    if (stories.isEmpty) return;
    int idx = initialIdx.clamp(0, stories.length - 1);
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.94),
      builder: (ctx) => StatefulBuilder(
        builder: (_, setModalState) {
          final s = stories[idx];
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              backgroundColor: Colors.black,
              body: SafeArea(
                child: Stack(
                  children: [
                    Center(
                      child: s.mediaUrl != null && s.mediaUrl!.isNotEmpty
                          ? Image.network(s.mediaUrl!, fit: BoxFit.contain)
                          : Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                s.text,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                              ),
                            ),
                    ),
                    Positioned(
                      top: 12,
                      left: 16,
                      right: 16,
                      child: Row(
                        children: [
                          WadiqAvatar(
                            fallbackInitial: s.authorName.isNotEmpty ? s.authorName[0] : 'و',
                            avatarUrl: s.authorAvatar,
                            radius: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text('@${s.authorUsername}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: Colors.white),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _openHomeMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: WadiqColors.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.settings_outlined, color: _brightGreen),
                title: const Text('الإعدادات والخصوصية', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.security_rounded, color: _brightGreen),
                title: const Text('الأمان وإدارة الجلسات', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SecuritySessionsScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.bookmark_outline_rounded, color: _brightGreen),
                title: const Text('المحفوظات', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SavedPostsScreen()));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isReels = _selectedSubTab == 1;
    final user = AuthService.instance.currentUser;
    final allStories = StoryService.instance.getAllActiveStories();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF070C10),
        extendBody: true,
        body: isReels
            ? Stack(
                children: [
                  ReelsScreen(
                    isActive: widget.isTabActive,
                    embeddedInHome: true,
                    onBackPressed: () => _selectSubTab(0),
                  ),
                  SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildTopHeader(),
                        _buildSubTabsRow(),
                      ],
                    ),
                  ),
                ],
              )
            : Container(
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0.75, -0.95),
                    radius: 1.15,
                    colors: [
                      Color(0xFF0F6B46),
                      Color(0xFF07241B),
                      Color(0xFF060A0D),
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRect(
                        child: AnimatedAlign(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          heightFactor: _showTopBar ? 1.0 : 0.0,
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 180),
                            opacity: _showTopBar ? 1.0 : 0.0,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildTopHeader(),
                                _buildSubTabsRow(),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Stories strip + Proportional Post Cards scrolling together
                      Expanded(
                        child: NotificationListener<ScrollUpdateNotification>(
                          onNotification: (notification) {
                            if (notification.metrics.axis == Axis.vertical) {
                              final offset = notification.metrics.pixels;
                              final delta = offset - _lastScrollOffset;
                              if (offset <= 8) {
                                if (!_showTopBar) setState(() => _showTopBar = true);
                              } else if (delta > 6 && _showTopBar) {
                                setState(() => _showTopBar = false);
                              } else if (delta < -6 && !_showTopBar) {
                                setState(() => _showTopBar = true);
                              }
                              _lastScrollOffset = offset;
                            }
                            return false;
                          },
                          child: _loadingPosts
                            ? const Center(child: CircularProgressIndicator(color: _brightGreen))
                            : _posts.isEmpty
                                ? RefreshIndicator(
                                    onRefresh: _loadHomeData,
                                    color: _brightGreen,
                                    child: ListView(
                                      padding: const EdgeInsets.fromLTRB(0, 6, 0, 110),
                                      children: [
                                        _buildStoriesStrip(user, allStories),
                                        const SizedBox(height: 8),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 16),
                                          child: _buildEmptyFeedCard(),
                                        ),
                                      ],
                                    ),
                                  )
                                : RefreshIndicator(
                                    onRefresh: _loadHomeData,
                                    color: _brightGreen,
                                    child: LayoutBuilder(
                                      builder: (context, constraints) {
                                        final screenH = MediaQuery.of(context).size.height;
                                        final cardHeight = (screenH * 0.47).clamp(350.0, 420.0);
                                        return ListView.builder(
                                          padding: const EdgeInsets.fromLTRB(0, 6, 0, 110),
                                          itemCount: 1 + _posts.length,
                                          itemBuilder: (_, i) {
                                            if (i == 0) {
                                              return Padding(
                                                padding: const EdgeInsets.only(bottom: 8),
                                                child: _buildStoriesStrip(user, allStories),
                                              );
                                            }
                                            return Padding(
                                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                              child: _buildFullBleedPostCard(_posts[i - 1], cardHeight: cardHeight),
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          _buildCircleBtn(Icons.add_rounded, _openCreate),
          const SizedBox(width: 8),
          _buildCircleBtn(Icons.notifications_none_rounded, () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            );
          }),
          const Spacer(),
          _buildCircleBtn(Icons.drag_handle_rounded, _openHomeMenu, isMenu: true),
        ],
      ),
    );
  }

  Widget _buildSubTabsRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 6),
      child: Row(
        children: [
          _buildSubTextTab(0, 'منشورات'),
          const SizedBox(width: 16),
          _buildSubTextTab(1, 'الريلز'),
        ],
      ),
    );
  }

  Widget _buildCircleBtn(IconData icon, VoidCallback onTap, {bool isMenu = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(21),
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.20), width: 0.75),
            ),
            child: isMenu
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 16,
                          height: 1.8,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          width: 11,
                          height: 1.8,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  )
                : Icon(icon, color: Colors.white, size: 21),
          ),
        ),
      ),
    );
  }

  Widget _buildSubTextTab(int index, String label) {
    final bool selected = _selectedSubTab == index;
    return GestureDetector(
      onTap: () => _selectSubTab(index),
      child: Text(
        label,
        style: TextStyle(
          color: selected ? _brightGreen : Colors.white54,
          fontSize: 16.5,
          fontWeight: selected ? FontWeight.bold : FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildStoriesStrip(UserModel user, List<StoryModel> allStories) {
    return SizedBox(
      height: 92,
      child: Directionality(
        // Start with "+ قصتك" at the physical left, as in
        // the supplied reference (not the RTL start edge).
        textDirection: TextDirection.ltr,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          itemCount: 1 + allStories.length,
          itemBuilder: (_, idx) {
            if (idx == 0) return _buildYourStoryCard(user);
            final story = allStories[idx - 1];
            return _buildStoryCard(story, () => _openStoryViewer(allStories, idx - 1));
          },
        ),
      ),
    );
  }

  Widget _buildYourStoryCard(UserModel user) {
    return GestureDetector(
      onTap: _openQuickStoryComposer,
      child: Container(
        width: 68,
        margin: const EdgeInsets.only(right: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  padding: const EdgeInsets.all(2.2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: _brightGreen, width: 1.8),
                  ),
                  child: WadiqAvatar(
                    fallbackInitial: user.fullName.isNotEmpty ? user.fullName[0] : 'و',
                    avatarUrl: user.avatarUrl,
                    radius: 26,
                  ),
                ),
                Positioned(
                  bottom: -1,
                  right: -1,
                  child: Container(
                    width: 21,
                    height: 21,
                    decoration: BoxDecoration(
                      color: _brightGreen,
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF070C10), width: 1.8),
                    ),
                    child: const Icon(Icons.add_rounded, color: Colors.white, size: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              '+ قصتك',
              textDirection: TextDirection.rtl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoryCard(StoryModel story, VoidCallback onTap) {
    final label = story.authorUsername.isNotEmpty
        ? story.authorUsername
        : (story.authorName.isNotEmpty ? story.authorName : 'قصة');
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 68,
        margin: const EdgeInsets.only(right: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              padding: const EdgeInsets.all(2.2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: _brightGreen, width: 1.8),
              ),
              child: ClipOval(
                child: (story.mediaUrl != null && story.mediaUrl!.isNotEmpty)
                    ? Image.network(
                        story.mediaUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => WadiqAvatar(
                          fallbackInitial: story.authorName.isNotEmpty ? story.authorName[0] : 'و',
                          avatarUrl: story.authorAvatar,
                          radius: 26,
                        ),
                      )
                    : WadiqAvatar(
                        fallbackInitial: story.authorName.isNotEmpty ? story.authorName[0] : 'و',
                        avatarUrl: story.authorAvatar,
                        radius: 26,
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyFeedCard() {
    return Container(
      height: 460,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F2D3C), Color(0xFF164A61), Color(0xFF0B1E29)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.photo_library_outlined, color: Colors.white54, size: 48),
            const SizedBox(height: 12),
            const Text('لا توجد منشورات بعد', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _openCreate,
              child: const Text('أضف أول منشور +', style: TextStyle(color: _brightGreen, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFullBleedPostCard(PostModel post, {required double cardHeight}) {
    final bool hasMedia = post.mediaUrls.isNotEmpty;
    final bool isFollowed = PostService.instance.isUserFollowed(post.authorUsername);
    final bool isSelf = post.authorUsername.toLowerCase() == AuthService.instance.currentUser.username.toLowerCase();

    return SizedBox(
      height: cardHeight,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => PostDetailScreen(post: post)),
            ).then((_) => setState(() {}));
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Background image(s) (full uncropped fit over blurred backdrop) or gradient
              if (hasMedia)
                post.mediaUrls.length == 1
                    ? _buildCardMedia(post.mediaUrls.first)
                    : PageView.builder(
                        itemCount: post.mediaUrls.length,
                        itemBuilder: (_, idx) => _buildCardMedia(post.mediaUrls[idx]),
                      )
              else
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF0E2A3A), Color(0xFF1A4F6B), Color(0xFF1E6A8E)],
                    ),
                  ),
                ),

              // Subtle top & bottom scrim for legibility
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.35, 0.72, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.24),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.24),
                    ],
                  ),
                ),
              ),

              // Text-only post centered content
              if (!hasMedia)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(72, 68, 22, 68),
                    child: Text(
                      post.content,
                      textAlign: TextAlign.center,
                      maxLines: 6,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),

              // 2. Top-left author avatar + @username + date (matching reference)
              Positioned(
                top: 14,
                left: 14,
                right: 74,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => UserProfileScreen(
                            name: post.authorName,
                            role: post.authorRole,
                            handle: '@${post.authorUsername}',
                            avatarChar: post.authorName.isNotEmpty ? post.authorName[0] : 'و',
                            avatarUrl: post.authorAvatar,
                          ),
                        ),
                      );
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(1.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withValues(alpha: 0.45), width: 1.3),
                          ),
                          child: WadiqAvatar(
                            fallbackInitial: post.authorName.isNotEmpty ? post.authorName[0] : 'و',
                            avatarUrl: post.authorAvatar,
                            radius: 17,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '@${post.authorUsername}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                _formatPostDate(post.createdAt),
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.80),
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // 3. Right vertical ultra-transparent frosted glass action bar, vertically centered
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: Center(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.horizontal(left: Radius.circular(28)),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.horizontal(left: Radius.circular(28)),
                          color: Colors.white.withValues(alpha: 0.05),
                          border: Border(
                            top: BorderSide(color: Colors.white.withValues(alpha: 0.16), width: 0.6),
                            left: BorderSide(color: Colors.white.withValues(alpha: 0.16), width: 0.6),
                            bottom: BorderSide(color: Colors.white.withValues(alpha: 0.16), width: 0.6),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildFloatingGlassAction(
                              icon: post.isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                              color: post.isLiked ? _brightGreen : Colors.white.withValues(alpha: 0.94),
                              isActive: post.isLiked,
                              onTap: () => setState(() => PostService.instance.toggleLike(post)),
                            ),
                            const SizedBox(height: 12),
                            _buildFloatingGlassAction(
                              icon: post.isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                              color: post.isBookmarked ? _brightGreen : Colors.white.withValues(alpha: 0.94),
                              isActive: post.isBookmarked,
                              onTap: () => setState(() => PostService.instance.toggleBookmark(post)),
                            ),
                            const SizedBox(height: 12),
                            _buildFloatingGlassAction(
                              customPainter: _ExactChatBubblePainter(
                                color: Colors.white.withValues(alpha: 0.94),
                              ),
                              color: Colors.white.withValues(alpha: 0.94),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => PostDetailScreen(post: post)),
                                ).then((_) => setState(() {}));
                              },
                            ),
                            const SizedBox(height: 12),
                            _buildFloatingGlassAction(
                              customPainter: _ExactForwardSharePainter(
                                color: post.isReposted ? _brightGreen : Colors.white.withValues(alpha: 0.94),
                              ),
                              color: post.isReposted ? _brightGreen : Colors.white.withValues(alpha: 0.94),
                              isActive: post.isReposted,
                              onTap: () => setState(() => PostService.instance.toggleRepost(post)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 4. Bottom-left "+ متابعة" frosted pill (and optional 1-line media caption)
              Positioned(
                left: 14,
                right: 72,
                bottom: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasMedia && post.content.trim().isNotEmpty) ...[
                      Text(
                        post.content,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (!isSelf)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: GestureDetector(
                          onTap: () => setState(() => PostService.instance.toggleFollowUser(post.authorUsername)),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isFollowed
                                      ? _brightGreen.withValues(alpha: 0.28)
                                      : Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isFollowed ? _brightGreen : Colors.white.withValues(alpha: 0.45),
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  isFollowed ? 'متابَع ✓' : 'متابعة +',
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingGlassAction({
    IconData? icon,
    CustomPainter? customPainter,
    required Color color,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isActive
              ? _brightGreen.withValues(alpha: 0.14)
              : Colors.white.withValues(alpha: 0.06),
          border: Border.all(
            color: isActive
                ? _brightGreen.withValues(alpha: 0.34)
                : Colors.white.withValues(alpha: 0.18),
            width: 0.6,
          ),
        ),
        child: Center(
          child: customPainter != null
              ? CustomPaint(size: const Size(18, 18), painter: customPainter)
              : Icon(icon, color: color, size: 18),
        ),
      ),
    );
  }

  String _formatPostDate(DateTime dt) {
    const months = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
    ];
    return '${dt.day} ${months[(dt.month - 1).clamp(0, 11)]}';
  }

  Widget _buildCardMedia(String url) {
    Widget buildImg(BoxFit fit) {
      if (url.startsWith('data:image')) {
        try {
          final comma = url.indexOf(',');
          final bytes = base64Decode(comma != -1 ? url.substring(comma + 1) : url);
          return Image.memory(bytes, fit: fit);
        } catch (_) {}
      }
      final displayUrl = url.startsWith('/api/') || !url.startsWith('http')
          ? WadiqApiService.instance.getMediaUrl(url)
          : url;
      return Image.network(
        displayUrl,
        fit: fit,
        errorBuilder: (_, __, ___) => Container(color: const Color(0xFF0E2A3A)),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        buildImg(BoxFit.cover),
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(color: Colors.black.withValues(alpha: 0.22)),
        ),
        Center(child: buildImg(BoxFit.contain)),
      ],
    );
  }
}

class _ExactChatBubblePainter extends CustomPainter {
  final Color color;
  _ExactChatBubblePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(w * 0.50, h * 0.14)
      ..cubicTo(w * 0.77, h * 0.14, w * 0.89, h * 0.28, w * 0.89, h * 0.49)
      ..cubicTo(w * 0.89, h * 0.70, w * 0.77, h * 0.83, w * 0.50, h * 0.83)
      ..lineTo(w * 0.34, h * 0.83)
      ..lineTo(w * 0.15, h * 0.90)
      ..lineTo(w * 0.21, h * 0.73)
      ..cubicTo(w * 0.13, h * 0.67, w * 0.11, h * 0.58, w * 0.11, h * 0.49)
      ..cubicTo(w * 0.11, h * 0.28, w * 0.23, h * 0.14, w * 0.50, h * 0.14)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ExactChatBubblePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ExactForwardSharePainter extends CustomPainter {
  final Color color;
  _ExactForwardSharePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final arrow = Path()
      ..moveTo(w * 0.14, h * 0.78)
      ..quadraticBezierTo(w * 0.24, h * 0.44, w * 0.58, h * 0.44)
      ..lineTo(w * 0.58, h * 0.24)
      ..lineTo(w * 0.88, h * 0.50)
      ..lineTo(w * 0.58, h * 0.76)
      ..lineTo(w * 0.58, h * 0.57)
      ..quadraticBezierTo(w * 0.32, h * 0.57, w * 0.14, h * 0.78)
      ..close();

    canvas.drawPath(arrow, paint);
  }

  @override
  bool shouldRepaint(covariant _ExactForwardSharePainter oldDelegate) =>
      oldDelegate.color != color;
}
