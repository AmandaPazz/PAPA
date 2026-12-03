import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../components/progress_charts.dart';
import '../components/progress_style.dart';
import '../components/progress_widgets.dart';
import '../components/reveal.dart';
import '../components/trail_cards.dart';
import '../components/trail_celebration.dart';
import '../components/trail_emblem.dart';
import '../components/trail_style.dart';
import '../components/trail_toast.dart';
import '../controllers/progress_controller.dart';
import '../models/trail.dart';
import '../services/trail_celebrations.dart';

/// Route predicate to pop from a quiz back to the trail it was opened from, or
/// to the home screen if it did not originate from a trail
/// (usage: `popUntil(popToTrailOrHome)`).
bool popToTrailOrHome(Route<dynamic> route) =>
    route.isFirst || route.settings.name == TrailScreen.routeName;

/// A trail screen: winding path with one node circle per problem. Tapping opens
/// the problem detail; when returning, the quiz signal updates progress.
class TrailScreen extends StatefulWidget {
  final String trailId;
  final ProgressController controller;
  final Object heroTag;

  /// Route name for the trail screen (quizzes pop back to it).
  static const routeName = '/trilha';

  const TrailScreen({
    super.key,
    required this.trailId,
    required this.controller,
    required this.heroTag,
  });

  @override
  State<TrailScreen> createState() => _TrailScreenState();
}

