import 'package:flutter/material.dart';

import '../components/lab_block_card.dart';
import '../components/lab_challenge_cards.dart';
import '../components/lab_finish_card.dart';
import '../components/lab_toolbox.dart';
import '../components/lab_widgets.dart';
import '../components/progress_style.dart';
import '../components/progress_widgets.dart';
import '../components/trail_celebration.dart';
import '../components/trail_style.dart';
import '../components/trail_toast.dart';
import '../controllers/lab_workspace.dart';
import '../models/lab_block.dart';
import '../models/lab_challenge.dart';
import '../models/lab_challenges.dart';
import '../models/lab_steps.dart';
import '../services/lab_service.dart';
import '../services/lab_storage.dart';
import 'lab_solution_screen.dart';
import 'lab_steps_screen.dart';

/// Laboratório de um problema: área de trabalho com blocos (vetor, tabela,
/// grade, variáveis, anotação) que o aluno monta livremente. Salva sozinho.
/// Nos problemas com desafio preparado, a área já começa com o exemplo e há
/// objetivo, dicas, resposta para conferir e a solução ótima.
class LabScreen extends StatefulWidget {
  final int problemId;

  /// Problema já carregado (senão é buscado pelo [loadProblem]).
  final LabProblem? problem;
  final Future<LabProblem> Function(int id) loadProblem;
  final LabStorage storage;

  const LabScreen({
    super.key,
    required this.problemId,
    this.problem,
    this.loadProblem = buscarProblemaDoLab,
    this.storage = const LabStorage(),
  });

  @override
  State<LabScreen> createState() => _LabScreenState();
}

class _LabScreenState extends State<LabScreen> {
  late Future<LabProblem> _problema = _buscar();
  late final LabChallenge? _desafio = labChallenges[widget.problemId];
  late final _area = LabWorkspace(
    widget.problemId,
    storage: widget.storage,
    initial: _desafio?.initialBlocks,
  )..load();
  final _rolagem = ScrollController();
  String? _novo;

  // Desafio preparado: situação salva, último retorno e confete
  LabChallengeStats _situacao = const LabChallengeStats();
  LabAnswerFeedback? _retorno;
  bool _confete = false;

  @override
  void initState() {
    super.initState();
    if (_desafio != null) {
      widget.storage.loadChallenge(widget.problemId).then((s) {
        if (mounted) setState(() => _situacao = s);
      });
    }
  }

  Future<void> _salvarSituacao(LabChallengeStats s) {
    setState(() => _situacao = s);
    return widget.storage.saveChallenge(widget.problemId, s);
  }

  Future<void> _conferir(String resposta) async {
    final retorno = _desafio!.check(resposta);
    setState(() {
      _retorno = retorno;
      _confete = retorno.correct;
    });
    await _salvarSituacao(
      _situacao.copyWith(
        attempts: _situacao.attempts + 1,
        solved: _situacao.solved || retorno.correct,
      ),
    );
  }

  Future<void> _dica() =>
      _salvarSituacao(_situacao.copyWith(hints: _situacao.hints + 1));

