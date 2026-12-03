import 'package:flutter/material.dart';

import 'progress_style.dart';
import 'trail_style.dart';

/// A single stat tile on [LabFinishCard].
class LabStat {
  final String label;
  final String value;
  final Color color;

  const LabStat(this.label, this.value, this.color);
}

/// Completion card: celebrating robot, title, colored stat blocks, and action
/// buttons.
class LabFinishCard extends StatelessWidget {
  final String title;
  final String message;
  final List<LabStat> stats;
  final List<Widget> actions;

  const LabFinishCard({
    super.key,
    required this.title,
    required this.message,
    this.stats = const [],
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: TrailStyle.floatingShadow,
        border: Border.all(color: ProgressStyle.green, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ExcludeSemantics(
            child: Image(
              image: AssetImage('assets/images/papa_comemorando.png'),
              width: 120,
              height: 120,
            ),
          ),
          Text(
            title,
            textAlign: TextAlign.center,
            style: ProgressStyle.title(20),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: ProgressStyle.text(13.5, ProgressStyle.body),
          ),
          if (stats.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                for (final (i, s) in stats.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: _StatTile(s)),
                ],
              ],
            ),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            for (final (i, a) in actions.indexed) ...[
              if (i > 0) const SizedBox(height: 8),
              a,
            ],
          ],
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final LabStat stat;

  const _StatTile(this.stat);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: TrailStyle.tint(stat.color),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          // Single line: long labels and values shrink instead of wrapping.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              stat.label.toUpperCase(),
              maxLines: 1,
              style: ProgressStyle.strong(10, ProgressStyle.body),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              stat.value,
              maxLines: 1,
              style: ProgressStyle.title(18, stat.color),
            ),
          ),
        ],
      ),
    );
  }
}
