import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/trail.dart';
import 'progress_style.dart';
import 'trail_emblem.dart';
import 'trail_style.dart';

/// Origin and direction for particles emitted by a [ConfettiPreset]. Distances
/// and speeds are fractions of the confetti area height.
class ConfettiEmitter {
  /// Spawn point inside the confetti area.
  final Alignment origin;

  /// Central direction in degrees (0 = right, -90 = up).
  final double angle;

  /// Total angular spread of the fan in degrees.
  final double spread;

  final double minSpeed;
  final double maxSpeed;

  /// Width of the spawn band as a fraction of the area width (for rain).
  final double band;

  const ConfettiEmitter({
    required this.origin,
    this.angle = -90,
    this.spread = 360,
    required this.minSpeed,
    required this.maxSpeed,
    this.band = 0,
  });
}

/// Configuration for a confetti effect: particle count, emitters, and physics
/// (gravity, air drag, lateral wobble).
class ConfettiPreset {
  /// Particles per emitter.
  final int count;
  final Duration duration;
  final List<ConfettiEmitter> emitters;

  /// Gravity in area heights per second squared.
  final double gravity;

  /// Fraction of velocity lost per second (air drag).
  final double drag;

  /// Fraction of duration over which particles are staggered on spawn.
  final double stagger;

  /// Average side length of a particle in pixels.
  final double size;

  /// Lateral wobble amplitude in pixels.
  final double wobble;

  const ConfettiPreset({
    required this.count,
    required this.duration,
    required this.emitters,
    required this.gravity,
    this.drag = 0.6,
    this.stagger = 0,
    this.size = 8,
    this.wobble = 0,
  });

  /// Problem completed: small burst around the node circle.
  static const node = ConfettiPreset(
    count: 14,
    duration: Duration(milliseconds: 700),
    emitters: [
      ConfettiEmitter(origin: Alignment.center, minSpeed: 0.9, maxSpeed: 1.5),
    ],
    gravity: 0.9,
    drag: 0.92,
    size: 6,
  );

  /// Trail completed: two cannons at the bottom corners firing up and inward
  /// across the screen.
  static const cannons = ConfettiPreset(
    count: 45,
    duration: Duration(milliseconds: 2200),
    emitters: [
      ConfettiEmitter(
        origin: Alignment.bottomLeft,
        angle: -64,
        spread: 30,
        minSpeed: 1.7,
        maxSpeed: 2.3,
      ),
      ConfettiEmitter(
        origin: Alignment.bottomRight,
        angle: -116,
        spread: 30,
        minSpeed: 1.7,
        maxSpeed: 2.3,
      ),
    ],
    gravity: 1.1,
    drag: 0.6,
    stagger: 0.08,
    size: 9,
    wobble: 6,
  );

  /// Light rain falling from the top over everything.
  static const rain = ConfettiPreset(
    count: 60,
    duration: Duration(milliseconds: 2600),
    emitters: [
      ConfettiEmitter(
        origin: Alignment(0, -1.08),
        angle: 90,
        spread: 30,
        minSpeed: 0.12,
        maxSpeed: 0.28,
        band: 1,
      ),
    ],
    gravity: 0.35,
    drag: 0.9,
    stagger: 0.55,
    size: 8,
    wobble: 14,
  );

  /// Trail unlocked: small burst from an emblem.
  static const unlock = ConfettiPreset(
    count: 12,
    duration: Duration(milliseconds: 650),
    emitters: [
      ConfettiEmitter(origin: Alignment.center, minSpeed: 0.8, maxSpeed: 1.3),
    ],
    gravity: 0.8,
    drag: 0.9,
    size: 5,
  );

  /// Light confetti falling from the top (trails unlocked).
  static const sprinkle = ConfettiPreset(
    count: 18,
    duration: Duration(milliseconds: 2000),
    emitters: [
      ConfettiEmitter(
        origin: Alignment(0, -1.05),
        angle: 90,
        spread: 30,
        minSpeed: 0.1,
        maxSpeed: 0.22,
        band: 0.8,
      ),
    ],
    gravity: 0.3,
    drag: 0.9,
    stagger: 0.4,
    size: 7,
    wobble: 12,
  );
}

