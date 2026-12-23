import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

class CreationPermissionsSheet {
  /// Requests real OS camera, microphone, and media permissions before opening
  /// the creation tools, without showing a custom fake toggle sheet.
  static Future<void> showIfNeeded(
    BuildContext context, {
    required VoidCallback onProceed,
  }) async {
    if (kIsWeb) {
      onProceed();
      return;
    }

    try {
      final statuses = await <Permission>[
        Permission.camera,
        Permission.microphone,
        Permission.photos,
      ].request();

      final cameraStatus = statuses[Permission.camera];
      final photosStatus = statuses[Permission.photos];

      if ((cameraStatus?.isPermanentlyDenied ?? false) &&
          (photosStatus?.isPermanentlyDenied ?? false) &&
          context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              "يرجى تفعيل صلاحيات الكاميرا والصور من إعدادات الجهاز للمتابعة",
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
            backgroundColor: const Color(0xFF0D2321),
            action: SnackBarAction(
              label: "الإعدادات",
              textColor: const Color(0xFF1EE37E),
              onPressed: openAppSettings,
            ),
          ),
        );
      }
    } catch (_) {
      // Fallback safely on platforms where permission_handler is unsupported
    }

    if (context.mounted) {
      onProceed();
    }
  }
}
