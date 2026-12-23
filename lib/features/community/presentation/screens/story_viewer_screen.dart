import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/chat_service.dart';
import '../../../../core/services/post_service.dart';
import '../../../../core/services/story_service.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import '../../../creation/presentation/widgets/friends_picker_sheet.dart';
import '../../../moderation/presentation/widgets/moderation_report_dialog.dart';
import '../../../profile/presentation/screens/user_profile_screen.dart';
import '../widgets/story_activity_sheet.dart';
import 'story_settings_screen.dart';

class StoryViewerScreen extends StatefulWidget {
  final List<UserStoryGroup> groups;
  final int initialGroupIndex;
  final int initialStoryIndex;

  const StoryViewerScreen({
    super.key,
    required this.groups,
    this.initialGroupIndex = 0,
    this.initialStoryIndex = 0,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen>
    with SingleTickerProviderStateMixin {
  static const Color _bgGreen = Color(0xFF0C1D1D);
  static const Color _cardGreen = Color(0xFF0D2321);
  static const Color _accentGreen = Color(0xFF109F6B);

  late int _groupIdx;
  late int _storyIdx;
  late AnimationController _progressCtrl;
  final TextEditingController _replyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _groupIdx = widget.initialGroupIndex.clamp(0, widget.groups.length - 1);
    final stories = widget.groups[_groupIdx].stories;
    _storyIdx = widget.initialStoryIndex.clamp(0, stories.isEmpty ? 0 : stories.length - 1);

    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _advanceStory(auto: true);
        }
      });

