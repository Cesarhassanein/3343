import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../auth/presentation/screens/register_screen.dart';

enum LearningStyle { visual, auditory, readWrite, kinesthetic }

class HowToStudyScreen extends StatefulWidget {
  final bool? initialDarkMode;
  final int initialStep;
  final Map<int, LearningStyle>? initialAnswers;

  const HowToStudyScreen({
    super.key,
    this.initialDarkMode,
    this.initialStep = 0,
    this.initialAnswers,
  });

  @override
  State<HowToStudyScreen> createState() => _HowToStudyScreenState();
}

class _HowToStudyScreenState extends State<HowToStudyScreen> {
  late bool _isDarkMode;
  late int _currentStep;
  final Map<int, LearningStyle> _selectedAnswers = {};

  @override
  void initState() {
    super.initState();
    _isDarkMode = widget.initialDarkMode ?? true;
    _currentStep = widget.initialStep;
    if (widget.initialAnswers != null) {
      _selectedAnswers.addAll(widget.initialAnswers!);
    }
  }

  final List<Map<String, dynamic>> _questions = [
    {
      'title': 'تعلم شيء جديد للمرة الأولى 🚀',
      'subtitle': 'عندما تبدأ بتعلم مهارة أو مادة جديدة كلياً، ما هي خطوتك الأولى العفوية؟',
      'options': [
        {
          'text': 'أبحث عن مخطط توضيحي، رسم بياني، أو فيديو مرئي يشرح الفكرة',
          'style': LearningStyle.visual,
          'icon': Icons.palette_outlined,
          'letter': 'أ',
        },
        {
          'text': 'أستمع لشخص يشرحه، أو بودكاست، أو أسأل شخصاً يشرح لي بصوته',
          'style': LearningStyle.auditory,
          'icon': Icons.headphones_outlined,
          'letter': 'ب',
        },
        {
          'text': 'أقرأ الدليل المكتوب والملخص والخطوات التفصيلية نقطة بنقطة',
          'style': LearningStyle.readWrite,
          'icon': Icons.menu_book_outlined,
          'letter': 'ج',
        },
        {
          'text': 'أبدأ فوراً بالتجربة المباشرة بيدي واكتشاف الأمور بالتطبيق العملي',
          'style': LearningStyle.kinesthetic,
          'icon': Icons.touch_app_outlined,
          'letter': 'د',
        },
      ],
    },
    {
      'title': 'تذكّر الاتجاهات والأماكن 🗺️',
      'subtitle': 'إذا وصف لك شخص طريقاً إلى مكان لم تزره من قبل، كيف تتذكره بشكل أفضل؟',
      'options': [
        {
          'text': 'أتخيل خريطة أو مسار الطريق بصرياً وأشكال المعالم في ذهني',
          'style': LearningStyle.visual,
          'icon': Icons.map_outlined,
          'letter': 'أ',
        },
        {
          'text': 'أفضل أن يصف لي الطريق شفهياً وبصوته بوضوح في أذني',
          'style': LearningStyle.auditory,
          'icon': Icons.hearing_outlined,
          'letter': 'ب',
        },
        {
          'text': 'أطلب منه كتابة أسماء الشوارع والمنعطفات كنقاط وقوائم متسلسلة',
          'style': LearningStyle.readWrite,
          'icon': Icons.edit_note_outlined,
          'letter': 'ج',
        },
        {
          'text': 'لا أثبت الطريق في ذاكرتي إلا عندما أسير فيه وأجربه بنفسي',
          'style': LearningStyle.kinesthetic,
          'icon': Icons.directions_walk_outlined,
          'letter': 'د',
        },
      ],
    },
    {
      'title': 'الاستعداد لامتحان مهم 📚',
      'subtitle': 'تذكر المرات التي حققت فيها أعلى الدرجات في امتحاناتك، ما الأسلوب الذي نجح معك فعلياً؟',
      'options': [
        {
          'text': 'استخدام الخرائط الذهنية والألوان وتنسيق وتذكر مواقع المعلومات بالصفحة',
          'style': LearningStyle.visual,
          'icon': Icons.auto_awesome_mosaic_outlined,
          'letter': 'أ',
        },
        {
          'text': 'الاستماع للمحاضرات المسجلة أو شرح المادة لزميل بصوت مرتفع',
          'style': LearningStyle.auditory,
          'icon': Icons.record_voice_over_outlined,
          'letter': 'ب',
        },
        {
          'text': 'تلخيص المادة وإعادة صياغة النقاط المهمة بخط يدي عدة مرات',
          'style': LearningStyle.readWrite,
          'icon': Icons.draw_outlined,
          'letter': 'ج',
        },
        {
          'text': 'حل نماذج الامتحانات السابقة والتمارين والمسائل التدريبية العملية',
          'style': LearningStyle.kinesthetic,
          'icon': Icons.assignment_turned_in_outlined,
          'letter': 'د',
        },
      ],
    },
    {
      'title': 'شرح فكرة لشخص آخر 🗣️',
      'subtitle': 'عندما تريد توضيح موضوع تفهمه جيداً لزميلك، ما أول وسيلة تلجأ إليها تلقائياً؟',
      'options': [
        {
          'text': 'أرسم له مخططاً أو أبحث عن صورة ورسمة بيانية توضح الفكرة',
          'style': LearningStyle.visual,
          'icon': Icons.brush_outlined,
          'letter': 'أ',
        },
        {
          'text': 'أشرح له بالحديث المباشر وأناقشه بصوتي لنتبادل الفكرة',
          'style': LearningStyle.auditory,
          'icon': Icons.chat_bubble_outline_rounded,
          'letter': 'ب',
        },
        {
          'text': 'أكتب له تلخيصاً أو رسالة مرتبة تحتوي على النقاط الأساسية المقسمة',
          'style': LearningStyle.readWrite,
          'icon': Icons.format_list_bulleted_rounded,
          'letter': 'ج',
        },
        {
          'text': 'أجعله يطبق الفكرة أمامي خطوة بخطوة وندرب أيدينا معاً',
          'style': LearningStyle.kinesthetic,
          'icon': Icons.build_circle_outlined,
          'letter': 'د',
        },
      ],
    },
    {
      'title': 'أكبر مصدر للإحباط في الدراسة ⚠️',
      'subtitle': 'ما هو الشيء الأكثر إرهاقاً وإحباطاً بالنسبة لك أثناء المذاكرة وسرعة نسيانك؟',
      'options': [
        {
          'text': 'محاضرة طويلة ومستمرة بدون أي سلايدات أو رسوم أو عروض بصرية',
          'style': LearningStyle.visual,
          'icon': Icons.visibility_off_outlined,
          'letter': 'أ',
        },
        {
          'text': 'قراءة صفحات صامتة ومعزولة بدون نقاشات أو شروحات صوتية مسموعة',
          'style': LearningStyle.auditory,
          'icon': Icons.volume_off_outlined,
          'letter': 'ب',
        },
        {
          'text': 'شرح عشوائي بدون مراجع مكتوبة أو نصوص واضحة أستند إليها وأراجعها',
          'style': LearningStyle.readWrite,
          'icon': Icons.article_outlined,
          'letter': 'ج',
        },
        {
          'text': 'الجلوس والاستماع والقراءة لساعات دون أي فرصة للتطبيق العملي وحل التمارين',
          'style': LearningStyle.kinesthetic,
          'icon': Icons.timer_off_outlined,
          'letter': 'د',
        },
      ],
    },
    {
      'title': 'ما الذي يثبت بعد أسبوع؟ 🧠',
      'subtitle': 'بعد مرور أسبوع على دراسة موضوع معين، ما أكثر شيء يظل حاضراً في ذاكرتك بوضوح؟',
      'options': [
        {
          'text': 'الصورة الذهنية لشكل الصفحة وترتيب المخططات والألوان والتصاميم',
          'style': LearningStyle.visual,
          'icon': Icons.image_outlined,
          'letter': 'أ',
        },
        {
          'text': 'نبرة صوت الأستاذ أو الكلمات الدقيقة التي سمعتها أو ناقشتها بصوتي',
          'style': LearningStyle.auditory,
          'icon': Icons.graphic_eq_rounded,
          'letter': 'ب',
        },
        {
          'text': 'العبارات والمصطلحات والجمل المحددة التي دونتها في دفاتري',
          'style': LearningStyle.readWrite,
          'icon': Icons.history_edu_outlined,
          'letter': 'ج',
        },
        {
          'text': 'شعور الممارسة والتمرين والمسألة التي قمت بحلها بيدي بنفسي',
          'style': LearningStyle.kinesthetic,
          'icon': Icons.fitness_center_outlined,
          'letter': 'د',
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

  void _nextStep() {
    if (_currentStep == 0) {
      setState(() => _currentStep = 1);
      return;
    }

    if (_currentStep >= 1 && _currentStep <= 6) {
      if (!_selectedAnswers.containsKey(_currentStep - 1)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('يرجى اختيار الإجابة الأقرب لأسلوبك أولاً.', style: TextStyle(fontFamily: 'Cairo')),
            duration: Duration(milliseconds: 1200),
          ),
        );
        return;
      }

      if (_currentStep == 6) {
        setState(() => _currentStep = 7); // Show Results
      } else {
        setState(() => _currentStep++);
      }
    }
  }

  void _prevStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    }
  }

