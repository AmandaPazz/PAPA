import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../components/lab_finish_card.dart';
import '../components/lab_widgets.dart';
import '../components/progress_style.dart';
import '../components/trail_celebration.dart';
import '../components/trail_style.dart';
import '../models/lab_steps.dart';
import '../services/lab_service.dart';
import '../services/lab_storage.dart';

/// "Monte os passos": shuffled solution steps to put in order by dragging or
/// tapping two steps to swap them.
class LabStepsScreen extends StatefulWidget {
  final LabProblem problem;
  final LabStorage storage;

  /// Random generator for shuffling (fixed in tests).
  final math.Random? random;

  const LabStepsScreen({
    super.key,
    required this.problem,
    this.storage = const LabStorage(),
    this.random,
  });

  @override
  State<LabStepsScreen> createState() => _LabStepsScreenState();
}

class _LabStepsScreenState extends State<LabStepsScreen> {
  late final _steps = extractLogicSteps(widget.problem.logic);
  late var _exercise = StepsExercise.shuffled(_steps.length, widget.random);

  /// Slot index currently selected, waiting for a second tap to swap.
  int? _selectedSlot;

  /// Slot indices that were wrong on the last verification (shake animation).
  Set<int> _wrongSlots = {};
  int _round = 0;
  LabStepsBest? _bestRecord;
  bool _showConfetti = false;

  void _onTapSlot(int position) {
    if (_exercise.locked.contains(position)) return;
    setState(() {
      final selected = _selectedSlot;
      if (selected == null) {
        _selectedSlot = position;
      } else {
        _exercise.swap(selected, position);
        _selectedSlot = null;
      }
      _wrongSlots = {};
    });
  }

  void _onReorder(int from, int to) => setState(() {
    _exercise.move(from, to);
    _selectedSlot = null;
    _wrongSlots = {};
  });

  Future<void> _verify() async {
    final result = _exercise.verify();
    setState(() {
      _selectedSlot = null;
      _wrongSlots = result.wrong;
      _round++;
    });
    if (_exercise.solved) await _finish();
  }

  Future<void> _hint() async {
    setState(() {
      _exercise.hint();
      _selectedSlot = null;
      _wrongSlots = {};
    });
    if (_exercise.solved) await _finish();
  }

  Future<void> _finish() async {
    final best = await widget.storage.saveStepsResult(
      widget.problem.id,
      LabStepsBest(_exercise.checks, _exercise.hints),
    );
    if (!mounted) return;
    setState(() {
      _bestRecord = best;
      _showConfetti = true;
    });
  }

  void _restart() => setState(() {
    _exercise = StepsExercise.shuffled(_steps.length, widget.random);
    _selectedSlot = null;
    _wrongSlots = {};
    _bestRecord = null;
  });

  @override
  Widget build(BuildContext context) {
    final solved = _exercise.solved && _steps.length >= 2;
    return Scaffold(
      backgroundColor: ProgressStyle.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text('Monte os passos', style: ProgressStyle.title(18)),
      ),
      bottomNavigationBar: _steps.length < 2 || solved
          ? null
          : _ActionsBar(onHint: _hint, onVerify: _verify),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Stack(
            children: [
              if (_steps.length < 2)
                const _EmptyStepsState()
              else
                ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.only(bottom: 24),
                  header: _StepsHeader(
                    problem: widget.problem,
                    checks: _exercise.checks,
                    hints: _exercise.hints,
                  ),
                  footer: solved
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                          child: LabFinishCard(
                            title: 'Passos em ordem!',
                            message: [
                              'Você montou a solução de ${widget.problem.title}.',
                              if (_bestRecord case final best?)
                                'Seu recorde: ${formatQuantity(best.checks, 'verificação', 'verificações')} '
                                    'e ${formatQuantity(best.hints, 'dica', 'dicas')}.',
                            ].join(' '),
                            stats: [
                              LabStat(
                                'Verificações',
                                '${_exercise.checks}',
                                ProgressStyle.blue,
                              ),
                              LabStat(
                                'Dicas',
                                '${_exercise.hints}',
                                TrailStyle.accent,
                              ),
                            ],
                            actions: [
                              FilledButton(
                                style: TrailStyle.ctaButton,
                                onPressed: _restart,
                                child: const Text('Jogar de novo'),
                              ),
                            ],
                          ),
                        )
                      : null,
                  itemCount: _steps.length,
                  onReorderItem: _onReorder,
                  proxyDecorator: (child, _, _) =>
                      Material(color: Colors.transparent, child: child),
                  itemBuilder: (context, position) {
                    final stepIndex = _exercise.order[position];
                    return _StepCard(
                      key: ValueKey(stepIndex),
                      position: position,
                      text: _steps[stepIndex],
                      locked: _exercise.locked.contains(position),
                      selected: _selectedSlot == position,
                      wrong: _wrongSlots.contains(position),
                      round: _round,
                      onTap: () => _onTapSlot(position),
                    );
                  },
                ),
              if (_showConfetti)
                Positioned.fill(
                  child: ConfettiBurst(
                    preset: ConfettiPreset.cannons,
                    onEnd: () => setState(() => _showConfetti = false),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepsHeader extends StatelessWidget {
  final LabProblem problem;
  final int checks;
  final int hints;

  const _StepsHeader({
    required this.problem,
    required this.checks,
    required this.hints,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ProgressStyle.softBlue,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TrailTag(
            text: '${problem.id}. ${problem.title}',
            color: ProgressStyle.blue,
          ),
          const SizedBox(height: 8),
          Text(
            'Coloque os passos da solução na ordem certa.',
            style: ProgressStyle.title(16),
          ),
          const SizedBox(height: 4),
          Text(
            'Arraste pela alça ou toque em um passo e depois em outro para '
            'trocar os dois.',
            style: ProgressStyle.text(12.5),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              TrailTag(
                text: 'Verificações: $checks',
                color: ProgressStyle.blue,
              ),
              TrailTag(text: 'Dicas: $hints', color: TrailStyle.accent),
            ],
          ),
        ],
      ),
    );
  }
}

/// A step card: green when locked, shakes when wrong, blue when selected.
class _StepCard extends StatelessWidget {
  final int position;
  final String text;
  final bool locked;
  final bool selected;
  final bool wrong;

