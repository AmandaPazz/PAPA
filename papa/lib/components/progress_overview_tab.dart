import 'package:flutter/material.dart';

import '../models/problem_progress.dart';
import '../models/progress_summary.dart';
import 'progress_charts.dart';
import 'progress_explanations.dart';
import 'progress_style.dart';
import 'progress_widgets.dart';
import 'skill_map.dart';

/// Aba "Visão Geral" da tela de progresso.
class ProgressOverviewTab extends StatelessWidget {
  final ProgressSummary summary;
  final Future<void> Function() onRefresh;
  final void Function(int problemId, String title) onOpenQuiz;

  const ProgressOverviewTab({
    super.key,
    required this.summary,
    required this.onRefresh,
    required this.onOpenQuiz,
  });

  @override
  Widget build(BuildContext context) {
    final sugerido = summary.highlights.suggestedNextProblem;

    return ProgressPage(
      onRefresh: onRefresh,
      children: [
        ProgressCard(
          child: Column(
            children: [
              SemicircleProgress(
                value: summary.completionRate,
                trigger: summary,
                builder: (v) => Text(
                  formatarPorcentagem(v),
                  style: ProgressStyle.title(34),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${summary.completedProblems} de ${summary.totalProblems} '
                'problemas concluídos',
                textAlign: TextAlign.center,
                style: ProgressStyle.text(13.5),
              ),
              if (sugerido != null) ...[
                const SizedBox(height: 14),
                _sugestao(sugerido),
              ],
            ],
          ),
        ),
        _numeros(),
        ProgressCard(
          title: 'Mapa de Habilidades',
          info: explicarMapa(summary),
          child: SkillMap(summary: summary),
        ),
        ProgressCard(
          title: 'Por Dificuldade',
          info: explicarDificuldades(summary),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [for (final d in summary.byDifficulty) _dificuldade(d)],
          ),
        ),
      ],
    );
  }

  Widget _sugestao(ProblemProgress problema) {
    return ActionChip(
      onPressed: () => onOpenQuiz(problema.problemId, problema.title),
      backgroundColor: ProgressStyle.softBlue,
      side: BorderSide.none,
      avatar: const Icon(
        Icons.play_arrow_rounded,
        color: ProgressStyle.blue,
        size: 20,
      ),
      label: Text(
        'Próximo sugerido: ${problema.title}',
        overflow: TextOverflow.ellipsis,
        style: ProgressStyle.strong(13, ProgressStyle.blue),
      ),
    );
  }

  Widget _numeros() {
    Widget numero(
      IconData icone,
      String rotulo,
      num valor,
      String Function(double) formato,
      List<String> explicacao,
    ) => StatTile(
      icon: icone,
      label: rotulo,
      value: valor.toDouble(),
      format: formato,
      trigger: summary,
      info: explicacao,
    );
    String inteiro(double v) => '${v.round()}';

    return Column(
      spacing: 12,
      children: [
        EqualColumns(
          children: [
            numero(
              Icons.check_circle_outline_rounded,
              'Concluídos',
              summary.completedProblems,
              inteiro,
              explicarConcluidos(summary),
            ),
            numero(
              Icons.grade_outlined,
              'Média geral',
              summary.averageBestScore,
              formatarNota,
              explicarMedia(summary),
            ),
          ],
        ),
        EqualColumns(
          children: [
            numero(
              Icons.track_changes_rounded,
              'Taxa de acerto',
              summary.accuracy,
              formatarPorcentagem,
              explicarAcerto(summary),
            ),
            numero(
              Icons.replay_rounded,
              'Tentativas',
              summary.totalAttempts,
              inteiro,
              explicarTentativas(summary),
            ),
          ],
        ),
        EqualColumns(
          children: [
            numero(
              Icons.schedule_rounded,
              'Tempo estudo',
              summary.totalTimeSeconds,
              (v) => formatarTempo(v.round()),
              explicarTempo(summary),
            ),
            numero(
              Icons.local_fire_department_outlined,
              'Ofensiva',
              summary.currentStreakDays,
              (v) => formatarQuantidade(v.round(), 'dia', 'dias'),
              explicarOfensiva(summary),
            ),
          ],
        ),
      ],
    );
  }

  Widget _dificuldade(DifficultyProgress d) {
    final temNotas = summary.problems.any(
      (p) => p.difficulty == d.key && p.bestScore != null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${d.label} (${d.completed}/${d.total})  '
          '${temNotas ? 'Média ${formatarNota(d.averageScore)}' : 'Sem notas'}',
          style: ProgressStyle.strong(13),
        ),
        const SizedBox(height: 6),
        AnimatedBar(
          value: d.completionRate,
          trigger: summary,
          color: ProgressStyle.difficulty(d.key),
        ),
      ],
    );
  }
}
