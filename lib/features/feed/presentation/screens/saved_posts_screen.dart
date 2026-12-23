import 'package:flutter/material.dart';
import '../../../../core/services/post_service.dart';
import '../../../../core/services/reel_service.dart';
import '../../../../core/services/story_service.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../../../community/presentation/screens/story_viewer_screen.dart';
import '../widgets/post_card.dart';
import 'post_detail_screen.dart';
import '../../../reels/presentation/screens/reel_detail_screen.dart';

class SavedPostsScreen extends StatefulWidget {
  final bool? initialDarkMode;
  const SavedPostsScreen({super.key, this.initialDarkMode});

  @override
  State<SavedPostsScreen> createState() => _SavedPostsScreenState();
}

class _SavedPostsScreenState extends State<SavedPostsScreen> {
  int _activeTabIndex = 0; // 0: المنشورات, 1: مقاطع الريلز, 2: القصص
  late bool _isDarkMode;
  List<PostModel> _savedPosts = [];
  List<ReelModel> _savedReels = [];
  List<StoryModel> _savedStories = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    final themeParam = Uri.base.queryParameters['theme'];

    if (widget.initialDarkMode != null) {
      _isDarkMode = widget.initialDarkMode!;
    } else if (themeParam == 'light') {
      _isDarkMode = false;
    } else if (themeParam == 'dark') {
      _isDarkMode = true;
    } else {
      _isDarkMode = AuthSessionTheme.isDarkMode;
    }

