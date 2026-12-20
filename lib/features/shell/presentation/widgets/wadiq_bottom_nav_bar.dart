import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../auth/presentation/screens/register_screen.dart';

class WadiqBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onCreatePressed;
  final bool? isDarkMode;

  const WadiqBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    required this.onCreatePressed,
    this.isDarkMode,
  });

  bool _resolveDarkMode() {
    if (isDarkMode != null) return isDarkMode!;
    final uri = Uri.base;
    if (uri.queryParameters.containsKey('theme')) {
      return uri.queryParameters['theme'] != 'light';
    }
    return AuthSessionTheme.isDarkMode;
  }

  static const _labels = ["الرئيسية", "البحث", "المراسلات", "الملف الشخصي"];
  static const Color _activeGreen = Color(0xFF109F6B);
  static const Color _activeCircleBg = Color(0xFF1D6959);

  @override
  Widget build(BuildContext context) {
    final dark = _resolveDarkMode();
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final activeIdx = currentIndex.clamp(0, 3);

    return Directionality(
      // Exact visual order from reference: الرئيسية | البحث | المراسلات | الملف الشخصي
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, bottomInset + 14),
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 370),
            child: Container(
              height: 66,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(36),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? 0.35 : 0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(36),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(36),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: dark
                            ? [
                                Colors.white.withValues(alpha: 0.18),
                                Colors.white.withValues(alpha: 0.08),
                              ]
                            : [
                                Colors.white.withValues(alpha: 0.78),
                                Colors.white.withValues(alpha: 0.56),
                              ],
                      ),
                      border: Border.all(
                        color: dark
                            ? Colors.white.withValues(alpha: 0.32)
                            : const Color(0xFF628E7A).withValues(alpha: 0.34),
                        width: 0.9,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      children: List.generate(4, (i) {
                        final isSelected = i == activeIdx;
                        return Expanded(
                          child: _buildTabItem(
                            index: i,
                            label: _labels[i],
                            isSelected: isSelected,
                            dark: dark,
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabItem({
    required int index,
    required String label,
    required bool isSelected,
    required bool dark,
  }) {
    final inactiveColor = dark
        ? Colors.white.withValues(alpha: 0.92)
        : const Color(0xFF1F2937);

    return GestureDetector(
      onTap: () => onTabSelected(index),
      behavior: HitTestBehavior.opaque,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: double.infinity,
          height: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: isSelected
                ? (dark
                    ? _activeCircleBg.withValues(alpha: 0.94)
                    : _activeGreen.withValues(alpha: 0.20))
                : Colors.transparent,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildExactVectorIcon(
                index,
                filled: isSelected,
                color: isSelected
                    ? (dark ? Colors.white : _activeGreen)
                    : inactiveColor,
                size: 21,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: dark
                      ? Colors.white.withValues(alpha: isSelected ? 0.96 : 0.88)
                      : const Color(0xFF111827),
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExactVectorIcon(
    int index, {
    required bool filled,
    required Color color,
    required double size,
  }) {
    CustomPainter painter;
    switch (index) {
      case 0:
        painter = _PillHomeIconPainter(color: color, filled: filled);
        break;
      case 1:
        painter = _PillSearchIconPainter(color: color, active: filled);
        break;
      case 2:
        painter = _PillChatIconPainter(color: color, active: filled);
        break;
      default:
        painter = _PillProfileIconPainter(color: color, filled: filled);
        break;
    }
    return CustomPaint(size: Size(size, size), painter: painter);
  }
}

class _PillHomeIconPainter extends CustomPainter {
  final Color color;
  final bool filled;

  _PillHomeIconPainter({required this.color, required this.filled});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final housePath = Path()
      ..moveTo(w * 0.50, h * 0.13)
      ..quadraticBezierTo(w * 0.44, h * 0.13, w * 0.39, h * 0.18)
      ..lineTo(w * 0.15, h * 0.40)
      ..quadraticBezierTo(w * 0.11, h * 0.44, w * 0.11, h * 0.51)
      ..lineTo(w * 0.11, h * 0.77)
      ..quadraticBezierTo(w * 0.11, h * 0.87, w * 0.22, h * 0.87)
      ..lineTo(w * 0.78, h * 0.87)
      ..quadraticBezierTo(w * 0.89, h * 0.87, w * 0.89, h * 0.77)
      ..lineTo(w * 0.89, h * 0.51)
      ..quadraticBezierTo(w * 0.89, h * 0.44, w * 0.85, h * 0.40)
      ..lineTo(w * 0.61, h * 0.18)
      ..quadraticBezierTo(w * 0.56, h * 0.13, w * 0.50, h * 0.13)
      ..close();

    if (filled) {
      final cutout = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(w * 0.50, h * 0.69),
              width: w * 0.11,
              height: h * 0.16,
            ),
            Radius.circular(w * 0.055),
          ),
        );
      final combined = Path.combine(PathOperation.difference, housePath, cutout);
      canvas.drawPath(
        combined,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );
    } else {
      canvas.drawPath(
        housePath,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawLine(
        Offset(w * 0.50, h * 0.63),
        Offset(w * 0.50, h * 0.74),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PillHomeIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.filled != filled;
}

class _PillSearchIconPainter extends CustomPainter {
  final Color color;
  final bool active;

  _PillSearchIconPainter({required this.color, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = active ? 2.1 : 1.8
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(Offset(w * 0.44, h * 0.44), w * 0.27, paint);
    canvas.drawLine(Offset(w * 0.64, h * 0.64), Offset(w * 0.85, h * 0.85), paint);
  }

  @override
  bool shouldRepaint(covariant _PillSearchIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.active != active;
}

class _PillChatIconPainter extends CustomPainter {
  final Color color;
  final bool active;

  _PillChatIconPainter({required this.color, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = active ? 2.1 : 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bubble = Path()
      ..moveTo(w * 0.50, h * 0.16)
      ..cubicTo(w * 0.76, h * 0.16, w * 0.89, h * 0.30, w * 0.89, h * 0.49)
      ..cubicTo(w * 0.89, h * 0.68, w * 0.76, h * 0.82, w * 0.50, h * 0.82)
      ..lineTo(w * 0.35, h * 0.82)
      ..lineTo(w * 0.16, h * 0.88)
      ..lineTo(w * 0.21, h * 0.72)
      ..cubicTo(w * 0.14, h * 0.66, w * 0.11, h * 0.58, w * 0.11, h * 0.49)
      ..cubicTo(w * 0.11, h * 0.30, w * 0.24, h * 0.16, w * 0.50, h * 0.16)
      ..close();

    canvas.drawPath(bubble, stroke);
  }

  @override
  bool shouldRepaint(covariant _PillChatIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.active != active;
}

class _PillProfileIconPainter extends CustomPainter {
  final Color color;
  final bool filled;

  _PillProfileIconPainter({required this.color, required this.filled});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawCircle(Offset(w * 0.50, h * 0.31), w * 0.16, paint);

    final body = Path()
      ..moveTo(w * 0.21, h * 0.78)
      ..cubicTo(w * 0.21, h * 0.61, w * 0.33, h * 0.56, w * 0.50, h * 0.56)
      ..cubicTo(w * 0.67, h * 0.56, w * 0.79, h * 0.61, w * 0.79, h * 0.78)
      ..quadraticBezierTo(w * 0.79, h * 0.85, w * 0.71, h * 0.85)
      ..lineTo(w * 0.29, h * 0.85)
      ..quadraticBezierTo(w * 0.21, h * 0.85, w * 0.21, h * 0.78)
      ..close();

    canvas.drawPath(body, paint);
  }

  @override
  bool shouldRepaint(covariant _PillProfileIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.filled != filled;
}
