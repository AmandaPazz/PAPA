import 'package:flutter_test/flutter_test.dart';
import 'package:papa/components/progress_style.dart';
import 'package:papa/models/activity.dart';
import 'package:papa/models/progress_summary.dart';
import 'package:papa/services/progress_calculator.dart';

final now = DateTime(2026, 11, 25, 12);

/// Problem with one attempt having [correct] right out of [total] questions.
Map<String, dynamic> buildProblem(
  int id,
  String topic, {
  int? correct,
  int total = 4,
  int timeSeconds = 60,
  DateTime? date,
}) => {
  'id': id,
  'title': 'Problema $id',
  'topic': topic,
  'difficulty': 'easy',
  'problem_progression': [
    if (correct != null)
      {'status': 'completed', 'best_score': correct / total * 100},
  ],
  'problem_attempts': [
    if (correct != null)
      {
        'id': id,
        'attempt_number': 1,
        'correct_count': correct,
        'total_questions': total,
        'score_percentage': correct / total * 100,
        'time_seconds': timeSeconds,
        'completed_at': (date ?? now).toUtc().toIso8601String(),
        'question_attempts': [
          for (var i = 0; i < total; i++)
            {'question_id': i, 'is_correct': i < correct},
        ],
      },
  ],
};

ProgressSummary buildSummary(List<Map<String, dynamic>> problems) =>
    ProgressCalculator.buildSummary(problems: problems, now: now);

int parseGoal(Map<String, dynamic>? metadata) =>
    ProgressCalculator.buildProfile(
      problems: [],
      now: now,
      metadata: metadata,
    ).dailyGoalMinutes;

