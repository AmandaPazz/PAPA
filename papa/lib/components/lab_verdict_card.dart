import 'package:flutter/material.dart';

import '../models/lab_challenge.dart';
import 'lab_complexity_chart.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Accent color and icon for each judge verdict kind.
(Color, IconData) verdictAppearance(LabVerdictKind k) => switch (k) {
  LabVerdictKind.accepted => (ProgressStyle.green, Icons.check_circle_rounded),
  LabVerdictKind.wrongAnswer => (TrailStyle.accent, Icons.cancel_rounded),
  LabVerdictKind.timeLimit => (ProgressStyle.red, Icons.timer_off_rounded),
  LabVerdictKind.runtimeError => (ProgressStyle.red, Icons.error_rounded),
};

/// Judge verdict card shown after "Analisar meu algoritmo".
class LabVerdictCard extends StatelessWidget {
  final LabVerdict verdict;
  final LabChallenge challenge;

  const LabVerdictCard({
    super.key,
    required this.verdict,
    required this.challenge,
  });

  @override
  Widget build(BuildContext context) {
    final v = verdict;
    final (color, icon) = verdictAppearance(v.kind);
    return Semantics(
      container: true,
      liveRegion: true,
      child: LabCard(
        borderColor: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    v.kind.label,
                    style: ProgressStyle.title(18, color),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...switch (v.kind) {
              LabVerdictKind.accepted => _buildAccepted(v),
              LabVerdictKind.wrongAnswer => [
                _DetailRow('Menor caso que falhou (n = ${v.n})', v.input!),
                _DetailRow('Esperado', v.expected!),
                _DetailRow('Seu algoritmo deu', v.obtained!),
              ],
              LabVerdictKind.timeLimit => [
                _DetailRow('No caso com n = ${v.n}', v.input!),
                Text(
                  v.message!,
                  style: ProgressStyle.text(13, ProgressStyle.dark),
                ),
              ],
              LabVerdictKind.runtimeError => [
                _DetailRow('No caso com n = ${v.n}', v.input!),
                _DetailRow('O que aconteceu', v.message!),
                Text(
                  'O bloco com o problema está marcado em vermelho.',
                  style: ProgressStyle.text(12.5),
                ),
              ],
            },
          ],
        ),
      ),
    );
  }

  List<Widget> _buildAccepted(LabVerdict v) {
    final studentExp = v.exponent!;
    final optimalExp = v.optimalExponent;
    return [
      Text(
        'Passou no exemplo e em todos os casos escondidos.',
        style: ProgressStyle.text(13, ProgressStyle.dark),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          TrailTag(
            text: 'Seu algoritmo: ${bigO(studentExp)}',
            color: LabChartColors.student,
          ),
          TrailTag(
            text: 'Solução ótima: ${bigO(optimalExp)}',
            color: LabChartColors.optimal,
          ),
        ],
      ),
      const SizedBox(height: 12),
      LabComplexityChart(optimal: v.optimalPoints, student: v.points),
      const SizedBox(height: 12),
      _NoteBox(
        title: v.optimal ? 'Igual à solução ótima!' : 'Dá para fazer melhor',
        text: v.optimal
            ? explainBigO(studentExp)
            : '${explainBigO(studentExp)} '
                  '${challenge.slowerHint}',
        color: v.optimal ? ProgressStyle.green : TrailStyle.accent,
      ),
    ];
  }
}

class _DetailRow extends StatelessWidget {
  final String title;
  final String text;

  const _DetailRow(this.title, this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: ProgressStyle.strong(12, ProgressStyle.muted)),
          const SizedBox(height: 2),
          Text(text, style: ProgressStyle.text(13.5, ProgressStyle.dark)),
        ],
      ),
    );
  }
}

/// Colored callout box with a title and explanation.
class _NoteBox extends StatelessWidget {
  final String title;
  final String text;
  final Color color;

  const _NoteBox({
    required this.title,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TrailStyle.tint(color),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: ProgressStyle.title(14, TrailStyle.ink(color))),
          const SizedBox(height: 4),
          Text(text, style: ProgressStyle.text(13, ProgressStyle.dark)),
        ],
      ),
    );
  }
}
