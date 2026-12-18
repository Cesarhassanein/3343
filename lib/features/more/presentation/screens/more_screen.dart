import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/post_service.dart';
import '../../../../core/services/reel_service.dart';
import '../../../../core/services/story_service.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import '../../../profile/presentation/screens/user_profile_screen.dart';
import '../../../feed/presentation/screens/saved_posts_screen.dart';
import '../../../notifications/presentation/screens/notifications_screen.dart';
import '../../../settings/presentation/screens/settings_screen.dart';
import '../../../settings/presentation/screens/security_sessions_screen.dart';
import '../../../shell/presentation/widgets/create_modal_sheet.dart';
import '../../../creation/presentation/screens/facebook_post_composer_screen.dart';
import '../../../creation/presentation/screens/tiktok_camera_screen.dart';
import '../../../creation/presentation/widgets/creation_permission_sheet.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  int _selectedContentTab = 0; // 0: منشورات, 1: ريلز, 2: إعادة نشر, 3: المحفوظات
  List<PostModel> _myPosts = [];
  List<PostModel> _savedPosts = [];
  List<PostModel> _repostedPosts = [];
  List<ReelModel> _myReels = [];
  int _followingCount = 0;

  final List<Map<String, dynamic>> _upcomingStudyFeatures = [
    {
      'id': 'browse_challenges',
      'title': 'التحديات الدراسية',
      'badge': 'أثناء التصفح ⏱️',
      'shortDesc': 'حل مسائل سريعة أثناء التصفح لدمج الدراسة بالتسلية',
      'icon': Icons.timer_outlined,
      'color': const Color(0xFFFF9E00),
    },
    {
      'id': 'how_to_study',
      'title': 'كيف تدرس؟',
      'badge': 'ابدأ الآن 🧠',
      'shortDesc': 'اختبار ذكي يحدد أسلوب دراستك الأنسب من بين 4 طرق',
      'icon': Icons.psychology_rounded,
      'color': const Color(0xFF8B5CF6),
    },
    {
      'id': 'qa_bank',
      'title': 'أسئلة وأجوبة',
      'badge': 'بنك أسئلة ❓',
      'shortDesc': 'حدد موضوعك لتحصل على أسئلة مخصصة تقيس فهمك',
      'icon': Icons.help_outline_rounded,
      'color': const Color(0xFF06B6D4),
    },
    {
      'id': 'explain_question',
      'title': 'شرح سؤال + موضوع',
      'badge': 'تحليل وتصحيح ✍️',
      'shortDesc': 'شرح وتصحيح إجابتك وتحديد نقاط الضعف وسد الثغرات',
      'icon': Icons.draw_rounded,
      'color': const Color(0xFF10B981),
    },
    {
      'id': 'teachers_directory',
      'title': 'المدرسون والتقييمات',
      'badge': 'تقييمات شفافة 👨‍🏫',
      'shortDesc': 'استعراض الأساتذة مع تقييمات الطلاب والإيجابيات والسلبيات',
      'icon': Icons.school_outlined,
      'color': const Color(0xFFEC4899),
    },
    {
      'id': 'mind_maps',
      'title': 'الخرائط الذهنية',
      'badge': 'توليد ذكي 🗺️',
      'shortDesc': 'خرائط ذهنية مرئية لربط الأفكار وتسهيل الحفظ والمراجعة',
      'icon': Icons.account_tree_rounded,
      'color': const Color(0xFF3B82F6),
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await StoryService.instance.ensureLoaded();
    final user = AuthService.instance.currentUser;
    final allPosts = await PostService.instance.fetchPosts();
    final myPosts = allPosts.where((p) => p.authorUsername.toLowerCase() == user.username.toLowerCase()).toList();
    final saved = PostService.instance.fetchSavedPosts(allPosts);
    final reposted = allPosts.where((p) => p.isReposted).toList();
    final myReels = await ReelService.instance.fetchReelsByUser(user.username);
    final following = PostService.instance.followedUsernames.length;

    if (mounted) {
      setState(() {
        _myPosts = myPosts;
        _savedPosts = saved;
        _repostedPosts = reposted;
        _myReels = myReels;
        _followingCount = following;
      });
    }
  }

  void _openCreateMenu() {
    CreationPermissionsSheet.showIfNeeded(
      context,
      onProceed: () {
        CreateModalSheet.show(
          context,
          onStoryTap: () => _openStoryComposer(isHighlight: false),
          onReelTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TikTokCameraScreen(isStoryMode: false)),
            ).then((_) => _loadData());
          },
          onPostTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const FacebookPostComposerScreen()),
            ).then((_) => _loadData());
          },
        );
      },
    );
  }

  Future<void> _openStoryComposer({bool isHighlight = false}) async {
    final textCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    Uint8List? pickedImage;
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: WadiqColors.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  MediaQuery.of(ctx).viewInsets.bottom + 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: WadiqColors.surfaceBorder,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isHighlight ? 'إضافة إلى أبرز القصص' : 'إضافة قصة (حالة 24 ساعة)',
                      style: WadiqTypography.titleMedium.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    if (isHighlight) ...[
                      TextField(
                        controller: titleCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'عنوان القصة المثبتة (مثال: يوميات الجامعة)',
                          hintStyle: const TextStyle(color: WadiqColors.textSecondary, fontSize: 13),
                          filled: true,
                          fillColor: WadiqColors.obsidianBlack,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: textCtrl,
                      maxLines: 3,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'اكتب حالتك أو شارك لحظتك الآن...',
                        hintStyle: const TextStyle(color: WadiqColors.textSecondary, fontSize: 13),
                        filled: true,
                        fillColor: WadiqColors.obsidianBlack,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picker = ImagePicker();
                            final img = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
                            if (img != null) {
                              final bytes = await img.readAsBytes();
                              setModalState(() => pickedImage = bytes);
                            }
                          },
                          icon: const Icon(Icons.image_outlined, color: WadiqColors.primaryAmber),
                          label: Text(
                            pickedImage == null ? 'إرفاق صورة' : 'تم اختيار الصورة ✓',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (textCtrl.text.trim().isEmpty && pickedImage == null) return;
                                  setModalState(() => saving = true);
                                  await StoryService.instance.addStory(
                                    text: textCtrl.text,
                                    imageBytes: pickedImage,
                                    isHighlight: isHighlight,
                                    highlightTitle: titleCtrl.text,
                                  );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    setState(() {});
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('تم نشر القصة بنجاح ✓'),
                                        backgroundColor: WadiqColors.primaryAmber,
                                      ),
                                    );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: WadiqColors.primaryAmber,
                            foregroundColor: Colors.black,
                          ),
                          child: saving
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Text('نشر القصة'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openStoryViewer(List<StoryModel> stories, int initialIndex) {
    if (stories.isEmpty) {
      _openStoryComposer(isHighlight: false);
      return;
    }
    int idx = initialIndex.clamp(0, stories.length - 1);
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.94),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dCtx, setDialogState) {
            final s = stories[idx];
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                backgroundColor: Colors.black,
                body: SafeArea(
                  child: Stack(
                    children: [
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (s.mediaUrl != null && s.mediaUrl!.isNotEmpty)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(18),
                                    child: Image.network(s.mediaUrl!, fit: BoxFit.contain),
                                  ),
                                ),
                              ),
                            if (s.text.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  s.text,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Positioned(
                        top: 12,
                        left: 16,
                        right: 16,
                        child: Row(
                          children: [
                            WadiqAvatar(
                              fallbackInitial: s.authorName.isNotEmpty ? s.authorName[0] : 'و',
                              avatarUrl: s.authorAvatar,
                              radius: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                s.highlightTitle?.isNotEmpty == true ? s.highlightTitle! : '@${s.authorUsername}',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                              onPressed: () async {
                                await StoryService.instance.deleteStory(s.id);
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) setState(() {});
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded, color: Colors.white),
                              onPressed: () => Navigator.pop(ctx),
                            ),
                          ],
                        ),
                      ),
                      if (stories.length > 1) ...[
                        Positioned(
                          right: 8,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: IconButton(
                              icon: const Icon(Icons.chevron_right_rounded, color: Colors.white70, size: 34),
                              onPressed: idx > 0 ? () => setDialogState(() => idx--) : null,
                            ),
                          ),
                        ),
                        Positioned(
                          left: 8,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: IconButton(
                              icon: const Icon(Icons.chevron_left_rounded, color: Colors.white70, size: 34),
                              onPressed: idx < stories.length - 1 ? () => setDialogState(() => idx++) : null,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Menu triggered by the 3-line (≡) button on the top-left of Profile:
  /// Contains Settings, Security & Sessions, Saved Posts, Wadiq Smart Tools (blurred قريباً), and Logout.
  void _openProfileSideMenu() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: WadiqColors.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
            maxChildSize: 0.92,
            minChildSize: 0.5,
            builder: (_, scrollCtrl) {
              return ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: WadiqColors.surfaceBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('القائمة والإعدادات', style: WadiqTypography.titleLarge),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: WadiqColors.obsidianBlack,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: WadiqColors.surfaceBorder),
                    ),
                    child: Column(
                      children: [
                        _buildMenuTile(
                          icon: Icons.settings_outlined,
                          title: 'الإعدادات والخصوصية',
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
                          },
                        ),
                        const Divider(color: WadiqColors.surfaceBorder, height: 1, indent: 52),
                        _buildMenuTile(
                          icon: Icons.security_rounded,
                          title: 'الأمان وإدارة الجلسات',
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const SecuritySessionsScreen()));
                          },
                        ),
                        const Divider(color: WadiqColors.surfaceBorder, height: 1, indent: 52),
                        _buildMenuTile(
                          icon: Icons.bookmark_outline_rounded,
                          title: 'المحفوظات (${_savedPosts.length})',
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const SavedPostsScreen()))
                                .then((_) => _loadData());
                          },
                        ),
                        const Divider(color: WadiqColors.surfaceBorder, height: 1, indent: 52),
                        _buildMenuTile(
                          icon: Icons.logout_rounded,
                          title: 'تسجيل الخروج',
                          iconColor: Colors.redAccent,
                          textColor: Colors.redAccent,
                          onTap: () async {
                            Navigator.pop(ctx);
                            await AuthService.instance.logout();
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Text(
                        'أدوات ودق التعليمية الذكية 📚🚀',
                        style: WadiqTypography.titleMedium.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: WadiqColors.primaryAmber.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: WadiqColors.primaryAmber.withValues(alpha: 0.45)),
                        ),
                        child: const Text(
                          'قريباً',
                          style: TextStyle(color: WadiqColors.primaryAmber, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(sigmaX: 5.5, sigmaY: 5.5),
                          child: AbsorbPointer(
                            child: Opacity(
                              opacity: 0.65,
                              child: GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _upcomingStudyFeatures.length,
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisSpacing: 10,
                                  crossAxisSpacing: 10,
                                  childAspectRatio: 1.28,
                                ),
                                itemBuilder: (_, index) => _buildStudyFeatureCard(_upcomingStudyFeatures[index]),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                        decoration: BoxDecoration(
                          color: WadiqColors.cardSurface.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: WadiqColors.primaryAmber, width: 1.4),
                        ),
                        child: const Text(
                          'قريباً',
                          style: TextStyle(color: WadiqColors.primaryAmber, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildMenuTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color iconColor = WadiqColors.primaryAmber,
    Color textColor = Colors.white,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: iconColor, size: 22),
      title: Text(title, style: TextStyle(color: textColor, fontWeight: FontWeight.w600, fontSize: 14)),
      trailing: const Icon(Icons.chevron_left_rounded, color: WadiqColors.textSecondary, size: 20),
    );
  }

  Widget _buildStudyFeatureCard(Map<String, dynamic> feat) {
    final color = feat['color'] as Color;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: WadiqColors.obsidianBlack,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(feat['icon'] as IconData, color: color, size: 22),
          Text(
            feat['title'].toString(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
          ),
          Text(
            feat['shortDesc'].toString(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: WadiqColors.textSecondary, fontSize: 10.5),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final avatarLetter = user.fullName.isNotEmpty ? user.fullName[0] : 'و';
    final activeStories = StoryService.instance.getUserActiveStories(user.username);
    final highlights = StoryService.instance.getUserHighlights(user.username);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: WadiqColors.obsidianBlack,
        body: Container(
          color: WadiqColors.obsidianBlack,
          child: SafeArea(
            child: RefreshIndicator(
              onRefresh: _loadData,
              color: WadiqColors.primaryAmber,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // 1. Top Instagram-style Bar: [+] on right | @username ⌄ | [🔔] [≡] on left
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                      child: Row(
                        children: [
                          _buildCircleIconButton(
                            icon: Icons.add_rounded,
                            onTap: _openCreateMenu,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    '@${user.username}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white70, size: 20),
                              ],
                            ),
                          ),
                          _buildCircleIconButton(
                            icon: Icons.notifications_none_rounded,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                              );
                            },
                          ),
                          const SizedBox(width: 8),
                          _buildCircleIconButton(
                            icon: Icons.menu_rounded,
                            onTap: _openProfileSideMenu,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2. Profile Avatar (+ Story badge) + Stats Row
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              GestureDetector(
                                onTap: () => _openStoryViewer(activeStories, 0),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: activeStories.isNotEmpty
                                              ? WadiqColors.primaryAmber
                                              : Colors.white.withValues(alpha: 0.85),
                                          width: 1.8,
                                        ),
                                      ),
                                      child: WadiqAvatar(
                                        fallbackInitial: avatarLetter,
                                        avatarUrl: user.avatarUrl,
                                        radius: 36,
                                      ),
                                    ),
                                    Positioned(
                                      bottom: 0,
                                      left: 0,
                                      child: GestureDetector(
                                        onTap: () => _openStoryComposer(isHighlight: false),
                                        child: Container(
                                          width: 24,
                                          height: 24,
                                          decoration: BoxDecoration(
                                            color: WadiqColors.primaryAmber,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: WadiqColors.obsidianBlack, width: 1.8),
                                          ),
                                          child: const Icon(Icons.add_rounded, size: 15, color: Colors.black),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                                  children: [
                                    _buildStatColumn(_myPosts.length.toString(), 'منشوراتي'),
                                    _buildStatColumn(user.followersCount.toString(), 'المتابعين'),
                                    _buildStatColumn(_followingCount.toString(), 'أتابعهم'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            user.fullName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (user.bio != null && user.bio!.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              user.bio!,
                              style: const TextStyle(color: WadiqColors.textSecondary, fontSize: 13),
                            ),
                          ],
                          const SizedBox(height: 14),

                          // 3. Edit Profile & Share Profile Buttons
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => UserProfileScreen(
                                          name: user.fullName,
                                          role: user.role,
                                          avatarChar: avatarLetter,
                                          handle: '@${user.username}',
                                          avatarUrl: user.avatarUrl,
                                        ),
                                      ),
                                    ).then((_) => _loadData());
                                  },
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                  ),
                                  child: const Text(
                                    'تعديل الملف الشخصي',
                                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () async {
                                    await Clipboard.setData(ClipboardData(text: 'https://3343-rosy.vercel.app/@${user.username}'));
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('تم نسخ رابط الملف الشخصي ✓'),
                                        backgroundColor: WadiqColors.primaryAmber,
                                      ),
                                    );
                                  },
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                  ),
                                  child: const Text(
                                    'مشاركة الملف الشخصي',
                                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // 4. أبرز القصص (Stories / Highlights)
                          const Text(
                            'أبرز القصص',
                            style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 88,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                GestureDetector(
                                  onTap: () => _openStoryComposer(isHighlight: true),
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 58,
                                        height: 58,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.white.withValues(alpha: 0.65), width: 1.4),
                                          color: Colors.white.withValues(alpha: 0.06),
                                        ),
                                        child: const Icon(Icons.add_rounded, color: Colors.white, size: 26),
                                      ),
                                      const SizedBox(height: 6),
                                      const Text('جديد', style: TextStyle(color: Colors.white70, fontSize: 12)),
                                    ],
                                  ),
                                ),
                                ...highlights.asMap().entries.map((entry) {
                                  final idx = entry.key;
                                  final h = entry.value;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 14),
                                    child: GestureDetector(
                                      onTap: () => _openStoryViewer(highlights, idx),
                                      child: Column(
                                        children: [
                                          Container(
                                            width: 58,
                                            height: 58,
                                            padding: const EdgeInsets.all(2),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(color: Colors.white.withValues(alpha: 0.75), width: 1.4),
                                            ),
                                            child: ClipOval(
                                              child: h.mediaUrl != null && h.mediaUrl!.isNotEmpty
                                                  ? Image.network(h.mediaUrl!, fit: BoxFit.cover)
                                                  : Container(
                                                      color: Colors.white.withValues(alpha: 0.08),
                                                      alignment: Alignment.center,
                                                      child: Text(
                                                        h.text.isNotEmpty ? h.text[0] : '★',
                                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                                      ),
                                                    ),
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          SizedBox(
                                            width: 60,
                                            child: Text(
                                              h.highlightTitle?.isNotEmpty == true ? h.highlightTitle! : 'قصة',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                                ...List.generate(
                                  (3 - highlights.length).clamp(0, 3),
                                  (_) => Padding(
                                    padding: const EdgeInsets.only(right: 14),
                                    child: GestureDetector(
                                      onTap: () => _openStoryComposer(isHighlight: true),
                                      child: Column(
                                        children: [
                                          Container(
                                            width: 58,
                                            height: 58,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.1),
                                              color: Colors.transparent,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          const SizedBox(height: 14),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 5. 4-Icon Content Switcher Bar
                  SliverToBoxAdapter(
                    child: Container(
                      margin: const EdgeInsets.only(top: 10),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.14), width: 0.8),
                        ),
                      ),
                      child: Row(
                        children: [
                          _buildContentTabIcon(0, Icons.grid_view_outlined),
                          _buildContentTabIcon(1, Icons.movie_creation_outlined),
                          _buildContentTabIcon(2, Icons.repeat_rounded),
                          _buildContentTabIcon(3, Icons.person_pin_outlined),
                        ],
                      ),
                    ),
                  ),

                  // 6. Content Grid / Empty State
                  _buildSelectedTabSliver(),
                  const SliverToBoxAdapter(child: SizedBox(height: 95)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCircleIconButton({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.45), width: 1),
          color: Colors.white.withValues(alpha: 0.06),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }

  Widget _buildStatColumn(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildContentTabIcon(int index, IconData icon) {
    final selected = _selectedContentTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedContentTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? Colors.white : Colors.transparent,
                width: 2.0,
              ),
            ),
          ),
          child: Icon(
            icon,
            color: selected ? Colors.white : Colors.white54,
            size: 22,
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedTabSliver() {
    if (_selectedContentTab == 1) {
      if (_myReels.isEmpty) {
        return _buildEmptySliver('لا توجد مقاطع ريلز بعد');
      }
      return SliverGrid(
        delegate: SliverChildBuilderDelegate(
          (_, i) => Container(
            margin: const EdgeInsets.all(1.5),
            color: WadiqColors.cardSurface,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      _myReels[i].caption ?? 'ريلز',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                ),
                const Positioned(
                  top: 6,
                  left: 6,
                  child: Icon(Icons.play_arrow_rounded, color: WadiqColors.primaryAmber, size: 20),
                ),
              ],
            ),
          ),
          childCount: _myReels.length,
        ),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3),
      );
    }

    final list = _selectedContentTab == 0
        ? _myPosts
        : _selectedContentTab == 2
            ? _repostedPosts
            : _savedPosts;

    if (list.isEmpty) {
      final msg = _selectedContentTab == 0
          ? 'لا توجد منشورات بعد'
          : _selectedContentTab == 2
              ? 'لا توجد إعادة نشر بعد'
              : 'لا توجد محفوظات بعد';
      return _buildEmptySliver(msg);
    }

    return SliverGrid(
      delegate: SliverChildBuilderDelegate(
        (_, i) {
          final p = list[i];
          final hasImage = p.mediaUrls.isNotEmpty;
          return Container(
            margin: const EdgeInsets.all(1.5),
            color: WadiqColors.cardSurface,
            child: hasImage
                ? Image.network(p.mediaUrls.first, fit: BoxFit.cover)
                : Padding(
                    padding: const EdgeInsets.all(8),
                    child: Center(
                      child: Text(
                        p.content,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 11.5),
                      ),
                    ),
                  ),
          );
        },
        childCount: list.length,
      ),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3),
    );
  }

  Widget _buildEmptySliver(String text) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Text(text, style: const TextStyle(color: WadiqColors.textSecondary, fontSize: 14)),
        ),
      ),
    );
  }
}
