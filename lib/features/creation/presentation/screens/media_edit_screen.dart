import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/reel_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../widgets/audience_selection_sheet.dart';
import '../widgets/comments_privacy_sheet.dart';
import 'reel_publish_preview_screen.dart';

class MediaEditScreen extends StatefulWidget {
  final String mediaPath;
  final dynamic mediaBytes;
  final bool isVideo;
  final String soundTitle;
  final bool isStoryInitial;
  final bool? initialDarkMode;

  const MediaEditScreen({
    super.key,
    required this.mediaPath,
    this.mediaBytes,
    required this.isVideo,
    this.soundTitle = "الصوت الأصلي",
    this.isStoryInitial = false,
    this.initialDarkMode,
  });

  @override
  State<MediaEditScreen> createState() => _MediaEditScreenState();
}

class _MediaEditScreenState extends State<MediaEditScreen> {
  late bool _isDarkMode;

  // Video player for video editing
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;

  // Settings State
  AudienceType _audience = AudienceType.public;
  Set<String> _customAudienceUsers = {};
  Set<String> _exceptAudienceUsers = {};

  bool _allowComments = true;
  AudienceType _whoCanComment = AudienceType.public;
  Set<String> _customCommenters = {};
  Set<String> _exceptCommenters = {};

  // Text / Stickers overlays
  final List<Map<String, dynamic>> _textOverlays = [];
  bool _isDraggingOverlay = false;
  bool _isOverTrash = false;

  // Active filter
  String _activeFilter = 'طبيعي';
  ColorFilter? _colorFilter;

  // Trimming
  double _trimStart = 0.0;
  double _trimEnd = 1.0;

  // Publishing Story state
  bool _isPublishingStory = false;

  @override
  void initState() {
    super.initState();
    final themeParam = Uri.base.queryParameters['theme'];
    if (widget.initialDarkMode != null) {
      _isDarkMode = widget.initialDarkMode!;
    } else if (themeParam == 'light') {
      _isDarkMode = false;
    } else if (themeParam == 'dark') {
      _isDarkMode = true;
    } else {
      _isDarkMode = AuthSessionTheme.isDarkMode;
    }

    if (widget.isVideo) {
      _initVideoPlayer();
    }
  }

  void _initVideoPlayer() {
    try {
      final path = widget.mediaPath;
      if (path.startsWith('http')) {
        _videoController = VideoPlayerController.networkUrl(Uri.parse(path));
      } else {
        _videoController = VideoPlayerController.networkUrl(Uri.parse(path));
      }
      _videoController?.initialize().then((_) {
        if (mounted) {
          setState(() => _isVideoInitialized = true);
          _videoController?.setLooping(true);
          _videoController?.play();
        }
      }).catchError((_) {});
    } catch (_) {}
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  void _openSettingsDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: WadiqColors.darkCharcoal,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: WadiqColors.surfaceBorder, width: 1.5)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("إعدادات المنشور والخصوصية", style: WadiqTypography.titleLarge),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close, color: WadiqColors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 1. من يمكنه مشاهدة المنشور
              _buildSettingsTile(
                icon: Icons.visibility_outlined,
                title: "من يمكنه مشاهدة هذا المنشور",
                subtitle: _getAudienceSummary(),
                onTap: () {
                  Navigator.pop(ctx);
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
                },
              ),
              const SizedBox(height: 10),

