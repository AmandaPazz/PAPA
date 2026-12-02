import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controllers/progress_controller.dart';
import '../controllers/trail_progress.dart';
import '../models/trail.dart';
import '../screens/problem_detail_screen.dart';
import '../screens/trail_screen.dart';
import '../services/trail_celebrations.dart';
import 'progress_charts.dart';
import 'progress_style.dart';
import 'trail_celebration.dart';
import 'trail_emblem.dart';
import 'trail_style.dart';
import 'trail_toast.dart';

/// Hint shown when tapping a locked trail.
final lockedTrailHint = 'Conclua ${trails.first.name} para liberar';

/// Opens the trail screen, or shows a hint toast if the trail is locked.
void openTrail(
  BuildContext context,
  TrailProgress trailProgressItem,
  ProgressController controller,
  Object heroTag,
) {
  if (trailProgressItem.locked) {
    showTrailToast(context, lockedTrailHint);
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(
      settings: const RouteSettings(name: TrailScreen.routeName),
      builder: (_) => TrailScreen(
        trailId: trailProgressItem.trail.id,
        controller: controller,
        heroTag: heroTag,
      ),
    ),
  );
}

/// Opens the problem detail screen (matching the rest of the app).
void openProblem(BuildContext context, int problemId) => Navigator.push(
  context,
  MaterialPageRoute(builder: (_) => ProblemDetailScreen(problemId: problemId)),
);

/// Loads student progress and builds [builder] with computed trails, showing
/// a placeholder while loading or a retry banner on error.
class TrailsLoader extends StatefulWidget {
  /// Defaults to the shared trail progress controller.
  final ProgressController? controller;
  final double placeholderHeight;
  final Widget Function(
    BuildContext context,
    List<TrailProgress> trailList,
    ProgressController controller,
  )
  builder;

  const TrailsLoader({
    super.key,
    this.controller,
    required this.placeholderHeight,
    required this.builder,
  });

  @override
  State<TrailsLoader> createState() => _TrailsLoaderState();
}

class _TrailsLoaderState extends State<TrailsLoader> {
  late final _controller = widget.controller ?? trailProgress;