  /// Increments on each check so the shake animation replays.
  final int round;
  final VoidCallback onTap;

  const _StepCard({
    super.key,
    required this.position,
    required this.text,
    required this.locked,
    required this.selected,
    required this.wrong,
    required this.round,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final duration = labDuration(context, 280);
    final borderColor = locked
        ? ProgressStyle.green
        : selected
        ? ProgressStyle.blue
        : wrong
        ? ProgressStyle.red
        : ProgressStyle.border;
    final card = AnimatedContainer(
      duration: duration,
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      decoration: BoxDecoration(
        color: locked
            ? TrailStyle.tint(ProgressStyle.green)
            : selected
            ? ProgressStyle.softBlue
            : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: borderColor,
          width: locked || selected ? 2 : 1,
        ),
        boxShadow: locked ? null : TrailStyle.floatingShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: locked ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: duration,
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: locked
                        ? ProgressStyle.green
                        : ProgressStyle.softBlue,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: locked
                      ? TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: duration,
                          curve: Curves.easeOutBack,
                          builder: (_, t, child) =>
                              Transform.scale(scale: t, child: child),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.all(2),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${position + 1}',
                              style: ProgressStyle.title(
                                14,
                                ProgressStyle.blue,
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    style: ProgressStyle.text(13.5, ProgressStyle.dark),
                  ),
                ),
                if (locked)
                  const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(
                      Icons.lock_rounded,
                      size: 18,
                      color: ProgressStyle.green,
                    ),
                  )
                else
                  ReorderableDragStartListener(
                    index: position,
                    child: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        color: ProgressStyle.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      label:
          'Posição ${position + 1}: $text'
          '${locked ? ', certo' : ''}${selected ? ', escolhido' : ''}',
      child: wrong
          ? TweenAnimationBuilder<double>(
              key: ValueKey('tremor_$round'),
              tween: Tween(begin: 0, end: 1),
              duration: labDuration(context, 420),
              builder: (_, t, child) => Transform.translate(
                offset: Offset(math.sin(t * math.pi * 6) * 8 * (1 - t), 0),
                child: child,
              ),
              child: card,
            )
          : card,
    );
  }
}

class _ActionsBar extends StatelessWidget {
  final VoidCallback onHint;
  final VoidCallback onVerify;

  const _ActionsBar({required this.onHint, required this.onVerify});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: ProgressStyle.dark.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      onPressed: onHint,
                      icon: const Icon(Icons.lightbulb_outline_rounded),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Dica', maxLines: 1),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: TrailStyle.accent,
                        minimumSize: const Size(48, 52),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        side: const BorderSide(color: TrailStyle.accent),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: FilledButton(
                      onPressed: onVerify,
                      style: FilledButton.styleFrom(
                        backgroundColor: ProgressStyle.blue,
                        minimumSize: const Size(48, 52),
                        textStyle: ProgressStyle.title(15, Colors.white),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Verificar'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyStepsState extends StatelessWidget {
  const _EmptyStepsState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'Este problema ainda não tem passos para montar.',
          textAlign: TextAlign.center,
          style: ProgressStyle.title(16),
        ),
      ),
    );
  }
}
