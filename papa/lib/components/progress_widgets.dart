import 'package:flutter/material.dart';

import 'info_sheet.dart';
import 'progress_style.dart';
import 'reveal.dart';

/// Scrollable pull-to-refresh page container with staggered reveal cards.
class ProgressPage extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final List<Widget> children;

  const ProgressPage({
    super.key,
    required this.onRefresh,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: ProgressStyle.blue,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          100 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, child) in children.indexed)
                  Padding(
                    key: child.key,
                    padding: const EdgeInsets.only(bottom: 16),
                    child: RevealCard(index: i, child: child),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// White card with Ice Blue (#EAF0FF) border, optional title, and trailing action.
class ProgressCard extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final List<String>? info;
  final Widget child;

  const ProgressCard({
    super.key,
    this.title,
    this.trailing,
    this.info,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ProgressStyle.border, width: 1.8),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(title!, style: ProgressStyle.title(15)),
                      ),
                      if (info != null)
                        InfoButton(title: title!, paragraphs: info!),
                    ],
                  ),
                  if (trailing != null)
                    // Scale down only on narrow screens or large font scales
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: trailing,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Compact metric tile: white surface with `#EAF0FF` border and metric accent.
class StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final double value;
  final String Function(double) format;
  final Object? trigger;
  final List<String> info;
  final Color? valueColor;

  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.format,
    required this.trigger,
    required this.info,
    this.valueColor,
  });

  bool get _isStreak => label.toLowerCase().contains('ofensiva');

  @override
  Widget build(BuildContext context) {
    final accentColor =
        valueColor ?? (_isStreak ? ProgressStyle.orange : ProgressStyle.blue);

    return Semantics(
      button: true,
      hint: 'Entenda este número',
      child: Container(
        decoration: BoxDecoration(
          color: _isStreak ? ProgressStyle.softOrange : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isStreak ? Colors.transparent : ProgressStyle.border,
            width: 1.8,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => showInfoSheet(context, label, info),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(icon, size: 19, color: accentColor),
                      Icon(
                        Icons.info_outline_rounded,
                        size: 14,
                        color: _isStreak
                            ? ProgressStyle.orange.withValues(alpha: 0.7)
                            : ProgressStyle.muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: CountUp(
                      value: value,
                      trigger: trigger,
                      format: format,
                      style: ProgressStyle.title(18, accentColor),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: _isStreak
                        ? ProgressStyle.strong(12, ProgressStyle.orange)
                        : ProgressStyle.text(12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Arranges children in equal-width, equal-height columns.
class EqualColumns extends StatelessWidget {
  final List<Widget> children;

  const EqualColumns({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [for (final child in children) Expanded(child: child)],
      ),
    );
  }
}

/// Pill-shaped status/category tag.
class PillLabel extends StatelessWidget {
  final String text;
  final Color color;

  const PillLabel({super.key, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: ProgressStyle.strong(
          11.5,
          Color.lerp(color, ProgressStyle.dark, 0.25)!,
        ),
      ),
    );
  }
}

/// Full-screen empty, error, or signed-out state message.
class ProgressMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? text;
  final String? buttonLabel;
  final VoidCallback? onPressed;

  const ProgressMessage({
    super.key,
    required this.icon,
    required this.title,
    this.text,
    this.buttonLabel,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: ProgressStyle.muted),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: ProgressStyle.title(16),
            ),
            if (text != null) ...[
              const SizedBox(height: 8),
              Text(
                text!,
                textAlign: TextAlign.center,
                style: ProgressStyle.text(13.5),
              ),
            ],
            if (buttonLabel != null) ...[
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onPressed,
                style: progressButtonStyle,
                child: Text(buttonLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Primary filled blue button style used on progress screens.
final progressButtonStyle = FilledButton.styleFrom(
  backgroundColor: ProgressStyle.blue,
  foregroundColor: Colors.white,
  minimumSize: const Size(48, 48),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
);

/// Pulsing placeholder blocks shown while the initial load is in flight.
class ProgressSkeleton extends StatefulWidget {
  const ProgressSkeleton({super.key});

  @override
  State<ProgressSkeleton> createState() => _ProgressSkeletonState();
}

class _ProgressSkeletonState extends State<ProgressSkeleton>
    with SingleTickerProviderStateMixin {
  late final _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.45,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulseController.value = 1;
    } else if (!_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Carregando',
      child: FadeTransition(
        opacity: _pulseController,
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              for (final height in [88.0, 260.0, 120.0, 140.0])
                Container(
                  height: height,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: ProgressStyle.border,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Banner indicating refresh failed and stale cached data is currently shown.
class ProgressErrorBanner extends StatelessWidget {
  final String text;

  const ProgressErrorBanner({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 20,
            color: ProgressStyle.red,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$text Puxe para atualizar.',
              style: ProgressStyle.text(13, ProgressStyle.dark),
            ),
          ),
        ],
      ),
    );
  }
}
