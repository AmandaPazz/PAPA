import 'package:flutter/material.dart';

import '../components/lab_widgets.dart';
import '../components/progress_style.dart';
import '../components/progress_widgets.dart';
import '../components/trail_style.dart';
import '../models/lab_challenges.dart';
import '../services/lab_service.dart';
import '../services/lab_storage.dart';
import 'lab_screen.dart';

/// Display status of a prepared Logic Lab challenge in the list.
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

/// Logic Lab home screen: lists all problems, with prepared challenges shown
/// first.
class LabHomeScreen extends StatefulWidget {
  final LabProblemsLoader loadProblems;
  final LabStorage storage;

  const LabHomeScreen({
    super.key,
    this.loadProblems = fetchLabProblems,
    this.storage = const LabStorage(),
  });

  @override
  State<LabHomeScreen> createState() => _LabHomeScreenState();
}

class _LabHomeScreenState extends State<LabHomeScreen> {
  late Future<List<LabProblem>> _problems = widget.loadProblems();
  late Future<Map<int, LabChallengeStats>> _statuses = _loadStatuses();

  Future<Map<int, LabChallengeStats>> _loadStatuses() async => {
    for (final id in labChallengeIds)
      id: await widget.storage.loadChallenge(id),
  };

  Future<void> _openProblem(LabProblem p) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            LabScreen(problemId: p.id, problem: p, storage: widget.storage),
      ),
    );
    // Refresh challenge statuses upon return without passing a Future to setState.
    final statuses = await _loadStatuses();
    if (!mounted) return;
    setState(() {
      _statuses = Future.value(statuses);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ProgressStyle.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text('Oficina', style: ProgressStyle.title(18)),
      ),
      body: FutureBuilder<List<LabProblem>>(
        future: _problems,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ProgressMessage(
              icon: Icons.cloud_off_rounded,
              title: 'Não foi possível carregar os problemas.',
              buttonLabel: 'Tentar novamente',
              onPressed: () {
                final problems = widget.loadProblems();
                setState(() {
                  _problems = problems;
                });
              },
            );
          }
          final allProblems = snapshot.data;
          if (allProblems == null) return const ProgressSkeleton();
          final challenges = [
            for (final id in labChallengeIds)
              ...allProblems.where((p) => p.id == id),
          ];
          final others = allProblems.where(
            (p) => !labChallengeIds.contains(p.id),
          );
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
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
                    'Seu progresso na Oficina fica salvo localmente neste aparelho.',
                    style: ProgressStyle.text(12, ProgressStyle.muted),
                  ),
                  const SizedBox(height: 18),
                  Text('Desafios na Oficina', style: ProgressStyle.title(17)),
                  const SizedBox(height: 10),
                  for (final p in challenges)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FutureBuilder<Map<int, LabChallengeStats>>(
                        future: _statuses,
                        builder: (_, s) => _ProblemRow(
                          problem: p,
                          status: LabChallengeStatus.of(
                            s.data?[p.id] ?? const LabChallengeStats(),
                          ),
                          onTap: () => _openProblem(p),
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Text('Oficina livre', style: ProgressStyle.title(17)),
                  const SizedBox(height: 10),
                  for (final p in others)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ProblemRow(
                        problem: p,
                        onTap: () => _openProblem(p),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A problem item in the list; challenges display a badge and status tag.
class _ProblemRow extends StatelessWidget {
  final LabProblem problem;

  /// Challenge status; null for problems without a prepared challenge.
  final LabChallengeStatus? status;
  final VoidCallback onTap;

  const _ProblemRow({required this.problem, required this.onTap, this.status});

  @override
  Widget build(BuildContext context) {
    final isChallenge = status != null;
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
              color: isChallenge
                  ? TrailStyle.tint(TrailStyle.accent)
                  : ProgressStyle.softBlue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isChallenge ? Icons.handyman_rounded : Icons.handyman_outlined,
              color: isChallenge ? TrailStyle.accent : ProgressStyle.blue,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isChallenge) ...[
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
                  '${problem.id}. ${problem.title}',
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
