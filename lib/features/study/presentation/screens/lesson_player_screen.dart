import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../auth/presentation/screens/register_screen.dart';

class LessonPlayerScreen extends StatefulWidget {
  final String courseTitle;
  final String lessonTitle;
  final String lessonDuration;
  final bool? initialDarkMode;

  const LessonPlayerScreen({
    super.key,
    this.courseTitle = 'الذكاء الاصطناعي',
    this.lessonTitle = 'المحاضرة 1: مقدمة في خوارزميات التعلم الآلي',
    this.lessonDuration = '45:00',
    this.initialDarkMode,
  });

  @override
  State<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends State<LessonPlayerScreen> {
  late bool _isDarkMode;
  bool _isPlaying = true;
  double _playbackPosition = 0.38;
  String _speed = "1.0x";
  bool _isBookmarked = false;
  bool _isCompleted = false;

  final List<String> _speeds = ["0.75x", "1.0x", "1.25x", "1.5x", "2.0x"];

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

  @override
  Widget build(BuildContext context) {
    final isDark = _isDarkMode;
    final bgColor = isDark ? const Color(0xFF081016) : Colors.white;
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF1C2A20);
    final sageColor = const Color(0xFF759D80);
    final sageMuted = isDark ? const Color(0xFF8EA996) : const Color(0xFF4A6253);
    final borderColor = isDark ? const Color(0xFF1E313D) : const Color(0xFFD6E3DA);
    final cardBg = isDark ? const Color(0xFF0B171F) : const Color(0xFFF6F9F7);
    final videoBg = isDark ? const Color(0xFF060D12) : const Color(0xFFEDF3EE);
    final dividerColor = isDark ? const Color(0xFF16252C) : const Color(0xFFE5EDE7);
    final subtextColor = isDark ? const Color(0xFF8FA3B0) : const Color(0xFF566C5E);
    final bodyTextColor = isDark ? const Color(0xFFC5D2DB) : const Color(0xFF2C3E33);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top Bar (الذكاء الاصطناعي on Right, Bookmark & Share on Left strictly per mockup)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  // Title on Right
                  Expanded(
                    child: Text(
                      widget.courseTitle,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: primaryTextColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),

                  // Actions on Left: strictly Bookmark and Share (no extra icons)
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Share Icon on extreme left
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: "${widget.courseTitle} - ${widget.lessonTitle}"));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text("تم نسخ رابط الدرس للمشاركة", style: TextStyle(fontFamily: 'Cairo')),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                          child: Icon(
                            Icons.share_outlined,
                            color: sageColor,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),

