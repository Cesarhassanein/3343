import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/reel_service.dart';
import '../../../../core/services/post_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/chat_service.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../widgets/reel_video_player_widget.dart';
import '../../../profile/presentation/screens/user_profile_screen.dart';
import '../../../creation/presentation/screens/tiktok_camera_screen.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import '../../../../core/widgets/protected_media_guard.dart';

class ReelsScreen extends StatefulWidget {
  final bool isActive;
  final bool embeddedInHome;
  final VoidCallback? onBackPressed;

  const ReelsScreen({
    super.key,
    this.isActive = true,
    this.embeddedInHome = false,
    this.onBackPressed,
  });

  @override
  State<ReelsScreen> createState() => _ReelsScreenState();
}

class _ReelsScreenState extends State<ReelsScreen> with TickerProviderStateMixin {
  static const Color _wadiqGreen = Color(0xFF55A967);

  final PageController _pageController = PageController();
  List<ReelModel> _reels = [];
  bool _isLoading = true;
  bool _isPlaying = true;
  int _selectedFilterIndex = 0; // 0: العام, 1: أتابعهم
  int _currentIndex = 0;

  // Real controller tracking for the active reel
  VideoPlayerController? _activeController;
  Duration _videoPosition = Duration.zero;
  Duration _videoDuration = Duration.zero;
  bool _isScrubbing = false;

  // Search & Inline Comment
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _inlineCommentController = TextEditingController();
  String _searchQuery = '';

  // Rotating disc animation controller
  late AnimationController _discAnimationController;

  // Preloaded controllers for upcoming 5 videos
  final Map<String, VideoPlayerController> _preloadedControllers = {};

  // Double tap heart pop animation
  bool _showHeartAnimation = false;
  Offset _heartPosition = Offset.zero;
  final Set<String> _expandedCaptions = {};

