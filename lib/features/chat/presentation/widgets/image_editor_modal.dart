import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';

class DrawnLine {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;

  DrawnLine({required this.points, required this.color, this.strokeWidth = 3.5});
}

class DrawingPainter extends CustomPainter {
  final List<DrawnLine> lines;

  DrawingPainter({required this.lines});

  @override
  void paint(Canvas canvas, Size size) {
    for (final line in lines) {
      if (line.points.length < 2) continue;
      final paint = Paint()
        ..color = line.color
        ..strokeWidth = line.strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      final path = Path();
      path.moveTo(line.points[0].dx, line.points[0].dy);
      for (int i = 1; i < line.points.length; i++) {
        path.lineTo(line.points[i].dx, line.points[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant DrawingPainter oldDelegate) => true;
}

class ImageEditorResult {
  final Uint8List imageBytes;
  final String caption;
  final String filterName;

  ImageEditorResult({
    required this.imageBytes,
    required this.caption,
    required this.filterName,
  });
}

class ImageEditorModal extends StatefulWidget {
  final Uint8List initialImageBytes;

  const ImageEditorModal({super.key, required this.initialImageBytes});

  static Future<ImageEditorResult?> open(BuildContext context, Uint8List imageBytes) {
    return showModalBottomSheet<ImageEditorResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ImageEditorModal(initialImageBytes: imageBytes),
    );
  }

  @override
  State<ImageEditorModal> createState() => _ImageEditorModalState();
}

class _ImageEditorModalState extends State<ImageEditorModal> {
  final TextEditingController _captionController = TextEditingController();
  final List<DrawnLine> _lines = [];
  Color _selectedPenColor = WadiqColors.primaryAmber;
  bool _isDrawingMode = false;
  String _selectedFilter = 'original'; // original, warm, emerald, cyber, mono
  String _selectedCropAspect = 'free'; // free, 1:1, 4:5, 16:9

  final List<Color> _penColors = [
    WadiqColors.primaryAmber,
    Colors.white,
    const Color(0xFFEF4444),
    const Color(0xFF10B981),
    const Color(0xFF38BDF8),
    const Color(0xFFA855F7),
  ];

  ColorFilter? _getColorFilter() {
    switch (_selectedFilter) {
      case 'warm':
        return const ColorFilter.matrix(<double>[
          1.2, 0, 0, 0, 20,
          0, 1.05, 0, 0, 10,
          0, 0, 0.9, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      case 'emerald':
        return const ColorFilter.matrix(<double>[
          0.9, 0, 0, 0, 0,
          0, 1.25, 0, 0, 20,
          0, 0, 1.0, 0, 10,
          0, 0, 0, 1, 0,
        ]);
      case 'cyber':
        return const ColorFilter.matrix(<double>[
          1.1, 0, 0, 0, 30,
          0, 0.9, 0, 0, 0,
          0, 0, 1.4, 0, 40,
          0, 0, 0, 1, 0,
        ]);
      case 'mono':
        return const ColorFilter.matrix(<double>[
          0.33, 0.59, 0.11, 0, 0,
          0.33, 0.59, 0.11, 0, 0,
          0.33, 0.59, 0.11, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      case 'original':
      default:
        return null;
    }
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: MediaQuery.of(context).size.height * 0.94,
      decoration: const BoxDecoration(
        color: Color(0xFF0B0E14),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            // Top Control Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Row(
                    children: [
                      // Toggle Pen / Draw tool
                      IconButton(
                        icon: Icon(
                          _isDrawingMode ? Icons.brush : Icons.brush_outlined,
                          color: _isDrawingMode ? WadiqColors.primaryAmber : Colors.white70,
                        ),
                        onPressed: () => setState(() => _isDrawingMode = !_isDrawingMode),
                      ),
                      // Undo Pen
                      if (_lines.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.undo_rounded, color: Colors.white70),
                          onPressed: () => setState(() => _lines.removeLast()),
                        ),
                    ],
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: WadiqColors.primaryAmber,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text("إرسال", style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: () {
                      Navigator.pop(
                        context,
                        ImageEditorResult(
                          imageBytes: widget.initialImageBytes,
                          caption: _captionController.text.trim(),
                          filterName: _selectedFilter,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            // Pen Color Palette when drawing mode active
            if (_isDrawingMode)
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: _penColors.map((c) {
                    final isSel = _selectedPenColor == c;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedPenColor = c),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        width: isSel ? 32 : 24,
                        height: isSel ? 32 : 24,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSel ? Colors.white : Colors.transparent,
                            width: 2.5,
                          ),
                          boxShadow: isSel
                              ? [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 8)]
                              : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

            // Image Preview Area with interactive Drawing Canvas
            Expanded(
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: _selectedCropAspect == '1:1'
                        ? 1.0
                        : _selectedCropAspect == '4:5'
                            ? 0.8
                            : _selectedCropAspect == '16:9'
                                ? 16 / 9
                                : 1.0,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Filtered Image
                        ColorFiltered(
                          colorFilter: _getColorFilter() ??
                              const ColorFilter.mode(Colors.transparent, BlendMode.dst),
                          child: Image.memory(
                            widget.initialImageBytes,
                            fit: BoxFit.cover,
                          ),
                        ),

                        // Drawing Canvas
                        if (_isDrawingMode)
                          GestureDetector(
                            onPanStart: (details) {
                              setState(() {
                                _lines.add(
                                  DrawnLine(
                                    points: [details.localPosition],
                                    color: _selectedPenColor,
                                  ),
                                );
                              });
                            },
                            onPanUpdate: (details) {
                              setState(() {
                                if (_lines.isNotEmpty) {
                                  _lines.last.points.add(details.localPosition);
                                }
                              });
                            },
                            child: CustomPaint(
                              painter: DrawingPainter(lines: _lines),
                              size: Size.infinite,
                            ),
                          )
                        else
                          CustomPaint(
                            painter: DrawingPainter(lines: _lines),
                            size: Size.infinite,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Aspect Ratio (Crop) Selector
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildChip('حر', 'free', Icons.crop_free_rounded),
                  _buildChip('1:1 مربع', '1:1', Icons.crop_square_rounded),
                  _buildChip('4:5 عمودي', '4:5', Icons.crop_portrait_rounded),
                  _buildChip('16:9 عريض', '16:9', Icons.crop_16_9_rounded),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // Color Filters Bar
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _buildFilterTab('أصلي', 'original'),
                  _buildFilterTab('عنبر دافئ', 'warm'),
                  _buildFilterTab('زمردي نقي', 'emerald'),
                  _buildFilterTab('نيون كوني', 'cyber'),
                  _buildFilterTab('أبيض وأسود', 'mono'),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Caption Text Input Bar
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF161C24),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.add_comment_outlined, color: WadiqColors.textMuted, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _captionController,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: const InputDecoration(
                          hintText: "إضافة شرح أو تعليق للصورة...",
                          hintStyle: TextStyle(color: Colors.white54, fontSize: 13),
                          border: InputBorder.none,
                          isDense: true,
                        ),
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

  Widget _buildChip(String label, String value, IconData icon) {
    final isSel = _selectedCropAspect == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedCropAspect = value),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSel ? WadiqColors.primaryAmber.withValues(alpha: 0.2) : const Color(0xFF161C24),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSel ? WadiqColors.primaryAmber : WadiqColors.surfaceBorder,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isSel ? WadiqColors.primaryAmber : Colors.white70),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: isSel ? WadiqColors.primaryAmber : Colors.white70,
                fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterTab(String label, String value) {
    final isSel = _selectedFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = value),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSel ? WadiqColors.primaryAmber : const Color(0xFF161C24),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSel ? WadiqColors.primaryAmber : WadiqColors.surfaceBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
            color: isSel ? Colors.black : Colors.white,
          ),
        ),
      ),
    );
  }
}
