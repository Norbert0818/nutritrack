import '../../../core/ui/app_theme.dart';
import '../../../core/l10n/account_strings.dart';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../data/models/models.dart';

class WeightChart extends StatelessWidget {
  final List<WeightLogEntry> entries;
  final double? targetWeightKg;
  final String lang;

  const WeightChart({
    super.key,
    required this.entries,
    required this.targetWeightKg,
    this.lang = 'en',
  });

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: NutriColors.raised,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          accountText(
            lang,
            'No weight entries yet. Tap "Log weight" to start tracking.',
            'Még nincs súlybejegyzés. A „Súly rögzítése” gombbal kezdheted el.',
            'Nu există încă înregistrări. Apasă „Înregistrează greutatea” pentru a începe.',
          ),
          style: TextStyle(color: NutriColors.muted, fontSize: 13),
        ),
      );
    }

    final recent = entries.length > 14
        ? entries.sublist(entries.length - 14)
        : entries;

    return SizedBox(
      height: 165,
      width: double.infinity,
      child: CustomPaint(
        painter: _WeightChartPainter(
          entries: recent,
          targetWeightKg: targetWeightKg,
        ),
      ),
    );
  }
}

class _WeightChartPainter extends CustomPainter {
  final List<WeightLogEntry> entries;
  final double? targetWeightKg;

  _WeightChartPainter({required this.entries, required this.targetWeightKg});

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 38.0;
    const rightPad = 14.0;
    const topPad = 16.0;
    const bottomPad = 24.0;

    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;
    if (chartW <= 0 || chartH <= 0) return;

    final weights = entries.map((e) => e.weightKg).toList();
    final rawMin = targetWeightKg == null
        ? weights.reduce(min)
        : min(weights.reduce(min), targetWeightKg!);
    final rawMax = targetWeightKg == null
        ? weights.reduce(max)
        : max(weights.reduce(max), targetWeightKg!);
    final minVal = (rawMin - 1.5).floorToDouble();
    final maxVal = (rawMax + 1.5).ceilToDouble();
    final span = (maxVal - minVal).clamp(1.0, 200.0);

    double yFor(double w) => topPad + chartH * (1.0 - (w - minVal) / span);
    double xFor(int i) => entries.length == 1
        ? leftPad + chartW / 2
        : leftPad + (chartW * i / (entries.length - 1));

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;

    for (final val in [minVal, (minVal + maxVal) / 2, maxVal]) {
      final y = yFor(val);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + chartW, y),
        gridPaint,
      );
      _drawText(
        canvas,
        val.toStringAsFixed(0),
        Offset(4, y - 6),
        NutriColors.muted,
        10,
      );
    }

    if (targetWeightKg != null) {
      final targetY = yFor(targetWeightKg!);
      final targetPaint = Paint()
        ..color = NutriColors.secondary.withValues(alpha: 0.65)
        ..strokeWidth = 1.4;
      for (double x = leftPad; x < leftPad + chartW; x += 8) {
        canvas.drawLine(
          Offset(x, targetY),
          Offset(min(x + 4, leftPad + chartW), targetY),
          targetPaint,
        );
      }
    }

    if (entries.length > 1) {
      final areaPath = Path()..moveTo(xFor(0), topPad + chartH);
      for (int i = 0; i < entries.length; i++) {
        areaPath.lineTo(xFor(i), yFor(entries[i].weightKg));
      }
      areaPath.lineTo(xFor(entries.length - 1), topPad + chartH);
      areaPath.close();

      final areaPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            NutriColors.primary.withValues(alpha: 0.28),
            NutriColors.primary.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH));
      canvas.drawPath(areaPath, areaPaint);
    }

    final linePaint = Paint()
      ..color = NutriColors.primary
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    for (int i = 0; i < entries.length; i++) {
      final pt = Offset(xFor(i), yFor(entries[i].weightKg));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.drawPath(path, linePaint);

    final dotFill = Paint()..color = NutriColors.primary;
    final dotStroke = Paint()
      ..color = NutriColors.surface
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < entries.length; i++) {
      final pt = Offset(xFor(i), yFor(entries[i].weightKg));
      canvas.drawCircle(pt, 4.2, dotFill);
      canvas.drawCircle(pt, 4.2, dotStroke);

      if (i == 0 || i == entries.length - 1 || entries.length <= 5) {
        final shortDate = entries[i].logDate.length >= 10
            ? entries[i].logDate.substring(5)
            : entries[i].logDate;
        _drawText(
          canvas,
          shortDate,
          Offset(pt.dx - 14, topPad + chartH + 6),
          NutriColors.muted,
          10,
        );
      }
    }
  }

  void _drawText(
      Canvas canvas,
      String text,
      Offset offset,
      Color color,
      double fontSize,
      ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _WeightChartPainter oldDelegate) =>
      oldDelegate.entries != entries ||
          oldDelegate.targetWeightKg != targetWeightKg;
}
