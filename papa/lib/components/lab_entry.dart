import 'package:flutter/material.dart';

import '../models/lab_challenges.dart';
import '../screens/lab_home_screen.dart';
import '../screens/lab_screen.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Cartão do Laboratório na aba Problemas, abaixo das trilhas (compacto,
/// para não empurrar a lista de problemas).
class LabEntryCard extends StatelessWidget {
  const LabEntryCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: LabCard(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const LabHomeScreen()),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: TrailStyle.tint(TrailStyle.accent),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.science_rounded,
                color: TrailStyle.accent,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Laboratório',
                          overflow: TextOverflow.ellipsis,
                          style: ProgressStyle.title(16),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TrailTag(
                        text: '${labChallengeIds.length} desafios',
                        color: TrailStyle.accent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Monte estruturas e resolva à mão',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ProgressStyle.text(12.5),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: ProgressStyle.muted),
          ],
        ),
      ),
    );
  }
}

/// Põe o atalho do Laboratório (frasco) no canto do cartão [child] dos
/// problemas com desafio preparado.
class LabProblemBadge extends StatelessWidget {
  final Map<String, dynamic> problem;
  final Widget child;

  const LabProblemBadge({
    super.key,
    required this.problem,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final id = (problem['id'] as num?)?.toInt();
    if (id == null || !labChallengeIds.contains(id)) return child;
    return Stack(
      children: [
        child,
        Positioned(
          top: 8,
          right: 8,
          child: Tooltip(
            message: 'Abrir no Laboratório',
            child: Material(
              color: TrailStyle.tint(TrailStyle.accent),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => LabScreen(problemId: id)),
                ),
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(
                    Icons.science_rounded,
                    size: 18,
                    color: TrailStyle.accent,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