    _recordCurrentView();
    _progressCtrl.forward(from: 0.0);
  }

  @override
  void dispose() {
    _progressCtrl.dispose();
    _replyCtrl.dispose();
    super.dispose();
  }

  UserStoryGroup get _currentGroup => widget.groups[_groupIdx];
  StoryModel get _currentStory => _currentGroup.stories[_storyIdx];

  bool get _isOwner {
    final me = AuthService.instance.currentUser.username.replaceAll('@', '').trim().toLowerCase();
    return _currentStory.authorUsername.toLowerCase() == me;
  }

  void _recordCurrentView() {
    final s = _currentStory;
    final isFollowing = PostService.instance.isUserFollowed(s.authorUsername);
    StoryService.instance.recordView(s, isFollower: isFollowing);
  }

  void _advanceStory({bool auto = false}) {
    final s = _currentStory;
    if (_storyIdx < _currentGroup.stories.length - 1) {
      if (!auto) StoryService.instance.recordNavigation(s, 'forward');
      setState(() => _storyIdx++);
      _recordCurrentView();
      _progressCtrl.forward(from: 0.0);
    } else if (_groupIdx < widget.groups.length - 1) {
      StoryService.instance.recordNavigation(s, 'next_user');
      setState(() {
        _groupIdx++;
        _storyIdx = 0;
      });
      _recordCurrentView();
      _progressCtrl.forward(from: 0.0);
    } else {
      StoryService.instance.recordNavigation(s, 'exit');
      if (mounted) Navigator.pop(context);
    }
  }

  void _goBackStory() {
    final s = _currentStory;
    StoryService.instance.recordNavigation(s, 'back');
    if (_storyIdx > 0) {
      setState(() => _storyIdx--);
      _recordCurrentView();
      _progressCtrl.forward(from: 0.0);
    } else if (_groupIdx > 0) {
      setState(() {
        _groupIdx--;
        _storyIdx = widget.groups[_groupIdx].stories.length - 1;
      });
      _recordCurrentView();
      _progressCtrl.forward(from: 0.0);
    } else {
      _progressCtrl.forward(from: 0.0);
    }
  }

  void _pauseTimer() => _progressCtrl.stop();
  void _resumeTimer() {
    if (mounted) _progressCtrl.forward();
  }

  void _openActivity() async {
    _pauseTimer();
    await StoryActivitySheet.show(
      context,
      ownerStories: _currentGroup.stories,
      initialIndex: _storyIdx,
      onDeleteStory: (story) async {
        await StoryService.instance.deleteStory(story.id);
        if (mounted) {
          setState(() {
            _currentGroup.stories.removeWhere((e) => e.id == story.id);
          });
          if (_currentGroup.stories.isEmpty) {
            Navigator.pop(context);
          } else {
            _storyIdx = _storyIdx.clamp(0, _currentGroup.stories.length - 1);
          }
        }
      },
    );
    _resumeTimer();
  }

  void _openSendToFriends() {
    _pauseTimer();
    final story = _currentStory;
    FriendsPickerSheet.show(
      context,
      title: 'إرسال القصة إلى أصدقائك',
      subtitle: 'اختر الأصدقاء لإرسال القصة لهم داخل ودق',
      initialSelected: const {},
      onConfirmed: (selected) async {
        for (final friend in selected) {
          await ChatService.instance.sendMessage(
            conversationId: 'dm_$friend',
            recipientUsername: friend,
            content: 'شارك معك قصة @${story.authorUsername}${story.text.isNotEmpty ? ': ${story.text}' : ''}',
            mediaUrl: story.mediaUrl,
            mediaType: story.mediaUrl != null ? 'image' : null,
          );
        }
        await StoryService.instance.recordShare(story);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تم إرسال القصة إلى ${selected.length} صديق ✓'),
              backgroundColor: _accentGreen,
            ),
          );
        }
        _resumeTimer();
      },
    );
  }

  void _openMentionFriends() {
    _pauseTimer();
    final story = _currentStory;
    FriendsPickerSheet.show(
      context,
      title: 'ذكر أصدقاء في القصة (@)',
      subtitle: 'اختر الأشخاص لإضافتهم كـ @mention في القصة',
      initialSelected: story.mentions.toSet(),
      onConfirmed: (selected) async {
        await StoryService.instance.updateMentions(story, selected);
        if (mounted) {
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تم تحديث الإشارات (@) وإشعار المذكورين ✓'),
              backgroundColor: _accentGreen,
            ),
          );
        }
        _resumeTimer();
      },
    );
  }

  void _openMoreMenu() async {
    _pauseTimer();
    final story = _currentStory;
    final isSaved = StoryService.instance.isStorySaved(story.id);

    await showModalBottomSheet(
      context: context,
      backgroundColor: _cardGreen,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                // 1. Share externally
                ListTile(
                  leading: const Icon(Icons.share_rounded, color: _accentGreen),
                  title: const Text('مشاركة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  subtitle: const Text('مشاركة رابط القصة خارج التطبيق', style: TextStyle(color: Colors.white54, fontSize: 12)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final shareUrl = 'https://3343-rosy.vercel.app/story/${story.id}';
                    final text = 'شاهد قصة @${story.authorUsername} على ودق\n$shareUrl';
                    await Clipboard.setData(ClipboardData(text: text));
                    await StoryService.instance.recordShare(story);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تم نسخ رابط القصة للمشاركة خارج التطبيق ✓'),
                          backgroundColor: _accentGreen,
                        ),
                      );
                    }
                  },
                ),
                // 2. Delete
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444)),
                  title: const Text('حذف', style: TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.w600)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await StoryService.instance.deleteStory(story.id);
                    if (mounted) {
                      _currentGroup.stories.removeWhere((e) => e.id == story.id);
                      if (_currentGroup.stories.isEmpty) {
                        Navigator.pop(context);
                      } else {
                        setState(() {
                          _storyIdx = _storyIdx.clamp(0, _currentGroup.stories.length - 1);
                        });
                      }
                    }
                  },
                ),
                // 3. Toggle comments
                ListTile(
                  leading: Icon(
                    story.commentsEnabled ? Icons.comments_disabled_outlined : Icons.chat_bubble_outline_rounded,
                    color: Colors.white70,
                  ),
                  title: Text(
                    story.commentsEnabled ? 'إيقاف تعليقات القصة' : 'تفعيل تعليقات القصة',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await StoryService.instance.toggleCommentsEnabled(story);
                    if (mounted) {
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            story.commentsEnabled ? 'تم تفعيل تعليقات القصة ✓' : 'تم إيقاف تعليقات القصة',
                          ),
                          backgroundColor: _accentGreen,
                        ),
                      );
                    }
                  },
                ),
                // 4. Go to Story Settings
                ListTile(
                  leading: const Icon(Icons.settings_outlined, color: _accentGreen),
                  title: const Text('انتقال إلى إعدادات القصص', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const StorySettingsScreen()),
                    );
                  },
                ),
                // 5. Save Story
                ListTile(
                  leading: Icon(
                    isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    color: _accentGreen,
                  ),
                  title: Text(
                    isSaved ? 'إزالة من المحفوظات' : 'حفظ القصة',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await StoryService.instance.toggleSaveStory(story);
                    if (mounted) {
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            StoryService.instance.isStorySaved(story.id)
                                ? 'تم حفظ القصة في المحفوظات ✓'
                                : 'تمت إزالة القصة من المحفوظات',
                          ),
                          backgroundColor: _accentGreen,
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    _resumeTimer();
  }

  @override
  Widget build(BuildContext context) {
    final s = _currentStory;
    final hasImg = s.mediaUrl != null && s.mediaUrl!.isNotEmpty;
    final stories = _currentGroup.stories;
    final isLiked = StoryService.instance.isLikedByCurrentUser(s);
    final isSaved = StoryService.instance.isStorySaved(s.id);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgGreen,
        body: SafeArea(
          child: Column(
            children: [
              // Story Content Area
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onLongPressStart: (_) => _pauseTimer(),
                  onLongPressEnd: (_) => _resumeTimer(),
                  onTapUp: (details) {
                    final w = MediaQuery.of(context).size.width;
                    if (details.localPosition.dx < w * 0.35) {
                      _advanceStory();
                    } else {
                      _goBackStory();
                    }
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (hasImg)
                        Center(child: _buildMedia(s.mediaUrl!))
                      else
                        Container(
                          color: _cardGreen,
                          padding: const EdgeInsets.all(28),
                          child: Center(
                            child: Text(
                              s.text,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ),

                      // Top animated timer bars + author header
                      Positioned(
                        top: 8,
                        left: 12,
                        right: 12,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // 1.3 Animated Timer Bars per story
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Row(
                                children: List.generate(stories.length, (i) {
                                  return Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 2),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(2),
                                        child: SizedBox(
                                          height: 3,
                                          child: AnimatedBuilder(
                                            animation: _progressCtrl,
                                            builder: (_, __) {
                                              double val;
                                              if (i < _storyIdx) {
                                                val = 1.0;
                                              } else if (i == _storyIdx) {
                                                val = _progressCtrl.value;
                                              } else {
                                                val = 0.0;
                                              }
                                              return LinearProgressIndicator(
                                                value: val,
                                                backgroundColor: Colors.white.withValues(alpha: 0.25),
                                                valueColor: const AlwaysStoppedAnimation<Color>(_accentGreen),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    _pauseTimer();
                                    StoryService.instance.recordProfileVisitFromStory(s);
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => UserProfileScreen(
                                          name: s.authorName,
                                          role: 'طالب',
                                          handle: '@${s.authorUsername}',
                                          avatarChar: s.authorName.isNotEmpty ? s.authorName[0] : 'و',
                                          avatarUrl: s.authorAvatar,
                                        ),
                                      ),
                                    ).then((_) => _resumeTimer());
                                  },
                                  child: Row(
                                    children: [
                                      WadiqAvatar(
                                        fallbackInitial: s.authorName.isNotEmpty ? s.authorName[0] : 'و',
                                        avatarUrl: s.authorAvatar,
                                        radius: 18,
                                      ),
                                      const SizedBox(width: 10),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '@${s.authorUsername}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            _formatElapsed(s.createdAt),
                                            style: TextStyle(
                                              color: Colors.white.withValues(alpha: 0.7),
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(),
                                if (!_isOwner)
                                  IconButton(
                                    icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                                    onPressed: _openViewerMoreMenu,
                                  ),
                                IconButton(
                                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                                  onPressed: () {
                                    StoryService.instance.recordNavigation(s, 'exit');
                                    Navigator.pop(context);
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Mentions chips & caption
                      if (s.mentions.isNotEmpty || (hasImg && s.text.isNotEmpty))
                        Positioned(
                          bottom: 16,
                          left: 16,
                          right: 16,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (s.mentions.isNotEmpty)
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  alignment: WrapAlignment.center,
                                  children: s.mentions.map((m) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: _cardGreen.withValues(alpha: 0.88),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: _accentGreen.withValues(alpha: 0.6)),
                                      ),
                                      child: Text(
                                        '@$m',
                                        style: const TextStyle(
                                          color: _accentGreen,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              if (hasImg && s.text.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: _cardGreen.withValues(alpha: 0.86),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    s.text,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.white, fontSize: 14),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // Bottom Action Bar: 4 owner buttons OR viewer reply/like/save/share bar
              Container(
                color: _cardGreen,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: _isOwner
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildOwnerBtn(
                            icon: Icons.bar_chart_rounded,
                            label: 'نشاط (${s.totalViews})',
                            onTap: _openActivity,
                          ),
                          _buildOwnerBtn(
                            icon: Icons.send_outlined,
                            label: 'إرسال',
                            onTap: _openSendToFriends,
                          ),
                          _buildOwnerBtn(
                            icon: Icons.alternate_email_rounded,
                            label: 'ذكر',
                            onTap: _openMentionFriends,
                          ),
                          _buildOwnerBtn(
                            icon: Icons.more_vert_rounded,
                            label: 'مزيد',
                            onTap: _openMoreMenu,
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          // 1. Send direct message to story owner
                          Expanded(
                            child: Container(
                              height: 42,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: _bgGreen,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: _accentGreen.withValues(alpha: 0.4)),
                              ),
                              child: TextField(
                                controller: _replyCtrl,
                                onTap: _pauseTimer,
                                textInputAction: TextInputAction.send,
                                onSubmitted: (val) async {
                                  final msg = val.trim();
                                  if (msg.isNotEmpty) {
                                    final messenger = ScaffoldMessenger.of(context);
                                    await ChatService.instance.sendMessage(
                                      conversationId: 'dm_${s.authorUsername}',
                                      recipientUsername: s.authorUsername,
                                      content: 'رد على قصتك: $msg',
                                      mediaUrl: s.mediaUrl,
                                      mediaType: s.mediaUrl != null ? 'image' : null,
                                    );
                                    _replyCtrl.clear();
                                    if (mounted) {
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text('تم إرسال رسالتك إلى @${s.authorUsername} ✓'),
                                          backgroundColor: _accentGreen,
                                        ),
                                      );
                                    }
                                  }
                                  _resumeTimer();
                                },
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: InputDecoration(
                                  hintText: 'إرسال رسالة...',
                                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.60), fontSize: 13),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          // 2. React (Heart)
                          IconButton(
                            icon: Icon(
                              isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                              color: isLiked ? _accentGreen : Colors.white,
                            ),
                            onPressed: () async {
                              final following = PostService.instance.isUserFollowed(s.authorUsername);
                              await StoryService.instance.toggleLikeStory(s, isFollower: following);
                              if (mounted) setState(() {});
                            },
                          ),
                          // 3. Comment on story
                          IconButton(
                            icon: const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white),
                            onPressed: () => _openStoryCommentsSheet(s),
                          ),
                          // 4. Save & Share story
                          IconButton(
                            icon: Icon(
                              isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                              color: isSaved ? _accentGreen : Colors.white,
                            ),
                            onPressed: () async {
                              await StoryService.instance.toggleSaveStory(s);
                              if (mounted) setState(() {});
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.send_outlined, color: Colors.white),
                            onPressed: _openViewerShareSheet,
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

  Future<void> _openViewerMoreMenu() async {
    _pauseTimer();
    final s = _currentStory;
    await showModalBottomSheet(
      context: context,
      backgroundColor: _cardGreen,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 14),
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'حول هذه القصة',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: _bgGreen,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.report_gmailerrorred_rounded, color: Color(0xFFEF4444)),
                        title: const Text('إبلاغ', style: TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.bold)),
                        onTap: () {
                          Navigator.pop(ctx);
                          ModerationReportDialog.show(
                            context,
                            targetType: 'story',
                            targetTitle: 'قصة @${s.authorUsername}',
                            targetId: s.id,
                          );
                        },
                      ),
                      const Divider(height: 1, color: Colors.white10),
                      ListTile(
                        leading: const Icon(Icons.notifications_off_outlined, color: Colors.white70),
                        title: const Text('كتم قصص هذا الحساب', style: TextStyle(color: Colors.white)),
                        onTap: () {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('تم كتم قصص @${s.authorUsername}'),
                              backgroundColor: _accentGreen,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    _resumeTimer();
  }

  Future<void> _openStoryCommentsSheet(StoryModel s) async {
    _pauseTimer();
    final ctrl = TextEditingController();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.65 + bottomInset,
              padding: EdgeInsets.only(bottom: bottomInset),
              decoration: const BoxDecoration(
                color: _bgGreen,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'تعليقات القصة (${s.comments.length})',
                          style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Colors.white10),
                  Expanded(
                    child: s.comments.isEmpty
                        ? Center(
                            child: Text(
                              s.commentsEnabled
                                  ? 'لا توجد تعليقات بعد. كن أول من يعلق!'
                                  : 'التعليقات متوقفة على هذه القصة',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 13.5),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(14),
                            itemCount: s.comments.length,
                            itemBuilder: (_, i) {
                              final c = s.comments[i];
                              final uname = (c['username'] ?? 'user').toString();
                              final name = (c['name'] ?? uname).toString();
                              final text = (c['text'] ?? '').toString();
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    WadiqAvatar(
                                      fallbackInitial: name.isNotEmpty ? name[0] : 'و',
                                      avatarUrl: c['avatarUrl']?.toString(),
                                      radius: 16,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '@$uname',
                                            style: const TextStyle(
                                              color: _accentGreen,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            text,
                                            style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  if (s.commentsEnabled)
                    Container(
                      color: _cardGreen,
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
                      child: SafeArea(
                        top: false,
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  color: _bgGreen,
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(color: _accentGreen.withValues(alpha: 0.4)),
                                ),
                                child: TextField(
                                  controller: ctrl,
                                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                  decoration: InputDecoration(
                                    hintText: 'أضف تعليقاً على القصة...',
                                    hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () async {
                                final t = ctrl.text.trim();
                                if (t.isEmpty) return;
                                await StoryService.instance.addComment(s, t);
                                ctrl.clear();
                                setModalState(() {});
                                if (mounted) setState(() {});
                              },
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(color: _accentGreen, shape: BoxShape.circle),
                                child: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 20),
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
        },
      ),
    );
    _resumeTimer();
  }

  Future<void> _openViewerShareSheet() async {
    _pauseTimer();
    final s = _currentStory;
    await showModalBottomSheet(
      context: context,
      backgroundColor: _cardGreen,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              const Text('مشاركة القصة', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Icons.send_rounded, color: _accentGreen),
                title: const Text('إرسال إلى أصدقاء داخل ودق', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  _openSendToFriends();
                },
              ),
              ListTile(
                leading: const Icon(Icons.link_rounded, color: _accentGreen),
                title: const Text('نسخ رابط القصة للمشاركة خارج التطبيق', style: TextStyle(color: Colors.white)),
                onTap: () async {
                  Navigator.pop(ctx);
                  final url = 'https://3343-rosy.vercel.app/story/${s.id}';
                  await Clipboard.setData(ClipboardData(text: url));
                  await StoryService.instance.recordShare(s);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم نسخ رابط القصة ✓'), backgroundColor: _accentGreen),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
    _resumeTimer();
  }

  Widget _buildOwnerBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  String _formatElapsed(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'الآن';
    if (diff.inHours < 1) return '${diff.inMinutes} د';
    return '${diff.inHours} س';
  }

  Widget _buildMedia(String url) {
    final clean = url.trim();
    if (clean.startsWith('data:image')) {
      try {
        final comma = clean.indexOf(',');
        final bytes = base64Decode(comma != -1 ? clean.substring(comma + 1) : clean);
        return Image.memory(bytes, fit: BoxFit.contain);
      } catch (_) {}
    }
    final displayUrl = clean.startsWith('/api/') || !clean.startsWith('http')
        ? WadiqApiService.instance.getMediaUrl(clean)
        : clean;
    return Image.network(
      displayUrl,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54, size: 42),
    );
  }
}
