import 'package:flutter/material.dart';

import '../components/lab_widgets.dart';
import '../components/progress_style.dart';
import '../components/progress_widgets.dart';
import '../components/trail_style.dart';
import '../models/lab_challenges.dart';
import '../services/lab_service.dart';
import '../services/lab_storage.dart';
import 'lab_screen.dart';

/// Situação de um desafio preparado mostrada na lista.
enum LabChallengeStatus {
  fresh('Novo', ProgressStyle.blue),
  started('Em andamento', TrailStyle.accent),
  solved('Resolvido', ProgressStyle.green);

  const LabChallengeStatus(this.label, this.color);
  final String label;
  final Color color;

  static LabChallengeStatus of(LabChallengeStats s) => s.solved
      ? solved
      : s.started
      ? started
      : fresh;
}

/// Início do Laboratório: todos os problemas, com os três desafios
/// preparados primeiro.
class LabHomeScreen extends StatefulWidget {
  final LabProblemsLoader loadProblems;
  final LabStorage storage;

  const LabHomeScreen({
    super.key,
    this.loadProblems = buscarProblemasDoLab,
    this.storage = const LabStorage(),
  });

  @override
  State<LabHomeScreen> createState() => _LabHomeScreenState();
}

class _LabHomeScreenState extends State<LabHomeScreen> {
  late Future<List<LabProblem>> _problemas = widget.loadProblems();
  late Future<Map<int, LabChallengeStats>> _situacoes = _lerSituacoes();

  Future<Map<int, LabChallengeStats>> _lerSituacoes() async => {
    for (final id in labChallengeIds)
      id: await widget.storage.loadChallenge(id),
  };

  Future<void> _abrir(LabProblem p) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            LabScreen(problemId: p.id, problem: p, storage: widget.storage),
      ),
    );
    // Volta com a situação dos desafios atualizada: lê primeiro e só depois
    // troca, sem devolver um Future ao setState
    final situacoes = await _lerSituacoes();
    if (!mounted) return;
    setState(() {
      _situacoes = Future.value(situacoes);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ProgressStyle.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const BetaTitle('Oficina'),
      ),
      body: FutureBuilder<List<LabProblem>>(
        future: _problemas,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ProgressMessage(
              icon: Icons.cloud_off_rounded,
              title: 'Não foi possível carregar os problemas.',
              buttonLabel: 'Tentar novamente',
              onPressed: () {
                final problemas = widget.loadProblems();
                setState(() {
                  _problemas = problemas;
                });
              },
            );
          }
          final todos = snapshot.data;
          if (todos == null) return const ProgressSkeleton();
          final desafios = [
            for (final id in labChallengeIds) ...todos.where((p) => p.id == id),
          ];
          final outros = todos.where((p) => !labChallengeIds.contains(p.id));
          return ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Text(
                'Monte vetores, tabelas e grades para entender cada problema.',
                style: ProgressStyle.text(13.5, ProgressStyle.body),
              ),
              const SizedBox(height: 6),
              Text(
                'Funcionalidade em teste: seu progresso aqui fica salvo só '
                'neste aparelho.',
                style: ProgressStyle.text(12, ProgressStyle.muted),
              ),
              const SizedBox(height: 18),
              Text('Desafios na Oficina', style: ProgressStyle.title(17)),
              const SizedBox(height: 10),
              for (final p in desafios)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FutureBuilder<Map<int, LabChallengeStats>>(
                    future: _situacoes,
                    builder: (_, s) => _Linha(
                      problema: p,
                      status: LabChallengeStatus.of(
                        s.data?[p.id] ?? const LabChallengeStats(),
                      ),
                      onTap: () => _abrir(p),
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Text('Oficina livre', style: ProgressStyle.title(17)),
              const SizedBox(height: 10),
              for (final p in outros)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _Linha(problema: p, onTap: () => _abrir(p)),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Um problema na lista; os desafios mostram a etiqueta e a situação.
class _Linha extends StatelessWidget {
  final LabProblem problema;

  /// Situação do desafio; nula nos problemas sem desafio preparado.
  final LabChallengeStatus? status;
  final VoidCallback onTap;

  const _Linha({required this.problema, required this.onTap, this.status});

  @override
  Widget build(BuildContext context) {
    final desafio = status != null;
    return LabCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: desafio
                  ? TrailStyle.tint(TrailStyle.accent)
                  : ProgressStyle.softBlue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              desafio ? Icons.handyman_rounded : Icons.handyman_outlined,
              color: desafio ? TrailStyle.accent : ProgressStyle.blue,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (desafio) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      const TrailTag(
                        text: 'Desafio na Oficina',
                        color: TrailStyle.accent,
                      ),
                      TrailTag(text: status!.label, color: status!.color),
                    ],
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  '${problema.id}. ${problema.title}',
                  style: ProgressStyle.strong(14.5),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: ProgressStyle.muted),
        ],
      ),
    );
  }
}
