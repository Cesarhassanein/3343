import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/chat_service.dart';
import '../../../../core/services/supabase_config.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../../../creation/presentation/screens/create_group_channel_screen.dart';
import 'chat_room_screen.dart';

class _SearchCandidate {
  final String name;
  final String username;
  final String? avatarUrl;
  final bool isChannel;
  final bool isGroup;
  final ConversationSummary? spaceConv;

  const _SearchCandidate({
    required this.name,
    required this.username,
    this.avatarUrl,
    this.isChannel = false,
    this.isGroup = false,
    this.spaceConv,
  });
}

class NewChatScreen extends StatefulWidget {
  final bool? initialDarkMode;

  const NewChatScreen({super.key, this.initialDarkMode});

  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<_SearchCandidate> _results = [];
  bool _isLoading = false;

  bool get _isDarkMode {
    if (widget.initialDarkMode != null) return widget.initialDarkMode!;
    final uri = Uri.base;
    if (uri.queryParameters.containsKey('theme')) {
      return uri.queryParameters['theme'] != 'light';
    }
    return AuthSessionTheme.isDarkMode;
  }

  Color get _bgColor => _isDarkMode ? const Color(0xFF0A1525) : Colors.white;
  Color get _pillFill => _isDarkMode ? const Color(0xFF182538) : Colors.white;
  Color get _outlineColor => _isDarkMode ? const Color(0xFF607777) : const Color(0xFF7B988B);
  Color get _primaryText => _isDarkMode ? Colors.white : const Color(0xFF111827);
  Color get _secondaryText => _isDarkMode ? const Color(0xFFBFD0DC) : const Color(0xFF4B5563);
  Color get _accentColor => _isDarkMode ? const Color(0xFF8FB3A4) : const Color(0xFF628E7A);

