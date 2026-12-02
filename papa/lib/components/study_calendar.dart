import 'package:flutter/material.dart';

import '../models/activity.dart';
import '../models/progress_summary.dart';
import 'progress_style.dart';
import 'reveal.dart';

/// Monthly study activity grid: one row per week and one column per weekday,
/// shaded by study time. Navigates from the earliest attempt month to today.
class StudyCalendar extends StatefulWidget {
  final ProgressSummary summary;

  /// Reference "today" date (overridden in tests).
  final DateTime? today;

  const StudyCalendar({super.key, required this.summary, this.today});

  @override
  State<StudyCalendar> createState() => _StudyCalendarState();
}

class _StudyCalendarState extends State<StudyCalendar> {
  static const _weekdayInitials = ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'];
  static const _labelColumnWidth = 34.0;

  /// Months back from the current month (0 = current month).
  int _monthsBack = 0;

  /// Selected day of month, if tapped.
  int? _selectedDay;

  DateTime get _today => widget.today ?? DateTime.now();

  DateTime get _month => DateTime(_today.year, _today.month - _monthsBack);

  bool get _hasPreviousMonth {
    final firstDate = widget.summary.scoreTimeline.firstOrNull?.date;
    return firstDate != null &&
        DateTime(firstDate.year, firstDate.month).isBefore(_month);
  }

  void _changeMonth(int delta) => setState(() {
    _monthsBack += delta;
    _selectedDay = null;
  });

  void _toggleDay(int day) =>
      setState(() => _selectedDay = _selectedDay == day ? null : day);

  /// Formats `"12 nov: 18 min, 2 tentativas"`.
  String _describeDay(ActivityDay day) {
    final dateLabel = formatDayMonth(day.date);
    if (day.attempts == 0) return '$dateLabel: sem estudo';
    final durationLabel = day.seconds > 0 && day.seconds < 60
        ? '${day.seconds} s'
        : '${day.seconds ~/ 60} min';
    return '$dateLabel: $durationLabel, '
        '${formatQuantity(day.attempts, 'tentativa', 'tentativas')}';
  }

  @override
  Widget build(BuildContext context) {
    final monthActivity = widget.summary.activityOf(_month);
    final tappedDay = monthActivity.weeks
        .expand((week) => week)
        .nonNulls
        .where((d) => d.date.day == _selectedDay)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Mês anterior',
              onPressed: _hasPreviousMonth ? () => _changeMonth(1) : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Text(
                formatMonthYear(_month),
                textAlign: TextAlign.center,
                style: ProgressStyle.strong(14),
              ),
            ),
            IconButton(
              tooltip: 'Próximo mês',
              onPressed: _monthsBack > 0 ? () => _changeMonth(-1) : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _buildGrid(monthActivity),
        const SizedBox(height: 10),
        _buildLegend(),
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          child: Text(
            tappedDay == null
                ? 'Toque em um dia para ver a atividade.'
                : _describeDay(tappedDay),
            textAlign: TextAlign.center,
            style: tappedDay == null
                ? ProgressStyle.text(13)
                : ProgressStyle.strong(13),
          ),
        ),
        const Divider(height: 24, color: ProgressStyle.border),
        Text(
          [
            formatQuantity(
              monthActivity.studiedDays,
              'dia estudado',
              'dias estudados',
            ),
            formatQuantity(monthActivity.attempts, 'tentativa', 'tentativas'),
            'ofensiva atual: ${formatQuantity(widget.summary.currentStreakDays, 'dia', 'dias')}',
          ].join(' • '),
          textAlign: TextAlign.center,
          style: ProgressStyle.strong(13, ProgressStyle.body),
        ),
      ],
    );
  }

  Widget _buildGrid(MonthActivity monthActivity) {
    return Column(
      children: [
        // Header repeats weekday initials; screen readers use each cell's date
        ExcludeSemantics(
          child: Row(
            children: [
              const SizedBox(width: _labelColumnWidth),
              for (final initial in _weekdayInitials)
                Expanded(
                  child: Text(
                    initial,
                    textAlign: TextAlign.center,
                    style: ProgressStyle.text(12),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Reveal(
          trigger: (widget.summary, _monthsBack),
          duration: const Duration(milliseconds: 600),
          builder: (_, t) => Column(
            children: [
              for (final (rowIdx, week) in monthActivity.weeks.indexed)
                Row(
                  children: [
                    SizedBox(
                      width: _labelColumnWidth,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatWeekRange(week),
                          style: ProgressStyle.text(10),
                        ),
                      ),
                    ),
                    for (final (colIdx, day) in week.indexed)
                      Expanded(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: day == null
                              ? null
                              // Cells reveal diagonally across the month grid
                              : _buildDayCell(
                                  day,
                                  ((t * 2) - (rowIdx + colIdx) / 12).clamp(0, 1),
                                ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDayCell(ActivityDay day, double t) {
    final isToday = DateUtils.isSameDay(day.date, _today);
    final isFuture = day.date.isAfter(_today);
    final isSelected = day.date.day == _selectedDay;

    final cell = Container(
      margin: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isFuture
            ? null
            : Color.lerp(
                ProgressStyle.heat.first,
                ProgressStyle.heat[day.level],
                t,
              ),
        borderRadius: BorderRadius.circular(6),
        border: isSelected
            ? Border.all(color: ProgressStyle.dark, width: 2)
            : isToday
            ? Border.all(color: ProgressStyle.orange, width: 2)
            : isFuture
            ? Border.all(color: ProgressStyle.border)
            : null,
      ),
    );
    // Future days render only an outline and are non-interactive
    if (isFuture) return cell;

    return Semantics(
      button: true,
      selected: isSelected,
      label: _describeDay(day),
      child: GestureDetector(
        key: ValueKey('dia-${day.date.day}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _toggleDay(day.date.day),
        child: cell,
      ),
    );
  }

  Widget _buildLegend() {
    return Semantics(
      label: 'Legenda: cores mais fortes indicam mais tempo de estudo',
      excludeSemantics: true,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          Text('Menos ', style: ProgressStyle.text(12)),
          for (final color in ProgressStyle.heat)
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          Text(' Mais', style: ProgressStyle.text(12)),
        ],
      ),
    );
  }
}
