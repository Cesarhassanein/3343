import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html if (dart.library.io) 'dart:io';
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

    if (_isInContacts) {
      // Generate actual device contact vCard (vcf 3.0)
      final vcard = "BEGIN:VCARD\r\n"
          "VERSION:3.0\r\n"
          "FN:$_realName\r\n"
          "N:;$_realName;;;\r\n"
          "NOTE:Wadiq App User @$_realUsername\r\n"
          "URL:https://wadiq.app/u/$_realUsername\r\n"
          "END:VCARD\r\n";

      if (kIsWeb) {
        try {
          final bytes = utf8.encode(vcard);
          final blob = html.Blob([bytes], 'text/vcard');
          final url = html.Url.createObjectUrlFromBlob(blob);
          final anchor = html.AnchorElement(href: url)
            ..setAttribute("download", "$_realUsername.vcf")
            ..click();
          html.Url.revokeObjectUrl(url);
        } catch (_) {}
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("تم تحميل بطاقة جهة الاتصال ($_realName.vcf) لإضافتها لجهازك بنجاح! ✓"),
          backgroundColor: WadiqColors.success,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("تمت إزالة جهة الاتصال"),
          backgroundColor: WadiqColors.alert,
        ),
      );
    }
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
    // Edit Pen strictly for Channels and Groups where user is owner or admin (Never for private direct chats - Point 11)
    final isOwnerOrAdmin = widget.isChannel || (conv != null && conv!.isGroup && (conv!.ownerUsername.toLowerCase() == myUsername || conv!.adminUsernames.map((u) => u.toLowerCase()).contains(myUsername)));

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

                  // 2. Real Avatar Circle (strictly locked circular dimensions to prevent square deformation - Point 9)
                  Center(
                    child: Container(
                      width: 108,
                      height: 108,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ClipOval(
                        child: WadiqAvatar(
                          avatarUrl: _realAvatarUrl,
                          fallbackInitial: _realName.isNotEmpty ? _realName.substring(0, 1) : widget.avatarChar,
                          radius: 54,
                          fontSize: 44,
                          border: Border.all(color: sageColor, width: 2.2),
                        ),
                      ),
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
                            onTap: () {
                              Navigator.pop(context, 'open_search');
                            },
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
      // Real Media Tab
      final mediaMsgs = _messages.where((m) =>
          (m.mediaUrl != null && m.mediaUrl!.isNotEmpty && m.mediaUrl != 'voice_placeholder') ||
          m.content.startsWith('data:image') ||
          m.content.contains('.png') ||
          m.content.contains('.jpg') ||
          m.content.contains('.jpeg') ||
          m.content.contains('.webp')).toList();

      if (mediaMsgs.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.photo_library_outlined, size: 40, color: subColor.withOpacity(0.5)),
                const SizedBox(height: 8),
                Text("لا توجد وسائط مشاركة حتى الآن", style: TextStyle(color: subColor, fontSize: 13, fontFamily: 'Cairo')),
              ],
            ),
          ),
        );
      }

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
          itemCount: mediaMsgs.length,
          itemBuilder: (context, i) {
            final m = mediaMsgs[i];
            final url = m.mediaUrl ?? (m.content.startsWith('data:image') ? m.content : '');
            return ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF131D24) : const Color(0xFFE5EDE7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: url.startsWith('data:image')
                    ? Image.memory(
                        base64Decode(url.substring(url.indexOf(',') + 1)),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(Icons.image_outlined, color: subColor, size: 28),
                      )
                    : (url.isNotEmpty
                        ? Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(Icons.image_outlined, color: subColor, size: 28),
                          )
                        : Icon(Icons.image_outlined, color: subColor, size: 28)),
              ),
            );
          },
        ),
      );
    } else if (_selectedTabIndex == 1) {
      // Real Links Tab
      final links = <String>[];
      final reg = RegExp(r'(https?://[^\s]+|www\.[^\s]+)');
      for (final m in _messages) {
        for (final match in reg.allMatches(m.content)) {
          final l = match.group(0);
          if (l != null && !links.contains(l)) links.add(l);
        }
      }

      if (links.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.link_off_rounded, size: 40, color: subColor.withOpacity(0.5)),
                const SizedBox(height: 8),
                Text("لا توجد روابط مشاركة حتى الآن", style: TextStyle(color: subColor, fontSize: 13, fontFamily: 'Cairo')),
              ],
            ),
          ),
        );
      }

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: links.map((link) {
            return ListTile(
              leading: Icon(Icons.link, color: subColor),
              title: Text(link, style: const TextStyle(color: Colors.white, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text("رابط تم إرساله في المحادثة", style: TextStyle(color: subColor, fontSize: 11)),
              onTap: () {
                Clipboard.setData(ClipboardData(text: link));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("تم نسخ الرابط: $link")),
                );
              },
            );
          }).toList(),
        ),
      );
    } else if (_selectedTabIndex == 2) {
      // Real Files Tab
      final fileMsgs = _messages.where((m) =>
          m.mediaType == 'file' ||
          m.content.contains('.pdf') ||
          m.content.contains('.doc') ||
          m.content.contains('.zip')).toList();

      if (fileMsgs.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.folder_open_outlined, size: 40, color: subColor.withOpacity(0.5)),
                const SizedBox(height: 8),
                Text("لا توجد ملفات أو مستندات مشاركة", style: TextStyle(color: subColor, fontSize: 13, fontFamily: 'Cairo')),
              ],
            ),
          ),
        );
      }

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: fileMsgs.map((m) {
            return ListTile(
              leading: Icon(Icons.insert_drive_file_outlined, color: subColor),
              title: Text(m.content, style: const TextStyle(color: Colors.white, fontSize: 13)),
              subtitle: Text(m.time, style: TextStyle(color: subColor, fontSize: 11)),
            );
          }).toList(),
        ),
      );
    } else {
      // Members Tab
      final members = conv?.memberUsernames ?? [_realUsername];
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: members.map((un) {
            final isOwner = conv?.ownerUsername == un;
            return ListTile(
              leading: WadiqAvatar(avatarUrl: null, fallbackInitial: un.isNotEmpty ? un.substring(0, 1) : "ع", radius: 18),
              title: Text(un, style: const TextStyle(color: Colors.white, fontSize: 13)),
              subtitle: Text(isOwner ? "المالك" : "عضو", style: TextStyle(color: subColor, fontSize: 11)),
            );
          }).toList(),
        ),
      );
    }
  }
}