                        // Bookmark Icon
                        GestureDetector(
                          onTap: () {
                            setState(() => _isBookmarked = !_isBookmarked);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  _isBookmarked ? "تم حفظ الدرس في المفضلة" : "تمت إزالة الحفظ",
                                  style: const TextStyle(fontFamily: 'Cairo'),
                                ),
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          },
                          child: Icon(
                            _isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                            color: sageColor,
                            size: 24,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 2. Video Player Frame
            Container(
              width: double.infinity,
              height: 205,
              color: videoBg,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Center Content: Pause button & Lesson title
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Pause / Play Circular Button
                      GestureDetector(
                        onTap: () => setState(() => _isPlaying = !_isPlaying),
                        child: Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isDark ? const Color(0xFF0B171F) : sageColor,
                            border: Border.all(
                              color: isDark ? const Color(0xFF759D80) : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Lesson subtitle below pause button
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          widget.lessonTitle,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: primaryTextColor,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Bottom Scrubber Bar & Timers
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Scrubber Slider Line
                          SizedBox(
                            height: 14,
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                                overlayShape: const RoundSliderOverlayShape(overlayRadius: 9),
                                activeTrackColor: sageColor,
                                inactiveTrackColor: isDark ? const Color(0xFF1E313D) : const Color(0xFFCFDCD3),
                                thumbColor: sageColor,
                              ),
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Slider(
                                  value: _playbackPosition,
                                  onChanged: (val) => setState(() => _playbackPosition = val),
                                ),
                              ),
                            ),
                          ),

                          // Controls Row: Left = Fullscreen & Speed | Right = Time
                          Padding(
                            padding: const EdgeInsets.only(left: 4, right: 4, bottom: 4),
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  // Left side: Fullscreen & Speed
                                  Row(
                                    children: [
                                      // Fullscreen / Corners icon
                                      Icon(
                                        Icons.crop_free_rounded,
                                        color: sageMuted,
                                        size: 19,
                                      ),
                                      const SizedBox(width: 8),

                                      // Speed Capsule
                                      PopupMenuButton<String>(
                                        initialValue: _speed,
                                        onSelected: (val) => setState(() => _speed = val),
                                        itemBuilder: (context) => _speeds
                                            .map((s) => PopupMenuItem(
                                                  value: s,
                                                  child: Text(s, style: const TextStyle(fontFamily: 'Cairo')),
                                                ))
                                            .toList(),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(
                                              color: isDark ? const Color(0xFF2C4350) : const Color(0xFFA5C4AF),
                                              width: 1,
                                            ),
                                          ),
                                          child: Text(
                                            _speed,
                                            style: TextStyle(
                                              color: primaryTextColor,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              fontFamily: 'Cairo',
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),

                                  // Right side: Time display
                                  Text(
                                    "${widget.lessonDuration} / 04:15",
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
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 3. Scrollable Lesson Content Area
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                children: [
                  // Lesson Title & Completion Check Header
                  Row(
                    textDirection: TextDirection.rtl,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Texts on Right
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              widget.lessonTitle,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: primaryTextColor,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              "المدة: ${widget.lessonDuration} • جودة عالية 1080p",
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: subtextColor,
                                fontSize: 12,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Completion Check Icon on Left
                      GestureDetector(
                        onTap: () {
                          setState(() => _isCompleted = !_isCompleted);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                _isCompleted ? "تم تحديد الدرس كمكتمل!" : "تم إلغاء التحديد",
                                style: const TextStyle(fontFamily: 'Cairo'),
                              ),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: sageColor,
                              width: 1.6,
                            ),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.check_rounded,
                              size: 17,
                              color: sageColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),
                  Divider(color: dividerColor, height: 1),
                  const SizedBox(height: 14),

                  // Section Title: "ملخص الدرس وملاحظات المدرس"
                  Text(
                    "ملخص الدرس وملاحظات المدرس",
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: primaryTextColor,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Paragraph 1
                  Text(
                    "في هذا الدرس، نقوم بفحص البنية الهيكلية المعتمدة في منصة ودق، وكيفية تنظيم الطبقات البرمجية لتحقيق أعلى كفاءة وفصل المهام (Separation of Concerns).",
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: bodyTextColor,
                      fontSize: 13,
                      height: 1.6,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Paragraph 2
                  Text(
                    "سنركز على ربط الـ Realtime Engine مع واجهات المستخدم بسلاسة، مع الحفاظ على الأداء العالي ومعدل الإطارات 60fps.",
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: bodyTextColor,
                      fontSize: 13,
                      height: 1.6,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Code Snippet Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor, width: 1.2),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // Top Header: Filename on Right, Copy on Left
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Copy Icon on extreme Left
                              GestureDetector(
                                onTap: () {
                                  const code = """final stream = supabase
  from('messages').
  stream(primaryKey: ['id']).
  ;eq('conversation_id', convId)

;stream.listen((data) => updateUI(data))""";
                                  Clipboard.setData(const ClipboardData(text: code));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("تم نسخ الكود البرمجي", style: TextStyle(fontFamily: 'Cairo')),
                                      duration: Duration(seconds: 1),
                                    ),
                                  );
                                },
                                child: Icon(
                                  Icons.copy_rounded,
                                  size: 16,
                                  color: sageColor,
                                ),
                              ),

                              // Filename on Right
                              Text(
                                "supabase_stream.dart",
                                style: TextStyle(
                                  color: primaryTextColor,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Code lines aligned to right per mockup
                        Container(
                          width: double.infinity,
                          alignment: Alignment.centerRight,
                          child: Text(
                            "final stream = supabase\nfrom('messages').\nstream(primaryKey: ['id']).\n;eq('conversation_id', convId)\n\n;stream.listen((data) => updateUI(data))",
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              height: 1.5,
                              color: bodyTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Section Title: "المرفقات والمصادر"
                  Text(
                    "المرفقات والمصادر",
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: primaryTextColor,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Attachment Card: PDF
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor, width: 1.2),
                    ),
                    child: Row(
                      textDirection: TextDirection.rtl,
                      children: [
                        // PDF Badge on Right
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: sageColor, width: 1.4),
                          ),
                          child: Center(
                            child: Text(
                              "PDF",
                              style: TextStyle(
                                color: sageColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Title & Size in Middle
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                "شرائح الدرس والرسومات البيانية (PDF)",
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: primaryTextColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "MB 4.2",
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: subtextColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Download Arrow on Left
                        GestureDetector(
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text("بدأ تحميل شرائح الدرس...", style: TextStyle(fontFamily: 'Cairo')),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                          child: Icon(
                            Icons.download_rounded,
                            color: sageColor,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                ],
              ),
            ),

            // 4. Bottom Action Bar: "الدرس السابق" & "الدرس التالي" matching mockup placement
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  children: [
                    // Right button: "الدرس السابق"
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text("جاري الانتقال للدرس السابق...", style: TextStyle(fontFamily: 'Cairo')),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF0B171F) : Colors.white,
                            borderRadius: BorderRadius.circular(23),
                            border: Border.all(
                              color: isDark ? const Color(0xFF2C4350) : const Color(0xFFA5C4AF),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            textDirection: TextDirection.rtl,
                            children: [
                              Icon(
                                Icons.chevron_left_rounded,
                                color: sageColor,
                                size: 20,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "الدرس السابق",
                                style: TextStyle(
                                  color: primaryTextColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Left button: "الدرس التالي"
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text("جاري تحميل الدرس التالي...", style: TextStyle(fontFamily: 'Cairo')),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF0E202B) : const Color(0xFFEBF3ED),
                            borderRadius: BorderRadius.circular(23),
                            border: Border.all(
                              color: isDark ? const Color(0xFF2C4350) : const Color(0xFFA5C4AF),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            textDirection: TextDirection.rtl,
                            children: [
                              Text(
                                "الدرس التالي",
                                style: TextStyle(
                                  color: primaryTextColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.chevron_left_rounded,
                                color: sageColor,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
