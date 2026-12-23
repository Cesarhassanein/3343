import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../core/services/post_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../../../../core/services/story_service.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../widgets/audience_selection_sheet.dart';
import '../widgets/comments_privacy_sheet.dart';

class PostPublishSettingsScreen extends StatefulWidget {
  final String content;
  final List<Uint8List> imagesBytes;
  final String? location;
  final List<String> taggedFriends;
  final AudienceType initialAudience;
  final Set<String> initialCustomAudience;
  final Set<String> initialExceptAudience;
  final bool initialAllowComments;
  final AudienceType initialWhoCanComment;
  final Set<String> initialCustomCommenters;
  final Set<String> initialExceptCommenters;
  final bool? initialDarkMode;

  const PostPublishSettingsScreen({
    super.key,
    required this.content,
    required this.imagesBytes,
    this.location,
    required this.taggedFriends,
    required this.initialAudience,
    required this.initialCustomAudience,
    required this.initialExceptAudience,
    required this.initialAllowComments,
    required this.initialWhoCanComment,
    required this.initialCustomCommenters,
    required this.initialExceptCommenters,
    this.initialDarkMode,
  });

  @override
  State<PostPublishSettingsScreen> createState() => _PostPublishSettingsScreenState();
}

class _PostPublishSettingsScreenState extends State<PostPublishSettingsScreen> {
  late bool _isDarkMode;

  late AudienceType _audience;
  late Set<String> _customAudience;
  late Set<String> _exceptAudience;

  late bool _allowComments;
  late AudienceType _whoCanComment;
  late Set<String> _customCommenters;
  late Set<String> _exceptCommenters;

  DateTime? _scheduledDateTime;
  bool _shareToStory = false;
  bool _aiLabel = false;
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

    _audience = widget.initialAudience;
    _customAudience = Set.from(widget.initialCustomAudience);
    _exceptAudience = Set.from(widget.initialExceptAudience);

