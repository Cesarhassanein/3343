import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/services/post_service.dart';
import '../../../../core/services/reel_service.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import '../../../profile/presentation/screens/user_profile_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  int _selectedFilter = 0; // 0: الكل, 1: المستخدمون, 2: المنشورات, 3: الريلز
  bool _loading = false;
  List<Map<String, dynamic>> _users = [];
  List<PostModel> _posts = [];
  List<ReelModel> _reels = [];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() {
        _users = [];
        _posts = [];
        _reels = [];
      });
      return;
    }

    setState(() => _loading = true);
    final lower = q.toLowerCase();

    final usersFuture = WadiqApiService.instance.searchUsers(q);
    final postsFuture = PostService.instance.fetchPosts();
    final reelsFuture = ReelService.instance.fetchReels();
    final usersRes = await usersFuture;
    final allPosts = await postsFuture;
    final allReels = await reelsFuture;

    if (!mounted) return;
    setState(() {
      _users = usersRes;
      _posts = allPosts
          .where((p) =>
              p.content.toLowerCase().contains(lower) ||
              p.authorName.toLowerCase().contains(lower) ||
              p.authorUsername.toLowerCase().contains(lower))
          .toList();
      _reels = allReels
          .where((r) =>
              (r.caption ?? '').toLowerCase().contains(lower) ||
              r.creatorName.toLowerCase().contains(lower) ||
              r.creatorUsername.toLowerCase().contains(lower))
          .toList();
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: WadiqColors.obsidianBlack,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: TextField(
                  controller: _controller,
                  onChanged: _runSearch,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'ابحث عن مستخدمين، منشورات، أو ريلز...',
                    hintStyle: const TextStyle(color: WadiqColors.textSecondary, fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF10B981)),
                    suffixIcon: _controller.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, color: Colors.white54),
                            onPressed: () {
                              _controller.clear();
                              _runSearch('');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: WadiqColors.cardSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                    ),
                  ),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _buildChip(0, 'الكل'),
                    const SizedBox(width: 8),
                    _buildChip(1, 'المستخدمون'),
                    const SizedBox(width: 8),
                    _buildChip(2, 'المنشورات'),
                    const SizedBox(width: 8),
                    _buildChip(3, 'الريلز'),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator(color: Color(0xFF10B981)))
                    : _controller.text.trim().isEmpty
                        ? const Center(
                            child: Text(
                              'اكتب للبحث في منصة ودق',
                              style: TextStyle(color: WadiqColors.textSecondary, fontSize: 14),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 95),
                            children: [
                              if ((_selectedFilter == 0 || _selectedFilter == 1) && _users.isNotEmpty) ...[
                                const Text('المستخدمون', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 6),
                                ..._users.map((u) {
                                  final uname = u['username']?.toString() ?? '';
                                  final fname = u['full_name']?.toString() ?? uname;
                                  final av = u['avatar_url']?.toString();
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: WadiqAvatar(
                                      fallbackInitial: fname.isNotEmpty ? fname[0] : 'و',
                                      avatarUrl: av,
                                      radius: 20,
                                    ),
                                    title: Text(fname, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                    subtitle: Text('@$uname', style: const TextStyle(color: WadiqColors.textSecondary)),
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => UserProfileScreen(
                                            name: fname,
                                            role: u['role']?.toString() ?? 'طالب',
                                            avatarChar: fname.isNotEmpty ? fname[0] : 'و',
                                            handle: '@$uname',
                                            avatarUrl: av,
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                }),
                                const SizedBox(height: 12),
                              ],
                              if ((_selectedFilter == 0 || _selectedFilter == 2) && _posts.isNotEmpty) ...[
                                const Text('المنشورات', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 6),
                                ..._posts.map((p) => Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: WadiqColors.cardSurface,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('@${p.authorUsername}', style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 12)),
                                          const SizedBox(height: 4),
                                          Text(p.content, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
                                        ],
                                      ),
                                    )),
                                const SizedBox(height: 12),
                              ],
                              if ((_selectedFilter == 0 || _selectedFilter == 3) && _reels.isNotEmpty) ...[
                                const Text('الريلز', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 6),
                                ..._reels.map((r) => Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: WadiqColors.cardSurface,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.play_circle_outline_rounded, color: Color(0xFF10B981)),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              r.caption ?? '@${r.creatorUsername}',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: Colors.white),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )),
                              ],
                              if (_users.isEmpty && _posts.isEmpty && _reels.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.only(top: 40),
                                  child: Center(
                                    child: Text('لا توجد نتائج مطابقة', style: TextStyle(color: WadiqColors.textSecondary)),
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

  Widget _buildChip(int index, String label) {
    final selected = _selectedFilter == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF10B981) : WadiqColors.cardSurface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.black : Colors.white70,
            fontWeight: FontWeight.bold,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}
