import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';

class CreationPermissionsSheet extends StatefulWidget {
  final ScrollController? scrollController;
  final VoidCallback onGranted;

  const CreationPermissionsSheet({super.key, this.scrollController, required this.onGranted});

  static const String _kPermissionsKey = 'wadiq_creation_permissions_granted';

  static Future<bool> hasGrantedPermissions() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kPermissionsKey) ?? false;
  }

  static Future<void> showIfNeeded(BuildContext context, {required VoidCallback onProceed}) async {
    final granted = await hasGrantedPermissions();
    if (granted) {
      onProceed();
      return;
    }

    if (!context.mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      enableDrag: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.68,
        minChildSize: 0.40,
        maxChildSize: 0.94,
        expand: false,
        builder: (context, scrollController) => CreationPermissionsSheet(
          scrollController: scrollController,
          onGranted: () async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool(_kPermissionsKey, true);
            if (ctx.mounted) Navigator.pop(ctx);
            onProceed();
          },
        ),
      ),
    );
  }

  @override
  State<CreationPermissionsSheet> createState() => _CreationPermissionsSheetState();
}

class _CreationPermissionsSheetState extends State<CreationPermissionsSheet> {
  bool _cameraAllowed = true;
  bool _micAllowed = true;
  bool _galleryAllowed = true;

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
        controller: widget.scrollController,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
          const SizedBox(height: 20),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: WadiqColors.amberGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.security_rounded, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "صلاحيات الكاميرا والوسائط",
                      style: WadiqTypography.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "يرجى الموافقة على الأذونات التالية لتصوير ونشر المحتوى:",
                      style: WadiqTypography.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          _buildPermissionItem(
            icon: Icons.camera_alt_rounded,
            title: "الكاميرا (Camera)",
            desc: "لتصوير مقاطع الريلز، القصص والصور المباشرة",
            value: _cameraAllowed,
            onChanged: (v) => setState(() => _cameraAllowed = v),
          ),
          const SizedBox(height: 12),
          _buildPermissionItem(
            icon: Icons.mic_rounded,
            title: "الميكروفون (Microphone)",
            desc: "لتسجيل الصوت المصاحب للفيديوهات والريلز بدقة عالية",
            value: _micAllowed,
            onChanged: (v) => setState(() => _micAllowed = v),
          ),
          const SizedBox(height: 12),
          _buildPermissionItem(
            icon: Icons.photo_library_rounded,
            title: "الصور والمعرض (Media & Gallery)",
            desc: "لاختيار الفيديوهات والصور من جهازك وحفظ التعديلات",
            value: _galleryAllowed,
            onChanged: (v) => setState(() => _galleryAllowed = v),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () {
                if (!_cameraAllowed || !_galleryAllowed) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("يجب تفعيل صلاحية الكاميرا والمعرض للمتابعة!"),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                  return;
                }
                widget.onGranted();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: WadiqColors.primaryAmber,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              child: const Text(
                "السماح والمتابعة",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

  Widget _buildPermissionItem({
    required IconData icon,
    required String title,
    required String desc,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: WadiqColors.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: WadiqColors.elevatedSurface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: WadiqColors.primaryAmber, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: WadiqTypography.titleMedium.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: WadiqTypography.caption.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeColor: WadiqColors.primaryAmber,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
