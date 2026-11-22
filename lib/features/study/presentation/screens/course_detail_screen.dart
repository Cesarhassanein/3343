import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import 'lesson_player_screen.dart';
import '../../../auth/presentation/screens/register_screen.dart';

class CourseDetailScreen extends StatefulWidget {
  final String title;
  final String instructor;
  final double progress;
  final int lessonsCount;
  final IconData icon;
  final bool? initialDarkMode;

  const CourseDetailScreen({
    super.key,
    this.title = 'مسار تخصصي معتمد',
    this.instructor = 'أ.د. سمير البغدادي',
    this.progress = 0.60,
    this.lessonsCount = 18,
    this.icon = Icons.calculate_outlined,
    this.initialDarkMode,
  });

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  late bool _isDarkMode;
  int _selectedTabIndex = 0; // 0: المنهاج والدروس, 1: عن المسار, 2: المناقشات والأسئلة
  final Set<int> _expandedUnits = {0}; // Unit 0 expanded by default

  final List<Map<String, dynamic>> _syllabus = [
    {
      'title': 'الوحدة الأولى: المفاهيم الأساسية والبيئة التطويرية',
      'subtitle': '3 دروس • 1 ساعة 45 دقيقة',
      'lessons': [
        {
          'id': '1',
          'title': 'المقدمة وهندسة النظام في المنصة',
          'duration': '12:30',
        },
        {
          'id': '2',
          'title': 'تثبيت الأدوات وإعداد بيئة العمل',
          'duration': '18:15',
        },
        {
          'id': '3',
          'title': 'بنية المشروع ومبادئ',
          'duration': '24:40',
        },
      ],
    },
    {
      'title': 'الوحدة الثانية: البرمجة المتقدمة وإدارة الحالة',
      'subtitle': '3 دروس • 2 ساعة 30 دقيقة',
      'lessons': [
        {
          'id': '4',
          'title': 'إدارة الحالة الموزعة والتفاعل اللحظي',
          'duration': '22:10',
        },
        {
          'id': '5',
          'title': 'التعامل مع Realtime WebSockets و Supabase',
          'duration': '31:05',
        },
        {
          'id': '6',
          'title': 'تحسين الأداء والتخزين المؤقت LRU',
          'duration': '27:50',
        },
      ],
    },
    {
      'title': 'الوحدة الثالثة: المشروع التطبيقي والنشر النهائي',
      'subtitle': '2 دروس • 3 ساعات 10 دقائق',
      'lessons': [
        {
          'id': '7',
          'title': 'بناء واجهات المستخدم التفاعلية RTL',
          'duration': '35:00',
        },
        {
          'id': '8',
          'title': 'اختبارات الوحدة والنشر متعدد المنصات',
          'duration': '40:20',
        },
      ],
    },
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

  void _openLesson(String lessonTitle, [String duration = '12:30']) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LessonPlayerScreen(
          lessonTitle: lessonTitle,
          courseTitle: widget.title,
          lessonDuration: duration,
        ),
      ),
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
    final trackColor = isDark ? const Color(0xFF1B2E24) : const Color(0xFFE5EDE7);
    final badgeBg = isDark ? const Color(0xFF3B5648) : const Color(0xFF759D80);
    final tabBg = isDark ? const Color(0xFF13222B) : const Color(0xFFEFF5F1);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar: Back Arrow on Right, Theme Switch tap
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: _toggleTheme,
                      child: Container(
                        width: 40,
                        height: 30,
                        color: Colors.transparent,
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.arrow_forward_rounded,
                        color: primaryTextColor,
                        size: 24,
                      ),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
            ),

            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Course Title ("مسار تخصصي معتمد")
                    Text(
                      widget.title.isNotEmpty ? widget.title : "مسار تخصصي معتمد",
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: primaryTextColor,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),

                    const SizedBox(height: 12),

                    // 2. Instructor Info Row (Avatar on Right, Details on Left)
                    Row(
                      textDirection: TextDirection.rtl,
                      children: [
                        // Avatar Circle
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isDark ? Colors.transparent : sageColor,
                            border: Border.all(color: sageColor, width: 1.8),
                          ),
                          child: const Center(
                            child: Text(
                              "أ",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Name & Rating
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                widget.instructor.isNotEmpty ? widget.instructor : "أ.د. سمير البغدادي",
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: primaryTextColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "مدرس معتمد • تقييم 4.9 (420 مراجعة)",
                                textAlign: TextAlign.right,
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
                      ],
                    ),

                    const SizedBox(height: 18),

                    // 3. Four Stats Badges / Capsules
                    Directionality(
                      textDirection: TextDirection.rtl,
                      child: Row(
                        children: [
                          Expanded(child: _buildBadge(badgeBg, "18 درساً", Icons.play_circle_outline_rounded)),
                          const SizedBox(width: 6),
                          Expanded(child: _buildBadge(badgeBg, "7.5 ساعة", Icons.access_time_rounded)),
                          const SizedBox(width: 6),
                          Expanded(child: _buildBadge(badgeBg, "1,420 طالباً", Icons.people_outline_rounded)),
                          const SizedBox(width: 6),
                          Expanded(child: _buildBadge(badgeBg, "شهادة", Icons.workspace_premium_outlined)),
                        ],
                      ),
                    ),

                    const SizedBox(height: 22),

                    // 4. Progress Section: "نسبة الإنجاز في المسار" + Bar
                    Text(
                      "نسبة الإنجاز في المسار",
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: primaryTextColor,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Progress Bar (starting from Left, 60% fill)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: Container(
                        height: 6,
                        color: trackColor,
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: widget.progress > 0 ? widget.progress : 0.60,
                          child: Container(
                            decoration: BoxDecoration(
                              color: sageColor,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    // 5. Tabs Row (المناقشات والأسئلة | عن المسار | المنهاج والدروس)
                    Directionality(
                      textDirection: TextDirection.rtl,
                      child: Row(
                        children: [
                          Expanded(child: _buildTabPill("المناقشات والأسئلة", 2, tabBg, borderColor, primaryTextColor)),
                          const SizedBox(width: 8),
                          Expanded(child: _buildTabPill("عن المسار", 1, tabBg, borderColor, primaryTextColor)),
                          const SizedBox(width: 8),
                          Expanded(child: _buildTabPill("المنهاج والدروس", 0, tabBg, borderColor, primaryTextColor)),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 6. Units Accordion List
                    ...List.generate(_syllabus.length, (unitIdx) {
                      final unit = _syllabus[unitIdx];
                      final isExpanded = _expandedUnits.contains(unitIdx);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildUnitCard(
                          unitIndex: unitIdx,
                          unit: unit,
                          isExpanded: isExpanded,
                          borderColor: borderColor,
                          primaryTextColor: primaryTextColor,
                          sageMuted: sageMuted,
                          isDark: isDark,
                        ),
                      );
                    }),

                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),

            // 7. Bottom Action Button: "متابعة التعلم الآن"
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () => _openLesson("المقدمة وهندسة النظام في المنصة"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: sageColor,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.play_circle_outline_rounded,
                        color: isDark ? const Color(0xFF101C18) : Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        "متابعة التعلم الآن",
                        style: TextStyle(
                          color: isDark ? const Color(0xFF101C18) : Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(Color bg, String text, IconData icon) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabPill(String title, int idx, Color tabBg, Color borderColor, Color textColor) {
    final isSelected = _selectedTabIndex == idx;
    return GestureDetector(
      onTap: () {
        setState(() => _selectedTabIndex = idx);
      },
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: tabBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 1.2),
        ),
        child: Center(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: textColor,
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUnitCard({
    required int unitIndex,
    required Map<String, dynamic> unit,
    required bool isExpanded,
    required Color borderColor,
    required Color primaryTextColor,
    required Color sageMuted,
    required bool isDark,
  }) {
    final lessons = (unit['lessons'] as List<dynamic>?) ?? [];

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1.4),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          // Unit Header
          GestureDetector(
            onTap: () {
              setState(() {
                if (_expandedUnits.contains(unitIndex)) {
                  _expandedUnits.remove(unitIndex);
                } else {
                  _expandedUnits.add(unitIndex);
                }
              });
            },
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                // Texts on Right
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        unit['title'] ?? '',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: primaryTextColor,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        unit['subtitle'] ?? '',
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
                const SizedBox(width: 8),

                // Chevron Up / Down on Left
                Icon(
                  isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                  color: primaryTextColor,
                  size: 22,
                ),
              ],
            ),
          ),

          // Expanded Lessons List
          if (isExpanded && lessons.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor, width: 1.2),
              ),
              child: Column(
                children: List.generate(lessons.length, (lIdx) {
                  final lesson = lessons[lIdx];
                  final isLast = lIdx == lessons.length - 1;
                  return InkWell(
                    onTap: () => _openLesson(lesson['title'] ?? '', lesson['duration'] ?? '12:30'),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        textDirection: TextDirection.rtl,
                        children: [
                          // Empty Circle check on Right
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: borderColor, width: 1.5),
                            ),
                          ),
                          const SizedBox(width: 10),

                          // Lesson Title
                          Expanded(
                            child: Text(
                              lesson['title'] ?? '',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: primaryTextColor,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),

                          // Duration & Chevron on Left
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: sageMuted,
                                  size: 18,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  lesson['duration'] ?? '',
                                  style: TextStyle(
                                    color: primaryTextColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
