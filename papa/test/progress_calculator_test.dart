import 'package:flutter_test/flutter_test.dart';
import 'package:papa/models/problem_progress.dart';
import 'package:papa/models/progress_summary.dart';
import 'package:papa/services/progress_calculator.dart';

// Wednesday, 2026-11-25 at 12:00 local time.
final now = DateTime(2026, 11, 25, 12);

var _nextId = 0;

/// Local time [daysAgo] formatted in database style (UTC without timezone suffix).
String daysAgoUtc(int daysAgo, [int hour = 12, int minute = 0]) {
  final local = DateTime(2026, 11, 25 - daysAgo, hour, minute);
  return local.toUtc().toIso8601String().replaceAll('Z', '');
}

Map<String, dynamic> buildAttempt(
  List<bool> answers, {
  String? date,
  double? score,
  int? total,
  int? timeSeconds = 60,
  int number = 1,
}) {
  final id = ++_nextId;
  final correctCount = answers.where((r) => r).length;
  return {
    'id': id,
    'attempt_number': number,
    'correct_count': correctCount,
    'total_questions': total ?? answers.length,
    'score_percentage': score ?? correctCount / (total ?? answers.length) * 100,
    'time_seconds': timeSeconds,
    'completed_at': date ?? daysAgoUtc(0),
    'question_attempts': [
      for (final (i, correct) in answers.indexed)
        {
          'question_id': i + 1,
          'is_correct': correct,
          'questions': {'question_order': i + 1},
        },
    ],
  };
}

Map<String, dynamic> buildProblem(
  int id, {
  String topic = 'simulation',
  String difficulty = 'easy',
  String? status,
  double? score,
  List<Map<String, dynamic>> attempts = const [],
}) => {
  'id': id,
  'title': 'Problema $id',
  'topic': topic,
  'difficulty': difficulty,
  'description': 'Descrição $id',
  'problem_progression': [
    if (status != null) {'status': status, 'best_score': score ?? 0},
  ],
  'problem_attempts': attempts,
};

ProgressSummary buildSummary(
  List<Map<String, dynamic>> problems, [
  DateTime? at,
]) => ProgressCalculator.buildSummary(problems: problems, now: at ?? now);

/// Summary of a single problem with one attempt on each date.
ProgressSummary summaryWithDates(List<String> dates, [DateTime? at]) =>
    buildSummary([
      buildProblem(
        1,
        status: 'completed',
        attempts: [
          for (final d in dates) buildAttempt([true], date: d),
        ],
      ),
    ], at);

ProgressLevel levelForScore(double score) =>
    buildSummary([buildProblem(1, status: 'completed', score: score)])
        .problems
        .single
        .level;

