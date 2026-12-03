import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/lab_challenge.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Colors for reference complexity curves O(n), O(n²), and O(n³).
const _referenceColors = {
  1: ProgressStyle.green,
  2: Color(0xFF7C3AED),
  3: Color(0xFFBE185D),
};

/// Colors for the student's curve and the optimal reference curve.
abstract final class LabChartColors {
  static const student = TrailStyle.accent;
  static const optimal = ProgressStyle.blue;
}

/// Round top bound and step size for the y-axis: smallest top `>= maxVal`
/// with 3 to 6 grid lines and step `1, 2, 2.5, or 5 * 10^k` (largest step on
/// ties).
(int top, int step) computeChartScale(num maxVal) {
  final target = math.max(maxVal, 1);
  (int, int)? best;
  for (var k = 0; k < 12; k++) {
    for (final m in const [10, 20, 25, 50]) {
      if (k == 0 && m == 25) continue; // 2.5 is not an integer.
      final step = m * math.pow(10, k) ~/ 10;
      final lines = math.max((target / step).ceil(), 3);
      if (lines > 6) continue;
      final top = step * lines;
      if (best == null ||
          top < best.$1 ||
          (top == best.$1 && step > best.$2)) {
        best = (top, step);
      }
    }
  }
  return best!;
}

/// Formats `"30"` for large ratios and `"2,5"` for small ratios.
String _formatFactor(double f) =>
    f >= 10 ? '${f.round()}' : f.toStringAsFixed(1).replaceAll('.', ',');

/// A measured complexity curve drawn at true linear scale.
class LabChartCurve {
  final String name;
  final Color color;

  /// Measured points, ordered from smallest to largest `n`.
  final List<LabComplexityPoint> measured;

  const LabChartCurve._(this.name, this.color, this.measured);

  /// Plotted `(n, operations)` pairs.
  List<(int, double)> get drawn => [
    for (final p in measured) (p.n, p.operations.toDouble()),
  ];
}

/// Growth chart shared across all challenges and views (optimal solution and
/// student analysis), plotted in real operation counts:
/// - x: input size `n` from 0 to `nMax`; y: real operations from 0 to just above
///   the highest measured value (no distortion).
/// - Reference curves O(n), O(n²) (and O(n³) if needed) anchor at the optimal
///   solution's first measured point and grow proportionally. Any curve that
///   exceeds `top` is clipped at the top border with "continua subindo" ([exitN]).
class LabChartModel {
  final int nMax;

  /// First measured point of the optimal solution: anchor for reference curves.
  final int startN;
  final double startOps;

  /// Highest measured value across all curves.
  final int peak;
  final int top;
  final int step;

  /// Measured curves, with the student's curve first (when present).
  final List<LabChartCurve> curves;

  /// Exponents of the dashed reference curves.
  final List<int> references;

  const LabChartModel._(
    this.nMax,
    this.startN,
    this.startOps,
    this.peak,
    this.top,
    this.step,
    this.curves,
    this.references,
  );

  factory LabChartModel.of(
    List<LabComplexityPoint> optimal, [
    List<LabComplexityPoint>? student,
  ]) {
    final studentPoints =
        student != null && student.length >= 2 ? student : null;
    final peak = [
      ...optimal,
      ...?studentPoints,
    ].map((p) => p.operations).reduce(math.max);
    final curves = [
      if (studentPoints != null)
        LabChartCurve._(
          'Seu algoritmo',
          LabChartColors.student,
          studentPoints,
        ),
      LabChartCurve._('Solução ótima', LabChartColors.optimal, optimal),
    ];
    final needsCubic = curves.any((c) => estimateExponent(c.measured) >= 3);
    final (top, step) = computeChartScale(peak * 1.05);
    return LabChartModel._(
      optimal.last.n,
      optimal.first.n,
      math.max(optimal.first.operations, 1).toDouble(),
      peak,
      top,
      step,
      curves,
      [1, 2, if (needsCubic) 3],
    );
  }

  /// X-axis ticks: 0, 1/4, 1/2, 3/4, and `nMax`.
  List<int> get xTicks => [for (var t = 0; t <= 4; t++) (nMax * t / 4).round()];

  /// Y-axis ticks: from 0 to `top` in increments of `step`.
  List<int> get yTicks => [for (var v = 0; v <= top; v += step) v];

  /// Value at `n` for reference `O(n^e)`, anchored at `([startN], [startOps])`.
  double reference(int e, num n) =>
      startOps * math.pow(n / startN, e).toDouble();