    _loadSavedItems();
  }

  void _toggleTheme() {
    setState(() {
      _isDarkMode = !_isDarkMode;
      AuthSessionTheme.isDarkMode = _isDarkMode;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1000),
        backgroundColor: _isDarkMode ? const Color(0xFF141920) : const Color(0xFFE8EFE9),
        content: Text(
          _isDarkMode ? "تم التبديل إلى الوضع الليلي 🌙 (Dark Mode)" : "تم التبديل إلى الوضع النهاري ☀️ (Light Mode)",
          style: TextStyle(
            color: _isDarkMode ? Colors.white : const Color(0xFF1C261F),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Future<void> _loadSavedItems() async {
    setState(() => _isLoading = true);
    final allPosts = await PostService.instance.fetchPosts();
    final savedPosts = PostService.instance.fetchSavedPosts(allPosts);

    final allReels = await ReelService.instance.fetchReels();
    final savedReels = allReels.where((r) => ReelService.instance.isReelSaved(r.id)).toList();

    await StoryService.instance.ensureLoaded();
    final savedStories = StoryService.instance.getSavedStories();

    if (mounted) {
      setState(() {
        _savedPosts = savedPosts;
        _savedReels = savedReels;
        _savedStories = savedStories;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Theme Palette Matching the Exact Design Images
    final bgColor = _isDarkMode ? const Color(0xFF070C11) : const Color(0xFFFFFFFF);
    final titleColor = _isDarkMode ? const Color(0xFFFFFFFF) : const Color(0xFF1C261F);
    final sageColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF75967E);
    final borderInactive = _isDarkMode ? const Color(0xFF384B3E) : const Color(0xFFCBD9CF);
    final borderActive = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF75967E);
    final textMuted = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF587661);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // 1. App Bar Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  // Back button on the right (points right → as seen in light mode mockup)
                  if (!_isDarkMode || Navigator.canPop(context))
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: Color(0xFF75967E),
                        size: 22,
                      ),
                      onPressed: () {
                        if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        }
                      },
                    )
                  else
                    const SizedBox(width: 48),

                  // Title in the center (tap to toggle Day / Night mode)
                  Expanded(
                    child: GestureDetector(
                      onTap: _toggleTheme,
                      child: Text(
                        'المحفوظات',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: titleColor,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                  // Reload circular arrow icon on the left
                  IconButton(
                    icon: Icon(
                      Icons.replay_rounded,
                      color: sageColor,
                      size: 24,
                    ),
                    onPressed: _loadSavedItems,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 2. Two Capsule Tabs Side by Side (المنشورات على اليمين ومقاطع الريلز على اليسار)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  // Right Tab: المنشورات
                  Expanded(
                    child: _buildCapsuleTab(
                      index: 0,
                      label: "المنشورات (${_savedPosts.length})",
                      isActive: _activeTabIndex == 0,
                      sageColor: sageColor,
                      borderActive: borderActive,
                      borderInactive: borderInactive,
                      titleColor: titleColor,
                      textMuted: textMuted,
                    ),
                  ),

                  const SizedBox(width: 14),

                  // Left Tab: مقاطع الريلز
                  Expanded(
                    child: _buildCapsuleTab(
                      index: 1,
                      label: "الريلز (${_savedReels.length})",
                      isActive: _activeTabIndex == 1,
                      sageColor: sageColor,
                      borderActive: borderActive,
                      borderInactive: borderInactive,
                      titleColor: titleColor,
                      textMuted: textMuted,
                    ),
                  ),

                  const SizedBox(width: 10),

                  // 3rd Tab: القصص
                  Expanded(
                    child: _buildCapsuleTab(
                      index: 2,
                      label: "القصص (${_savedStories.length})",
                      isActive: _activeTabIndex == 2,
                      sageColor: sageColor,
                      borderActive: borderActive,
                      borderInactive: borderInactive,
                      titleColor: titleColor,
                      textMuted: textMuted,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 3. Tab Content
            Expanded(
              child: _isLoading
                  ? Center(
                      child: CircularProgressIndicator(color: sageColor, strokeWidth: 2.2),
                    )
                  : (_activeTabIndex == 0
                      ? _buildSavedPostsView(sageColor, borderInactive, titleColor, textMuted)
                      : _activeTabIndex == 1
                          ? _buildSavedReelsView(sageColor, borderInactive, titleColor, textMuted)
                          : _buildSavedStoriesView(sageColor, borderInactive, titleColor, textMuted)),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // Capsule Tab Builder
  // ---------------------------------------------------------
  Widget _buildCapsuleTab({
    required int index,
    required String label,
    required bool isActive,
    required Color sageColor,
    required Color borderActive,
    required Color borderInactive,
    required Color titleColor,
    required Color textMuted,
  }) {
    return GestureDetector(
      onTap: () => setState(() => _activeTabIndex = index),
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: isActive ? borderActive : borderInactive,
            width: 1.4,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Tab Text
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                label,
                style: TextStyle(
                  color: isActive
                      ? (_isDarkMode ? Colors.white : const Color(0xFF587661))
                      : (_isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6B8A74)),
                  fontSize: 14.5,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ),

            // Active Bottom Indicator Bar positioned right at the bottom edge
            if (isActive)
              Positioned(
                bottom: 4,
                child: Container(
                  width: 54,
                  height: 3.5,
                  decoration: BoxDecoration(
                    color: sageColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // Saved Posts View
  // ---------------------------------------------------------
  Widget _buildSavedPostsView(Color sageColor, Color borderColor, Color titleColor, Color descColor) {
    if (_savedPosts.isEmpty) {
      return _buildEmptyState(
        title: 'لا توجد منشورات محفوظة',
        desc: 'اضغط على أيقونة الحفظ في أي منشور لحفظه هنا والرجوع إليه لاحقاً!',
        sageColor: sageColor,
        borderColor: borderColor,
        titleColor: titleColor,
        descColor: descColor,
      );
    }

    return RefreshIndicator(
      color: sageColor,
      onRefresh: _loadSavedItems,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: _savedPosts.length,
        separatorBuilder: (context, index) => Divider(
          color: borderColor.withOpacity(0.4),
          height: 1,
        ),
        itemBuilder: (context, index) {
          final post = _savedPosts[index];
          return PostCard(
            post: post,
            onCommentTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PostDetailScreen(post: post),
                ),
              ).then((_) => _loadSavedItems());
            },
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------
  // Saved Reels View
  // ---------------------------------------------------------
  Widget _buildSavedReelsView(Color sageColor, Color borderColor, Color titleColor, Color descColor) {
    if (_savedReels.isEmpty) {
      return _buildEmptyState(
        title: 'لا توجد مقاطع ريلز محفوظة',
        desc: 'اضغط على أيقونة الحفظ في أي مقطع ريلز لحفظه هنا والرجوع إليه لاحقاً!',
        sageColor: sageColor,
        borderColor: borderColor,
        titleColor: titleColor,
        descColor: descColor,
      );
    }

    return RefreshIndicator(
      color: sageColor,
      onRefresh: _loadSavedItems,
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.68,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: _savedReels.length,
        itemBuilder: (context, index) {
          final reel = _savedReels[index];
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ReelDetailScreen(reel: reel)),
              ).then((_) => _loadSavedItems());
            },
            child: Container(
              decoration: BoxDecoration(
                color: _isDarkMode ? const Color(0xFF0C141A) : const Color(0xFFF8FAF8),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: 1.0),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: Colors.black,
                    child: Center(
                      child: Icon(Icons.play_circle_fill, color: sageColor, size: 40),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Colors.black87, Colors.transparent],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            reel.caption ?? 'مقطع ريلز',
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.person, color: sageColor, size: 12),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  reel.creatorName,
                                  style: const TextStyle(color: Colors.white70, fontSize: 10),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSavedStoriesView(
    Color sageColor,
    Color borderInactive,
    Color titleColor,
    Color descColor,
  ) {
    if (_savedStories.isEmpty) {
      return _buildEmptyState(
        title: "لا توجد قصص محفوظة",
        desc: "يمكنك حفظ أي قصة من قائمة المزيد للرجوع إليها هنا.",
        sageColor: sageColor,
        borderColor: borderInactive,
        titleColor: titleColor,
        descColor: descColor,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: _savedStories.length,
      itemBuilder: (_, idx) {
        final s = _savedStories[idx];
        return Card(
          color: _isDarkMode ? const Color(0xFF0D2321) : const Color(0xFFF3F8F5),
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: Icon(Icons.auto_stories_rounded, color: sageColor),
            title: Text(
              '@${s.authorUsername}',
              style: TextStyle(color: titleColor, fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              s.text.isNotEmpty ? s.text : 'قصة وسائط محفوظة',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: descColor),
            ),
            trailing: IconButton(
              icon: Icon(Icons.bookmark_remove_outlined, color: sageColor),
              onPressed: () async {
                await StoryService.instance.toggleSaveStory(s);
                _loadSavedItems();
              },
            ),
            onTap: () {
              final grp = UserStoryGroup(
                username: s.authorUsername,
                displayName: s.authorName,
                avatarUrl: s.authorAvatar,
                stories: [s],
              );
              Navigator.push(
                context,
                MaterialPageRoute(
                  fullscreenDialog: true,
                  builder: (_) => StoryViewerScreen(groups: [grp]),
                ),
              );
            },
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------
  // Empty State Matching Mockups Exactly
  // ---------------------------------------------------------
  Widget _buildEmptyState({
    required String title,
    required String desc,
    required Color sageColor,
    required Color borderColor,
    required Color titleColor,
    required Color descColor,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Circular container with bookmark ribbon outline icon inside
            Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.transparent,
                border: Border.all(color: borderColor, width: 1.4),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.bookmark_border_rounded,
                size: 42,
                color: sageColor,
              ),
            ),

            const SizedBox(height: 24),

            // Title
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: titleColor,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),

            const SizedBox(height: 8),

            // Subtitle
            Text(
              desc,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: descColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
