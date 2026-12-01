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

/// Juiz que analisa o programa.
typedef LabJudge = Future<LabVerdict> Function(
  LabChallenge desafio,
  List<LabStmt> programa,
);

LabVerdict _julgarNoIsolado((int, List<Map<String, dynamic>>) pedido) =>
    julgar(labChallenges[pedido.$1]!, LabStmt.listFromJson(pedido.$2));

/// Julga fora da linha da interface (não trava a tela).
Future<LabVerdict> julgarEmSegundoPlano(
  LabChallenge desafio,
  List<LabStmt> programa,
) => compute(_julgarNoIsolado, (
  desafio.problemId,
  LabStmt.listToJson(programa),
));

/// Desafio da Oficina: o aluno monta um algoritmo em blocos, roda passo a
/// passo no exemplo e manda analisar nos casos escondidos. Com [optimal],
/// mostra a solução ótima só para ver e rodar.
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
    this.judge = julgarEmSegundoPlano,
  });

  @override
  State<LabProgramScreen> createState() => _LabProgramScreenState();
}

class _LabProgramScreenState extends State<LabProgramScreen> {
  /// Passos máximos rodando na tela (protege de laço sem fim).
  static const _limiteNaTela = 20000;

  LabChallenge get _d => widget.challenge;

  late final _programa = LabProgramController(
    _d,
    program: widget.optimal ? _d.optimalProgram() : null,
    readOnly: widget.optimal,
  );
  late LabMachine _maquina = _nova();
  bool _rodou = false;
  Timer? _relogio;
  double _velocidade = 1;

  LabChallengeStats _situacao = const LabChallengeStats();
  LabVerdict? _veredito;
  bool _analisando = false;
  bool _confete = false;

  /// Medidas da solução ótima (no modo solução).
  late final _medidasOtimas = widget.optimal
      ? medir(_d, _d.optimalProgram()) ?? const <LabComplexityPoint>[]
      : const <LabComplexityPoint>[];

  @override
  void initState() {
    super.initState();
    widget.storage.loadChallenge(_d.problemId).then((s) {
      if (mounted) setState(() => _situacao = s);
    });
    if (!widget.optimal) {
      Future.wait([
        widget.storage.loadProgram(_d.problemId),
        widget.storage.loadVariables(_d.problemId),
      ]).then((r) {
        if (!mounted) return;
        final (salvo, criadas) = (r[0] as List<LabStmt>?, r[1] as List<String>);
        _programa.restoreCreated(criadas);
        if (salvo != null) _programa.replaceAll(salvo);
        setState(() => _maquina = _nova());
        _programa.addListener(_mudou);
      });
    }
  }

  @override
  void dispose() {
    _relogio?.cancel();
    _programa.dispose();
    super.dispose();
  }

  /// Máquina no exemplo; as variáveis criadas pelo aluno começam em 0.
  LabMachine _nova() {
    final w = _d.world(_d.example);
    return LabMachine(
      LabWorld(
        vectors: w.vectors,
        variables: {for (final v in _programa.created) v: 0, ...w.variables},
        markSizes: w.markSizes,
        lines: w.lines,
      ),
      _programa.program,
    );
  }

  /// Mudou o programa: salva, para de rodar e esquece a última análise.
  void _mudou() {
    widget.storage.saveProgram(
      _d.problemId,
      _programa.program,
      _programa.created,
    );
    _relogio?.cancel();
    setState(() {
      _relogio = null;
      _maquina = _nova();
      _rodou = false;
      _veredito = null;
    });
  }

  void _passo() {
    if (_maquina.finished) return _pausarRelogio();
    _maquina.step();
    if (!_maquina.finished && _maquina.ops >= _limiteNaTela) {
      _maquina.error = LabRunError(
        'Parou depois de $_limiteNaTela passos: parece um laço que não '
        'termina.',
        _maquina.currentBlock,
      );
    }
    if (_maquina.finished) _pausarRelogio();
  }

  void _proximo() {
    _pausarRelogio();
    setState(() {
      _rodou = true;
      _passo();
    });
  }

  void _tocar() {
    if (_maquina.finished) _maquina = _nova();
    _pausarRelogio();
    setState(() {
      _rodou = true;
      _relogio = Timer.periodic(
        Duration(milliseconds: (450 / _velocidade).round()),
        (_) => setState(_passo),
      );
    });
  }

  void _pausarRelogio() {
    _relogio?.cancel();
    _relogio = null;
  }

  void _pausar() {
    _pausarRelogio();
    if (mounted) setState(() {});
  }