class _TrailScreenState extends State<TrailScreen>
    with SingleTickerProviderStateMixin {
  // Active celebrations (individual problems and full trail completion).
  Set<int> _celebratingNodes = const {};
  bool _celebratingTrail = false;

  // Completed trail: the path turns green from the first to the last node.
  // Stays at 1 outside of the completion celebration.
  late final _greenController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    widget.controller.load();
  }

  @override
  void dispose() {
    _greenController.dispose();
    super.dispose();
  }

  /// Compares with the previous trail snapshot. Only runs while this screen is
  /// visible; behind a quiz it waits for the student to return.
  void _checkCelebrations(BuildContext localContext, List<TrailProgress> list) {
    if (!TickerMode.valuesOf(localContext).enabled) return;
    final trailProgress = list.firstWhere((t) => t.trail.id == widget.trailId);
    final celebration = trailCelebrations.onShown(trailProgress);
    final unlockedOthers = trailCelebrations.unlockedTrails(list);
    if (celebration.isEmpty && !unlockedOthers) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(localContext);
    // Start the path in the trail's original color on this frame to avoid a green flash.
    if (celebration.trailCompleted && !disableAnimations) {
      _greenController.value = 0;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      setState(() {
        if (celebration.problems.isNotEmpty) {
          _celebratingNodes = celebration.problems;
        }
        if (celebration.trailCompleted) _celebratingTrail = true;
      });
      if (celebration.trailCompleted && !disableAnimations) {
        _greenController.forward();
      }
      if (!unlockedOthers && !celebration.trailCompleted) return;
      // Confetti cannons first, then the celebrating robot dialog.
      if (celebration.trailCompleted && !disableAnimations) {
        await Future<void>.delayed(const Duration(milliseconds: 900));
      }
      if (!mounted) return;
      await (unlockedOthers
          ? showUnlockedTrailsDialog(context)
          : showCompletedTrailDialog(context, trailProgress.trail));
    });
  }

  @override
  Widget build(BuildContext context) {
    final trail = trails.firstWhere((t) => t.id == widget.trailId);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(trail.name, style: ProgressStyle.title(18)),
      ),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final summary = widget.controller.summary;
          if (summary == null) {
            if (widget.controller.errorMessage == null) {
              return const ProgressSkeleton();
            }
            return ProgressMessage(
              icon: Icons.cloud_off_rounded,
              title: widget.controller.errorMessage!,
              buttonLabel: 'Tentar novamente',
              onPressed: widget.controller.refresh,
            );
          }
          final list = computeTrails(summary.problems);
          _checkCelebrations(context, list);
          final progress = list.firstWhere(
            (t) => t.trail.id == widget.trailId,
          );
          return Stack(
            children: [
              RefreshIndicator(
                onRefresh: widget.controller.refresh,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    32 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 600),
                        child: _TrailHeader(progress, widget.heroTag, summary),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 600),
                        child: AnimatedBuilder(
                          animation: _greenController,
                          builder: (_, _) => _TrailPath(
                            progress,
                            trigger: summary,
                            celebrating: _celebratingNodes,
                            greenProgress: _greenController.value,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Trail completed: confetti cannons from bottom corners over the screen.
              if (_celebratingTrail)
                Positioned.fill(
                  child: ConfettiBurst(
                    preset: ConfettiPreset.cannons,
                    onEnd: () => setState(() => _celebratingTrail = false),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _TrailHeader extends StatelessWidget {
  final TrailProgress progress;
  final Object heroTag;
  final Object trigger;

  const _TrailHeader(this.progress, this.heroTag, this.trigger);

  @override
  Widget build(BuildContext context) {
    final trail = progress.trail;
    return Column(
      children: [
        Hero(
          tag: heroTag,
          child: TrailEmblem(trail: trail, size: 96),
        ),
        const SizedBox(height: 12),
        Text(
          trail.description,
          textAlign: TextAlign.center,
          style: ProgressStyle.text(14, ProgressStyle.body),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: AnimatedBar(
                value: progress.fraction,
                trigger: trigger,
                color: TrailStyle.of(progress),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${progress.completed} de ${progress.nodes.length}',
              style: ProgressStyle.strong(13),
            ),
          ],
        ),
        if (progress.finished && progress.nodes.isNotEmpty) ...[
          const SizedBox(height: 12),
          const TrailTag(
            text: 'Trilha concluída!',
            color: ProgressStyle.green,
            icon: Icons.check_rounded,
          ),
        ] else if (trail.sequential) ...[
          const SizedBox(height: 8),
          Text(
            'Os problemas abrem um de cada vez, na ordem.',
            textAlign: TextAlign.center,
            style: ProgressStyle.text(12.5),
          ),
        ],
        if (progress.completed > 0) ...[
          const SizedBox(height: 10),
          const _CompletedNote(),
        ],
      ],
    );
  }
}

/// Zig-zagging node circles connected by a smooth curve.
class _TrailPath extends StatelessWidget {
  final TrailProgress progress;
  final Object trigger;

  /// Problem IDs that were just completed (playing node celebrations).
  final Set<int> celebrating;

  /// Newly completed trail: from 0 to 1, green advances from the first to the
  /// last circle. Outside of celebration it is 1.
  final double greenProgress;

  const _TrailPath(
    this.progress, {
    required this.trigger,
    required this.celebrating,
    this.greenProgress = 1,
  });

  static const _stepY = 124.0;
  static const _nodeSize = 76.0;

  // Horizontal offset factor per node in a cycle. Never 0 so the title stays
  // on the side with more space, away from the curve.
  static const _waves = [-0.6, -0.2, 0.2, 0.6, 0.2, -0.2];

  @override
  Widget build(BuildContext context) {
    final nodes = progress.nodes;
    final color = TrailStyle.of(progress);
    final beforeColor = greenProgress < 1 ? progress.trail.color : color;
    Color nodeColor(int i) => Color.lerp(
      beforeColor,
      color,
      (greenProgress * nodes.length - i).clamp(0.0, 1.0),
    )!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final amplitude = math.min(width / 2 - _nodeSize / 2, 130.0);
        final centers = [
          for (final (i, _) in nodes.indexed)
            Offset(
              width / 2 + _waves[i % _waves.length] * math.max(amplitude, 0),
              _stepY / 2 + i * _stepY,
            ),
        ];
        // The colored line extends up to the last reached node.
        final reachedIndex = nodes.lastIndexWhere(
          (n) =>
              n.state == TrailNodeState.completed ||
              n.state == TrailNodeState.current,
        );

        return SizedBox(
          height: nodes.isEmpty ? 0 : nodes.length * _stepY + 24,
          child: Stack(
            // Node confetti may overflow the stack bounds.
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Reveal(
                  trigger: trigger,
                  duration: const Duration(milliseconds: 1200),
                  builder: (_, t) => CustomPaint(
                    painter: _CurvePainter(
                      centers,
                      reachedIndex,
                      t,
                      beforeColor,
                      newColor: color,
                      greenProgress: greenProgress,
                    ),
                  ),
                ),
              ),
              for (final (i, node) in nodes.indexed)
                // The curve enters and exits vertically; the title sits beside
                // the circle where the curve never passes.
                if (centers[i].dx < width / 2)
                  Positioned(
                    left: centers[i].dx - _nodeSize / 2,
                    right: 0,
                    top: centers[i].dy - _stepY / 2,
                    height: _stepY,
                    child: _buildNode(node, i, nodeColor(i), labelOnRight: true),
                  )
                else
                  Positioned(
                    left: 0,
                    right: width - centers[i].dx - _nodeSize / 2,
                    top: centers[i].dy - _stepY / 2,
                    height: _stepY,
                    child: _buildNode(node, i, nodeColor(i), labelOnRight: false),
                  ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNode(
    TrailNode node,
    int i,
    Color color, {
    required bool labelOnRight,
  }) => Align(
    alignment: labelOnRight ? Alignment.centerLeft : Alignment.centerRight,
    child: _TrailNodeTile(
      node: node,
      index: i,
      color: color,
      // Staggered entrance only plays when opening the trail; returning from
      // a quiz only animates the celebrating node.
      trigger: progress.trail.id,
      labelOnRight: labelOnRight,
      celebrate: celebrating.contains(node.problem.problemId),
    ),
  );
}

/// Subtle header note: problems completed outside the trail also count.
class _CompletedNote extends StatelessWidget {
  const _CompletedNote();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(
            Icons.info_outline_rounded,
            size: 15,
            color: ProgressStyle.muted,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'Problemas que você já resolveu fora da trilha também aparecem '
            'como concluídos aqui.',
            style: ProgressStyle.text(12),
          ),
        ),
      ],
    );
  }
}

class _CurvePainter extends CustomPainter {
  final List<Offset> centers;
  final int reachedIndex;
  final double t;
  final Color color;

  /// Color covering the completed portion up to [greenProgress] (trail done).
  final Color newColor;
  final double greenProgress;

  _CurvePainter(
    this.centers,
    this.reachedIndex,
    this.t,
    this.color, {
    required this.newColor,
    required this.greenProgress,
  });

  // Painting animates every frame, but the curve only changes on layout: a
  // single Paint is reused and paths/metrics are cached per center list.
  static final _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 10
    ..strokeCap = StrokeCap.round;
  static List<Offset> _cachedCenters = const [];
  static final _paths = <int, Path>{};
  static final _metrics = <int, List<PathMetric>>{};

  Path _pathUpTo(int endIndex) {
    if (!listEquals(_cachedCenters, centers)) {
      _cachedCenters = List.of(centers);
      _paths.clear();
      _metrics.clear();
    }
    return _paths.putIfAbsent(endIndex, () {
      final path = Path();
      if (centers.isEmpty) return path;
      path.moveTo(centers.first.dx, centers.first.dy);
      for (var i = 1; i <= endIndex && i < centers.length; i++) {
        final a = centers[i - 1];
        final b = centers[i];
        final midY = (a.dy + b.dy) / 2;
        path.cubicTo(a.dx, midY, b.dx, midY, b.dx, b.dy);
      }
      return path;
    });
  }

  List<PathMetric> _pathMetrics(int endIndex) =>
      _metrics[endIndex] ??= _pathUpTo(endIndex).computeMetrics().toList();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = _paint;
    canvas.drawPath(
      _pathUpTo(centers.length - 1),
      paint..color = TrailStyle.tint(color),
    );
    if (reachedIndex <= 0 || t == 0) return;
    // The reached portion "flows" along the curve on reveal.
    for (final metric in _pathMetrics(reachedIndex)) {
      canvas.drawPath(
        metric.extractPath(0, metric.length * t),
        paint..color = Color.lerp(color, Colors.white, 0.45)!,
      );
      if (greenProgress < 1 && greenProgress > 0) {
        canvas.drawPath(
          metric.extractPath(0, metric.length * t * greenProgress),
          paint..color = Color.lerp(newColor, Colors.white, 0.45)!,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CurvePainter old) =>
      old.t != t ||
      old.reachedIndex != reachedIndex ||
      old.color != color ||
      old.newColor != newColor ||
      old.greenProgress != greenProgress ||
      old.centers.length != centers.length ||
      (centers.isNotEmpty && old.centers.first != centers.first);
}

/// A trail node circle with its title beside it.
class _TrailNodeTile extends StatefulWidget {
  final TrailNode node;
  final int index;
  final Color color;
  final Object trigger;

  /// Whether the title sits to the right of the circle (otherwise to the left).
  final bool labelOnRight;

  /// Bounces, draws the checkmark, and bursts confetti once when set to true.
  final bool celebrate;

  const _TrailNodeTile({
    required this.node,
    required this.index,
    required this.color,
    required this.trigger,
    required this.labelOnRight,
    this.celebrate = false,
  });

  @override
  State<_TrailNodeTile> createState() => _TrailNodeTileState();
}

class _TrailNodeTileState extends State<_TrailNodeTile>
    with TickerProviderStateMixin {
  // Newly completed problem: the circle bounces, the checkmark draws, and a
  // small burst plays around it.
  late final _celebrationController =
      AnimationController(vsync: this, duration: ConfettiPreset.node.duration)
        ..addStatusListener((_) {
          if (mounted) setState(() {});
        });
  int _celebrationCount = 0;

  late final _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  static final _bounceTween = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.22,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 30,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.22,
        end: 0.95,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 30,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.95,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 40,
    ),
  ]);

  // Gap between the circle and the active problem ring.
  static const _ringGap = 7.0;

  bool get _isCurrent => widget.node.state == TrailNodeState.current;

  @override
  void initState() {
    super.initState();
    if (widget.celebrate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startCelebration();
      });
    }
    // When opening the trail, scroll to the next problem.
    if (!_isCurrent) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
      );
    });
  }

  // The current-problem pulse only runs while the node is visible on screen.
  ScrollPosition? _scrollPosition;

  bool get _isOnScreen {
    final box = context.findRenderObject() as RenderBox?;
    final viewport =
        _scrollPosition?.context.notificationContext?.findRenderObject()
            as RenderBox?;
    if (box == null ||
        viewport == null ||
        !box.hasSize ||
        !viewport.hasSize) {
      return true;
    }
    final nodeRect = box.localToGlobal(Offset.zero) & box.size;
    return nodeRect.overlaps(viewport.localToGlobal(Offset.zero) & viewport.size);
  }

  // Screen position updates on the next layout frame: check once per frame
  // after scrolling.
  bool _pendingVisibilityCheck = false;

  void _onScroll() {
    if (!_isCurrent || _pendingVisibilityCheck) return;
    _pendingVisibilityCheck = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendingVisibilityCheck = false;
      if (mounted) _syncPulse();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scrollPosition?.removeListener(_onScroll);
    _scrollPosition = Scrollable.maybeOf(context)?.position
      ?..addListener(_onScroll);
    _syncPulse();
  }

  @override
  void didUpdateWidget(_TrailNodeTile old) {
    super.didUpdateWidget(old);
    _syncPulse();
    if (widget.celebrate && !old.celebrate) _startCelebration();
  }

  void _startCelebration() {
    // With reduced motion, the node simply appears completed.
    if (MediaQuery.disableAnimationsOf(context)) return;
    _celebrationCount++;
    _celebrationController.forward(from: 0);
  }

  void _syncPulse() {
    if (_isCurrent && !MediaQuery.disableAnimationsOf(context) && _isOnScreen) {
      if (!_pulseController.isAnimating) _pulseController.repeat();
    } else {
      _pulseController
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _scrollPosition?.removeListener(_onScroll);
    _pulseController.dispose();
    _celebrationController.dispose();
    super.dispose();
  }

  void _onTap() {
    final p = widget.node.problem;
    if (widget.node.state == TrailNodeState.locked) {
      showTrailToast(context, 'Conclua o problema anterior para liberar este');
      return;
    }
    openProblem(context, p.problemId);
  }

  @override
  Widget build(BuildContext context) {
    final node = widget.node;
    final color = widget.color;
    final nodeSize = _TrailPath._nodeSize;
    const accent = TrailStyle.accent;

    final (Color fillColor, Widget iconWidget) = switch (node.state) {
      TrailNodeState.completed => (
        color,
        SizedBox.square(
          dimension: 38,
          child: CustomPaint(painter: _CheckPainter(_celebrationController)),
        ),
      ),
      TrailNodeState.current => (
        accent,
        const Icon(Icons.play_arrow_rounded, size: 42, color: Colors.white),
      ),
      TrailNodeState.open => (
        Colors.white,
        Padding(
          padding: const EdgeInsets.all(6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${widget.index + 1}',
              style: ProgressStyle.title(24, color),
            ),
          ),
        ),
      ),
      TrailNodeState.locked => (
        ProgressStyle.neutral,
        const Icon(Icons.lock_rounded, size: 30, color: Color(0xFF94A3B8)),
      ),
    };

    final circle = Container(
      width: nodeSize,
      height: nodeSize,
      decoration: BoxDecoration(
        color: fillColor,
        shape: BoxShape.circle,
        // Flat circle, no elevation or shadow.
        border: switch (node.state) {
          TrailNodeState.open => Border.all(color: color, width: 3),
          TrailNodeState.locked => Border.all(
            color: ProgressStyle.border,
            width: 2,
          ),
          _ => null,
        },
      ),
      alignment: Alignment.center,
      child: iconWidget,
    );

    // Halo and ring are concentric with the circle: both occupy the same
    // square of side [nodeSize].
    final face = SizedBox.square(
      dimension: nodeSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (_isCurrent) ...[
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _pulseController,
                builder: (_, _) => Transform.scale(
                  scale:
                      1 +
                      (_ringGap / (_TrailPath._nodeSize / 2)) +
                      0.4 * _pulseController.value,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withValues(
                        alpha: 0.25 * (1 - _pulseController.value),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: -_ringGap,
              top: -_ringGap,
              right: -_ringGap,
              bottom: -_ringGap,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  // White background hides the path line inside the gap.
                  color: Colors.white,
                  border: Border.all(
                    color: accent.withValues(alpha: 0.4),
                    width: 3,
                  ),
                ),
              ),
            ),
          ],
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _celebrationController,
              child: circle,
              builder: (_, child) {
                // Bounces past target scale and settles.
                final scale = _celebrationController.isAnimating
                    ? _bounceTween.transform(_celebrationController.value)
                    : 1.0;
                return Transform.scale(scale: scale, child: child);
              },
            ),
          ),
          // Confetti is removed from the tree once finished.
          if (_celebrationController.isAnimating)
            Positioned(
              left: -60,
              top: -60,
              right: -60,
              bottom: -60,
              child: ConfettiBurst(
                key: ValueKey(_celebrationCount),
                preset: ConfettiPreset.node,
              ),
            ),
        ],
      ),
    );

    final right = widget.labelOnRight;
    final label = Flexible(
      child: Text(
        node.problem.title,
        textAlign: right ? TextAlign.left : TextAlign.right,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: node.state == TrailNodeState.locked
            ? ProgressStyle.text(12.5)
            : ProgressStyle.strong(12.5),
      ),
    );

    // Staggered entrance scaling out from the circle.
    final delayMs = math.min(widget.index, 8) * 90;
    final totalMs = 400 + delayMs;
    final labelGap = MediaQuery.sizeOf(context).width < 360 ? 14.0 : 24.0;
    return Semantics(
      button: true,
      label: '${widget.index + 1}. ${node.problem.title}: ${node.state.label}',
      excludeSemantics: true,
      child: Reveal(
        trigger: widget.trigger,
        waitUntilSeen: false,
        duration: Duration(milliseconds: totalMs),
        curve: Interval(delayMs / totalMs, 1, curve: Curves.easeOutBack),
        builder: (_, t) => Opacity(
          opacity: t.clamp(0, 1),
          child: Transform.scale(
            scale: 0.6 + 0.4 * t,
            alignment: right ? Alignment.centerLeft : Alignment.centerRight,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _onTap,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: right
                    ? [
                        PressScale(child: face),
                        SizedBox(width: labelGap),
                        label,
                      ]
                    : [
                        label,
                        SizedBox(width: labelGap),
                        PressScale(child: face),
                      ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// White checkmark inside a completed node. During [celebration], it draws from
/// the short tip to the long tip; otherwise it is drawn in full.
class _CheckPainter extends CustomPainter {
  final Animation<double> celebration;

  _CheckPainter(this.celebration) : super(repaint: celebration);

  static const _a = Offset(0.2, 0.52);
  static const _b = Offset(0.42, 0.72);
  static const _c = Offset(0.8, 0.3);

  @override
  void paint(Canvas canvas, Size size) {
    final p = celebration.isAnimating
        ? Curves.easeOut.transform(
            ((celebration.value - 0.1) / 0.45).clamp(0, 1),
          )
        : 1.0;
    if (p == 0) return;
    // Two rounded-cap lines (corner joins cleanly): no per-frame Path allocation.
    final paint = _paint..strokeWidth = size.width * 0.12;
    final len1 = (_b - _a).distance;
    final len2 = (_c - _b).distance;
    final drawn = p * (len1 + len2);
    Offset px(Offset o) => Offset(o.dx * size.width, o.dy * size.height);
    final end1 = Offset.lerp(_a, _b, (drawn / len1).clamp(0, 1))!;
    canvas.drawLine(px(_a), px(end1), paint);
    if (drawn > len1) {
      final end2 = Offset.lerp(_b, _c, ((drawn - len1) / len2).clamp(0, 1))!;
      canvas.drawLine(px(_b), px(end2), paint);
    }
  }

  static final _paint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  bool shouldRepaint(_CheckPainter old) => old.celebration != celebration;
}
