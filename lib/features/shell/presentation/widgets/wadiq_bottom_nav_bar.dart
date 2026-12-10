import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../auth/presentation/screens/register_screen.dart';

class WadiqBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onCreatePressed;
  final bool? isDarkMode;

  const WadiqBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    required this.onCreatePressed,
    this.isDarkMode,
  });

  bool _resolveDarkMode() {
    if (isDarkMode != null) return isDarkMode!;
    final uri = Uri.base;
    if (uri.queryParameters.containsKey('theme')) {
      return uri.queryParameters['theme'] != 'light';
    }
    return AuthSessionTheme.isDarkMode;
  }

  @override
  Widget build(BuildContext context) {
    final dark = _resolveDarkMode();
    final capsuleBg = dark
        ? const Color(0xFF0E1D2C).withValues(alpha: 0.42)
        : Colors.white.withValues(alpha: 0.56);
    final borderColor = dark
        ? const Color(0xFF8FB3A4).withValues(alpha: 0.42)
        : const Color(0xFF628E7A).withValues(alpha: 0.45);
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        color: Colors.transparent,
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          bottomInset > 0 ? bottomInset + 6 : 12,
        ),
        child: Container(
          height: 62,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: dark
                    ? Colors.black.withValues(alpha: 0.22)
                    : Colors.black.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                decoration: BoxDecoration(
                  color: capsuleBg,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: borderColor, width: 1.15),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildNavItem(
                      index: 0,
                      icon: Icons.home_rounded,
                      outlineIcon: Icons.home_outlined,
                      label: "منشورات",
                      dark: dark,
                    ),
                    _buildNavItem(
                      index: 1,
                      icon: Icons.play_arrow_rounded,
                      outlineIcon: Icons.play_arrow_outlined,
                      label: "الريلز",
                      dark: dark,
                    ),
                    _buildCenterActionButton(dark: dark),
                    _buildNavItem(
                      index: 2,
                      icon: Icons.chat_bubble_rounded,
                      outlineIcon: Icons.chat_bubble_outline_rounded,
                      label: "المراسلات",
                      dark: dark,
                    ),
                    _buildNavItem(
                      index: 3,
                      icon: Icons.grid_view_rounded,
                      outlineIcon: Icons.grid_view_outlined,
                      label: "المزيد",
                      dark: dark,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData outlineIcon,
    required String label,
    required bool dark,
    int? badgeCount,
  }) {
    final bool isSelected = currentIndex == index;
    final Color activeColor = dark ? Colors.white : const Color(0xFF111827);
    final Color inactiveColor = dark ? const Color(0xFFC4D1DC) : const Color(0xFF374151);
    final Color itemColor = isSelected ? activeColor : inactiveColor;
    final Color badgeColor = dark ? const Color(0xFF8FB3A4) : const Color(0xFF628E7A);

    return Expanded(
      child: InkWell(
        onTap: () => onTabSelected(index),
        borderRadius: BorderRadius.circular(24),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  isSelected ? icon : outlineIcon,
                  size: 23,
                  color: itemColor,
                ),
                if (badgeCount != null && badgeCount > 0)
                  Positioned(
                    top: -4,
                    right: -7,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: badgeColor,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Center(
                        child: Text(
                          badgeCount.toString(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: dark ? const Color(0xFF0D1B2A) : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: WadiqTypography.caption.copyWith(
                color: itemColor,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCenterActionButton({required bool dark}) {
    final Color accentGreen = dark ? const Color(0xFFD6E2EC) : const Color(0xFF628E7A);

    return Expanded(
      child: Center(
        child: InkWell(
          onTap: onCreatePressed,
          borderRadius: BorderRadius.circular(24),
          child: dark
              ? const SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(
                    Icons.add_rounded,
                    color: Color(0xFFD6E2EC),
                    size: 28,
                  ),
                )
              : Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                    border: Border.all(color: accentGreen.withValues(alpha: 0.65), width: 1.25),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    color: accentGreen,
                    size: 22,
                  ),
                ),
        ),
      ),
    );
  }
}