  /// Área livre do desafio (vetor, tabela, grade...), salva à parte: não
  /// mexe no programa, na execução nem no juiz.
  void _abrirRascunho() {
    _pausar();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LabScreen(
          problemId: _d.problemId,
          problem: widget.problem,
          storage: widget.storage,
          scratch: true,
        ),
      ),
    );
  }

  void _reiniciar() {
    _pausarRelogio();
    setState(() {
      _maquina = _nova();
      _rodou = false;
    });
  }

  void _mudarVelocidade(double v) {
    setState(() => _velocidade = v);
    if (_relogio != null) _tocar();
  }

  Future<void> _analisar() async {
    _pausarRelogio();
    setState(() => _analisando = true);
    final v = await widget.judge(_d, copiarPrograma(_programa.program));
    if (!mounted) return;
    final s = _situacao.withVerdict(v);
    setState(() {
      _analisando = false;
      _veredito = v;
      _situacao = s;
      _confete = v.accepted;
    });
    await widget.storage.saveChallenge(_d.problemId, s);
  }

  Future<void> _dica() async {
    final s = _situacao.copyWith(hints: _situacao.hints + 1);
    setState(() => _situacao = s);
    await widget.storage.saveChallenge(_d.problemId, s);
  }

  Future<void> _verSolucao() async {
    final s = _situacao.copyWith(solutionViewed: true);
    setState(() => _situacao = s);
    await widget.storage.saveChallenge(_d.problemId, s);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LabProgramScreen(
          problem: widget.problem,
          challenge: _d,
          storage: widget.storage,
          optimal: true,
        ),
      ),
    );
  }

  String get _situacaoDaExecucao {
    final m = _maquina;
    if (!_rodou) {
      return _programa.program.isEmpty
          ? 'Monte o algoritmo e toque no botão laranja para rodar no exemplo.'
          : 'Toque no botão laranja para rodar no exemplo, ou avance passo a passo.';
    }
    if (m.finished && m.error == null) {
      return 'Terminou com ${milhares(m.ops)} operações. Resultado: '
          '${_d.describeOutput(_d.output(m))}.';
    }
    final bloco = todosOsBlocos(_programa.program)
        .where((s) => s.id == m.currentBlock)
        .firstOrNull;
    return 'Passo ${m.ops} · ${bloco == null ? '' : textoDoBloco(bloco)}';
  }

  @override
  Widget build(BuildContext context) {
    final m = _maquina;
    final erro = _rodou ? m.error : null;
    final blocoComErro = erro?.blockId ?? _veredito?.blockId;
    return Scaffold(
      backgroundColor: ProgressStyle.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: BetaTitle(widget.optimal ? 'Solução ótima' : 'Oficina'),
        actions: [
          if (!widget.optimal)
            IconButton(
              tooltip: 'Rascunho',
              onPressed: _abrirRascunho,
              icon: const Icon(Icons.edit_note_rounded),
            ),
          if (!widget.optimal)
            IconButton(
              tooltip: 'Apagar o algoritmo',
              onPressed: _programa.program.isEmpty
                  ? null
                  : () => _programa.replaceAll([]),
              icon: const Icon(Icons.delete_sweep_rounded),
            ),
        ],
      ),
      bottomNavigationBar: LabPlayerControls(
        playing: _relogio != null,
        finished: _rodou && m.finished,
        speed: _velocidade,
        status: _situacaoDaExecucao,
        error: erro?.message,
        onPlay: _relogio != null ? _pausar : _tocar,
        onStep: m.finished ? null : _proximo,
        onReset: _rodou ? _reiniciar : null,
        onSpeed: _mudarVelocidade,
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              if (widget.optimal)
                _CartaoOtimo(desafio: _d, medidas: _medidasOtimas)
              else ...[
                _Cabecalho(problema: widget.problem),
                const SizedBox(height: 14),
                LabGoalCard(
                  challenge: _d,
                  steps: passosDaLogica(widget.problem.logic),
                  hintsShown: _situacao.hints,
                  onHint: _dica,
                  onSolution: _verSolucao,
                ),
              ],
              const SizedBox(height: 18),
              Text('Estruturas (exemplo)', style: ProgressStyle.title(16)),
              const SizedBox(height: 8),
              LabMachineView(
                machine: m,
                variables: widget.optimal ? null : _programa,
              ),
              const SizedBox(height: 18),
              Text(
                widget.optimal ? 'Algoritmo ótimo' : 'Seu algoritmo',
                style: ProgressStyle.title(16),
              ),
              const SizedBox(height: 8),
              // Só em debug: em release o kDebugMode é falso e o código sai
              if (kDebugMode) LabDevTools(controller: _programa),
              LabCard(
                padding: const EdgeInsets.fromLTRB(10, 10, 6, 6),
                child: LabProgramEditor(
                  controller: _programa,
                  running: _rodou ? m.currentBlock : null,
                  error: blocoComErro,
                ),
              ),
              if (!widget.optimal) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _analisando || _programa.program.isEmpty
                      ? null
                      : _analisar,
                  icon: _analisando
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.fact_check_rounded),
                  label: Text(
                    _analisando ? 'Analisando...' : 'Analisar meu algoritmo',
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
                if (_veredito case final v?) ...[
                  const SizedBox(height: 14),
                  LabVerdictCard(verdict: v, challenge: _d),
                ],
              ],
            ],
          ),
          if (_confete)
            Positioned.fill(
              child: ConfettiBurst(
                preset: ConfettiPreset.cannons,
                onEnd: () => setState(() => _confete = false),
              ),
            ),
        ],
      ),
    );
  }
}

/// Topo do desafio: nome, enunciado e "Monte os passos".
class _Cabecalho extends StatelessWidget {
  final LabProblem problema;

  const _Cabecalho({required this.problema});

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
            '${problema.id}. ${problema.title}',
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
                onPressed: () => mostrarProblema(context, problema),
              ),
              LabPillButton(
                label: 'Monte os passos',
                icon: Icons.format_list_numbered_rounded,
                color: TrailStyle.accent,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LabStepsScreen(problem: problema),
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

/// Complexidade da solução ótima: O(...), a frase e o gráfico.
class _CartaoOtimo extends StatelessWidget {
  final LabChallenge desafio;
  final List<LabComplexityPoint> medidas;

  const _CartaoOtimo({required this.desafio, required this.medidas});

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
              TrailTag(
                text: bigO(desafio.optimalExponent),
                color: LabChartColors.optimal,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            desafio.bigONote,
            style: ProgressStyle.text(13, ProgressStyle.dark),
          ),
          const SizedBox(height: 12),
          LabComplexityChart(optimal: medidas),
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
