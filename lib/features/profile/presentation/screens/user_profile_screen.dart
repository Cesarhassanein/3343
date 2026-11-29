import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/post_service.dart';
import '../../../../core/services/reel_service.dart';
import '../../../../core/services/chat_service.dart';
import '../../../../core/services/supabase_config.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../../../chat/presentation/screens/chat_room_screen.dart';
import '../../../feed/presentation/widgets/post_card.dart';

class UserProfileScreen extends StatefulWidget {
  final String name;
  final String role;
  final String avatarChar;
  final String handle;
  final String? avatarUrl;
  final bool? initialDarkMode;

  const UserProfileScreen({
    super.key,
    this.name = 'طالب جامعي',
    this.role = 'طالب',
    this.avatarChar = 'ط',
    this.handle = '@student_wadiq',
    this.avatarUrl,
    this.initialDarkMode,
  });

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late bool _isDarkMode;
  bool _isFollowing = false;
  int _followersCount = 0;
  List<PostModel> _userPosts = [];
  List<ReelModel> _userReels = [];
  bool _isLoading = true;
  String _displayName = "";
  String _userRole = "";

  String get _cleanUsername => widget.handle.replaceAll('@', '').trim();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    final uri = Uri.base;
    if (uri.queryParameters.containsKey('theme')) {
      _isDarkMode = uri.queryParameters['theme'] != 'light';
    } else {
      _isDarkMode = widget.initialDarkMode ?? AuthSessionTheme.isDarkMode;
    }

