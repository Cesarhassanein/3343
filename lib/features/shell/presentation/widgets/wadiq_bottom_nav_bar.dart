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

  static const _labels = ["الرئيسية", "البحث", "المراسلات", "البروفايل"];

  @override
  Widget build(BuildContext context) {
    final dark = _resolveDarkMode();
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final activeIdx = currentIndex.clamp(0, 3);
    final barHeight = 68.0 + bottomInset;

    return Directionality(
      // Exact visual order from reference: [🏠 الرئيسية]   🔍   💬   👤
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: barHeight,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = barHeight;
            final clipper = _DockedLiquidGlassClipper(
              activeIndex: activeIdx,
              itemCount: 4,
            );
            final clipPath = clipper.getClip(Size(w, h));

            return Stack(
              children: [
                // Frosted blurred glass body docked flush to bottom & side edges
                ClipPath(
                  clipper: clipper,
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                    child: Container(
                      width: w,
                      height: h,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: dark
                              ? [
                                  Colors.white.withValues(alpha: 0.16),
                                  Colors.white.withValues(alpha: 0.08),
                                ]
                              : [
                                  Colors.white.withValues(alpha: 0.72),
                                  Colors.white.withValues(alpha: 0.48),
                                ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Top specular glass rim only (not a closed cylinder)
                IgnorePointer(
                  child: CustomPaint(
                    size: Size(w, h),
                    painter: _DockedTopRimPainter(
                      activeIndex: activeIdx,
                      itemCount: 4,
                      color: dark
                          ? Colors.white.withValues(alpha: 0.42)
                          : const Color(0xFF628E7A).withValues(alpha: 0.42),
                    ),
                  ),
                ),

                // 4 interactive tabs aligned inside exact flex slots
                Padding(
                  padding: EdgeInsets.only(bottom: bottomInset),
                  child: SizedBox(
                    width: w,
                    height: 68,
                    child: Row(
                      children: List.generate(4, (i) {
                        final isSelected = i == activeIdx;
                        return Expanded(
                          flex: isSelected ? 22 : 12,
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
              ],
            );
          },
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
    final color = dark ? Colors.white : const Color(0xFF111827);

    if (isSelected) {
      return GestureDetector(
        onTap: () => onTabSelected(index),
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 7, 8, 9),
          child: Container(
            height: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? [
                        Colors.white.withValues(alpha: 0.24),
                        Colors.white.withValues(alpha: 0.12),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.88),
                        Colors.white.withValues(alpha: 0.58),
                      ],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: dark
                    ? Colors.white.withValues(alpha: 0.52)
                    : const Color(0xFF628E7A).withValues(alpha: 0.48),
                width: 1.05,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildExactVectorIcon(index, filled: true, color: color, size: 22),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: color,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () => onTabSelected(index),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Center(
          child: _buildExactVectorIcon(
            index,
            filled: false,
            color: color.withValues(alpha: 0.92),
            size: 22,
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
        painter = _LiquidHomeIconPainter(color: color, filled: filled);
        break;
      case 1:
        painter = _LiquidSearchIconPainter(color: color);
        break;
      case 2:
        painter = _LiquidChatIconPainter(color: color, filled: filled);
        break;
      default:
        painter = _LiquidProfileIconPainter(color: color, filled: filled);
        break;
    }
    return CustomPaint(size: Size(size, size), painter: painter);
  }
}

Path _buildDockedTopContour(Size size, int activeIndex, int itemCount) {
  final w = size.width;
  const totalFlex = 22.0 + 12.0 * 3; // 58.0

  double slotLeft = 0;
  for (int i = 0; i < activeIndex; i++) {
    slotLeft += (12.0 / totalFlex) * w;
  }
  final slotWidth = (22.0 / totalFlex) * w;
  final slotRight = slotLeft + slotWidth;

  const topActive = 2.0;
  const topRest = 14.0;
  const rCorner = 24.0;

  final path = Path();

  if (activeIndex == 0) {
    final domeEnd = slotRight - 2.0;
    path.moveTo(0, topActive + 24);
    path.quadraticBezierTo(0, topActive, 26, topActive);
    path.lineTo((domeEnd - 16).clamp(26.0, domeEnd), topActive);
    path.cubicTo(
      domeEnd + 2, topActive,
      domeEnd + 4, topRest,
      (domeEnd + 18).clamp(domeEnd, w - rCorner), topRest,
    );
    path.lineTo(w - rCorner, topRest);
    path.quadraticBezierTo(w, topRest, w, topRest + rCorner);
  } else if (activeIndex == itemCount - 1) {
    final domeStart = slotLeft + 2.0;
    path.moveTo(0, topRest + rCorner);
    path.quadraticBezierTo(0, topRest, rCorner, topRest);
    path.lineTo((domeStart - 18).clamp(rCorner, domeStart), topRest);
    path.cubicTo(
      domeStart - 4, topRest,
      domeStart - 2, topActive,
      (domeStart + 16).clamp(domeStart, w - 26), topActive,
    );
    path.lineTo(w - 26, topActive);
    path.quadraticBezierTo(w, topActive, w, topActive + 24);
  } else {
    final domeStart = slotLeft + 2.0;
    final domeEnd = slotRight - 2.0;
    path.moveTo(0, topRest + rCorner);
    path.quadraticBezierTo(0, topRest, rCorner, topRest);
    path.lineTo((domeStart - 16).clamp(rCorner, domeStart), topRest);
    path.cubicTo(
      domeStart - 2, topRest,
      domeStart, topActive,
      domeStart + 14, topActive,
    );
    path.lineTo(domeEnd - 14, topActive);
    path.cubicTo(
      domeEnd, topActive,
      domeEnd + 2, topRest,
      (domeEnd + 16).clamp(domeEnd, w - rCorner), topRest,
    );
    path.lineTo(w - rCorner, topRest);
    path.quadraticBezierTo(w, topRest, w, topRest + rCorner);
  }

  return path;
}

/// Docked liquid-glass silhouette: curved dome over active tab, flat frosted shelf over
/// remaining tabs, extending flush to left, right, and bottom edges (NOT a floating cylinder).
class _DockedLiquidGlassClipper extends CustomClipper<Path> {
  final int activeIndex;
  final int itemCount;

  _DockedLiquidGlassClipper({
    required this.activeIndex,
    required this.itemCount,
  });

  @override
  Path getClip(Size size) {
    final path = _buildDockedTopContour(size, activeIndex, itemCount);
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _DockedLiquidGlassClipper oldClipper) =>
      oldClipper.activeIndex != activeIndex || oldClipper.itemCount != itemCount;
}

class _DockedTopRimPainter extends CustomPainter {
  final int activeIndex;
  final int itemCount;
  final Color color;

  _DockedTopRimPainter({
    required this.activeIndex,
    required this.itemCount,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final contour = _buildDockedTopContour(size, activeIndex, itemCount);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.05;
    canvas.drawPath(contour, paint);
  }

  @override
  bool shouldRepaint(covariant _DockedTopRimPainter oldDelegate) =>
      oldDelegate.activeIndex != activeIndex || oldDelegate.color != color;
}

/// Custom solid rounded house icon with a centered pill cutout (exact match to screenshot).
class _LiquidHomeIconPainter extends CustomPainter {
  final Color color;
  final bool filled;

  _LiquidHomeIconPainter({required this.color, required this.filled});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final housePath = Path()
      ..moveTo(w * 0.50, h * 0.12)
      ..quadraticBezierTo(w * 0.44, h * 0.12, w * 0.38, h * 0.18)
      ..lineTo(w * 0.14, h * 0.41)
      ..quadraticBezierTo(w * 0.10, h * 0.45, w * 0.10, h * 0.51)
      ..lineTo(w * 0.10, h * 0.78)
      ..quadraticBezierTo(w * 0.10, h * 0.88, w * 0.21, h * 0.88)
      ..lineTo(w * 0.79, h * 0.88)
      ..quadraticBezierTo(w * 0.90, h * 0.88, w * 0.90, h * 0.78)
      ..lineTo(w * 0.90, h * 0.51)
      ..quadraticBezierTo(w * 0.90, h * 0.45, w * 0.86, h * 0.41)
      ..lineTo(w * 0.62, h * 0.18)
      ..quadraticBezierTo(w * 0.56, h * 0.12, w * 0.50, h * 0.12)
      ..close();

    if (filled) {
      final cutout = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(w * 0.50, h * 0.65),
              width: w * 0.24,
              height: h * 0.09,
            ),
            Radius.circular(h * 0.045),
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
          ..strokeWidth = 1.85
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LiquidHomeIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.filled != filled;
}

class _LiquidSearchIconPainter extends CustomPainter {
  final Color color;
  _LiquidSearchIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(Offset(w * 0.44, h * 0.44), w * 0.28, paint);
    canvas.drawLine(Offset(w * 0.65, h * 0.65), Offset(w * 0.86, h * 0.86), paint);
  }

  @override
  bool shouldRepaint(covariant _LiquidSearchIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _LiquidChatIconPainter extends CustomPainter {
  final Color color;
  final bool filled;
  _LiquidChatIconPainter({required this.color, required this.filled});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = filled ? 2.1 : 1.85
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bubble = Path()
      ..moveTo(w * 0.50, h * 0.14)
      ..cubicTo(w * 0.77, h * 0.14, w * 0.90, h * 0.28, w * 0.90, h * 0.48)
      ..cubicTo(w * 0.90, h * 0.68, w * 0.77, h * 0.81, w * 0.50, h * 0.81)
      ..lineTo(w * 0.34, h * 0.81)
      ..lineTo(w * 0.16, h * 0.89)
      ..lineTo(w * 0.21, h * 0.73)
      ..cubicTo(w * 0.13, h * 0.67, w * 0.10, h * 0.58, w * 0.10, h * 0.48)
      ..cubicTo(w * 0.10, h * 0.28, w * 0.23, h * 0.14, w * 0.50, h * 0.14)
      ..close();

    canvas.drawPath(bubble, stroke);
    canvas.drawLine(Offset(w * 0.34, h * 0.42), Offset(w * 0.66, h * 0.42), stroke);
    canvas.drawLine(Offset(w * 0.34, h * 0.55), Offset(w * 0.56, h * 0.55), stroke);
  }

  @override
  bool shouldRepaint(covariant _LiquidChatIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.filled != filled;
}

class _LiquidProfileIconPainter extends CustomPainter {
  final Color color;
  final bool filled;
  _LiquidProfileIconPainter({required this.color, required this.filled});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = 1.85
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawCircle(Offset(w * 0.50, h * 0.32), w * 0.17, paint);

    final body = Path()
      ..moveTo(w * 0.20, h * 0.79)
      ..cubicTo(w * 0.20, h * 0.61, w * 0.33, h * 0.56, w * 0.50, h * 0.56)
      ..cubicTo(w * 0.67, h * 0.56, w * 0.80, h * 0.61, w * 0.80, h * 0.79)
      ..quadraticBezierTo(w * 0.80, h * 0.86, w * 0.72, h * 0.86)
      ..lineTo(w * 0.28, h * 0.86)
      ..quadraticBezierTo(w * 0.20, h * 0.86, w * 0.20, h * 0.79)
      ..close();

    canvas.drawPath(body, paint);
  }

  @override
  bool shouldRepaint(covariant _LiquidProfileIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.filled != filled;
}
