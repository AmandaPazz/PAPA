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
        // Card Destaque do Arco Meia-Lua (Fundo Ice Blue estilo Figma)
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
                  formatarPorcentagem(v),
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
              if (sugerido != null) ...[
                const SizedBox(height: 16),
                _sugestao(sugerido),
              ],
            ],
          ),
        ),

        // Grid 2x3 de Métricas
        _numeros(),

        // Mapa de Habilidades (Radar + Detalhamento por Área)
        ProgressCard(
          title: 'Mapa de Habilidades',
          info: explicarMapa(summary),
          child: SkillMap(summary: summary),
        ),

        // Desempenho por Dificuldade
        ProgressCard(
          title: 'Por Dificuldade',
          info: explicarDificuldades(summary),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [for (final d in summary.byDifficulty) _dificuldade(d)],
          ),
        ),
      ],
    );
  }

  Widget _sugestao(ProblemProgress problema) {
    return SizedBox(
      width: double.infinity,
      child: ActionChip(
        onPressed: () => onOpenQuiz(problema.problemId, problema.title),
        backgroundColor: Colors.white,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        label: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Próximo sugerido: ${problema.title}',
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

  Widget _numeros() {
    Widget numero(
      IconData icone,
      String rotulo,
      num valor,
      Color cor,
      String Function(double) formato,
      List<String> explicacao,
    ) => StatTile(
      icon: icone,
      label: rotulo,
      value: valor.toDouble(),
      valueColor: cor,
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
              ProgressStyle.blue,
              inteiro,
              explicarConcluidos(summary),
            ),
            numero(
              Icons.grade_outlined,
              'Média geral',
              summary.averageBestScore,
              ProgressStyle.dark,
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
              ProgressStyle.green,
              formatarPorcentagem,
              explicarAcerto(summary),
            ),
            numero(
              Icons.replay_rounded,
              'Tentativas',
              summary.totalAttempts,
              ProgressStyle.dark,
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
              ProgressStyle.blue,
              (v) => formatarTempo(v.round()),
              explicarTempo(summary),
            ),
            numero(
              Icons.local_fire_department_outlined,
              'Ofensiva',
              summary.currentStreakDays,
              ProgressStyle.orange,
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
    final cor = ProgressStyle.difficulty(d.key);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                '${d.label} (${d.completed}/${d.total})',
                style: ProgressStyle.strong(13, cor),
              ),
            ),
            Text(
              temNotas ? 'Média ${formatarNota(d.averageScore)}' : 'Sem notas',
              style: temNotas
                  ? ProgressStyle.strong(13, ProgressStyle.dark)
                  : ProgressStyle.text(13, ProgressStyle.muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedBar(
          value: d.completionRate,
          trigger: summary,
          color: cor,
          height: 8,
        ),
      ],
    );
  }
}