  Map<LearningStyle, int> _calculateScores() {
    final scores = {
      LearningStyle.visual: 0,
      LearningStyle.auditory: 0,
      LearningStyle.readWrite: 0,
      LearningStyle.kinesthetic: 0,
    };

    for (final style in _selectedAnswers.values) {
      scores[style] = (scores[style] ?? 0) + 1;
    }
    return scores;
  }

  LearningStyle _getDominantStyle(Map<LearningStyle, int> scores) {
    LearningStyle bestStyle = LearningStyle.visual;
    int maxScore = -1;

    scores.forEach((style, count) {
      if (count > maxScore) {
        maxScore = count;
        bestStyle = style;
      }
    });

    return bestStyle;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDarkMode;
    final bgColor = isDark ? const Color(0xFF090E13) : const Color(0xFFF7FAF8);
    final cardBg = isDark ? const Color(0xFF131D24) : Colors.white;
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF18241D);
    final subtextColor = isDark ? const Color(0xFF869EAE) : const Color(0xFF52695C);
    final borderColor = isDark ? const Color(0xFF223541) : const Color(0xFFD6E3DB);
    final purpleAccent = const Color(0xFF8B5CF6);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: primaryTextColor, size: 20),
          onPressed: () {
            if (_currentStep > 0 && _currentStep < 7) {
              _prevStep();
            } else {
              Navigator.maybePop(context);
            }
          },
        ),
        title: Text(
          "كيف تدرس؟ 🧠",
          style: TextStyle(
            color: primaryTextColor,
            fontSize: 18,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              color: primaryTextColor,
              size: 22,
            ),
            onPressed: () => setState(() => _isDarkMode = !_isDarkMode),
          ),
        ],
      ),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _currentStep == 0
              ? _buildIntroView(isDark, cardBg, primaryTextColor, subtextColor, borderColor, purpleAccent)
              : (_currentStep <= 6
                  ? _buildQuestionView(isDark, cardBg, primaryTextColor, subtextColor, borderColor, purpleAccent)
                  : _buildResultsView(isDark, cardBg, primaryTextColor, subtextColor, borderColor, purpleAccent)),
        ),
      ),
    );
  }

  Widget _buildIntroView(
    bool isDark,
    Color cardBg,
    Color primaryTextColor,
    Color subtextColor,
    Color borderColor,
    Color accentColor,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 10),
          // Hero Glowing Icon
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accentColor.withValues(alpha: 0.16),
              border: Border.all(color: accentColor.withValues(alpha: 0.45), width: 2),
              boxShadow: [
                BoxShadow(
                  color: accentColor.withValues(alpha: 0.25),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(Icons.psychology_rounded, size: 48, color: accentColor),
          ),

          const SizedBox(height: 24),

          Text(
            "اكتشف أسلوبك الدراسي الأنسب",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: primaryTextColor,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              fontFamily: 'Cairo',
            ),
          ),
          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accentColor.withValues(alpha: 0.3)),
            ),
            child: Text(
              "مقياس VARK الأكاديمي العالمي",
              style: TextStyle(
                color: accentColor,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
          ),

          const SizedBox(height: 18),

          Text(
            "لكل طالب نمط استيعاب فريد يختلف به عن غيره. من خلال 6 أسئلة سريعة مبنية على سلوكك الواقعي، سنحدد طريقتك المثالية ونقدم لك خطة مذاكرة ذكية مخصصة لأسلوبك.",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: subtextColor,
              fontSize: 14,
              height: 1.65,
              fontFamily: 'Cairo',
            ),
          ),

          const SizedBox(height: 28),

          // The 4 Styles Preview Cards
          Row(
            children: [
              Expanded(child: _buildStylePill('بصري 🎨', 'رسوم وخرائط', const Color(0xFF3B82F6), isDark)),
              const SizedBox(width: 8),
              Expanded(child: _buildStylePill('سمعي 🎧', 'شروحات ونقاش', const Color(0xFFFF9E00), isDark)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _buildStylePill('قراءة وكتابة ✍️', 'ملخصات ونصوص', const Color(0xFF10B981), isDark)),
              const SizedBox(width: 8),
              Expanded(child: _buildStylePill('حركي / عملي ⚡', 'تطبيق ومسائل', const Color(0xFFEC4899), isDark)),
            ],
          ),

          const SizedBox(height: 36),

          // Start Button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: Colors.white,
                elevation: 4,
                shadowColor: accentColor.withValues(alpha: 0.4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: _nextStep,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "ابدأ الاختبار الآن (6 أسئلة)",
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_forward_rounded, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildStylePill(String title, String desc, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF121B21) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 13,
              fontFamily: 'Cairo',
            ),
          ),
          const SizedBox(height: 2),
          Text(
            desc,
            style: TextStyle(
              color: isDark ? Colors.white60 : Colors.black54,
              fontSize: 11,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionView(
    bool isDark,
    Color cardBg,
    Color primaryTextColor,
    Color subtextColor,
    Color borderColor,
    Color accentColor,
  ) {
    final qIndex = _currentStep - 1;
    final question = _questions[qIndex];
    final selectedStyle = _selectedAnswers[qIndex];
    final progress = _currentStep / 6.0;

    return Column(
      children: [
        // Progress Bar & Indicators
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "السؤال $_currentStep من 6",
                    style: TextStyle(
                      color: accentColor,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  Text(
                    "${(progress * 100).toInt()}% مكتمل",
                    style: TextStyle(
                      color: subtextColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: isDark ? const Color(0xFF1A2730) : const Color(0xFFDEE7E1),
                  valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 6),

        // Scrollable Question Content & Options
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            children: [
              // Question Header Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      question['title'],
                      style: TextStyle(
                        color: primaryTextColor,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      question['subtitle'],
                      style: TextStyle(
                        color: subtextColor,
                        fontSize: 13.5,
                        height: 1.5,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // The 4 Options Cards
              ...(question['options'] as List<Map<String, dynamic>>).map((opt) {
                final isSelected = selectedStyle == opt['style'];
                final styleColor = _getColorForStyle(opt['style'] as LearningStyle);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _selectedAnswers[qIndex] = opt['style'] as LearningStyle;
                      });
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      decoration: BoxDecoration(
                        color: isSelected ? styleColor.withValues(alpha: 0.12) : cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected ? styleColor : borderColor,
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          // Choice Letter / Icon
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSelected ? styleColor : (isDark ? const Color(0xFF1E2E38) : const Color(0xFFE8EFEA)),
                            ),
                            child: Center(
                              child: isSelected
                                  ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                                  : Text(
                                      opt['letter'] as String,
                                      style: TextStyle(
                                        color: primaryTextColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 14),

                          // Option Text
                          Expanded(
                            child: Text(
                              opt['text'] as String,
                              style: TextStyle(
                                color: isSelected ? primaryTextColor : subtextColor,
                                fontSize: 13.5,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                height: 1.45,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),

        // Bottom Action Bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              if (_currentStep > 1) ...[
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                  onPressed: _prevStep,
                  child: Text(
                    "السابق",
                    style: TextStyle(color: subtextColor, fontFamily: 'Cairo', fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: selectedStyle != null ? _nextStep : null,
                    child: Text(
                      _currentStep == 6 ? "عرض النتيجة والتحليل 🎯" : "السؤال التالي",
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResultsView(
    bool isDark,
    Color cardBg,
    Color primaryTextColor,
    Color subtextColor,
    Color borderColor,
    Color accentColor,
  ) {
    final scores = _calculateScores();
    final dominant = _getDominantStyle(scores);
    final domColor = _getColorForStyle(dominant);
    final domName = _getNameForStyle(dominant);
    final domIcon = _getIconForStyle(dominant);
    final domPct = ((scores[dominant] ?? 0) / 6.0 * 100).toInt();

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      children: [
        // Trophy Header Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [domColor.withValues(alpha: 0.25), const Color(0xFF131D24)]
                  : [domColor.withValues(alpha: 0.15), Colors.white],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: domColor.withValues(alpha: 0.45), width: 1.5),
          ),
          child: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: domColor.withValues(alpha: 0.2),
                  border: Border.all(color: domColor, width: 2),
                ),
                child: Icon(domIcon, size: 38, color: domColor),
              ),
              const SizedBox(height: 12),
              Text(
                "أسلوبك الدراسي المهيمن هو:",
                style: TextStyle(
                  color: subtextColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Cairo',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                domName,
                style: TextStyle(
                  color: primaryTextColor,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'Cairo',
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: domColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  "تطابق بنسبة $domPct% مع اختياراتك العفوية",
                  style: TextStyle(
                    color: domColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Distribution of 4 Styles
        Text(
          "توزيع أساليب استيعابك للمعلومات:",
          style: TextStyle(
            color: primaryTextColor,
            fontSize: 15,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
        const SizedBox(height: 10),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: LearningStyle.values.map((style) {
              final count = scores[style] ?? 0;
              final pct = (count / 6.0 * 100).toInt();
              final color = _getColorForStyle(style);
              final name = _getNameForStyle(style);

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          name,
                          style: TextStyle(
                            color: primaryTextColor,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        Text(
                          "$count من 6 ($pct%)",
                          style: TextStyle(
                            color: color,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: count / 6.0,
                        minHeight: 6,
                        backgroundColor: isDark ? const Color(0xFF1E2D36) : const Color(0xFFE2EBE5),
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),

        const SizedBox(height: 20),

        // Actionable Blueprint & Tips
        Text(
          "كيف تدرس وتذاكر بذكاء بناءً على نمطك؟ 💡",
          style: TextStyle(
            color: primaryTextColor,
            fontSize: 15,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
        const SizedBox(height: 10),

        ..._getRecommendationsForStyle(dominant, isDark, cardBg, borderColor, primaryTextColor, subtextColor),

        const SizedBox(height: 20),

        // Recommended Wadiq Tools for this style
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF16252C) : const Color(0xFFEAF5EE),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF759D80).withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF759D80).withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.stars_rounded, color: Color(0xFF759D80), size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "أدوات منصة «ودق» الموصى بها لك:",
                      style: TextStyle(
                        color: primaryTextColor,
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _getToolMappingForStyle(dominant),
                      style: TextStyle(
                        color: subtextColor,
                        fontSize: 12,
                        height: 1.45,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 28),

        // Action Buttons
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF759D80),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تم حفظ أسلوبك الدراسي بنجاح في ملفك الأكاديمي ✓', style: TextStyle(fontFamily: 'Cairo')),
                  duration: Duration(seconds: 1),
                ),
              );
              Navigator.pop(context);
            },
            child: const Text(
              "حفظ النتيجة في ملفي الأكاديمي ✓",
              style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold, fontSize: 14.5),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: TextButton.icon(
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text("إعادة الاختبار من البداية", style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
            onPressed: () {
              setState(() {
                _currentStep = 0;
                _selectedAnswers.clear();
              });
            },
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Color _getColorForStyle(LearningStyle style) {
    switch (style) {
      case LearningStyle.visual:
        return const Color(0xFF3B82F6);
      case LearningStyle.auditory:
        return const Color(0xFFFF9E00);
      case LearningStyle.readWrite:
        return const Color(0xFF10B981);
      case LearningStyle.kinesthetic:
        return const Color(0xFFEC4899);
    }
  }

  String _getNameForStyle(LearningStyle style) {
    switch (style) {
      case LearningStyle.visual:
        return "النمط البصري (Visual) 🎨";
      case LearningStyle.auditory:
        return "النمط السمعي (Auditory) 🎧";
      case LearningStyle.readWrite:
        return "نمط القراءة والكتابة (Read/Write) ✍️";
      case LearningStyle.kinesthetic:
        return "النمط الحركي والتطبيقي (Kinesthetic) ⚡";
    }
  }

  IconData _getIconForStyle(LearningStyle style) {
    switch (style) {
      case LearningStyle.visual:
        return Icons.palette_rounded;
      case LearningStyle.auditory:
        return Icons.headphones_rounded;
      case LearningStyle.readWrite:
        return Icons.menu_book_rounded;
      case LearningStyle.kinesthetic:
        return Icons.bolt_rounded;
    }
  }

  List<Widget> _getRecommendationsForStyle(
    LearningStyle style,
    bool isDark,
    Color cardBg,
    Color borderColor,
    Color primaryTextColor,
    Color subtextColor,
  ) {
    List<Map<String, String>> tips = [];

    switch (style) {
      case LearningStyle.visual:
        tips = [
          {
            'title': 'الخرائط الذهنية أولاً 🗺️',
            'desc': 'قبل البدء بقراءة أي فصل، ارسم أو ولد خريطة ذهنية لهيكلة المفاهيم والروابط الأساسية في ذهنك.',
          },
          {
            'title': 'الترميز اللوني للأفكار 🎨',
            'desc': 'استخدم أقلام تحديد ملونة مخصصة (مثلاً: أصفر للمصطلحات، أخضر للأمثلة، وبرتقالي للأسئلة المتكررة).',
          },
          {
            'title': 'استبدال الكلمات بمخططات 📊',
            'desc': 'حوّل الجداول الإحصائية والشروحات النصية الطويلة إلى رسوم بيانية ومخططات تدفق وسلاسل زمنية.',
          },
        ];
        break;
      case LearningStyle.auditory:
        tips = [
          {
            'title': 'الاستماع للملخصات والشروحات 🎧',
            'desc': 'استمع للبصمات الصوتية ومقاطع الشرح أثناء تنقلك أو ممارسة الرياضة لتثبيت الأفكار بدون إجهاد العينين.',
          },
          {
            'title': 'الشرح بصوت مرتفع لنفسك 🗣️',
            'desc': 'عند إنهاء قراءة فقرة، أغلق المرجع واشرح الفكرة بصوتك المسموع كما لو كنت تشرحها لطالب زميل.',
          },
          {
            'title': 'المناقشات الدراسية الجماعية 👥',
            'desc': 'شارك في غرف الدردشة والمناقشات الأكاديمية في ودق لطرح الأسئلة ومناقشة الحلول وتبادل الآراء شفهياً.',
          },
        ];
        break;
      case LearningStyle.readWrite:
        tips = [
          {
            'title': 'إعادة الصياغة بكلماتك الخاصة ✍️',
            'desc': 'لا تكتفِ بقراءة الشرح، بل دوّن ملخصاً مقتضباً بلغتك أنت في دفاتر منظمة ومقسمة لعناوين فرعية.',
          },
          {
            'title': 'جداول المقارنات وقوائم النقاط 📑',
            'desc': 'حوّل الأفكار المتشابهة إلى جداول مقارنة وقوائم نقطية مسلسلة يسهل قراءتها ومراجعتها السريعة.',
          },
          {
            'title': 'حل وقراءة بنوك الأسئلة والأجوبة ❓',
            'desc': 'ركز على أسئلة الامتحانات السابقة المكتوبة بدقة وقراءة الإجابات النموذجية ومقارنتها بما كتبته.',
          },
        ];
        break;
      case LearningStyle.kinesthetic:
        tips = [
          {
            'title': 'الاسترجاع النشط الفوري (Active Recall) ⚡',
            'desc': 'تجنب القراءة السلبية الطويلة؛ بعد كل 10 دقائق، انتقل فوراً لحل مسألة أو كتابة اختبار تدريبي عملي.',
          },
          {
            'title': 'محاكاة بيئة الامتحان الحقيقي ⏱️',
            'desc': 'قم بوضع مؤقت زمني وحل أسئلة كاملة بنفس ظروف الامتحان لتعتاد يدك وعقلك على سرعة الإنجاز.',
          },
          {
            'title': 'التفاعل المتبادل مع المعلم الذكي (AI) 🤖',
            'desc': 'اطلب من ودق AI: "اطرح عليّ سؤالاً تلو الآخر، انتظر إجابتي، ثم صحح لي وحدد ثغراتي قبل السؤال التالي".',
          },
        ];
        break;
    }

    return tips.map((t) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t['title']!,
              style: TextStyle(
                color: primaryTextColor,
                fontSize: 14,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
            const SizedBox(height: 4),
            Text(
              t['desc']!,
              style: TextStyle(
                color: subtextColor,
                fontSize: 12.5,
                height: 1.5,
                fontFamily: 'Cairo',
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  String _getToolMappingForStyle(LearningStyle style) {
    switch (style) {
      case LearningStyle.visual:
        return 'ميزة «الخرائط الذهنية 🗺️» ومخططات الشرح المرئية داخل مقرراتك الدراسية.';
      case LearningStyle.auditory:
        return 'البصمات الصوتية في المحادثات وغرف النقاش، والتسجيلات المسموعة للدروس.';
      case LearningStyle.readWrite:
        return 'ملازم الـ PDF التفاعلية، ملخصات المقررات، وبنك الأسئلة المكتوبة.';
      case LearningStyle.kinesthetic:
        return 'مساعد ودق الذكي التفاعلي (Q&A Loop)، والتحديات الدراسية العملية السريعة.';
    }
  }
}
