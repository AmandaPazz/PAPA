import 'package:flutter_test/flutter_test.dart';
import 'package:papa/mocks/progress_mock.dart';
import 'package:papa/models/problem_progress.dart';

void main() {
  // Various times and days of the week, including just after midnight.
  for (final now in [
    DateTime(2026, 11, 25, 15),
    DateTime(2026, 11, 22, 0, 0, 1),
    DateTime(2026, 11, 28, 23, 59),
  ]) {
    test('mock covers all UI states at $now', () {
      final profile = ProgressMock.buildProfile(now: now);
      final s = profile.summary;

      expect(profile.initials, 'AE');
      expect(s.totalProblems, 18);
      expect(
        s.problems.map((p) => p.status).toSet(),
        ProgressStatus.values.toSet(),
      );
      expect(
        s.problems.map((p) => p.level).toSet(),
        ProgressLevel.values.toSet(),
      );
      expect(s.currentStreakDays, 6);
      expect(s.bestStreakDays, 9);
      expect(s.todayTimeSeconds, greaterThan(0));
      expect(profile.dailyGoalMinutes, 20);

      // Calendar: last 4 months have study activity and cover all intensity levels.
      final days = [
        for (var m = 0; m < 4; m++)
          ...s
              .activityOf(DateTime(now.year, now.month - m))
              .weeks
              .expand((week) => week)
              .nonNulls,
      ];
      expect(days.map((d) => d.level).toSet(), {0, 1, 2, 3, 4});

      // Areas: with scores, without problems (zeroed), and distinct highlights.
      expect(s.byArea, hasLength(5));
      expect(s.byArea.any((a) => a.total == 0), isTrue);
      expect(s.highlights.strongestArea, isNotNull);
      expect(s.highlights.weakestArea, isNotNull);
      expect(
        s.highlights.weakestArea!.key,
        isNot(s.highlights.strongestArea!.key),
      );
      expect(s.byTopic.length, greaterThanOrEqualTo(3));
      expect(s.highlights.suggestedNextProblem, isNotNull);
      expect(s.scoreTimeline.any((p) => p.date.isAfter(now)), isFalse);

      for (final p in s.problems) {
        final d = ProgressMock.buildDetail(p.problemId, now: now);
        expect(d.attempts, hasLength(p.attempts));
        expect(d.perQuestion, isNotEmpty);
        // Best consolidated score matches the attempt history.
        final scores = d.attempts.map((a) => a.score).toList()..sort();
        expect(scores.lastOrNull, p.bestScore);
        // Recorded correct counts match per-question answers.
        expect(
          d.perQuestion.fold(0, (sum, q) => sum + q.timesCorrect),
          d.attempts.fold(0, (sum, a) => sum + a.correctCount),
        );
      }
    });
  }
}