  void _handleDoubleTapLike(ReelModel reel, Offset localPosition) {
    if (!reel.isLiked) {
      ReelService.instance.toggleLike(reel);
    }
    setState(() {
      _showHeartAnimation = true;
      _heartPosition = localPosition;
    });
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) {
        setState(() {
          _showHeartAnimation = false;
        });
      }
    });
  }

  void _preloadUpcomingVideos(int currentIdx, List<ReelModel> list) {
    for (int i = 1; i <= 5; i++) {
      final nextIdx = currentIdx + i;
      if (nextIdx < list.length) {
        final r = list[nextIdx];
        if (!_preloadedControllers.containsKey(r.id)) {
          final url = r.videoUrl.trim();
          if (url.startsWith('http')) {
            try {
              final c = VideoPlayerController.networkUrl(
                Uri.parse(url),
                videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
              );
              c.setVolume(0.0);
              c.initialize().then((_) {
                if (mounted) setState(() {});
              }).catchError((_) {});
              _preloadedControllers[r.id] = c;
            } catch (_) {}
          }
        }
      }
    }

    if (_preloadedControllers.length > 12) {
      final keysToRemove = _preloadedControllers.keys
          .where((k) => !list.skip(currentIdx).take(6).any((r) => r.id == k))
          .take(5)
          .toList();
      for (var k in keysToRemove) {
        _preloadedControllers[k]?.dispose();
        _preloadedControllers.remove(k);
      }
    }
  }

  // Landscape fullscreen mode
  bool _isLandscapeFullscreen = false;

  List<ReelModel> get _displayedReels {
    List<ReelModel> list;
    if (_selectedFilterIndex == 0) {
      list = _reels;
    } else {
      list = _reels.where((r) => PostService.instance.isUserFollowed(r.creatorUsername)).toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      list = list.where((r) {
        final cap = (r.caption ?? '').toLowerCase();
        final name = r.creatorName.toLowerCase();
        final user = r.creatorUsername.toLowerCase();
        final sound = r.soundTitle.toLowerCase();
        return cap.contains(q) || name.contains(q) || user.contains(q) || sound.contains(q);
      }).toList();
    }

    return list;
  }

  @override
  void initState() {
    super.initState();
    _discAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    if (widget.isActive && _isPlaying) {
      _discAnimationController.repeat();
    }
    _loadReels();
  }

  @override
  void didUpdateWidget(covariant ReelsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      if (!widget.isActive) {
        _activeController?.pause();
        _activeController?.setVolume(0.0);
        _discAnimationController.stop();
      } else {
        _activeController?.setVolume(1.0);
        if (_isPlaying) {
          _activeController?.play();
          _discAnimationController.repeat();
        }
      }
    }
  }

  Future<void> _loadReels() async {
    final list = await ReelService.instance.fetchReels();
    for (var r in list) {
      r.isFollowing = PostService.instance.isUserFollowed(r.creatorUsername);
      r.isSaved = ReelService.instance.isReelSaved(r.id);
      r.isReposted = ReelService.instance.isReelReposted(r.id);
    }
    if (!mounted) return;
    setState(() {
      _reels = list;
      _isLoading = false;
    });
    _preloadUpcomingVideos(0, list);
  }

  @override
  void dispose() {
    for (var c in _preloadedControllers.values) {
      c.dispose();
    }
    _preloadedControllers.clear();
    _activeController?.removeListener(_onControllerUpdate);
    _discAnimationController.dispose();
    _pageController.dispose();
    _searchController.dispose();
    _inlineCommentController.dispose();
    if (_isLandscapeFullscreen) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
    super.dispose();
  }

  void _onControllerReady(VideoPlayerController controller) {
    _activeController?.removeListener(_onControllerUpdate);
    _activeController = controller;
    _activeController!.addListener(_onControllerUpdate);

    if (mounted) {
      setState(() {
        _videoPosition = controller.value.position;
        _videoDuration = controller.value.duration;
      });
      if (widget.isActive && _isPlaying) {
        _discAnimationController.repeat();
      }
    }
  }

  void _onControllerUpdate() {
    if (_activeController == null || !mounted || _isScrubbing) return;
    final val = _activeController!.value;
    if (val.isInitialized) {
      setState(() {
        _videoPosition = val.position;
        _videoDuration = val.duration;
      });
      if (val.isPlaying && !_discAnimationController.isAnimating && widget.isActive) {
        _discAnimationController.repeat();
      } else if (!val.isPlaying && _discAnimationController.isAnimating) {
        _discAnimationController.stop();
      }
    }
  }

  void _togglePlayPause() {
    if (_activeController == null) return;
    setState(() {
      _isPlaying = !_isPlaying;
      if (_isPlaying && widget.isActive) {
        _activeController!.play();
        _discAnimationController.repeat();
      } else {
        _activeController!.pause();
        _discAnimationController.stop();
      }
    });
  }

  // --- 1. SEARCH FUNCTIONALITY ---
  void _toggleSearch() {
    _showTikTokSearchOverlay();
  }

  void _showTikTokSearchOverlay() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: WadiqColors.obsidianBlack,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final trendingTags = [
              "#اكسبلور",
              "#ودق_التعليمية",
              "#برمجة_فلاتر",
              "#ذكاء_اصطناعي",
              "#فيزياء_كمية",
              "#نصائح_جامعية",
              "#أمن_سيبراني",
            ];

            final query = _searchQuery.toLowerCase().trim();
            final results = query.isEmpty
                ? <ReelModel>[]
                : _reels.where((r) {
                    final caption = (r.caption ?? '').toLowerCase();
                    final creator = r.creatorName.toLowerCase();
                    final username = r.creatorUsername.toLowerCase();
                    return caption.contains(query) || creator.contains(query) || username.contains(query);
                  }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.88,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Search TextField (TikTok style)
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(
                            color: WadiqColors.elevatedSurface,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: WadiqColors.surfaceBorder),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Row(
                            children: [
                              const Icon(Icons.search_rounded, color: Colors.white60, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  autofocus: true,
                                  style: const TextStyle(color: Colors.white, fontSize: 14),
                                  decoration: const InputDecoration(
                                    hintText: "ابحث عن فيديوهات، وسوم، صناع محتوى...",
                                    hintStyle: TextStyle(color: Colors.white38, fontSize: 13),
                                    border: InputBorder.none,
                                    isDense: true,
                                  ),
                                  onChanged: (val) {
                                    setModalState(() => _searchQuery = val);
                                    setState(() => _searchQuery = val);
                                  },
                                ),
                              ),
                              if (_searchController.text.isNotEmpty)
                                GestureDetector(
                                  onTap: () {
                                    _searchController.clear();
                                    setModalState(() => _searchQuery = '');
                                    setState(() => _searchQuery = '');
                                  },
                                  child: const Icon(Icons.cancel, color: Colors.white54, size: 18),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text("إلغاء", style: TextStyle(color: WadiqColors.primaryAmber, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  if (query.isEmpty) ...[
                    // Trending hashtags section
                    Text("الوسوم الأكثر تداولاً 🔥", style: WadiqTypography.titleMedium.copyWith(color: Colors.white, fontSize: 15)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: trendingTags.map((tag) {
                        return ActionChip(
                          backgroundColor: WadiqColors.cardSurface,
                          side: const BorderSide(color: WadiqColors.surfaceBorder),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          label: Text(tag, style: const TextStyle(color: Colors.white, fontSize: 13)),
                          onPressed: () {
                            _searchController.text = tag;
                            setModalState(() => _searchQuery = tag);
                            setState(() => _searchQuery = tag);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    Text("مقترحة لك 🎬", style: WadiqTypography.titleMedium.copyWith(color: Colors.white, fontSize: 15)),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.separated(
                        itemCount: _reels.take(6).length,
                        separatorBuilder: (_, __) => const Divider(color: WadiqColors.surfaceBorder, height: 16),
                        itemBuilder: (context, idx) {
                          final r = _reels[idx];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Container(
                              width: 44,
                              height: 56,
                              decoration: BoxDecoration(
                                color: WadiqColors.cardSurface,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.play_circle_fill, color: WadiqColors.primaryAmber, size: 24),
                            ),
                            title: Text(
                              r.caption ?? r.soundTitle,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text("@${r.creatorUsername} • ${r.likesCount} إعجاب", style: const TextStyle(color: Colors.white54, fontSize: 11)),
                            onTap: () {
                              Navigator.pop(ctx);
                              final foundIdx = _displayedReels.indexWhere((item) => item.id == r.id);
                              if (foundIdx != -1) {
                                _pageController.jumpToPage(foundIdx);
                              }
                            },
                          );
                        },
                      ),
                    ),
                  ] else ...[
                    Text("نتائج البحث (${results.length})", style: WadiqTypography.caption.copyWith(color: Colors.white70)),
                    const SizedBox(height: 10),
                    Expanded(
                      child: results.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.search_off_rounded, size: 48, color: Colors.white30),
                                  const SizedBox(height: 12),
                                  Text("لا توجد نتائج مطابقة لـ '$query'", style: const TextStyle(color: Colors.white54)),
                                ],
                              ),
                            )
                          : ListView.separated(
                              itemCount: results.length,
                              separatorBuilder: (_, __) => const Divider(color: WadiqColors.surfaceBorder, height: 16),
                              itemBuilder: (context, idx) {
                                final r = results[idx];
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Container(
                                    width: 44,
                                    height: 56,
                                    decoration: BoxDecoration(
                                      color: WadiqColors.cardSurface,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(Icons.play_arrow_rounded, color: WadiqColors.primaryAmber, size: 28),
                                  ),
                                  title: Text(
                                    r.caption ?? r.soundTitle,
                                    style: const TextStyle(color: Colors.white, fontSize: 13),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text("@${r.creatorUsername}", style: const TextStyle(color: Colors.white54, fontSize: 11)),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    final foundIdx = _displayedReels.indexWhere((item) => item.id == r.id);
                                    if (foundIdx != -1) {
                                      _pageController.jumpToPage(foundIdx);
                                    }
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- 3. SAVE TO PLATFORM & COLLECTIONS ---
  void _saveReel(ReelModel reel) async {
    final isAlreadySaved = ReelService.instance.isReelSaved(reel.id);

    if (isAlreadySaved) {
      await ReelService.instance.removeReelFromPlatform(reel.id);
      setState(() => reel.isSaved = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("تمت إزالة المقطع من المحفوظات."),
            backgroundColor: WadiqColors.alert,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } else {
      await ReelService.instance.saveReelToPlatform(reel);
      setState(() => reel.isSaved = true);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: WadiqColors.cardSurface,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            content: Row(
              children: [
                const Icon(Icons.bookmark_added_rounded, color: WadiqColors.primaryAmber),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    "تم الحفظ في المنصة (تم إشعار صاحب الحساب)",
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    _showAddToCollectionSheet(reel);
                  },
                  child: const Text(
                    "أضفه إلى مجموعة",
                    style: TextStyle(color: WadiqColors.primaryAmber, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    }
  }

  void _showAddToCollectionSheet(ReelModel reel) {
    final collectionNameController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: WadiqColors.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final collections = ReelService.instance.getCollections();
            final savedIn = ReelService.instance.getCollectionsForReel(reel.id);

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
                left: 16,
                right: 16,
                top: 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("حفظ في مجموعة", style: WadiqTypography.titleMedium.copyWith(color: Colors.white)),
                      const Icon(Icons.folder_special_rounded, color: WadiqColors.primaryAmber),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Create new collection row
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: collectionNameController,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          decoration: InputDecoration(
                            hintText: "اسم مجموعة جديدة...",
                            hintStyle: WadiqTypography.caption,
                            filled: true,
                            fillColor: WadiqColors.elevatedSurface,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: WadiqColors.primaryAmber,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () async {
                          final name = collectionNameController.text.trim();
                          if (name.isEmpty) return;
                          await ReelService.instance.createCollection(name);
                          await ReelService.instance.addReelToCollection(reel.id, name);
                          collectionNameController.clear();
                          setModalState(() {});
                          if (mounted) setState(() {});
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(
                              content: Text("تمت إضافة المقطع إلى مجموعة '$name' بنجاح!"),
                              backgroundColor: WadiqColors.primaryAmber,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        child: const Text("إنشاء +", style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text("المجموعات السابقة:", style: WadiqTypography.caption.copyWith(color: Colors.white70)),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: collections.length,
                      separatorBuilder: (_, __) => const Divider(color: WadiqColors.divider, height: 1),
                      itemBuilder: (context, idx) {
                        final cName = collections[idx];
                        final isIn = savedIn.contains(cName);
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            isIn ? Icons.check_circle_rounded : Icons.folder_outlined,
                            color: isIn ? WadiqColors.primaryAmber : Colors.white70,
                          ),
                          title: Text(cName, style: const TextStyle(color: Colors.white, fontSize: 14)),
                          trailing: isIn
                              ? const Text("مضاف ✓", style: TextStyle(color: WadiqColors.primaryAmber, fontSize: 12))
                              : const Text("+ إضافة", style: TextStyle(color: Colors.white54, fontSize: 12)),
                          onTap: () async {
                            await ReelService.instance.addReelToCollection(reel.id, cName);
                            setModalState(() {});
                            if (mounted) setState(() {});
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text("تم الحفظ في مجموعة '$cName'"),
                                backgroundColor: WadiqColors.primaryAmber,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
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

  // --- 4. ADVANCED 3-SECTION SHARE SHEET ---
  void _shareReel(ReelModel reel) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: WadiqColors.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final shareUrl = "https://3343-rosy.vercel.app/reel/${reel.id}";
        final friends = PostService.instance.followedUsernames.toList();

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text("مشاركة مقطع الريلز", style: WadiqTypography.titleMedium.copyWith(color: Colors.white)),
                ),
                const SizedBox(height: 16),

                // SECTION 1: إرسال إلى أصدقاء داخل التطبيق
                Text("إرسال إلى أصدقاء داخل التطبيق 💬", style: WadiqTypography.caption.copyWith(color: WadiqColors.primaryAmber, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                if (friends.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: WadiqColors.elevatedSurface, borderRadius: BorderRadius.circular(10)),
                    child: const Center(
                      child: Text("تابِع أصدقاء داخل ودق ليظهروا هنا للإرسال السريع!", style: TextStyle(color: Colors.white54, fontSize: 12)),
                    ),
                  )
                else
                  SizedBox(
                    height: 90,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: friends.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (context, idx) {
                        final friend = friends[idx];
                        return Column(
                          children: [
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: WadiqColors.elevatedSurface,
                              child: Text(friend.isNotEmpty ? friend[0].toUpperCase() : '؟', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(height: 4),
                            Text("@$friend", style: const TextStyle(color: Colors.white70, fontSize: 10), overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 2),
                            InkWell(
                              onTap: () {
                                ChatService.instance.sendMessage(
                                  conversationId: "conv_${friend}_${AuthService.instance.currentUser.username}",
                                  content: "شاهد هذا الريلز الرائع على ودق:\n$shareUrl\n${reel.caption ?? ''}",
                                );
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text("تم إرسال المقطع إلى @$friend بنجاح!"),
                                    backgroundColor: WadiqColors.primaryAmber,
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(color: WadiqColors.primaryAmber, borderRadius: BorderRadius.circular(8)),
                                child: const Text("إرسال", style: TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),

                const Divider(color: WadiqColors.divider, height: 24),

                // SECTION 2: إعادة النشر والمشاركة الخارجية
                Text("إعادة نشر ومشاركة عبر التطبيقات 🔄", style: WadiqTypography.caption.copyWith(color: WadiqColors.primaryAmber, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                // Repost Button
                InkWell(
                  onTap: () async {
                    await ReelService.instance.toggleRepost(reel);
                    setState(() {});
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(reel.isReposted ? "تمت إعادة نشر الريلز على صفحتك الشخصية! 🔄" : "تم إلغاء إعادة النشر."),
                        backgroundColor: WadiqColors.primaryAmber,
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: reel.isReposted ? WadiqColors.primaryAmber.withValues(alpha: 0.2) : WadiqColors.elevatedSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: reel.isReposted ? WadiqColors.primaryAmber : Colors.transparent),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.repeat_rounded, color: reel.isReposted ? WadiqColors.primaryAmber : Colors.white),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            reel.isReposted ? "تمت إعادة النشر على صفحتك (اضغط للإلغاء)" : "إعادة نشر (يظهر لمتابعيك في صفحتك)",
                            style: TextStyle(color: reel.isReposted ? WadiqColors.primaryAmber : Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // External apps grid
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    _buildShareAppTile(Icons.telegram, "تيليجرام", const Color(0xFF229ED9), () => _copyAndToast(shareUrl, "تيليجرام")),
                    _buildShareAppTile(Icons.facebook, "فيسبوك", const Color(0xFF1877F2), () => _copyAndToast(shareUrl, "فيسبوك")),
                    _buildShareAppTile(Icons.chat_bubble_rounded, "ماسنجر", const Color(0xFF00B2FF), () => _copyAndToast(shareUrl, "ماسنجر")),
                    _buildShareAppTile(Icons.camera_alt_rounded, "انستغرام", const Color(0xFFE4405F), () => _copyAndToast(shareUrl, "انستغرام")),
                    _buildShareAppTile(Icons.phone_android_rounded, "واتساب", const Color(0xFF25D366), () => _copyAndToast(shareUrl, "واتساب")),
                    _buildShareAppTile(Icons.mail_rounded, "إيميل", Colors.orangeAccent, () => _copyAndToast(shareUrl, "الإيميل")),
                    _buildShareAppTile(Icons.sms_rounded, "SMS", Colors.tealAccent, () => _copyAndToast(shareUrl, "الرسائل القصيرة")),
                    _buildShareAppTile(Icons.link_rounded, "نسخ الرابط", WadiqColors.primaryAmber, () => _copyAndToast(shareUrl, "الحافظة")),
                  ],
                ),

                const Divider(color: WadiqColors.divider, height: 24),

                // SECTION 3: إبلاغ + غير مهتم + إضافة لقصة
                Text("إجراءات سريعة ⚙️", style: WadiqTypography.caption.copyWith(color: WadiqColors.primaryAmber, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.bookmark_add_rounded, color: WadiqColors.primaryAmber),
                  title: const Text("حفظ في المحفوظات", style: TextStyle(color: Colors.white, fontSize: 13)),
                  subtitle: const Text("احفظ المقطع للرجوع إليه في قسم المحفوظات", style: TextStyle(color: Colors.white38, fontSize: 11)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _saveReel(reel);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.auto_stories_rounded, color: WadiqColors.primaryAmber),
                  title: const Text("إضافة إلى قصة (Story)", style: TextStyle(color: Colors.white, fontSize: 13)),
                  onTap: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("تمت إضافة مقطع الريلز إلى قصتك بنجاح 🌟!"),
                        backgroundColor: WadiqColors.primaryAmber,
                      ),
                    );
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.visibility_off_rounded, color: Colors.white70),
                  title: const Text("غير مهتم بهذا المحتوى", style: TextStyle(color: Colors.white, fontSize: 13)),
                  subtitle: const Text("سنقلل من اقتراح مقاطع مشابهة", style: TextStyle(color: Colors.white38, fontSize: 11)),
                  onTap: () async {
                    await ReelService.instance.markNotInterested(reel.id);
                    Navigator.pop(ctx);
                    setState(() {
                      _reels.removeWhere((r) => r.id == reel.id);
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("تم إخفاء المقطع ولن نقترح مقاطع مشابهة."),
                        backgroundColor: WadiqColors.cardSurface,
                      ),
                    );
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.flag_rounded, color: Colors.redAccent),
                  title: const Text("إبلاغ عن المقطع", style: TextStyle(color: Colors.redAccent, fontSize: 13)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showReportDialog(reel);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildShareAppTile(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: WadiqColors.elevatedSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  void _copyAndToast(String text, String target) {
    Clipboard.setData(ClipboardData(text: text));
    Navigator.of(context, rootNavigator: true).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("تم نسخ رابط الريلز لمشاركته في $target!"),
        backgroundColor: WadiqColors.primaryAmber,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showReportDialog(ReelModel reel) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: WadiqColors.cardSurface,
        title: const Text("إبلاغ عن المقطع", style: TextStyle(color: Colors.white, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildReportOption(ctx, reel, "محتوى غير لائق أو مسيء"),
            _buildReportOption(ctx, reel, "انتهاك حقوق الملكية الفكرية"),
            _buildReportOption(ctx, reel, "عنف أو تشجيع على الكراهية"),
            _buildReportOption(ctx, reel, "معلومات مضللة أو احتيال"),
          ],
        ),
      ),
    );
  }

  Widget _buildReportOption(BuildContext ctx, ReelModel reel, String reason) {
    return ListTile(
      title: Text(reason, style: const TextStyle(color: Colors.white70, fontSize: 13)),
      onTap: () async {
        await ReelService.instance.reportReel(reel.id, reason);
        Navigator.pop(ctx);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("شكراً لك. تم استلام البلاغ وسيتم تدقيقه من الإدارة."),
              backgroundColor: WadiqColors.primaryAmber,
            ),
          );
        }
      },
    );
  }

  // --- 6. LANDSCAPE FULLSCREEN TOGGLE ---
  void _toggleLandscapeFullscreen() {
    setState(() {
      _isLandscapeFullscreen = !_isLandscapeFullscreen;
      if (_isLandscapeFullscreen) {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      } else {
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      }
    });
  }

  // --- 7. LONG PRESS MENU (PLAYBACK SPEED) ---
  void _showLongPressMenu(ReelModel reel) {
    showModalBottomSheet(
      context: context,
      backgroundColor: WadiqColors.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSpeedState) {
            final speeds = [0.5, 1.0, 1.5, 2.0];

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("خيارات تشغيل المقطع", style: WadiqTypography.titleMedium.copyWith(color: Colors.white)),
                      const Icon(Icons.speed_rounded, color: WadiqColors.primaryAmber),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text("سرعة التشغيل:", style: WadiqTypography.caption.copyWith(color: Colors.white70)),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: speeds.map((s) {
                      final isSelected = (reel.playbackSpeed == s);
                      return GestureDetector(
                        onTap: () {
                          setSpeedState(() => reel.playbackSpeed = s);
                          _activeController?.setPlaybackSpeed(s);
                          setState(() {});
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text("تم ضبط سرعة الفيديو على ${s}x"),
                              backgroundColor: WadiqColors.primaryAmber,
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected ? WadiqColors.primaryAmber : WadiqColors.elevatedSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isSelected ? WadiqColors.primaryAmber : Colors.white24),
                          ),
                          child: Text(
                            "${s}x",
                            style: TextStyle(
                              color: isSelected ? Colors.black : Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  const Divider(color: WadiqColors.divider),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome, color: WadiqColors.primaryAmber, size: 18),
                      const SizedBox(width: 8),
                      Text("مزايا أخرى قريباً (تنزيل صوت المقطع، الترجمة الذكية)", style: WadiqTypography.caption.copyWith(color: Colors.white54)),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- 9. ADVANCED COMMENTS SYSTEM ---
  void _showCommentsSheet(BuildContext context, ReelModel reel) {
    final commentController = TextEditingController();
    String? replyingToCommentId;
    String? replyingToAuthor;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: WadiqColors.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return FutureBuilder<List<Map<String, dynamic>>>(
              future: ReelService.instance.fetchComments(reel.id),
              builder: (context, snapshot) {
                final comments = snapshot.data ?? reel.comments;

                return Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.of(ctx).viewInsets.bottom,
                    left: 16,
                    right: 16,
                    top: 16,
                  ),
                  child: SizedBox(
                    height: MediaQuery.of(context).size.height * 0.65,
                    child: Column(
                      children: [
                        // Drag handle
                        Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "التعليقات (${comments.length})",
                              style: WadiqTypography.titleMedium.copyWith(color: Colors.white),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                              onPressed: () => Navigator.pop(ctx),
                            ),
                          ],
                        ),
                        const Divider(color: WadiqColors.divider, height: 16),

                        // Comments List
                        Expanded(
                          child: comments.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.chat_bubble_outline_rounded, size: 40, color: Colors.white24),
                                      const SizedBox(height: 8),
                                      Text(
                                        "لا توجد تعليقات بعد. كن أول من يترك بصمته!",
                                        style: WadiqTypography.caption.copyWith(color: Colors.white54),
                                      ),
                                    ],
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: comments.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                                  itemBuilder: (context, idx) {
                                    final c = comments[idx];
                                    return _buildCommentTile(
                                      comment: c,
                                      reel: reel,
                                      onReplyTap: () {
                                        setSheetState(() {
                                          replyingToCommentId = c['id']?.toString();
                                          replyingToAuthor = c['user'] ?? c['username'] ?? 'مستخدم';
                                        });
                                      },
                                      onLongPress: () {
                                        _showCommentOptions(c);
                                      },
                                      onReactionChanged: () {
                                        setSheetState(() {});
                                      },
                                    );
                                  },
                                ),
                        ),

                        // Active Reply Banner if replying
                        if (replyingToAuthor != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            margin: const EdgeInsets.only(bottom: 6),
                            decoration: BoxDecoration(
                              color: WadiqColors.primaryAmber.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.reply_rounded, size: 16, color: WadiqColors.primaryAmber),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    "الرد على $replyingToAuthor...",
                                    style: const TextStyle(color: WadiqColors.primaryAmber, fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    setSheetState(() {
                                      replyingToCommentId = null;
                                      replyingToAuthor = null;
                                    });
                                  },
                                  child: const Icon(Icons.close_rounded, size: 16, color: Colors.white70),
                                ),
                              ],
                            ),
                          ),

                        const Divider(color: WadiqColors.divider, height: 1),

                        // Input field
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              WadiqAvatar(
                                avatarUrl: AuthService.instance.currentUser.avatarUrl,
                                fallbackInitial: AuthService.instance.currentUser.fullName,
                                radius: 16,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: commentController,
                                  style: const TextStyle(color: Colors.white, fontSize: 13),
                                  decoration: InputDecoration(
                                    hintText: replyingToAuthor != null ? "اكتب ردك على $replyingToAuthor..." : "أضف تعليقاً باسمك...",
                                    hintStyle: WadiqTypography.caption,
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.send_rounded, color: WadiqColors.primaryAmber),
                                onPressed: () async {
                                  final text = commentController.text.trim();
                                  if (text.isEmpty) return;

                                  await ReelService.instance.addComment(
                                    reel,
                                    text,
                                    replyToId: replyingToCommentId,
                                    replyToUser: replyingToAuthor,
                                  );

                                  commentController.clear();
                                  setSheetState(() {
                                    replyingToCommentId = null;
                                    replyingToAuthor = null;
                                  });
                                  setState(() {});
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildCommentTile({
    required Map<String, dynamic> comment,
    required ReelModel reel,
    required VoidCallback onReplyTap,
    required VoidCallback onLongPress,
    required VoidCallback onReactionChanged,
  }) {
    final authorFullName = comment['user'] ?? 'طالب ودق';
    final authorUsername = comment['username'] ?? '';
    final commentText = comment['comment'] ?? '';
    final timeStr = comment['time'] ?? 'الآن';
    final likesCount = (comment['likesCount'] as int?) ?? 0;
    final dislikesCount = (comment['dislikesCount'] as int?) ?? 0;
    final isLiked = comment['isLiked'] == true;
    final isDisliked = comment['isDisliked'] == true;
    final replies = (comment['replies'] as List<dynamic>?) ?? [];

    return GestureDetector(
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WadiqAvatar(
                avatarUrl: comment['avatarUrl']?.toString() ?? comment['avatar']?.toString() ?? comment['author_avatar']?.toString(),
                fallbackInitial: authorFullName,
                radius: 16,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // FULL NAME displayed prominently!
                    Row(
                      children: [
                        Text(
                          authorFullName,
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        if (authorUsername.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text(
                            "@$authorUsername",
                            style: const TextStyle(color: Colors.white38, fontSize: 10),
                          ),
                        ],
                        const Spacer(),
                        Text(timeStr, style: const TextStyle(color: Colors.white38, fontSize: 10)),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      commentText,
                      style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.3),
                    ),
                    const SizedBox(height: 6),

                    // Actions: Like, Dislike, Reply
                    Row(
                      children: [
                        // Like
                        GestureDetector(
                          onTap: () {
                            ReelService.instance.toggleCommentReaction(comment, isDislike: false);
                            onReactionChanged();
                          },
                          child: Row(
                            children: [
                              Icon(
                                isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                size: 14,
                                color: isLiked ? _wadiqGreen : Colors.white60,
                              ),
                              const SizedBox(width: 4),
                              Text("$likesCount", style: TextStyle(color: isLiked ? _wadiqGreen : Colors.white60, fontSize: 11)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),

                        // Dislike
                        GestureDetector(
                          onTap: () {
                            ReelService.instance.toggleCommentReaction(comment, isDislike: true);
                            onReactionChanged();
                          },
                          child: Row(
                            children: [
                              Icon(
                                isDisliked ? Icons.thumb_down_rounded : Icons.thumb_down_outlined,
                                size: 14,
                                color: isDisliked ? Colors.orangeAccent : Colors.white60,
                              ),
                              const SizedBox(width: 4),
                              Text("$dislikesCount", style: TextStyle(color: isDisliked ? Colors.orangeAccent : Colors.white60, fontSize: 11)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),

                        // Reply
                        GestureDetector(
                          onTap: onReplyTap,
                          child: const Text("رد", style: TextStyle(color: WadiqColors.primaryAmber, fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),

                    // Nested Replies
                    if (replies.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Column(
                          children: replies.map((r) {
                            final rMap = r as Map<String, dynamic>;
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  WadiqAvatar(
                                    avatarUrl: rMap['avatarUrl']?.toString() ?? rMap['avatar']?.toString() ?? rMap['author_avatar']?.toString(),
                                    fallbackInitial: rMap['user']?.toString() ?? 'م',
                                    radius: 12,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          rMap['user'] ?? 'مستخدم',
                                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                        ),
                                        Text(
                                          rMap['comment'] ?? '',
                                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showCommentOptions(Map<String, dynamic> comment) {
    showModalBottomSheet(
      context: context,
      backgroundColor: WadiqColors.cardSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy_rounded, color: Colors.white),
              title: const Text("نسخ نص التعليق", style: TextStyle(color: Colors.white)),
              onTap: () {
                Clipboard.setData(ClipboardData(text: comment['comment'] ?? ''));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("تم نسخ التعليق للحافظة"), backgroundColor: WadiqColors.primaryAmber),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_rounded, color: WadiqColors.primaryAmber),
              title: const Text("مشاركة التعليق", style: TextStyle(color: Colors.white)),
              onTap: () {
                Clipboard.setData(ClipboardData(text: "${comment['user']}: ${comment['comment']}"));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("تم نسخ التعليق للمشاركة"), backgroundColor: WadiqColors.primaryAmber),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.flag_rounded, color: Colors.redAccent),
              title: const Text("إبلاغ عن هذا التعليق", style: TextStyle(color: Colors.redAccent)),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("تم استلام البلاغ عن التعليق، شكراً لك."), backgroundColor: WadiqColors.primaryAmber),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openSoundDetails(ReelModel reel) {
    showModalBottomSheet(
      context: context,
      backgroundColor: WadiqColors.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final currentlySaved = ReelService.instance.isSoundSaved(reel.soundTitle);

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: WadiqColors.amberGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(reel.soundTitle, style: WadiqTypography.titleMedium.copyWith(color: Colors.white)),
                          const SizedBox(height: 2),
                          Text(reel.creatorName, style: WadiqTypography.caption.copyWith(color: Colors.white70)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: currentlySaved ? WadiqColors.primaryAmber : Colors.white,
                          side: BorderSide(color: currentlySaved ? WadiqColors.primaryAmber : Colors.white30),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: Icon(currentlySaved ? Icons.bookmark_added_rounded : Icons.bookmark_add_outlined),
                        label: Text(currentlySaved ? "الصوت محفوظ ✓" : "حفظ الصوت"),
                        onPressed: () {
                          ReelService.instance.toggleSaveSound(reel.soundTitle);
                          setSheetState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(currentlySaved ? "تمت إزالة الصوت من المحفوظات." : "تم حفظ الصوت في مكتبتك الموسيقية! 🎵"),
                              backgroundColor: WadiqColors.primaryAmber,
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: WadiqColors.primaryAmber,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.video_call_rounded),
                        label: const Text("استخدام هذا الصوت", style: TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const TikTokCameraScreen(isStoryMode: false),
                            ),
                          );
                        },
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

  void _openCreatorProfile(ReelModel reel) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UserProfileScreen(
          name: reel.creatorName,
          role: 'طالب',
          avatarChar: reel.creatorName.isNotEmpty ? reel.creatorName[0] : 'و',
          handle: '@${reel.creatorUsername}',
          avatarUrl: reel.creatorAvatarUrl,
        ),
      ),
    );
  }

  String _formatCount(int count) {
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}m';
    }
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}k';
    }
    return count.toString();
  }

  Future<void> _submitInlineComment(ReelModel reel) async {
    final text = _inlineCommentController.text.trim();
    if (text.isEmpty) {
      _showCommentsSheet(context, reel);
      return;
    }
    _inlineCommentController.clear();
    FocusScope.of(context).unfocus();
    await ReelService.instance.addComment(reel, text);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("تم نشر تعليقك بنجاح"),
        backgroundColor: _wadiqGreen,
        duration: Duration(milliseconds: 1200),
      ),
    );
  }

  Widget _buildGlassCircleButton({
    required IconData icon,
    required VoidCallback onTap,
    double size = 40,
    double iconSize = 20,
    Color iconColor = Colors.white,
    Color? fillColor,
    Color? borderColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: fillColor ?? Colors.white.withValues(alpha: 0.14),
          shape: BoxShape.circle,
          border: Border.all(
            color: borderColor ?? Colors.white.withValues(alpha: 0.25),
            width: 1.0,
          ),
        ),
        child: Icon(icon, color: iconColor, size: iconSize),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF0A2033),
                Color(0xFF0F4558),
                Color(0xFF136874),
              ],
            ),
          ),
          child: const Center(
            child: CircularProgressIndicator(color: _wadiqGreen),
          ),
        ),
      );
    }

    final displayed = _displayedReels;
    final topPad = MediaQuery.of(context).padding.top;
    final canPop = Navigator.canPop(context);

    return Scaffold(
      backgroundColor: const Color(0xFF0A2033),
      body: Stack(
        children: [
          // 1. REELS PAGE VIEW OR EMPTY STATE
          if (displayed.isEmpty)
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF0A2033),
                    Color(0xFF0F4558),
                    Color(0xFF136874),
                  ],
                ),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.video_library_outlined, size: 64, color: Colors.white54),
                      const SizedBox(height: 16),
                      Text(
                        _selectedFilterIndex == 1
                            ? "لم تنشر الحسابات التي تتابعها أي ريلز بعد 🎬"
                            : (_searchQuery.isNotEmpty
                                ? "لا توجد نتائج بحث مطابقة لـ '$_searchQuery'"
                                : "لا توجد مقاطع ريلز معروضة حالياً."),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70, fontSize: 15),
                      ),
                      const SizedBox(height: 20),
                      if (_selectedFilterIndex == 1)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _wadiqGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                          icon: const Icon(Icons.explore_rounded),
                          label: const Text("العودة إلى الريلز العامة", style: TextStyle(fontWeight: FontWeight.bold)),
                          onPressed: () {
                            setState(() {
                              _selectedFilterIndex = 0;
                              _searchQuery = '';
                            });
                          },
                        )
                      else
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _wadiqGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                          icon: const Icon(Icons.video_call_rounded),
                          label: const Text("أنشئ أول ريلز", style: TextStyle(fontWeight: FontWeight.bold)),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const TikTokCameraScreen(isStoryMode: false)),
                            ).then((_) => _loadReels());
                          },
                        ),
                    ],
                  ),
                ),
              ),
            )
          else
            PageView.builder(
              controller: _pageController,
              scrollDirection: Axis.vertical,
              itemCount: displayed.length,
              onPageChanged: (idx) {
                setState(() {
                  _currentIndex = idx;
                  _isPlaying = true;
                  _videoPosition = Duration.zero;
                });
                ReelService.instance.incrementViews(displayed[idx]);
                _preloadUpcomingVideos(idx, displayed);
              },
              itemBuilder: (context, index) {
                final reel = displayed[index];
                return _buildReelItem(reel, index);
              },
            ),

          // 2. TOP TRANSPARENT GLASS BAR (Hidden when embedded under Home header)
          if (!widget.embeddedInHome)
            Positioned(
              top: topPad + 10,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildGlassCircleButton(
                    icon: Icons.chevron_left_rounded,
                    iconSize: 22,
                    size: 36,
                    fillColor: Colors.black.withValues(alpha: 0.20),
                    borderColor: Colors.white.withValues(alpha: 0.25),
                    onTap: () {
                      if (widget.onBackPressed != null) {
                        widget.onBackPressed!();
                      } else if (canPop) {
                        Navigator.pop(context);
                      }
                    },
                  ),
                  _buildGlassCircleButton(
                    icon: Icons.camera_alt_outlined,
                    iconSize: 18,
                    size: 36,
                    fillColor: Colors.black.withValues(alpha: 0.20),
                    borderColor: Colors.white.withValues(alpha: 0.25),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const TikTokCameraScreen(isStoryMode: false)),
                      ).then((_) => _loadReels());
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterPill(String title, int index) {
    final isSelected = _selectedFilterIndex == index;
    return InkWell(
      onTap: () {
        setState(() {
          _selectedFilterIndex = index;
        });
      },
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white.withValues(alpha: 0.24) : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          title,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.78),
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildReelItem(ReelModel reel, int index) {
    final isCurrent = index == _currentIndex;
    final isCaptionExpanded = _expandedCaptions.contains(reel.id);

    final totalMs = _videoDuration.inMilliseconds;
    final currentMs = _videoPosition.inMilliseconds;
    final progressVal = (totalMs > 0 && isCurrent) ? (currentMs / totalMs).clamp(0.0, 1.0) : 0.0;

    final isWide = _activeController != null && isCurrent && _activeController!.value.aspectRatio > 1.2;
    final topPad = MediaQuery.of(context).padding.top;

    return GestureDetector(
      onTap: _togglePlayPause,
      onDoubleTapDown: (details) => _handleDoubleTapLike(reel, details.localPosition),
      onDoubleTap: () {},
      onLongPress: () => _showLongPressMenu(reel),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Real Video Player with Preloading + Screen Capture Protection
          ProtectedMediaGuard(
            onCaptureDetected: () {
              if (_isPlaying) {
                _activeController?.pause();
              }
            },
            child: ReelVideoPlayerWidget(
              videoUrl: reel.videoUrl,
              preloadedController: _preloadedControllers[reel.id],
              isPlaying: _isPlaying && isCurrent && widget.isActive,
              isActive: widget.isActive && isCurrent,
              playbackSpeed: reel.playbackSpeed,
              isLandscape: _isLandscapeFullscreen,
              onControllerReady: isCurrent ? _onControllerReady : null,
            ),
          ),

          // Double Tap Pop Heart Animation (Wadiq Green!)
          if (_showHeartAnimation && isCurrent)
            Positioned(
              left: _heartPosition.dx - 40,
              top: _heartPosition.dy - 40,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 600),
                curve: Curves.elasticOut,
                builder: (context, scale, child) {
                  return Transform.scale(
                    scale: scale,
                    child: const Icon(
                      Icons.favorite_rounded,
                      color: _wadiqGreen,
                      size: 80,
                      shadows: [
                        BoxShadow(color: Colors.black45, blurRadius: 16, spreadRadius: 4),
                      ],
                    ),
                  );
                },
              ),
            ),

          // Subtle Soft Bottom Gradient Overlay (transparent neutral, not green)
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.25, 0.72, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.22),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.28),
                      Colors.black.withValues(alpha: 0.65),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Compact Landscape Fullscreen Pill tucked neatly at top-left below back button
          if (isWide)
            Positioned(
              top: topPad + 54,
              left: 14,
              child: GestureDetector(
                onTap: _toggleLandscapeFullscreen,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 0.8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.fullscreen_rounded, size: 15, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        _isLandscapeFullscreen ? "الوضع العمودي" : "عرض كامل",
                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Centered Ultra-Transparent, Slightly Larger Right-Edge Glass Action Dock
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: Center(
              child: ClipRRect(
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(30)),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 10),
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.horizontal(left: Radius.circular(30)),
                      color: Colors.white.withValues(alpha: 0.02),
                      border: Border(
                        top: BorderSide(color: Colors.white.withValues(alpha: 0.20), width: 0.6),
                        left: BorderSide(color: Colors.white.withValues(alpha: 0.20), width: 0.6),
                        bottom: BorderSide(color: Colors.white.withValues(alpha: 0.20), width: 0.6),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildGlassReelAction(
                          icon: reel.isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          color: reel.isLiked ? _wadiqGreen : Colors.white.withValues(alpha: 0.96),
                          count: _formatCount(reel.likesCount),
                          isActive: reel.isLiked,
                          onTap: () => setState(() => ReelService.instance.toggleLike(reel)),
                        ),
                        const SizedBox(height: 10),
                        _buildGlassReelAction(
                          icon: reel.isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                          color: reel.isSaved ? _wadiqGreen : Colors.white.withValues(alpha: 0.96),
                          count: _formatCount(reel.savesCount > 0 ? reel.savesCount : (reel.isSaved ? 1 : 0)),
                          isActive: reel.isSaved,
                          onTap: () => _saveReel(reel),
                        ),
                        const SizedBox(height: 10),
                        _buildGlassReelAction(
                          customPainter: _ReelExactChatBubblePainter(
                            color: Colors.white.withValues(alpha: 0.96),
                          ),
                          color: Colors.white.withValues(alpha: 0.96),
                          count: _formatCount(reel.commentsCount),
                          onTap: () => _showCommentsSheet(context, reel),
                        ),
                        const SizedBox(height: 10),
                        _buildGlassReelAction(
                          icon: Icons.repeat_rounded,
                          color: reel.isReposted ? _wadiqGreen : Colors.white.withValues(alpha: 0.96),
                          count: _formatCount(reel.repostsCount),
                          isActive: reel.isReposted,
                          onTap: () async {
                            await ReelService.instance.toggleRepost(reel);
                            if (!mounted) return;
                            setState(() {});
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  reel.isReposted ? 'تمت إعادة نشر الريلز ✓' : 'تم إلغاء إعادة النشر',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                                backgroundColor: const Color(0xFF0D2321),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        _buildGlassReelAction(
                          customPainter: _ReelExactForwardSharePainter(
                            color: Colors.white.withValues(alpha: 0.96),
                          ),
                          color: Colors.white.withValues(alpha: 0.96),
                          onTap: () => _shareReel(reel),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Compact Bottom-Left Creator Info, Caption & Audio Pill
          Positioned(
            left: 14,
            right: 68,
            bottom: 58,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Creator Account Row (Avatar + @username + verified + Transparent Follow pill)
                GestureDetector(
                  onTap: () => _openCreatorProfile(reel),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: 0.4), width: 1.2),
                          color: Colors.black.withValues(alpha: 0.25),
                        ),
                        child: ClipOval(
                          child: (reel.creatorAvatarUrl != null && reel.creatorAvatarUrl!.isNotEmpty)
                              ? Image.network(
                                  WadiqApiService.instance.getMediaUrl(reel.creatorAvatarUrl!),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Center(
                                    child: Text(
                                      reel.creatorName.isNotEmpty ? reel.creatorName[0] : 'و',
                                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 14),
                                    ),
                                  ),
                                )
                              : Center(
                                  child: Text(
                                    reel.creatorName.isNotEmpty ? reel.creatorName[0] : 'و',
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 14),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    "@${reel.creatorUsername}",
                                    textDirection: TextDirection.ltr,
                                    style: WadiqTypography.titleMedium.copyWith(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (reel.isVerified) ...[
                                  const SizedBox(width: 4),
                                  const Icon(Icons.verified, size: 13, color: Color(0xFF4FB6FF)),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  PostService.instance.toggleFollowUser(reel.creatorUsername);
                                  reel.isFollowing = PostService.instance.isUserFollowed(reel.creatorUsername);
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: reel.isFollowing ? 0.24 : 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.28),
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  reel.isFollowing ? "متابع ✓" : "+ متابعة",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),

                // Expandable Caption
                if (reel.caption != null && reel.caption!.isNotEmpty) ...[
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        if (isCaptionExpanded) {
                          _expandedCaptions.remove(reel.id);
                        } else {
                          _expandedCaptions.add(reel.id);
                        }
                      });
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reel.caption!,
                          style: WadiqTypography.bodyLarge.copyWith(
                            color: Colors.white.withValues(alpha: 0.94),
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                          maxLines: isCaptionExpanded ? 10 : 2,
                          overflow: isCaptionExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
                        ),
                        if (reel.caption!.length > 60)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              isCaptionExpanded ? "عرض أقل ▲" : "... عرض المزيد ▼",
                              style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                ],

                // Transparent Glass Sound Pill + Rotating Mini Disc
                GestureDetector(
                  onTap: () => _openSoundDetails(reel),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 0.8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RotationTransition(
                          turns: _discAnimationController,
                          child: const Icon(Icons.music_note_rounded, size: 13, color: Colors.white),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            reel.soundTitle,
                            style: WadiqTypography.caption.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Compact Bottom Transparent Inline Comment Input Bar + Send Button
          Positioned(
            bottom: 10,
            left: 12,
            right: 12,
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 0.9),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => _showCommentsSheet(context, reel),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              color: Colors.white,
                              size: 13.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _inlineCommentController,
                            style: const TextStyle(color: Colors.white, fontSize: 12.5),
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _submitInlineComment(reel),
                            decoration: InputDecoration(
                              hintText: "أضف تعليقاً...",
                              hintStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.72),
                                fontSize: 12,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _submitInlineComment(reel),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 0.9),
                    ),
                    child: const Icon(Icons.send_rounded, color: Colors.white, size: 17),
                  ),
                ),
              ],
            ),
          ),

          // Thin Video Progress Scrubber at the very bottom
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (_) => setState(() => _isScrubbing = true),
              onHorizontalDragUpdate: (details) {
                if (_activeController == null || totalMs == 0) return;
                final width = MediaQuery.of(context).size.width;
                final pos = (details.globalPosition.dx / width).clamp(0.0, 1.0);
                final newMs = (pos * totalMs).toInt();
                _activeController!.seekTo(Duration(milliseconds: newMs));
                setState(() => _videoPosition = Duration(milliseconds: newMs));
              },
              onHorizontalDragEnd: (_) => setState(() => _isScrubbing = false),
              child: Container(
                height: 6,
                alignment: Alignment.bottomCenter,
                child: LinearProgressIndicator(
                  value: progressVal,
                  backgroundColor: Colors.white24,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white.withValues(alpha: 0.78)),
                  minHeight: _isScrubbing ? 3.5 : 2.0,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionItem({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.24),
                width: 0.85,
              ),
            ),
            child: Icon(icon, color: color, size: 17),
          ),
          if (label.isNotEmpty) ...[
            const SizedBox(height: 2.5),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.92),
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGlassReelAction({
    IconData? icon,
    CustomPainter? customPainter,
    required Color color,
    required VoidCallback onTap,
    String? count,
    bool isActive = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive
                  ? _wadiqGreen.withValues(alpha: 0.14)
                  : Colors.white.withValues(alpha: 0.03),
              border: Border.all(
                color: isActive
                    ? _wadiqGreen.withValues(alpha: 0.40)
                    : Colors.white.withValues(alpha: 0.24),
                width: 0.65,
              ),
            ),
            child: Center(
              child: customPainter != null
                  ? CustomPaint(size: const Size(20, 20), painter: customPainter)
                  : Icon(icon, color: color, size: 20),
            ),
          ),
          if (count != null) ...[
            const SizedBox(height: 2.5),
            Text(
              count,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReelExactChatBubblePainter extends CustomPainter {
  final Color color;
  _ReelExactChatBubblePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(w * 0.50, h * 0.14)
      ..cubicTo(w * 0.77, h * 0.14, w * 0.89, h * 0.28, w * 0.89, h * 0.49)
      ..cubicTo(w * 0.89, h * 0.70, w * 0.77, h * 0.83, w * 0.50, h * 0.83)
      ..lineTo(w * 0.34, h * 0.83)
      ..lineTo(w * 0.15, h * 0.90)
      ..lineTo(w * 0.21, h * 0.73)
      ..cubicTo(w * 0.13, h * 0.67, w * 0.11, h * 0.58, w * 0.11, h * 0.49)
      ..cubicTo(w * 0.11, h * 0.28, w * 0.23, h * 0.14, w * 0.50, h * 0.14)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ReelExactChatBubblePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ReelExactForwardSharePainter extends CustomPainter {
  final Color color;
  _ReelExactForwardSharePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final arrow = Path()
      ..moveTo(w * 0.14, h * 0.78)
      ..quadraticBezierTo(w * 0.24, h * 0.44, w * 0.58, h * 0.44)
      ..lineTo(w * 0.58, h * 0.24)
      ..lineTo(w * 0.88, h * 0.50)
      ..lineTo(w * 0.58, h * 0.76)
      ..lineTo(w * 0.58, h * 0.57)
      ..quadraticBezierTo(w * 0.32, h * 0.57, w * 0.14, h * 0.78)
      ..close();

    canvas.drawPath(arrow, paint);
  }

  @override
  bool shouldRepaint(covariant _ReelExactForwardSharePainter oldDelegate) =>
      oldDelegate.color != color;
}
