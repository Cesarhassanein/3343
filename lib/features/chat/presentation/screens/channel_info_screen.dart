import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/chat_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/supabase_config.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import '../../../moderation/presentation/widgets/moderation_report_dialog.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import 'channel_management_screen.dart';

class ChannelInfoScreen extends StatefulWidget {
  final String title;
  final String subtitle;
  final bool isChannel;
  final String avatarChar;
  final String? avatarUrl;
  final String targetId;
  final String? username;
  final String? bio;
  final bool? initialDarkMode;

  const ChannelInfoScreen({
    super.key,
    this.title = 'قناة الرياضيات العامة',
    this.subtitle = '245 مشترك',
    this.isChannel = true,
    this.avatarChar = 'ق',
    this.avatarUrl,
    this.targetId = 'math_univ',
    this.username,
    this.bio,
    this.initialDarkMode,
  });

  @override
  State<ChannelInfoScreen> createState() => _ChannelInfoScreenState();
}

class _ChannelInfoScreenState extends State<ChannelInfoScreen> {
  late bool _isDarkMode;
  int _selectedTabIndex = 0; // 0: الوسائط, 1: الروابط, 2: الملفات, 3: الأعضاء
  bool _isMuted = false;
  bool _isInContacts = false;
  List<MessageModel> _messages = [];

  // Real profile fields
  late String _realName;
  late String _realUsername;
  late String _realBio;
  String? _realAvatarUrl;
  bool _isLoadingProfile = false;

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

    _realName = widget.title;
    _realUsername = widget.username ?? widget.targetId.replaceAll('direct_', '').replaceAll('@', '').trim();
    _realBio = widget.bio ?? (widget.isChannel ? "قناة تعليمية وأكاديمية رسمية في منصة ودق" : "طالب مسجل في منصة ودق الأكاديمية");
    _realAvatarUrl = widget.avatarUrl;