/// A single confetti particle. Allocated once; physics mutates fields in place.
class _ConfettiPiece {
  double x = 0;
  double y = 0;
  double vx = 0;
  double vy = 0;
  double angle = 0;
  double angularVelocity = 0;
  double phase = 0;
  double delay = 0;
  int colorIndex = 0;
  int shape = 0;
  Rect rect = Rect.zero;
}

/// Physics-driven confetti rendered in a single CustomPainter and ticker. Plays
/// once, invokes [onEnd], and stops drawing; with reduced motion it skips the
/// animation and invokes [onEnd] immediately.
class ConfettiBurst extends StatefulWidget {
  final ConfettiPreset preset;
  final VoidCallback? onEnd;

  const ConfettiBurst({super.key, required this.preset, this.onEnd});

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: widget.preset.duration,
  )..addListener(_step);
  final _pieces = <_ConfettiPiece>[];
  Size? _area;
  double _lastProgress = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onEnd?.call();
      });
      return;
    }
    _controller.forward().whenComplete(() {
      if (mounted) widget.onEnd?.call();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _spawnPieces(Size area) {
    final preset = widget.preset;
    final random = math.Random(area.width.toInt() ^ preset.count);
    for (final emitter in preset.emitters) {
      final origin = emitter.origin.alongSize(area);
      for (var i = 0; i < preset.count; i++) {
        final angle =
            (emitter.angle + (random.nextDouble() - 0.5) * emitter.spread) *
            math.pi /
            180;
        final speed =
            (emitter.minSpeed +
                random.nextDouble() * (emitter.maxSpeed - emitter.minSpeed)) *
            area.height;
        final side = preset.size * (0.7 + random.nextDouble() * 0.6);
        final shape = random.nextInt(3);
        _pieces.add(
          _ConfettiPiece()
            ..x =
                origin.dx +
                (random.nextDouble() - 0.5) * emitter.band * area.width
            ..y = origin.dy
            ..vx = math.cos(angle) * speed
            ..vy = math.sin(angle) * speed
            ..angle = random.nextDouble() * math.pi * 2
            ..angularVelocity = (random.nextDouble() - 0.5) * 14
            ..phase = random.nextDouble() * math.pi * 2
            ..delay = random.nextDouble() * preset.stagger
            ..colorIndex = random.nextInt(_ConfettiColors.base.length)
            ..shape = shape
            ..rect = switch (shape) {
              0 => Rect.fromCenter(
                center: Offset.zero,
                width: side,
                height: side,
              ),
              1 => Rect.fromCenter(
                center: Offset.zero,
                width: side * 1.8,
                height: side * 0.5,
              ),
              _ => Rect.fromCircle(center: Offset.zero, radius: side * 0.45),
            },
        );
      }
    }
  }

  /// Physics update: mutates numbers in place with zero per-frame allocations.
  void _step() {
    final area = _area;
    if (area == null) return;
    if (_pieces.isEmpty) _spawnPieces(area);
    final preset = widget.preset;
    final now = _controller.value;
    final dt = (now - _lastProgress) * preset.duration.inMicroseconds / 1e6;
    _lastProgress = now;
    final dragFactor = math.pow(1 - preset.drag, dt).toDouble();
    final gravity = preset.gravity * area.height;
    for (final piece in _pieces) {
      if (now < piece.delay) continue;
      piece
        ..vx *= dragFactor
        ..vy = piece.vy * dragFactor + gravity * dt
        ..x += piece.vx * dt
        ..y += piece.vy * dt
        ..angle += piece.angularVelocity * dt;
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (_, constraints) {
            _area = constraints.biggest;
            return CustomPaint(
              size: Size.infinite,
              painter: _ConfettiPainter(
                _controller,
                _pieces,
                widget.preset.wobble,
                widget.preset.duration,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Confetti colors with precomputed alpha steps.
abstract final class _ConfettiColors {
  static const base = [
    ProgressStyle.blue,
    ProgressStyle.orange,
    ProgressStyle.green,
    ProgressStyle.dark,
  ];
  static const steps = 10;

  /// `[colorIndex][step]`: step 0 is transparent, [steps] is opaque.
  static final table = [
    for (final c in base)
      [for (var i = 0; i <= steps; i++) c.withValues(alpha: i / steps)],
  ];
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> animation;
  final List<_ConfettiPiece> pieces;
  final double wobble;
  final Duration duration;
  final _paint = Paint();

  _ConfettiPainter(this.animation, this.pieces, this.wobble, this.duration)
    : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    if (t == 0 || t == 1 || pieces.isEmpty) return;
    // Fade out over the final 25%.
    final alpha = t < 0.75 ? 1.0 : (1 - t) / 0.25;
    final step = (alpha * _ConfettiColors.steps).round();
    final seconds = t * duration.inMicroseconds / 1e6;
    for (final piece in pieces) {
      if (t < piece.delay) continue;
      _paint.color = _ConfettiColors.table[piece.colorIndex][step];
      canvas
        ..save()
        ..translate(
          piece.x + math.sin(piece.phase + seconds * 5) * wobble,
          piece.y,
        )
        ..rotate(piece.angle);
      if (piece.shape == 2) {
        canvas.drawOval(piece.rect, _paint);
      } else {
        // Tumble in the air: vertical scale oscillates.
        canvas
          ..scale(1, math.cos(piece.phase + seconds * 9))
          ..drawRect(piece.rect, _paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) =>
      old.pieces != pieces || old.wobble != wobble;
}

/// One-time announcement: completing the entry trail unlocked the others. The
/// new emblems start gray and unlock one by one.
Future<void> showUnlockedTrailsDialog(BuildContext context) {
  final unlocked = trails.skip(1).toList();
  return _showCelebrationDialog(
    context,
    title: 'Novas trilhas liberadas!',
    message:
        'Você concluiu ${trails.first.name}. Agora pode seguir '
        '${unlocked.map((t) => t.name).join(', ')}.',
    extra: EmblemsUnlocking(trails: unlocked),
    confetti: ConfettiPreset.sprinkle,
  );
}

/// Celebration shown when the student finishes a trail: confetti rain over the
/// dialog.
Future<void> showCompletedTrailDialog(BuildContext context, Trail trail) =>
    _showCelebrationDialog(
      context,
      title: 'Trilha concluída!',
      message: 'Você dominou a trilha',
      highlight: trail.name,
      confetti: ConfettiPreset.rain,
    );

/// Celebration dialog styled like the completed-challenge modal: scales in with
/// a slight overshoot, the robot jumps once, and [confetti] falls on top.
Future<void> _showCelebrationDialog(
  BuildContext context, {
  required String title,
  required String message,
  required ConfettiPreset confetti,
  String? highlight,
  Widget? extra,
}) {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black54,
    transitionDuration: disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 450),
    transitionBuilder: (_, _, _, child) => child,
    pageBuilder: (context, animation, _) {
      final card = Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _JumpingRobot(),
                const SizedBox(height: 8),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: ProgressStyle.title(22),
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: ProgressStyle.text(14, ProgressStyle.body),
                ),
                if (highlight != null)
                  Text(
                    highlight,
                    textAlign: TextAlign.center,
                    style: ProgressStyle.title(14, ProgressStyle.blue),
                  ),
                if (extra != null) ...[const SizedBox(height: 16), extra],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TrailStyle.ctaButton.copyWith(
                    minimumSize: const WidgetStatePropertyAll(
                      Size(double.infinity, 52),
                    ),
                  ),
                  child: const Text('Vamos lá!'),
                ),
              ],
            ),
          ),
        ),
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: const Interval(0, 0.5),
            ),
            child: ScaleTransition(
              scale: Tween(begin: 0.8, end: 1.0).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
              ),
              child: card,
            ),
          ),
          Positioned.fill(child: _OneShotConfetti(confetti)),
        ],
      );
    },
  );
}

