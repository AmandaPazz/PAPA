import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/trail.dart';
import 'progress_style.dart';
import 'reveal.dart';

/// Trail emblem: flat-shaded isometric 3D object (flag, stairs, magnifying
/// glass, or bulb) in saturated colors with a white sparkle. When locked, it
/// is desaturated with a padlock; when completed, it gets a green checkmark.
class TrailEmblem extends StatelessWidget {
  final Trail trail;
  final double size;
  final bool locked;

  /// Shows the padlock when [locked] (the unlock animation draws its own).
  final bool lockBadge;

  /// Completed trail: shows a green checkmark badge in the corner.
  final bool done;

  const TrailEmblem({
    super.key,
    required this.trail,
    this.size = 64,
    this.locked = false,
    this.lockBadge = true,
    this.done = false,
  });

  /// Padlock badge for the corner of an emblem of side [size].
  static Widget badge(double size) => Container(
    padding: EdgeInsets.all(size * 0.06),
    decoration: BoxDecoration(
      color: ProgressStyle.dark,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: size * 0.03),
    ),
    child: Icon(Icons.lock_rounded, size: size * 0.2, color: Colors.white),
  );

  /// Desaturates and slightly lightens the emblem when the trail is locked.
  static const _grayscaleFilter = ColorFilter.matrix([
    0.25, 0.6, 0.15, 0, 40, //
    0.25, 0.6, 0.15, 0, 44, //
    0.25, 0.6, 0.15, 0, 52, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    Widget artwork = CustomPaint(painter: _EmblemPainter(trail.symbol));
    if (locked) {
      artwork = ColorFiltered(colorFilter: _grayscaleFilter, child: artwork);
    }
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: artwork),
            if (locked && lockBadge)
              Positioned(
                right: -size * 0.08,
                bottom: -size * 0.08,
                child: badge(size),
              ),
            if (done && !locked)
              Positioned(
                right: -size * 0.08,
                bottom: -size * 0.08,
                child: Container(
                  padding: EdgeInsets.all(size * 0.06),
                  decoration: BoxDecoration(
                    color: ProgressStyle.green,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: size * 0.03),
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: size * 0.2,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Colors for a 3D block: one flat shade per visible face.
class _Faces {
  final Color top;
  final Color left;
  final Color right;

  const _Faces(this.top, this.left, this.right);
}

/// Isometric drawing helper without outlines: the object occupies 0..1 on the
/// ground x/y axes, where [unit] is the unit length in pixels.
class _Iso {
  final Canvas canvas;
  final double unit;
  final Offset origin;
  final _paint = Paint();

  _Iso(this.canvas, this.unit, this.origin);

  /// Screen point for ground ([x], [y]) at height [z].
  Offset point(double x, double y, [double z = 0]) =>
      origin + Offset((x - y) * 0.866 * unit, ((x + y) * 0.5 - z) * unit);

  void face(List<Offset> points, Color color) =>
      canvas.drawPath(Path()..addPolygon(points, true), _paint..color = color);

  /// Right prism over convex [base] (clockwise on the ground) from [z] to
  /// [z] + [height]. Only camera-facing sides are drawn.
  void prism(List<Offset> base, double z, double height, _Faces faces) {
    for (var i = 0; i < base.length; i++) {
      final a = base[i];
      final b = base[(i + 1) % base.length];
      final normal = Offset(b.dy - a.dy, a.dx - b.dx);
      if (normal.dx + normal.dy <= 0.0001) continue;
      face([
        point(a.dx, a.dy, z),
        point(b.dx, b.dy, z),
        point(b.dx, b.dy, z + height),
        point(a.dx, a.dy, z + height),
      ], normal.dy > normal.dx ? faces.left : faces.right);
    }
    face([for (final v in base) point(v.dx, v.dy, z + height)], faces.top);
  }

  /// Axis-aligned box.
  void box(
    double x,
    double y,
    double width,
    double depth,
    double z,
    double height,
    _Faces faces,
  ) => prism(
    [
      Offset(x, y),
      Offset(x + width, y),
      Offset(x + width, y + depth),
      Offset(x, y + depth),
    ],
    z,
    height,
    faces,
  );

  /// Projected ellipse of a circle with radius [r] at ([x], [y]) and height [z].
  Rect circle(double x, double y, double r, double z) => Rect.fromCenter(
    center: point(x, y, z),
    width: r * 2.449 * unit,
    height: r * 1.414 * unit,
  );

  /// Upright cylinder: left and right halves use different shades.
  void cylinder(
    double x,
    double y,
    double r,
    double z,
    double height,
    _Faces faces,
  ) {
    final bottom = circle(x, y, r, z);
    final top = circle(x, y, r, z + height);
    final side = Path()
      ..moveTo(top.left, top.center.dy)
      ..lineTo(bottom.left, bottom.center.dy)
      ..arcTo(bottom, math.pi, -math.pi, false)
      ..lineTo(top.right, top.center.dy)
      ..close();
    canvas
      ..drawPath(side, _paint..color = faces.left)
      ..save()
      ..clipPath(side)
      ..drawRect(
        Rect.fromLTRB(top.center.dx, top.top, bottom.right, bottom.bottom),
        _paint..color = faces.right,
      )
      ..restore()
      ..drawOval(top, _paint..color = faces.top);
  }

  /// Draws [draw] on a vertical plane at y = [y]: the canvas receives (a along
  /// x, b upward) coordinates already in isometric perspective.
  void plane(double y, void Function(Canvas canvas) draw) {
    canvas
      ..save()
      ..transform(
        Float64List.fromList([
          0.866 * unit, 0.5 * unit, 0, 0, //
          0, -unit, 0, 0, //
          0, 0, 1, 0, //
          origin.dx - 0.866 * unit * y, origin.dy + 0.5 * unit * y, 0, 1, //
        ]),
      );
    draw(canvas);
    canvas.restore();
  }

  /// Four-pointed white sparkle with a small dot beside it.
  void sparkle(Offset center, double r) {
    final k = r * 0.22;
    canvas
      ..drawPath(
        Path()
          ..moveTo(center.dx, center.dy - r)
          ..quadraticBezierTo(center.dx + k, center.dy - k, center.dx + r, center.dy)
          ..quadraticBezierTo(center.dx + k, center.dy + k, center.dx, center.dy + r)
          ..quadraticBezierTo(center.dx - k, center.dy + k, center.dx - r, center.dy)
          ..quadraticBezierTo(center.dx - k, center.dy - k, center.dx, center.dy - r),
        _paint..color = Colors.white,
      )
      ..drawCircle(center + Offset(r * 1.1, -r * 0.9), r * 0.18, _paint);
  }
}

/// Isometric trail emblem painter: flat saturated faces, no outline or drop
/// shadow, plus a white sparkle.
class _EmblemPainter extends CustomPainter {
  final TrailSymbol symbol;

  _EmblemPainter(this.symbol);

  // Face palettes (top, left, right).
  static const _blue = _Faces(
    Color(0xFF4F86FF),
    Color(0xFF0047FF),
    Color(0xFF0034C2),
  );
  static const _navy = _Faces(
    Color(0xFF3B4C74),
    Color(0xFF14213D),
    Color(0xFF0B1328),
  );
  static const _orange = _Faces(
    Color(0xFFFFA866),
    Color(0xFFFF6A13),
    Color(0xFFD94A00),
  );
  static const _yellow = _Faces(
    Color(0xFFFFE066),
    Color(0xFFFFC21A),
    Color(0xFFF29900),
  );
  static const _purple = _Faces(
    Color(0xFFFFD23F),
    Color(0xFF8B5CF6),
    Color(0xFF6527D9),
  );
  static const _pink = _Faces(
    Color(0xFFFF7EB6),
    Color(0xFFEC4899),
    Color(0xFFBE185D),
  );
  static const _gray = _Faces(
    Color(0xFFE2E8F0),
    Color(0xFFB4BFCE),
    Color(0xFF8592A6),
  );
  static const _teal = _Faces(
    Color(0xFF2DD4BF),
    Color(0xFF0E9488),
    Color(0xFF0E7490),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width, size.height) / 1.75;
    final iso = _Iso(
      canvas,
      unit,
      Offset(size.width / 2, size.height * 0.04 + 0.86 * unit),
    );
    switch (symbol) {
      case TrailSymbol.flag:
        _drawFlag(iso);
      case TrailSymbol.stairs:
        _drawStairs(iso);
      case TrailSymbol.search:
        _drawMagnifier(iso);
      case TrailSymbol.bulb:
        _drawBulb(iso);
    }
  }

  /// Blue base block, navy pole, thick orange flag, and yellow finial.
  void _drawFlag(_Iso iso) {
    iso
      ..box(0.16, 0.16, 0.62, 0.62, 0, 0.26, _blue)
      ..box(0.36, 0.4, 0.13, 0.13, 0.26, 0.88, _navy)
      ..box(0.49, 0.42, 0.46, 0.09, 0.72, 0.4, _orange);
    final finial = iso.point(0.425, 0.465, 1.2);
    iso.canvas
      ..drawCircle(finial, iso.unit * 0.1, iso._paint..color = _yellow.right)
      ..drawCircle(
        finial - Offset(iso.unit * 0.025, iso.unit * 0.025),
        iso.unit * 0.075,
        iso._paint..color = _yellow.top,
      );
    iso.sparkle(iso.point(0.8, 0.51, 1.0), iso.unit * 0.1);
  }

  /// Three steps: yellow tops and purple fronts.
  void _drawStairs(_Iso iso) {
    for (final (i, h) in const [0.85, 0.57, 0.29].indexed) {
      iso.box(0.08 + i * 0.28, 0.16, 0.28, 0.7, 0, h, _purple);
    }
    final orb = iso.point(0.22, 0.51, 0.97);
    iso.canvas
      ..drawCircle(orb, iso.unit * 0.11, iso._paint..color = _orange.right)
      ..drawCircle(
        orb - Offset(iso.unit * 0.03, iso.unit * 0.03),
        iso.unit * 0.08,
        iso._paint..color = _orange.top,
      );
    iso.sparkle(iso.point(0.8, 0.42, 0.29), iso.unit * 0.1);
  }

  /// Upright magnifying glass facing left: thick teal rim, light glass with a
  /// specular highlight, and orange handle with extruded depth.
  void _drawMagnifier(_Iso iso) {
    // Coordinates in vertical plane: a along x, b upward.
    const center = Offset(0.45, 0.78);
    void drawFrame(Canvas c, bool front) {
      final rim = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.13
        ..color = front ? _teal.top : _teal.right;
      final handle = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.15
        ..strokeCap = StrokeCap.round
        ..color = front ? _orange.left : _orange.right;
      c
        ..drawLine(const Offset(0.66, 0.55), const Offset(0.92, 0.24), handle)
        ..drawCircle(center, 0.31, rim);
    }

    // Extruded thickness: dark copies from back to front, then bright front.
    const backY = 0.4;
    const frontY = 0.56;
    for (var i = 0; i <= 6; i++) {
      iso.plane(backY + (frontY - backY) * i / 6, (c) => drawFrame(c, false));
    }
    iso.plane(frontY, (c) {
      final glass = Path()
        ..addOval(Rect.fromCircle(center: center, radius: 0.25));
      c
        ..drawPath(glass, iso._paint..color = const Color(0xFFA5F3FC))
        ..save()
        ..clipPath(glass)
        ..drawPath(
          Path()..addPolygon(const [
            Offset(0.22, 0.9),
            Offset(0.34, 1.02),
            Offset(0.62, 0.62),
            Offset(0.5, 0.52),
          ], true),
          iso._paint..color = const Color(0xFFE6FDFF),
        )
        ..restore();
      drawFrame(c, true);
    });
    iso.sparkle(iso.point(0.3, frontY, 1.0), iso.unit * 0.1);
  }

  /// Pink and gray screw base, flat-shaded yellow bulb, filament, and rays.
  void _drawBulb(_Iso iso) {
    iso
      ..cylinder(0.5, 0.5, 0.22, 0, 0.12, _pink)
      ..cylinder(0.5, 0.5, 0.19, 0.12, 0.08, _gray)
      ..cylinder(0.5, 0.5, 0.19, 0.2, 0.08, _navy)
      ..cylinder(0.5, 0.5, 0.19, 0.28, 0.08, _gray);
    final center = iso.point(0.5, 0.5, 0.72);
    final r = iso.unit * 0.38;
    final bulb = Path()..addOval(Rect.fromCircle(center: center, radius: r));
    iso.canvas
      ..drawPath(bulb, iso._paint..color = _yellow.right)
      ..save()
      ..clipPath(bulb)
      ..drawCircle(
        center - Offset(r * 0.16, r * 0.16),
        r * 0.9,
        iso._paint..color = _yellow.left,
      )
      ..drawCircle(
        center - Offset(r * 0.38, r * 0.38),
        r * 0.42,
        iso._paint..color = _yellow.top,
      )
      ..restore();
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = iso.unit * 0.06
      ..color = _orange.left;
    iso.canvas.drawPath(
      Path()
        ..moveTo(center.dx - r * 0.34, center.dy + r * 0.2)
        ..lineTo(center.dx - r * 0.14, center.dy - r * 0.12)
        ..lineTo(center.dx, center.dy + r * 0.16)
        ..lineTo(center.dx + r * 0.14, center.dy - r * 0.12)
        ..lineTo(center.dx + r * 0.34, center.dy + r * 0.2),
      stroke,
    );
    for (final deg in const [-90.0, -40.0, -140.0]) {
      final dir = Offset.fromDirection(deg * math.pi / 180);
      iso.canvas.drawLine(
        center + dir * r * 1.22,
        center + dir * r * 1.45,
        stroke,
      );
    }
    iso.sparkle(center + Offset(r * 0.62, -r * 0.55), iso.unit * 0.1);
  }

  @override
  bool shouldRepaint(_EmblemPainter old) => old.symbol != symbol;
}

/// Slightly shrinks its child while pressed.
class PressScale extends StatefulWidget {
  final Widget child;

  const PressScale({super.key, required this.child});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 120),
        child: widget.child,
      ),
    );
  }
}

/// Progress ring that fills on reveal, displaying e.g. "2/6" in the center.
class TrailRing extends StatelessWidget {
  final double value;
  final Color color;
  final String label;
  final Object? trigger;
  final double size;

  const TrailRing({
    super.key,
    required this.value,
    required this.color,
    required this.label,
    required this.trigger,
    this.size = 56,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Reveal(
        trigger: trigger,
        builder: (_, t) => CustomPaint(
          painter: _RingPainter(value.clamp(0, 1) * t, color),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(size * 0.16),
              child: FittedBox(
                child: Text(label, style: ProgressStyle.title(14, color)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double value;
  final Color color;

  _RingPainter(this.value, this.color);

  // Reused every frame (painting is synchronous).
  static final _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.11;
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    final paint = _paint..strokeWidth = strokeWidth;
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      paint..color = color.withValues(alpha: 0.15),
    );
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color;
}
