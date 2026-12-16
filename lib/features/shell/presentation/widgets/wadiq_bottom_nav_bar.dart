import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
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
        ? const Color(0xFF0E1D2C).withValues(alpha: 0.28)
        : Colors.white.withValues(alpha: 0.42);
    final borderColor = dark
        ? const Color(0xFF8FB3A4).withValues(alpha: 0.36)
        : const Color(0xFF628E7A).withValues(alpha: 0.38);
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        color: Colors.transparent,
        padding: EdgeInsets.fromLTRB(
          18,
          4,
          18,
          bottomInset > 0 ? bottomInset + 6 : 12,
        ),
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(34),
            boxShadow: [
              BoxShadow(
                color: dark
                    ? Colors.black.withValues(alpha: 0.24)
                    : Colors.black.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(34),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                decoration: BoxDecoration(
                  color: capsuleBg,
                  borderRadius: BorderRadius.circular(34),
                  border: Border.all(color: borderColor, width: 1.15),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildNavItem(
                      index: 0,
                      icon: Icons.explore_rounded,
                      outlineIcon: Icons.explore_outlined,
                      label: "المجتمع",
                      dark: dark,
                    ),
                    _buildCenterActionButton(dark: dark),
                    _buildNavItem(
                      index: 1,
                      icon: Icons.chat_bubble_rounded,
                      outlineIcon: Icons.chat_bubble_outline_rounded,
                      label: "المراسلات",
                      dark: dark,
                    ),
                    _buildProfileNavItem(
                      index: 2,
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

  Widget _buildProfileNavItem({
    required int index,
    required String label,
    required bool dark,
  }) {
    final bool isSelected = currentIndex == index;
    final user = AuthService.instance.currentUser;
    final Color activeColor = dark ? Colors.white : const Color(0xFF111827);
    final Color inactiveColor = dark ? const Color(0xFFC4D1DC) : const Color(0xFF374151);
    final String firstChar = user.fullName.isNotEmpty ? user.fullName[0] : 'و';

    return Expanded(
      child: InkWell(
        onTap: () => onTabSelected(index),
        borderRadius: BorderRadius.circular(24),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(1.8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? activeColor : Colors.white.withValues(alpha: 0.75),
                      width: isSelected ? 2.0 : 1.4,
                    ),
                  ),
                  child: WadiqAvatar(
                    fallbackInitial: firstChar,
                    avatarUrl: user.avatarUrl,
                    radius: 11,
                  ),
                ),
                Positioned(
                  bottom: -1,
                  left: -1,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF3040),
                      shape: BoxShape.circle,
                      border: Border.all(color: dark ? const Color(0xFF0E1D2C) : Colors.white, width: 1.2),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: WadiqTypography.caption.copyWith(
                fontSize: 10.5,
                color: isSelected ? activeColor : inactiveColor,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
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