  @override
  void initState() {
    super.initState();
    // Run after build so surrounding listeners (like HomeScreen) also observe updates
    Future.microtask(_controller.load);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final summary = _controller.summary;
        if (summary != null) {
          return widget.builder(
            context,
            computeTrails(summary.problems),
            _controller,
          );
        }
        if (_controller.errorMessage == null) {
          return Semantics(
            label: 'Carregando trilhas',
            child: Container(
              height: widget.placeholderHeight,
              decoration: BoxDecoration(
                color: ProgressStyle.neutral,
                borderRadius: BorderRadius.circular(22),
              ),
            ),
          );
        }
        final signedOut = _controller.isSignedOut;
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          decoration: BoxDecoration(
            color: ProgressStyle.neutral,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              const Icon(Icons.route_rounded, color: ProgressStyle.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  signedOut
                      ? 'Entre na sua conta para seguir as trilhas.'
                      : 'Não foi possível carregar suas trilhas.',
                  style: ProgressStyle.text(13, ProgressStyle.dark),
                ),
              ),
              if (!signedOut)
                TextButton(
                  onPressed: _controller.refresh,
                  child: const Text('Tentar de novo'),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Horizontal carousel card representing a single learning trail.
class TrailCard extends StatelessWidget {
  final TrailProgress progress;
  final Object heroTag;
  final Object? trigger;
  final VoidCallback onTap;

  /// Whether this trail is currently in focus (thin blue border).
  final bool focused;

  const TrailCard({
    super.key,
    required this.progress,
    required this.heroTag,
    required this.trigger,
    required this.onTap,
    this.focused = false,
  });

  @override
  Widget build(BuildContext context) {
    final trail = progress.trail;
    final nextProblem = progress.next;
    final borderRadius = BorderRadius.circular(22);

    final color = progress.locked
        ? ProgressStyle.muted
        : TrailStyle.of(progress);
    // Completed trail: green border, ring, tag, and checkmark
    final isCompleted = progress.finished && progress.nodes.isNotEmpty;

    final Widget footer;
    if (progress.locked) {
      footer = _StatusRow(
        Icons.lock_rounded,
        lockedTrailHint,
        ProgressStyle.muted,
      );
    } else if (progress.finished) {
      footer = const TrailTag(
        text: 'Concluída',
        color: ProgressStyle.green,
        icon: Icons.check_rounded,
      );
    } else {
      footer = _StatusRow(
        Icons.play_circle_fill_rounded,
        'Próximo: ${nextProblem?.title ?? ''}',
        TrailStyle.accent,
      );
    }

    // Locked trail shakes horizontally before invoking onTap
    return _LockedShake(
      enabled: progress.locked,
      onTap: onTap,
      builder: (handleTap) => PressScale(
        // Floating white card: keep shadow outside InkWell clip
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: borderRadius,
            boxShadow: TrailStyle.floatingShadow,
            border: isCompleted
                ? Border.all(color: ProgressStyle.green, width: 2)
                : focused
                ? Border.all(color: ProgressStyle.blue, width: 1.5)
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: borderRadius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: handleTap,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Hero(
                          tag: heroTag,
                          child: TrailEmblem(
                            trail: trail,
                            size: 60,
                            locked: progress.locked,
                            done: isCompleted,
                          ),
                        ),
                        const Spacer(),
                        if (!progress.locked)
                          TrailRing(
                            value: progress.fraction,
                            color: color,
                            label:
                                '${progress.completed}/${progress.nodes.length}',
                            trigger: trigger,
                            size: 48,
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (!progress.locked &&
                        !progress.finished &&
                        progress.completed > 0) ...[
                      const TrailTag(
                        text: 'Em andamento',
                        color: TrailStyle.accent,
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      trail.name,
                      style: ProgressStyle.title(
                        16,
                        progress.locked
                            ? ProgressStyle.muted
                            : ProgressStyle.dark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      trail.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ProgressStyle.text(12.5),
                    ),
                    const Spacer(),
                    const SizedBox(height: 12),
                    footer,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _StatusRow(this.icon, this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ProgressStyle.strong(12.5, TrailStyle.ink(color)),
          ),
        ),
      ],
    );
  }
}

/// Home screen trail card: highlights [focusedTrail] (First Steps, active
/// trail, or next unlocked trail). Once all are complete, lists them in green.
class TrailHomeCard extends StatelessWidget {
  final ProgressController? controller;

  const TrailHomeCard({super.key, this.controller});

  @override
  Widget build(BuildContext context) {
    return TrailsLoader(
      controller: controller,
      placeholderHeight: 220,
      builder: (context, trailList, ctrl) {
        // Trigger unlock celebration once if entry trail finished from Home CTA
        if (TickerMode.valuesOf(context).enabled &&
            trailCelebrations.unlockedTrails(trailList)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) showUnlockedTrailsDialog(context);
          });
        }
        final entry = trailList.first;
        if (!entry.finished) {
          return _HighlightedTrailCard(entry, 'Sua primeira trilha', ctrl);
        }
        final focused = focusedTrail(trailList);
        if (focused == null) return _AllCompletedCard(trailList, ctrl);
        final inProgress = nextTrailToContinue(trailList) == focused;
        return _HighlightedTrailCard(
          focused,
          inProgress ? 'Continue sua trilha' : 'Próxima trilha',
          ctrl,
        );
      },
    );
  }
}

class _HighlightedTrailCard extends StatelessWidget {
  final TrailProgress progress;
  final String badgeLabel;
  final ProgressController controller;

  const _HighlightedTrailCard(this.progress, this.badgeLabel, this.controller);

  @override
  Widget build(BuildContext context) {
    final trail = progress.trail;
    final nextProblem = progress.next;
    final borderRadius = BorderRadius.circular(24);
    final heroTag = ('inicio', trail.id);

    return PressScale(
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            color: TrailStyle.tint(trail.color),
            border: Border.all(color: trail.color.withValues(alpha: 0.2)),
          ),
          child: InkWell(
            onTap: () => openTrail(context, progress, controller, heroTag),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: TrailTag(
                                    text: badgeLabel,
                                    color: progress.completed == 0
                                        ? trail.color
                                        : TrailStyle.accent,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                betaPill,
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(trail.name, style: ProgressStyle.title(20)),
                            const SizedBox(height: 4),
                            Text(
                              '${progress.completed} de '
                              '${progress.nodes.length} concluídos',
                              style: ProgressStyle.text(13, ProgressStyle.body),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Hero(
                        tag: heroTag,
                        child: TrailEmblem(trail: trail, size: 72),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AnimatedBar(
                    value: progress.fraction,
                    trigger: controller.summary,
                    color: trail.color,
                  ),
                  if (nextProblem != null) ...[
                    const SizedBox(height: 16),
                    _StatusRow(
                      Icons.play_circle_fill_rounded,
                      'Próximo: ${nextProblem.title}',
                      TrailStyle.accent,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () =>
                          openProblem(context, nextProblem.problemId),
                      style: TrailStyle.ctaButton,
                      child: Text(
                        progress.completed == 0 ? 'Começar' : 'Continuar',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Summary card shown once every trail is completed.
class _AllCompletedCard extends StatelessWidget {
  final List<TrailProgress> trailList;
  final ProgressController controller;

  const _AllCompletedCard(this.trailList, this.controller);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ProgressStyle.softBlue,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BetaTitle('Você concluiu todas as trilhas!'),
          const SizedBox(height: 4),
          Text(
            'Continue treinando com os problemas da lista.',
            style: ProgressStyle.text(13, ProgressStyle.body),
          ),
          for (final t in trailList) ...[
            const SizedBox(height: 10),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () =>
                    openTrail(context, t, controller, ('inicio', t.trail.id)),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Hero(
                        tag: ('inicio', t.trail.id),
                        child: TrailEmblem(
                          trail: t.trail,
                          size: 40,
                          done: true,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.trail.name, style: ProgressStyle.strong(14)),
                            const SizedBox(height: 2),
                            const TrailTag(
                              text: 'Concluída',
                              color: ProgressStyle.green,
                              icon: Icons.check_rounded,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: ProgressStyle.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// When [enabled], tapping shakes the child horizontally before invoking
/// [onTap]; skipped under reduced-motion accessibility settings.
class _LockedShake extends StatefulWidget {
  final bool enabled;
  final VoidCallback onTap;
  final Widget Function(VoidCallback handleTap) builder;

  const _LockedShake({
    required this.enabled,
    required this.onTap,
    required this.builder,
  });

  @override
  State<_LockedShake> createState() => _LockedShakeState();
}

class _LockedShakeState extends State<_LockedShake>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (!widget.enabled || MediaQuery.disableAnimationsOf(context)) {
      widget.onTap();
      return;
    }
    _controller.forward(from: 0).whenComplete(() {
      if (mounted) widget.onTap();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.builder(_handleTap),
      builder: (_, child) {
        // Three decaying horizontal oscillations
        final t = _controller.value;
        return Transform.translate(
          offset: Offset(math.sin(t * math.pi * 6) * 9 * (1 - t), 0),
          child: child,
        );
      },
    );
  }
}
