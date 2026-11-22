import 'package:flutter/material.dart';
import '../widgets/wadiq_bottom_nav_bar.dart';
import '../widgets/create_modal_sheet.dart';
import '../../../feed/presentation/screens/feed_screen.dart';
import '../../../reels/presentation/screens/reels_screen.dart';
import '../../../chat/presentation/screens/chat_list_screen.dart';
import '../../../more/presentation/screens/more_screen.dart';
import '../../../creation/presentation/screens/facebook_post_composer_screen.dart';
import '../../../creation/presentation/screens/tiktok_camera_screen.dart';
import '../../../creation/presentation/widgets/creation_permission_sheet.dart';
import '../../../../core/services/update_service.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _currentTabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UpdateService.instance.checkForUpdate(context, silent: true);
    });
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
    return Scaffold(
      body: IndexedStack(
        index: _currentTabIndex,
        children: [
          const FeedScreen(),
          ReelsScreen(isActive: _currentTabIndex == 1),
          const ChatListScreen(),
          const MoreScreen(),
        ],
      ),
      bottomNavigationBar: WadiqBottomNavBar(
        currentIndex: _currentTabIndex,
        onTabSelected: _onTabSelected,
        onCreatePressed: _onTriggerCreate,
      ),
    );
  }
}
