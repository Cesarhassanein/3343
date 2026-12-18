import 'dart:ui';
import 'package:flutter/material.dart';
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
        ? const Color(0xFF1A2836).withValues(alpha: 0.34)
        : Colors.white.withValues(alpha: 0.45);
    final borderColor = dark
        ? Colors.white.withValues(alpha: 0.22)
        : const Color(0xFF628E7A).withValues(alpha: 0.35);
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
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                decoration: BoxDecoration(
                  color: capsuleBg,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: borderColor, width: 1.0),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildNavItem(
                      index: 0,
                      icon: Icons.home_rounded,
                      outlineIcon: Icons.home_outlined,
                      label: "الرئيسية",
                      dark: dark,
                    ),
                    _buildNavItem(
                      index: 1,
                      icon: Icons.search_rounded,
                      outlineIcon: Icons.search_rounded,
                      label: "البحث",
                      dark: dark,
                    ),
                    _buildNavItem(
                      index: 2,
                      icon: Icons.chat_bubble_rounded,
                      outlineIcon: Icons.chat_bubble_outline_rounded,
                      label: "المراسلات",
                      dark: dark,
                    ),
                    _buildNavItem(
                      index: 3,
                      icon: Icons.person_rounded,
                      outlineIcon: Icons.person_outline_rounded,
                      label: "البروفايل",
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
  }) {
    final bool isSelected = currentIndex == index;
    final Color activeColor = dark ? Colors.white : const Color(0xFF111827);
    final Color inactiveColor = dark ? Colors.white.withValues(alpha: 0.78) : const Color(0xFF374151);

    return GestureDetector(
      onTap: () => onTabSelected(index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 16 : 14,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? (dark ? Colors.white.withValues(alpha: 0.16) : Colors.black.withValues(alpha: 0.08))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          border: isSelected
              ? Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.0)
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? icon : outlineIcon,
              color: isSelected ? activeColor : inactiveColor,
              size: 23,
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: activeColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
