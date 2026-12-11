import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/screen_security_service.dart';

/// Wraps sensitive media (Reels, Post Videos/Images, Chat Media) to blur/hide content
/// immediately when screen capture, recording, or app-switcher preview is detected.
class ProtectedMediaGuard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onCaptureDetected;
  final BorderRadius? borderRadius;

  const ProtectedMediaGuard({
    super.key,
    required this.child,
    this.onCaptureDetected,
    this.borderRadius,
  });

  @override
  State<ProtectedMediaGuard> createState() => _ProtectedMediaGuardState();
}

class _ProtectedMediaGuardState extends State<ProtectedMediaGuard> {
  bool _wasHidden = false;

  @override
  void initState() {
    super.initState();
    ScreenSecurityService.instance.addListener(_onSecurityChanged);
  }

  @override
  void dispose() {
    ScreenSecurityService.instance.removeListener(_onSecurityChanged);
    super.dispose();
  }

  void _onSecurityChanged() {
    final hidden = ScreenSecurityService.instance.shouldHideContent;
    if (hidden && !_wasHidden) {
      widget.onCaptureDetected?.call();
    }
    _wasHidden = hidden;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final hidden = ScreenSecurityService.instance.shouldHideContent;
    final content = Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (hidden)
          Positioned.fill(
            child: ClipRRect(
              borderRadius: widget.borderRadius ?? BorderRadius.zero,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  color: Colors.black.withValues(alpha: 0.78),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(16),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shield_rounded, color: Color(0xFF6BA683), size: 38),
                      SizedBox(height: 10),
                      Text(
                        'محتوى محمي — تم إيقاف العرض أثناء محاولة التصوير أو تسجيل الشاشة',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    if (widget.borderRadius != null) {
      return ClipRRect(
        borderRadius: widget.borderRadius!,
        child: content,
      );
    }
    return content;
  }
}
