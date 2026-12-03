import 'package:flutter/material.dart';

import '../models/problem_progress.dart';
import '../models/progress_summary.dart';
import 'progress_charts.dart';
import 'progress_explanations.dart';
import 'progress_style.dart';
import 'progress_widgets.dart';
import 'skill_map.dart';

/// "Visão Geral" tab on the progress screen.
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
    final suggested = summary.highlights.suggestedNextProblem;

    return ProgressPage(
      onRefresh: onRefresh,
      children: [
        // Highlight card with semicircular progress arc (Ice Blue background)
        Container(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
          decoration: BoxDecoration(
            color: ProgressStyle.softBlue,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              SemicircleProgress(
                value: summary.completionRate,
                trigger: summary,
                builder: (v) => Text(
                  formatPercentage(v),
                  style: ProgressStyle.title(32, ProgressStyle.dark),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${summary.completedProblems} de ${summary.totalProblems} '
                'problemas concluídos',
                textAlign: TextAlign.center,
                style: ProgressStyle.strong(12.5, ProgressStyle.body),
              ),
              if (suggested != null) ...[
                const SizedBox(height: 16),
                _buildSuggestionChip(suggested),
              ],
            ],
          ),
        ),

        // 2x3 metrics grid
        _buildMetricsGrid(),

        // Skill map (radar chart + area breakdown)
        ProgressCard(
          title: 'Mapa de Habilidades',
          info: explainSkillMap(summary),
          child: SkillMap(summary: summary),
        ),

        // Performance by difficulty
        ProgressCard(
          title: 'Por Dificuldade',
          info: explainDifficulties(summary),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              for (final d in summary.byDifficulty) _buildDifficultyRow(d),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSuggestionChip(ProblemProgress problem) {
    return SizedBox(
      width: double.infinity,
      child: ActionChip(
        onPressed: () => onOpenQuiz(problem.problemId, problem.title),
        backgroundColor: Colors.white,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        label: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Próximo sugerido: ${problem.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ProgressStyle.strong(12.5, ProgressStyle.blue),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right_rounded,
              color: ProgressStyle.blue,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricsGrid() {
    Widget buildTile(
      IconData icon,
      String label,
      num value,
      Color color,
      String Function(double) format,
      List<String> info,
    ) => StatTile(
      icon: icon,
      label: label,
      value: value.toDouble(),
      valueColor: color,
      format: format,
      trigger: summary,
      info: info,
    );
    String formatInt(double v) => '${v.round()}';

    return Column(
      spacing: 12,
      children: [
        EqualColumns(
          children: [
            buildTile(
              Icons.check_circle_outline_rounded,
              'Concluídos',
              summary.completedProblems,
              ProgressStyle.blue,
              formatInt,
              explainCompleted(summary),
            ),
            buildTile(
              Icons.grade_outlined,
              'Média geral',
              summary.averageBestScore,
              ProgressStyle.dark,
              formatScore,
              explainAverage(summary),
            ),
          ],
        ),
        EqualColumns(
          children: [
            buildTile(
              Icons.track_changes_rounded,
              'Taxa de acerto',
              summary.accuracy,
              ProgressStyle.green,
              formatPercentage,
              explainAccuracy(summary),
            ),
            buildTile(
              Icons.replay_rounded,
              'Tentativas',
              summary.totalAttempts,
              ProgressStyle.dark,
              formatInt,
              explainAttempts(summary),
            ),
          ],
        ),
        EqualColumns(
          children: [
            buildTile(
              Icons.schedule_rounded,
              'Tempo estudo',
              summary.totalTimeSeconds,
              ProgressStyle.blue,
              (v) => formatDuration(v.round()),
              explainStudyTime(summary),
            ),
            buildTile(
              Icons.local_fire_department_outlined,
              'Ofensiva',
              summary.currentStreakDays,
              ProgressStyle.orange,
              (v) => formatQuantity(v.round(), 'dia', 'dias'),
              explainStreak(summary),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDifficultyRow(DifficultyProgress d) {
    final hasScores = summary.problems.any(
      (p) => p.difficulty == d.key && p.bestScore != null,
    );
    final color = ProgressStyle.difficulty(d.key);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 2,
          children: [
            Text(
              '${d.label} (${d.completed}/${d.total})',
              style: ProgressStyle.strong(13, color),
            ),
            Text(
              hasScores ? 'Média ${formatScore(d.averageScore)}' : 'Sem notas',
              style: hasScores
                  ? ProgressStyle.strong(13, ProgressStyle.dark)
                  : ProgressStyle.text(13, ProgressStyle.muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedBar(
          value: d.completionRate,
          trigger: summary,
          color: color,
          height: 8,
        ),
      ],
    );
  }
}
