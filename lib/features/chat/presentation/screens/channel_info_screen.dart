import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/chat_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../moderation/presentation/widgets/moderation_report_dialog.dart';
import '../../../auth/presentation/screens/register_screen.dart';

class ChannelInfoScreen extends StatefulWidget {
  final String title;
  final String subtitle;
  final bool isChannel;
  final String avatarChar;
  final String targetId;
  final bool? initialDarkMode;

  const ChannelInfoScreen({
    super.key,
    this.title = 'قناة الرياضيات العامة',
    this.subtitle = '245 مشترك',
    this.isChannel = true,
    this.avatarChar = 'ق',
    this.targetId = 'math_univ',
    this.initialDarkMode,
  });

  @override
  State<ChannelInfoScreen> createState() => _ChannelInfoScreenState();
}

class _ChannelInfoScreenState extends State<ChannelInfoScreen> {
  late bool _isDarkMode;
  int _selectedTabIndex = 0; // 0: الوسائط, 1: الروابط, 2: الملفات, 3: الأعضاء
  bool _isMuted = false;
  List<MessageModel> _messages = [];

  ConversationSummary? get conv => ChatService.instance.getConversationById(widget.targetId);

  @override
  void initState() {
    super.initState();
    final uri = Uri.base;
    if (uri.queryParameters.containsKey('theme')) {
      _isDarkMode = uri.queryParameters['theme'] != 'light';
    } else {
      _isDarkMode = widget.initialDarkMode ?? AuthSessionTheme.isDarkMode;
    }

    _isMuted = conv?.isMuted ?? false;
    _loadMessages();
  }

  Future<void> _loadMessages() async {
    final msgs = await ChatService.instance.fetchMessages(widget.targetId);
    if (!mounted) return;
    setState(() {
      _messages = msgs;
    });
  }

  void _toggleTheme() {
    setState(() {
      _isDarkMode = !_isDarkMode;
      AuthSessionTheme.isDarkMode = _isDarkMode;
    });
  }

