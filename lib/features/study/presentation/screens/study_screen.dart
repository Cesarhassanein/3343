import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/auth_service.dart';
import 'ai_tutor_screen.dart';
import 'course_detail_screen.dart';
import '../../../settings/presentation/screens/settings_screen.dart';
import '../../../auth/presentation/screens/register_screen.dart';

class AcademicCourse {
  final String title;
  final String instructor;
  final double progress;
  final int lessonsCount;
  final IconData icon;
  final String faculty;

  const AcademicCourse({
    required this.title,
    required this.instructor,
    required this.progress,
    required this.lessonsCount,
    required this.icon,
    required this.faculty,
  });
}

class StudyScreen extends StatefulWidget {
  final bool? initialDarkMode;
  const StudyScreen({super.key, this.initialDarkMode});

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  late bool _isDarkMode;

  final List<AcademicCourse> _courses = const [
    AcademicCourse(
      title: "الرياضيات المتقدمة والتفاضل والتكامل ا...",
      instructor: "أ.د. هيثم السعدي",
      progress: 0.65,
      lessonsCount: 18,
      icon: Icons.calculate_outlined,
      faculty: "كلية العلوم والهندسة",
    ),
    AcademicCourse(
      title: "الفيزياء الجامعية العامة والكهرومغناطيسية",
      instructor: "د. رؤوف الجادرجي",
      progress: 0.40,
      lessonsCount: 24,
      icon: Icons.science_outlined,
      faculty: "قسم العلوم الأساسية",
    ),
    AcademicCourse(
      title: "أصول البحث العلمي ومناهج التحليل الأكاد...",
      instructor: "د. سناء البغدادي",
      progress: 0.85,
      lessonsCount: 12,
      icon: Icons.menu_book_rounded,
      faculty: "الدراسات الجامعية المشتركة",
    ),
    AcademicCourse(
      title: "الإحصاء الأكاديمي ونظرية الاحتمالات الجامعية",
      instructor: "د. عمار الجبوري",
      progress: 0.30,
      lessonsCount: 16,
      icon: Icons.insights_rounded,
      faculty: "كلية العلوم التطبيقية",
    ),
    AcademicCourse(
      title: "الكيمياء العامة والتحليلية للمرحلة الأولى",
      instructor: "أ.د. مريم العبيدي",
      progress: 0.50,
      lessonsCount: 20,
      icon: Icons.biotech_outlined,
      faculty: "كلية العلوم الصرفة",
    ),
  ];

  @override
  void initState() {
    super.initState();
    final uri = Uri.base;
    if (uri.queryParameters.containsKey('theme')) {
      _isDarkMode = uri.queryParameters['theme'] != 'light';
    } else {
      _isDarkMode = widget.initialDarkMode ?? AuthSessionTheme.isDarkMode;
    }
  }

  void _toggleTheme() {
    setState(() {
      _isDarkMode = !_isDarkMode;
      AuthSessionTheme.isDarkMode = _isDarkMode;
    });
  }

