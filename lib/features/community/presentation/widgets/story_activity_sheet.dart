import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/services/chat_service.dart';
import '../../../../core/services/story_service.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import '../screens/story_settings_screen.dart';

class StoryActivitySheet extends StatefulWidget {
  final List<StoryModel> ownerStories;
  final int initialIndex;
  final Future<void> Function(StoryModel story) onDeleteStory;

  const StoryActivitySheet({
    super.key,
    required this.ownerStories,
    required this.initialIndex,
    required this.onDeleteStory,
  });

  static Future<void> show(
    BuildContext context, {
    required List<StoryModel> ownerStories,
    required int initialIndex,
    required Future<void> Function(StoryModel story) onDeleteStory,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StoryActivitySheet(
        ownerStories: ownerStories,
        initialIndex: initialIndex,
        onDeleteStory: onDeleteStory,
      ),
    );
  }

  @override
  State<StoryActivitySheet> createState() => _StoryActivitySheetState();
}

class _StoryActivitySheetState extends State<StoryActivitySheet> {
  static const Color _bgGreen = Color(0xFF0C1D1D);
  static const Color _cardGreen = Color(0xFF0D2321);
  static const Color _accentGreen = Color(0xFF109F6B);
  static const Color _brightGreen = Color(0xFF1EE37E);

  late int _selectedStoryIdx;
  int _activeTab = 0; // 0: الإحصائيات, 1: المشاهدين

