import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/chat_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/widgets/wadiq_avatar.dart';

class ChannelManagementScreen extends StatefulWidget {
  final String conversationId;
  final String title;
  final String? description;
  final String? username;
  final bool isChannel;
  final String? avatarUrl;

  const ChannelManagementScreen({
    super.key,
    required this.conversationId,
    required this.title,
    this.description,
    this.username,
    this.isChannel = true,
    this.avatarUrl,
  });

  @override
  State<ChannelManagementScreen> createState() => _ChannelManagementScreenState();
}

class _ChannelManagementScreenState extends State<ChannelManagementScreen> {
  late TextEditingController _nameController;
  late TextEditingController _bioController;
  late TextEditingController _usernameController;
  late TextEditingController _welcomeMsgController;

  bool _isPublic = true;
  String _privateInviteHash = '';
  bool _requireJoinApproval = false;
  bool _signMessages = true;
  bool _enableReactions = true;
  bool _welcomeMsgEnabled = false;
  List<String> _allowedReactions = ['👍', '❤️', '🔥', '👏', '🎓', '🎉', '💡'];
  String? _linkedDiscussionGroupName;

  // Group specific properties
  bool _chatHistoryVisible = true;
  bool _hideMembers = false;
  int _slowModeSeconds = 0; // 0, 10, 30, 60, 300, 900
  bool _canSendText = true;
  bool _canAddUsers = true;
  bool _canPinMessages = true;

  // 10 Media Permissions for Groups
  final Map<String, bool> _mediaPermissions = {
    'الصور': true,
    'الملصقات وصور GIF': true,
    'الملفات الصوتية': true,
    'المستندات والملفات': true,
    'الرسائل الصوتية': true,
    'الروابط': true,
    'الاستفتاءات': true,
    'جهات الاتصال': true,
    'مشاركة الموقع': true,
    'مقاطع الفيديو': true,
  };

  // Admins & Subscribers lists
  List<Map<String, dynamic>> _admins = [];
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _bannedUsers = [];
  List<Map<String, dynamic>> _restrictedUsers = [];
  List<Map<String, dynamic>> _auditLogs = [];
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    final conv = ChatService.instance.getConversationById(widget.conversationId);
    _avatarUrl = conv?.avatarUrl ?? widget.avatarUrl;
    _nameController = TextEditingController(text: conv?.name ?? widget.title);
    _bioController = TextEditingController(text: conv?.description ?? widget.description ?? '');
    _usernameController = TextEditingController(
      text: conv?.username ?? widget.username ?? widget.title.replaceAll(' ', '_').toLowerCase(),
    );
    _isPublic = conv?.isPublic ?? true;
    _welcomeMsgEnabled = conv?.welcomeEnabled ?? false;
    _welcomeMsgController = TextEditingController(
      text: (conv?.welcomeMessage != null && conv!.welcomeMessage!.isNotEmpty)
          ? conv.welcomeMessage!
          : 'أهلاً وسهلاً بك في ${conv?.name ?? widget.title}!',
    );
    _enableReactions = conv?.reactionsEnabled ?? true;
    _linkedDiscussionGroupName = conv?.linkedGroupName;
    _slowModeSeconds = conv?.slowModeSeconds ?? 0;
    _mediaPermissions['الصور'] = conv?.allowMedia ?? true;
    _mediaPermissions['الملفات'] = conv?.allowMedia ?? true;
    _mediaPermissions['الروابط'] = conv?.allowLinks ?? true;