void main() {
  group('skill map areas', () {
    test('always 5 areas in the same order', () {
      expect(buildSummary([]).byArea.map((a) => a.label), [
        'Implementação',
        'Força bruta',
        'Técnicas',
        'Estratégia',
        'Raciocínio',
      ]);
    });

    test('each topic maps to the expected area', () {
      const expected = {
        'simulation': 'implementation',
        'complete_search': 'brute_force',
        'recursion': 'brute_force',
        'sorting': 'techniques',
        'two_pointers': 'techniques',
        'prefix_sum': 'techniques',
        'greedy': 'strategy',
        'ad_hoc': 'reasoning',
        'other': 'reasoning',
        'topico_desconhecido': 'reasoning',
      };
      expected.forEach((topic, area) {
        final withProblem = buildSummary([buildProblem(1, topic)]).byArea
            .where((a) => a.total > 0)
            .single;
        expect(withProblem.key, area, reason: topic);
        expect(withProblem.topics.single.key, topic);
      });
    });

    test('accuracy aggregates answers across all topics in the area', () {
      final area = buildSummary([
        buildProblem(1, 'complete_search', correct: 4),
        buildProblem(2, 'recursion', correct: 1, total: 2),
        buildProblem(3, 'recursion'),
        buildProblem(4, 'simulation', correct: 0),
      ]).byArea[1];
      expect((area.total, area.attempted), (3, 2));
      expect(area.accuracy, closeTo(5 / 6, 1e-9));
      expect(area.topics.map((t) => t.label), ['Busca completa', 'Recursão']);
      expect(area.topics.map((t) => t.accuracy), [1, 0.5]);
      expect((area.correct, area.answered), (5, 6));

      final unattempted = buildSummary([buildProblem(1, 'greedy')]).byTopic.single;
      expect((unattempted.attempted, unattempted.accuracy), (0, 0));
    });

    test('no area shares a label with a topic', () {
      const topics = [
        'simulation',
        'sorting',
        'complete_search',
        'two_pointers',
        'prefix_sum',
        'ad_hoc',
        'greedy',
        'recursion',
        'other',
      ];
      final labels = topics.map(ProgressCalculator.topicLabel).toSet();
      for (final area in buildSummary([]).byArea) {
        expect(labels, isNot(contains(area.label)));
      }
    });

    test('area with no problems stays at zero', () {
      final techniques = buildSummary([
        buildProblem(1, 'greedy', correct: 4),
      ]).byArea[2];
      expect((techniques.total, techniques.accuracy), (0, 0));
      expect(techniques.topics, isEmpty);
    });

    test('highlights pick by accuracy, ignoring unattempted areas', () {
      final h = buildSummary([
        buildProblem(1, 'greedy', correct: 4),
        buildProblem(2, 'ad_hoc', correct: 1),
        buildProblem(3, 'simulation', correct: 3),
        buildProblem(4, 'sorting'),
      ]).highlights;
      expect(h.strongestArea!.label, 'Estratégia');
      expect(h.weakestArea!.label, 'Raciocínio');
    });

    test('with one area there is no weakest; on tie, areas do not repeat', () {
      final single = buildSummary([
        buildProblem(1, 'greedy', correct: 2),
      ]).highlights;
      expect(single.strongestArea!.key, 'strategy');
      expect(single.weakestArea, isNull);

      final tie = buildSummary([
        buildProblem(1, 'greedy', correct: 4),
        buildProblem(2, 'ad_hoc', correct: 4),
      ]).highlights;
      expect(tie.weakestArea!.key, isNot(tie.strongestArea!.key));
    });
  });

  group('month calendar', () {
    test('weeks run Sunday to Saturday with null padding outside month', () {
      // November 2026 starts on Sunday and ends on Monday.
      final nov = MonthActivity.of(DateTime(2026, 11, 25), []);
      expect(nov.month, DateTime(2026, 11));
      expect(nov.weeks, hasLength(5));
      expect(nov.weeks.every((w) => w.length == 7), isTrue);
      expect(nov.weeks.first.first!.date, DateTime(2026, 11, 1));
      expect(nov.weeks.last[1]!.date, DateTime(2026, 11, 30));
      expect(nov.weeks.last.sublist(2), everyElement(isNull));
    });

    test('4, 5, and 6 weeks, leap year, and every day once', () {
      for (final (month, weekCount, dayCount) in [
        (DateTime(2026, 2), 4, 28),
        (DateTime(2028, 2), 5, 29),
        (DateTime(2026, 8), 6, 31),
        (DateTime(2026, 12), 5, 31),
      ]) {
        final m = MonthActivity.of(month, []);
        expect(m.weeks, hasLength(weekCount), reason: '$month');
        final allDays = m.weeks.expand((w) => w).nonNulls.toList();
        expect(
          allDays.map((d) => d.date.day),
          List.generate(dayCount, (i) => i + 1),
        );
        for (final w in m.weeks) {
          for (final (col, day) in w.indexed) {
            if (day != null) expect(day.date.weekday % 7, col);
          }
        }
      }
    });

    test('intensity level by daily study time: 5, 10, and 15 min', () {
      // (seconds per attempt on that day, expected level)
      final cases = <(List<int>, int)>[
        ([], 0),
        ([0], 1), // attempt with no recorded time still counts as activity
        ([299], 1),
        ([150, 150], 2),
        ([599], 2),
        ([600], 3),
        ([899], 3),
        ([300, 600], 4),
        ([7200], 4),
      ];
      final m = MonthActivity.of(DateTime(2026, 11), [
        for (final (i, (times, _)) in cases.indexed)
          for (final s in times)
            (date: DateTime(2026, 11, i + 1, 10), seconds: s),
      ]);
      final days = m.weeks.expand((w) => w).nonNulls.toList();
      for (final (i, (times, level)) in cases.indexed) {
        expect(days[i].level, level, reason: '$times');
        expect(days[i].attempts, times.length);
        expect(days[i].seconds, times.fold(0, (a, b) => a + b));
      }
    });

    test('summary counts only the requested month and respects day boundary', () {
      final s = buildSummary([
        buildProblem(
          1,
          'greedy',
          correct: 1,
          date: DateTime(2026, 10, 31, 23, 59),
        ),
        buildProblem(2, 'greedy', correct: 1, date: DateTime(2026, 11, 1)),
        buildProblem(3, 'greedy', correct: 1, date: DateTime(2026, 11, 1, 8)),
        buildProblem(4, 'greedy', correct: 1, date: DateTime(2025, 11, 1)),
      ]);
      final nov = s.activityOf(DateTime(2026, 11, 20));
      expect((nov.studiedDays, nov.attempts), (1, 2));
      expect(nov.weeks.first.first!.seconds, 120);
      final oct = s.activityOf(DateTime(2026, 10));
      expect((oct.studiedDays, oct.attempts), (1, 1));
      expect(s.activityOf(DateTime(2026, 9)).attempts, 0);
    });
  });

  test('today time sums only attempts from the local day', () {
    final s = buildSummary([
      buildProblem(
        1,
        'greedy',
        correct: 1,
        timeSeconds: 10,
        date: DateTime(2026, 11, 25),
      ),
      buildProblem(
        2,
        'greedy',
        correct: 1,
        timeSeconds: 20,
        date: DateTime(2026, 11, 25, 23, 59),
      ),
      buildProblem(
        3,
        'greedy',
        correct: 1,
        timeSeconds: 40,
        date: DateTime(2026, 11, 24, 23, 59),
      ),
    ]);
    expect(s.todayTimeSeconds, 30);
    expect(s.totalTimeSeconds, 70);
  });

  test('daily goal comes from metadata; invalid or missing defaults to 15', () {
    expect(parseGoal(null), 15);
    expect(parseGoal({}), 15);
    expect(parseGoal({'daily_goal_minutes': 30}), 30);
    expect(parseGoal({'daily_goal_minutes': '10'}), 10);
    expect(parseGoal({'daily_goal_minutes': 0}), 15);
    expect(parseGoal({'daily_goal_minutes': 'abc'}), 15);
  });

  test('score evolution and answered problems ordered most recent first', () {
    final s = buildSummary([
      buildProblem(1, 'greedy', correct: 2, date: DateTime(2026, 11, 20)),
      buildProblem(2, 'greedy', correct: 3, date: DateTime(2026, 11, 22)),
      buildProblem(3, 'greedy'),
    ]);
    expect(s.scoreEvolution, 25);
    expect((s.correctAnswers, s.answeredQuestions), (5, 8));
    final latest = s.scoreTimeline.last;
    expect((latest.correctCount, latest.totalQuestions), (3, 4));
    expect(s.answeredProblems.map((p) => p.problemId), [2, 1]);
  });

  test('evolution matches the rounded scores displayed on screen', () {
    final s = buildSummary([
      buildProblem(
        1,
        'greedy',
        correct: 1,
        total: 3,
        date: DateTime(2026, 11, 20),
      ),
      buildProblem(
        2,
        'greedy',
        correct: 2,
        total: 3,
        date: DateTime(2026, 11, 22),
      ),
    ]);
    // 6.7 - 3.3 = 3.4, rather than 3.3 (66.67 - 33.33).
    expect(formatScore(s.scoreTimeline.first.score), '3,3');
    expect(formatScore(s.scoreTimeline.last.score), '6,7');
    expect(formatEvolution(s.scoreEvolution!), '+3,4');
  });

  test('week label covers only days within the month', () {
    List<String> weeksFor(DateTime month) =>
        MonthActivity.of(month, []).weeks.map(formatWeekRange).toList();
    expect(weeksFor(DateTime(2026, 11)), [
      '1–7',
      '8–14',
      '15–21',
      '22–28',
      '29–30',
    ]);
    expect(weeksFor(DateTime(2026, 8)).first, '1'); // starts on Saturday
    expect(weeksFor(DateTime(2026, 8)).last, '30–31');
  });

  test('UI display formatters', () {
    expect(formatScore(84), '8,4');
    expect(formatScore(100), '10,0');
    expect(formatEvolution(18), '+1,8');
    expect(formatEvolution(-25), '-2,5');
    expect(formatEvolution(0), '0,0');
    expect(formatEvolution(-0.1), '0,0');
    expect(formatPercentage(7 / 18), '39%');
    expect(formatDuration(0), '0m');
    expect(formatDuration(45), '45s');
    expect(formatDuration(20 * 60), '20m');
    expect(formatDuration(4 * 3600 + 20 * 60 + 59), '4h 20m');
    expect(formatQuantity(1, 'dia', 'dias'), '1 dia');
    expect(formatQuantity(0, 'dia', 'dias'), '0 dias');
    expect(formatDayMonth(DateTime(2026, 11, 12)), '12 nov');
    expect(formatMonthYear(DateTime(2026, 11)), 'Novembro 2026');
  });
}
