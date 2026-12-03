import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../components/lab_challenge_cards.dart';
import '../components/lab_complexity_chart.dart';
import '../components/lab_dev_presets.dart';
import '../components/lab_machine_view.dart';
import '../components/lab_player_controls.dart';
import '../components/lab_program_editor.dart';
import '../components/lab_toolbox.dart';
import '../components/lab_verdict_card.dart';
import '../components/lab_widgets.dart';
import '../components/progress_style.dart';
import '../components/trail_celebration.dart';
import '../components/trail_style.dart';
import '../controllers/lab_program_controller.dart';
import '../models/lab_challenge.dart';
import '../models/lab_challenges.dart';
import '../models/lab_machine.dart';
import '../models/lab_program.dart';
import '../models/lab_steps.dart';
import '../services/lab_service.dart';
import '../services/lab_storage.dart';
import 'lab_screen.dart';
import 'lab_steps_screen.dart';

/// Judge callback that evaluates a block program.
typedef LabJudge = Future<LabVerdict> Function(
  LabChallenge challenge,
  List<LabStmt> program,
);

LabVerdict _judgeInIsolate((int, List<Map<String, dynamic>>) request) =>
    judgeProgram(labChallenges[request.$1]!, LabStmt.listFromJson(request.$2));

/// Runs judging on a background isolate so the UI stays responsive.
Future<LabVerdict> judgeInBackground(
  LabChallenge challenge,
  List<LabStmt> program,
) => compute(_judgeInIsolate, (
  challenge.problemId,
  LabStmt.listToJson(program),
));

/// Logic Lab challenge screen: the student builds a block algorithm, steps
/// through the sample input, and submits it against hidden test cases. When
/// [optimal] is true, displays the optimal solution in read-only mode.
class LabProgramScreen extends StatefulWidget {
  final LabProblem problem;
  final LabChallenge challenge;
  final LabStorage storage;
  final bool optimal;
  final LabJudge judge;

  const LabProgramScreen({
    super.key,
    required this.problem,
    required this.challenge,
    this.storage = const LabStorage(),
    this.optimal = false,
    this.judge = judgeInBackground,
  });

  @override
  State<LabProgramScreen> createState() => _LabProgramScreenState();
}

class _LabProgramScreenState extends State<LabProgramScreen> {
  /// Maximum interactive steps on screen (guards against infinite loops).
  static const _maxInteractiveSteps = 20000;

  LabChallenge get _challenge => widget.challenge;

  late final _programController = LabProgramController(
    _challenge,
    program: widget.optimal ? _challenge.optimalProgram() : null,
    readOnly: widget.optimal,
  );
  late LabMachine _machine = _createMachine();
  bool _hasRun = false;
  Timer? _timer;
  double _speed = 1;

  LabChallengeStats _stats = const LabChallengeStats();
  LabVerdict? _verdict;
  bool _isAnalyzing = false;
  bool _showConfetti = false;

  /// Complexity points for the optimal solution (in optimal-view mode).
  late final _optimalMeasurements = widget.optimal
      ? measureComplexity(_challenge, _challenge.optimalProgram()) ??
            const <LabComplexityPoint>[]
      : const <LabComplexityPoint>[];