    _privateInviteHash = _generateTelegramHash();
    _loadRealData(conv);
  }

  void _loadRealData(ConversationSummary? conv) {
    final myUser = AuthService.instance.currentUser.username.replaceAll('@', '');
    final owner = (conv?.ownerUsername ?? myUser).replaceAll('@', '');

    _admins = [
      {
        'username': owner,
        'name': owner.toLowerCase() == myUser.toLowerCase()
            ? 'المالك (${AuthService.instance.currentUser.fullName})'
            : 'المالك (@$owner)',
        'isOwner': true,
        'perms': {
          'change_info': true,
          'manage_messages': true,
          'welcome_msg': true,
          'invite_users': true,
          'add_admins': true,
          'ban_users': true,
          'restrict_users': true,
        }
      },
      if (conv != null)
        ...conv.adminUsernames
            .where((a) => a.toLowerCase() != owner.toLowerCase())
            .map((a) => {
                  'username': a,
                  'name': '@$a',
                  'isOwner': false,
                  'perms': {
                    'change_info': true,
                    'manage_messages': true,
                    'welcome_msg': true,
                    'invite_users': true,
                    'add_admins': false,
                    'ban_users': true,
                    'restrict_users': true,
                  }
                }),
    ];

    _members = conv != null
        ? conv.memberUsernames
            .where((m) => m.isNotEmpty)
            .map((m) => {'username': m, 'name': '@$m', 'role': 'عضو'})
            .toList()
        : [{'username': myUser, 'name': AuthService.instance.currentUser.fullName, 'role': 'المالك'}];

    _bannedUsers = conv != null
        ? conv.bannedUsernames.map((b) => {'username': b, 'name': '@$b', 'date': 'محظور'}).toList()
        : [];

    _restrictedUsers = conv != null
        ? conv.restrictedUsernames.map((r) => {'username': r, 'name': '@$r', 'date': 'مقيد'}).toList()
        : [];

    _auditLogs = [];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _usernameController.dispose();
    _welcomeMsgController.dispose();
    super.dispose();
  }

  void _logAction(String action) {
    final myUser = AuthService.instance.currentUser.username.replaceAll('@', '');
    setState(() {
      _auditLogs.insert(0, {
        'actor': myUser,
        'action': action,
        'time': 'الآن',
      });
    });
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final XFile? img = await picker.pickImage(source: ImageSource.gallery);
      if (img != null) {
        final bytes = await img.readAsBytes();
        final b64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        setState(() {
          _avatarUrl = b64;
        });
        _logAction("تحديث صورة ${widget.isChannel ? 'القناة' : 'المجموعة'}");
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("تم اختيار الصورة وتحديثها بنجاح! ✓"), backgroundColor: WadiqColors.success),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("تعذر اختيار الصورة: $e"), backgroundColor: WadiqColors.alert),
      );
    }
  }

  String _generateTelegramHash() {
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rand = Random();
    const length = 18;
    final hash = List.generate(length, (index) => chars[rand.nextInt(chars.length)]).join();
    return "https://wadiq.app/join/t_$hash";
  }

  Future<void> _saveSettings() async {
    final title = _nameController.text.trim();
    final bio = _bioController.text.trim();
    final username = _usernameController.text.replaceAll('@', '').trim().toLowerCase();

    final allowMedia = (_mediaPermissions['الصور'] ?? true) || (_mediaPermissions['الملفات'] ?? true);
    final allowLinks = _mediaPermissions['الروابط'] ?? true;

    final ok = await ChatService.instance.updateConversationDetailsAsync(
      id: widget.conversationId,
      name: title,
      username: username,
      description: bio,
      avatarUrl: _avatarUrl,
      adminUsernames: _admins.map((a) => a['username']?.toString() ?? '').where((u) => u.isNotEmpty).toList(),
      memberUsernames: _members.map((m) => m['username']?.toString() ?? '').where((u) => u.isNotEmpty).toList(),
      bannedUsernames: _bannedUsers.map((b) => b['username']?.toString() ?? '').where((u) => u.isNotEmpty).toList(),
      restrictedUsernames: _restrictedUsers.map((r) => r['username']?.toString() ?? '').where((u) => u.isNotEmpty).toList(),
      isPublic: _isPublic,
      welcomeEnabled: _welcomeMsgEnabled,
      welcomeMessage: _welcomeMsgController.text.trim(),
      reactionsEnabled: _enableReactions,
      linkedGroupName: _linkedDiscussionGroupName,
      slowModeSeconds: _slowModeSeconds,
      allowMedia: allowMedia,
      allowLinks: allowLinks,
    );

    _logAction("حفظ كافة إعدادات وتعديلات ${widget.isChannel ? 'القناة' : 'المجموعة'}");
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? "تم حفظ كافة الإعدادات بنجاح ✓" : "تم حفظ التعديلات محلياً ✓"),
        backgroundColor: WadiqColors.success,
      ),
    );
    Navigator.pop(context, {
      'title': title,
      'bio': bio,
      'username': username,
      'avatarUrl': _avatarUrl,
      'isPublic': _isPublic,
      'inviteLink': _isPublic ? "https://wadiq.app/@$username" : _privateInviteHash,
    });
  }

  @override
  Widget build(BuildContext context) {
    final typeName = widget.isChannel ? "القناة" : "المجموعة";

    return Scaffold(
      backgroundColor: const Color(0xFF0C1017),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0C1017),
        elevation: 0,
        title: Text(
          "إعدادات $typeName",
          style: WadiqTypography.titleLarge.copyWith(fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: "حفظ التعديلات",
            icon: const Icon(Icons.check_rounded, color: WadiqColors.primaryAmber, size: 28),
            onPressed: _saveSettings,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          // 1. Header with Avatar & Name/Bio Edit
          _buildGeneralInfoSection(typeName),
          const SizedBox(height: 16),

          // 2. Channel/Group Type & Link Settings
          _buildChannelTypeSection(typeName),
          const SizedBox(height: 16),

          // 3. Discussion Group Link (المراسلات ومجموعة التعليقات)
          if (widget.isChannel) ...[
            _buildDiscussionGroupSection(),
            const SizedBox(height: 16),
          ],

          // 4. Reactions Setting (التفاعلات المسموحة)
          _buildReactionsSection(),
          const SizedBox(height: 16),

          // 5. Welcome Message (رسالة الترحيب للجدد)
          _buildWelcomeMessageSection(),
          const SizedBox(height: 16),

          // 6. Administrators & Permissions (المشرفون وصلاحياتهم)
          _buildAdminsSection(),
          const SizedBox(height: 16),

          // 7. Subscribers / Members List (المشتركون / الأعضاء)
          _buildMembersSection(typeName),
          const SizedBox(height: 16),

          // Group-specific: Chat History & Permissions & Slow Mode
          if (!widget.isChannel) ...[
            _buildGroupPermissionsSection(),
            const SizedBox(height: 16),
          ],

          // 8. Removed & Restricted Users (المحظورين والمقيدين)
          _buildModerationListsSection(),
          const SizedBox(height: 16),

          // 9. Recent Actions Audit Log (آخر الإجراءات)
          _buildAuditLogsSection(),
          const SizedBox(height: 24),

          // 10. Delete Channel / Group Button
          _buildDeleteSection(typeName),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  // --- Section 1: General Info (Name, Bio, Avatar) ---
  Widget _buildGeneralInfoSection(String typeName) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131924),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
      ),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: _pickImage,
                child: Stack(
                  children: [
                    WadiqAvatar(
                      avatarUrl: _avatarUrl ?? widget.avatarUrl,
                      fallbackInitial: widget.title.isNotEmpty ? widget.title[0] : 'ق',
                      radius: 36,
                      fontSize: 26,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: WadiqColors.primaryAmber,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.camera_alt, color: Colors.black, size: 14),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _nameController,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                      decoration: InputDecoration(
                        labelText: "اسم $typeName",
                        labelStyle: const TextStyle(color: WadiqColors.primaryAmber, fontSize: 13),
                        border: InputBorder.none,
                      ),
                    ),
                    const Divider(color: WadiqColors.divider, height: 1),
                    TextField(
                      controller: _bioController,
                      maxLines: 2,
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                      decoration: const InputDecoration(
                        labelText: "النبذة",
                        labelStyle: TextStyle(color: WadiqColors.textSecondary, fontSize: 13),
                        border: InputBorder.none,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Section 2: Channel Type (Public vs Private) ---
  Widget _buildChannelTypeSection(String typeName) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131924),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("نوع $typeName والرابط", style: WadiqTypography.titleMedium.copyWith(color: WadiqColors.primaryAmber)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text("عامة (Public)")),
                  selected: _isPublic,
                  selectedColor: WadiqColors.primaryAmber,
                  labelStyle: TextStyle(color: _isPublic ? Colors.black : Colors.white70, fontWeight: FontWeight.bold),
                  onSelected: (val) => setState(() => _isPublic = true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text("خاصة (Private)")),
                  selected: !_isPublic,
                  selectedColor: WadiqColors.primaryAmber,
                  labelStyle: TextStyle(color: !_isPublic ? Colors.black : Colors.white70, fontWeight: FontWeight.bold),
                  onSelected: (val) => setState(() => _isPublic = false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (_isPublic) ...[
            Text("المعرّف الأكاديمي العام (@username):", style: WadiqTypography.caption),
            const SizedBox(height: 6),
            TextField(
              controller: _usernameController,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                prefixText: "@",
                prefixStyle: const TextStyle(color: WadiqColors.primaryAmber, fontWeight: FontWeight.bold),
                filled: true,
                fillColor: const Color(0xFF0D121B),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 6),
            Text("رابط القناة العام: https://wadiq.app/@${_usernameController.text}", style: const TextStyle(color: Colors.white54, fontSize: 12)),
          ] else ...[
            Text("رابط الدعوة الخاص السري (18 محرف):", style: WadiqTypography.caption),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF0D121B),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline_rounded, color: WadiqColors.primaryAmber, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_privateInviteHash, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy_rounded, color: Colors.white70, size: 18),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _privateInviteHash));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("تم نسخ الرابط الخاص المشفر")),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeColor: WadiqColors.primaryAmber,
            title: const Text("الموافقة على طلبات الانضمام", style: TextStyle(color: Colors.white, fontSize: 14)),
            subtitle: const Text("يتطلب انضمام أي عضو موافقة أحد المشرفين أولاً", style: TextStyle(color: Colors.white54, fontSize: 12)),
            value: _requireJoinApproval,
            onChanged: (val) => setState(() => _requireJoinApproval = val),
          ),
        ],
      ),
    );
  }

  // --- Section 3: Discussion Group Linking ---
  Widget _buildDiscussionGroupSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131924),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("المراسلات ومجموعة التعليقات", style: WadiqTypography.titleMedium.copyWith(color: WadiqColors.primaryAmber)),
              const Icon(Icons.forum_outlined, color: WadiqColors.primaryAmber, size: 20),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            "ربط مجموعة بالقناة لتمكين الأعضاء من التعليق على المنشورات والمحاضرات:",
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF0D121B),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.groups_rounded, color: Colors.white70),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _linkedDiscussionGroupName ?? "لا توجد مجموعة مرتبطة بعد",
                    style: TextStyle(
                      color: _linkedDiscussionGroupName != null ? Colors.white : Colors.white54,
                      fontWeight: _linkedDiscussionGroupName != null ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _showLinkDiscussionGroupSheet,
                  child: Text(_linkedDiscussionGroupName == null ? "ربط مجموعة" : "تغيير", style: const TextStyle(color: WadiqColors.primaryAmber)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showLinkDiscussionGroupSheet() {
    final myUser = AuthService.instance.currentUser.username.replaceAll('@', '').toLowerCase();
    final myRealGroups = ChatService.instance.activeConversations
        .where((c) =>
            c.isGroup &&
            (c.ownerUsername.toLowerCase() == myUser ||
                c.adminUsernames.any((a) => a.toLowerCase() == myUser)))
        .toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF101622),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("اختر مجموعة للمناقشة أو أنشئ جديدة", style: WadiqTypography.titleLarge),
            const SizedBox(height: 14),
            ListTile(
              leading: const Icon(Icons.add_circle_outline, color: WadiqColors.primaryAmber),
              title: const Text("إنشاء مجموعة جديدة مخصصة للتعليقات", style: TextStyle(color: Colors.white)),
              onTap: () async {
                Navigator.pop(ctx);
                final gTitle = "نقاشات ${_nameController.text.trim()}";
                final gUser = "${_usernameController.text.replaceAll('@', '').trim()}_chat";
                final created = await ChatService.instance.createOrOpenConversationAsync(
                  name: gTitle,
                  username: gUser,
                  isChannel: false,
                  isGroup: true,
                  description: "مجموعة نقاشات مرتبطة بقناة ${_nameController.text.trim()}",
                );
                if (mounted) {
                  setState(() => _linkedDiscussionGroupName = created.name);
                }
              },
            ),
            if (myRealGroups.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  "لا توجد لديك مجموعات أخرى حالياً — يمكنك إنشاء مجموعة جديدة أعلاه.",
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              )
            else
              ...myRealGroups.map((g) => ListTile(
                    leading: const Icon(Icons.groups_outlined, color: Colors.white70),
                    title: Text(g.name, style: const TextStyle(color: Colors.white)),
                    subtitle: Text('@${g.username}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                    onTap: () {
                      Navigator.pop(ctx);
                      setState(() => _linkedDiscussionGroupName = g.name);
                    },
                  )),
          ],
        ),
      ),
    );
  }

  // --- Section 4: Reactions Setting ---
  Widget _buildReactionsSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131924),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeColor: WadiqColors.primaryAmber,
            title: Text("التفاعلات على الرسائل", style: WadiqTypography.titleMedium.copyWith(color: WadiqColors.primaryAmber)),
            subtitle: const Text("السماح للمشتركين بالتفاعل بالرموز التعبيرية", style: TextStyle(color: Colors.white54, fontSize: 12)),
            value: _enableReactions,
            onChanged: (val) => setState(() => _enableReactions = val),
          ),
          if (_enableReactions) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _allowedReactions.map((emoji) {
                return Chip(
                  backgroundColor: const Color(0xFF0D121B),
                  label: Text(emoji, style: const TextStyle(fontSize: 18)),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  // --- Section 5: Welcome Message ---
  Widget _buildWelcomeMessageSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131924),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("رسالة الترحيب التلقائية للجدد", style: WadiqTypography.titleMedium.copyWith(color: WadiqColors.primaryAmber)),
          const SizedBox(height: 6),
          const Text("رسالة ترحيبية خاصة تظهر للعضو لمرة واحدة فقط عند انضمامه لأول مرة:", style: TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 10),
          TextField(
            controller: _welcomeMsgController,
            maxLines: 3,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFF0D121B),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
        ],
      ),
    );
  }

  // --- Section 6: Administrators & 7 Permissions ---
  Widget _buildAdminsSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131924),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("المشرفون (${_admins.length})", style: WadiqTypography.titleMedium.copyWith(color: WadiqColors.primaryAmber)),
              TextButton.icon(
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18, color: WadiqColors.primaryAmber),
                label: const Text("إضافة مشرف", style: TextStyle(color: WadiqColors.primaryAmber, fontWeight: FontWeight.bold)),
                onPressed: _showAddAdminSheet,
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Message Signature Toggle
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeColor: WadiqColors.primaryAmber,
            title: const Text("توقيع الرسائل", style: TextStyle(color: Colors.white, fontSize: 14)),
            subtitle: const Text("إظهار اسم المشرف الذي نشر الرسالة بجانب عدد المشاهدات", style: TextStyle(color: Colors.white54, fontSize: 12)),
            value: _signMessages,
            onChanged: (val) => setState(() => _signMessages = val),
          ),

          const Divider(color: WadiqColors.divider, height: 16),

          ..._admins.map((adm) {
            final isOwner = adm['isOwner'] == true;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: WadiqAvatar(
                avatarUrl: null,
                fallbackInitial: (adm['name'] as String).substring(0, 1),
                radius: 20,
              ),
              title: Text(adm['name'], style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
              subtitle: Text(isOwner ? "المالك والمؤسس" : "@${adm['username']} • مشرف بصلاحيات", style: const TextStyle(color: Colors.white54, fontSize: 12)),
              trailing: isOwner
                  ? const Chip(label: Text("المالك", style: TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold)), backgroundColor: WadiqColors.primaryAmber)
                  : IconButton(
                      icon: const Icon(Icons.admin_panel_settings_rounded, color: WadiqColors.primaryAmber),
                      onPressed: () => _editAdminPermissions(adm),
                    ),
            );
          }),
        ],
      ),
    );
  }

  void _showAddAdminSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF101622),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("اختر عضواً لترقيته إلى مشرف", style: WadiqTypography.titleLarge),
            const SizedBox(height: 12),
            ..._members.take(3).map((m) {
              return ListTile(
                leading: WadiqAvatar(avatarUrl: null, fallbackInitial: m['name'][0], radius: 18),
                title: Text(m['name'], style: const TextStyle(color: Colors.white)),
                subtitle: Text("@${m['username']}", style: const TextStyle(color: Colors.white54)),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.white54),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _admins.add({
                      'username': m['username'],
                      'name': m['name'],
                      'isOwner': false,
                      'perms': {
                        'change_info': true,
                        'manage_messages': true,
                        'welcome_msg': true,
                        'invite_users': true,
                        'add_admins': false,
                        'ban_users': true,
                        'restrict_users': true,
                      }
                    });
                  });
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  void _editAdminPermissions(Map<String, dynamic> adm) {
    final perms = Map<String, bool>.from(adm['perms'] ?? {});
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF101622),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("صلاحيات المشرف: ${adm['name']}", style: WadiqTypography.titleLarge),
                const SizedBox(height: 12),

                // 7 Permissions
                _buildPermSwitch("1. تغيير معلومات القناة", 'change_info', perms, setModalState),
                _buildPermSwitch("2. إدارة الرسائل (نشر، تعديل، حذف)", 'manage_messages', perms, setModalState),
                _buildPermSwitch("3. إدارة رسائل الترحيب", 'welcome_msg', perms, setModalState),
                _buildPermSwitch("4. دعوة مستخدمين عبر الرابط", 'invite_users', perms, setModalState),
                _buildPermSwitch("5. إضافة مشرفين جدد", 'add_admins', perms, setModalState),
                _buildPermSwitch("6. حظر مستخدمين", 'ban_users', perms, setModalState),
                _buildPermSwitch("7. تقييد مستخدمين", 'restrict_users', perms, setModalState),

                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(foregroundColor: WadiqColors.alert, side: const BorderSide(color: WadiqColors.alert)),
                        icon: const Icon(Icons.remove_circle_outline),
                        label: const Text("إزالة من الإشراف"),
                        onPressed: () {
                          Navigator.pop(ctx);
                          setState(() => _admins.removeWhere((a) => a['username'] == adm['username']));
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: WadiqColors.primaryAmber, foregroundColor: Colors.black),
                        onPressed: () {
                          Navigator.pop(ctx);
                          setState(() => adm['perms'] = perms);
                        },
                        child: const Text("حفظ الصلاحيات", style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPermSwitch(String title, String key, Map<String, bool> perms, void Function(void Function()) setModalState) {
    return SwitchListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      activeColor: WadiqColors.primaryAmber,
      title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 13)),
      value: perms[key] ?? false,
      onChanged: (val) => setModalState(() => perms[key] = val),
    );
  }

  // --- Section 7: Members List ---
  Widget _buildMembersSection(String typeName) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131924),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("قائمة المشتركين (${_members.length})", style: WadiqTypography.titleMedium.copyWith(color: WadiqColors.primaryAmber)),
          const SizedBox(height: 8),
          ..._members.map((m) {
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: WadiqAvatar(avatarUrl: null, fallbackInitial: m['name'][0], radius: 18),
              title: Text(m['name'], style: const TextStyle(color: Colors.white, fontSize: 14)),
              subtitle: Text("@${m['username']}", style: const TextStyle(color: Colors.white54, fontSize: 12)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: "ترقية لمشرف",
                    icon: const Icon(Icons.arrow_upward_rounded, color: WadiqColors.primaryAmber, size: 20),
                    onPressed: () {
                      setState(() {
                        _admins.add({
                          'username': m['username'],
                          'name': m['name'],
                          'isOwner': false,
                          'perms': {'change_info': true, 'manage_messages': true}
                        });
                      });
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("تمت ترقية ${m['name']} إلى مشرف")));
                    },
                  ),
                  IconButton(
                    tooltip: "إزالة من $typeName",
                    icon: const Icon(Icons.person_remove_rounded, color: WadiqColors.alert, size: 20),
                    onPressed: () {
                      setState(() => _members.removeWhere((item) => item['username'] == m['username']));
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("تمت إزالة ${m['name']} من $typeName")));
                    },
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // --- Section 8: Group-specific Permissions (10 Media Types, Slow Mode, Chat History) ---
  Widget _buildGroupPermissionsSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131924),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("صلاحيات المجموعة وسجل المحادثة", style: WadiqTypography.titleMedium.copyWith(color: WadiqColors.primaryAmber)),
          const SizedBox(height: 10),

          // Chat History: Visible vs Hidden
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text("سجل المحادثة للأعضاء الجدد", style: TextStyle(color: Colors.white, fontSize: 14)),
            subtitle: Text(_chatHistoryVisible ? "ظاهر (يمكن للعضو الجديد قراءة الرسائل السابقة)" : "مخفي (يرى الرسائل بعد انضمامه فقط)", style: const TextStyle(color: Colors.white54, fontSize: 12)),
            trailing: Switch(
              activeColor: WadiqColors.primaryAmber,
              value: _chatHistoryVisible,
              onChanged: (val) => setState(() => _chatHistoryVisible = val),
            ),
          ),

          // Hide Members Toggle (إظهار أو إخفاء الأعضاء)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeColor: WadiqColors.primaryAmber,
            title: const Text("إخفاء قائمة الأعضاء", style: TextStyle(color: Colors.white, fontSize: 14)),
            subtitle: const Text("عدم إظهار الأعضاء لغير المشرفين كالتليكرام", style: TextStyle(color: Colors.white54, fontSize: 12)),
            value: _hideMembers,
            onChanged: (val) => setState(() => _hideMembers = val),
          ),

          // Text Message Permission
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeColor: WadiqColors.primaryAmber,
            title: const Text("إرسال رسائل نصية", style: TextStyle(color: Colors.white, fontSize: 14)),
            value: _canSendText,
            onChanged: (val) => setState(() => _canSendText = val),
          ),

          const Divider(color: WadiqColors.divider, height: 16),

          // 10 Media Types Permissions Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("إرسال الوسائط (10 أنواع):", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              Row(
                children: [
                  TextButton(
                    onPressed: () => setState(() => _mediaPermissions.updateAll((key, val) => true)),
                    child: const Text("تفعيل الكل", style: TextStyle(color: WadiqColors.primaryAmber, fontSize: 12)),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _mediaPermissions.updateAll((key, val) => false)),
                    child: const Text("إغلاق الكل", style: TextStyle(color: WadiqColors.alert, fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),

          ..._mediaPermissions.entries.map((entry) {
            return SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              activeColor: WadiqColors.primaryAmber,
              title: Text(entry.key, style: const TextStyle(color: Colors.white70, fontSize: 13)),
              value: entry.value,
              onChanged: (val) => setState(() => _mediaPermissions[entry.key] = val),
            );
          }),

          const Divider(color: WadiqColors.divider, height: 16),

          // Slow Mode (الوضع البطيء)
          Text("الوضع البطيء (Slow Mode):", style: WadiqTypography.caption),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [0, 10, 30, 60, 300, 900].map((sec) {
                final isSel = _slowModeSeconds == sec;
                final label = sec == 0 ? "معطل" : sec < 60 ? "$sec ث" : "${sec ~/ 60} د";
                return Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: isSel,
                    selectedColor: WadiqColors.primaryAmber,
                    labelStyle: TextStyle(color: isSel ? Colors.black : Colors.white70, fontSize: 12),
                    onSelected: (val) => setState(() => _slowModeSeconds = sec),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  void _showBannedUsersDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF101622),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("المستخدمون المحظورون (${_bannedUsers.length})", style: WadiqTypography.titleLarge),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white54),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_bannedUsers.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text("لا يوجد مستخدمون محظورون حالياً", style: TextStyle(color: Colors.white54))),
                  )
                else
                  ..._bannedUsers.map((u) {
                    final un = u['username'] ?? '';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: Colors.redAccent,
                        radius: 16,
                        child: Icon(Icons.block, size: 18, color: Colors.white),
                      ),
                      title: Text(u['name'] ?? un, style: const TextStyle(color: Colors.white, fontSize: 13)),
                      subtitle: Text("@$un • ${u['date'] ?? ''}", style: const TextStyle(color: Colors.white54, fontSize: 11)),
                      trailing: TextButton(
                        child: const Text("إلغاء الحظر", style: TextStyle(color: WadiqColors.primaryAmber, fontWeight: FontWeight.bold)),
                        onPressed: () {
                          setState(() {
                            _bannedUsers.removeWhere((item) => item['username'] == un);
                          });
                          setSheetState(() {});
                          _logAction("إلغاء حظر المستخدم @$un");
                          ChatService.instance.unbanMember(widget.conversationId, un);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text("تم إلغاء حظر @$un بنجاح ✓"), backgroundColor: WadiqColors.success),
                          );
                        },
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showRestrictedUsersDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF101622),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("المستخدمون المقيدون (${_restrictedUsers.length})", style: WadiqTypography.titleLarge),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white54),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_restrictedUsers.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text("لا يوجد مستخدمون مقيدون حالياً", style: TextStyle(color: Colors.white54))),
                  )
                else
                  ..._restrictedUsers.map((u) {
                    final un = u['username'] ?? '';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFF59E0B),
                        radius: 16,
                        child: Icon(Icons.timer_off_outlined, size: 18, color: Colors.black),
                      ),
                      title: Text(u['name'] ?? un, style: const TextStyle(color: Colors.white, fontSize: 13)),
                      subtitle: Text("@$un • ${u['date'] ?? ''}", style: const TextStyle(color: Colors.white54, fontSize: 11)),
                      trailing: TextButton(
                        child: const Text("إلغاء التقييد", style: TextStyle(color: WadiqColors.primaryAmber, fontWeight: FontWeight.bold)),
                        onPressed: () {
                          setState(() {
                            _restrictedUsers.removeWhere((item) => item['username'] == un);
                          });
                          setSheetState(() {});
                          _logAction("إلغاء تقييد المستخدم @$un");
                          ChatService.instance.unrestrictMember(widget.conversationId, un);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text("تم فك القيود عن @$un بنجاح ✓"), backgroundColor: WadiqColors.success),
                          );
                        },
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }

  // --- Section 9: Moderation Lists (Banned & Restricted) ---
  Widget _buildModerationListsSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131924),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("المستخدمون المحظورون والمقيدون", style: WadiqTypography.titleMedium.copyWith(color: WadiqColors.primaryAmber)),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.block_rounded, color: WadiqColors.alert),
            title: Text("مستخدمون تمت إزالتهم وحظرهم (${_bannedUsers.length})", style: const TextStyle(color: Colors.white, fontSize: 14)),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.white54),
            onTap: _showBannedUsersDialog,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.timer_off_outlined, color: Color(0xFFF59E0B)),
            title: Text("مستخدمون تم تقييدهم (${_restrictedUsers.length})", style: const TextStyle(color: Colors.white, fontSize: 14)),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.white54),
            onTap: _showRestrictedUsersDialog,
          ),
        ],
      ),
    );
  }

  // --- Section 10: Audit Log (آخر الإجراءات) ---
  Widget _buildAuditLogsSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131924),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("آخر الإجراءات (Audit Log)", style: WadiqTypography.titleMedium.copyWith(color: WadiqColors.primaryAmber)),
              const Icon(Icons.history_rounded, color: WadiqColors.primaryAmber, size: 20),
            ],
          ),
          const SizedBox(height: 8),
          ..._auditLogs.map((log) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.fiber_manual_record, size: 8, color: WadiqColors.primaryAmber),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text("${log['actor']}: ${log['action']}", style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ),
                  Text(log['time'], style: const TextStyle(color: Colors.white38, fontSize: 11)),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // --- Section 11: Danger Zone (Delete Channel / Group) ---
  Widget _buildDeleteSection(String typeName) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: WadiqColors.alert,
          side: const BorderSide(color: WadiqColors.alert),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        icon: const Icon(Icons.delete_forever_rounded),
        label: Text("مسح $typeName نهائياً (للمالك فقط)", style: const TextStyle(fontWeight: FontWeight.bold)),
        onPressed: () {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: const Color(0xFF101622),
              title: Text("تأكيد مسح $typeName"),
              content: Text("هل أنت متأكد من مسح $typeName وجميع رسائلها ومحتوياتها بشكل نهائي؟ لا يمكن التراجع عن هذا الإجراء."),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: WadiqColors.alert),
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.pop(context, {'deleted': true});
                  },
                  child: const Text("تأكيد المسح"),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
