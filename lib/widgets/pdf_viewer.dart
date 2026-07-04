import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';

import '../theme/app_theme.dart';
import 'spinner.dart';

/// Next-gen PDF viewer with built-in drawing & annotation toolbar.
class PdfViewer extends StatefulWidget {
  final String url;
  const PdfViewer({super.key, required this.url});

  @override
  State<PdfViewer> createState() => _PdfViewerState();
}

class _PdfViewerState extends State<PdfViewer> {
  PdfControllerPinch? _controller;
  String? _error;

  // Drawing state
  bool _drawMode = false;
  List<List<Offset>> _strokes = [];
  List<Offset> _currentStroke = [];
  Color _drawColor = const Color(0xFFFF3366); // Neon red default
  double _drawWidth = 4.0;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    try {
      final res = await http.get(
        Uri.parse(widget.url),
        headers: {'ngrok-skip-browser-warning': 'true'},
      );
      if (res.statusCode >= 400) {
        throw Exception('Failed to load PDF (${res.statusCode})');
      }
      final doc = PdfDocument.openData(res.bodyBytes);
      if (!mounted) return;
      setState(() => _controller = PdfControllerPinch(document: doc));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Could not load this document.');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Text(_error!,
            style: const TextStyle(color: AppColors.ink500)),
      );
    }
    if (_controller == null) {
      return const Center(child: Spinner(size: 32));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      children: [
        // Main PDF Viewer
        Positioned.fill(
          child: GestureDetector(
            onPanStart: _drawMode
                ? (details) {
                    setState(() {
                      final box = context.findRenderObject() as RenderBox;
                      final localPos = box.globalToLocal(details.globalPosition);
                      _currentStroke = [localPos];
                      _strokes.add(_currentStroke);
                    });
                  }
                : null,
            onPanUpdate: _drawMode
                ? (details) {
                    setState(() {
                      final box = context.findRenderObject() as RenderBox;
                      final localPos = box.globalToLocal(details.globalPosition);
                      _currentStroke.add(localPos);
                    });
                  }
                : null,
            onPanEnd: _drawMode
                ? (_) {
                    setState(() {
                      _currentStroke = [];
                    });
                  }
                : null,
            child: PdfViewPinch(
              controller: _controller!,
            ),
          ),
        ),

        // Custom painter overlay for drawing
        if (_strokes.isNotEmpty || _currentStroke.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _DrawingPainter(
                  strokes: _strokes,
                  color: _drawColor,
                  strokeWidth: _drawWidth,
                ),
              ),
            ),
          ),

        // Drawing toolbar
        Positioned(
          top: 16,
          right: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xEE1E243A) : Colors.white.withOpacity(0.92),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.12),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(_drawMode ? Icons.edit : Icons.edit_off),
                  color: _drawMode ? Theme.of(context).primaryColor : (isDark ? Colors.white70 : AppColors.ink600),
                  onPressed: () => setState(() => _drawMode = !_drawMode),
                ),

                // Color picker option (Red)
                _colorOption(const Color(0xFFFF3366)),
                _colorOption(const Color(0xFFFFCC00)),
                _colorOption(const Color(0xFF00D4FF)),
                const SizedBox(width: 8),

                // Eraser/Clear option
                IconButton(
                  icon: const Icon(Icons.delete_sweep_rounded),
                  tooltip: 'Clear Annotations',
                  color: isDark ? Colors.white70 : AppColors.ink600,
                  onPressed: () => setState(() {
                    _strokes.clear();
                    _currentStroke.clear();
                  }),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _colorOption(Color color) {
    final isSelected = _drawColor == color;
    return GestureDetector(
      onTap: () => setState(() {
        _drawColor = color;
        _drawMode = true; // Auto-enable pen on color click
      }),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: isSelected
              ? Border.all(color: Colors.white, width: 2)
              : null,
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withOpacity(0.6),
                    blurRadius: 6,
                    spreadRadius: 1,
                  )
                ]
              : null,
        ),
      ),
    );
  }
}

class _DrawingPainter extends CustomPainter {
  final List<List<Offset>> strokes;
  final Color color;
  final double strokeWidth;

  _DrawingPainter({
    required this.strokes,
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      final path = Path();
      path.moveTo(stroke.first.dx, stroke.first.dy);
      for (int i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_DrawingPainter old) =>
      old.strokes != strokes || old.color != color || old.strokeWidth != strokeWidth;
}