  Future<void> _verSolucao(LabProblem problema) async {
    await _salvarSituacao(_situacao.copyWith(solutionViewed: true));
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LabSolutionScreen(
          challenge: _desafio!,
          title: '${problema.id}. ${problema.title}',
        ),
      ),
    );
  }

  Future<LabProblem> _buscar() async =>
      widget.problem ?? widget.loadProblem(widget.problemId);

  @override
  void dispose() {
    _area.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  void _adicionar(LabBlockKind kind) {
    final bloco = _area.add(kind);
    setState(() => _novo = bloco.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_rolagem.hasClients) return;
      final fim = _rolagem.position.maxScrollExtent;
      if (MediaQuery.disableAnimationsOf(context)) {
        _rolagem.jumpTo(fim);
      } else {
        _rolagem.animateTo(
          fim,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _limpar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text('Limpar a área?', style: ProgressStyle.title(17)),
        content: Text(
          'Todos os blocos deste problema serão apagados.',
          style: ProgressStyle.text(14, ProgressStyle.body),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ProgressStyle.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Limpar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _area.clear();
    if (mounted) {
      showTrailToast(context, 'Área limpa', icon: Icons.check_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ProgressStyle.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text('Laboratório', style: ProgressStyle.title(18)),
        actions: [
          IconButton(
            tooltip: 'Limpar a área',
            onPressed: _limpar,
            icon: const Icon(Icons.delete_sweep_rounded),
          ),
        ],
      ),
      bottomNavigationBar: LabToolbox(onAdd: _adicionar),
      body: FutureBuilder<LabProblem>(
        future: _problema,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ProgressMessage(
              icon: Icons.cloud_off_rounded,
              title: 'Não foi possível abrir o problema.',
              buttonLabel: 'Tentar novamente',
              onPressed: () => setState(() => _problema = _buscar()),
            );
          }
          final problema = snapshot.data;
          if (problema == null) return const ProgressSkeleton();
          final desafio = _desafio;
          final lista = ListenableBuilder(
            listenable: _area,
            builder: (context, _) => ReorderableListView.builder(
              scrollController: _rolagem,
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.only(bottom: 24),
              header: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Cabecalho(problema, desafio: desafio != null),
                  if (desafio != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: LabGoalCard(
                        challenge: desafio,
                        steps: passosDaLogica(problema.logic),
                        hintsShown: _situacao.hints,
                        onHint: _dica,
                        onSolution: () => _verSolucao(problema),
                      ),
                    ),
                ],
              ),
              footer: desafio != null
                  ? _Resposta(
                      desafio: desafio,
                      situacao: _situacao,
                      retorno: _retorno,
                      onCheck: _conferir,
                      onSolution: () => _verSolucao(problema),
                    )
                  : _area.loaded && _area.blocks.isEmpty
                  ? const _Vazio()
                  : null,
              itemCount: _area.blocks.length,
              onReorderItem: _area.reorder,
              proxyDecorator: (filho, _, _) =>
                  Material(color: Colors.transparent, child: filho),
              itemBuilder: (context, i) {
                final bloco = _area.blocks[i];
                return LabBlockCard(
                  key: ValueKey(bloco.id),
                  block: bloco,
                  workspace: _area,
                  index: i,
                  animateIn: bloco.id == _novo,
                );
              },
            ),
          );
          return Stack(
            children: [
              lista,
              if (_confete)
                Positioned.fill(
                  child: ConfettiBurst(
                    preset: ConfettiPreset.cannons,
                    onEnd: () => setState(() => _confete = false),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Topo da área: nome do problema, enunciado e "Monte os passos".
class _Cabecalho extends StatelessWidget {
  final LabProblem problema;
  final bool desafio;

  const _Cabecalho(this.problema, {required this.desafio});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: LabCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            desafio
                ? const TrailTag(
                    text: 'Desafio no Lab',
                    color: TrailStyle.accent,
                    icon: Icons.science_rounded,
                  )
                : const TrailTag(
                    text: 'Laboratório livre',
                    color: ProgressStyle.blue,
                    icon: Icons.science_rounded,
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
      ),
    );
  }
}

class _Vazio extends StatelessWidget {
  const _Vazio();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),
      child: Column(
        children: [
          const Icon(
            Icons.construction_rounded,
            size: 40,
            color: ProgressStyle.muted,
          ),
          const SizedBox(height: 10),
          Text(
            'Sua área está vazia',
            style: ProgressStyle.title(16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Escolha uma ferramenta abaixo para montar vetores, tabelas, '
            'grades e contas do problema.',
            style: ProgressStyle.text(13),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Fim da área num desafio: o campo de resposta ou, resolvido, o cartão de
/// comemoração.
class _Resposta extends StatelessWidget {
  final LabChallenge desafio;
  final LabChallengeStats situacao;
  final LabAnswerFeedback? retorno;
  final ValueChanged<String> onCheck;
  final VoidCallback onSolution;

  const _Resposta({
    required this.desafio,
    required this.situacao,
    required this.retorno,
    required this.onCheck,
    required this.onSolution,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: AnimatedSwitcher(
        duration: labDuration(context, 350),
        child: situacao.solved
            ? LabFinishCard(
                key: const ValueKey('resolvido'),
                title: 'Desafio resolvido!',
                message:
                    retorno?.message ??
                    'Você já resolveu este desafio. Que tal ver a solução '
                        'ótima rodando?',
                stats: [
                  LabStat(
                    'Tentativas',
                    '${situacao.attempts}',
                    ProgressStyle.blue,
                  ),
                  LabStat('Dicas', '${situacao.hints}', TrailStyle.accent),
                  LabStat(
                    'Solução',
                    situacao.solutionViewed ? 'vista' : 'não vista',
                    ProgressStyle.green,
                  ),
                ],
                actions: [
                  FilledButton.icon(
                    style: TrailStyle.ctaButton,
                    onPressed: onSolution,
                    icon: const Icon(Icons.play_circle_outline_rounded),
                    label: const Text('Ver solução ótima'),
                  ),
                ],
              )
            : LabAnswerCard(
                key: const ValueKey('resposta'),
                challenge: desafio,
                feedback: retorno,
                attempts: situacao.attempts,
                onCheck: onCheck,
              ),
      ),
    );
  }
}