  /// `n` where reference `O(n^e)` reaches `top`, or null if it stays within
  /// the chart bounds.
  double? exitN(int e) => reference(e, nMax) <= top
      ? null
      : startN * math.pow(top / startOps, 1 / e).toDouble();

  /// Ratio of student operations to optimal operations at `nMax` (null if no
  /// student curve).
  double? get ratio => curves.length < 2
      ? null
      : curves.first.measured.last.operations /
            math.max(curves.last.measured.last.operations, 1);

  /// Note shown when the student curve rises much faster than the optimal one.
  static const slowNote =
      'A solução ótima quase não sobe: ela cresce muito mais devagar.';

  /// Shows [slowNote] when the student performs at least 3x more operations.
  bool get showsSlowNote => (ratio ?? 0) >= 3;

  /// Note shown when the optimal curve deviates visually from its reference.
  static const deviationNote =
      'A curva da solução ótima não fica exatamente em cima da referência '
      'do seu Big O: o Big O olha só para a parte que mais cresce e ignora '
      'o resto.';

  /// Whether the optimal curve deviates visibly from its estimated Big-O
  /// reference (any visible point off by more than 1.5% of the chart height).
  bool get deviates {
    final optimalCurve = curves.last;
    final e = estimateExponent(optimalCurve.measured);
    if (e < 1) return false;
    return optimalCurve.drawn.any((p) {
      final ref = reference(e, p.$1);
      return ref <= top && (p.$2 - ref).abs() > 0.015 * top;
    });
  }

  /// Totals at `nMax` (e.g. `"Seu algoritmo: 21.350 operações · ... · ≈ 30x mais"`).
  String get totals => [
    for (final c in curves)
      '${c.name}: ${formatThousands(c.measured.last.operations)} operações',
    if ((ratio ?? 0) >= 1.2) '≈ ${_formatFactor(ratio!)}x mais',
  ].join(' · ');
}

/// Complexity chart widget displaying [LabChartModel], totals, legend, and
/// optional [LabChartModel.slowNote] / [LabChartModel.deviationNote].
class LabComplexityChart extends StatelessWidget {
  final List<LabComplexityPoint> optimal;
  final List<LabComplexityPoint>? student;

  const LabComplexityChart({super.key, required this.optimal, this.student});

  LabChartModel get model => LabChartModel.of(optimal, student);

  @override
  Widget build(BuildContext context) {
    if (optimal.length < 2) return const SizedBox.shrink();
    final m = model;
    return Semantics(
      container: true,
      label:
          'Gráfico de operações por tamanho n. ${m.totals}'
          '${m.showsSlowNote ? '. ${LabChartModel.slowNote}' : ''}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Operações × tamanho n', style: ProgressStyle.text(11)),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: AspectRatio(
              aspectRatio: 1.3,
              child: CustomPaint(
                painter: _ChartPainter(
                  m,
                  MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Em n = ${m.nMax}: ${m.totals}',
            style: ProgressStyle.strong(12, ProgressStyle.dark),
          ),
          if (m.showsSlowNote) ...[
            const SizedBox(height: 4),
            Text(LabChartModel.slowNote, style: ProgressStyle.text(12)),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final c in m.curves)
                _LegendItem(c.name, c.color, dashed: false),
              for (final e in m.references)
                _LegendItem(
                  'Referência ${bigO(e)}',
                  _referenceColors[e] ?? ProgressStyle.muted,
                  dashed: true,
                ),
            ],
          ),
          if (m.deviates) ...[
            const SizedBox(height: 8),
            Text(LabChartModel.deviationNote, style: ProgressStyle.text(12)),
          ],
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final String label;
  final Color color;
  final bool dashed;

  const _LegendItem(this.label, this.color, {required this.dashed});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: dashed ? 2 : 4,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: ProgressStyle.strong(12, ProgressStyle.body),
          ),
        ),
      ],
    );
  }
}

/// Static chart painter (repaints only when curve data changes).
class _ChartPainter extends CustomPainter {
  final LabChartModel m;
  final TextScaler textScaler;

  _ChartPainter(this.m, this.textScaler);

  static const _topMargin = 8.0;
  static const _samples = 40;