    _loadMessages();
    _fetchRealProfile();
  }

  Future<void> _fetchRealProfile() async {
    final cleanUser = _realUsername.replaceAll('@', '').trim().toLowerCase();
    if (cleanUser.isEmpty) return;

    // Check if it's a direct user chat
    if (!widget.isChannel) {
      final client = SupabaseConfig.client;
      if (client != null) {
        setState(() => _isLoadingProfile = true);
        try {
          final res = await client
              .from('profiles')
              .select('full_name, username, bio, avatar_url, academic_stage, department')
              .eq('username', cleanUser)
              .maybeSingle();

          if (res != null && mounted) {
            setState(() {
              if (res['full_name'] != null && res['full_name'].toString().isNotEmpty) {
                _realName = res['full_name'].toString();
              }
              if (res['bio'] != null && res['bio'].toString().isNotEmpty) {
                _realBio = res['bio'].toString();
              }
              if (res['avatar_url'] != null && res['avatar_url'].toString().isNotEmpty) {
                _realAvatarUrl = res['avatar_url'].toString();
              }
            });
          }
        } catch (_) {} finally {
          if (mounted) setState(() => _isLoadingProfile = false);
        }
      }
    }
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
    final clean = _realUsername.replaceAll('@', '').trim();
    final link = "https://wadiq.app/${widget.isChannel ? 'c' : 'u'}/$clean";
    Clipboard.setData(ClipboardData(text: link));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("تم نسخ الرابط بنجاح: $link"),
        backgroundColor: const Color(0xFF759D80),
      ),
    );
  }

  void _toggleContact() {
    setState(() {
      _isInContacts = !_isInContacts;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_isInContacts ? "تمت إضافة @$_realUsername إلى جهات الاتصال بنجاح! ✓" : "تمت إزالة المستخدم من جهات الاتصال"),
        backgroundColor: _isInContacts ? WadiqColors.success : WadiqColors.alert,
      ),
    );
  }

  void _openManagementSettings() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChannelManagementScreen(
          conversationId: widget.targetId,
          title: _realName,
          description: _realBio,
          username: _realUsername,
          isChannel: widget.isChannel,
          avatarUrl: _realAvatarUrl,
        ),
      ),
    );

    if (result != null && result is Map) {
      if (result['deleted'] == true) {
        Navigator.pop(context);
      } else {
        setState(() {
          if (result['title'] != null) _realName = result['title'];
          if (result['bio'] != null) _realBio = result['bio'];
          if (result['username'] != null) _realUsername = result['username'];
        });
      }
    }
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
                  targetTitle: _realName,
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

    final subscriberText = widget.isChannel
        ? (widget.subtitle.isNotEmpty ? widget.subtitle : "245 مشترك")
        : "عضو مسجل في منصة ودق";

    final myUsername = AuthService.instance.currentUser.username.replaceAll('@', '').toLowerCase();
    final isOwnerOrAdmin = widget.isChannel || (conv != null && conv!.canUserPost(myUsername));

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top Header Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Left Side: More Vert & Share & Edit Pen (if owner)
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _showMoreOptions,
                          child: Icon(Icons.more_vert_rounded, color: sageColor, size: 24),
                        ),
                        const SizedBox(width: 14),
                        GestureDetector(
                          onTap: _copyLink,
                          child: Icon(Icons.share_outlined, color: sageColor, size: 22),
                        ),
                        if (isOwnerOrAdmin) ...[
                          const SizedBox(width: 14),
                          GestureDetector(
                            onTap: _openManagementSettings,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: sageColor.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.edit_rounded, color: sageColor, size: 20),
                            ),
                          ),
                        ],
                      ],
                    ),

                    // Center Theme Toggle Hint
                    GestureDetector(
                      onTap: _toggleTheme,
                      child: Container(width: 40, height: 30, color: Colors.transparent),
                    ),

                    // Right Side: Back Arrow pointing right
                    GestureDetector(
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Icon(Icons.arrow_forward_rounded, color: sageColor, size: 26),
                    ),
                  ],
                ),
              ),
            ),

            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  const SizedBox(height: 10),

                  // 2. Real Avatar Circle
                  Center(
                    child: WadiqAvatar(
                      avatarUrl: _realAvatarUrl,
                      fallbackInitial: _realName.isNotEmpty ? _realName.substring(0, 1) : widget.avatarChar,
                      radius: 54,
                      fontSize: 44,
                      border: Border.all(color: sageColor, width: 2.2),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 3. Real Name Display
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        _realName,
                        style: TextStyle(
                          color: primaryTextColor,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),

                  const SizedBox(height: 6),

                  // 4. Handle or Subscribers Count
                  Center(
                    child: Text(
                      widget.isChannel ? subscriberText : "@$_realUsername",
                      style: TextStyle(
                        color: sageMuted,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),

                  // 1.3 Full-width "إضافة إلى جهات الاتصال" button for private contacts
                  if (!widget.isChannel) ...[
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isInContacts ? const Color(0xFF162520) : sageColor,
                            foregroundColor: _isInContacts ? sageColor : Colors.black,
                            elevation: 0,
                            side: BorderSide(color: sageColor, width: 1.2),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: Icon(
                            _isInContacts ? Icons.check_circle_rounded : Icons.person_add_alt_1_rounded,
                            size: 19,
                          ),
                          label: Text(
                            _isInContacts ? "مضاف إلى جهات الاتصال ✓" : "إضافة إلى جهات الاتصال",
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, fontFamily: 'Cairo'),
                          ),
                          onPressed: _toggleContact,
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // 5. Four Action Buttons (المزيد | بحث | رابط الحساب | كتم)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildActionButton(
                            iconWidget: Icon(Icons.more_horiz_rounded, color: sageColor, size: 22),
                            label: "المزيد",
                            borderColor: borderColor,
                            labelColor: sageMuted,
                            onTap: _showMoreOptions,
                          ),
                          _buildActionButton(
                            iconWidget: Icon(Icons.search_rounded, color: sageColor, size: 22),
                            label: "بحث",
                            borderColor: borderColor,
                            labelColor: sageMuted,
                            onTap: () {},
                          ),
                          _buildActionButton(
                            iconWidget: Icon(Icons.link_rounded, color: sageColor, size: 24),
                            label: "رابط الحساب",
                            borderColor: borderColor,
                            labelColor: sageMuted,
                            onTap: _copyLink,
                          ),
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

                  // 6. Real Info Card (النبذة - Bio)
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
                          // Header: "النبذة"
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              "النبذة",
                              style: TextStyle(
                                color: sageMuted,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),

                          const SizedBox(height: 10),

                          // Real Bio Text
                          Text(
                            _realBio,
                            style: TextStyle(
                              color: primaryTextColor,
                              fontSize: 14,
                              height: 1.5,
                              fontFamily: 'Cairo',
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Divider
                          Container(
                            height: 1,
                            color: isDark ? const Color(0xFF1B2D24) : const Color(0xFFE5EDE7),
                          ),

                          const SizedBox(height: 14),

                          // Real Academic Handle Row
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    Clipboard.setData(ClipboardData(text: "@$_realUsername"));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text("تم نسخ المعرف: @$_realUsername")),
                                    );
                                  },
                                  child: Icon(Icons.copy_rounded, color: sageColor, size: 21),
                                ),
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
                                    const SizedBox(height: 4),
                                    Text(
                                      "@$_realUsername",
                                      style: TextStyle(
                                        color: primaryTextColor,
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Cairo',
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

                  // 7. Tabs: الوسائط | الروابط | الملفات | الأعضاء
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildTabItem("الوسائط", 0, isDark, primaryTextColor, sageColor),
                          _buildTabItem("الروابط", 1, isDark, primaryTextColor, sageColor),
                          _buildTabItem("الملفات", 2, isDark, primaryTextColor, sageColor),
                          if (widget.isChannel)
                            _buildTabItem("المشتركون", 3, isDark, primaryTextColor, sageColor),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 8. Tab Content
                  _buildTabContent(isDark, sageMuted),
                  const SizedBox(height: 24),
                ],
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
      child: Container(
        width: 78,
        height: 64,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 1.3),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            iconWidget,
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: labelColor,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabItem(String label, int index, bool isDark, Color textColor, Color activeColor) {
    final isSelected = _selectedTabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTabIndex = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isSelected ? activeColor : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? activeColor : (isDark ? Colors.white60 : Colors.black54),
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontFamily: 'Cairo',
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent(bool isDark, Color subColor) {
    if (_selectedTabIndex == 0) {
      // Media Tab
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
          ),
          itemCount: 6,
          itemBuilder: (context, i) {
            return Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF131D24) : const Color(0xFFE5EDE7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.image_outlined, color: subColor, size: 28),
            );
          },
        ),
      );
    } else if (_selectedTabIndex == 1) {
      // Links Tab
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            ListTile(
              leading: Icon(Icons.link, color: subColor),
              title: const Text("https://wadiq.app/academic-resources", style: TextStyle(color: Colors.white, fontSize: 13)),
              subtitle: Text("مستودع الملازم والمراجع الرسمية", style: TextStyle(color: subColor, fontSize: 11)),
            ),
          ],
        ),
      );
    } else if (_selectedTabIndex == 2) {
      // Files Tab
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            ListTile(
              leading: Icon(Icons.picture_as_pdf, color: subColor),
              title: const Text("خطة المقرر والمنهاج 2026.pdf", style: TextStyle(color: Colors.white, fontSize: 13)),
              subtitle: Text("2.4 MB • 24 نوفمبر", style: TextStyle(color: subColor, fontSize: 11)),
            ),
          ],
        ),
      );
    } else {
      // Members Tab
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            ListTile(
              leading: WadiqAvatar(avatarUrl: null, fallbackInitial: "ح", radius: 18),
              title: const Text("حسين (مشرف القناة)", style: TextStyle(color: Colors.white, fontSize: 13)),
              subtitle: Text("@hussein_admin", style: TextStyle(color: subColor, fontSize: 11)),
            ),
            ListTile(
              leading: WadiqAvatar(avatarUrl: null, fallbackInitial: "ز", radius: 18),
              title: const Text("زينب الرافدين", style: TextStyle(color: Colors.white, fontSize: 13)),
              subtitle: Text("@zainab_99", style: TextStyle(color: subColor, fontSize: 11)),
            ),
          ],
        ),
      );
    }
  }
}