  void _copyLink() {
    final clean = widget.title.replaceAll('@', '').trim();
    final link = "https://wadiq.app/${widget.isChannel ? 'c' : 'u'}/$clean";
    Clipboard.setData(ClipboardData(text: link));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("تم نسخ الرابط بنجاح: $link"),
        backgroundColor: const Color(0xFF759D80),
      ),
    );
  }

  void _showMoreOptions() {
    final isDark = _isDarkMode;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF0F151B) : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.link_rounded, color: Color(0xFF759D80)),
              title: Text("نسخ رابط الحساب / القناة", style: TextStyle(color: isDark ? Colors.white : Colors.black87)),
              onTap: () {
                Navigator.pop(ctx);
                _copyLink();
              },
            ),
            ListTile(
              leading: Icon(
                _isMuted ? Icons.notifications_off_outlined : Icons.notifications_active_outlined,
                color: isDark ? Colors.white70 : Colors.black54,
              ),
              title: Text(_isMuted ? "إلغاء كتم التنبيهات" : "كتم التنبيهات", style: TextStyle(color: isDark ? Colors.white : Colors.black87)),
              onTap: () {
                Navigator.pop(ctx);
                setState(() {
                  _isMuted = !_isMuted;
                  ChatService.instance.toggleMute(widget.targetId);
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(_isMuted ? "تم كتم التنبيهات" : "تم إلغاء كتم التنبيهات")),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.flag_outlined, color: WadiqColors.alert),
              title: const Text("إبلاغ عن محتوى", style: TextStyle(color: WadiqColors.alert)),
              onTap: () {
                Navigator.pop(ctx);
                ModerationReportDialog.show(
                  context,
                  targetType: widget.isChannel ? 'channel' : 'conversation',
                  targetId: widget.targetId,
                  targetTitle: widget.title,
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
    final isDark = _isDarkMode;
    final bgColor = isDark ? const Color(0xFF081016) : Colors.white;
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF1C2A20);
    final sageColor = const Color(0xFF759D80);
    final sageMuted = isDark ? const Color(0xFF8EA996) : const Color(0xFF4A6253);
    final borderColor = isDark ? const Color(0xFF334D40) : const Color(0xFFA5C4AF);
    final dividerColor = isDark ? const Color(0xFF16252C) : const Color(0xFFE5EDE7);
    final barColor = isDark ? const Color(0xFF759D80).withOpacity(0.35) : const Color(0xFFE0E7E2);

    final subscriberText = widget.subtitle.isNotEmpty ? widget.subtitle : "245 مشترك";

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top Header Bar (More & Share on left, Back Arrow on right)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Left Side: More Vert & Share
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _showMoreOptions,
                          child: Icon(
                            Icons.more_vert_rounded,
                            color: sageColor,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        GestureDetector(
                          onTap: _copyLink,
                          child: Icon(
                            Icons.share_outlined,
                            color: sageColor,
                            size: 22,
                          ),
                        ),
                      ],
                    ),

                    // Center Theme Toggle Hint (Invisible tap or discreet)
                    GestureDetector(
                      onTap: _toggleTheme,
                      child: Container(
                        width: 40,
                        height: 30,
                        color: Colors.transparent,
                      ),
                    ),

                    // Right Side: Back Arrow pointing right
                    GestureDetector(
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        color: sageColor,
                        size: 26,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),

            // 2. Avatar Circle with Letter "ق"
            Center(
              child: GestureDetector(
                onTap: _toggleTheme,
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: sageColor,
                      width: 2.2,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      widget.avatarChar.isNotEmpty ? widget.avatarChar : "ق",
                      style: TextStyle(
                        color: isDark ? Colors.white : const Color(0xFF4A6253),
                        fontSize: 44,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // 3. Title Pill / Bar (Green Sage Capsule)
            Container(
              width: 140,
              height: 14,
              decoration: BoxDecoration(
                color: sageColor,
                borderRadius: BorderRadius.circular(7),
              ),
            ),

            const SizedBox(height: 10),

            // 4. Subscribers Count ("245 مشترك")
            Text(
              subscriberText,
              style: TextStyle(
                color: primaryTextColor,
                fontSize: 14,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),

            const SizedBox(height: 22),

            // 5. Four Action Buttons (المزيد | بحث | رابط الحساب | كتم)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Button 1: المزيد (Three dots)
                    _buildActionButton(
                      iconWidget: Icon(Icons.more_horiz_rounded, color: sageColor, size: 22),
                      label: "المزيد",
                      borderColor: borderColor,
                      labelColor: sageMuted,
                      onTap: _showMoreOptions,
                    ),

                    // Button 2: بحث (Search)
                    _buildActionButton(
                      iconWidget: Icon(Icons.search_rounded, color: sageColor, size: 22),
                      label: "بحث",
                      borderColor: borderColor,
                      labelColor: sageMuted,
                      onTap: () {},
                    ),

                    // Button 3: رابط الحساب (Link)
                    _buildActionButton(
                      iconWidget: Icon(Icons.link_rounded, color: sageColor, size: 24),
                      label: "رابط الحساب",
                      borderColor: borderColor,
                      labelColor: sageMuted,
                      onTap: _copyLink,
                    ),

                    // Button 4: كتم (Active Bell)
                    _buildActionButton(
                      iconWidget: Icon(
                        _isMuted ? Icons.notifications_off_outlined : Icons.notifications_active_outlined,
                        color: sageColor,
                        size: 22,
                      ),
                      label: _isMuted ? "مكتوم" : "كتم",
                      borderColor: borderColor,
                      labelColor: sageMuted,
                      onTap: () {
                        setState(() => _isMuted = !_isMuted);
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 22),

            // 6. Info & Bio Card (الوصف والمعلومات)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor, width: 1.4),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header: "الوصف والمعلومات"
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        "الوصف والمعلومات",
                        style: TextStyle(
                          color: sageMuted,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Description Placeholder Line 1
                    Container(
                      width: double.infinity,
                      height: 11,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Description Placeholder Line 2
                    Container(
                      width: double.infinity,
                      height: 11,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Subtle Divider
                    Container(
                      height: 1,
                      color: isDark ? const Color(0xFF1B2D24) : const Color(0xFFE5EDE7),
                    ),

                    const SizedBox(height: 14),

                    // Academic Handle Row (LTR direction so Copy Icon is strictly on Left and Handle is strictly on Right)
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Copy Icon on Left
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(const ClipboardData(text: "@math_univ"));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text("تم نسخ المعرف الأكاديمي")),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Icon(
                                Icons.copy_rounded,
                                color: sageColor,
                                size: 21,
                              ),
                            ),
                          ),

                          // Academic Handle label and bar on Right
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                "المعرف الأكاديمي",
                                style: TextStyle(
                                  color: sageMuted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                width: 125,
                                height: 13,
                                decoration: BoxDecoration(
                                  color: sageColor,
                                  borderRadius: BorderRadius.circular(6.5),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // 7. Tabs Row (الأعضاء | الملفات | الروابط | الوسائط)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    Expanded(child: _buildTabPill("الأعضاء", 3, borderColor, primaryTextColor)),
                    const SizedBox(width: 8),
                    Expanded(child: _buildTabPill("الملفات", 2, borderColor, primaryTextColor)),
                    const SizedBox(width: 8),
                    Expanded(child: _buildTabPill("الروابط", 1, borderColor, primaryTextColor)),
                    const SizedBox(width: 8),
                    Expanded(child: _buildTabPill("الوسائط", 0, borderColor, primaryTextColor)),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Full-width Divider Line below Tabs
            Container(height: 1, color: dividerColor),

            // 8. Empty State Area
            Expanded(
              child: Center(
                child: Text(
                  "لا توجد صور مرسلة في هذه المحادثة بعد",
                  style: TextStyle(
                    color: isDark ? const Color(0xFF7A9684) : const Color(0xFF75857C),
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
    );
  }

  Widget _buildActionButton({
    required Widget iconWidget,
    required String label,
    required Color borderColor,
    required Color labelColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: 1.4),
            ),
            child: Center(child: iconWidget),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: labelColor,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabPill(String title, int index, Color borderColor, Color textColor) {
    return GestureDetector(
      onTap: () {
        setState(() => _selectedTabIndex = index);
      },
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor, width: 1.4),
        ),
        child: Center(
          child: Text(
            title,
            style: TextStyle(
              color: textColor,
              fontSize: 13,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ),
    );
  }
}
