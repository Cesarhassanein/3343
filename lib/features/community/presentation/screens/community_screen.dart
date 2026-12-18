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
                      Color(0xFF0E5338),
                      Color(0xFF071B17),
                      Color(0xFF070C10),
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTopHeader(),
                      _buildSubTabsRow(),
                      const SizedBox(height: 10),
                      // Rounded-rectangle Stories strip
                      SizedBox(
                        height: 128,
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
                      ),
                      const SizedBox(height: 10),
                      // Full-bleed rounded Post Card extending behind the frosted bottom bar
                      Expanded(
                        child: _loadingPosts
                            ? const Center(child: CircularProgressIndicator(color: _brightGreen))
                            : _posts.isEmpty
                                ? RefreshIndicator(
                                    onRefresh: _loadHomeData,
                                    color: _brightGreen,
                                    child: ListView(
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                      children: [
                                        _buildEmptyFeedCard(),
                                      ],
                                    ),
                                  )
                                : RefreshIndicator(
                                    onRefresh: _loadHomeData,
                                    color: _brightGreen,
                                    child: PageView.builder(
                                      scrollDirection: Axis.vertical,
                                      itemCount: _posts.length,
                                      itemBuilder: (_, i) => _buildFullBleedPostCard(_posts[i]),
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
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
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
          _buildCircleBtn(Icons.drag_handle_rounded, _openHomeMenu),
        ],
      ),
    );
  }

  Widget _buildSubTabsRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 5, 16, 5),
      child: Row(
        children: [
          _buildSubTextTab(0, 'منشورات'),
          const SizedBox(width: 18),
          _buildSubTextTab(1, 'الريلز'),
        ],
      ),
    );
  }

  Widget _buildCircleBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.08),
          border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 1),
        ),
        child: Icon(icon, color: Colors.white, size: 27),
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
          fontSize: 19,
          fontWeight: selected ? FontWeight.bold : FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildYourStoryCard(UserModel user) {
    return GestureDetector(
      onTap: _openQuickStoryComposer,
      child: Container(
        width: 102,
        height: 124,
        margin: const EdgeInsets.only(left: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: const Color(0xFF12232B),
          border: Border.all(color: Colors.white.withValues(alpha: 0.20), width: 1),
          image: (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
              ? DecorationImage(image: NetworkImage(user.avatarUrl!), fit: BoxFit.cover)
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.12),
                    Colors.black.withValues(alpha: 0.68),
                  ],
                ),
              ),
            ),
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: _brightGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.add_rounded, color: Colors.white, size: 24),
            ),
            const Positioned(
              bottom: 8,
              child: Text(
                '+ قصتك',
                style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoryCard(StoryModel story, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 102,
        height: 124,
        margin: const EdgeInsets.only(left: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: const Color(0xFF12232B),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 1),
          image: (story.mediaUrl != null && story.mediaUrl!.isNotEmpty)
              ? DecorationImage(image: NetworkImage(story.mediaUrl!), fit: BoxFit.cover)
              : null,
        ),
        child: Stack(
          children: [
            if (story.mediaUrl == null || story.mediaUrl!.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    story.text,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),
            Positioned(
              top: 6,
              right: 6,
              child: WadiqAvatar(
                fallbackInitial: story.authorName.isNotEmpty ? story.authorName[0] : 'و',
                avatarUrl: story.authorAvatar,
                radius: 12,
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

  Widget _buildFullBleedPostCard(PostModel post) {
    final bool hasMedia = post.mediaUrls.isNotEmpty;
    final bool isFollowed = PostService.instance.isUserFollowed(post.authorUsername);
    final bool isSelf = post.authorUsername.toLowerCase() == AuthService.instance.currentUser.username.toLowerCase();

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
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
              // 1. Background image or gradient with post text
              if (hasMedia)
                _buildCardMedia(post.mediaUrls.first)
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

              // Bottom scrim for legibility behind bottom text & nav bar
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.55, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.08),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.28),
                    ],
                  ),
                ),
              ),

              // Text-only post centered content
              if (!hasMedia)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(76, 60, 22, 130),
                    child: Text(
                      post.content,
                      textAlign: TextAlign.center,
                      maxLines: 7,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),

              // 2. Top-left author avatar, matching the feed reference.
              Positioned(
                top: 14,
                left: 14,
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
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white.withValues(alpha: 0.45), width: 1.4),
                    ),
                    child: WadiqAvatar(
                      fallbackInitial: post.authorName.isNotEmpty ? post.authorName[0] : 'و',
                      avatarUrl: post.authorAvatar,
                      radius: 18,
                    ),
                  ),
                ),
              ),

              // 3. Right vertical column of independent floating glass interaction buttons (no capsule/cylinder).
              Positioned(
                right: 12,
                bottom: 94,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildFloatingGlassAction(
                      icon: Icons.favorite_rounded,
                      color: post.isLiked ? _brightGreen : Colors.white.withValues(alpha: 0.92),
                      count: '${post.likesCount}',
                      isActive: post.isLiked,
                      onTap: () => setState(() => PostService.instance.toggleLike(post)),
                    ),
                    const SizedBox(height: 12),
                    _buildFloatingGlassAction(
                      icon: post.isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                      color: post.isBookmarked ? _brightGreen : Colors.white.withValues(alpha: 0.92),
                      count: 'حفظ',
                      isActive: post.isBookmarked,
                      onTap: () => setState(() => PostService.instance.toggleBookmark(post)),
                    ),
                    const SizedBox(height: 12),
                    _buildFloatingGlassAction(
                      icon: Icons.mode_comment_outlined,
                      color: Colors.white.withValues(alpha: 0.92),
                      count: '${post.commentsCount}',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => PostDetailScreen(post: post)),
                        ).then((_) => setState(() {}));
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildFloatingGlassAction(
                      icon: Icons.redo_rounded,
                      color: post.isReposted ? _brightGreen : Colors.white.withValues(alpha: 0.92),
                      count: post.repostsCount > 0 ? '${post.repostsCount}' : '',
                      isActive: post.isReposted,
                      onTap: () => setState(() => PostService.instance.toggleRepost(post)),
                    ),
                  ],
                ),
              ),

              // 4. Bottom-left @username, date, and "+ متابعة" pill above bottom nav.
              Positioned(
                left: 16,
                right: 74,
                bottom: 92,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasMedia && post.content.trim().isNotEmpty) ...[
                      Text(
                        post.content,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '@${post.authorUsername}',
                              style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              _formatPostDate(post.createdAt),
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 11.5),
                            ),
                          ],
                        ),
                        if (!isSelf) ...[
                          const SizedBox(width: 12),
                          GestureDetector(
                            onTap: () => setState(() => PostService.instance.toggleFollowUser(post.authorUsername)),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                color: isFollowed
                                    ? _brightGreen.withValues(alpha: 0.25)
                                    : Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isFollowed ? _brightGreen : Colors.white.withValues(alpha: 0.48),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                isFollowed ? 'متابَع ✓' : '+ متابعة',
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ],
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
    required IconData icon,
    required Color color,
    required String count,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isActive
                      ? _brightGreen.withValues(alpha: 0.20)
                      : Colors.white.withValues(alpha: 0.12),
                  border: Border.all(
                    color: isActive
                        ? _brightGreen.withValues(alpha: 0.45)
                        : Colors.white.withValues(alpha: 0.20),
                    width: 0.75,
                  ),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
            ),
          ),
          if (count.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              count,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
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
    if (url.startsWith('data:image')) {
      try {
        final comma = url.indexOf(',');
        final bytes = base64Decode(comma != -1 ? url.substring(comma + 1) : url);
        return Image.memory(bytes, fit: BoxFit.cover);
      } catch (_) {}
    }
    final displayUrl = url.startsWith('/api/') || !url.startsWith('http')
        ? WadiqApiService.instance.getMediaUrl(url)
        : url;
    return Image.network(
      displayUrl,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(color: const Color(0xFF0E2A3A)),
    );
  }
}
