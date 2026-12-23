import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/chat_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/chat_settings_service.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../../../creation/presentation/screens/create_group_channel_screen.dart';
import '../../../profile/presentation/screens/user_profile_screen.dart';
import 'chat_room_screen.dart';
import 'new_chat_screen.dart';

class ChatListScreen extends StatefulWidget {
  final bool? initialDarkMode;

  const ChatListScreen({super.key, this.initialDarkMode});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  List<ConversationSummary> _conversations = [];
  List<ConversationSummary> _filteredConversations = [];
  bool _isLoading = true;
  Timer? _refreshTimer;

  bool get _isDarkMode {
    if (widget.initialDarkMode != null) return widget.initialDarkMode!;
    final uri = Uri.base;
    if (uri.queryParameters.containsKey('theme')) {
      return uri.queryParameters['theme'] != 'light';
    }
    return AuthSessionTheme.isDarkMode;
  }

  Color get _bgColor => _isDarkMode ? const Color(0xFF0D1B2A) : Colors.white;
  Color get _surfaceColor => _isDarkMode ? const Color(0xFF132333) : Colors.white;
  Color get _sheetBgColor => _isDarkMode ? const Color(0xFF102030) : Colors.white;
  Color get _outlineColor => _isDarkMode ? const Color(0xFF607777) : const Color(0xFF7B988B);
  Color get _accentColor => _isDarkMode ? const Color(0xFF8FB3A4) : const Color(0xFF628E7A);
  Color get _primaryText => _isDarkMode ? Colors.white : const Color(0xFF111827);
  Color get _secondaryText => _isDarkMode ? const Color(0xFFBFD0DC) : const Color(0xFF4B5563);
  Color get _selectedChipFill => _isDarkMode ? const Color(0xFF1F3546) : const Color(0xFFEAF2EE);
  Color get _dividerColor => _isDarkMode ? const Color(0xFF23384C) : const Color(0xFFE5ECE8);

