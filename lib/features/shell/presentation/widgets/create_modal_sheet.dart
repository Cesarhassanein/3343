import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';

class CreateModalSheet extends StatelessWidget {
  final ScrollController? scrollController;
  final VoidCallback onStoryTap;
  final VoidCallback onReelTap;
  final VoidCallback onPostTap;

  const CreateModalSheet({
    super.key,
    this.scrollController,
    required this.onStoryTap,
    required this.onReelTap,
    required this.onPostTap,
  });

  static void show(
    BuildContext context, {
    required VoidCallback onStoryTap,
    required VoidCallback onReelTap,
    required VoidCallback onPostTap,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      enableDrag: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.58,
        minChildSize: 0.35,
        maxChildSize: 0.92,
        expand: false,
        builder: (context, scrollController) => CreateModalSheet(
          scrollController: scrollController,
          onStoryTap: onStoryTap,
          onReelTap: onReelTap,
          onPostTap: onPostTap,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: WadiqColors.darkCharcoal,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: WadiqColors.surfaceBorder, width: 1.5),
        ),
      ),
      child: SingleChildScrollView(
        controller: scrollController,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: WadiqColors.surfaceBorder,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "نشر وإنشاء محتوى جديد",
                  style: WadiqTypography.titleLarge,
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: WadiqColors.textSecondary, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 18),

          // 1_ نشر قصة
          _buildActionItem(
            context: context,
            gradientColors: [const Color(0xFF833AB4), const Color(0xFFF77737)], // Story gradient
            icon: Icons.history_toggle_off_rounded,
            title: "1_ نشر قصة",
            subtitle: "فيديو سريع حتى 60 ثانية أو صورة مع مؤثرات ونصوص",
            badge: "60 ثانية",
            onTap: () {
              Navigator.pop(context);
              onStoryTap();
            },
          ),

          // 2_ نشر ريلز
          _buildActionItem(
            context: context,
            gradientColors: [const Color(0xFFFF0050), const Color(0xFF00F2FE)], // TikTok style gradient
            icon: Icons.video_collection_rounded,
            title: "2_ نشر ريلز",
            subtitle: "كاميرا تيك توك التفاعلية، فلاتر، ومؤثرات صوتية ومونتاج",
            onTap: () {
              Navigator.pop(context);
              onReelTap();
            },
          ),

          // 3_ نشر منشور
          _buildActionItem(
            context: context,
            gradientColors: [const Color(0xFF1877F2), const Color(0xFF00C6FF)], // Facebook blue gradient
            icon: Icons.article_rounded,
            title: "3_ نشر منشور",
            subtitle: "كتابة منشور بنمط فيسبوك مع صور، موقع، وإشارة للأصدقاء",
            onTap: () {
              Navigator.pop(context);
              onPostTap();
            },
          ),
        ],
      ),
    ),
  );
}

  Widget _buildActionItem({
    required BuildContext context,
    required List<Color> gradientColors,
    required IconData icon,
    required String title,
    required String subtitle,
    String? badge,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: WadiqColors.cardSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: WadiqColors.surfaceBorder, width: 0.9),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: gradientColors),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: WadiqTypography.titleMedium.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.purple.withOpacity(0.3),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.purpleAccent, width: 0.6),
                            ),
                            child: Text(
                              badge,
                              style: const TextStyle(color: Colors.purpleAccent, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: WadiqTypography.caption.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: WadiqColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
