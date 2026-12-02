/// A single square on the study calendar: one local calendar day.
class ActivityDay {
  /// Local midnight of this day.
  final DateTime date;

  /// Number of attempts completed on this day.
  final int attempts;

  /// Total study time on this day, in seconds.
  final int seconds;

  /// Color intensity based on study time: 0 (no activity), 1 (< 5 min),
  /// 2 (< 10 min), 3 (< 15 min), and 4 (15 min or more).
  int get level => attempts == 0
      ? 0
      : switch (seconds ~/ 60) {
          < 5 => 1,
          < 10 => 2,
          < 15 => 3,
          _ => 4,
        };

  const ActivityDay({
    required this.date,
    required this.attempts,
    required this.seconds,
  });
}

/// Study calendar for a single month.
class MonthActivity {
  /// First day of the month.
  final DateTime month;

  /// One list per week, always 7 slots from Sunday to Saturday.
  /// Slots belonging to adjacent months are null (empty cells).
  final List<List<ActivityDay?>> weeks;

  /// Number of days in the month with at least one attempt.
  final int studiedDays;

  /// Total attempts completed in the month.
  final int attempts;

  const MonthActivity({
    required this.month,
    required this.weeks,
    required this.studiedDays,
    required this.attempts,
  });

  /// Builds the calendar from local dates and attempt durations.
  factory MonthActivity.of(
    DateTime month,
    Iterable<({DateTime date, int seconds})> attemptsList,
  ) {
    final byDay = <int, ({int attempts, int seconds})>{};
    for (final (date: d, seconds: s) in attemptsList) {
      if (d.year != month.year || d.month != month.month) continue;
      byDay.update(
        d.day,
        (n) => (attempts: n.attempts + 1, seconds: n.seconds + s),
        ifAbsent: () => (attempts: 1, seconds: s),
      );
    }

    final firstDay = DateTime(month.year, month.month);
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    // weekday ranges from 1 (Monday) to 7 (Sunday); % 7 = leading empty cells
    final leadingEmpty = firstDay.weekday % 7;
    final weeksCount = ((leadingEmpty + lastDay) / 7).ceil();

    return MonthActivity(
      month: firstDay,
      weeks: List.unmodifiable([
        for (var w = 0; w < weeksCount; w++)
          List<ActivityDay?>.unmodifiable([
            for (var i = 0; i < 7; i++)
              switch (w * 7 + i - leadingEmpty + 1) {
                final day when day >= 1 && day <= lastDay => ActivityDay(
                  date: DateTime(month.year, month.month, day),
                  attempts: byDay[day]?.attempts ?? 0,
                  seconds: byDay[day]?.seconds ?? 0,
                ),
                _ => null,
              },
          ]),
      ]),
      studiedDays: byDay.length,
      attempts: byDay.values.fold(0, (sum, d) => sum + d.attempts),
    );
  }
}