void main() {
  group('student with no attempts', () {
    test('all metrics zeroed, no NaN, no highlights', () {
      final s = buildSummary([
        buildProblem(1),
        buildProblem(2, difficulty: 'hard'),
      ]);

      expect(s.totalProblems, 2);
      expect(s.completedProblems, 0);
      expect(s.completionRate, 0);
      expect(s.averageBestScore, 0);
      expect(s.accuracy, 0);
      expect(s.totalAttempts, 0);
      expect(s.totalTimeSeconds, 0);
      expect(s.currentStreakDays, 0);
      expect(s.bestStreakDays, 0);
      expect(s.scoreTimeline, isEmpty);
      expect(s.todayTimeSeconds, 0);
      expect(s.scoreEvolution, isNull);
      expect(s.answeredProblems, isEmpty);
      expect(s.activityOf(now).attempts, 0);
      expect(s.byArea, hasLength(5));
      expect(s.byArea.every((a) => a.accuracy == 0), isTrue);
      expect(s.highlights.strongestArea, isNull);
      expect(s.highlights.weakestArea, isNull);
      expect(s.highlights.strongestTopic, isNull);
      expect(s.highlights.weakestTopic, isNull);
      expect(s.highlights.suggestedNextProblem, isNull);

      final p = s.problems.first;
      expect(p.status, ProgressStatus.notStarted);
      expect(p.level, ProgressLevel.none);
      expect(p.bestScore, isNull);
      expect(p.lastAttemptAt, isNull);
      expect(p.lastAttemptResults, isEmpty);
    });

    test('no problems registered', () {
      final s = buildSummary([]);
      expect(s.completionRate, 0);
      expect(s.byDifficulty, hasLength(3));
      expect(s.byDifficulty.every((d) => d.completionRate == 0), isTrue);
      expect(s.byTopic, isEmpty);
    });
  });

  group('totals', () {
    final s = buildSummary([
      buildProblem(
        1,
        status: 'completed',
        score: 100,
        attempts: [
          buildAttempt([true, false], timeSeconds: 30, date: daysAgoUtc(2)),
          buildAttempt([true, true], timeSeconds: 40, date: daysAgoUtc(1)),
        ],
      ),
      buildProblem(
        2,
        difficulty: 'hard',
        status: 'in_progress',
        score: 25,
        // Ran out of lives: answered 3 of 4 questions.
        attempts: [
          buildAttempt([true, false, false], total: 4, timeSeconds: null),
        ],
      ),
      buildProblem(3),
      buildProblem(4),
    ]);

    test('completion, average, accuracy, attempts, and study time', () {
      expect(s.completedProblems, 1);
      expect(s.completionRate, 0.25);
      expect(s.averageBestScore, 62.5);
      expect(s.accuracy, closeTo(4 / 7, 1e-9));
      expect(s.totalAttempts, 3);
      expect(s.totalTimeSeconds, 70);
    });

    test('by difficulty, always in order', () {
      expect(s.byDifficulty.map((d) => d.label), ['Fácil', 'Médio', 'Difícil']);
      final [easy, medium, hard] = s.byDifficulty;
      expect((easy.total, easy.completed), (3, 1));
      expect(easy.completionRate, closeTo(1 / 3, 1e-9));
      expect(easy.averageScore, 100);
      expect((medium.total, medium.averageScore), (0, 0));
      expect((hard.completed, hard.averageScore), (0, 25));
    });

    test('score timeline sorted by date', () {
      expect(s.scoreTimeline.map((p) => p.score), [50, 100, 25]);
      expect(s.scoreTimeline.first.title, 'Problema 1');
    });

    test('problems sorted by status, difficulty, and id', () {
      expect(s.problems.map((p) => p.problemId), [3, 4, 2, 1]);
    });

    test('last attempt results preserve question order', () {
      final a = buildAttempt([true, false, false]);
      a['question_attempts'] = (a['question_attempts'] as List).reversed
          .toList();
      final p = buildSummary([
        buildProblem(1, status: 'in_progress', attempts: [a]),
      ]).problems.single;
      expect(p.lastAttemptResults, [true, false, false]);
      expect(p.lastAttemptAt, DateTime(2026, 11, 25, 12));
    });

    test('attempt without consolidated progression counts as in progress', () {
      final p = buildSummary([
        buildProblem(
          1,
          attempts: [
            buildAttempt([true], total: 2),
          ],
        ),
      ]).problems.single;
      expect(p.status, ProgressStatus.inProgress);
      expect(p.bestScore, 50);
    });

    test('numeric string and null score do not crash', () {
      final a = buildAttempt([true])..['score_percentage'] = null;
      final p = buildProblem(1, status: 'completed', attempts: [a]);
      (p['problem_progression'] as List).first['best_score'] = '66.67';
      final s = buildSummary([p]);
      expect(s.averageBestScore, 66.67);
      expect(s.scoreTimeline.single.score, 0);
    });
  });

  group('day streaks', () {
    test('ending today', () {
      final s = summaryWithDates([
        daysAgoUtc(0),
        daysAgoUtc(1),
        daysAgoUtc(2),
        daysAgoUtc(2),
      ]);
      expect(s.currentStreakDays, 3);
      expect(s.bestStreakDays, 3);
    });

    test('ending yesterday still counts', () {
      expect(
        summaryWithDates([daysAgoUtc(1), daysAgoUtc(2)]).currentStreakDays,
        2,
      );
    });

    test('ending two days ago breaks current streak, preserves best', () {
      final s = summaryWithDates([
        daysAgoUtc(2),
        daysAgoUtc(3),
        daysAgoUtc(4),
      ]);
      expect(s.currentStreakDays, 0);
      expect(s.bestStreakDays, 3);
    });

    test('best streak can be older', () {
      final s = summaryWithDates([
        daysAgoUtc(0),
        for (var d = 10; d < 15; d++) daysAgoUtc(d),
      ]);
      expect(s.currentStreakDays, 1);
      expect(s.bestStreakDays, 5);
    });

    test('midnight boundary: 23:59 and 00:00 are distinct days', () {
      final s = summaryWithDates([
        daysAgoUtc(1, 23, 59),
        daysAgoUtc(0, 0, 0),
      ]);
      expect(s.currentStreakDays, 2);
      final sameDay = summaryWithDates([
        daysAgoUtc(0, 0, 0),
        daysAgoUtc(0, 23, 59),
      ]);
      expect(sameDay.currentStreakDays, 1);
    });

    test('just after midnight, last night still counts', () {
      final s = summaryWithDates(
        [daysAgoUtc(1, 23, 59)],
        DateTime(2026, 11, 25, 0, 0, 1),
      );
      expect(s.currentStreakDays, 1);
    });

    test('crosses month and year boundaries', () {
      final s = summaryWithDates([
        for (final d in [DateTime(2026, 12, 31, 20), DateTime(2027, 1, 1, 8)])
          d.toUtc().toIso8601String(),
      ], DateTime(2027, 1, 1, 9));
      expect(s.currentStreakDays, 2);
    });

    test('timestamp without tz is parsed as UTC; with tz respects offset', () {
      final expected = DateTime.utc(2026, 11, 25, 2, 30).toLocal();
      for (final text in [
        '2026-11-25T02:30:00',
        '2026-11-25T02:30:00Z',
        '2026-11-25T02:30:00+00:00',
        '2026-11-24T23:30:00-03:00',
      ]) {
        expect(summaryWithDates([text]).scoreTimeline.single.date, expected);
      }
    });

    test('falls back to created_at when completed_at is null', () {
      final a = buildAttempt([true])
        ..['completed_at'] = null
        ..['created_at'] = daysAgoUtc(3);
      final s = buildSummary([buildProblem(1, attempts: [a])]);
      expect(s.scoreTimeline.single.date, DateTime(2026, 11, 22, 12));
    });
  });

  test('mastery levels: below 70, 70+, and 100', () {
    expect(levelForScore(0), ProgressLevel.practice);
    expect(levelForScore(69.99), ProgressLevel.practice);
    expect(levelForScore(70), ProgressLevel.good);
    expect(levelForScore(99.99), ProgressLevel.good);
    expect(levelForScore(100), ProgressLevel.mastered);
    expect(ProgressLevel.mastered.label, 'Dominado');
  });

  group('topics and highlights', () {
    test('only existing topics, with labels and radar normalization', () {
      final s = buildSummary([
        buildProblem(1, topic: 'greedy'),
        buildProblem(
          2,
          topic: 'complete_search',
          status: 'completed',
          score: 80,
        ),
        buildProblem(3, topic: 'complete_search'),
        buildProblem(4, topic: 'novo_topico'),
      ]);
      expect(s.byTopic.map((t) => t.label), [
        'Busca completa',
        'Guloso',
        'novo_topico',
      ]);
      final search = s.byTopic.first;
      expect((search.total, search.attempted, search.completed), (2, 1, 1));
      expect(search.averageScore, 80);
      expect(search.normalized, closeTo(0.8, 1e-9));
    });

    test('strongest and weakest ignore unattempted topics', () {
      final h = buildSummary([
        buildProblem(1, topic: 'greedy', status: 'completed', score: 90),
        buildProblem(2, topic: 'ad_hoc', status: 'in_progress', score: 40),
        buildProblem(3, topic: 'sorting'),
      ]).highlights;
      expect(h.strongestTopic!.key, 'greedy');
      expect(h.weakestTopic!.key, 'ad_hoc');
    });

    test('score 0 still counts as an attempted topic', () {
      final h = buildSummary([
        buildProblem(1, topic: 'greedy', status: 'completed', score: 90),
        buildProblem(2, topic: 'ad_hoc', status: 'in_progress', score: 0),
      ]).highlights;
      expect(h.weakestTopic!.key, 'ad_hoc');
    });

    test('suggests easiest not-started problem in weakest topic', () {
      final h = buildSummary([
        buildProblem(1, topic: 'greedy', status: 'completed', score: 90),
        buildProblem(2, topic: 'greedy'),
        buildProblem(3, topic: 'ad_hoc', status: 'in_progress', score: 40),
        buildProblem(4, topic: 'ad_hoc', difficulty: 'hard'),
        buildProblem(5, topic: 'ad_hoc', difficulty: 'medium'),
      ]).highlights;
      expect(h.suggestedNextProblem!.problemId, 5);
    });

    test('when all problems in weakest topic are started, suggests lowest score', () {
      final h = buildSummary([
        buildProblem(1, topic: 'greedy', status: 'completed', score: 90),
        buildProblem(2, topic: 'greedy'),
        buildProblem(3, topic: 'ad_hoc', status: 'in_progress', score: 60),
        buildProblem(4, topic: 'ad_hoc', status: 'in_progress', score: 40),
      ]).highlights;
      expect(h.suggestedNextProblem!.problemId, 4);
    });
  });

  group('problem detail', () {
    Map<String, dynamic> problemRow(List<Map<String, dynamic>> attempts) => {
      'questions': [
        for (final order in [3, 1, 2])
          {'id': order, 'question_order': order, 'statement': 'P$order'},
      ],
      'problem_attempts': attempts,
    };

    test('history, per-question accuracy, and most missed question', () {
      final d = ProgressCalculator.buildDetail(
        problemRow([
          buildAttempt([true, true, false], date: daysAgoUtc(0), number: 2),
          buildAttempt([true, false, false], date: daysAgoUtc(1), number: 1),
          buildAttempt(
            [true, true],
            date: daysAgoUtc(2),
            total: 3,
            number: 0,
          ),
        ]),
      );
      expect(d.attempts.map((a) => a.attemptNumber), [0, 1, 2]);
      expect(d.attempts.first.totalQuestions, 3);
      expect(d.attempts.last.completedAt, DateTime(2026, 11, 25, 12));
      expect(d.perQuestion.map((q) => q.questionOrder), [1, 2, 3]);
      expect(d.perQuestion.map((q) => q.timesAnswered), [3, 3, 2]);
      expect(d.perQuestion.map((q) => q.timesCorrect), [3, 2, 0]);
      expect(d.perQuestion[1].accuracy, closeTo(2 / 3, 1e-9));
      expect(d.mostMissedQuestion!.statement, 'P3');
    });

    test('no attempts or no mistakes yields no mostMissedQuestion', () {
      final empty = ProgressCalculator.buildDetail(problemRow([]));
      expect(empty.perQuestion, hasLength(3));
      expect(empty.perQuestion.every((q) => q.accuracy == 0), isTrue);
      expect(empty.mostMissedQuestion, isNull);

      final perfect = ProgressCalculator.buildDetail(
        problemRow([
          buildAttempt([true, true, true]),
        ]),
      );
      expect(perfect.mostMissedQuestion, isNull);
    });
  });

  group('profile', () {
    test('uses users table row when available', () {
      final p = ProgressCalculator.buildProfile(
        problems: [],
        now: now,
        userRow: {
          'name': 'ana  maria de souza',
          'username': 'ana',
          'created_at': daysAgoUtc(10),
        },
        email: 'outro@exemplo.com',
      );
      expect(p.displayName, 'ana  maria de souza');
      expect(p.username, 'ana');
      expect(p.initials, 'AS');
      expect(p.memberSince, DateTime(2026, 11, 15, 12));
    });

    test('without users row, falls back to metadata then email', () {
      final withMeta = ProgressCalculator.buildProfile(
        problems: [],
        now: now,
        metadata: {'full_name': 'Érica', 'username': ' '},
        email: 'erica.l@exemplo.com',
        createdAt: '2026-11-01T12:00:00.000Z',
      );
      expect(withMeta.displayName, 'Érica');
      expect(withMeta.username, 'erica.l');
      expect(withMeta.initials, 'É');
      expect(withMeta.memberSince, DateTime.utc(2026, 11, 1, 12).toLocal());

      final emailOnly = ProgressCalculator.buildProfile(
        problems: [],
        now: now,
        email: 'erica.l@exemplo.com',
      );
      expect(emailOnly.displayName, 'erica.l');
    });

    test('anonymous session', () {
      final p = ProgressCalculator.buildProfile(problems: [], now: now);
      expect(p.displayName, 'Visitante');
      expect((p.username, p.email, p.initials), ('', '', 'V'));
      expect(p.memberSince, isNull);
    });
  });
}