              // 2. خصوصية الفيديو والتعليقات
              _buildSettingsTile(
                icon: Icons.chat_bubble_outline_rounded,
                title: "خصوصية التعليقات",
                subtitle: _allowComments
                    ? "مفعلة (${_getCommentsSummary()})"
                    : "التعليقات معطلة",
                onTap: () {
                  Navigator.pop(ctx);
                  CommentsPrivacySheet.show(
                    context,
                    initialAllowComments: _allowComments,
                    initialWhoCanComment: _whoCanComment,
                    initialCustomCommenters: _customCommenters,
                    initialExceptCommenters: _exceptCommenters,
                    onSaved: (allow, who, custom, except) {
                      setState(() {
                        _allowComments = allow;
                        _whoCanComment = who;
                        _customCommenters = custom;
                        _exceptCommenters = except;
                      });
                    },
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  String _getAudienceSummary() {
    switch (_audience) {
      case AudienceType.public:
        return "للجميع (العامة)";
      case AudienceType.friends:
        return "الأصدقاء فقط";
      case AudienceType.custom:
        return "أشخاص محددون (${_customAudienceUsers.length})";
      case AudienceType.except:
        return "باستثناء (${_exceptAudienceUsers.length})";
    }
  }

  String _getCommentsSummary() {
    switch (_whoCanComment) {
      case AudienceType.public:
        return "للجميع";
      case AudienceType.friends:
        return "الأصدقاء";
      case AudienceType.custom:
        return "أشخاص محددون (${_customCommenters.length})";
      case AudienceType.except:
        return "باستثناء (${_exceptCommenters.length})";
    }
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: WadiqColors.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: WadiqColors.elevatedSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: WadiqColors.primaryAmber, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: WadiqTypography.titleMedium.copyWith(fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: WadiqTypography.caption),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: WadiqColors.textMuted),
          ],
        ),
      ),
    );
  }

  void _showAddTextDialog() {
    final textController = TextEditingController();
    Color selectedColor = Colors.white;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: WadiqColors.darkCharcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final colors = [
              Colors.white,
              WadiqColors.primaryAmber,
              Colors.cyanAccent,
              Colors.redAccent,
              Colors.greenAccent,
              Colors.purpleAccent,
              Colors.pinkAccent,
            ];

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("إضافة نص على المحتوى", style: WadiqTypography.titleLarge),
                  const SizedBox(height: 12),
                  TextField(
                    controller: textController,
                    autofocus: true,
                    style: TextStyle(color: selectedColor, fontSize: 18, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      hintText: "اكتب النص هنا...",
                      hintStyle: const TextStyle(color: Colors.white38),
                      filled: true,
                      fillColor: WadiqColors.cardSurface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: colors.map((c) {
                      final isSel = selectedColor == c;
                      return GestureDetector(
                        onTap: () => setDialogState(() => selectedColor = c),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSel ? Colors.white : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        final txt = textController.text.trim();
                        if (txt.isNotEmpty) {
                          setState(() {
                            _textOverlays.add({
                              'text': txt,
                              'color': selectedColor,
                              'offset': const Offset(60, 200),
                            });
                          });
                        }
                        Navigator.pop(ctx);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: WadiqColors.primaryAmber,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text("تأكيد وإضافة النص", style: TextStyle(fontWeight: FontWeight.bold)),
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

  void _showTrimDialog() {
    double tempStart = _trimStart;
    double tempEnd = _trimEnd;

    showModalBottomSheet(
      context: context,
      backgroundColor: WadiqColors.darkCharcoal,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setTrimState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("قص وتحديد طول الفيديو", style: WadiqTypography.titleLarge),
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close, color: Colors.white60)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text("اسحب المقابض لتحديد بداية ونهاية المقطع المطلوب:", style: WadiqTypography.caption),
                  const SizedBox(height: 20),
                  RangeSlider(
                    values: RangeValues(tempStart, tempEnd),
                    min: 0.0,
                    max: 1.0,
                    divisions: 20,
                    activeColor: WadiqColors.primaryAmber,
                    inactiveColor: WadiqColors.surfaceBorder,
                    labels: RangeLabels(
                      "${(tempStart * 60).round()}ث",
                      "${(tempEnd * 60).round()}ث",
                    ),
                    onChanged: (RangeValues values) {
                      setTrimState(() {
                        tempStart = values.start;
                        tempEnd = values.end;
                      });
                    },
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _trimStart = tempStart;
                          _trimEnd = tempEnd;
                        });
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("تم تطبيق حدود القص بنجاح! ✂️")),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: WadiqColors.primaryAmber,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text("تطبيق القص", style: TextStyle(fontWeight: FontWeight.bold)),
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

  void _showStickersDialog() {
    final stickers = [
      "🔥", "✨", "🎓", "📚", "💡", "🧠", "❤️", "⚡",
      "🚀", "👏", "🎯", "💯", "🏆", "🌟", "🎉", "👌",
      "📌", "⭐", "💪", "📖", "✏️", "🔬", "💻", "🤖",
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: WadiqColors.darkCharcoal,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("اختر ملصقاً أو إيموجي", style: WadiqTypography.titleLarge),
              const SizedBox(height: 16),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: stickers.map((s) {
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _textOverlays.add({
                          'text': s,
                          'color': Colors.white,
                          'fontSize': 42.0,
                          'offset': const Offset(120, 240),
                        });
                      });
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      width: 50,
                      height: 50,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: WadiqColors.cardSurface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(s, style: const TextStyle(fontSize: 28)),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showFiltersDialog() {
    final filters = [
      {'name': 'طبيعي', 'matrix': null},
      {
        'name': 'سينمائي',
        'matrix': const ColorFilter.matrix([
          1.2, 0, 0, 0, 10,
          0, 1.1, 0, 0, 5,
          0, 0, 0.9, 0, -10,
          0, 0, 0, 1, 0,
        ]),
      },
      {
        'name': 'دافئ',
        'matrix': const ColorFilter.matrix([
          1.3, 0, 0, 0, 20,
          0, 1.1, 0, 0, 10,
          0, 0, 0.8, 0, -20,
          0, 0, 0, 1, 0,
        ]),
      },
      {
        'name': 'أبيض وأسود',
        'matrix': const ColorFilter.matrix([
          0.33, 0.59, 0.11, 0, 0,
          0.33, 0.59, 0.11, 0, 0,
          0.33, 0.59, 0.11, 0, 0,
          0, 0, 0, 1, 0,
        ]),
      },
      {
        'name': 'نيون',
        'matrix': const ColorFilter.matrix([
          0.8, 0, 0, 0, 0,
          0, 1.4, 0, 0, 30,
          0, 0, 1.5, 0, 40,
          0, 0, 0, 1, 0,
        ]),
      },
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: WadiqColors.darkCharcoal,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("اختر الفلتر البصري", style: WadiqTypography.titleLarge),
              const SizedBox(height: 16),
              SizedBox(
                height: 90,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: filters.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (context, idx) {
                    final item = filters[idx];
                    final name = item['name'] as String;
                    final isSel = _activeFilter == name;

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _activeFilter = name;
                          _colorFilter = item['matrix'] as ColorFilter?;
                        });
                        Navigator.pop(ctx);
                      },
                      child: Column(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSel ? WadiqColors.primaryAmber : Colors.white24,
                                width: isSel ? 2.5 : 1,
                              ),
                              gradient: LinearGradient(
                                colors: isSel
                                    ? [WadiqColors.primaryAmber, WadiqColors.amberDark]
                                    : [Colors.grey.shade800, Colors.grey.shade900],
                              ),
                            ),
                            child: Icon(
                              Icons.filter_vintage_rounded,
                              color: isSel ? Colors.black : Colors.white70,
                              size: 26,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            name,
                            style: TextStyle(
                              color: isSel ? WadiqColors.primaryAmber : Colors.white70,
                              fontSize: 12,
                              fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _publishDirectlyAsStory() async {
    setState(() => _isPublishingStory = true);

    String finalVideoUrl = widget.mediaPath;

    // If local bytes, upload
    if (widget.mediaBytes != null && widget.mediaBytes is Uint8List) {
      try {
        final user = AuthService.instance.currentUser;
        final up = await WadiqApiService.instance.uploadVideoBytes(
          widget.mediaBytes as Uint8List,
          fileName: 'story_${DateTime.now().millisecondsSinceEpoch}.mp4',
          ownerUsername: user.username,
        );
        if (up != null) {
          finalVideoUrl = up;
        }
      } catch (_) {}
    }

    await ReelService.instance.createReel(
      videoUrl: finalVideoUrl,
      caption: "قصة جديدة 🌟",
      soundTitle: widget.soundTitle,
    );

    if (!mounted) return;
    setState(() => _isPublishingStory = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("تم نشر قصتك بنجاح! تظهر الآن لأصدقائك في شريط القصص 🌟"),
        backgroundColor: WadiqColors.success,
      ),
    );

    Navigator.popUntil(context, (route) => route.isFirst);
  }

  void _onNextPressed() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReelPublishPreviewScreen(
          mediaPath: widget.mediaPath,
          mediaBytes: widget.mediaBytes,
          isVideo: widget.isVideo,
          soundTitle: widget.soundTitle,
          audience: _audience,
          customAudienceUsers: _customAudienceUsers,
          exceptAudienceUsers: _exceptAudienceUsers,
          allowComments: _allowComments,
          whoCanComment: _whoCanComment,
          customCommenters: _customCommenters,
          exceptCommenters: _exceptCommenters,
          activeFilter: _activeFilter,
        ),
      ),
    );
  }

  void _showOverlayActionSheet(Map<String, dynamic> item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: WadiqColors.darkCharcoal,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("خيارات العنصر: ${item['text']}", style: WadiqTypography.titleMedium),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.delete_forever_rounded, color: Colors.redAccent),
              title: const Text("حذف هذا العنصر 🗑️", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
              onTap: () {
                setState(() => _textOverlays.remove(item));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("تم حذف العنصر 🗑️"), duration: Duration(seconds: 1)),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Colors matching user mockups for Screen 6
    final Color bgColor = _isDarkMode ? const Color(0xFF070F19) : const Color(0xFFF9FAF9);
    final Color centerIndicatorColor = _isDarkMode ? const Color(0xFF5A7863) : const Color(0xFF75967E);
    final Color centerTextColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF587661);
    final Color topChevronColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF3D5444);
    final Color sideCircleBorder = _isDarkMode ? const Color(0xFF2E4235) : const Color(0xFFCBD9CF);
    final Color sideIconColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF75967E);
    final Color sideLabelColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF3D5444);
    final Color pillBorderColor = _isDarkMode ? const Color(0xFF334B3B) : const Color(0xFFCBD9CF);
    final Color pillTextColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF3D5444);

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Media Display with active Filter or Mockup placeholder
          ColorFiltered(
            colorFilter: _colorFilter ?? const ColorFilter.mode(Colors.transparent, BlendMode.multiply),
            child: widget.isVideo
                ? (_videoController != null && _isVideoInitialized
                    ? Center(
                        child: AspectRatio(
                          aspectRatio: _videoController!.value.aspectRatio,
                          child: VideoPlayer(_videoController!),
                        ),
                      )
                    : Container(
                        color: bgColor,
                        alignment: Alignment.center,
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _isDarkMode = !_isDarkMode;
                              AuthSessionTheme.isDarkMode = _isDarkMode;
                            });
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 24,
                                height: 2.5,
                                decoration: BoxDecoration(
                                  color: centerIndicatorColor,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                "جاري تهيئة الفيديو...",
                                style: TextStyle(
                                  color: centerTextColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ))
                : (widget.mediaBytes != null && widget.mediaBytes is Uint8List
                    ? Image.memory(
                        widget.mediaBytes as Uint8List,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                      )
                    : Container(
                        color: bgColor,
                        child: Center(
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _isDarkMode = !_isDarkMode;
                                AuthSessionTheme.isDarkMode = _isDarkMode;
                              });
                            },
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 24,
                                  height: 2.5,
                                  decoration: BoxDecoration(
                                    color: centerIndicatorColor,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  "جاري تهيئة الفيديو...",
                                  style: TextStyle(
                                    color: centerTextColor,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )),
          ),

          // Render Text Overlays
          ..._textOverlays.map((item) {
            final offset = item['offset'] as Offset;
            final text = item['text'] as String;
            final color = item['color'] as Color? ?? Colors.white;
            final fontSize = item['fontSize'] as double? ?? 22.0;

            return Positioned(
              left: offset.dx,
              top: offset.dy,
              child: GestureDetector(
                onPanStart: (_) {
                  setState(() => _isDraggingOverlay = true);
                },
                onPanUpdate: (details) {
                  final newOffset = Offset(
                    offset.dx + details.delta.dx,
                    offset.dy + details.delta.dy,
                  );
                  final isOver = newOffset.dy > MediaQuery.of(context).size.height - 200;
                  setState(() {
                    item['offset'] = newOffset;
                    _isOverTrash = isOver;
                  });
                },
                onPanEnd: (_) {
                  final screenHeight = MediaQuery.of(context).size.height;
                  final curOffset = item['offset'] as Offset;
                  if (curOffset.dy > screenHeight - 200) {
                    setState(() {
                      _textOverlays.remove(item);
                      _isDraggingOverlay = false;
                      _isOverTrash = false;
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("تم حذف العنصر 🗑️"),
                        duration: Duration(seconds: 1),
                        backgroundColor: Colors.redAccent,
                      ),
                    );
                  } else {
                    setState(() {
                      _isDraggingOverlay = false;
                      _isOverTrash = false;
                    });
                  }
                },
                onTap: () {
                  _showOverlayActionSheet(item);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.45),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24, width: 0.8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        text,
                        style: TextStyle(
                          color: color,
                          fontSize: fontSize,
                          fontWeight: FontWeight.bold,
                          shadows: const [Shadow(color: Colors.black, blurRadius: 4)],
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => setState(() => _textOverlays.remove(item)),
                        child: const Icon(Icons.close_rounded, color: Colors.white70, size: 16),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),

          // Trash bin drop zone when dragging
          if (_isDraggingOverlay)
            Positioned(
              bottom: 80,
              left: 0,
              right: 0,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    color: _isOverTrash ? Colors.red : Colors.black87,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: _isOverTrash ? Colors.white : Colors.redAccent, width: 2),
                    boxShadow: [
                      BoxShadow(color: Colors.red.withOpacity(0.4), blurRadius: 16, spreadRadius: 2),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.delete_outline_rounded, color: _isOverTrash ? Colors.white : Colors.redAccent, size: 24),
                      const SizedBox(width: 8),
                      Text(
                        _isOverTrash ? "أفلت للحذف الآن 🗑️" : "اسحب إلى هنا للحذف",
                        style: TextStyle(
                          color: _isOverTrash ? Colors.white : Colors.redAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Top Bar (Back chevron on top right strictly pointing left as in mockup)
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: IconButton(
                    icon: Icon(Icons.chevron_left_rounded, color: topChevronColor, size: 28),
                    onPressed: () {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      }
                    },
                  ),
                ),
              ),
            ),
          ),

          // Right Side Action Buttons:
          // 1. Settings (الإعدادات)
          // 2. Aa Text (نص Aa)
          // 3. Trim (قص)
          // 4. Stickers (ملصقات)
          // 5. Filters (فلاتر)
          SafeArea(
            child: Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 1. Settings
                    _buildSideTool(
                      icon: Icons.settings_outlined,
                      label: "الإعدادات",
                      borderColor: sideCircleBorder,
                      iconColor: sideIconColor,
                      labelColor: sideLabelColor,
                      onTap: _openSettingsDialog,
                    ),
                    const SizedBox(height: 16),

                    // 2. Aa Text (نص Aa)
                    _buildSideTool(
                      customIcon: Text(
                        "Tᴛ",
                        style: TextStyle(
                          color: sideIconColor,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      label: "Aa نص",
                      borderColor: sideCircleBorder,
                      iconColor: sideIconColor,
                      labelColor: sideLabelColor,
                      onTap: _showAddTextDialog,
                    ),
                    const SizedBox(height: 16),

                    // 3. Trim (قص)
                    _buildSideTool(
                      icon: Icons.content_cut_rounded,
                      label: "قص",
                      borderColor: sideCircleBorder,
                      iconColor: sideIconColor,
                      labelColor: sideLabelColor,
                      onTap: _showTrimDialog,
                    ),
                    const SizedBox(height: 16),

                    // 4. Stickers (ملصقات)
                    _buildSideTool(
                      icon: Icons.sentiment_satisfied_outlined,
                      label: "ملصقات",
                      borderColor: sideCircleBorder,
                      iconColor: sideIconColor,
                      labelColor: sideLabelColor,
                      onTap: _showStickersDialog,
                    ),
                    const SizedBox(height: 16),

                    // 5. Filters (فلاتر)
                    _buildSideTool(
                      icon: Icons.auto_awesome_rounded,
                      label: "فلاتر",
                      borderColor: sideCircleBorder,
                      iconColor: sideIconColor,
                      labelColor: sideLabelColor,
                      onTap: _showFiltersDialog,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Bottom Bar (Button 1: القصة | Button 2: التالي)
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Row(
                    children: [
                      // Right in RTL: القصة
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: _isPublishingStory ? null : _publishDirectlyAsStory,
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: pillBorderColor, width: 1.2),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                              padding: EdgeInsets.zero,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  "القصة",
                                  style: TextStyle(
                                    color: pillTextColor,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(Icons.history_toggle_off_rounded, color: pillTextColor, size: 20),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Left in RTL: التالي
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: _onNextPressed,
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: pillBorderColor, width: 1.2),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                              padding: EdgeInsets.zero,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  "التالي",
                                  style: TextStyle(
                                    color: pillTextColor,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(Icons.arrow_back_rounded, color: pillTextColor, size: 18),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSideTool({
    IconData? icon,
    Widget? customIcon,
    required String label,
    required VoidCallback onTap,
    required Color borderColor,
    required Color iconColor,
    required Color labelColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(color: borderColor, width: 1.2),
            ),
            child: Center(
              child: customIcon ?? Icon(icon, color: iconColor, size: 22),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: labelColor,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
