import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';

/// Next-gen custom painted bar chart showing study hours.
class StudyHoursBarChart extends StatelessWidget {
  final List<double> hours; // 7 days of hours
  const StudyHoursBarChart({super.key, required this.hours});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final maxVal = hours.isEmpty ? 10.0 : hours.reduce((a, b) => a > b ? a : b).clamp(5.0, 24.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Weekly Study Focus',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            Text(
              'Total: ${hours.reduce((a, b) => a + b).toStringAsFixed(1)} hrs',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: const Color(0xFF6366F1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 150,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(7, (i) {
              final val = i < hours.length ? hours[i] : 0.0;
              final pct = (val / maxVal).clamp(0.02, 1.0);
              final dayName = ['M', 'T', 'W', 'T', 'F', 'S', 'S'][i];

              return Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (ctx, bc) {
                          return Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              heightFactor: pct,
                              widthFactor: 0.45,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [
                                      Color(0xFF6366F1),
                                      Color(0xFF00D4FF),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF6366F1).withOpacity(0.25),
                                      blurRadius: 6,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      dayName,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isDark ? const Color(0xFF94A3B8) : AppColors.ink500,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

/// Custom painted smooth progress line chart showing performance growth.
class ProgressLineChart extends StatelessWidget {
  final List<double> dataPoints; // Values between 0 and 100
  const ProgressLineChart({super.key, required this.dataPoints});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Course Progress Trend',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 15,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 150,
          width: double.infinity,
          child: CustomPaint(
            painter: _LineChartPainter(dataPoints, isDark),
          ),
        ),
      ],
    );
  }
}

class _LineChartPainter extends CustomPainter {
  final List<double> points;
  final bool isDark;
  _LineChartPainter(this.points, this.isDark);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final paint = Paint()
      ..color = const Color(0xFF6366F1)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final fillPaint = Paint()
      ..style = PaintingStyle.fill;

    final gridPaint = Paint()
      ..color = isDark ? Colors.white.withOpacity(0.07) : Colors.black.withOpacity(0.05)
      ..strokeWidth = 1.0;

    // Draw horizontal grid lines
    const gridLines = 4;
    for (int i = 0; i <= gridLines; i++) {
      final y = size.height * (i / gridLines);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final double stepX = size.width / (points.length - 1);
    final path = Path();
    final fillPath = Path();

    double getX(int i) => i * stepX;
    double getY(int i) {
      final val = points[i].clamp(0.0, 100.0);
      return size.height - (size.height * (val / 100.0));
    }

    path.moveTo(getX(0), getY(0));
    fillPath.moveTo(getX(0), size.height);
    fillPath.lineTo(getX(0), getY(0));

    // Smooth spline interpolation
    for (int i = 0; i < points.length - 1; i++) {
      final x1 = getX(i);
      final y1 = getY(i);
      final x2 = getX(i + 1);
      final y2 = getY(i + 1);

      final cx = (x1 + x2) / 2;
      path.cubicTo(cx, y1, cx, y2, x2, y2);
      fillPath.cubicTo(cx, y1, cx, y2, x2, y2);
    }

    fillPath.lineTo(getX(points.length - 1), size.height);
    fillPath.close();

    // Paint background area gradient under curve
    final gradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        const Color(0xFF6366F1).withOpacity(0.22),
        const Color(0xFF6366F1).withOpacity(0.00),
      ],
    );
    fillPaint.shader = gradient.createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    // Draw main path line
    canvas.drawPath(path, paint);

    // Draw active point circle at the last index
    final lastX = getX(points.length - 1);
    final lastY = getY(points.length - 1);

    canvas.drawCircle(
      Offset(lastX, lastY),
      7,
      Paint()..color = const Color(0xFF00D4FF),
    );
    canvas.drawCircle(
      Offset(lastX, lastY),
      3.5,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_LineChartPainter old) =>
      old.points != points || old.isDark != isDark;
}
