import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';

enum AttachmentType { gallery, files, location, contact, audio }

class AttachmentMenuSheet extends StatelessWidget {
  final Function(AttachmentType type) onSelect;

  const AttachmentMenuSheet({super.key, required this.onSelect});

  static Future<AttachmentType?> show(BuildContext context) {
    return showModalBottomSheet<AttachmentType>(
      context: context,
      backgroundColor: const Color(0xFF101620),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => AttachmentMenuSheet(
        onSelect: (type) => Navigator.pop(ctx, type),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      decoration: const BoxDecoration(
        color: Color(0xFF101620),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: WadiqColors.surfaceBorder, width: 1.2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: WadiqColors.surfaceBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          Text(
            "إرفاق محتوى أو ملفات",
            style: WadiqTypography.titleLarge.copyWith(fontSize: 17),
          ),
          const SizedBox(height: 18),

          // 5 Grid Options
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildOption(
                type: AttachmentType.gallery,
                icon: Icons.photo_library_rounded,
                label: "المعرض",
                gradient: const [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
              ),
              _buildOption(
                type: AttachmentType.files,
                icon: Icons.insert_drive_file_rounded,
                label: "ملفات",
                gradient: const [Color(0xFF10B981), Color(0xFF047857)],
              ),
              _buildOption(
                type: AttachmentType.location,
                icon: Icons.location_on_rounded,
                label: "الموقع",
                gradient: const [Color(0xFFEF4444), Color(0xFFB91C1C)],
              ),
              _buildOption(
                type: AttachmentType.contact,
                icon: Icons.person_pin_rounded,
                label: "جهة اتصال",
                gradient: const [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
              ),
              _buildOption(
                type: AttachmentType.audio,
                icon: Icons.headphones_rounded,
                label: "مقاطع صوتية",
                gradient: const [Color(0xFFF59E0B), Color(0xFFD97706)],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOption({
    required AttachmentType type,
    required IconData icon,
    required String label,
    required List<Color> gradient,
  }) {
    return GestureDetector(
      onTap: () => onSelect(type),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: gradient.first.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4)),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 26),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }
}