  void _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SettingsScreen(initialDarkMode: _isDarkMode),
      ),
    );
    setState(() {
      _isDarkMode = AuthSessionTheme.isDarkMode;
    });
  }

  void _openAiTutor() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AiTutorScreen()),
    );
  }

  void _openCourseDetail(AcademicCourse course) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CourseDetailScreen(
          title: course.title,
          instructor: course.instructor,
          progress: course.progress,
          lessonsCount: course.lessonsCount,
          icon: course.icon,
        ),
      ),
    );
  }

  void _showAllCoursesModal() {
    final isDark = _isDarkMode;
    final bgColor = isDark ? const Color(0xFF081016) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1C2A20);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          expand: false,
          builder: (_, scrollController) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF759D80).withOpacity(0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "كافة المقررات الأكاديمية",
                        style: TextStyle(
                          color: textColor,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: textColor.withOpacity(0.7)),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      itemCount: _courses.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, idx) {
                        final c = _courses[idx];
                        return _buildCourseCard(c, isDark);
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDarkMode;
    final bgColor = isDark ? const Color(0xFF081016) : Colors.white;
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF1C2A20);
    final sageColor = const Color(0xFF759D80);
    final sageMuted = isDark ? const Color(0xFF8EA996) : const Color(0xFF4A6253);
    final borderColor = isDark ? const Color(0xFF334D40) : const Color(0xFFA5C4AF);
    final dividerColor = isDark ? const Color(0xFF16252C) : const Color(0xFFE5EDE7);

    final user = AuthService.instance.currentUser;
    final displayName = user.fullName.isNotEmpty ? user.fullName : "طالب جامعي";
    final usernameText = user.username.isNotEmpty ? user.username : "wadiq_user";
    final roleText = user.role.isNotEmpty ? user.role : "طالب";
    final bioText = user.bio != null && user.bio!.isNotEmpty
        ? user.bio!
        : "طالب مسجل في منصة ودق الأكاديمية 🎓";
    final avatarChar = displayName.isNotEmpty ? displayName.substring(0, 1) : "ط";

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top Header Bar (Settings Gear on Left, Title on Right)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Settings Gear Button
                    IconButton(
                      icon: Icon(
                        Icons.settings_outlined,
                        color: sageColor,
                        size: 24,
                      ),
                      onPressed: _openSettings,
                    ),

                    // Title
                    GestureDetector(
                      onTap: _toggleTheme,
                      child: Text(
                        "الملف الشخصي والدراسة",
                        style: TextStyle(
                          color: primaryTextColor,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Main Content Scrollable
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: [
                    // 2. User Profile Card
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor, width: 1.4),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          // Top info: Avatar on right, Details on left
                          Row(
                            textDirection: TextDirection.rtl,
                            children: [
                              // Avatar Circle: Solid sage green in light mode, dark with sage border in dark mode
                              Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.transparent : sageColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: sageColor, width: 2.0),
                                ),
                                child: Center(
                                  child: Text(
                                    avatarChar,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),

                              // Name, Handle, Bio
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      displayName,
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        color: primaryTextColor,
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          Text(
                                            "• $roleText",
                                            style: TextStyle(
                                              color: sageMuted,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              fontFamily: 'Cairo',
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            "@$usernameText",
                                            style: TextStyle(
                                              color: sageMuted,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              fontFamily: 'Cairo',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      bioText,
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        color: sageMuted,
                                        fontSize: 12,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          // Counters Row (منشورات | متابعون | إعجابات)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            textDirection: TextDirection.rtl,
                            children: [
                              _buildStatItem("منشورات", "${user.postsCount}", primaryTextColor, sageMuted),
                              Container(width: 1, height: 26, color: dividerColor),
                              _buildStatItem("متابعون", "${user.followersCount}", primaryTextColor, sageMuted),
                              Container(width: 1, height: 26, color: dividerColor),
                              _buildStatItem("إعجابات", "${user.likesCount}", primaryTextColor, sageMuted),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // 3. Wadiq AI Assistant Hero Card (مساعد ودق الذكي)
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor, width: 1.4),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(
                        textDirection: TextDirection.rtl,
                        children: [
                          // Sparkles Icon Container (Solid sage green in Dark mode, Light sage tint in Light mode)
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF678D72) : const Color(0xFFE2EDE4),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isDark ? const Color(0xFF759D80) : const Color(0xFFBCD4C3),
                                width: 1.2,
                              ),
                            ),
                            child: Icon(
                              Icons.auto_awesome_rounded,
                              color: isDark ? Colors.white : sageColor,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Texts
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  "مساعد ودق الذكي (AI)",
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: primaryTextColor,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  "اسأل عن أي مسألة أو لخص محاضراتك فوراً",
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: sageMuted,
                                    fontSize: 11,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),

                          // "ابدأ الآن" Button
                          GestureDetector(
                            onTap: _openAiTutor,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: sageColor,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                "ابدأ الآن",
                                style: TextStyle(
                                  color: isDark ? const Color(0xFF101C18) : Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 4. Section Header: مقرراتي الدراسية + عرض الكل
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      textDirection: TextDirection.rtl,
                      children: [
                        Text(
                          "مقرراتي الدراسية",
                          style: TextStyle(
                            color: primaryTextColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        GestureDetector(
                          onTap: _showAllCoursesModal,
                          child: Row(
                            children: [
                              Icon(Icons.chevron_left_rounded, color: sageMuted, size: 20),
                              Text(
                                "عرض الكل",
                                style: TextStyle(
                                  color: sageMuted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // 5. Course Cards (Top 3 Courses)
                    ..._courses.take(3).map((course) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _buildCourseCard(course, isDark),
                        )),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color textColor, Color labelColor) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: textColor,
            fontSize: 17,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: labelColor,
            fontSize: 12,
            fontFamily: 'Cairo',
          ),
        ),
      ],
    );
  }

  Widget _buildCourseCard(AcademicCourse course, bool isDark) {
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF1C2A20);
    final sageColor = const Color(0xFF759D80);
    final sageMuted = isDark ? const Color(0xFF8EA996) : const Color(0xFF4A6253);
    final borderColor = isDark ? const Color(0xFF334D40) : const Color(0xFFA5C4AF);
    // Unfilled track: pure white in Dark mode (as seen in mockup), light gray in Light mode
    final trackColor = isDark ? Colors.white : const Color(0xFFE5EDE7);

    final percentInt = (course.progress * 100).toInt();

    return GestureDetector(
      onTap: () => _openCourseDetail(course),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 1.4),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            // Top Row: Chevron on Left, Details in Center, Icon Box on Right
            Row(
              textDirection: TextDirection.rtl,
              children: [
                // Icon Box (Solid sage green in Dark mode, Light sage tint in Light mode)
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF678D72) : const Color(0xFFE2EDE4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark ? const Color(0xFF759D80) : const Color(0xFFBCD4C3),
                      width: 1.2,
                    ),
                  ),
                  child: Icon(
                    course.icon,
                    color: isDark ? Colors.white : sageColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),

                // Title & Instructor
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        course.title,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: primaryTextColor,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        course.instructor,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: sageMuted,
                          fontSize: 12,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),

                // Chevron Arrow on Left
                Icon(
                  Icons.chevron_left_rounded,
                  color: sageMuted,
                  size: 22,
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Progress Bar Row: Percentage on Left, Bar starting from Left
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: [
                  // Percentage Text on Left
                  Text(
                    "$percentInt%",
                    style: TextStyle(
                      color: isDark ? Colors.white70 : const Color(0xFF1C2A20),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Progress Bar (Fill is sage green on the left, unfilled is white/light gray on the right)
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        height: 5,
                        color: trackColor,
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: course.progress,
                          child: Container(
                            decoration: BoxDecoration(
                              color: sageColor,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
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
    );
  }
}