  TextPainter _layoutLabel(String text) => TextPainter(
    text: TextSpan(text: text, style: ProgressStyle.text(10)),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final yLabels = [
      for (final v in m.yTicks) (v, _layoutLabel(formatThousands(v))),
    ];
    final xSample = _layoutLabel('n = ${m.nMax}');
    final bottomMargin = xSample.height + 8;
    xSample.dispose();

    final leftMargin = yLabels.last.$2.width + 8;
    final area = Rect.fromLTRB(
      leftMargin,
      _topMargin,
      size.width - 12,
      size.height - bottomMargin,
    );

    Offset toPoint(num n, num ops) => Offset(
      area.left + n / m.nMax * area.width,
      area.bottom - ops / m.top * area.height,
    );

    final gridPaint = Paint()
      ..color = ProgressStyle.border
      ..strokeWidth = 1;
    for (final (v, tp) in yLabels) {
      final y = toPoint(0, v).dy;
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), gridPaint);
      tp.paint(canvas, Offset(area.left - 6 - tp.width, y - tp.height / 2));
      tp.dispose();
    }
    final visibleXTicks = area.width < 220 && m.xTicks.length > 3
        ? [m.xTicks.first, m.xTicks[m.xTicks.length ~/ 2], m.xTicks.last]
        : m.xTicks;
    for (final n in visibleXTicks) {
      final tp = _layoutLabel(n == m.nMax ? 'n = $n' : '$n');
      final x = toPoint(n, 0).dx - tp.width / 2;
      tp.paint(
        canvas,
        Offset(
          x.clamp(area.left - 6, math.max(area.left - 6, size.width - tp.width)),
          area.bottom + 5,
        ),
      );
      tp.dispose();
    }

    // Dashed references: start at the optimal curve's first point and stop at
    // the top border with "continua subindo" if they overflow.
    var clippedCount = 0;
    for (final e in m.references) {
      final color = _referenceColors[e] ?? ProgressStyle.muted;
      final exitN = m.exitN(e);
      final endN = exitN ?? m.nMax.toDouble();
      final path = Path();
      for (var i = 0; i <= _samples; i++) {
        final n = m.startN + (endN - m.startN) * i / _samples;
        final p = toPoint(n, math.min(m.reference(e, n), m.top.toDouble()));
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (final metric in path.computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += 10) {
          canvas.drawPath(metric.extractPath(d, d + 6), paint);
        }
      }
      if (exitN != null) {
        _drawContinuesUp(
          canvas,
          toPoint(exitN, m.top),
          color,
          area,
          clippedCount++,
        );
      }
    }

    // Draw optimal curve underneath and student curve on top.
    for (final c in m.curves.reversed) {
      final line = Path();
      for (final (i, (n, y)) in c.drawn.indexed) {
        final pt = toPoint(n, y);
        i == 0 ? line.moveTo(pt.dx, pt.dy) : line.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(
        line,
        Paint()
          ..color = c.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round,
      );
      final dotPaint = Paint()..color = c.color;
      for (final (n, y) in c.drawn.skip(1)) {
        canvas.drawCircle(toPoint(n, y), 3.5, dotPaint);
      }
    }
  }

  /// Upward arrow on the top border with "continua subindo" beside it;
  /// staggers labels vertically when multiple references are clipped.
  void _drawContinuesUp(
    Canvas canvas,
    Offset edge,
    Color color,
    Rect area,
    int order,
  ) {
    final arrow = Path()
      ..moveTo(edge.dx, edge.dy - 4)
      ..lineTo(edge.dx - 5, edge.dy + 4)
      ..lineTo(edge.dx + 5, edge.dy + 4)
      ..close();
    canvas.drawPath(arrow, Paint()..color = color);
    final tp = TextPainter(
      text: TextSpan(
        text: 'continua subindo',
        style: ProgressStyle.strong(9.5, color),
      ),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    // Place to the right of the arrow if it fits, otherwise to the left,
    // staying inside the chart plot bounds.
    final rawX = edge.dx + 8 + tp.width <= area.right
        ? edge.dx + 8
        : edge.dx - 8 - tp.width;
    final x = rawX.clamp(
      area.left + 2,
      math.max<double>(area.left + 2, area.right - tp.width),
    );
    tp.paint(canvas, Offset(x, edge.dy + 2 + order * (tp.height + 2)));
    tp.dispose();
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.textScaler != textScaler ||
      old.m.curves.length != m.curves.length ||
      [
        for (final (i, c) in m.curves.indexed)
          identical(old.m.curves[i].measured, c.measured),
      ].contains(false);
}
