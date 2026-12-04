import 'package:flutter/material.dart';
import '../../../chat/presentation/widgets/chat_wallpapers.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/post_service.dart';
import '../../../profile/presentation/screens/user_profile_screen.dart';
import '../../../study/presentation/screens/study_screen.dart';
import '../../../study/presentation/screens/ai_tutor_screen.dart';
import '../../../feed/presentation/screens/saved_posts_screen.dart';
import '../../../notifications/presentation/screens/notifications_screen.dart';
import '../../../settings/presentation/screens/settings_screen.dart';
import '../../../../core/services/update_service.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import 'all_screens_catalog_screen.dart';
import '../../../study/presentation/screens/how_to_study_screen.dart';


class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  int _postsCount = 0;
  int _savedCount = 0;
  int _followingCount = 0;

  final List<Map<String, dynamic>> _upcomingStudyFeatures = [
    {
      'id': 'browse_challenges',
      'title': 'التحديات الدراسية',
      'badge': 'أثناء التصفح ⏱️',
      'shortDesc': 'حل مسائل سريعة أثناء التصفح لدمج الدراسة بالتسلية',
      'fullDesc': 'أثناء تصفح التطبيق، تظهر للطالب قائمة تحتوي على مسألة أو سؤال دراسي عليه حلّه حتى يتمكن من مواصلة التصفح. الهدف هو دمج الدراسة مع الاستخدام اليومي للتطبيق بطريقة ممتعة وتفاعلية.',
      'icon': Icons.timer_outlined,
      'color': const Color(0xFFFF9E00),
    },
    {
      'id': 'how_to_study',
      'title': 'كيف تدرس؟',
      'badge': 'ابدأ الآن 🧠',
      'shortDesc': 'اختبار ذكي يحدد أسلوب دراستك الأنسب من بين 4 طرق',
      'fullDesc': 'لكل شخص طريقة مختلفة في استيعاب المعلومات. لذلك نعمل على إضافة اختبار يحدد أسلوب الدراسة الأنسب للطالب، من خلال أربع طرق دراسية مختلفة، ليحصل في النهاية على الطريقة التي تناسبه.',
      'icon': Icons.psychology_rounded,
      'color': const Color(0xFF8B5CF6),
    },
    {
      'id': 'qa_bank',
      'title': 'أسئلة وأجوبة',
      'badge': 'بنك أسئلة ❓',
      'shortDesc': 'حدد موضوعك لتحصل على أسئلة مخصصة تقيس فهمك',
      'fullDesc': 'يحدد الطالب الموضوع الذي يريد دراسته، ليحصل على مجموعة من الأسئلة المخصصة لذلك الموضوع، مع إمكانية اختبار نفسه وقياس مدى فهمه.',
      'icon': Icons.help_outline_rounded,
      'color': const Color(0xFF06B6D4),
    },
    {
      'id': 'explain_question',
      'title': 'شرح سؤال + موضوع',
      'badge': 'تحليل وتصحيح ✍️',
      'shortDesc': 'شرح وتصحيح إجابتك وتحديد نقاط الضعف وسد الثغرات',
      'fullDesc': 'يستطيع الطالب إدخال سؤال أو موضوع معين، لتقوم الأداة بشرحه ومساعدته على الحل، وتصحيح إجابته، وتحديد نقاط الضعف والثغرات لديه، واقتراح أفضل طريقة لفهم الموضوع.',
      'icon': Icons.draw_rounded,
      'color': const Color(0xFF10B981),
    },
    {
      'id': 'teachers_directory',
      'title': 'المدرسون والتقييمات',
      'badge': 'تقييمات شفافة 👨‍🏫',
      'shortDesc': 'استعراض الأساتذة مع تقييمات الطلاب والإيجابيات والسلبيات',
      'fullDesc': 'قسم خاص يعرض المدرسين المسجلين في المنصة، مع تقييمات الطلاب وآرائهم، والإيجابيات والسلبيات لكل مدرس. بهذه الطريقة يستطيع الطالب اختيار المدرس المناسب له، وفي الوقت نفسه يحصل المدرس على ملاحظات تساعده على تطوير أسلوبه وتحسين نقاط الضعف.',
      'icon': Icons.school_outlined,
      'color': const Color(0xFFEC4899),
    },
    {
      'id': 'mind_maps',
      'title': 'الخرائط الذهنية',
      'badge': 'توليد ذكي 🗺️',
      'shortDesc': 'خرائط ذهنية مرئية لربط الأفكار وتسهيل الحفظ والمراجعة',
      'fullDesc': 'إنشاء وعرض خرائط ذهنية مخصصة لأي موضوع يختاره الطالب، تساعده على تنظيم المعلومات وربط الأفكار وتسهيل الحفظ والمراجعة.',
      'icon': Icons.account_tree_rounded,
      'color': const Color(0xFF3B82F6),
    },
  ];

  void _showStudyFeaturePreviewSheet(Map<String, dynamic> feat) {
    final TextEditingController feedbackController = TextEditingController();
    String selectedReaction = 'فكرة ممتازة 🔥';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141920),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final color = feat['color'] as Color;
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: WadiqColors.surfaceBorder,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: color.withValues(alpha: 0.4)),
                          ),
                          child: Icon(feat['icon'] as IconData, color: color, size: 28),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      feat['title'] as String,
                                      style: WadiqTypography.titleMedium.copyWith(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 17,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      feat['badge'] as String,
                                      style: TextStyle(
                                        color: color,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'ميزة تعليمية قادمة إلى ودق 🚀',
                                style: WadiqTypography.caption.copyWith(
                                  color: WadiqColors.primaryAmber,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0C1015),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: WadiqColors.surfaceBorder),
                      ),
                      child: Text(
                        feat['fullDesc'] as String,
                        style: WadiqTypography.bodyMedium.copyWith(
                          color: WadiqColors.textSecondary,
                          height: 1.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'ما تقييمك لهذه الميزة؟ شاركنا رأيك:',
                      style: WadiqTypography.titleMedium.copyWith(fontSize: 13.5, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        'فكرة ممتازة 🔥',
                        'مفيدة جداً 👍',
                        'أحتاجها بشدة 💡',
                        'تحتاج تطوير ⚙️',
                      ].map((reaction) {
                        final isSel = selectedReaction == reaction;
                        return ChoiceChip(
                          label: Text(
                            reaction,
                            style: TextStyle(
                              color: isSel ? Colors.white : WadiqColors.textSecondary,
                              fontFamily: 'Cairo',
                              fontSize: 12,
                              fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          selected: isSel,
                          selectedColor: color.withValues(alpha: 0.35),
                          backgroundColor: const Color(0xFF0C1015),
                          side: BorderSide(
                            color: isSel ? color : WadiqColors.surfaceBorder,
                          ),
                          onSelected: (val) {
                            if (val) setModalState(() => selectedReaction = reaction);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: feedbackController,
                      maxLines: 2,
                      textAlign: TextAlign.right,
                      style: const TextStyle(color: Colors.white, fontFamily: 'Cairo', fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'اكتب اقتراحك أو كيف تحب أن تعمل هذه الميزة...',
                        hintStyle: TextStyle(color: WadiqColors.textMuted, fontSize: 12, fontFamily: 'Cairo'),
                        filled: true,
                        fillColor: const Color(0xFF0C1015),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: WadiqColors.surfaceBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: WadiqColors.surfaceBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: color),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFF141920),
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: color.withValues(alpha: 0.5)),
                              ),
                              content: Row(
                                children: [
                                  Icon(Icons.check_circle_rounded, color: color, size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'شكراً لتقييمك لميزة "${feat['title']}"! سنأخذ رأيك بعين الاعتبار ❤️',
                                      style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                        child: const Text(
                          'إرسال التقييم والاقتراح',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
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


  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final user = AuthService.instance.currentUser;
    final allPosts = await PostService.instance.fetchPosts();
    final myPosts = allPosts.where((p) => p.authorUsername.toLowerCase() == user.username.toLowerCase()).toList();
    final saved = PostService.instance.fetchSavedPosts(allPosts);
    final following = PostService.instance.followedUsernames.length;

    if (mounted) {
      setState(() {
        _postsCount = myPosts.length;
        _savedCount = saved.length;
        _followingCount = following;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final avatarLetter = user.fullName.isNotEmpty ? user.fullName[0] : 'أ';

    return Scaffold(
      backgroundColor: WadiqColors.obsidianBlack,
      appBar: AppBar(
        backgroundColor: WadiqColors.obsidianBlack,
        elevation: 0,
        title: Text(
          "المزيد",
          style: WadiqTypography.titleLarge,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_rounded, color: WadiqColors.textSecondary),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: WadiqColors.textSecondary),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: ChatWallpaperBackground(
        patternOpacity: 0.35,
        child: RefreshIndicator(
        color: WadiqColors.primaryAmber,
        onRefresh: _loadStats,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // User Card
              InkWell(
                onTap: () {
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
                  ).then((_) => _loadStats());
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: WadiqColors.cardSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: WadiqColors.surfaceBorder),
                  ),
                  child: Row(
                    children: [
                      WadiqAvatar(
                        avatarUrl: user.avatarUrl,
                        fallbackInitial: avatarLetter,
                        radius: 29,
                        fontSize: 22,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    user.fullName,
                                    style: WadiqTypography.titleMedium.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: WadiqColors.primaryAmber.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    user.role,
                                    style: WadiqTypography.badge.copyWith(fontSize: 10),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '@${user.username}',
                              style: WadiqTypography.caption,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: WadiqColors.textMuted),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Quick Stats Row
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard('منشوراتي', '$_postsCount', Icons.article_outlined),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard('أتابعهم', '$_followingCount', Icons.people_outline_rounded),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard('المحفوظات', '$_savedCount', Icons.bookmark_outline_rounded),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Screens Catalog Banner
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AllScreensCatalogScreen()),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2B210E), Color(0xFF141920)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: WadiqColors.primaryAmber.withValues(alpha: 0.6), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: WadiqColors.primaryAmber.withValues(alpha: 0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: WadiqColors.primaryAmber.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.dashboard_customize_rounded, color: WadiqColors.primaryAmber, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'معرض جميع شاشات التطبيق (38 صفحة)',
                              style: WadiqTypography.titleMedium.copyWith(
                                color: WadiqColors.primaryAmber,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'استعرض والتقط صور لكافة واجهات وأقسام المنصة',
                              style: WadiqTypography.caption.copyWith(color: WadiqColors.textSecondary, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: WadiqColors.primaryAmber),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              Text(
                'الخدمات والأقسام',
                style: WadiqTypography.titleMedium.copyWith(fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 12),

              // Modular Grid
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.35,
                children: [
                  _buildGridTile(
                    title: 'المقررات الدراسية',
                    subtitle: 'المناهج الجامعية والأكاديمية',
                    icon: Icons.school_rounded,
                    color: const Color(0xFF3B82F6),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const StudyScreen()),
                      );
                    },
                  ),
                  _buildGridTile(
                    title: 'مساعد ودق الذكي',
                    subtitle: 'شرح المقررات وحل المسائل (AI)',
                    icon: Icons.auto_awesome_rounded,
                    color: WadiqColors.primaryAmber,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AiTutorScreen()),
                      );
                    },
                  ),
                  _buildGridTile(
                    title: 'المحفوظات',
                    subtitle: 'المنشورات التي قمت بحفظها',
                    icon: Icons.bookmark_rounded,
                    color: const Color(0xFF10B981),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SavedPostsScreen()),
                      ).then((_) => _loadStats());
                    },
                  ),
                  _buildGridTile(
                    title: 'الإشعارات والتنبيهات',
                    subtitle: 'التفاعلات والردود والمتابعات',
                    icon: Icons.notifications_active_rounded,
                    color: const Color(0xFF8B5CF6),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                      );
                    },
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Upcoming Educational Features Section Header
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
                      border: Border.all(color: WadiqColors.primaryAmber.withValues(alpha: 0.4)),
                    ),
                    child: const Text(
                      'قريباً',
                      style: TextStyle(
                        color: WadiqColors.primaryAmber,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'نعمل على تطوير الجانب التعليمي لنجعل دراستك أذكى وأكثر متعة، شاركنا تقييمك ورأيك لكل ميزة! ❤️',
                style: WadiqTypography.caption.copyWith(color: WadiqColors.textSecondary, height: 1.4),
              ),

              const SizedBox(height: 14),

              // Educational Features Grid (6 features)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _upcomingStudyFeatures.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.25,
                ),
                itemBuilder: (context, index) {
                  return _buildStudyFeatureCard(_upcomingStudyFeatures[index]);
                },
              ),

              const SizedBox(height: 24),

              // Settings & Tools section
              Container(
                decoration: BoxDecoration(
                  color: WadiqColors.cardSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: WadiqColors.surfaceBorder),
                ),
                child: Column(
                  children: [
                    _buildSettingsTile(
                      icon: Icons.person_outline_rounded,
                      title: 'تعديل الملف الشخصي',
                      onTap: () {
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
                        );
                      },
                    ),
                    const Divider(color: WadiqColors.surfaceBorder, height: 1, indent: 56),
                    _buildSettingsTile(
                      icon: Icons.settings_outlined,
                      title: 'الإعدادات والخصوصية',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const SettingsScreen()),
                        );
                      },
                    ),
                    const Divider(color: WadiqColors.surfaceBorder, height: 1, indent: 56),
                    _buildSettingsTile(
                      icon: Icons.security_rounded,
                      title: 'الأمان وإدارة الجلسات',
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('جلسة الدخول آمنة ومحمية عبر خوادم سوبابيز.'),
                            backgroundColor: WadiqColors.cardSurface,
                          ),
                        );
                      },
                    ),
                    const Divider(color: WadiqColors.surfaceBorder, height: 1, indent: 56),
                    _buildSettingsTile(
                      icon: Icons.system_update_rounded,
                      title: 'التحقق من التحديثات (الإصدار ${UpdateService.currentVersionName})',
                      onTap: () {
                        UpdateService.instance.checkForUpdate(context, silent: false);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: WadiqColors.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: WadiqColors.surfaceBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20, color: WadiqColors.primaryAmber),
          const SizedBox(height: 6),
          Text(
            value,
            style: WadiqTypography.titleMedium.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: WadiqTypography.caption,
          ),
        ],
      ),
    );
  }

  Widget _buildGridTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: WadiqColors.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: WadiqColors.surfaceBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: WadiqTypography.titleMedium.copyWith(fontSize: 14, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: WadiqTypography.caption.copyWith(fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudyFeatureCard(Map<String, dynamic> feat) {
    final color = feat['color'] as Color;
    return InkWell(
      onTap: () {
        if (feat['id'] == 'how_to_study') {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const HowToStudyScreen()),
          );
        } else {
          _showStudyFeaturePreviewSheet(feat);
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: WadiqColors.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: WadiqColors.surfaceBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(feat['icon'] as IconData, color: color, size: 20),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: color.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    feat['badge'] as String,
                    style: TextStyle(
                      color: color,
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  feat['title'] as String,
                  style: WadiqTypography.titleMedium.copyWith(fontSize: 13.5, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  feat['shortDesc'] as String,
                  style: WadiqTypography.caption.copyWith(fontSize: 10.5, color: WadiqColors.textSecondary),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: WadiqColors.primaryAmber, size: 22),
      title: Text(title, style: WadiqTypography.bodyMedium),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: WadiqColors.textMuted),
      onTap: onTap,
    );
  }
}
