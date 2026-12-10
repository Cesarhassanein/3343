import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../theme/wadiq_colors.dart';
import '../services/wadiq_api_service.dart';

class WadiqAvatar extends StatelessWidget {
  final String? avatarUrl;
  final String fallbackInitial;
  final double radius;
  final double? fontSize;
  final Border? border;
  final bool showGlassRing;
  final VoidCallback? onTap;

  const WadiqAvatar({
    super.key,
    required this.avatarUrl,
    required this.fallbackInitial,
    this.radius = 20,
    this.fontSize,
    this.border,
    this.showGlassRing = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cleanUrl = avatarUrl?.trim();
    final hasValidUrl = cleanUrl != null && cleanUrl.isNotEmpty && cleanUrl.toLowerCase() != 'null';
    final initial = fallbackInitial.trim().isNotEmpty ? fallbackInitial.trim().substring(0, 1).toUpperCase() : 'و';
    final effectiveFontSize = fontSize ?? (radius * 0.9);

    Widget avatarCore;
    if (hasValidUrl) {
      if (cleanUrl.startsWith('data:image')) {
        Uint8List? decoded;
        try {
          final comma = cleanUrl.indexOf(',');
          final b64 = comma != -1 ? cleanUrl.substring(comma + 1) : cleanUrl;
          decoded = base64Decode(b64);
        } catch (_) {}
        if (decoded != null) {
          avatarCore = ClipOval(
            child: Image.memory(
              decoded,
              width: radius * 2,
              height: radius * 2,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => _buildFallback(initial, effectiveFontSize),
            ),
          );
        } else {
          avatarCore = _buildFallback(initial, effectiveFontSize);
        }
      } else if (cleanUrl.startsWith('assets/')) {
        avatarCore = ClipOval(
          child: Image.asset(
            cleanUrl,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => _buildFallback(initial, effectiveFontSize),
          ),
        );
      } else {
        final fullUrl = WadiqApiService.instance.getMediaUrl(cleanUrl);
        avatarCore = ClipOval(
          child: Image.network(
            fullUrl,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            errorBuilder: (context, error, stackTrace) => _buildFallback(initial, effectiveFontSize),
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Container(
                width: radius * 2,
                height: radius * 2,
                color: WadiqColors.elevatedSurface,
                child: const Center(
                  child: SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      valueColor: AlwaysStoppedAnimation<Color>(WadiqColors.primaryAmber),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      }
    } else {
      avatarCore = _buildFallback(initial, effectiveFontSize);
    }

    Widget framed = Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: border,
      ),
      child: avatarCore,
    );

    if (showGlassRing) {
      framed = Container(
        padding: const EdgeInsets.all(3.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF132230).withValues(alpha: 0.55),
          border: border ??
              Border.all(
                color: const Color(0xFF7CB89D),
                width: 1.8,
              ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF6BA683).withValues(alpha: 0.35),
              blurRadius: 8,
              spreadRadius: 0.5,
            ),
          ],
        ),
        child: Container(
          width: radius * 2,
          height: radius * 2,
          decoration: const BoxDecoration(shape: BoxShape.circle),
          child: avatarCore,
        ),
      );
    }

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: framed,
        ),
      );
    }
    return framed;
  }

  Widget _buildFallback(String initial, double effectiveFontSize) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: const BoxDecoration(
        gradient: WadiqColors.amberGradient,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            fontSize: effectiveFontSize,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