  @override
  void initState() {
    super.initState();
    ChatSettingsService.instance.addListener(_onSettingsChanged);
    _initTabController();
    _searchController.addListener(_onSearchChanged);
    _loadConversations();
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _loadConversations(silent: true);
    });
  }

  void _initTabController([int initialIndex = 0]) {
    final count = ChatSettingsService.instance.folders.length;
    _tabController = TabController(
      length: count > 0 ? count : 1,
      vsync: this,
      initialIndex: initialIndex.clamp(0, (count > 0 ? count : 1) - 1),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  void _onSettingsChanged() {
    final count = ChatSettingsService.instance.folders.length;
    final targetLength = count > 0 ? count : 1;
    if (_tabController.length != targetLength) {
      final oldIndex = _tabController.index.clamp(0, targetLength - 1);
      _tabController.dispose();
      _initTabController(oldIndex);
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    ChatSettingsService.instance.removeListener(_onSettingsChanged);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadConversations({bool silent = false}) async {
    if (!silent) {
      setState(() => _isLoading = true);
    }
    final convs = await ChatService.instance.fetchUserConversations();
    if (!mounted) return;
    setState(() {
      _conversations = convs;
      _filterConversations();
      _isLoading = false;
    });
  }

  void _onSearchChanged() {
    _filterConversations();
  }

  void _filterConversations() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      _filteredConversations = _conversations.where((c) {
        if (query.isEmpty) return true;
        return c.name.toLowerCase().contains(query) ||
            c.username.toLowerCase().contains(query) ||
            c.lastMessage.toLowerCase().contains(query);
      }).toList();
    });
  }

  List<ConversationSummary> _getTabFilteredList() {
    final folders = ChatSettingsService.instance.folders;
    if (folders.isEmpty) return _filteredConversations;

    final currentIndex = _tabController.index.clamp(0, folders.length - 1);
    final folder = folders[currentIndex];

    if (folder.id == 'all') {
      return _filteredConversations;
    } else if (folder.id == 'academic') {
      return _filteredConversations.where((c) => c.isChannel).toList();
    } else if (folder.id == 'groups') {
      return _filteredConversations.where((c) => c.isGroup).toList();
    } else if (folder.id == 'direct') {
      return _filteredConversations.where((c) => !c.isChannel && !c.isGroup).toList();
    }

    return _filteredConversations.where((c) {
      return folder.includedChatIds.contains(c.id) ||
          folder.includedChatIds.contains(c.username) ||
          folder.includedChatIds.contains(c.name);
    }).toList();
  }

  void _openDirectChatWithUser(String username, {String? displayName}) {
    final cleanUsername = username.replaceAll('@', '').trim();
    if (cleanUsername.isEmpty) return;
    final myUsername = AuthService.instance.currentUser.username;
    final convId = ChatService.directConvId(myUsername, cleanUsername);

    ChatService.instance.createOrOpenConversation(
      name: displayName ?? cleanUsername,
      username: cleanUsername,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          title: displayName ?? '@$cleanUsername',
          subtitle: 'محادثة خاصة ومباشرة',
          isChannel: false,
          avatarChar: (displayName ?? cleanUsername).substring(0, 1).toUpperCase(),
          conversationId: convId,
          recipientUsername: cleanUsername,
        ),
      ),
    ).then((_) => _loadConversations());
  }

  void _showChatCreationOptionsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _sheetBgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.85,
            ),
            child: SingleChildScrollView(
              child: Container(
                decoration: BoxDecoration(
                  color: _sheetBgColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  border: Border(top: BorderSide(color: _outlineColor, width: 1.2)),
                ),
                padding: EdgeInsets.fromLTRB(
                  20,
                  14,
                  20,
                  28 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _outlineColor.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "إنشاء محادثة أو مساحة",
                    style: WadiqTypography.titleLarge.copyWith(color: _primaryText),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: Icon(Icons.close, color: _secondaryText),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildChatActionOption(
                icon: Icons.person_add_alt_1_rounded,
                title: "محادثة خاصة جديدة (@)",
                subtitle: "بدء محادثة مشفرة فورية بالمعرف الأكاديمي",
                onTap: () {
                  Navigator.pop(ctx);
                  _showNewChatDialog();
                },
              ),
              const SizedBox(height: 10),
              _buildChatActionOption(
                icon: Icons.campaign_outlined,
                title: "إنشاء قناة جديدة",
                subtitle: "بث المحتوى والمحاضرات للطلاب والمتابعين",
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CreateGroupOrChannelScreen(isChannel: true),
                    ),
                  ).then((_) => _loadConversations());
                },
              ),
              const SizedBox(height: 10),
              _buildChatActionOption(
                icon: Icons.groups_outlined,
                title: "إنشاء مجموعة دراسية / نقاش",
                subtitle: "محادثات تفاعلية ومجموعات عمل ومناقشات مشتركة",
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CreateGroupOrChannelScreen(isChannel: false),
                    ),
                  ).then((_) => _loadConversations());
                },
              ),
              const SizedBox(height: 10),
              _buildChatActionOption(
                icon: Icons.explore_outlined,
                title: "البحث والانضمام لقناة أو مجموعة",
                subtitle: "اعثر على القنوات والمجموعات التي أنشأها زملاؤك",
                onTap: () {
                  Navigator.pop(ctx);
                  _showPublicSpacesDialog();
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
      },
    );
  }

  void _showPublicSpacesDialog() {
    final searchCtrl = TextEditingController();
    List<ConversationSummary> spaces = [];
    bool loading = true;
    bool initialized = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _sheetBgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> runSearch(String q) async {
              setModalState(() => loading = true);
              final res = await ChatService.instance.searchRemoteChannelsAndGroups(q);
              if (ctx.mounted) {
                setModalState(() {
                  spaces = res;
                  loading = false;
                });
              }
            }

            if (!initialized) {
              initialized = true;
              Future.microtask(() => runSearch(''));
            }

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.65,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
              decoration: BoxDecoration(
                color: _sheetBgColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                border: Border(top: BorderSide(color: _outlineColor, width: 1.1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("المجموعات والقنوات العامة", style: WadiqTypography.titleLarge.copyWith(color: _primaryText)),
                      IconButton(
                        icon: Icon(Icons.close, color: _secondaryText),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: searchCtrl,
                    style: TextStyle(color: _primaryText),
                    decoration: InputDecoration(
                      hintText: "ابحث باسم أو معرّف القناة أو المجموعة...",
                      hintStyle: TextStyle(color: _secondaryText.withValues(alpha: 0.7)),
                      prefixIcon: Icon(Icons.search, color: _accentColor),
                      filled: true,
                      fillColor: _surfaceColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: _outlineColor),
                      ),
                    ),
                    onChanged: (v) => runSearch(v),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: loading
                        ? Center(child: CircularProgressIndicator(color: _accentColor))
                        : spaces.isEmpty
                            ? Center(
                                child: Text(
                                  "لا توجد قنوات أو مجموعات منشورة بعد",
                                  style: TextStyle(color: _secondaryText),
                                ),
                              )
                            : ListView.separated(
                                itemCount: spaces.length,
                                separatorBuilder: (_, __) => Divider(color: _dividerColor, height: 1),
                                itemBuilder: (_, i) {
                                  final sp = spaces[i];
                                  return ListTile(
                                    leading: WadiqAvatar(
                                      avatarUrl: sp.avatarUrl,
                                      fallbackInitial: sp.name.isNotEmpty ? sp.name[0] : 'ق',
                                      radius: 22,
                                    ),
                                    title: Text(sp.name, style: TextStyle(color: _primaryText, fontWeight: FontWeight.bold)),
                                    subtitle: Text(
                                      "${sp.isChannel ? 'قناة' : 'مجموعة'} • @${sp.username}",
                                      style: TextStyle(color: _secondaryText, fontSize: 12),
                                    ),
                                    trailing: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _accentColor,
                                        foregroundColor: const Color(0xFF0D1B2A),
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      ),
                                      onPressed: () async {
                                        final joined = await ChatService.instance.joinConversation(sp);
                                        if (!ctx.mounted) return;
                                        Navigator.pop(ctx);
                                        await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => ChatRoomScreen(
                                              title: joined.name,
                                              subtitle: joined.isChannel ? "قناة تعليمية" : "مجموعة دراسية",
                                              isChannel: joined.isChannel,
                                              avatarChar: joined.name.isNotEmpty ? joined.name[0] : 'و',
                                              avatarUrl: joined.avatarUrl,
                                              conversationId: joined.id,
                                              recipientUsername: joined.username,
                                            ),
                                          ),
                                        );
                                        _loadConversations();
                                      },
                                      child: const Text("دخول", style: TextStyle(fontWeight: FontWeight.bold)),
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
      },
    );
  }

  Widget _buildChatActionOption({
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
          color: _surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _outlineColor, width: 1.0),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _selectedChipFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _outlineColor, width: 1.0),
              ),
              child: Icon(icon, color: _accentColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: WadiqTypography.titleMedium.copyWith(fontSize: 15, color: _primaryText),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: WadiqTypography.caption.copyWith(color: _secondaryText),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: _secondaryText),
          ],
        ),
      ),
    );
  }

  void _showNewChatDialog() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NewChatScreen(initialDarkMode: _isDarkMode),
      ),
    ).then((_) => _loadConversations());
  }

  void _legacyNewChatUnused() {
    final userController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _sheetBgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: _sheetBgColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: _outlineColor, width: 1.1)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "محادثة جديدة مع زميل",
                    style: WadiqTypography.titleLarge.copyWith(color: _primaryText),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: _secondaryText),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                "أدخل المعرّف الأكاديمي (@username) لبدء محادثة مشفرة فورية:",
                style: WadiqTypography.caption.copyWith(color: _secondaryText),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: userController,
                autofocus: true,
                style: TextStyle(color: _primaryText),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.alternate_email, color: _accentColor),
                  hintText: "مثال: ali_tech أو zainab_99",
                  hintStyle: TextStyle(color: _secondaryText.withValues(alpha: 0.7)),
                  filled: true,
                  fillColor: _surfaceColor,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: _outlineColor, width: 1.0),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: _accentColor, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: _selectedChipFill,
                    foregroundColor: _primaryText,
                    side: BorderSide(color: _accentColor, width: 1.3),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: Icon(Icons.send_rounded, color: _accentColor),
                  label: Text(
                    "بدء المحادثة الآن",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: _primaryText,
                    ),
                  ),
                  onPressed: () async {
                    final target = userController.text.trim();
                    if (target.isEmpty) return;

                    final cleanTarget = target.replaceAll('@', '').toLowerCase().trim();
                    final myUsername = AuthService.instance.currentUser.username.replaceAll('@', '').toLowerCase().trim();

                    if (cleanTarget == myUsername) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("لا يمكنك بدء محادثة مع نفسك."),
                          backgroundColor: WadiqColors.alert,
                        ),
                      );
                      return;
                    }

                    final exists = await AuthService.instance.isUsernameTaken(cleanTarget);
                    if (!exists) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text("المستخدم @$cleanTarget غير مسجل على المنصة! تأكد من المعرّف."),
                          backgroundColor: WadiqColors.alert,
                        ),
                      );
                      return;
                    }

                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    _openDirectChatWithUser(cleanTarget);
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _primaryText,
                        side: BorderSide(color: _outlineColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: Icon(Icons.campaign_outlined, color: _accentColor, size: 18),
                      label: const Text("إنشاء قناة"),
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const CreateGroupOrChannelScreen(isChannel: true)),
                        ).then((_) => _loadConversations());
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _primaryText,
                        side: BorderSide(color: _outlineColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: Icon(Icons.groups_outlined, color: _accentColor, size: 18),
                      label: const Text("إنشاء مجموعة"),
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const CreateGroupOrChannelScreen(isChannel: false)),
                        ).then((_) => _loadConversations());
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeaderCircleButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    double iconSize = 19,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: _surfaceColor,
            shape: BoxShape.circle,
            border: Border.all(color: _outlineColor, width: 1.05),
          ),
          child: Icon(icon, color: _primaryText.withValues(alpha: 0.85), size: iconSize),
        ),
      ),
    );
  }

  Widget _buildFilterPills() {
    final folders = ChatSettingsService.instance.folders;
    final activeIndex = _tabController.index.clamp(0, (folders.isEmpty ? 1 : folders.length) - 1);

    if (folders.length <= 4) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: List.generate(folders.length, (i) {
            final folder = folders[i];
            final isSelected = activeIndex == i;
            return Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  end: i < folders.length - 1 ? 8 : 0,
                ),
                child: _buildFilterPillItem(
                  label: folder.name,
                  isSelected: isSelected,
                  onTap: () => _tabController.animateTo(i),
                ),
              ),
            );
          }),
        ),
      );
    }

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: folders.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final folder = folders[i];
          final isSelected = activeIndex == i;
          return SizedBox(
            width: 96,
            child: _buildFilterPillItem(
              label: folder.name,
              isSelected: isSelected,
              onTap: () => _tabController.animateTo(i),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterPillItem({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 40,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? _selectedChipFill : _surfaceColor,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected ? _accentColor : _outlineColor,
            width: isSelected ? 1.45 : 1.05,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: _primaryText,
            fontSize: 13.5,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _getTabFilteredList();

    final content = SafeArea(
      bottom: false,
      child: Column(
            children: [
              // Top Header: Title on right, (+ | edit) circles on left
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "المراسلات",
                      style: WadiqTypography.displayMedium.copyWith(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        color: _primaryText,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildHeaderCircleButton(
                          icon: Icons.add_rounded,
                          tooltip: "إنشاء محادثة، قناة أو كروب",
                          onTap: _showChatCreationOptionsSheet,
                          iconSize: 20,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Container(
                            width: 1,
                            height: 20,
                            color: _outlineColor.withValues(alpha: 0.65),
                          ),
                        ),
                        _buildHeaderCircleButton(
                          icon: Icons.edit_outlined,
                          tooltip: "محادثة جديدة عبر @",
                          onTap: _showNewChatDialog,
                          iconSize: 17,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Search Pill Bar (above filter pills)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: _surfaceColor,
                    borderRadius: BorderRadius.circular(23),
                    border: Border.all(color: _outlineColor, width: 1.15),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: _accentColor, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          style: TextStyle(color: _primaryText, fontSize: 13.5),
                          decoration: InputDecoration(
                            hintText: "ابحث بالاسم أو اكتب @ للبحث عن مستخدم...",
                            hintStyle: TextStyle(
                              color: _primaryText.withValues(alpha: 0.85),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      if (_searchController.text.isNotEmpty)
                        IconButton(
                          icon: Icon(Icons.clear, size: 18, color: _secondaryText),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          onPressed: () => _searchController.clear(),
                        ),
                    ],
                  ),
                ),
              ),

              // Filter Pills Row: الكل | القنوات | المجموعات | الخاص
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 8),
                child: _buildFilterPills(),
              ),

              // Content Area
              Expanded(
                child: _isLoading
                    ? Center(
                        child: CircularProgressIndicator(color: _accentColor),
                      )
                    : list.isEmpty
                        ? _buildEmptyState()
                        : RefreshIndicator(
                            color: _accentColor,
                            onRefresh: _loadConversations,
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(14, 6, 14, 96),
                              itemCount: list.length,
                              separatorBuilder: (context, index) => const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final chat = list[index];
                                return _buildChatTile(chat);
                              },
                            ),
                          ),
              ),
            ],
          ),
        );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgColor,
        // Keep the conversations list on its original clean surface.  The
        // wallpaper remains available inside individual conversation rooms.
        body: content,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: _surfaceColor,
                shape: BoxShape.circle,
                border: Border.all(color: _outlineColor, width: 1.15),
              ),
              child: Icon(
                Icons.chat_outlined,
                size: 28,
                color: _outlineColor,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              "لا توجد محادثات نشطة بعد",
              style: WadiqTypography.titleLarge.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: _primaryText,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              "تواصل مباشرة مع زملائك بالجامعة عبر معرفهم @، أو أنشئ قناة أكاديمية أو مجموعة لمقرراتك.",
              style: WadiqTypography.caption.copyWith(
                fontSize: 13.5,
                height: 1.5,
                color: _secondaryText,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            InkWell(
              onTap: _showNewChatDialog,
              borderRadius: BorderRadius.circular(26),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
                decoration: BoxDecoration(
                  color: _surfaceColor,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: _outlineColor, width: 1.15),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, color: _outlineColor, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      "بدء محادثة جديدة عبر @",
                      style: TextStyle(
                        color: _primaryText,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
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

  Widget _buildChatTile(ConversationSummary chat) {
    final avatarChar = chat.name.isNotEmpty ? chat.name.substring(0, 1) : 'و';
    final capsuleBg = _isDarkMode
        ? const Color(0xFF152536).withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.90);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(38),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatRoomScreen(
                title: chat.name,
                subtitle: chat.isChannel
                    ? "قناة تعليمية"
                    : chat.isGroup
                        ? "مجموعة دراسية"
                        : "@${chat.username}",
                isChannel: chat.isChannel,
                avatarChar: avatarChar,
                avatarUrl: chat.avatarUrl,
                conversationId: chat.id,
                recipientUsername: chat.username,
              ),
            ),
          ).then((_) => _loadConversations());
        },
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 16, 10),
          decoration: BoxDecoration(
            color: capsuleBg,
            borderRadius: BorderRadius.circular(38),
            border: Border.all(
              color: _outlineColor,
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: _isDarkMode ? 0.22 : 0.05),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Stack(
                children: [
                  WadiqAvatar(
                    avatarUrl: chat.avatarUrl,
                    fallbackInitial: avatarChar,
                    radius: 25,
                    fontSize: 18,
                    border: Border.all(
                      color: _outlineColor,
                      width: 1.5,
                    ),
                    onTap: (!chat.isChannel && !chat.isGroup && chat.username.isNotEmpty)
                        ? () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => UserProfileScreen(
                                  name: chat.name,
                                  avatarChar: avatarChar,
                                  handle: "@${chat.username}",
                                  avatarUrl: chat.avatarUrl,
                                ),
                              ),
                            );
                          }
                        : null,
                  ),
                if (chat.isChannel || chat.isGroup)
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        color: _surfaceColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: _outlineColor, width: 0.9),
                      ),
                      child: Icon(
                        chat.isChannel ? Icons.campaign_outlined : Icons.groups_outlined,
                        size: 13,
                        color: _accentColor,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          chat.name,
                          style: WadiqTypography.titleMedium.copyWith(
                            fontSize: 15,
                            color: _primaryText,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        chat.time,
                        style: WadiqTypography.caption.copyWith(
                          fontSize: 11,
                          color: _secondaryText,
                        ),
                      ),
                      if (chat.unreadCount > 0)
                        Container(
                          margin: const EdgeInsetsDirectional.only(start: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: _accentColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            "${chat.unreadCount}",
                            style: TextStyle(
                              color: _isDarkMode ? const Color(0xFF0D1B2A) : Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (ChatSettingsService.instance.listPreviewMode > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      chat.lastMessage,
                      style: WadiqTypography.caption.copyWith(
                        color: _secondaryText,
                        fontSize: 13,
                      ),
                      maxLines: ChatSettingsService.instance.listPreviewMode,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