/// Renders the [preset] confetti once and removes it from the tree when done.
class _OneShotConfetti extends StatefulWidget {
  final ConfettiPreset preset;

  const _OneShotConfetti(this.preset);

  @override
  State<_OneShotConfetti> createState() => _OneShotConfettiState();
}

class _OneShotConfettiState extends State<_OneShotConfetti> {
  bool _finished = false;

  @override
  Widget build(BuildContext context) => _finished
      ? const SizedBox.shrink()
      : ConfettiBurst(
          preset: widget.preset,
          onEnd: () => setState(() => _finished = true),
        );
}

/// Celebrating robot that jumps once as the dialog appears.
class _JumpingRobot extends StatefulWidget {
  const _JumpingRobot();

  @override
  State<_JumpingRobot> createState() => _JumpingRobotState();
}

class _JumpingRobotState extends State<_JumpingRobot>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context).height < 500 ? 96.0 : 160.0;
    final robot = ExcludeSemantics(
      child: Image(
        image: const AssetImage('assets/images/papa_comemorando.png'),
        width: size,
        height: size,
      ),
    );
    return AnimatedBuilder(
      animation: _controller,
      child: robot,
      builder: (_, child) {
        // Wait for the card to enter, then jump up and land once.
        final u = ((_controller.value - 0.35) / 0.65).clamp(0.0, 1.0);
        return Transform.translate(
          offset: Offset(0, -16 * math.sin(u * math.pi)),
          child: child,
        );
      },
    );
  }
}