    _allowComments = widget.initialAllowComments;
    _whoCanComment = widget.initialWhoCanComment;
    _customCommenters = Set.from(widget.initialCustomCommenters);
    _exceptCommenters = Set.from(widget.initialExceptCommenters);
  }

  void _openAudienceSheet() {
    AudienceSelectionSheet.show(
      context,
      initialType: _audience,
      initialCustomUsers: _customAudience,
      initialExceptUsers: _exceptAudience,
      onSelected: (type, custom, except) {
        setState(() {
          _audience = type;
          _customAudience = custom;
          _exceptAudience = except;
        });
      },
    );
  }

  void _openCommentsSheet() {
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
  }

  Future<void> _pickScheduleTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduledDateTime ?? now.add(const Duration(hours: 2)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
      builder: (ctx, child) {
        return Theme(
          data: (_isDarkMode ? ThemeData.dark() : ThemeData.light()).copyWith(
            colorScheme: _isDarkMode
                ? const ColorScheme.dark(
                    primary: Color(0xFF1EE37E),
                    onPrimary: Color(0xFF0C1D1D),
                    surface: Color(0xFF0D2321),
                    onSurface: Colors.white,
                  )
                : const ColorScheme.light(
                    primary: Color(0xFF109F6B),
                    onPrimary: Colors.white,
                    surface: Colors.white,
                    onSurface: Color(0xFF0C1D1D),
                  ),
          ),
          child: child!,
        );
      },
    );

    if (date != null && mounted) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_scheduledDateTime ?? now.add(const Duration(hours: 2))),
        builder: (ctx, child) {
          return Theme(
            data: (_isDarkMode ? ThemeData.dark() : ThemeData.light()).copyWith(
              colorScheme: _isDarkMode
                  ? const ColorScheme.dark(
                      primary: Color(0xFF1EE37E),
                      onPrimary: Color(0xFF0C1D1D),
                      surface: Color(0xFF0D2321),
                      onSurface: Colors.white,
                    )
                  : const ColorScheme.light(
                      primary: Color(0xFF109F6B),
                      onPrimary: Colors.white,
                      surface: Colors.white,
                      onSurface: Color(0xFF0C1D1D),
                    ),
            ),
            child: child!,
          );
        },
      );

      if (time != null) {
        setState(() {
          _scheduledDateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
        });
      }
    }
  }

  String _getAudienceTitle() {
    switch (_audience) {
      case AudienceType.public:
        return "العامة";
      case AudienceType.friends:
        return "الأصدقاء";
      case AudienceType.custom:
        return "أشخاص محددون (${_customAudience.length})";
      case AudienceType.except:
        return "باستثناء (${_exceptAudience.length})";
    }
  }

  String _getCommentsTitle() {
    if (!_allowComments) return "معطلة";
    switch (_whoCanComment) {
      case AudienceType.public:
        return "العامة";
      case AudienceType.friends:
        return "الأصدقاء";
      case AudienceType.custom:
        return "أشخاص محددون (${_customCommenters.length})";
      case AudienceType.except:
        return "باستثناء (${_exceptCommenters.length})";
    }
  }

  void _onPublish() {
    if (_isPublishing) return;
    _isPublishing = true;

    final user = AuthService.instance.currentUser;
    final imagesToUpload = List<Uint8List>.from(widget.imagesBytes);
    final rawContent = widget.content;
    final loc = widget.location;
    final tagged = widget.taggedFriends;
    final shareStory = _shareToStory;
    final aiLabel = _aiLabel;
    final scheduled = _scheduledDateTime;
    final messenger = ScaffoldMessenger.of(context);

    // Return to Home immediately and process upload + publishing in background
    Navigator.popUntil(context, (route) => route.isFirst);

    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                scheduled != null
                    ? "جاري جدولة المنشور في الخلفية... ⏳"
                    : "جاري رفع ونشر المنشور في الخلفية... ⏳",
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF0D2321),
        duration: const Duration(seconds: 4),
      ),
    );

    () async {
      try {
        List<String> mediaUrls = [];
        for (int i = 0; i < imagesToUpload.length; i++) {
          final bytes = imagesToUpload[i];
          if (bytes.length > 25 * 1024 * 1024) {
            messenger.showSnackBar(
              const SnackBar(
                content: Text("حجم الصورة يتجاوز الحد المسموح (25 ميجابايت)"),
                backgroundColor: Color(0xFFB91C1C),
              ),
            );
            return;
          }
          final up = await WadiqApiService.instance.uploadImageBytes(
            bytes,
            fileName: 'post_${DateTime.now().millisecondsSinceEpoch}_$i.jpg',
            ownerUsername: user.username,
          );
          if (up != null && up.isNotEmpty) {
            mediaUrls.add(up);
          } else {
            messenger.showSnackBar(
              const SnackBar(
                content: Text("تعذر رفع الصورة، يرجى المحاولة بصورة أصغر حجماً"),
                backgroundColor: Color(0xFFB91C1C),
              ),
            );
            return;
          }
        }

        String formattedContent = rawContent;
        if (loc != null && loc.isNotEmpty) {
          formattedContent += "\n📍 في $loc";
        }
        if (tagged.isNotEmpty) {
          formattedContent += "\nمع: ${tagged.map((u) => '@$u').join(' ')}";
        }

        final ok = await PostService.instance.createPost(
          content: formattedContent,
          mediaUrls: mediaUrls,
          hasAiLabel: aiLabel,
        );

        if (ok && shareStory) {
          try {
            await StoryService.instance.addStory(
              text: formattedContent.isNotEmpty ? formattedContent : "مشاركة من منشور",
              imageBytes: imagesToUpload.isNotEmpty ? imagesToUpload.first : null,
            );
          } catch (_) {}
        }

        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              ok ? "تم نشر المنشور بنجاح ✓" : "تعذر نشر المنشور، حاول مرة أخرى",
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            backgroundColor: ok ? const Color(0xFF109F6B) : const Color(0xFFB91C1C),
            duration: const Duration(seconds: 2),
          ),
        );
      } catch (e) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text("حدث خطأ أثناء النشر: $e"),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
    }();
  }

  @override
  Widget build(BuildContext context) {
    // Theme colors exactly matching mockups 9
    final bgColor = _isDarkMode ? const Color(0xFF081016) : Colors.white;
    final titleColor = _isDarkMode ? Colors.white : const Color(0xFF1C2A20);
    final accentColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF75967E);
    final subtitleColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF4A5A50);
    final dividerColor = _isDarkMode ? const Color(0xFF16252C) : const Color(0xFFE5EDE7);
    final chevronColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF1C2A20);
    final switchActiveColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF759D80);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: Column(
            children: [
              // 1. Top Header Bar: Back arrow `←` on left, `إعدادات المنشور` in center
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    children: [
                      // Back arrow on left in LTR context
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          Icons.arrow_back_rounded,
                          color: titleColor,
                          size: 24,
                        ),
                        onPressed: () => Navigator.pop(context),
                      ),
                      Expanded(
                        child: Center(
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _isDarkMode = !_isDarkMode;
                              });
                            },
                            child: Text(
                              "إعدادات المنشور",
                              style: TextStyle(
                                color: titleColor,
                                fontSize: 17.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 36), // Balance spacing
                    ],
                  ),
                ),
              ),
              Divider(color: dividerColor, height: 1, thickness: 1),

              // 2. Settings Rows List
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    // Row 1: جمهور المنشور (Audience)
                    _buildSettingTile(
                      icon: Icons.public_rounded,
                      title: "جمهور المنشور",
                      subtitle: _getAudienceTitle(),
                      onTap: _openAudienceSheet,
                      titleColor: titleColor,
                      subtitleColor: subtitleColor,
                      iconColor: accentColor,
                      chevronColor: chevronColor,
                    ),
                    Divider(color: dividerColor, height: 1, thickness: 1),

                    // Row 2: الأشخاص الذين يمكنهم التعليق (Comments Privacy)
                    _buildSettingTile(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: "الأشخاص الذين يمكنهم التعليق",
                      subtitle: _getCommentsTitle(),
                      onTap: _openCommentsSheet,
                      titleColor: titleColor,
                      subtitleColor: subtitleColor,
                      iconColor: accentColor,
                      chevronColor: chevronColor,
                    ),
                    Divider(color: dividerColor, height: 1, thickness: 1),

                    // Row 3: خيارات الجدولة (Scheduling Options)
                    _buildSettingTile(
                      icon: Icons.access_time_rounded,
                      title: "خيارات الجدولة",
                      subtitle: _scheduledDateTime == null
                          ? "يمكنك النشر الآن أو الجدولة لوقت لاحق."
                          : "مجدول في: ${_scheduledDateTime!.year}/${_scheduledDateTime!.month}/${_scheduledDateTime!.day} ${_scheduledDateTime!.hour}:${_scheduledDateTime!.minute}",
                      onTap: _pickScheduleTime,
                      titleColor: titleColor,
                      subtitleColor: subtitleColor,
                      iconColor: accentColor,
                      chevronColor: chevronColor,
                    ),
                    Divider(color: dividerColor, height: 1, thickness: 1),

                    // Row 4: مشاركة في قصة (Share to Story with Switch)
                    _buildSwitchTile(
                      icon: Icons.add_rounded,
                      title: "مشاركة في قصة",
                      subtitle: "اختر مشاركة منشورك في قصتك.",
                      value: _shareToStory,
                      onChanged: (val) => setState(() => _shareToStory = val),
                      titleColor: titleColor,
                      subtitleColor: subtitleColor,
                      iconColor: accentColor,
                      switchActiveColor: switchActiveColor,
                    ),
                    Divider(color: dividerColor, height: 1, thickness: 1),

                    // Row 5: إضافة تسمية ذكاء اصطناعي (AI Label with Switch)
                    _buildSwitchTile(
                      icon: Icons.auto_awesome_rounded,
                      title: "إضافة تسمية ذكاء اصطناعي",
                      subtitle: "يجب عليك إضافة تسمية إلى بعض عناصر المحتوى الواقعي الذي يتم إنشاؤه بواسطة الذكاء الاصطناعي.",
                      value: _aiLabel,
                      onChanged: (val) => setState(() => _aiLabel = val),
                      titleColor: titleColor,
                      subtitleColor: subtitleColor,
                      iconColor: accentColor,
                      switchActiveColor: switchActiveColor,
                    ),
                  ],
                ),
              ),

              // 3. Bottom Publish Button (نشر)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isPublishing ? null : _onPublish,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isDarkMode ? Colors.transparent : const Color(0xFF759D80),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      side: _isDarkMode
                          ? const BorderSide(color: Color(0xFF2E483A), width: 1.3)
                          : BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(26),
                      ),
                    ),
                    child: _isPublishing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text(
                            "نشر",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color titleColor,
    required Color subtitleColor,
    required Color iconColor,
    required Color chevronColor,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            // Right icon in RTL
            Icon(icon, color: iconColor, size: 24),
            const SizedBox(width: 14),

            // Title and Subtitle in middle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: subtitleColor,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),

            // Left Chevron `>` in RTL
            Directionality(
              textDirection: TextDirection.ltr,
              child: Icon(
                Icons.chevron_right_rounded,
                color: chevronColor,
                size: 22,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Color titleColor,
    required Color subtitleColor,
    required Color iconColor,
    required Color switchActiveColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Right icon in RTL
          Icon(icon, color: iconColor, size: 24),
          const SizedBox(width: 14),

          // Title and Subtitle in middle
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: titleColor,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: subtitleColor,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Left Switch
          Switch(
            value: value,
            activeColor: switchActiveColor,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
