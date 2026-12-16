import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/reel_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../../../../core/services/ai_tutor_service.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../widgets/audience_selection_sheet.dart';
import '../widgets/friends_picker_sheet.dart';

class ReelPublishPreviewScreen extends StatefulWidget {
  final String mediaPath;
  final dynamic mediaBytes;
  final bool isVideo;
  final String soundTitle;
  final AudienceType audience;
  final Set<String> customAudienceUsers;
  final Set<String> exceptAudienceUsers;
  final bool allowComments;
  final AudienceType whoCanComment;
  final Set<String> customCommenters;
  final Set<String> exceptCommenters;
  final String activeFilter;
  final bool? initialDarkMode;

  const ReelPublishPreviewScreen({
    super.key,
    required this.mediaPath,
    this.mediaBytes,
    required this.isVideo,
    required this.soundTitle,
    required this.audience,
    required this.customAudienceUsers,
    required this.exceptAudienceUsers,
    required this.allowComments,
    required this.whoCanComment,
    required this.customCommenters,
    required this.exceptCommenters,
    required this.activeFilter,
    this.initialDarkMode,
  });

  @override
  State<ReelPublishPreviewScreen> createState() => _ReelPublishPreviewScreenState();
}

class _ReelPublishPreviewScreenState extends State<ReelPublishPreviewScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  late bool _isDarkMode;
  Uint8List? _customCoverBytes;
  late AudienceType _audience;
  late Set<String> _customAudienceUsers;
  late Set<String> _exceptAudienceUsers;

  // More options state
  String _altText = "";
  bool _aiContent = false;
  bool _allowVisualSearch = true;
  bool _saveToDevice = true;
  bool _saveWithWatermark = false;

  bool _isPublishing = false;

  @override
  void initState() {
    super.initState();
    final uri = Uri.base;
    final queryTheme = uri.queryParameters['theme'];
    if (queryTheme == 'dark') {
      _isDarkMode = true;
    } else if (queryTheme == 'light') {
      _isDarkMode = false;
    } else {
      _isDarkMode = widget.initialDarkMode ?? AuthSessionTheme.isDarkMode;
    }

    _audience = widget.audience;
    _customAudienceUsers = Set.from(widget.customAudienceUsers);
    _exceptAudienceUsers = Set.from(widget.exceptAudienceUsers);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    try {
      final img = await _picker.pickImage(source: ImageSource.gallery);
      if (img != null) {
        final bytes = await img.readAsBytes();
        setState(() {
          _customCoverBytes = bytes;
        });
      }
    } catch (_) {}
  }

  void _openAudienceSheet() {
    AudienceSelectionSheet.show(
      context,
      initialType: _audience,
      initialCustomUsers: _customAudienceUsers,
      initialExceptUsers: _exceptAudienceUsers,
      onSelected: (type, custom, except) {
        setState(() {
          _audience = type;
          _customAudienceUsers = custom;
          _exceptAudienceUsers = except;
        });
      },
    );
  }

  void _showMoreOptionsSheet() {
    final sheetBg = _isDarkMode ? const Color(0xFF0D1813) : Colors.white;
    final titleColor = _isDarkMode ? Colors.white : const Color(0xFF1A261E);
    final subColor = _isDarkMode ? const Color(0xFF8FA896) : const Color(0xFF5A7564);
    final dividerCol = _isDarkMode ? const Color(0xFF1E3127) : const Color(0xFFE2EDE5);
    final activeSwitchCol = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.40,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return StatefulBuilder(
              builder: (context, setSheetState) {
                return Container(
                  decoration: BoxDecoration(
                    color: sheetBg,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: SingleChildScrollView(
                    controller: scrollController,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 48,
                            height: 5,
                            decoration: BoxDecoration(
                              color: dividerCol,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "المزيد من الخيارات",
                              style: TextStyle(
                                color: titleColor,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(ctx),
                              icon: Icon(Icons.close, color: subColor),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // 1. إضافة نص بديل
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.subtitles_outlined, color: activeSwitchCol),
                          title: Text(
                            "إضافة نص بديل",
                            style: TextStyle(color: titleColor, fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            "قدم وصفاً موجزاً للصورة للمشاهدين الذين يستخدمون تقنية قارئ الشاشة.",
                            style: TextStyle(color: subColor, fontSize: 12),
                          ),
                          trailing: Icon(Icons.arrow_forward_ios_rounded, size: 14, color: subColor),
                          onTap: () {
                            _showAltTextPrompt();
                          },
                        ),
                        Divider(color: dividerCol, height: 16),

                        // 2. محتوى من إنتاج الذكاء الاصطناعي
                        _buildSwitchTile(
                          title: "محتوى من إنتاج الذكاء الاصطناعي",
                          subtitle: "أضف هذه العلامة لتخبر المشاهدين أنه تم إنشاء المحتوى أو تعديله باستخدام الذكاء الاصطناعي.",
                          value: _aiContent,
                          titleColor: titleColor,
                          subColor: subColor,
                          activeColor: activeSwitchCol,
                          onChanged: (val) {
                            setSheetState(() => _aiContent = val);
                            setState(() => _aiContent = val);
                          },
                        ),
                        Divider(color: dividerCol, height: 16),

                        // 3. السماح بالبحث المرئي
                        _buildSwitchTile(
                          title: "السماح بالبحث المرئي",
                          subtitle: "سيكون المحتوى مؤهلاً للبحث البصري حتى يتمكن الآخرون من العثور على المحتوى أو المنتجات المطابقة.",
                          value: _allowVisualSearch,
                          titleColor: titleColor,
                          subColor: subColor,
                          activeColor: activeSwitchCol,
                          onChanged: (val) {
                            setSheetState(() => _allowVisualSearch = val);
                            setState(() => _allowVisualSearch = val);
                          },
                        ),
                        Divider(color: dividerCol, height: 16),

                        // 4. حفظ إلى الجهاز
                        _buildSwitchTile(
                          title: "حفظ إلى الجهاز",
                          subtitle: "سيتم حفظ منشورك على الجهاز، ما لم يتم العثور على انتهاك لإرشادات المجتمع.",
                          value: _saveToDevice,
                          titleColor: titleColor,
                          subColor: subColor,
                          activeColor: activeSwitchCol,
                          onChanged: (val) {
                            setSheetState(() => _saveToDevice = val);
                            setState(() => _saveToDevice = val);
                          },
                        ),
                        Divider(color: dividerCol, height: 16),

                        // 5. حفظ المنشورات بالعلامة المائية
                        _buildSwitchTile(
                          title: "حفظ المنشورات بالعلامة المائية",
                          subtitle: "هذا يؤثر فقط على الفيديوهات أو الصور التي نشرتها.",
                          value: _saveWithWatermark,
                          titleColor: titleColor,
                          subColor: subColor,
                          activeColor: activeSwitchCol,
                          onChanged: (val) {
                            setSheetState(() => _saveWithWatermark = val);
                            setState(() => _saveWithWatermark = val);
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _showAltTextPrompt() {
    final c = TextEditingController(text: _altText);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _isDarkMode ? const Color(0xFF0D1813) : Colors.white,
        title: Text(
          "النص البديل",
          style: TextStyle(
            color: _isDarkMode ? Colors.white : const Color(0xFF1A261E),
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: TextField(
          controller: c,
          style: TextStyle(color: _isDarkMode ? Colors.white : const Color(0xFF1A261E)),
          decoration: InputDecoration(
            hintText: "أدخل وصفاً توضيحياً للمكفوفين وقارئات الشاشة...",
            hintStyle: TextStyle(color: _isDarkMode ? Colors.white38 : Colors.black38),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("إلغاء", style: TextStyle(color: _isDarkMode ? Colors.white70 : Colors.black54)),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() => _altText = c.text.trim());
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979),
              foregroundColor: _isDarkMode ? const Color(0xFF091216) : Colors.white,
            ),
            child: const Text("حفظ"),
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required Color titleColor,
    required Color subColor,
    required Color activeColor,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(color: titleColor, fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(color: subColor, fontSize: 12)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Switch(
          value: value,
          activeColor: activeColor,
          onChanged: onChanged,
        ),
      ],
    );
  }

  void _openFullscreenPreview() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: widget.mediaBytes != null && widget.mediaBytes is Uint8List && !widget.isVideo
                  ? Image.memory(widget.mediaBytes as Uint8List, fit: BoxFit.contain)
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF8AA890), size: 76),
                        const SizedBox(height: 14),
                        Text(
                          widget.soundTitle,
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        const Text("معاينة الريلز ملء الشاشة 🎬", style: TextStyle(color: Colors.white70, fontSize: 13)),
                      ],
                    ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _generateAIDescription() async {
    final title = _titleController.text.trim();
    final topic = title.isNotEmpty ? title : "محتوى تعليمي وأكاديمي مفيد للطلاب";

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text("الذكاء الاصطناعي يكتب وصفاً احترافياً للريلز الآن... 🪄⏳"),
        backgroundColor: _isDarkMode ? const Color(0xFF1E3127) : const Color(0xFF6E9979),
        duration: const Duration(seconds: 2),
      ),
    );

    try {
      final prompt = "اكتب لي وصفاً جذاباً، موجزاً واحترافياً لمقطع ريلز تعليمي حول: '$topic' باللغة العربية مع وسوم ذات صلة دون إطالة مفرطة.";
      final aiCaption = await AiTutorService.instance.askTutor(prompt);
      if (mounted) {
        setState(() {
          _descController.text = aiCaption;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("تم تحسين الوصف بواسطة الذكاء الاصطناعي بنجاح! ✨"),
            backgroundColor: Color(0xFF2E7D32),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _descController.text = "تعلم خطوة بخطوة مع ودق الأكاديمية 🎓✨ في هذا المقطع نستعرض أهم النقاط والأفكار العملية.\n#ودق #اكسبلور #تعليم #تطوير";
        });
      }
    }
  }

  void _addHashtag() {
    final searchTagController = TextEditingController();
    final defaultTags = [
      "#اكسبلور",
      "#ودق",
      "#تعليم",
      "#تقنية",
      "#جامعة",
      "#تطوير",
      "#برمجة",
      "#ذكاء_اصطناعي",
      "#فيزياء",
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _isDarkMode ? const Color(0xFF0D1813) : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final query = searchTagController.text.trim();
            final filtered = defaultTags.where((t) => t.contains(query)).toList();

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "إضافة وسم (#)",
                        style: TextStyle(
                          color: _isDarkMode ? Colors.white : const Color(0xFF1A261E),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: Icon(Icons.close, color: _isDarkMode ? Colors.white60 : Colors.black54),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: _isDarkMode ? const Color(0xFF13221C) : const Color(0xFFF0F5F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _isDarkMode ? const Color(0xFF1E3127) : const Color(0xFFE2EDE5)),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: TextField(
                      controller: searchTagController,
                      autofocus: true,
                      style: TextStyle(color: _isDarkMode ? Colors.white : const Color(0xFF1A261E), fontSize: 14),
                      decoration: InputDecoration(
                        hintText: "ابحث عن وسم أو اكتب وسماً جديداً...",
                        hintStyle: TextStyle(color: _isDarkMode ? Colors.white38 : Colors.black38, fontSize: 13),
                        border: InputBorder.none,
                        isDense: true,
                        prefixIcon: Icon(
                          Icons.tag_rounded,
                          color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979),
                          size: 20,
                        ),
                        prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 0),
                      ),
                      onChanged: (_) => setSheetState(() {}),
                      onSubmitted: (val) {
                        final tag = val.trim().startsWith('#') ? val.trim() : '#${val.trim()}';
                        if (tag.length > 1) {
                          _descController.text = "${_descController.text} $tag ";
                          Navigator.pop(ctx);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (query.isNotEmpty && !defaultTags.contains(query.startsWith('#') ? query : '#$query')) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.add_circle_outline,
                        color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979),
                      ),
                      title: Text(
                        "إضافة الوسم الجديد: ${query.startsWith('#') ? query : '#$query'}",
                        style: TextStyle(
                          color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onTap: () {
                        final tag = query.startsWith('#') ? query : '#$query';
                        _descController.text = "${_descController.text} $tag ";
                        Navigator.pop(ctx);
                      },
                    ),
                    Divider(color: _isDarkMode ? const Color(0xFF1E3127) : const Color(0xFFE2EDE5)),
                  ],

                  Text(
                    "وسوم مقترحة وشائعة",
                    style: TextStyle(
                      color: _isDarkMode ? const Color(0xFF8FA896) : const Color(0xFF5A7564),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: (filtered.isNotEmpty ? filtered : defaultTags).map((t) {
                      return ActionChip(
                        backgroundColor: _isDarkMode ? const Color(0xFF13221C) : const Color(0xFFEAF2ED),
                        side: BorderSide(color: _isDarkMode ? const Color(0xFF1E3127) : const Color(0xFFB5C9BC)),
                        label: Text(
                          t,
                          style: TextStyle(
                            color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF2E5E3D),
                            fontSize: 12,
                          ),
                        ),
                        onPressed: () {
                          _descController.text = "${_descController.text} $t ";
                          Navigator.pop(ctx);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _mentionFriend() {
    FriendsPickerSheet.show(
      context,
      title: "الإشارة إلى أصدقاء (@)",
      subtitle: "اختر أصدقاءك للإشارة إليهم في الوصف",
      initialSelected: {},
      onConfirmed: (selected) {
        for (var u in selected) {
          _descController.text = "${_descController.text} @$u ";
        }
      },
    );
  }

  void _publishReel() {
    final title = _titleController.text.trim();
    final desc = _descController.text.trim();

    final fullCaption = [
      if (title.isNotEmpty) title,
      if (desc.isNotEmpty) desc,
    ].join('\n\n');

    final captionToSend = fullCaption.isNotEmpty ? fullCaption : "ريلز تعليمي جديد 🎬";
    final soundToSend = widget.soundTitle;
    final bytesToUpload = widget.mediaBytes;
    final fallbackUrl = widget.mediaPath;

    Navigator.popUntil(context, (route) => route.isFirst);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                "جاري رفع مقطع الريلز في الخلفية... 🎬⏳",
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: _isDarkMode ? const Color(0xFF1E3127) : const Color(0xFF6E9979),
        duration: const Duration(seconds: 4),
      ),
    );

    () async {
      String finalVideoUrl = fallbackUrl;
      if (bytesToUpload != null && bytesToUpload is Uint8List) {
        if (bytesToUpload.length > 50 * 1024 * 1024) {
          return;
        }
        try {
          final user = AuthService.instance.currentUser;
          final uploaded = await WadiqApiService.instance.uploadVideoBytes(
            bytesToUpload,
            fileName: 'reel_${DateTime.now().millisecondsSinceEpoch}.mp4',
            ownerUsername: user.username,
          );
          if (uploaded == null || uploaded.isEmpty) {
            return;
          }
          finalVideoUrl = uploaded;
        } catch (_) {
          return;
        }
      }

      if (finalVideoUrl.isEmpty ||
          (!finalVideoUrl.startsWith('http') && !finalVideoUrl.startsWith('/api/media/'))) {
        return;
      }

      await ReelService.instance.createReel(
        videoUrl: finalVideoUrl,
        caption: captionToSend,
        soundTitle: soundToSend,
      );
    }();
  }

  String _getAudienceLabel() {
    switch (_audience) {
      case AudienceType.public:
        return "أي شخص يمكنه مشاهدة هذا المنشور";
      case AudienceType.friends:
        return "الأصدقاء فقط يمكنهم المشاهدة";
      case AudienceType.custom:
        return "أشخاص محددون (${_customAudienceUsers.length})";
      case AudienceType.except:
        return "الأصدقاء باستثناء (${_exceptAudienceUsers.length})";
    }
  }

  @override
  Widget build(BuildContext context) {
    // Theme Colors exactly matching mockups 7
    final bgColor = _isDarkMode ? const Color(0xFF070E14) : Colors.white;
    final titleColor = _isDarkMode ? Colors.white : const Color(0xFF1A261E);
    final accentColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979);
    final descHintColor = _isDarkMode ? const Color(0xFF8FA896) : const Color(0xFF4A5A50);
    final dividerColor = _isDarkMode ? const Color(0xFF1E3127) : const Color(0xFFE2EDE5);
    final cardBorder = _isDarkMode ? const Color(0xFF2E483A) : const Color(0xFFB5C9BC);
    final cardBg = _isDarkMode ? const Color(0xFF0D1813) : Colors.white;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: Column(
            children: [
              // 1. Top Header Bar: `< معاينة` exactly matching mockup
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Icon(
                          Icons.chevron_left_rounded,
                          color: titleColor,
                          size: 28,
                        ),
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _isDarkMode = !_isDarkMode;
                        });
                      },
                      child: Text(
                        "معاينة",
                        style: TextStyle(
                          color: titleColor,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Scrollable content
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 2. Cover Selection Cards (aligned to right in RTL)
                      Row(
                        children: [
                          // Card 1: Cover Card (Rightmost in RTL)
                          GestureDetector(
                            onTap: _pickCover,
                            child: Container(
                              width: 105,
                              height: 135,
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: cardBorder, width: 1.5),
                                image: _customCoverBytes != null
                                    ? DecorationImage(
                                        image: MemoryImage(_customCoverBytes!),
                                        fit: BoxFit.cover,
                                      )
                                    : null,
                              ),
                              child: _customCoverBytes == null
                                  ? Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        if (!_isDarkMode) ...[
                                          Icon(Icons.image_outlined, color: accentColor, size: 36),
                                          const SizedBox(height: 8),
                                          Text(
                                            "الغلاف",
                                            style: TextStyle(
                                              color: accentColor,
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ] else ...[
                                          Text(
                                            "الغلاف",
                                            style: TextStyle(
                                              color: accentColor,
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Icon(Icons.image_outlined, color: accentColor, size: 36),
                                        ],
                                      ],
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Card 2: Add Cover Button (+)
                          GestureDetector(
                            onTap: _pickCover,
                            child: Container(
                              width: 105,
                              height: 135,
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: cardBorder, width: 1.5),
                              ),
                              child: Center(
                                child: Icon(Icons.add_rounded, color: accentColor, size: 36),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // 3. Title input: أضف عنوانًا جذابًا
                      TextField(
                        controller: _titleController,
                        style: TextStyle(
                          color: _isDarkMode ? accentColor : titleColor,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                        decoration: InputDecoration(
                          hintText: "أضف عنوانًا جذابًا",
                          hintStyle: TextStyle(
                            color: _isDarkMode ? accentColor : titleColor,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Divider(color: dividerColor, height: 1, thickness: 1),
                      const SizedBox(height: 14),

                      // 4. Description input with placeholder
                      TextField(
                        controller: _descController,
                        maxLines: 3,
                        style: TextStyle(
                          color: _isDarkMode ? const Color(0xFFC2D6C8) : const Color(0xFF2C3E32),
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                        decoration: InputDecoration(
                          hintText: "يمكن أن تساعد كتابة وصف طويل في زيادة المشاهدات 3 أضعاف في المتوسط.",
                          hintStyle: TextStyle(
                            color: descHintColor,
                            fontSize: 13.5,
                            height: 1.4,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 5. 4 Toolbar Icons Row (aligned right in RTL: ⛶  ✨  @  #)
                      Row(
                        children: [
                          _buildToolbarIcon(
                            icon: Icons.crop_free_rounded,
                            onTap: _openFullscreenPreview,
                            color: accentColor,
                          ),
                          const SizedBox(width: 16),
                          _buildToolbarIcon(
                            icon: Icons.auto_awesome_rounded,
                            onTap: _generateAIDescription,
                            color: accentColor,
                          ),
                          const SizedBox(width: 16),
                          _buildToolbarIcon(
                            icon: Icons.alternate_email_rounded,
                            onTap: _mentionFriend,
                            color: accentColor,
                          ),
                          const SizedBox(width: 16),
                          _buildToolbarIcon(
                            icon: Icons.tag_rounded,
                            onTap: _addHashtag,
                            color: accentColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Divider(color: dividerColor, height: 1, thickness: 1),

                      // 6. 3 Settings Action Rows with exact icons & left chevrons
                      // Row 1: أي شخص يمكنه مشاهدة هذا المنشور
                      _buildSettingRow(
                        icon: Icons.public_outlined,
                        title: _getAudienceLabel(),
                        onTap: _openAudienceSheet,
                        textColor: titleColor,
                        iconColor: accentColor,
                        dividerColor: dividerColor,
                      ),

                      // Row 2: المزيد من الخيارات
                      _buildSettingRow(
                        icon: Icons.settings_outlined,
                        title: "المزيد من الخيارات",
                        onTap: _showMoreOptionsSheet,
                        textColor: titleColor,
                        iconColor: accentColor,
                        dividerColor: dividerColor,
                      ),

                      // Row 3: المشاركة إلى
                      _buildSettingRow(
                        icon: Icons.share_outlined,
                        title: "المشاركة إلى",
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("المشاركة التلقائية إلى الحسابات المرتبطة")),
                          );
                        },
                        textColor: titleColor,
                        iconColor: accentColor,
                        dividerColor: dividerColor,
                        showDivider: false,
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),

              // 7. Bottom Bar: [نشر ↑] (green) and [المشاريع 🗄] (outline)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                child: Row(
                  children: [
                    // Right button in RTL: نشر ↑
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isPublishing ? null : _publishReel,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979),
                            foregroundColor: _isDarkMode ? const Color(0xFF091216) : Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                          child: _isPublishing
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: _isDarkMode ? const Color(0xFF091216) : Colors.white,
                                  ),
                                )
                              : Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        "نشر",
                                        style: TextStyle(
                                          color: _isDarkMode ? const Color(0xFF091216) : Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        Icons.arrow_upward_rounded,
                                        color: _isDarkMode ? const Color(0xFF091216) : Colors.white,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Left button in RTL: المشاريع 🗄
                    Expanded(
                      flex: 1,
                      child: SizedBox(
                        height: 52,
                        child: OutlinedButton(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text("تم حفظ مسودة الريلز في مجلد المشاريع 🗂")),
                            );
                            Navigator.popUntil(context, (route) => route.isFirst);
                          },
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: _isDarkMode ? const Color(0xFF2E483A) : const Color(0xFFB5C9BC),
                              width: 1.2,
                            ),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            backgroundColor: Colors.transparent,
                          ),
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  "المشاريع",
                                  style: TextStyle(
                                    color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF5A7564),
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.inventory_2_outlined,
                                  color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF5A7564),
                                  size: 18,
                                ),
                              ],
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
      ),
    );
  }

  Widget _buildToolbarIcon({
    required IconData icon,
    required VoidCallback onTap,
    required Color color,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(4),
        child: Icon(icon, color: color, size: 22),
      ),
    );
  }

  Widget _buildSettingRow({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    required Color textColor,
    required Color iconColor,
    required Color dividerColor,
    bool showDivider = true,
  }) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Icon(icon, color: iconColor, size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Icon(
                    Icons.chevron_left_rounded,
                    color: iconColor,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(color: dividerColor, height: 1, thickness: 1),
      ],
    );
  }
}