/// Emblems of newly unlocked trails: start gray with a padlock, then one by one
/// the padlock pops off, color returns, and a small confetti burst plays. With
/// reduced motion they appear already unlocked.
class EmblemsUnlocking extends StatefulWidget {
  final List<Trail> trails;

  /// Side length of each emblem.
  final double size;

  const EmblemsUnlocking({super.key, required this.trails, this.size = 52});

  @override
  State<EmblemsUnlocking> createState() => _EmblemsUnlockingState();
}

class _EmblemsUnlockingState extends State<EmblemsUnlocking>
    with SingleTickerProviderStateMixin {
  static const _initialDelayMs = 450;
  static const _stepIntervalMs = 450;
  static const _fadeDurationMs = 260;

  late final _totalDurationMs =
      _initialDelayMs +
      _stepIntervalMs * widget.trails.length +
      ConfettiPreset.unlock.duration.inMilliseconds;
  late final _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _totalDurationMs),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (_controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final elapsed = _controller.value * _totalDurationMs;
        return Wrap(
          spacing: 14,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final (i, t) in widget.trails.indexed)
              _buildEmblem(t, size, elapsed - _initialDelayMs - i * _stepIntervalMs),
          ],
        );
      },
    );
  }

  /// [elapsedSinceStart] = milliseconds since this emblem started unlocking.
  Widget _buildEmblem(Trail trail, double size, double elapsedSinceStart) {
    final f = (elapsedSinceStart / _fadeDurationMs).clamp(0.0, 1.0);
    final bursting =
        elapsedSinceStart >= 0 &&
        elapsedSinceStart < ConfettiPreset.unlock.duration.inMilliseconds;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        TrailEmblem(trail: trail, size: size),
        if (f < 1)
          Opacity(
            opacity: 1 - f,
            child: TrailEmblem(
              trail: trail,
              size: size,
              locked: true,
              lockBadge: false,
            ),
          ),
        if (f < 1)
          Positioned(
            right: -size * 0.08,
            bottom: -size * 0.08,
            child: Opacity(
              opacity: 1 - f,
              child: Transform.translate(
                offset: Offset(size * 0.2 * f, -size * 0.5 * f),
                child: Transform.scale(
                  scale: 1 + 0.5 * math.sin(f * math.pi),
                  child: TrailEmblem.badge(size),
                ),
              ),
            ),
          ),
        if (bursting)
          Positioned(
            left: -size,
            top: -size,
            right: -size,
            bottom: -size,
            child: const ConfettiBurst(preset: ConfettiPreset.unlock),
          ),
      ],
    );
  }
}
