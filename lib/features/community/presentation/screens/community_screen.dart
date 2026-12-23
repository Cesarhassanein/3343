import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../../shell/presentation/widgets/create_modal_sheet.dart';
import '../../../creation/presentation/screens/facebook_post_composer_screen.dart';
import '../../../creation/presentation/screens/tiktok_camera_screen.dart';
import '../../../creation/presentation/widgets/creation_permission_sheet.dart';
import '../../../creation/presentation/widgets/friends_picker_sheet.dart';
import 'story_viewer_screen.dart';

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
  static const Color _brightGreen = Color(0xFF109F6B);
  static const Color _appBgGreen = Color(0xFF0C1D1D);
  static const Color _captionBoxGreen = Color(0xFF0D2321);

  int _selectedSubTab = 0; // 0: منشورات, 1: الريلز
  bool _loadingPosts = true;
  List<PostModel> _posts = [];
  bool _showTopBar = true;
  double _lastScrollOffset = 0;
  final Set<String> _expandedPostIds = {};
  final Map<String, int> _heartBurstTriggers = {};
  static final Map<String, Uint8List> _decodedBytesCache = {};

  @override
  void initState() {
    super.initState();
    PostService.instance.postsVersion.addListener(_onDataChanged);
    StoryService.instance.addListener(_onStoriesChanged);
    _loadHomeData();
  }

  @override
  void dispose() {
    PostService.instance.postsVersion.removeListener(_onDataChanged);
    StoryService.instance.removeListener(_onStoriesChanged);
    super.dispose();
  }

  void _onDataChanged() {
    _loadHomeData();
  }

  void _onStoriesChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadHomeData() async {
    await StoryService.instance.ensureLoaded();
    final cached = await PostService.instance.getCachedPostsInstant();
    if (mounted && cached.isNotEmpty && _posts.isEmpty) {
      setState(() {
        _posts = cached;
        _loadingPosts = false;
      });
    }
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
    final messenger = ScaffoldMessenger.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _captionBoxGreen,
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
                leading: const Icon(Icons.photo_library_outlined, color: _brightGreen),
                title: const Text('قصة بصورة من المعرض', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                onTap: () => Navigator.pop(ctx, 'image'),
              ),
              ListTile(
                leading: const Icon(Icons.text_fields_rounded, color: _brightGreen),
                title: const Text('قصة نصية', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                onTap: () => Navigator.pop(ctx, 'text'),
              ),
            ],
          ),
        ),
      ),
    );

    if (choice == null || !mounted) return;

    if (choice == 'image') {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();

      Set<String> selectedMentions = {};
      if (mounted) {
        final wantMention = await showDialog<bool>(
          context: context,
          builder: (ctx) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              backgroundColor: _captionBoxGreen,
              title: const Text('إشارة إلى أصدقاء (@)؟', style: TextStyle(color: Colors.white, fontSize: 16)),
              content: const Text('هل تريد ذكر أشخاص في هذه القصة قبل النشر؟', style: TextStyle(color: Colors.white70, fontSize: 13)),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('نشر مباشرة', style: TextStyle(color: Colors.white70))),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _brightGreen, foregroundColor: Colors.white),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('إضافة @ذكر'),
                ),
              ],
            ),
          ),
        );
        if (wantMention == true && mounted) {
          FriendsPickerSheet.show(
            context,
            title: 'ذكر أصدقاء في القصة (@)',
            subtitle: 'اختر الأشخاص لإضافتهم كـ @mention مع نشر القصة',
            initialSelected: const {},
            onConfirmed: (pickedUsers) async {
              selectedMentions = pickedUsers;
              await _publishImageStory(bytes, selectedMentions.toList(), messenger);
            },
          );
          return;
        }
      }
      await _publishImageStory(bytes, selectedMentions.toList(), messenger);
      return;
    }

    final textController = TextEditingController();
    final submitted = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: _captionBoxGreen,
          title: const Text('أضف قصة نصية', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: TextField(
            controller: textController,
            maxLines: 4,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'اكتب قصتك هنا...',
              hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: _brightGreen.withValues(alpha: 0.5)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _brightGreen),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء', style: TextStyle(color: Colors.white70)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _brightGreen, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, textController.text.trim()),
              child: const Text('نشر'),
            ),
          ],
        ),
      ),
    );

    if (submitted != null && submitted.isNotEmpty) {
      try {
        await StoryService.instance.addStory(text: submitted);
        if (!mounted) return;
        setState(() {});
        messenger.showSnackBar(
          const SnackBar(
            content: Text('تم نشر القصة بنجاح ✓'),
            backgroundColor: _brightGreen,
            duration: Duration(seconds: 2),
          ),
        );
      } catch (e) {
        if (!mounted) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text('تعذر نشر القصة: $e'),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
    }
  }

  Future<void> _publishImageStory(
    Uint8List bytes,
    List<String> mentions,
    ScaffoldMessengerState messenger,
  ) async {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('جاري نشر القصة...'),
        backgroundColor: _captionBoxGreen,
        duration: Duration(seconds: 2),
      ),
    );
    try {
      await StoryService.instance.addStory(text: '', imageBytes: bytes, mentions: mentions);
      if (!mounted) return;
      setState(() {});
      messenger.showSnackBar(
        const SnackBar(
          content: Text('تم نشر القصة بنجاح ✓'),
          backgroundColor: _brightGreen,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('تعذر نشر القصة: $e'),
          backgroundColor: const Color(0xFFB91C1C),
        ),
      );
    }
  }

  void _openStoryViewer(List<UserStoryGroup> groups, int initialGroupIdx) {
    if (groups.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => StoryViewerScreen(
          groups: groups,
          initialGroupIndex: initialGroupIdx,
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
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
    final allGroups = StoryService.instance.getVisibleStoryGroups(PostService.instance.followedUsernames);
    final myClean = user.username.replaceAll('@', '').trim().toLowerCase();
    final myGroupIdx = allGroups.indexWhere((g) => g.username.toLowerCase() == myClean);
    final myGroup = myGroupIdx != -1 ? allGroups[myGroupIdx] : null;
    final otherGroups = allGroups.where((g) => g.username.toLowerCase() != myClean).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _appBgGreen,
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
                color: _appBgGreen,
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
                                        _buildStoriesStrip(user, myGroup, otherGroups, allGroups),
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
                                                child: _buildStoriesStrip(user, myGroup, otherGroups, allGroups),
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

  Widget _buildStoriesStrip(
    UserModel user,
    UserStoryGroup? myGroup,
    List<UserStoryGroup> otherGroups,
    List<UserStoryGroup> allGroups,
  ) {
    return SizedBox(
      height: 92,
      child: Directionality(
        // Start with "+ قصتك" at the physical left, as in
        // the supplied reference (not the RTL start edge).
        textDirection: TextDirection.ltr,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          itemCount: 1 + otherGroups.length,
          itemBuilder: (_, idx) {
            if (idx == 0) {
              return _buildYourStoryCard(
                user,
                myGroup: myGroup,
                onViewMyStory: () {
                  if (myGroup != null) {
                    final gIdx = allGroups.indexOf(myGroup);
                    _openStoryViewer(allGroups, gIdx == -1 ? 0 : gIdx);
                  }
                },
              );
            }
            final group = otherGroups[idx - 1];
            final gIdx = allGroups.indexOf(group);
            return _buildStoryGroupCard(group, () => _openStoryViewer(allGroups, gIdx == -1 ? 0 : gIdx));
          },
        ),
      ),
    );
  }

  Widget _buildYourStoryCard(
    UserModel user, {
    UserStoryGroup? myGroup,
    VoidCallback? onViewMyStory,
  }) {
    final hasMyStories = myGroup != null && myGroup.stories.isNotEmpty;
    return GestureDetector(
      onTap: hasMyStories ? onViewMyStory : _openQuickStoryComposer,
      child: Container(
        width: 68,
        margin: const EdgeInsets.only(right: 14),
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
                    border: Border.all(color: _brightGreen, width: hasMyStories ? 2.2 : 1.6),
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
                  child: GestureDetector(
                    onTap: _openQuickStoryComposer,
                    child: Container(
                      width: 21,
                      height: 21,
                      decoration: BoxDecoration(
                        color: _brightGreen,
                        shape: BoxShape.circle,
                        border: Border.all(color: _appBgGreen, width: 1.8),
                      ),
                      child: const Icon(Icons.add_rounded, color: Colors.white, size: 14),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              hasMyStories ? 'قصتك (${myGroup.stories.length})' : '+ قصتك',
              textDirection: TextDirection.rtl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoryGroupCard(UserStoryGroup group, VoidCallback onTap) {
    final latest = group.stories.last;
    final label = group.username.isNotEmpty
        ? group.username
        : (group.displayName.isNotEmpty ? group.displayName : 'قصة');
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 68,
        margin: const EdgeInsets.only(right: 14),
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
                child: (latest.mediaUrl != null && latest.mediaUrl!.isNotEmpty)
                    ? _buildStoryMedia(
                        latest.mediaUrl!,
                        fit: BoxFit.cover,
                        fallback: WadiqAvatar(
                          fallbackInitial: group.displayName.isNotEmpty ? group.displayName[0] : 'و',
                          avatarUrl: group.avatarUrl,
                          radius: 26,
                        ),
                      )
                    : WadiqAvatar(
                        fallbackInitial: group.displayName.isNotEmpty ? group.displayName[0] : 'و',
                        avatarUrl: group.avatarUrl,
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

  Widget _buildStoryMedia(String url, {required BoxFit fit, Widget? fallback}) {
    final clean = url.trim();
    if (clean.startsWith('data:image')) {
      try {
        final comma = clean.indexOf(',');
        final bytes = base64Decode(comma != -1 ? clean.substring(comma + 1) : clean);
        return Image.memory(
          bytes,
          fit: fit,
          errorBuilder: (_, __, ___) => fallback ?? const Icon(Icons.broken_image, color: Colors.white54),
        );
      } catch (_) {}
    }
    final displayUrl = clean.startsWith('/api/') || !clean.startsWith('http')
        ? WadiqApiService.instance.getMediaUrl(clean)
        : clean;
    return Image.network(
      displayUrl,
      fit: fit,
      errorBuilder: (_, __, ___) => fallback ?? const Icon(Icons.broken_image, color: Colors.white54),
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
    final bool isExpanded = _expandedPostIds.contains(post.id);
    final String caption = post.content.trim();
    final bool isLongCaption = caption.length > 90 || '\n'.allMatches(caption).length >= 2;

    final Widget mediaStack = Stack(
      fit: (hasMedia && post.mediaUrls.length == 1) ? StackFit.loose : StackFit.expand,
      children: [
        // 1. Full image at natural aspect ratio (zero top/bottom borders) or #0D2321 text card background
        if (hasMedia)
          post.mediaUrls.length == 1
              ? ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 230),
                  child: _buildCardMedia(post.mediaUrls.first, naturalWidth: true),
                )
              : PageView.builder(
                  itemCount: post.mediaUrls.length,
                  itemBuilder: (_, idx) => _buildCardMedia(post.mediaUrls[idx]),
                )
        else
          Container(color: _captionBoxGreen),

        // Subtle top & bottom scrim for legibility
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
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
          ),
        ),

        // Text-only post centered content with green hashtags
        if (!hasMedia)
          Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(68, 68, 22, 68),
              child: _buildRichHashtagText(
                caption,
                maxLines: isExpanded ? null : 6,
                fontSize: 17.5,
                fontWeight: FontWeight.w600,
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
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatPostDate(post.createdAt),
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.80),
                                fontSize: 11.5,
                              ),
                            ),
                            if (post.hasAiLabel) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _brightGreen.withValues(alpha: 0.20),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: _brightGreen.withValues(alpha: 0.65), width: 0.7),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.auto_awesome_rounded, color: _brightGreen, size: 10),
                                    const SizedBox(width: 3),
                                    const Text(
                                      'AI',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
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
        ),

        // 3. Right vertical ultra-transparent frosted glass action bar with real counts, vertically centered
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: Center(
            child: ClipRRect(
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(26)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.horizontal(left: Radius.circular(26)),
                    color: Colors.white.withValues(alpha: 0.02),
                    border: Border(
                      top: BorderSide(color: Colors.white.withValues(alpha: 0.20), width: 0.6),
                      left: BorderSide(color: Colors.white.withValues(alpha: 0.20), width: 0.6),
                      bottom: BorderSide(color: Colors.white.withValues(alpha: 0.20), width: 0.6),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildFloatingGlassAction(
                        icon: post.isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: post.isLiked ? _brightGreen : Colors.white.withValues(alpha: 0.96),
                        count: _formatCompactCount(post.likesCount),
                        isActive: post.isLiked,
                        onTap: () => setState(() => PostService.instance.toggleLike(post)),
                      ),
                      const SizedBox(height: 8),
                      _buildFloatingGlassAction(
                        icon: post.isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                        color: post.isBookmarked ? _brightGreen : Colors.white.withValues(alpha: 0.96),
                        count: _formatCompactCount(post.bookmarksCount),
                        isActive: post.isBookmarked,
                        onTap: () => setState(() => PostService.instance.toggleBookmark(post)),
                      ),
                      const SizedBox(height: 8),
                      _buildFloatingGlassAction(
                        customPainter: _ExactChatBubblePainter(
                          color: Colors.white.withValues(alpha: 0.96),
                        ),
                        color: Colors.white.withValues(alpha: 0.96),
                        count: _formatCompactCount(post.commentsCount),
                        onTap: () => _openCommentsSheet(post),
                      ),
                      const SizedBox(height: 8),
                      _buildFloatingGlassAction(
                        icon: Icons.repeat_rounded,
                        color: post.isReposted ? _brightGreen : Colors.white.withValues(alpha: 0.96),
                        count: _formatCompactCount(post.repostsCount),
                        isActive: post.isReposted,
                        onTap: () {
                          setState(() => PostService.instance.toggleRepost(post));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                post.isReposted ? 'تمت إعادة نشر المنشور ✓' : 'تم إلغاء إعادة النشر',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                              backgroundColor: _captionBoxGreen,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      _buildFloatingGlassAction(
                        customPainter: _ExactForwardSharePainter(
                          color: Colors.white.withValues(alpha: 0.96),
                        ),
                        color: Colors.white.withValues(alpha: 0.96),
                        onTap: () => _openShareSheet(post),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        // Smooth Instagram-style double-tap heart burst overlay
        Positioned.fill(
          child: IgnorePointer(
            child: _PostHeartBurstOverlay(
              triggerCount: _heartBurstTriggers[post.id] ?? 0,
              color: _brightGreen,
            ),
          ),
        ),

        // 4. Bottom-left "متابعة +" frosted pill
        if (!isSelf)
          Positioned(
            left: 14,
            bottom: 14,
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
                          : Colors.black.withValues(alpha: 0.34),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isFollowed ? _brightGreen : Colors.white.withValues(alpha: 0.42),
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
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: GestureDetector(
        onDoubleTap: () {
          setState(() {
            _heartBurstTriggers[post.id] = (_heartBurstTriggers[post.id] ?? 0) + 1;
            if (!post.isLiked) {
              PostService.instance.toggleLike(post);
            }
          });
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasMedia)
              post.mediaUrls.length == 1
                  ? mediaStack
                  : AspectRatio(
                      aspectRatio: 4 / 5,
                      child: mediaStack,
                    )
            else
              SizedBox(
                height: (cardHeight * 0.82).clamp(270.0, 340.0),
                child: mediaStack,
              ),
            if (hasMedia && caption.isNotEmpty)
              Container(
                width: double.infinity,
                color: _captionBoxGreen,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildRichHashtagText(
                      caption,
                      maxLines: isExpanded ? null : 2,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    if (isLongCaption) ...[
                      const SizedBox(height: 6),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isExpanded) {
                              _expandedPostIds.remove(post.id);
                            } else {
                              _expandedPostIds.add(post.id);
                            }
                          });
                        },
                        child: Text(
                          isExpanded ? 'عرض أقل' : 'عرض المزيد',
                          style: const TextStyle(
                            color: _brightGreen,
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRichHashtagText(
    String text, {
    int? maxLines,
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w500,
  }) {
    final regex = RegExp(r'(#[^\s#]+)');
    final spans = <TextSpan>[];
    int start = 0;

    for (final match in regex.allMatches(text)) {
      if (match.start > start) {
        spans.add(TextSpan(text: text.substring(start, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(0),
          style: const TextStyle(
            color: _brightGreen,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      start = match.end;
    }
    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start)));
    }

    return Text.rich(
      TextSpan(
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: fontWeight,
          height: 1.45,
        ),
        children: spans,
      ),
      textAlign: TextAlign.center,
      maxLines: maxLines,
      overflow: maxLines != null ? TextOverflow.ellipsis : TextOverflow.visible,
    );
  }

  String _formatCompactCount(int value) {
    if (value <= 0) return '0';
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}K';
    return '$value';
  }

  Widget _buildFloatingGlassAction({
    IconData? icon,
    CustomPainter? customPainter,
    required Color color,
    required VoidCallback onTap,
    String? count,
    bool isActive = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive
                  ? _brightGreen.withValues(alpha: 0.14)
                  : Colors.white.withValues(alpha: 0.03),
              border: Border.all(
                color: isActive
                    ? _brightGreen.withValues(alpha: 0.40)
                    : Colors.white.withValues(alpha: 0.24),
                width: 0.65,
              ),
            ),
            child: Center(
              child: customPainter != null
                  ? CustomPaint(size: const Size(17, 17), painter: customPainter)
                  : Icon(icon, color: color, size: 17),
            ),
          ),
          if (count != null) ...[
            const SizedBox(height: 2),
            Text(
              count,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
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

  void _openCommentsSheet(PostModel post) {
    final commentCtrl = TextEditingController();
    String? replyingToId;
    String? replyingToAuthor;
    bool loadedRemote = false;
    final emojis = ['😂', '😮', '😍', '😢', '👏', '🔥', '🙌', '❤️'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          if (!loadedRemote) {
            loadedRemote = true;
            WadiqApiService.instance.getPostComments(post.id).then((remote) {
              if (remote.isNotEmpty && modalCtx.mounted) {
                setModalState(() {
                  post.commentsList
                    ..clear()
                    ..addAll(remote);
                  post.commentsCount = remote.length;
                });
                if (mounted) setState(() {});
              }
            });
          }

          void submitComment([String? quickEmoji]) {
            final text = (quickEmoji ?? commentCtrl.text).trim();
            if (text.isEmpty) return;
            PostService.instance.addComment(
              post,
              text: text,
              replyToAuthor: replyingToAuthor,
              parentCommentId: replyingToId,
            );
            if (quickEmoji == null) commentCtrl.clear();
            setModalState(() {
              replyingToId = null;
              replyingToAuthor = null;
            });
            if (mounted) setState(() {});
          }

          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.72 + bottomInset,
              padding: EdgeInsets.only(bottom: bottomInset),
              decoration: const BoxDecoration(
                color: _appBgGreen,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'التعليقات (${post.commentsCount})',
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),
                  Expanded(
                    child: post.commentsList.isEmpty
                        ? Center(
                            child: Text(
                              'لا توجد تعليقات بعد. ابدأ المحادثة!',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 14),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            itemCount: post.commentsList.length,
                            itemBuilder: (_, i) {
                              final c = post.commentsList[i];
                              final author = (c['author'] ?? c['username'] ?? 'مستخدم').toString();
                              final uname = (c['username'] ?? author).toString();
                              final avatar = (c['avatarUrl'] ?? c['author_avatar'])?.toString();
                              final text = (c['text'] ?? '').toString();
                              final cLikes = (c['likes'] as num?)?.toInt() ?? 0;
                              final isLiked = c['isLiked'] == true;
                              final cId = c['id']?.toString() ?? 'c_$i';

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    WadiqAvatar(
                                      fallbackInitial: author.isNotEmpty ? author[0] : 'و',
                                      avatarUrl: avatar,
                                      radius: 17,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '@$uname',
                                            style: const TextStyle(
                                              color: _brightGreen,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            text,
                                            style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.35),
                                          ),
                                          const SizedBox(height: 4),
                                          GestureDetector(
                                            onTap: () {
                                              setModalState(() {
                                                replyingToId = cId;
                                                replyingToAuthor = uname;
                                              });
                                            },
                                            child: Text(
                                              'رد',
                                              style: TextStyle(
                                                color: Colors.white.withValues(alpha: 0.55),
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () {
                                        setModalState(() {
                                          c['isLiked'] = !isLiked;
                                          c['likes'] = (cLikes + (!isLiked ? 1 : -1)).clamp(0, 999999);
                                        });
                                      },
                                      child: Column(
                                        children: [
                                          Icon(
                                            isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                            color: isLiked ? _brightGreen : Colors.white54,
                                            size: 17,
                                          ),
                                          if (cLikes > 0)
                                            Text(
                                              '$cLikes',
                                              style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  if (replyingToAuthor != null)
                    Container(
                      color: _captionBoxGreen,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      child: Row(
                        children: [
                          Text(
                            'الرد على @$replyingToAuthor',
                            style: const TextStyle(color: _brightGreen, fontSize: 12),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: () => setModalState(() {
                              replyingToAuthor = null;
                              replyingToId = null;
                            }),
                            child: const Icon(Icons.close, color: Colors.white60, size: 16),
                          ),
                        ],
                      ),
                    ),
                  Container(
                    color: _captionBoxGreen,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: emojis.map((em) {
                          return GestureDetector(
                            onTap: () => submitComment(em),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 9),
                              child: Text(em, style: const TextStyle(fontSize: 22)),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  Container(
                    color: _captionBoxGreen,
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
                    child: SafeArea(
                      top: false,
                      child: Row(
                        children: [
                          WadiqAvatar(
                            fallbackInitial: AuthService.instance.currentUser.fullName.isNotEmpty
                                ? AuthService.instance.currentUser.fullName[0]
                                : 'و',
                            avatarUrl: AuthService.instance.currentUser.avatarUrl,
                            radius: 17,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: _appBgGreen,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: _brightGreen.withValues(alpha: 0.35)),
                              ),
                              child: TextField(
                                controller: commentCtrl,
                                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                textInputAction: TextInputAction.send,
                                onSubmitted: (_) => submitComment(),
                                decoration: InputDecoration(
                                  hintText: 'انضم إلى المحادثة...',
                                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 13),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => submitComment(),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                color: _brightGreen,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 20),
                            ),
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

  void _openShareSheet(PostModel post) {
    final shareUrl = 'https://3343-rosy.vercel.app/post/${post.id}';
    final shareText = '${post.content.trim()}\n\n$shareUrl'.trim();

    showModalBottomSheet(
      context: context,
      backgroundColor: _captionBoxGreen,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'مشاركة المنشور',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 14),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: _appBgGreen,
                    child: Icon(Icons.link_rounded, color: _brightGreen),
                  ),
                  title: const Text('نسخ رابط المنشور', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: shareUrl));
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('تم نسخ رابط المنشور ✓'),
                        backgroundColor: _brightGreen,
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: _appBgGreen,
                    child: Icon(Icons.copy_all_rounded, color: _brightGreen),
                  ),
                  title: const Text('نسخ نص المنشور والرابط', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: shareText));
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('تم نسخ المحتوى ✓'),
                        backgroundColor: _brightGreen,
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: _appBgGreen,
                    child: Icon(Icons.repeat_rounded, color: _brightGreen),
                  ),
                  title: const Text('إعادة نشر في حسابك', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  onTap: () {
                    Navigator.pop(ctx);
                    if (!post.isReposted) {
                      setState(() => PostService.instance.toggleRepost(post));
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('تمت إعادة نشر المنشور ✓'),
                        backgroundColor: _brightGreen,
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardMedia(String url, {bool naturalWidth = false}) {
    final fit = naturalWidth ? BoxFit.fitWidth : BoxFit.cover;
    if (url.startsWith('data:image')) {
      try {
        Uint8List? bytes = _decodedBytesCache[url];
        if (bytes == null) {
          final comma = url.indexOf(',');
          bytes = base64Decode(comma != -1 ? url.substring(comma + 1) : url);
          _decodedBytesCache[url] = bytes;
        }
        return Image.memory(
          bytes,
          key: ValueKey('mem_${url.hashCode}'),
          width: double.infinity,
          fit: fit,
          gaplessPlayback: true,
        );
      } catch (_) {}
    }
    final displayUrl = url.startsWith('/api/') || !url.startsWith('http')
        ? WadiqApiService.instance.getMediaUrl(url)
        : url;
    return CachedNetworkImage(
      key: ValueKey('net_$displayUrl'),
      imageUrl: displayUrl,
      width: double.infinity,
      fit: fit,
      memCacheWidth: 1080,
      fadeInDuration: const Duration(milliseconds: 120),
      placeholder: (_, __) => Container(
        height: 240,
        color: _captionBoxGreen,
        child: const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2, color: _brightGreen),
          ),
        ),
      ),
      errorWidget: (_, __, ___) => Container(height: 240, color: _captionBoxGreen),
    );
  }
}

class _PostHeartBurstOverlay extends StatefulWidget {
  final int triggerCount;
  final Color color;

  const _PostHeartBurstOverlay({
    required this.triggerCount,
    required this.color,
  });

  @override
  State<_PostHeartBurstOverlay> createState() => _PostHeartBurstOverlayState();
}

class _PostHeartBurstOverlayState extends State<_PostHeartBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.4, end: 1.25).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.25, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.15).chain(CurveTween(curve: Curves.easeOut)),
        weight: 30,
      ),
    ]).animate(_ctrl);
    _opacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 18),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 47),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 35),
    ]).animate(_ctrl);
  }

  @override
  void didUpdateWidget(covariant _PostHeartBurstOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerCount > oldWidget.triggerCount) {
      _ctrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        if (!_ctrl.isAnimating && _ctrl.value == 0.0) {
          return const SizedBox.shrink();
        }
        return Opacity(
          opacity: _opacity.value,
          child: Transform.scale(
            scale: _scale.value,
            child: Center(
              child: Icon(
                Icons.favorite_rounded,
                color: widget.color,
                size: 92,
                shadows: const [
                  Shadow(color: Colors.black45, blurRadius: 18),
                ],
              ),
            ),
          ),
        );
      },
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
