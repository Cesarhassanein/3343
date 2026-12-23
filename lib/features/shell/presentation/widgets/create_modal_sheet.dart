import 'package:flutter/material.dart';

class CreateModalSheet extends StatelessWidget {
  final VoidCallback? onCreateStory;
  final VoidCallback? onCreateReel;
  final VoidCallback? onCreatePost;
  final VoidCallback? onStoryTap;
  final VoidCallback? onReelTap;
  final VoidCallback? onPostTap;

  const CreateModalSheet({
    super.key,
    this.onCreateStory,
    this.onCreateReel,
    this.onCreatePost,
    this.onStoryTap,
    this.onReelTap,
    this.onPostTap,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onStoryTap,
    required VoidCallback onReelTap,
    required VoidCallback onPostTap,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => CreateModalSheet(
        onStoryTap: onStoryTap,
        onReelTap: onReelTap,
        onPostTap: onPostTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0A201A),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(
            top: BorderSide(
              color: const Color(0xFF1D6959).withValues(alpha: 0.55),
              width: 1.0,
            ),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          22,
          12,
          22,
          24 + MediaQuery.of(context).padding.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.70),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              "إنشاء",
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 18),
            _buildCreateOption(
              context,
              icon: Icons.camera_outlined,
              title: "نشر قصة",
              onTap: () {
                Navigator.pop(context);
                (onCreateStory ?? onStoryTap)?.call();
              },
            ),
            _buildDivider(),
            _buildCreateOption(
              context,
              icon: Icons.movie_creation_outlined,
              title: "نشر ريلز",
              onTap: () {
                Navigator.pop(context);
                (onCreateReel ?? onReelTap)?.call();
              },
            ),
            _buildDivider(),
            _buildCreateOption(
              context,
              icon: Icons.edit_note_rounded,
              title: "نشر منشور",
              onTap: () {
                Navigator.pop(context);
                (onCreatePost ?? onPostTap)?.call();
              },
            ),
            _buildDivider(),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(
      height: 1,
      thickness: 0.8,
      color: const Color(0xFF1D6959).withValues(alpha: 0.35),
    );
  }

  Widget _buildCreateOption(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 18),
        child: Row(
          children: [
            Icon(
              icon,
              color: const Color(0xFF1A9E69),
              size: 27,
            ),
            const SizedBox(width: 16),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
