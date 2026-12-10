import 'package:flutter/material.dart';
import '../widgets/wadiq_bottom_nav_bar.dart';
import '../widgets/create_modal_sheet.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../../../feed/presentation/screens/feed_screen.dart';
import '../../../reels/presentation/screens/reels_screen.dart';
import '../../../chat/presentation/screens/chat_list_screen.dart';
import '../../../more/presentation/screens/more_screen.dart';
import '../../../creation/presentation/screens/facebook_post_composer_screen.dart';
import '../../../creation/presentation/screens/tiktok_camera_screen.dart';
import '../../../creation/presentation/widgets/creation_permission_sheet.dart';
import '../../../../core/services/update_service.dart';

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
    if (Uri.base.queryParameters['overlay'] != '0') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        UpdateService.instance.checkForUpdate(context, silent: true);
      });
    }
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
    final bool navDark = _currentTabIndex == 1 ? true : _isDarkMode;
    final Color scaffoldBg = _currentTabIndex == 1
        ? Colors.black
        : (_isDarkMode ? const Color(0xFF0D1B2A) : Colors.white);

    return Scaffold(
      backgroundColor: scaffoldBg,
      extendBody: true,
      body: IndexedStack(
        index: _currentTabIndex,
        children: [
          const FeedScreen(),
          ReelsScreen(
            isActive: _currentTabIndex == 1,
            onBackPressed: () => _onTabSelected(0),
          ),
          ChatListScreen(initialDarkMode: widget.initialDarkMode),
          const MoreScreen(),
        ],
      ),
      // Hide bottom navigation bar on Reels tab (_currentTabIndex == 1)
      bottomNavigationBar: _currentTabIndex == 1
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
