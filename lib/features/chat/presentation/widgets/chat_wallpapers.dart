import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/services/chat_settings_service.dart';

class TelegramDoodlePainter extends CustomPainter {
  final Color doodleColor;
  final String patternType;

  const TelegramDoodlePainter({
    required this.doodleColor,
    this.patternType = 'doodles',
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = doodleColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = doodleColor.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;

    const double stepX = 72.0;
    const double stepY = 82.0;

    int cols = (size.width / stepX).ceil() + 1;
    int rows = (size.height / stepY).ceil() + 1;

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final double x = c * stepX + ((r % 2 == 1) ? stepX / 2 : 0);
        final double y = r * stepY;
        final int itemIndex = (r * 7 + c * 3) % 10;

        canvas.save();
        canvas.translate(x, y);

        switch (itemIndex) {
          case 0: // Graduation Cap (قبعة تخرج)
            final path = Path()
              ..moveTo(-12, -2)
              ..lineTo(0, -7)
              ..lineTo(12, -2)
              ..lineTo(0, 3)
              ..close();
            canvas.drawPath(path, paint);
            canvas.drawLine(const Offset(0, 3), const Offset(0, 7), paint);
            canvas.drawLine(const Offset(10, 0), const Offset(10, 8), paint);
            break;

          case 1: // Open Book (كتاب مفتوح)
            final leftPage = Path()
              ..moveTo(0, 4)
              ..quadraticBezierTo(-6, 0, -12, 1)
              ..lineTo(-12, -7)
              ..quadraticBezierTo(-6, -8, 0, -4)
              ..close();
            final rightPage = Path()
              ..moveTo(0, 4)
              ..quadraticBezierTo(6, 0, 12, 1)
              ..lineTo(12, -7)
              ..quadraticBezierTo(6, -8, 0, -4)
              ..close();
            canvas.drawPath(leftPage, paint);
            canvas.drawPath(rightPage, paint);
            break;

          case 2: // Paper Plane (طيارة ورق)
            final plane = Path()
              ..moveTo(-10, 8)
              ..lineTo(12, -8)
              ..lineTo(-3, 6)
              ..lineTo(-6, 2)
              ..close();
            canvas.drawPath(plane, paint);
            break;

          case 3: // Star (نجمة)
            _drawStar(canvas, const Offset(0, 0), 5, 8, 4, paint);
            break;

          case 4: // Chat Bubble (فقاعة محادثة)
            final rrect = RRect.fromRectAndRadius(
              Rect.fromCenter(center: const Offset(0, -2), width: 18, height: 13),
              const Radius.circular(4),
            );
            canvas.drawRRect(rrect, paint);
            final tail = Path()
              ..moveTo(-4, 4)
              ..lineTo(-8, 9)
              ..lineTo(-1, 4);
            canvas.drawPath(tail, paint);
            break;

          case 5: // Light Bulb (مصباح فكرة)
            canvas.drawCircle(const Offset(0, -3), 6, paint);
            canvas.drawRect(const Rect.fromLTWH(-3, 3, 6, 4), paint);
            canvas.drawLine(const Offset(-2, 9), const Offset(2, 9), paint);
            break;

          case 6: // Coffee Cup (فنجان قهوة)
            final cup = Path()
              ..moveTo(-6, -4)
              ..lineTo(6, -4)
              ..quadraticBezierTo(6, 5, 0, 5)
              ..quadraticBezierTo(-6, 5, -6, -4);
            canvas.drawPath(cup, paint);
            final handle = Path()
              ..moveTo(6, -2)
              ..quadraticBezierTo(9, -2, 9, 1)
              ..quadraticBezierTo(9, 3, 5, 3);
            canvas.drawPath(handle, paint);
            break;

          case 7: // Heart (قلب)
            final heart = Path()
              ..moveTo(0, 5)
              ..cubicTo(-6, 0, -8, -5, -3, -7)
              ..cubicTo(0, -8, 0, -4, 0, -4)
              ..cubicTo(0, -4, 0, -8, 3, -7)
              ..cubicTo(8, -5, 6, 0, 0, 5);
            canvas.drawPath(heart, paint);
            break;

          case 8: // Pencil (قلم رصاص)
            canvas.rotate(0.7);
            canvas.drawRect(const Rect.fromLTWH(-2, -8, 4, 12), paint);
            final tip = Path()
              ..moveTo(-2, 4)
              ..lineTo(2, 4)
              ..lineTo(0, 8)
              ..close();
            canvas.drawPath(tip, paint);
            break;

          case 9: // Code Brackets (وسوم برمجة <>)
          default:
            final left = Path()
              ..moveTo(-2, -6)
              ..lineTo(-6, 0)
              ..lineTo(-2, 6);
            final right = Path()
              ..moveTo(2, -6)
              ..lineTo(6, 0)
              ..lineTo(2, 6);
            canvas.drawPath(left, paint);
            canvas.drawPath(right, paint);
            break;
        }

        canvas.restore();
      }
    }
  }

  void _drawStar(Canvas canvas, Offset center, int points, double outerR, double innerR, Paint paint) {
    final path = Path();
    double step = math.pi / points;
    for (int i = 0; i < 2 * points; i++) {
      double r = (i % 2 == 0) ? outerR : innerR;
      double angle = i * step - math.pi / 2;
      double px = center.dx + r * math.cos(angle);
      double py = center.dy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant TelegramDoodlePainter oldDelegate) =>
      oldDelegate.doodleColor != doodleColor || oldDelegate.patternType != patternType;
}