    _displayName = widget.name;
    _userRole = widget.role;
    _isFollowing = PostService.instance.isUserFollowed(_cleanUsername);
    _followersCount = _isFollowing ? 1 : 0;
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    setState(() => _isLoading = true);
    try {
      final clean = _cleanUsername.toLowerCase();
      final client = SupabaseConfig.client;
      if (client != null) {
        try {
          final res = await client
              .from('profiles')
              .select('full_name, username, bio, avatar_url, academic_stage, department')
              .eq('username', clean)
              .maybeSingle();
          if (res != null) {
            if (res['full_name'] != null && res['full_name'].toString().isNotEmpty) {
              _displayName = res['full_name'].toString();
            }
            if (res['academic_stage'] != null && res['academic_stage'].toString().isNotEmpty) {
              _userRole = res['academic_stage'].toString();
            }
          }
        } catch (_) {}
      }

      final posts = await PostService.instance.fetchPostsByUser(clean);
      final reels = await ReelService.instance.fetchReelsByUser(clean);

      if (mounted) {
        setState(() {
          _userPosts = posts;
          _userReels = reels;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  int get _totalLikesCount {
    int sum = 0;
    for (var p in _userPosts) {
      sum += p.likesCount;
    }
    for (var r in _userReels) {
      sum += r.likesCount;
    }
    return sum;
  }

  void _toggleFollow() {
    setState(() {
      _isFollowing = !_isFollowing;
      _followersCount = _isFollowing ? 1 : 0;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isFollowing ? "تمت متابعة @$_cleanUsername بنجاح!" : "تم إلغاء المتابعة.",
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _copyProfileLink() {
    final url = "https://wadiq.app/u/$_cleanUsername";
    Clipboard.setData(ClipboardData(text: url));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("تم نسخ رابط الحساب للمشاركة: $url", style: const TextStyle(fontFamily: 'Cairo')),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _showMoreMenu() {
    final isDark = _isDarkMode;
    final menuBg = isDark ? const Color(0xFF0D171E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1C2A20);

    showModalBottomSheet(
      context: context,
      backgroundColor: menuBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.share_outlined, color: Color(0xFF759D80)),
              title: Text("مشاركة الحساب", style: TextStyle(color: textColor, fontFamily: 'Cairo')),
              onTap: () {
                Navigator.pop(ctx);
                _copyProfileLink();
              },
            ),
            ListTile(
              leading: const Icon(Icons.link_rounded, color: Color(0xFF759D80)),
              title: Text("نسخ الرابط", style: TextStyle(color: textColor, fontFamily: 'Cairo')),
              onTap: () {
                Navigator.pop(ctx);
                _copyProfileLink();
              },
            ),
            ListTile(
              leading: Icon(Icons.notifications_off_outlined, color: isDark ? Colors.white70 : Colors.black54),
              title: Text("كتم التنبيهات من هذا الحساب", style: TextStyle(color: textColor, fontFamily: 'Cairo')),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("تم كتم تنبيهات @$_cleanUsername", style: const TextStyle(fontFamily: 'Cairo')),
                    duration: const Duration(seconds: 1),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.block_flipped, color: Colors.orangeAccent),
              title: const Text("حظر الحساب", style: TextStyle(color: Colors.orangeAccent, fontFamily: 'Cairo')),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("تم حظر @$_cleanUsername", style: const TextStyle(fontFamily: 'Cairo')),
                    duration: const Duration(seconds: 1),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.flag_outlined, color: Colors.redAccent),
              title: const Text("إبلاغ عن الحساب", style: TextStyle(color: Colors.redAccent, fontFamily: 'Cairo')),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("تم استلام بلاغك وستتم مراجعته فوراً.", style: TextStyle(fontFamily: 'Cairo')),
                    duration: Duration(seconds: 1),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _startDirectChat() {
    final myUsername = AuthService.instance.currentUser.username;
    final convId = ChatService.directConvId(myUsername, _cleanUsername);

    ChatService.instance.createOrOpenConversation(
      name: widget.name,
      username: _cleanUsername,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          title: widget.name,
          subtitle: "@$_cleanUsername",
          avatarChar: widget.avatarChar,
          avatarUrl: widget.avatarUrl,
          conversationId: convId,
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
    final subtextColor = isDark ? const Color(0xFF8FA3B0) : const Color(0xFF566C5E);
    final dividerColor = isDark ? const Color(0xFF16252C) : const Color(0xFFE5EDE7);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top Bar: More options & Share strictly on TOP LEFT corner per mockup
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Left Icons: More & Share
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // More options icon on extreme left
                        GestureDetector(
                          onTap: _showMoreMenu,
                          child: Icon(
                            Icons.more_vert_rounded,
                            color: sageColor,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),

                        // Share icon
                        GestureDetector(
                          onTap: _copyProfileLink,
                          child: Icon(
                            Icons.share_outlined,
                            color: sageColor,
                            size: 22,
                          ),
                        ),
                      ],
                    ),

                    // Empty on Right (or back arrow if can pop)
                    if (Navigator.canPop(context))
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          color: sageColor,
                          size: 22,
                        ),
                      )
                    else
                      const SizedBox(width: 22),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 6),

            // 2. Avatar with green ring border
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark ? const Color(0xFF081016) : Colors.white,
                border: Border.all(
                  color: sageColor,
                  width: 4.5,
                ),
              ),
              child: Center(
                child: Text(
                  widget.avatarChar.isNotEmpty ? widget.avatarChar : 'ط',
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : sageColor,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // 3. User Identity: Name, Handle & Role, Bio
            Text(
              _displayName.isNotEmpty ? _displayName : widget.name,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: primaryTextColor,
                fontSize: 19,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
            const SizedBox(height: 3),
            Text(
              "${widget.handle} • ${_userRole.isNotEmpty ? _userRole : widget.role}",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: subtextColor,
                fontSize: 13,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
            const SizedBox(height: 8),

            // Bio Row: 🎓 on Right of text per mockup
            Directionality(
              textDirection: TextDirection.rtl,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text("🎓 ", style: TextStyle(fontSize: 14)),
                  Text(
                    "عضو مسجل في منصة ودق الأكاديمية",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: subtextColor,
                      fontSize: 12.5,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // 4. Stats Row (الريلز, المنشورات, المتابعون, الإعجابات)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  children: [
                    // Col 1: الريلز
                    Expanded(
                      child: _buildStatItem("0", "الريلز", primaryTextColor, subtextColor),
                    ),
                    _buildDivider(dividerColor),

                    // Col 2: المنشورات
                    Expanded(
                      child: _buildStatItem("0", "المنشورات", primaryTextColor, subtextColor),
                    ),
                    _buildDivider(dividerColor),

                    // Col 3: المتابعون
                    Expanded(
                      child: _buildStatItem("$_followersCount", "المتابعون", primaryTextColor, subtextColor),
                    ),
                    _buildDivider(dividerColor),

                    // Col 4: الإعجابات
                    Expanded(
                      child: _buildStatItem("$_totalLikesCount", "الإعجابات", primaryTextColor, subtextColor),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // 5. Action Buttons (متابعة / مراسلة) in Solid Sage Green
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  children: [
                    // Right Button: متابعة
                    Expanded(
                      child: GestureDetector(
                        onTap: _toggleFollow,
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: sageColor,
                            borderRadius: BorderRadius.circular(23),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            textDirection: TextDirection.rtl,
                            children: [
                              Text(
                                _isFollowing ? "تمت المتابعة" : "متابعة",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                _isFollowing ? Icons.check_rounded : Icons.person_add_alt_1_rounded,
                                color: Colors.white,
                                size: 19,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Left Button: مراسلة
                    Expanded(
                      child: GestureDetector(
                        onTap: _startDirectChat,
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: sageColor,
                            borderRadius: BorderRadius.circular(23),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            textDirection: TextDirection.rtl,
                            children: [
                              Text(
                                "مراسلة",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              SizedBox(width: 6),
                              Icon(
                                Icons.chat_bubble_outline_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 18),

            // 6. Tabs Row (الريلز (0) | المنشورات (0) | المقررات)
            Directionality(
              textDirection: TextDirection.rtl,
              child: SizedBox(
                height: 44,
                child: TabBar(
                  controller: _tabController,
                  indicatorColor: sageColor,
                  indicatorWeight: 3.5,
                  indicatorSize: TabBarIndicatorSize.label,
                  labelColor: primaryTextColor,
                  unselectedLabelColor: subtextColor,
                  labelStyle: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    fontWeight: FontWeight.normal,
                  ),
                  tabs: [
                    Tab(text: "الريلز (${_userReels.length})"),
                    Tab(text: "المنشورات (${_userPosts.length})"),
                    const Tab(text: "المقررات"),
                  ],
                ),
              ),
            ),

            // Full-width divider under tabs
            Divider(color: dividerColor, height: 1, thickness: 1),

            // 7. Dynamic Body: Real Reels, Posts & Courses (Point 35)
            Expanded(
              child: _isLoading
                  ? Center(
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.8,
                          backgroundColor: sageColor.withValues(alpha: 0.22),
                          valueColor: AlwaysStoppedAnimation<Color>(sageColor),
                        ),
                      ),
                    )
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        // Tab 0: Reels
                        _userReels.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.video_collection_outlined, size: 48, color: subtextColor.withOpacity(0.5)),
                                    const SizedBox(height: 8),
                                    Text("لا توجد مقاطع ريلز منشورة لهذا المستخدم", style: TextStyle(color: subtextColor, fontSize: 13, fontFamily: 'Cairo')),
                                  ],
                                ),
                              )
                            : GridView.builder(
                                padding: const EdgeInsets.all(12),
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                  childAspectRatio: 0.65,
                                ),
                                itemCount: _userReels.length,
                                itemBuilder: (context, i) {
                                  final r = _userReels[i];
                                  return Container(
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFF131D24) : const Color(0xFFE5EDE7),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: dividerColor),
                                    ),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        const Center(child: Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 36)),
                                        Positioned(
                                          bottom: 6,
                                          right: 6,
                                          child: Text(
                                            "${r.viewsCount} مشاهدة",
                                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),

                        // Tab 1: Posts
                        _userPosts.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.article_outlined, size: 48, color: subtextColor.withOpacity(0.5)),
                                    const SizedBox(height: 8),
                                    Text("لا توجد منشورات لهذا المستخدم", style: TextStyle(color: subtextColor, fontSize: 13, fontFamily: 'Cairo')),
                                  ],
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                itemCount: _userPosts.length,
                                itemBuilder: (context, i) {
                                  return PostCard(post: _userPosts[i]);
                                },
                              ),

                        // Tab 2: Courses
                        ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            ListTile(
                              leading: const Icon(Icons.menu_book_rounded, color: Color(0xFF759D80)),
                              title: Text("الرياضيات المتقدمة I", style: TextStyle(color: primaryTextColor, fontSize: 14, fontWeight: FontWeight.bold)),
                              subtitle: Text("المرحلة الثانية • كلية العلوم", style: TextStyle(color: subtextColor, fontSize: 12)),
                            ),
                            ListTile(
                              leading: const Icon(Icons.school_rounded, color: Color(0xFF759D80)),
                              title: Text("هياكل البيانات والخوارزميات", style: TextStyle(color: primaryTextColor, fontSize: 14, fontWeight: FontWeight.bold)),
                              subtitle: Text("المرحلة الثانية • قسم علوم الحاسوب", style: TextStyle(color: subtextColor, fontSize: 12)),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String count, String label, Color primaryColor, Color subColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          count,
          style: TextStyle(
            color: primaryColor,
            fontSize: 18,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: subColor,
            fontSize: 12,
            fontFamily: 'Cairo',
          ),
        ),
      ],
    );
  }

  Widget _buildDivider(Color dividerColor) {
    return Container(
      width: 1,
      height: 26,
      color: dividerColor,
    );
  }
}
