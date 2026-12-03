import 'package:flutter/material.dart';

import '../models/lab_challenge.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Challenge goal, revealed hints, and "Dica" / "Ver solução ótima" actions.
class LabGoalCard extends StatelessWidget {
  final LabChallenge challenge;

  /// Problem logic steps; the first [hintsShown] steps are displayed as hints.
  final List<String> steps;
  final int hintsShown;
  final VoidCallback? onHint;
  final VoidCallback onSolution;

  const LabGoalCard({
    super.key,
    required this.challenge,
    required this.steps,
    required this.hintsShown,
    required this.onHint,
    required this.onSolution,
  });

  @override
  Widget build(BuildContext context) {
    final visibleCount = hintsShown.clamp(0, steps.length);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ProgressStyle.softBlue,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TrailTag(
            text: 'Objetivo',
            color: ProgressStyle.blue,
            icon: Icons.flag_rounded,
          ),
          const SizedBox(height: 8),
          Text(challenge.goal, style: ProgressStyle.title(15.5)),
          const SizedBox(height: 4),
          Text(challenge.outputHint, style: ProgressStyle.text(12.5)),
          LabAnimatedSize(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < visibleCount; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: _HintCard(number: i + 1, text: steps[i]),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              LabPillButton(
                label: visibleCount >= steps.length
                    ? 'Sem mais dicas'
                    : 'Dica (${steps.length - visibleCount})',
                icon: Icons.lightbulb_outline_rounded,
                color: TrailStyle.accent,
                onPressed: visibleCount >= steps.length ? null : onHint,
              ),
              LabPillButton(
                label: 'Ver solução ótima',
                icon: Icons.play_circle_outline_rounded,
                onPressed: onSolution,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HintCard extends StatelessWidget {
  final int number;
  final String text;

  const _HintCard({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.lightbulb_rounded,
            size: 18,
            color: TrailStyle.accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Dica $number: $text',
              style: ProgressStyle.text(13, ProgressStyle.dark),
            ),
          ),
        ],
      ),
    );
  }
}