/// Widget that wraps any app or chat view with the Iraqi heritage wallpaper or active preset
class ChatWallpaperBackground extends StatelessWidget {
  final Widget child;
  final String? customWallpaper;
  final double patternOpacity;

  const ChatWallpaperBackground({
    super.key,
    required this.child,
    this.customWallpaper,
    this.patternOpacity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final wpKey = customWallpaper ?? ChatSettingsService.instance.wallpaper ?? 'wadiq_iraqi_heritage';

    // Support custom base64 gallery images
    if (wpKey.startsWith('data:image')) {
      try {
        final comma = wpKey.indexOf(',');
        final raw = comma != -1 ? wpKey.substring(comma + 1) : wpKey;
        final bytes = base64Decode(raw);
        return Stack(
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: patternOpacity,
                child: Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF0A1624)),
                ),
              ),
            ),
            Positioned.fill(child: child),
          ],
        );
      } catch (_) {}
    }

    // Find in presets (defaulting to Iraqi heritage wallpaper at index 0)
    final preset = ChatSettingsService.presetWallpapers.firstWhere(
      (p) => p['id'] == wpKey,
      orElse: () => ChatSettingsService.presetWallpapers[0],
    );

    final assetPath = preset['asset'];
    final colorsStr = preset['colors'] ?? '0xFF0A1624,0xFF0E202E';
    final parts = colorsStr.split(',');
    final c1 = Color(int.tryParse(parts[0].trim()) ?? 0xFF0A1624);
    final c2 = Color(int.tryParse(parts.length > 1 ? parts[1].trim() : parts[0].trim()) ?? 0xFF0E202E);

    final doodleColor = Colors.white.withValues(alpha: 0.055 * patternOpacity);

    return Stack(
      children: [
        // 1. Background Gradient
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [c1, c2],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ),

        // 2. Iraqi Heritage Wallpaper Asset or Telegram Doodles Pattern Overlay
        if (assetPath != null && assetPath.isNotEmpty)
          Positioned.fill(
            child: Opacity(
              opacity: patternOpacity,
              child: Image.asset(
                assetPath,
                fit: BoxFit.cover,
                repeat: ImageRepeat.repeat,
                errorBuilder: (_, __, ___) => CustomPaint(
                  painter: TelegramDoodlePainter(doodleColor: doodleColor, patternType: 'doodles'),
                ),
              ),
            ),
          )
        else
          Positioned.fill(
            child: CustomPaint(
              painter: TelegramDoodlePainter(
                doodleColor: doodleColor,
                patternType: preset['pattern'] ?? 'doodles',
              ),
            ),
          ),

        // 3. Child Content
        Positioned.fill(child: child),
      ],
    );
  }
}
