import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class InstagramCropPreset {
  final String id;
  final String label;
  final String ratioText;
  final int targetWidth;
  final int targetHeight;

  const InstagramCropPreset({
    required this.id,
    required this.label,
    required this.ratioText,
    required this.targetWidth,
    required this.targetHeight,
  });

  double get aspectRatio => targetWidth / targetHeight;
}

const List<InstagramCropPreset> kInstagramCropPresets = [
  InstagramCropPreset(
    id: 'square',
    label: 'مربع',
    ratioText: '1:1',
    targetWidth: 1080,
    targetHeight: 1080,
  ),
  InstagramCropPreset(
    id: 'portrait_4_5',
    label: 'عمودي',
    ratioText: '4:5',
    targetWidth: 1080,
    targetHeight: 1350,
  ),
  InstagramCropPreset(
    id: 'portrait_3_4',
    label: 'عمودي',
    ratioText: '3:4',
    targetWidth: 1080,
    targetHeight: 1440,
  ),
  InstagramCropPreset(
    id: 'landscape',
    label: 'أفقي',
    ratioText: '1.91:1',
    targetWidth: 1080,
    targetHeight: 566,
  ),
];

class InstagramCropResult {
  final Uint8List bytes;
  final InstagramCropPreset preset;

  const InstagramCropResult({
    required this.bytes,
    required this.preset,
  });
}

class InstagramImageCropperScreen extends StatefulWidget {
  final Uint8List imageBytes;
  final InstagramCropPreset initialPreset;

  const InstagramImageCropperScreen({
    super.key,
    required this.imageBytes,
    InstagramCropPreset? initialPreset,
  }) : initialPreset = initialPreset ??
            const InstagramCropPreset(
              id: 'portrait_4_5',
              label: 'عمودي',
              ratioText: '4:5',
              targetWidth: 1080,
              targetHeight: 1350,
            );

  @override
  State<InstagramImageCropperScreen> createState() => _InstagramImageCropperScreenState();
}

class _InstagramImageCropperScreenState extends State<InstagramImageCropperScreen> {
  static const Color _bgGreen = Color(0xFF0C1D1D);
  static const Color _cardGreen = Color(0xFF0D2321);
  static const Color _accentGreen = Color(0xFF109F6B);

