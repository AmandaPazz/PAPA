import 'package:flutter/material.dart';

import '../models/progress_summary.dart';
import 'progress_charts.dart';
import 'progress_explanations.dart';
import 'progress_style.dart';
import 'progress_widgets.dart';
import 'study_calendar.dart';

/// "Evolução" tab on the progress screen.
class ProgressEvolutionTab extends StatelessWidget {
  final ProgressSummary summary;
  final Future<void> Function() onRefresh;

  const ProgressEvolutionTab({
    super.key,
    required this.summary,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final evolution = summary.scoreEvolution;

    return ProgressPage(
      onRefresh: onRefresh,
      children: [
        ProgressCard(
          title: 'Notas por Tentativa',
          info: explainScores(summary),
          trailing: evolution == null
              ? null
              : PillLabel(
                  text: '${formatEvolution(evolution)} evolução',
                  color: evolution < 0
                      ? ProgressStyle.orange
                      : ProgressStyle.green,
                ),
          child: summary.scoreTimeline.isEmpty
              ? Text(
                  'Responda um problema para ver sua evolução.',
                  style: ProgressStyle.text(13),
                )
              : ScoreLineChart(points: summary.scoreTimeline, trigger: summary),
        ),
        ProgressCard(
          title: 'Frequência de Estudo',
          child: StudyCalendar(summary: summary),
        ),
      ],
    );
  }
}