  @override
  void initState() {
    super.initState();
    _runSearch('');
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String rawQuery) async {
    final cleanQ = rawQuery.replaceAll('@', '').trim().toLowerCase();
    final myUsername = AuthService.instance.currentUser.username.replaceAll('@', '').trim().toLowerCase();

    setState(() => _isLoading = true);

    final Map<String, _SearchCandidate> found = {};

    // 1. Search via Backend auth store
    try {
      final backendUsers = await WadiqApiService.instance.searchUsers(cleanQ);
      for (final u in backendUsers) {
        final uname = (u['username']?.toString() ?? '').replaceAll('@', '').trim().toLowerCase();
        if (uname.isEmpty || uname == myUsername) continue;
        final fullName = (u['full_name']?.toString() ?? '').trim();
        found['user_$uname'] = _SearchCandidate(
          name: fullName.isNotEmpty ? fullName : uname,
          username: uname,
          avatarUrl: u['avatar_url']?.toString(),
        );
      }
    } catch (_) {}

    // 2. Also query Supabase profiles directly for real-time coverage
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final res = cleanQ.isEmpty
            ? await client.from('profiles').select('username, full_name, avatar_url').limit(25)
            : await client
                .from('profiles')
                .select('username, full_name, avatar_url')
                .or('username.ilike.%$cleanQ%,full_name.ilike.%$cleanQ%')
                .limit(25);
        for (final row in res as List<dynamic>) {
          final uname = (row['username']?.toString() ?? '').replaceAll('@', '').trim().toLowerCase();
          if (uname.isEmpty || uname == myUsername) continue;
          final fullName = (row['full_name']?.toString() ?? '').trim();
          found.putIfAbsent(
            'user_$uname',
            () => _SearchCandidate(
              name: fullName.isNotEmpty ? fullName : uname,
              username: uname,
              avatarUrl: row['avatar_url']?.toString(),
            ),
          );
        }
      } catch (_) {}
    }

    // 3. Also search public groups & channels
    try {
      final spaces = await ChatService.instance.searchRemoteChannelsAndGroups(cleanQ);
      for (final sp in spaces) {
        found[sp.id] = _SearchCandidate(
          name: sp.name,
          username: sp.username,
          avatarUrl: sp.avatarUrl,
          isChannel: sp.isChannel,
          isGroup: sp.isGroup,
          spaceConv: sp,
        );
      }
    } catch (_) {}

    // 4. Exact username check fallback if query is non-empty
    if (cleanQ.isNotEmpty && !found.containsKey('user_$cleanQ') && cleanQ != myUsername) {
      try {
        final exists = await AuthService.instance.isUsernameTaken(cleanQ);
        if (exists) {
          found['user_$cleanQ'] = _SearchCandidate(name: cleanQ, username: cleanQ);
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _results = found.values.toList();
      _isLoading = false;
    });
  }

  Future<void> _openCandidate(_SearchCandidate item) async {
    if (item.spaceConv != null) {
      final joined = await ChatService.instance.joinConversation(item.spaceConv!);
      if (!mounted) return;
      await Navigator.pushReplacement(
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
      return;
    }

    final myUsername = AuthService.instance.currentUser.username;
    final convId = ChatService.directConvId(myUsername, item.username);
    ChatService.instance.createOrOpenConversation(
      name: item.name,
      username: item.username,
      avatarUrl: item.avatarUrl,
    );

    if (!mounted) return;
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          title: item.name,
          subtitle: 'محادثة خاصة ومباشرة',
          isChannel: false,
          avatarChar: item.name.isNotEmpty ? item.name.substring(0, 1).toUpperCase() : 'و',
          avatarUrl: item.avatarUrl,
          conversationId: convId,
          recipientUsername: item.username,
        ),
      ),
    );
  }

  Widget _buildPillButton({
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _pillFill,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _outlineColor, width: 1.2),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: _primaryText,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultRow(_SearchCandidate item) {
    return Row(
      children: [
        // Main Cylindrical Capsule User Card
        Expanded(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _openCandidate(item),
              borderRadius: BorderRadius.circular(36),
              child: Container(
                height: 66,
                padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 16, 8),
                decoration: BoxDecoration(
                  color: _pillFill,
                  borderRadius: BorderRadius.circular(36),
                  border: Border.all(color: _outlineColor, width: 1.25),
                ),
                child: Row(
                  children: [
                    // Right-aligned Circular Avatar with subtle ring
                    WadiqAvatar(
                      avatarUrl: item.avatarUrl,
                      fallbackInitial: item.name.isNotEmpty ? item.name[0] : 'م',
                      radius: 23,
                      fontSize: 17,
                      border: Border.all(
                        color: _isDarkMode ? Colors.white.withValues(alpha: 0.75) : _outlineColor,
                        width: 1.4,
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Centered User Name & @username
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _primaryText,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.isChannel
                                ? "@${item.username} • قناة"
                                : item.isGroup
                                    ? "@${item.username} • مجموعة"
                                    : "@${item.username}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              color: _secondaryText,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Left Circular '+' Action Button
        InkWell(
          onTap: () => _openCandidate(item),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _pillFill,
              shape: BoxShape.circle,
              border: Border.all(color: _outlineColor, width: 1.15),
            ),
            child: Icon(Icons.add_rounded, color: _accentColor, size: 19),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgColor,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Header: Title on right + Circular Back button on left
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "محادثة جديدة",
                      style: WadiqTypography.titleLarge.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: _primaryText,
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        if (Navigator.canPop(context)) Navigator.pop(context);
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: _pillFill,
                          shape: BoxShape.circle,
                          border: Border.all(color: _outlineColor, width: 1.15),
                        ),
                        child: Icon(Icons.arrow_back_rounded, color: _accentColor, size: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 2. Search Input Field ("أكتب اسم المستخدم @")
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: _pillFill,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _outlineColor, width: 1.2),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: _accentColor, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          style: TextStyle(color: _primaryText, fontSize: 14.5),
                          decoration: InputDecoration(
                            hintText: "أكتب اسم المستخدم @",
                            hintStyle: TextStyle(color: _secondaryText, fontSize: 14),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onSubmitted: _runSearch,
                          onChanged: (v) {
                            if (v.trim().isEmpty) _runSearch('');
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 3. Row: إنشاء مجموعة | إنشاء قناة
                Row(
                  children: [
                    Expanded(
                      child: _buildPillButton(
                        label: "إنشاء مجموعة",
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CreateGroupOrChannelScreen(
                                isChannel: false,
                                initialDarkMode: _isDarkMode,
                              ),
                            ),
                          ).then((_) => _runSearch(_searchController.text));
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildPillButton(
                        label: "إنشاء قناة",
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CreateGroupOrChannelScreen(
                                isChannel: true,
                                initialDarkMode: _isDarkMode,
                              ),
                            ),
                          ).then((_) => _runSearch(_searchController.text));
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // 4. Full-width Search Button ("بحث")
                _buildPillButton(
                  label: "بحث",
                  onTap: () => _runSearch(_searchController.text),
                ),
                const SizedBox(height: 20),

                // 5. Results Header ("نتائج البحث")
                Text(
                  "نتائج البحث",
                  style: TextStyle(
                    color: _primaryText,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),

                // 6. Results List
                Expanded(
                  child: _isLoading
                      ? Center(child: CircularProgressIndicator(color: _accentColor))
                      : _results.isEmpty
                          ? Center(
                              child: Text(
                                "لا توجد نتائج مطابقة",
                                style: TextStyle(color: _secondaryText, fontSize: 14),
                              ),
                            )
                          : ListView.separated(
                              itemCount: _results.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 12),
                              itemBuilder: (_, i) => _buildResultRow(_results[i]),
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