  @override
  void initState() {
    super.initState();
    widget.storage.loadChallenge(_challenge.problemId).then((s) {
      if (mounted) setState(() => _stats = s);
    });
    if (!widget.optimal) {
      Future.wait([
        widget.storage.loadProgram(_challenge.problemId),
        widget.storage.loadVariables(_challenge.problemId),
      ]).then((results) {
        if (!mounted) return;
        final (saved, created) = (
          results[0] as List<LabStmt>?,
          results[1] as List<String>,
        );
        _programController.restoreCreated(created);
        if (saved != null) _programController.replaceAll(saved);
        setState(() => _machine = _createMachine());
        _programController.addListener(_onProgramChanged);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _programController.dispose();
    super.dispose();
  }

  /// Creates a machine for the sample input; student variables start at 0.
  LabMachine _createMachine() {
    final w = _challenge.world(_challenge.example);
    return LabMachine(
      LabWorld(
        vectors: w.vectors,
        variables: {
          for (final v in _programController.created) v: 0,
          ...w.variables,
        },
        markSizes: w.markSizes,
        lines: w.lines,
      ),
      _programController.program,
    );
  }

  /// Program changed: persist it, stop playback, and clear previous verdict.
  void _onProgramChanged() {
    widget.storage.saveProgram(
      _challenge.problemId,
      _programController.program,
      _programController.created,
    );
    _timer?.cancel();
    setState(() {
      _timer = null;
      _machine = _createMachine();
      _hasRun = false;
      _verdict = null;
    });
  }

  void _executeStep() {
    if (_machine.finished) return _stopTimer();
    _machine.step();
    if (!_machine.finished && _machine.ops >= _maxInteractiveSteps) {
      _machine.error = LabRunError(
        'Parou depois de $_maxInteractiveSteps passos: parece um laço que não '
        'termina.',
        _machine.currentBlock,
      );
    }
    if (_machine.finished) _stopTimer();
  }

  void _stepForward() {
    _stopTimer();
    setState(() {
      _hasRun = true;
      _executeStep();
    });
  }

  void _play() {
    if (_machine.finished) _machine = _createMachine();
    _stopTimer();
    setState(() {
      _hasRun = true;
      _timer = Timer.periodic(
        Duration(milliseconds: (450 / _speed).round()),
        (_) => setState(_executeStep),
      );
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _pause() {
    _stopTimer();
    if (mounted) setState(() {});
  }

  /// Opens the challenge's freeform scratchpad (saved separately; does not
  /// affect the program, execution, or judge).
  void _openScratchpad() {
    _pause();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LabScreen(
          problemId: _challenge.problemId,
          problem: widget.problem,
          storage: widget.storage,
          scratch: true,
        ),
      ),
    );
  }

  void _reset() {
    _stopTimer();
    setState(() {
      _machine = _createMachine();
      _hasRun = false;
    });
  }

  void _setSpeed(double speed) {
    setState(() => _speed = speed);
    if (_timer != null) _play();
  }

  Future<void> _analyze() async {
    _stopTimer();
    setState(() => _isAnalyzing = true);
    final verdict = await widget.judge(
      _challenge,
      copyProgram(_programController.program),
    );
    if (!mounted) return;
    final nextStats = _stats.withVerdict(verdict);
    setState(() {
      _isAnalyzing = false;
      _verdict = verdict;
      _stats = nextStats;
      _showConfetti = verdict.accepted;
    });
    await widget.storage.saveChallenge(_challenge.problemId, nextStats);
  }

  Future<void> _revealHint() async {
    final nextStats = _stats.copyWith(hints: _stats.hints + 1);
    setState(() => _stats = nextStats);
    await widget.storage.saveChallenge(_challenge.problemId, nextStats);
  }

  Future<void> _viewOptimalSolution() async {
    final nextStats = _stats.copyWith(solutionViewed: true);
    setState(() => _stats = nextStats);
    await widget.storage.saveChallenge(_challenge.problemId, nextStats);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LabProgramScreen(
          problem: widget.problem,
          challenge: _challenge,
          storage: widget.storage,
          optimal: true,
        ),
      ),
    );
  }

  String get _executionStatus {
    final m = _machine;
    if (!_hasRun) {
      return _programController.program.isEmpty
          ? 'Monte o algoritmo e toque no botão laranja para rodar no exemplo.'
          : 'Toque no botão laranja para rodar no exemplo, ou avance passo a passo.';
    }
    if (m.finished && m.error == null) {
      return 'Terminou com ${formatThousands(m.ops)} operações. Resultado: '
          '${_challenge.describeOutput(_challenge.output(m))}.';
    }
    final currentStmt = allBlocks(
      _programController.program,
    ).where((s) => s.id == m.currentBlock).firstOrNull;
    return 'Passo ${m.ops} · ${currentStmt == null ? '' : blockLabel(currentStmt)}';
  }

  @override
  Widget build(BuildContext context) {
    final m = _machine;
    final runtimeError = _hasRun ? m.error : null;
    final errorBlockId = runtimeError?.blockId ?? _verdict?.blockId;
    return Scaffold(
      backgroundColor: ProgressStyle.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(
          widget.optimal ? 'Solução ótima' : 'Oficina',
          style: ProgressStyle.title(18),
        ),
        actions: [
          if (!widget.optimal)
            IconButton(
              tooltip: 'Rascunho',
              onPressed: _openScratchpad,
              icon: const Icon(Icons.edit_note_rounded),
            ),
          if (!widget.optimal)
            IconButton(
              tooltip: 'Apagar o algoritmo',
              onPressed: _programController.program.isEmpty
                  ? null
                  : () => _programController.replaceAll([]),
              icon: const Icon(Icons.delete_sweep_rounded),
            ),
        ],
      ),
      bottomNavigationBar: LabPlayerControls(
        playing: _timer != null,
        finished: _hasRun && m.finished,
        speed: _speed,
        status: _executionStatus,
        error: runtimeError?.message,
        onPlay: _timer != null ? _pause : _play,
        onStep: m.finished ? null : _stepForward,
        onReset: _hasRun ? _reset : null,
        onSpeed: _setSpeed,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Stack(
            children: [
              ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  if (widget.optimal)
                    _OptimalCard(
                      challenge: _challenge,
                      measurements: _optimalMeasurements,
                    )
                  else ...[
                    _ChallengeHeader(problem: widget.problem),
                    const SizedBox(height: 14),
                    LabGoalCard(
                      challenge: _challenge,
                      steps: extractLogicSteps(widget.problem.logic),
                      hintsShown: _stats.hints,
                      onHint: _revealHint,
                      onSolution: _viewOptimalSolution,
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text('Estruturas (exemplo)', style: ProgressStyle.title(16)),
                  const SizedBox(height: 8),
                  LabMachineView(
                    machine: m,
                    variables: widget.optimal ? null : _programController,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    widget.optimal ? 'Algoritmo ótimo' : 'Seu algoritmo',
                    style: ProgressStyle.title(16),
                  ),
                  const SizedBox(height: 8),
                  // Debug-only: tree-shaken in release builds because kDebugMode is false.
                  if (kDebugMode) LabDevTools(controller: _programController),
                  LabCard(
                    padding: const EdgeInsets.fromLTRB(10, 10, 6, 6),
                    child: LabProgramEditor(
                      controller: _programController,
                      running: _hasRun ? m.currentBlock : null,
                      error: errorBlockId,
                    ),
                  ),
                  if (!widget.optimal) ...[
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed:
                          _isAnalyzing || _programController.program.isEmpty
                          ? null
                          : _analyze,
                      icon: _isAnalyzing
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.fact_check_rounded),
                      label: Text(
                        _isAnalyzing
                            ? 'Analisando...'
                            : 'Analisar meu algoritmo',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: ProgressStyle.blue,
                        minimumSize: const Size(48, 52),
                        textStyle: ProgressStyle.title(15, Colors.white),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    if (_verdict case final v?) ...[
                      const SizedBox(height: 14),
                      LabVerdictCard(verdict: v, challenge: _challenge),
                    ],
                  ],
                ],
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

/// Challenge top card: title, statement sheet, and "Monte os passos".
class _ChallengeHeader extends StatelessWidget {
  final LabProblem problem;

  const _ChallengeHeader({required this.problem});

  @override
  Widget build(BuildContext context) {
    return LabCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TrailTag(
            text: 'Desafio na Oficina',
            color: TrailStyle.accent,
            icon: Icons.handyman_rounded,
          ),
          const SizedBox(height: 8),
          Text(
            '${problem.id}. ${problem.title}',
            style: ProgressStyle.title(18),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              LabPillButton(
                label: 'Ver problema',
                icon: Icons.description_outlined,
                onPressed: () => showLabProblemSheet(context, problem),
              ),
              LabPillButton(
                label: 'Monte os passos',
                icon: Icons.format_list_numbered_rounded,
                color: TrailStyle.accent,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LabStepsScreen(problem: problem),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Optimal solution complexity card: Big-O tag, explanation, and chart.
class _OptimalCard extends StatelessWidget {
  final LabChallenge challenge;
  final List<LabComplexityPoint> measurements;

  const _OptimalCard({required this.challenge, required this.measurements});

  @override
  Widget build(BuildContext context) {
    return LabCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Complexidade', style: ProgressStyle.title(16)),
              ),
              const SizedBox(width: 8),
              TrailTag(
                text: bigO(challenge.optimalExponent),
                color: LabChartColors.optimal,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            challenge.bigONote,
            style: ProgressStyle.text(13, ProgressStyle.dark),
          ),
          const SizedBox(height: 12),
          LabComplexityChart(optimal: measurements),
          const SizedBox(height: 6),
          Text(
            'Toque no botão laranja para ver o algoritmo rodando no exemplo.',
            style: ProgressStyle.text(12.5),
          ),
        ],
      ),
    );
  }
}
