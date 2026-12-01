import 'package:flutter/material.dart';

import '../components/lab_block_card.dart';
import '../components/lab_toolbox.dart';
import '../components/lab_widgets.dart';
import '../components/progress_style.dart';
import '../components/progress_widgets.dart';
import '../components/trail_style.dart';
import '../components/trail_toast.dart';
import '../controllers/lab_workspace.dart';
import '../models/lab_block.dart';
import '../models/lab_challenge.dart';
import '../models/lab_challenges.dart';
import '../services/lab_service.dart';
import '../services/lab_storage.dart';
import 'lab_program_screen.dart';
import 'lab_steps_screen.dart';

/// Oficina de um problema: área de trabalho com blocos (vetor, tabela,
/// grade, variáveis, anotação) que o aluno monta livremente. Salva sozinho.
/// Nos problemas com desafio preparado, abre o montador de algoritmos.
class LabScreen extends StatefulWidget {
  final int problemId;

  /// Problema já carregado (senão é buscado pelo [loadProblem]).
  final LabProblem? problem;
  final Future<LabProblem> Function(int id) loadProblem;
  final LabStorage storage;

  /// Juiz dos desafios (troque nos testes).
  final LabJudge judge;

  /// Rascunho de um desafio: só a área livre, sem o montador.
  final bool scratch;

  const LabScreen({
    super.key,
    required this.problemId,
    this.problem,
    this.loadProblem = buscarProblemaDoLab,
    this.storage = const LabStorage(),
    this.judge = julgarEmSegundoPlano,
    this.scratch = false,
  });

  @override
  State<LabScreen> createState() => _LabScreenState();
}

class _LabScreenState extends State<LabScreen> {
  late Future<LabProblem> _problema = _buscar();
  late final LabChallenge? _desafio = widget.scratch
      ? null
      : labChallenges[widget.problemId];

  // Só existe na oficina livre (criada quando usada)
  LabWorkspace? _areaCriada;
  LabWorkspace get _area =>
      _areaCriada ??= LabWorkspace(widget.problemId, storage: widget.storage)
        ..load();

  final _rolagem = ScrollController();
  String? _novo;

  Future<LabProblem> _buscar() async =>
      widget.problem ?? widget.loadProblem(widget.problemId);

  @override
  void dispose() {
    _areaCriada?.dispose();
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

  Widget _carregando(AsyncSnapshot<LabProblem> snapshot) => snapshot.hasError
      ? ProgressMessage(
          icon: Icons.cloud_off_rounded,
          title: 'Não foi possível abrir o problema.',
          buttonLabel: 'Tentar novamente',
          onPressed: () {
            final problema = _buscar();
            setState(() {
              _problema = problema;
            });
          },
        )
      : const ProgressSkeleton();

  @override
  Widget build(BuildContext context) {
    final desafio = _desafio;
    if (desafio != null) {
      return FutureBuilder<LabProblem>(
        future: _problema,
        builder: (context, snapshot) => switch (snapshot.data) {
          final problema? => LabProgramScreen(
            problem: problema,
            challenge: desafio,
            storage: widget.storage,
            judge: widget.judge,
          ),
          null => Scaffold(
            backgroundColor: ProgressStyle.neutral,
            appBar: AppBar(
              backgroundColor: Colors.white,
              title: const BetaTitle('Oficina'),
            ),
            body: _carregando(snapshot),
          ),
        },
      );
    }
    return Scaffold(
      backgroundColor: ProgressStyle.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: BetaTitle(widget.scratch ? 'Rascunho' : 'Oficina'),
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
          final problema = snapshot.data;
          if (problema == null) return _carregando(snapshot);
          return ListenableBuilder(
            listenable: _area,
            builder: (context, _) => ReorderableListView.builder(
              scrollController: _rolagem,
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.only(bottom: 24),
              header: _Cabecalho(problema, scratch: widget.scratch),
              footer: _area.loaded && _area.blocks.isEmpty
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
        },
      ),
    );
  }
}

/// Topo da área: nome do problema, enunciado e "Monte os passos".
class _Cabecalho extends StatelessWidget {
  final LabProblem problema;
  final bool scratch;

  const _Cabecalho(this.problema, {required this.scratch});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: LabCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TrailTag(
              text: scratch ? 'Rascunho do desafio' : 'Oficina livre',
              color: ProgressStyle.blue,
              icon: scratch ? Icons.edit_note_rounded : Icons.handyman_rounded,
            ),
            const SizedBox(height: 8),
            Text(
              '${problema.id}. ${problema.title}',
              style: ProgressStyle.title(18),
            ),
            if (scratch) ...[
              const SizedBox(height: 4),
              Text(
                'Espaço livre para testar ideias. Nada daqui muda o seu '
                'algoritmo nem a análise.',
                style: ProgressStyle.text(13),
              ),
            ],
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
