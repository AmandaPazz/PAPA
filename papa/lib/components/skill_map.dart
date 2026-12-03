import 'package:flutter/material.dart';

import '../models/progress_summary.dart';
import 'progress_charts.dart';
import 'progress_style.dart';

/// Skill area radar chart paired with an expandable list of reasoning topics.
class SkillMap extends StatefulWidget {
  final ProgressSummary summary;

  const SkillMap({super.key, required this.summary});

  @override
  State<SkillMap> createState() => _SkillMapState();
}

class _SkillMapState extends State<SkillMap> {
  int? _expandedIndex;
  final Map<int, GlobalKey> _rowKeys = {};

  void _toggleArea(int index) =>
      setState(() => _expandedIndex = _expandedIndex == index ? null : index);

  void _openFromRadar(int index) {
    if (_expandedIndex != index) setState(() => _expandedIndex = index);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToRow(index));
  }

  void _scrollToRow(int index) {
    final rowContext = _rowKeys[index]?.currentContext;
    if (rowContext == null) return;
    Scrollable.ensureVisible(
      rowContext,
      duration: _animationDuration(context),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  @override
  Widget build(BuildContext context) {
    final areas = widget.summary.byArea;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AreaRadar(
          areas: areas,
          selected: _expandedIndex,
          onSelect: _openFromRadar,
          trigger: widget.summary,
        ),
        const SizedBox(height: 12),
        for (final (i, area) in areas.indexed) ...[
          if (i > 0) const Divider(height: 12, color: ProgressStyle.border),
          _SkillAreaRow(
            key: _rowKeys.putIfAbsent(i, GlobalKey.new),
            area: area,
            isExpanded: i == _expandedIndex,
            trigger: widget.summary,
            onTap: () => _toggleArea(i),
          ),
        ],
      ],
    );
  }
}

Duration _animationDuration(BuildContext context) =>
    Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 1 : 250);

/// Single logical reasoning area row with expandable topic breakdown.
class _SkillAreaRow extends StatelessWidget {
  final SkillArea area;
  final bool isExpanded;
  final Object? trigger;
  final VoidCallback onTap;

  const _SkillAreaRow({
    super.key,
    required this.area,
    required this.isExpanded,
    required this.trigger,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final friendlyName = ProgressStyle.areaLabel(area.key, area.label);
    final areaColor = ProgressStyle.area(area.key);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: isExpanded,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Row(
                  children: [
                    Expanded(
                      child: _AccuracyBarRow(
                        label: friendlyName,
                        attempted: area.attempted,
                        accuracy: area.accuracy,
                        trigger: trigger,
                        color: areaColor,
                        highlighted: isExpanded,
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0,
                      duration: _animationDuration(context),
                      child: const Icon(
                        Icons.expand_more_rounded,
                        color: ProgressStyle.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: _animationDuration(context),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: isExpanded
              ? Container(
                  margin: const EdgeInsets.only(top: 6, bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ProgressStyle.neutral,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: _buildTopics(friendlyName),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _buildTopics(String friendlyName) {
    if (area.topics.isEmpty) {
      return Text(
        'Ainda não há problemas de $friendlyName.',
        style: ProgressStyle.text(13),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final (i, t) in area.topics.indexed)
          _AccuracyBarRow(
            label: t.label,
            attempted: t.attempted,
            accuracy: t.accuracy,
            trigger: trigger,
            color: ProgressStyle.topicShade(area.key, i),
          ),
      ],
    );
  }
}

class _AccuracyBarRow extends StatelessWidget {
  final String label;
  final int attempted;
  final double accuracy;
  final Object? trigger;
  final Color color;
  final bool highlighted;

  const _AccuracyBarRow({
    required this.label,
    required this.attempted,
    required this.accuracy,
    required this.trigger,
    required this.color,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              label,
              style: ProgressStyle.strong(
                13.5,
                highlighted ? color : ProgressStyle.dark,
              ),
            ),
            Text(
              attempted == 0 ? 'Sem notas' : formatPercentage(accuracy),
              style: attempted == 0
                  ? ProgressStyle.text(12.5)
                  : ProgressStyle.strong(13.5, ProgressStyle.dark),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AnimatedBar(value: accuracy, trigger: trigger, color: color, height: 6),
      ],
    );
  }
}
