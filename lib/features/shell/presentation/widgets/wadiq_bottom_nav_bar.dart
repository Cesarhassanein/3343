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

    return Directionality(
      // Exact visual order from screenshot: [🏠 الرئيسية]   🔍   💬   👤
      textDirection: TextDirection.ltr,
      child: Container(
        color: Colors.transparent,
        padding: EdgeInsets.fromLTRB(
          10,
          0,
          10,
          bottomInset > 0 ? bottomInset + 4 : 10,
        ),
        child: SizedBox(
          height: 66,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              const h = 66.0;
              final clipper = _LiquidGlassNavClipper(
                activeIndex: activeIdx,
                itemCount: 4,
              );

              return Stack(
                children: [
                  // Soft outer drop shadow beneath the liquid-glass bar
                  CustomPaint(
                    size: Size(w, h),
                    painter: _LiquidGlassShadowPainter(
                      path: clipper.getClip(Size(w, h)),
                    ),
                  ),

                  // Frosted blurred glass body clipped to the organic liquid shape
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
                                    Colors.white.withValues(alpha: 0.18),
                                    Colors.white.withValues(alpha: 0.08),
                                  ]
                                : [
                                    Colors.white.withValues(alpha: 0.65),
                                    Colors.white.withValues(alpha: 0.42),
                                  ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Specular glass rim around the liquid shape
                  IgnorePointer(
                    child: CustomPaint(
                      size: Size(w, h),
                      painter: _LiquidGlassBorderPainter(
                        path: clipper.getClip(Size(w, h)),
                        color: dark
                            ? Colors.white.withValues(alpha: 0.44)
                            : const Color(0xFF628E7A).withValues(alpha: 0.42),
                      ),
                    ),
                  ),

                  // 4 interactive tabs aligned inside exact flex slots
                  SizedBox(
                    width: w,
                    height: h,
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
                ],
              );
            },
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
    final color = dark ? Colors.white : const Color(0xFF111827);

    if (isSelected) {
      return GestureDetector(
        onTap: () => onTabSelected(index),
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.all(6),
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
                        Colors.white.withValues(alpha: 0.85),
                        Colors.white.withValues(alpha: 0.55),
                      ],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: dark
                    ? Colors.white.withValues(alpha: 0.55)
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
        padding: const EdgeInsets.only(top: 7),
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

/// Smooth organic silhouette matching the zoomed Liquid-Glass tab bar:
/// Taller rounded capsule around the active tab tapering gently via a
/// concave bridge into the lower frosted bar across the remaining 3 icons.
class _LiquidGlassNavClipper extends CustomClipper<Path> {
  final int activeIndex;
  final int itemCount;

  _LiquidGlassNavClipper({
    required this.activeIndex,
    required this.itemCount,
  });

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    const totalFlex = 22.0 + 12.0 * 3; // 58.0

    double slotLeft = 0;
    for (int i = 0; i < activeIndex; i++) {
      slotLeft += (12.0 / totalFlex) * w;
    }
    final slotWidth = (22.0 / totalFlex) * w;
    final slotRight = slotLeft + slotWidth;

    const topActive = 2.0;
    const topRest = 10.0;
    const bottomY = 2.0; // Inset from bottom of h
    final b = h - bottomY;

    final path = Path();

    if (activeIndex == 0) {
      // Active dome on the left edge (exact match to screenshot)
      const rLeft = 30.0;
      const rRight = 27.0;
      final domeEnd = slotRight - 2.0;

      path.moveTo(rLeft, topActive);
      // Top of active dome -> dip via smooth S-curve into lower bar
      path.lineTo((domeEnd - 14).clamp(rLeft, domeEnd), topActive);
      path.cubicTo(
        domeEnd + 2, topActive,
        domeEnd + 4, topRest,
        (domeEnd + 18).clamp(domeEnd, w - rRight), topRest,
      );
      // Flat top across the 3 unselected icons
      path.lineTo(w - rRight, topRest);
      // Right rounded end
      path.arcToPoint(
        Offset(w - rRight, b),
        radius: const Radius.circular(rRight),
        clockwise: true,
      );
      // Smooth continuous bottom edge
      path.lineTo(rLeft, b);
      // Left rounded end around active dome
      path.arcToPoint(
        const Offset(rLeft, topActive),
        radius: const Radius.circular(rLeft),
        clockwise: true,
      );
    } else if (activeIndex == itemCount - 1) {
      // Active dome on the right edge
      const rRight = 30.0;
      const rLeft = 27.0;
      final domeStart = slotLeft + 2.0;

      path.moveTo(rLeft, topRest);
      path.lineTo((domeStart - 18).clamp(rLeft, domeStart), topRest);
      path.cubicTo(
        domeStart - 4, topRest,
        domeStart - 2, topActive,
        (domeStart + 14).clamp(domeStart, w - rRight), topActive,
      );
      path.lineTo(w - rRight, topActive);
      path.arcToPoint(
        Offset(w - rRight, b),
        radius: const Radius.circular(rRight),
        clockwise: true,
      );
      path.lineTo(rLeft, b);
      path.arcToPoint(
        const Offset(rLeft, topRest),
        radius: const Radius.circular(rLeft),
        clockwise: true,
      );
    } else {
      // Active dome in a middle slot
      const rEnd = 27.0;
      final domeStart = slotLeft + 2.0;
      final domeEnd = slotRight - 2.0;

      path.moveTo(rEnd, topRest);
      path.lineTo((domeStart - 14).clamp(rEnd, domeStart), topRest);
      path.cubicTo(
        domeStart - 2, topRest,
        domeStart, topActive,
        domeStart + 12, topActive,
      );
      path.lineTo(domeEnd - 12, topActive);
      path.cubicTo(
        domeEnd, topActive,
        domeEnd + 2, topRest,
        (domeEnd + 14).clamp(domeEnd, w - rEnd), topRest,
      );
      path.lineTo(w - rEnd, topRest);
      path.arcToPoint(
        Offset(w - rEnd, b),
        radius: const Radius.circular(rEnd),
        clockwise: true,
      );
      path.lineTo(rEnd, b);
      path.arcToPoint(
        const Offset(rEnd, topRest),
        radius: const Radius.circular(rEnd),
        clockwise: true,
      );
    }

    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _LiquidGlassNavClipper oldClipper) =>
      oldClipper.activeIndex != activeIndex || oldClipper.itemCount != itemCount;
}

class _LiquidGlassShadowPainter extends CustomPainter {
  final Path path;
  _LiquidGlassShadowPainter({required this.path});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.35), 10, true);
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassShadowPainter oldDelegate) => true;
}

class _LiquidGlassBorderPainter extends CustomPainter {
  final Path path;
  final Color color;
  _LiquidGlassBorderPainter({required this.path, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassBorderPainter oldDelegate) =>
      oldDelegate.color != color;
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

/// Rounded speech bubble outline with two small inner lines (exact match to screenshot).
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

/// Clean closed rounded person outline (exact match to screenshot).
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
