import 'package:flutter/material.dart';
import '../widgets/wadiq_bottom_nav_bar.dart';
import '../widgets/create_modal_sheet.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../../../community/presentation/screens/community_screen.dart';
import '../../../search/presentation/screens/search_screen.dart';
import '../../../chat/presentation/screens/chat_list_screen.dart';
import '../../../more/presentation/screens/more_screen.dart';
import '../../../creation/presentation/screens/facebook_post_composer_screen.dart';
import '../../../creation/presentation/screens/tiktok_camera_screen.dart';
import '../../../creation/presentation/widgets/creation_permission_sheet.dart';

class MainShellScreen extends StatefulWidget {
  final int initialTabIndex;
  final bool? initialDarkMode;

  const MainShellScreen({
    super.key,
    this.initialTabIndex = 0,
    this.initialDarkMode,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _currentTabIndex;
  bool _isCommunityReelsActive = false;

  bool get _isDarkMode {
    if (widget.initialDarkMode != null) return widget.initialDarkMode!;
    final uri = Uri.base;
    if (uri.queryParameters.containsKey('theme')) {
      return uri.queryParameters['theme'] != 'light';
    }
    return AuthSessionTheme.isDarkMode;
  }

  @override
  void initState() {
    super.initState();
    final tabParam = int.tryParse(Uri.base.queryParameters['tab'] ?? '');
    _currentTabIndex = (tabParam ?? widget.initialTabIndex).clamp(0, 3);
  }

  void _onTabSelected(int index) {
    setState(() {
      _currentTabIndex = index;
    });
  }

  void _onTriggerCreate() {
    CreationPermissionsSheet.showIfNeeded(
      context,
      onProceed: _openCreateSheet,
    );
  }

  void _openCreateSheet() {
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
  }

  @override
  Widget build(BuildContext context) {
    final bool hideNavForReels = _currentTabIndex == 0 && _isCommunityReelsActive;
    final bool navDark = hideNavForReels ? true : _isDarkMode;
    final Color scaffoldBg = hideNavForReels
        ? Colors.black
        : (_isDarkMode ? const Color(0xFF0D1B2A) : Colors.white);

    return Scaffold(
      backgroundColor: scaffoldBg,
      extendBody: true,
      body: IndexedStack(
        index: _currentTabIndex,
        children: [
          CommunityScreen(
            isTabActive: _currentTabIndex == 0,
            onReelsModeChanged: (isReels) {
              if (_isCommunityReelsActive != isReels) {
                setState(() => _isCommunityReelsActive = isReels);
              }
            },
          ),
          const SearchScreen(),
          ChatListScreen(initialDarkMode: widget.initialDarkMode),
          const MoreScreen(),
        ],
      ),
      bottomNavigationBar: hideNavForReels
          ? null
          : WadiqBottomNavBar(
              currentIndex: _currentTabIndex,
              onTabSelected: _onTabSelected,
              onCreatePressed: _onTriggerCreate,
              isDarkMode: navDark,
            ),
    );
  }
}
