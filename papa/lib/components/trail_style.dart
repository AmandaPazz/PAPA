import 'package:flutter/material.dart';

import '../models/trail.dart';
import 'progress_style.dart';
import 'progress_widgets.dart';

/// Color tokens and shared UI helpers for learning trails: orange for primary
/// highlights and each trail's own color for backgrounds, paths, and badges.
abstract final class TrailStyle {
  /// Accent color for the active problem, CTA buttons, and celebrations.
  static const accent = ProgressStyle.orange;

  /// Confetti palette matching the challenge completion prototype.
  static const confetti = [
    ProgressStyle.blue,
    ProgressStyle.orange,
    ProgressStyle.green,
  ];

  /// Resolved color for [progress] along paths, rings, bars, and cards:
  /// green when every problem is completed, otherwise the trail's base color.
  static Color of(TrailProgress progress) =>
      progress.finished && progress.nodes.isNotEmpty
      ? ProgressStyle.green
      : progress.trail.color;

  /// Soft elevated shadow for floating white trail cards.
  static final floatingShadow = [
    BoxShadow(
      color: ProgressStyle.dark.withValues(alpha: 0.07),
      blurRadius: 24,
      offset: const Offset(0, 6),
    ),
  ];

  /// Light tinted card background derived from [color].
  static Color tint(Color color) => Color.lerp(color, Colors.white, 0.9)!;

  /// High-contrast ink shade of [color] suitable for small text on white.
  static Color ink(Color color) => Color.lerp(color, ProgressStyle.dark, 0.2)!;

  /// Primary orange CTA button style for trails.
  static final ctaButton = FilledButton.styleFrom(
    backgroundColor: accent,
    foregroundColor: Colors.white,
    minimumSize: const Size(48, 48),
    textStyle: ProgressStyle.title(15, Colors.white),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );
}

/// White pill tag with tinted border and text.
class TrailTag extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;

  const TrailTag({
    super.key,
    required this.text,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final inkColor = TrailStyle.ink(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: inkColor),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ProgressStyle.strong(11.5, inkColor),
            ),
          ),
        ],
      ),
    );
  }
}

/// Badge marking beta features (Trails and Logic Lab).
const betaPill = PillLabel(text: 'Beta', color: ProgressStyle.orange);

/// Section heading [text] paired with the Beta pill badge.
class BetaTitle extends StatelessWidget {
  final String text;
  final double size;

  const BetaTitle(this.text, {super.key, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: ProgressStyle.title(size),
          ),
        ),
        const SizedBox(width: 8),
        betaPill,
      ],
    );
  }
}