  ui.Image? _decodedImage;
  late InstagramCropPreset _selectedPreset;
  double _scale = 1.0;
  double _startScale = 1.0;
  Offset _offset = Offset.zero;
  Offset _startFocal = Offset.zero;
  Offset _startOffset = Offset.zero;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _selectedPreset = widget.initialPreset;
    _decode();
  }

  Future<void> _decode() async {
    final codec = await ui.instantiateImageCodec(widget.imageBytes);
    final frame = await codec.getNextFrame();
    if (!mounted) return;
    setState(() {
      _decodedImage = frame.image;
    });
  }

  void _selectPreset(InstagramCropPreset preset) {
    setState(() {
      _selectedPreset = preset;
      _scale = 1.0;
      _offset = Offset.zero;
    });
  }

  void _resetTransform() {
    setState(() {
      _scale = 1.0;
      _offset = Offset.zero;
    });
  }

  Future<void> _applyCrop(Size frameSize) async {
    final img = _decodedImage;
    if (img == null || _exporting) return;

    setState(() => _exporting = true);
    try {
      final targetW = _selectedPreset.targetWidth;
      final targetH = _selectedPreset.targetHeight;

      final imgW = img.width.toDouble();
      final imgH = img.height.toDouble();
      final baseScale = math.min(frameSize.width / imgW, frameSize.height / imgH);
      final totalDisplayScale = baseScale * _scale;
      final outScale = targetW / frameSize.width;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, targetW.toDouble(), targetH.toDouble()),
      );

      // Fill background with deep app green so any contain margins stay seamless
      canvas.drawRect(
        Rect.fromLTWH(0, 0, targetW.toDouble(), targetH.toDouble()),
        Paint()..color = _cardGreen,
      );

      final centerX = (frameSize.width / 2 + _offset.dx) * outScale;
      final centerY = (frameSize.height / 2 + _offset.dy) * outScale;
      final drawW = imgW * totalDisplayScale * outScale;
      final drawH = imgH * totalDisplayScale * outScale;

      final dstRect = Rect.fromCenter(
        center: Offset(centerX, centerY),
        width: drawW,
        height: drawH,
      );
      final srcRect = Rect.fromLTWH(0, 0, imgW, imgH);

      canvas.drawImageRect(
        img,
        srcRect,
        dstRect,
        Paint()..filterQuality = FilterQuality.high,
      );

      final picture = recorder.endRecording();
      final outImage = await picture.toImage(targetW, targetH);
      final byteData = await outImage.toByteData(format: ui.ImageByteFormat.png);
      outImage.dispose();

      if (byteData == null || !mounted) return;
      final resultBytes = byteData.buffer.asUint8List();
      Navigator.pop(
        context,
        InstagramCropResult(bytes: resultBytes, preset: _selectedPreset),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تعذر قص الصورة: $e'),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Size currentFrameSize = const Size(300, 375);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgGreen,
        appBar: AppBar(
          backgroundColor: _cardGreen,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            'قص الصورة (${_selectedPreset.targetWidth}×${_selectedPreset.targetHeight})',
            style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
          actions: [
            TextButton(
              onPressed: _exporting ? null : () => _applyCrop(currentFrameSize),
              child: _exporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: _accentGreen),
                    )
                  : const Text(
                      'تطبيق',
                      style: TextStyle(color: _accentGreen, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
        body: Column(
          children: [
            // Interactive Crop Viewport
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxW = constraints.maxWidth - 28;
                  final maxH = constraints.maxHeight - 24;
                  final ratio = _selectedPreset.aspectRatio;

                  double frameW = maxW;
                  double frameH = frameW / ratio;
                  if (frameH > maxH) {
                    frameH = maxH;
                    frameW = frameH * ratio;
                  }
                  currentFrameSize = Size(frameW, frameH);

                  final img = _decodedImage;
                  if (img == null) {
                    return const Center(child: CircularProgressIndicator(color: _accentGreen));
                  }

                  final imgW = img.width.toDouble();
                  final imgH = img.height.toDouble();
                  final baseScale = math.min(frameW / imgW, frameH / imgH);
                  final dispW = imgW * baseScale * _scale;
                  final dispH = imgH * baseScale * _scale;

                  return Center(
                    child: Container(
                      width: frameW,
                      height: frameH,
                      decoration: BoxDecoration(
                        color: _cardGreen,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _accentGreen, width: 1.6),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onScaleStart: (details) {
                            _startScale = _scale;
                            _startFocal = details.focalPoint;
                            _startOffset = _offset;
                          },
                          onScaleUpdate: (details) {
                            setState(() {
                              _scale = (_startScale * details.scale).clamp(1.0, 4.0);
                              final delta = details.focalPoint - _startFocal;
                              _offset = _startOffset + delta;
                            });
                          },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Positioned(
                                left: (frameW - dispW) / 2 + _offset.dx,
                                top: (frameH - dispH) / 2 + _offset.dy,
                                width: dispW,
                                height: dispH,
                                child: RawImage(
                                  image: img,
                                  fit: BoxFit.fill,
                                ),
                              ),
                              // Subtle 3x3 rule-of-thirds crop grid
                              IgnorePointer(
                                child: CustomPaint(
                                  painter: _CropGridPainter(
                                    color: Colors.white.withValues(alpha: 0.25),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Controls Panel (Zoom + Instagram Presets)
            Container(
              color: _cardGreen,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.zoom_out_rounded, color: Colors.white70, size: 20),
                        Expanded(
                          child: Slider(
                            value: _scale,
                            min: 1.0,
                            max: 4.0,
                            activeColor: _accentGreen,
                            inactiveColor: Colors.white24,
                            onChanged: (v) => setState(() => _scale = v),
                          ),
                        ),
                        const Icon(Icons.zoom_in_rounded, color: Colors.white70, size: 20),
                        const SizedBox(width: 6),
                        TextButton(
                          onPressed: _resetTransform,
                          child: const Text('إعادة ضبط', style: TextStyle(color: _accentGreen, fontSize: 12.5)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: kInstagramCropPresets.map((preset) {
                          final selected = preset.id == _selectedPreset.id;
                          return Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: ChoiceChip(
                              selected: selected,
                              onSelected: (_) => _selectPreset(preset),
                              selectedColor: _accentGreen,
                              backgroundColor: _bgGreen,
                              side: BorderSide(
                                color: selected ? _accentGreen : Colors.white24,
                              ),
                              label: Text(
                                '${preset.label} ${preset.ratioText} (${preset.targetWidth}×${preset.targetHeight})',
                                style: TextStyle(
                                  color: selected ? Colors.white : Colors.white70,
                                  fontSize: 12,
                                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CropGridPainter extends CustomPainter {
  final Color color;
  _CropGridPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.7;

    final w = size.width;
    final h = size.height;
    canvas.drawLine(Offset(w / 3, 0), Offset(w / 3, h), paint);
    canvas.drawLine(Offset(2 * w / 3, 0), Offset(2 * w / 3, h), paint);
    canvas.drawLine(Offset(0, h / 3), Offset(w, h / 3), paint);
    canvas.drawLine(Offset(0, 2 * h / 3), Offset(w, 2 * h / 3), paint);
  }

  @override
  bool shouldRepaint(covariant _CropGridPainter oldDelegate) => oldDelegate.color != color;
}
