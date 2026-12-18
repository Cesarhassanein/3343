import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/story_service.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import '../../../feed/presentation/screens/feed_screen.dart';
import '../../../reels/presentation/screens/reels_screen.dart';
import '../../../notifications/presentation/screens/notifications_screen.dart';
import '../../../settings/presentation/screens/settings_screen.dart';
import '../../../settings/presentation/screens/security_sessions_screen.dart';
import '../../../feed/presentation/screens/saved_posts_screen.dart';
import '../../../shell/presentation/widgets/create_modal_sheet.dart';
import '../../../creation/presentation/screens/facebook_post_composer_screen.dart';
import '../../../creation/presentation/screens/tiktok_camera_screen.dart';
import '../../../creation/presentation/widgets/creation_permission_sheet.dart';

/// "الرئيسية" (Home) screen combining Posts & Reels with Stories cards,
/// matching the requested layout and Wadiq colors.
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
  int _selectedSubTab = 0; // 0: منشورات, 1: الريلز

  @override
  void initState() {
    super.initState();
    StoryService.instance.ensureLoaded().then((_) {
      if (mounted) setState(() {});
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
            );
          },
          onPostTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const FacebookPostComposerScreen()),
            );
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
                leading: const Icon(Icons.settings_outlined, color: Color(0xFF10B981)),
                title: const Text('الإعدادات والخصوصية', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.security_rounded, color: Color(0xFF10B981)),
                title: const Text('الأمان وإدارة الجلسات', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SecuritySessionsScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.bookmark_outline_rounded, color: Color(0xFF10B981)),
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
    final activeStories = StoryService.instance.getUserActiveStories(user.username);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isReels ? Colors.black : const Color(0xFF071117),
        body: isReels
            ? Stack(
                children: [
                  ReelsScreen(
                    isActive: widget.isTabActive,
                    onBackPressed: () => _selectSubTab(0),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: Row(
                        children: [
                          _buildSubTextTab(0, 'منشورات'),
                          const SizedBox(width: 16),
                          _buildSubTextTab(1, 'الريلز'),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomCenter,
                    stops: [0.0, 0.25, 1.0],
                    colors: [
                      Color(0xFF0B3B2E),
                      Color(0xFF071419),
                      Color(0xFF080D11),
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Top Bar: [+] [🔔] on right | [≡] on left
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
                      ),

                      // 2. منشورات | الريلز text tabs
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                        child: Row(
                          children: [
                            _buildSubTextTab(0, 'منشورات'),
                            const SizedBox(width: 18),
                            _buildSubTextTab(1, 'الريلز'),
                          ],
                        ),
                      ),

                      // 3. Rounded-Rectangle Stories Strip (matching image)
                      SizedBox(
                        height: 112,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          children: [
                            _buildYourStoryCard(user),
                            ...activeStories.map((s) => _buildStoryCard(s)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // 4. Feed Content
                      const Expanded(child: FeedScreen()),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildCircleBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.08),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 1),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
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
          color: selected ? const Color(0xFF10E078) : Colors.white54,
          fontSize: 16,
          fontWeight: selected ? FontWeight.bold : FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildYourStoryCard(UserModel user) {
    return GestureDetector(
      onTap: _openQuickStoryComposer,
      child: Container(
        width: 82,
        height: 108,
        margin: const EdgeInsets.only(left: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: const Color(0xFF13222B),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16), width: 1),
          image: (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
              ? DecorationImage(image: NetworkImage(user.avatarUrl!), fit: BoxFit.cover)
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.15),
                    Colors.black.withValues(alpha: 0.65),
                  ],
                ),
              ),
            ),
            Container(
              width: 30,
              height: 30,
              decoration: const BoxDecoration(
                color: Color(0xFF10E078),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.add_rounded, color: Colors.black, size: 20),
            ),
            const Positioned(
              bottom: 8,
              child: Text(
                '+ قصتك',
                style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoryCard(StoryModel story) {
    return Container(
      width: 82,
      height: 108,
      margin: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: const Color(0xFF13222B),
        border: Border.all(color: const Color(0xFF10E078).withValues(alpha: 0.65), width: 1.3),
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
    );
  }
}