  @override
  void initState() {
    super.initState();
    _selectedStoryIdx = widget.initialIndex.clamp(0, math.max(0, widget.ownerStories.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ownerStories.isEmpty) return const SizedBox.shrink();
    final story = widget.ownerStories[_selectedStoryIdx];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.86,
        decoration: const BoxDecoration(
          color: _bgGreen,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          children: [
            // Header: Close (X) + General Story Settings Gear
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Text(
                    'نشاط القصة',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    tooltip: 'إعدادات القصة العام',
                    icon: const Icon(Icons.settings_outlined, color: _accentGreen, size: 25),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const StorySettingsScreen()),
                      );
                    },
                  ),
                ],
              ),
            ),

            // Story Thumbnail Strip
            SizedBox(
              height: 112,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: widget.ownerStories.length,
                itemBuilder: (_, idx) {
                  final s = widget.ownerStories[idx];
                  final selected = idx == _selectedStoryIdx;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedStoryIdx = idx),
                    child: Container(
                      width: 70,
                      margin: const EdgeInsets.only(left: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? _accentGreen : Colors.white24,
                          width: selected ? 2.2 : 1,
                        ),
                        color: _cardGreen,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (s.mediaUrl != null && s.mediaUrl!.isNotEmpty)
                              _buildThumbImage(s.mediaUrl!)
                            else
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Text(
                                    s.text,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.white, fontSize: 10),
                                  ),
                                ),
                              ),
                            Positioned(
                              bottom: 4,
                              left: 0,
                              right: 0,
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.visibility_outlined, color: Colors.white, size: 11),
                                      const SizedBox(width: 3),
                                      Text(
                                        '${s.totalViews}',
                                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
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
                  );
                },
              ),
            ),

            const SizedBox(height: 8),

            // Sub-toolbar: Delete + Stats Tab + Viewers Tab
            Container(
              decoration: BoxDecoration(
                color: _cardGreen,
                border: Border(
                  top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                  bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.white70),
                    onPressed: () async {
                      await widget.onDeleteStory(story);
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
                  const Spacer(),
                  _buildActivityTabBtn(
                    index: 1,
                    icon: Icons.people_outline_rounded,
                    label: '${story.totalViews} المشاهدين',
                  ),
                  const SizedBox(width: 14),
                  _buildActivityTabBtn(
                    index: 0,
                    icon: Icons.bar_chart_rounded,
                    label: 'إحصائيات',
                  ),
                ],
              ),
            ),

            // Body Content
            Expanded(
              child: _activeTab == 0
                  ? _buildStatsView(story)
                  : _buildViewersView(story),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityTabBtn({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final active = _activeTab == index;
    return GestureDetector(
      onTap: () => setState(() => _activeTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? _accentGreen : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: active ? _accentGreen : Colors.white60, size: 19),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : Colors.white60,
                fontSize: 13,
                fontWeight: active ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsView(StoryModel story) {
    final totalV = story.totalViews;
    final fViews = story.followerViewersCount;
    final nfViews = story.nonFollowerViewersCount;
    final fViewPct = totalV == 0 ? 0.0 : (fViews / totalV) * 100;
    final nfViewPct = totalV == 0 ? 0.0 : (nfViews / totalV) * 100;

    final totalReact = story.likesCount;
    final fReact = story.followerReactionsCount;
    final nfReact = story.nonFollowerReactionsCount;
    final fReactPct = totalReact == 0 ? 0.0 : (fReact / totalReact) * 100;
    final nfReactPct = totalReact == 0 ? 0.0 : (nfReact / totalReact) * 100;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      children: [
        // 1. Total Viewers & Overview
        const Text(
          'نظرة عامة',
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        _buildStatRow('1. العدد الكلي للمشاهدين', '${story.totalViews}'),
        _buildStatRow('2. التفاعلات', '${story.totalReactions}'),
        _buildStatRow('5. المشاركات', '${story.sharesCount}'),
        _buildStatRow('7. المتابعة بسبب القصة', '${story.followsFromStory}'),
        _buildStatRow('8. زيارات الملف الشخصي بسبب القصة', '${story.profileVisitsFromStory}'),
        const Divider(color: Colors.white12, height: 28),

        // 3. Viewers Chart (Followers vs Non-Followers)
        const Text(
          '3. المشاهدين (المتابعون وغير المتابعين)',
          style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 14),
        _buildDonutAndLegend(
          centerTitle: 'المشاهدات',
          centerValue: '$totalV',
          followersCount: fViews,
          nonFollowersCount: nfViews,
          followersPct: fViewPct,
          nonFollowersPct: nfViewPct,
        ),
        const Divider(color: Colors.white12, height: 28),

        // 4. Reactions Chart (Followers vs Non-Followers)
        const Text(
          '4. التفاعلات (المتابعون وغير المتابعين)',
          style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 14),
        _buildDonutAndLegend(
          centerTitle: 'التفاعلات',
          centerValue: '${story.totalReactions}',
          followersCount: fReact,
          nonFollowersCount: nfReact,
          followersPct: fReactPct,
          nonFollowersPct: nfReactPct,
        ),
        const SizedBox(height: 10),
        _buildStatRow('تسجيلات الإعجاب', '${story.likesCount}'),
        _buildStatRow('التعليقات والردود', '${story.comments.length}'),
        const Divider(color: Colors.white12, height: 28),

        // 6. Navigation Stats
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              '6. تنقل المشاهدين',
              style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.bold),
            ),
            Text(
              '${story.totalNavigations}',
              style: const TextStyle(color: _brightGreen, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _buildStatRow('تنقل إلى القصة الأخرى (للأمام)', '${story.forwardNavCount}'),
        _buildStatRow('خروج من القصة', '${story.exitNavCount}'),
        _buildStatRow('انتقال إلى قصص المستخدمين', '${story.nextUserNavCount}'),
        _buildStatRow('عودة', '${story.backNavCount}'),
      ],
    );
  }

  Widget _buildDonutAndLegend({
    required String centerTitle,
    required String centerValue,
    required int followersCount,
    required int nonFollowersCount,
    required double followersPct,
    required double nonFollowersPct,
  }) {
    final total = followersCount + nonFollowersCount;
    final ratio = total == 0 ? 1.0 : followersCount / total;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardGreen,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 150,
            height: 150,
            child: CustomPaint(
              painter: _StoryRingChartPainter(
                primaryRatio: ratio,
                primaryColor: _brightGreen,
                secondaryColor: const Color(0xFF1D6959),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      centerTitle,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      centerValue,
                      style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _buildLegendRow(
            dotColor: _brightGreen,
            label: 'المتابعون ($followersCount)',
            pct: '${followersPct.toStringAsFixed(1)}%',
          ),
          const SizedBox(height: 6),
          _buildLegendRow(
            dotColor: const Color(0xFF1D6959),
            label: 'غير المتابعين ($nonFollowersCount)',
            pct: '${nonFollowersPct.toStringAsFixed(1)}%',
          ),
        ],
      ),
    );
  }

  Widget _buildLegendRow({
    required Color dotColor,
    required String label,
    required String pct,
  }) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 13)),
        ),
        Text(pct, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13.5)),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildViewersView(StoryModel story) {
    if (story.viewers.isEmpty) {
      return Center(
        child: Text(
          'لا يوجد مشاهدون لهذه القصة بعد',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 14),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      itemCount: story.viewers.length,
      itemBuilder: (_, i) {
        final v = story.viewers[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  WadiqAvatar(
                    fallbackInitial: v.name.isNotEmpty ? v.name[0] : 'و',
                    avatarUrl: v.avatarUrl,
                    radius: 22,
                  ),
                  if (v.hasLiked)
                    Positioned(
                      bottom: -2,
                      left: -2,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: const BoxDecoration(
                          color: _accentGreen,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 11),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '@${v.username}',
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${v.name}${v.isFollower ? ' • متابع' : ' • غير متابع'}',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.send_outlined, color: Colors.white70, size: 20),
                onPressed: () async {
                  await ChatService.instance.sendMessage(
                    conversationId: 'dm_${v.username}',
                    recipientUsername: v.username,
                    content: 'مرحباً @${v.username}، شكراً لمشاهدتك قصتي!',
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تم إرسال رسالة إلى @${v.username}'),
                        backgroundColor: _accentGreen,
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildThumbImage(String url) {
    if (url.startsWith('data:image')) {
      try {
        final comma = url.indexOf(',');
        final bytes = base64Decode(comma != -1 ? url.substring(comma + 1) : url);
        return Image.memory(bytes, fit: BoxFit.cover);
      } catch (_) {}
    }
    final displayUrl = url.startsWith('/api/') || !url.startsWith('http')
        ? WadiqApiService.instance.getMediaUrl(url)
        : url;
    return Image.network(displayUrl, fit: BoxFit.cover);
  }
}

class _StoryRingChartPainter extends CustomPainter {
  final double primaryRatio;
  final Color primaryColor;
  final Color secondaryColor;

  _StoryRingChartPainter({
    required this.primaryRatio,
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 10;
    const stroke = 11.0;

    final bgPaint = Paint()
      ..color = secondaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, bgPaint);

    final fgPaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * primaryRatio.clamp(0.0, 1.0),
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _StoryRingChartPainter oldDelegate) =>
      oldDelegate.primaryRatio != primaryRatio;
}
