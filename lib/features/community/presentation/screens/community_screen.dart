import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../feed/presentation/screens/feed_screen.dart';
import '../../../reels/presentation/screens/reels_screen.dart';
import '../../../shell/presentation/widgets/create_modal_sheet.dart';
import '../../../creation/presentation/screens/facebook_post_composer_screen.dart';
import '../../../creation/presentation/screens/tiktok_camera_screen.dart';
import '../../../creation/presentation/widgets/creation_permission_sheet.dart';

/// Unified "المجتمع" (Community) screen combining Posts & Reels
/// with an Instagram-inspired top switcher in Wadiq's visual identity.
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

  void _selectSubTab(int idx) {
    if (_selectedSubTab == idx) return;
    setState(() => _selectedSubTab = idx);
    widget.onReelsModeChanged?.call(idx == 1);
  }

  @override
  Widget build(BuildContext context) {
    final bool isReels = _selectedSubTab == 1;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isReels ? Colors.black : WadiqColors.obsidianBlack,
        body: Stack(
          children: [
            IndexedStack(
              index: _selectedSubTab,
              children: [
                const FeedScreen(),
                ReelsScreen(
                  isActive: widget.isTabActive && isReels,
                  onBackPressed: () => _selectSubTab(0),
                ),
              ],
            ),
            // Instagram-style compact top bar: + on right & segment switcher (منشورات | الريلز) in center
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(top: 6, left: 12, right: 12),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: InkWell(
                        onTap: () {
                          CreationPermissionsSheet.showIfNeeded(
                            context,
                            onProceed: () {
                              CreateModalSheet.show(
                                context,
                                onStoryTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => const TikTokCameraScreen(isStoryMode: true)),
                                  );
                                },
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
                        },
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: (isReels ? Colors.black : WadiqColors.cardSurface).withValues(alpha: 0.72),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: WadiqColors.primaryAmber.withValues(alpha: 0.55),
                              width: 1,
                            ),
                          ),
                          child: const Icon(Icons.add_rounded, color: Colors.white, size: 22),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: (isReels ? Colors.black : WadiqColors.cardSurface).withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: WadiqColors.primaryAmber.withValues(alpha: 0.45),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildSegmentButton(
                            index: 0,
                            label: 'منشورات',
                            icon: Icons.grid_on_rounded,
                          ),
                          const SizedBox(width: 4),
                          _buildSegmentButton(
                            index: 1,
                            label: 'الريلز',
                            icon: Icons.play_circle_outline_rounded,
                          ),
                        ],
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
  }

  Widget _buildSegmentButton({
    required int index,
    required String label,
    required IconData icon,
  }) {
    final bool selected = _selectedSubTab == index;
    return GestureDetector(
      onTap: () => _selectSubTab(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? WadiqColors.primaryAmber : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.black : Colors.white70,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.black : Colors.white70,
                fontSize: 13,
                fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                fontFamily: 'Cairo',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
