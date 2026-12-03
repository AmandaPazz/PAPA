import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/progress_summary.dart';
import 'progress_style.dart';
import 'reveal.dart';

/// Semicircular progress arc filling up to [value] (`0..1`), with centered
/// content returned by [builder].
class SemicircleProgress extends StatelessWidget {
  final double value;
  final Object? trigger;

  /// Receives the animated fraction so counters animate in sync with the arc.
  final Widget Function(double animatedValue) builder;

  const SemicircleProgress({
    super.key,
    required this.value,
    required this.trigger,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return Reveal(
      trigger: trigger,
      duration: const Duration(milliseconds: 1200),
      builder: (_, t) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: AspectRatio(
            aspectRatio: 1.85,
            child: CustomPaint(
              painter: _ArcPainter(value * t),
              child: Align(
                alignment: const Alignment(0, 0.92),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: builder(value * t),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  final double value;

  const _ArcPainter(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 16.0;
    final radius = math.min(size.width / 2, size.height) - strokeWidth / 2;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height - strokeWidth / 2),
      radius: radius - strokeWidth / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // White track contrasting against the Ice Blue (#EAF0FF) card background
    canvas.drawArc(rect, math.pi, math.pi, false, paint..color = Colors.white);
    if (value > 0) {
      canvas.drawArc(
        rect,
        math.pi,
        math.pi * value.clamp(0, 1),
        false,
        paint..color = ProgressStyle.blue,
      );
    }
  }

  @override
  bool shouldRepaint(_ArcPainter oldDelegate) => oldDelegate.value != value;
}

/// Horizontal progress bar filling up to [value] (`0..1`).
class AnimatedBar extends StatelessWidget {
  final double value;
  final Object? trigger;
  final Color color;
  final double height;

  const AnimatedBar({
    super.key,
    required this.value,
    required this.trigger,
    this.color = ProgressStyle.blue,
    this.height = 10,
  });

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Reveal(
        trigger: trigger,
        builder: (_, t) => ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: LinearProgressIndicator(
            value: value.clamp(0, 1) * t,
            minHeight: height,
            color: color,
            backgroundColor: ProgressStyle.softBlue,
          ),
        ),
      ),
    );
  }
}

/// Radar chart showing accuracy across logical reasoning skill areas.
class AreaRadar extends StatelessWidget {
  final List<SkillArea> areas;
  final int? selected;
  final ValueChanged<int> onSelect;
  final Object? trigger;

  const AreaRadar({
    super.key,
    required this.areas,
    required this.selected,
    required this.onSelect,
    required this.trigger,
  });

  int? _areaAt(Offset tapOffset, Size size) {
    final delta = tapOffset - size.center(Offset.zero);
    if (delta.distance < 12) return null;
    const fullTurn = 2 * math.pi;
    final angle =
        (math.atan2(delta.dy, delta.dx) + math.pi / 2 + fullTurn) % fullTurn;
    return (angle / fullTurn * areas.length).round() % areas.length;
  }

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context).clamp(
      maxScaleFactor: 1.3,
    );

    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 1.25,
        child: LayoutBuilder(
          builder: (_, constraints) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final area = _areaAt(details.localPosition, constraints.biggest);
              if (area != null) onSelect(area);
            },
            child: Reveal(
              trigger: trigger,
              builder: (_, t) => CustomPaint(
                size: constraints.biggest,
                painter: _RadarPainter(areas, selected, t, textScaler),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final List<SkillArea> areas;
  final int? selected;
  final double t;
  final TextScaler textScaler;

  const _RadarPainter(this.areas, this.selected, this.t, this.textScaler);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.max(24.0, math.min(size.width, size.height) / 2 - 36);

    Offset pointAt(int i, double distance) {
      final angle = -math.pi / 2 + 2 * math.pi * i / areas.length;
      return center +
          Offset(math.cos(angle), math.sin(angle)) * radius * distance;
    }

    Path polygon(double Function(int i) distance) => Path()
      ..addPolygon([
        for (var i = 0; i < areas.length; i++) pointAt(i, distance(i)),
      ], true);

    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = ProgressStyle.grid;
    for (final ring in [0.25, 0.5, 0.75, 1.0]) {
      canvas.drawPath(polygon((_) => ring), gridPaint);
    }
    for (var i = 0; i < areas.length; i++) {
      if (i == selected) continue;
      canvas.drawLine(center, pointAt(i, 1), gridPaint);
    }

    final shape = polygon((i) => areas[i].accuracy * t);
    canvas.drawPath(
      shape,
      Paint()..color = ProgressStyle.blue.withValues(alpha: 0.22),
    );
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..color = ProgressStyle.blue,
    );

    if (selected case final i?) {
      canvas.drawLine(
        center,
        pointAt(i, 1),
        Paint()
          ..strokeWidth = 3
          ..color = ProgressStyle.area(areas[i].key),
      );
    }

    for (final (i, area) in areas.indexed) {
      final isMuted = area.attempted == 0;
      final needsAttention = !isMuted && area.accuracy < 0.65;
      final color = i == selected
          ? ProgressStyle.area(area.key)
          : isMuted
          ? ProgressStyle.grid
          : needsAttention
          ? ProgressStyle.orange
          : ProgressStyle.blue;
      canvas.drawCircle(
        pointAt(i, area.accuracy * t),
        i == selected ? 6 : 4.5,
        Paint()..color = color,
      );

      final friendlyName = ProgressStyle.areaLabel(area.key, area.label);
      final labelPainter = TextPainter(
        text: TextSpan(
          text: friendlyName,
          style: ProgressStyle.strong(
            11.5,
            i == selected
                ? ProgressStyle.area(area.key)
                : isMuted
                ? ProgressStyle.muted
                : needsAttention
                ? ProgressStyle.orange
                : ProgressStyle.dark,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout(maxWidth: (size.width * 0.36).clamp(64.0, 120.0));

      final vertex = pointAt(i, 1);
      final sideX = (vertex.dx - center.dx) / radius;
      final sideY = (vertex.dy - center.dy) / radius;
      final x = vertex.dx - labelPainter.width * (1 - sideX) / 2 + sideX * 8;
      final y = vertex.dy - labelPainter.height * (1 - sideY) / 2 + sideY * 8;
      labelPainter.paint(
        canvas,
        Offset(
          x.clamp(0.0, math.max<double>(0.0, size.width - labelPainter.width)),
          y.clamp(0.0, math.max<double>(0.0, size.height - labelPainter.height)),
        ),
      );
      labelPainter.dispose();
    }
  }

  @override
  bool shouldRepaint(_RadarPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.selected != selected ||
      oldDelegate.areas != areas ||
      oldDelegate.textScaler != textScaler;
}

/// Line chart of scores per attempt, highlighting the lowest and latest points.
class ScoreLineChart extends StatelessWidget {
  final List<ScorePoint> points;
  final Object? trigger;

  const ScoreLineChart({
    super.key,
    required this.points,
    required this.trigger,
  });

  @override
  Widget build(BuildContext context) {
    final lowest = points.map((p) => p.score).reduce(math.min);
    return Semantics(
      image: true,
      label:
          'Gráfico de notas de ${points.length} tentativas. '
          'Menor nota ${formatScore(lowest)}, '
          'última nota ${formatScore(points.last.score)}.',
      child: SizedBox(
        height: 190,
        width: double.infinity,
        child: Reveal(
          trigger: trigger,
          duration: const Duration(milliseconds: 1400),
          builder: (_, t) => CustomPaint(
            painter: _ScoreLinePainter(
              points,
              t,
              MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreLinePainter extends CustomPainter {
  final List<ScorePoint> points;
  final double t;
  final TextScaler textScaler;

  const _ScoreLinePainter(this.points, this.t, this.textScaler);

  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTRB(30, 24, size.width - 16, size.height - 24);
    final gridPaint = Paint()..color = ProgressStyle.border;

    for (final tick in [0, 5, 10]) {
      final y = area.bottom - area.height * tick / 10;
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), gridPaint);
      _drawText(canvas, size, '$tick', Offset(10, y), ProgressStyle.muted);
    }

    Offset pointPosition(int i) => Offset(
      points.length == 1
          ? area.center.dx
          : area.left + area.width * i / (points.length - 1),
      area.bottom - area.height * (points[i].score / 100).clamp(0, 1),
    );

    final linePath = Path()..moveTo(pointPosition(0).dx, pointPosition(0).dy);
    for (var i = 1; i < points.length; i++) {
      linePath.lineTo(pointPosition(i).dx, pointPosition(i).dy);
    }

    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(0, 0, area.left + (area.width + 16) * t, size.height),
    );
    if (points.length > 1) {
      final fillPath = Path.from(linePath)
        ..lineTo(area.right, area.bottom)
        ..lineTo(area.left, area.bottom)
        ..close();
      canvas.drawPath(
        fillPath,
        Paint()..color = ProgressStyle.blue.withValues(alpha: 0.08),
      );
      canvas.drawPath(
        linePath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..color = ProgressStyle.blue,
      );
    }

    var lowestIdx = 0;
    for (var i = 1; i < points.length; i++) {
      if (points[i].score < points[lowestIdx].score) lowestIdx = i;
    }
    final latestIdx = points.length - 1;
    if (lowestIdx != latestIdx) {
      _drawHighlight(
        canvas,
        size,
        pointPosition(lowestIdx),
        lowestIdx,
        ProgressStyle.orange,
      );
    }
    _drawHighlight(
      canvas,
      size,
      pointPosition(latestIdx),
      latestIdx,
      ProgressStyle.blue,
    );
    canvas.restore();
  }

  void _drawHighlight(
    Canvas canvas,
    Size size,
    Offset pos,
    int index,
    Color color,
  ) {
    canvas.drawCircle(pos, 7, Paint()..color = Colors.white);
    canvas.drawCircle(pos, 5, Paint()..color = color);
    final offsetY = points[index].score < 50 ? 15.0 : -15.0;
    final label = formatScore(points[index].score);
    _drawText(canvas, size, label, pos.translate(0, offsetY), color);
  }

  void _drawText(
    Canvas canvas,
    Size size,
    String text,
    Offset center,
    Color color,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: ProgressStyle.strong(11, color)),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    final x = (center.dx - painter.width / 2).clamp(
      0.0,
      math.max<double>(0, size.width - painter.width),
    );
    final y = (center.dy - painter.height / 2).clamp(
      0.0,
      math.max<double>(0, size.height - painter.height),
    );
    painter.paint(canvas, Offset(x, y));
    painter.dispose();
  }

  @override
  bool shouldRepaint(_ScoreLinePainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.points != points ||
      oldDelegate.textScaler != textScaler;
}
