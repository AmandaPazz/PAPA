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

/// Logic Lab screen for a problem: freeform workspace with interactive blocks
/// (vector, table, grid, variables, note) that auto-saves. For problems with a
/// prepared challenge, opens the block algorithm editor instead.
class LabScreen extends StatefulWidget {
  final int problemId;

  /// Preloaded problem (otherwise fetched via [loadProblem]).
  final LabProblem? problem;
  final Future<LabProblem> Function(int id) loadProblem;
  final LabStorage storage;

  /// Challenge judge callback (overridable in tests).
  final LabJudge judge;

  /// Scratchpad mode for a challenge: opens only the freeform workspace.
  final bool scratch;

  const LabScreen({
    super.key,
    required this.problemId,
    this.problem,
    this.loadProblem = fetchLabProblem,
    this.storage = const LabStorage(),
    this.judge = judgeInBackground,
    this.scratch = false,
  });

  @override
  State<LabScreen> createState() => _LabScreenState();
}

class _LabScreenState extends State<LabScreen> {
  late Future<LabProblem> _problemFuture = _fetchProblem();
  late final LabChallenge? _challenge = widget.scratch
      ? null
      : labChallenges[widget.problemId];

  // Only created for the freeform workspace.
  LabWorkspace? _createdWorkspace;
  LabWorkspace get _workspace =>
      _createdWorkspace ??= LabWorkspace(
        widget.problemId,
        storage: widget.storage,
      )..load();

  final _scrollController = ScrollController();
  String? _newlyAddedId;

  Future<LabProblem> _fetchProblem() async =>
      widget.problem ?? widget.loadProblem(widget.problemId);

  @override
  void dispose() {
    _createdWorkspace?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _addBlock(LabBlockKind kind) {
    final block = _workspace.add(kind);
    setState(() => _newlyAddedId = block.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final end = _scrollController.position.maxScrollExtent;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scrollController.jumpTo(end);
      } else {
        _scrollController.animateTo(
          end,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _clearWorkspace() async {
    final confirmed = await showDialog<bool>(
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
    if (confirmed != true) return;
    await _workspace.clear();
    if (mounted) {
      showTrailToast(context, 'Área limpa', icon: Icons.check_rounded);
    }
  }

  Widget _buildLoadingOrError(AsyncSnapshot<LabProblem> snapshot) =>
      snapshot.hasError
      ? ProgressMessage(
          icon: Icons.cloud_off_rounded,
          title: 'Não foi possível abrir o problema.',
          buttonLabel: 'Tentar novamente',
          onPressed: () {
            final problemFuture = _fetchProblem();
            setState(() {
              _problemFuture = problemFuture;
            });
          },
        )
      : const ProgressSkeleton();

  @override
  Widget build(BuildContext context) {
    final challenge = _challenge;
    if (challenge != null) {
      return FutureBuilder<LabProblem>(
        future: _problemFuture,
        builder: (context, snapshot) => switch (snapshot.data) {
          final problem? => LabProgramScreen(
            problem: problem,
            challenge: challenge,
            storage: widget.storage,
            judge: widget.judge,
          ),
          null => Scaffold(
            backgroundColor: ProgressStyle.neutral,
            appBar: AppBar(
              backgroundColor: Colors.white,
              title: Text('Oficina', style: ProgressStyle.title(18)),
            ),
            body: _buildLoadingOrError(snapshot),
          ),
        },
      );
    }
    return Scaffold(
      backgroundColor: ProgressStyle.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(
          widget.scratch ? 'Rascunho' : 'Oficina',
          style: ProgressStyle.title(18),
        ),
        actions: [
          IconButton(
            tooltip: 'Limpar a área',
            onPressed: _clearWorkspace,
            icon: const Icon(Icons.delete_sweep_rounded),
          ),
        ],
      ),
      bottomNavigationBar: LabToolbox(onAdd: _addBlock),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: FutureBuilder<LabProblem>(
            future: _problemFuture,
            builder: (context, snapshot) {
              final problem = snapshot.data;
              if (problem == null) return _buildLoadingOrError(snapshot);
              return ListenableBuilder(
                listenable: _workspace,
                builder: (context, _) => ReorderableListView.builder(
                  scrollController: _scrollController,
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.only(bottom: 24),
                  header: _WorkspaceHeader(problem, scratch: widget.scratch),
                  footer: _workspace.loaded && _workspace.blocks.isEmpty
                      ? const _EmptyWorkspace()
                      : null,
                  itemCount: _workspace.blocks.length,
                  onReorderItem: _workspace.reorder,
                  proxyDecorator: (child, _, _) =>
                      Material(color: Colors.transparent, child: child),
                  itemBuilder: (context, i) {
                    final block = _workspace.blocks[i];
                    return LabBlockCard(
                      key: ValueKey(block.id),
                      block: block,
                      workspace: _workspace,
                      index: i,
                      animateIn: block.id == _newlyAddedId,
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Top header card: problem title, statement sheet, and "Monte os passos".
class _WorkspaceHeader extends StatelessWidget {
  final LabProblem problem;
  final bool scratch;

  const _WorkspaceHeader(this.problem, {required this.scratch});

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
              '${problem.id}. ${problem.title}',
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
      ),
    );
  }
}

class _EmptyWorkspace extends StatelessWidget {
  const _EmptyWorkspace();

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
