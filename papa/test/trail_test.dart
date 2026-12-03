import 'package:flutter_test/flutter_test.dart';
import 'package:papa/components/trail_problems_view.dart';
import 'package:papa/mocks/progress_mock.dart';
import 'package:papa/models/problem_progress.dart';
import 'package:papa/models/trail.dart';
import 'package:papa/services/progress_calculator.dart';
import 'package:papa/services/trail_celebrations.dart';

/// Problem with status and, if attempted, last attempt day in Nov 2026.
ProblemProgress makeProblem(
  int id, [
  ProgressStatus status = ProgressStatus.notStarted,
  int? day,
]) => ProblemProgress(
  problemId: id,
  title: 'P$id',
  description: '',
  difficulty: 'easy',
  difficultyLabel: 'Fácil',
  topic: 'greedy',
  topicLabel: 'Guloso',
  status: status,
  bestScore: day == null ? null : 50,
  attempts: day == null ? 0 : 1,
  lastAttemptAt: day == null ? null : DateTime(2026, 11, day),
  lastAttemptResults: const [],
  level: ProgressLevel.none,
);

const completedStatus = ProgressStatus.completed;
const inProgressStatus = ProgressStatus.inProgress;

List<TrailNodeState> nodeStates(TrailProgress t) =>
    t.nodes.map((n) => n.state).toList();

void main() {
  final allProblems = [for (var id = 1; id <= 18; id++) makeProblem(id)];

  test('trails use expected IDs with no duplicate problems', () {
    expect(trails.map((t) => t.name), [
      'Primeiros Passos',
      'Passo a passo',
      'Testar todas as possibilidades',
      'Pensar diferente',
    ]);
    expect(trails.first.problemIds, [2, 13, 4, 12, 1, 9]);
    final ids = trails.expand((t) => t.problemIds).toList();
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.toSet(), {for (var i = 1; i <= 18; i++) i});
    expect(trails.where((t) => t.sequential), [trails.first]);
  });

  test('new student: only first problem opens, rest stay locked', () {
    final result = computeTrails(allProblems);
    expect(nodeStates(result.first), [
      TrailNodeState.current,
      ...List.filled(5, TrailNodeState.locked),
    ]);
    expect(result.first.next!.problemId, 2);
    for (final t in result.skip(1)) {
      expect(t.locked, isTrue);
      expect(t.next, isNull);
      expect(nodeStates(t).toSet(), {TrailNodeState.locked});
    }
  });

  test('Primeiros Passos opens sequentially; out-of-order completions count', () {
    final list = [...allProblems];
    list[2 - 1] = makeProblem(2, completedStatus, 20);
    list[12 - 1] = makeProblem(12, completedStatus, 21); // completed via problems list
    list[13 - 1] = makeProblem(13, inProgressStatus, 22);
    final first = computeTrails(list).first;
    expect(nodeStates(first), [
      TrailNodeState.completed,
      TrailNodeState.current,
      TrailNodeState.locked,
      TrailNodeState.completed,
      TrailNodeState.locked,
      TrailNodeState.locked,
    ]);
    expect((first.completed, first.fraction), (2, 2 / 6));
    expect(first.lastActivity, DateTime(2026, 11, 22));
  });

  test('finishing Primeiros Passos unlocks all other trails', () {
    final list = [...allProblems];
    for (final id in trails.first.problemIds) {
      list[id - 1] = makeProblem(id, completedStatus, 10);
    }
    list[15 - 1] = makeProblem(15, completedStatus, 12);
    final result = computeTrails(list);
    expect(result.first.finished, isTrue);
    expect(result.first.next, isNull);
    final stepByStep = result[1];
    expect(stepByStep.locked, isFalse);
    // Order is only a suggestion: first unfinished is current, rest are open.
    expect(nodeStates(stepByStep), [
      TrailNodeState.current,
      TrailNodeState.completed,
      TrailNodeState.open,
      TrailNodeState.open,
      TrailNodeState.open,
    ]);
    expect(stepByStep.next!.problemId, 3);
  });

  test('continue: unlocked unfinished trail with most recent attempt', () {
    final list = [...allProblems];
    for (final id in trails.first.problemIds) {
      list[id - 1] = makeProblem(id, completedStatus, 25); // most recent, finished
    }
    expect(nextTrailToContinue(computeTrails(list)), isNull);

    list[3 - 1] = makeProblem(3, inProgressStatus, 15);
    list[14 - 1] = makeProblem(14, completedStatus, 18);
    expect(
      nextTrailToContinue(computeTrails(list))!.trail.id,
      'pensar_diferente',
    );
  });

  test('locked trail is never suggested to continue', () {
    final list = [...allProblems];
    list[3 - 1] = makeProblem(3, inProgressStatus, 15);
    list[2 - 1] = makeProblem(2, inProgressStatus, 10);
    expect(
      nextTrailToContinue(computeTrails(list))!.trail.id,
      'primeiros_passos',
    );
  });

  test('problem missing from database is omitted from trail', () {
    final result = computeTrails(
      allProblems.where((x) => x.problemId != 13).toList(),
    );
    expect(result.first.nodes.map((n) => n.problem.problemId), [
      2,
      4,
      12,
      1,
      9,
    ]);
  });

  test('search ignores diacritics and case and combines with filters', () {
    final rows = [
      {
        'id': 1,
        'title': 'Jokenpô Misterioso',
        'topic': 'ad_hoc',
        'difficulty': 'easy',
      },
      {'id': 2, 'title': 'Fila', 'topic': 'greedy', 'difficulty': 'hard'},
      {
        'id': 3,
        'title': 'Fogos de São João',
        'topic': 'simulation',
        'difficulty': 'hard',
      },
    ];
    List<Object?> ids(List<Map<String, dynamic>> list) =>
        list.map((x) => x['id']).toList();
    expect(ids(filterProblems(rows, query: ' JOKENPO ')), [1]);
    expect(ids(filterProblems(rows, query: 'sao')), [3]);
    expect(ids(filterProblems(rows, difficulty: 'hard')), [2, 3]);
    expect(
      ids(filterProblems(rows, difficulty: 'hard', topic: 'greedy')),
      [2],
    );
    expect(
      ids(filterProblems(rows, query: 'fi', topic: 'ad_hoc')),
      isEmpty,
    );
    expect(ids(filterProblems(rows)), [1, 2, 3]);
  });

  group('celebrations', () {
    List<TrailProgress> withCompleted(Set<int> ids) => computeTrails([
      for (var id = 1; id <= 18; id++)
        makeProblem(
          id,
          ids.contains(id) ? completedStatus : ProgressStatus.notStarted,
          20,
        ),
    ]);

    test('first view only snapshots; later views celebrate new completions', () {
      final memory = TrailCelebrations();
      expect(memory.onShown(withCompleted({2}).first).isEmpty, isTrue);
      expect(memory.onShown(withCompleted({2}).first).isEmpty, isTrue);
      final event = memory.onShown(withCompleted({2, 13}).first);
      expect(event.problems, {13});
      expect(event.trailCompleted, isFalse);
      expect(memory.onShown(withCompleted({2, 13}).first).isEmpty, isTrue);
    });

    test('completed trail and unlocked trails celebrate once each', () {
      final memory = TrailCelebrations();
      final allFirstSteps = {...trails.first.problemIds};
      final almostDone = {...allFirstSteps}..remove(9);
      memory.onShown(withCompleted(almostDone).first);
      expect(memory.unlockedTrails(withCompleted(almostDone)), isFalse);

      final event = memory.onShown(withCompleted(allFirstSteps).first);
      expect(event.problems, {9});
      expect(event.trailCompleted, isTrue);
      expect(memory.unlockedTrails(withCompleted(allFirstSteps)), isTrue);
      expect(memory.unlockedTrails(withCompleted(allFirstSteps)), isFalse);
      expect(
        memory.onShown(withCompleted(allFirstSteps).first).isEmpty,
        isTrue,
      );
    });

    test('student starting with Primeiros Passos finished skips unlock dialog', () {
      final memory = TrailCelebrations();
      final allFirstSteps = {...trails.first.problemIds};
      expect(memory.unlockedTrails(withCompleted(allFirstSteps)), isFalse);
      expect(memory.unlockedTrails(withCompleted(allFirstSteps)), isFalse);
    });
  });

  test('mock scenarios: each trail progression state', () {
    List<TrailProgress> fromScenario(MockScenario scenario) =>
        computeTrails(ProgressMock.buildSummary(scenario: scenario).problems);

    final standard = fromScenario(MockScenario.standard);
    expect((standard.first.completed, standard.first.next!.problemId), (5, 12));

    final fresh = fromScenario(MockScenario.newStudent);
    expect(fresh.every((t) => t.completed == 0), isTrue);
    expect(fresh.first.next!.problemId, 2);
    expect(fresh.skip(1).every((t) => t.locked), isTrue);

    final halfway = fromScenario(MockScenario.halfFirstSteps);
    expect((halfway.first.completed, halfway.first.next!.problemId), (3, 12));
    expect(halfway.skip(1).every((t) => t.locked), isTrue);

    final entryDone = fromScenario(MockScenario.firstStepsCompleted);
    expect(entryDone.first.finished, isTrue);
    expect(
      entryDone.skip(1).every((t) => !t.locked && t.completed == 0),
      isTrue,
    );
    expect(nextTrailToContinue(entryDone), isNull);

    expect(
      fromScenario(MockScenario.allCompleted).every((t) => t.finished),
      isTrue,
    );
  });

  group('focused trail', () {
    /// Problems with [completedOnDay] marked completed on the given day.
    List<ProblemProgress> withDays(Map<int, int> completedOnDay) => [
      for (var id = 1; id <= 18; id++)
        completedOnDay.containsKey(id)
            ? makeProblem(id, completedStatus, completedOnDay[id])
            : makeProblem(id),
    ];
    Map<int, int> onDay(Iterable<int> ids, int day) => {
      for (final i in ids) i: day,
    };

    test('Primeiros Passos until finished', () {
      expect(focusedTrail(computeTrails(allProblems))!.trail, trails.first);
    });

    test('afterwards, next trail following the most recently completed', () {
      final firstSteps = onDay(trails.first.problemIds, 10);
      expect(focusedTrail(computeTrails(withDays(firstSteps)))!.trail, trails[1]);
      // Completed Pensar diferente last: wraps back to first open trail.
      final wrapped = computeTrails(
        withDays({...firstSteps, ...onDay(trails[3].problemIds, 12)}),
      );
      expect(focusedTrail(wrapped)!.trail, trails[1]);
      // Completed Passo a passo last: next is Testar todas as possibilidades.
      final next = computeTrails(
        withDays({...firstSteps, ...onDay(trails[1].problemIds, 12)}),
      );
      expect(focusedTrail(next)!.trail, trails[2]);
    });

    test('in-progress trail takes priority', () {
      final result = computeTrails(
        withDays({
          ...onDay(trails.first.problemIds, 10),
          trails[3].problemIds.first: 11,
        }),
      );
      expect(focusedTrail(result)!.trail, trails[3]);
    });

    test('all trails completed: returns null', () {
      expect(
        focusedTrail(
          computeTrails(withDays(onDay(List.generate(18, (i) => i + 1), 5))),
        ),
        isNull,
      );
    });
  });

  group('skill-map categories & home curation', () {
    test('ProgressCalculator.areaOf resolves all known topics and fallback', () {
      expect(ProgressCalculator.areaOf('simulation'), 'implementation');
      expect(ProgressCalculator.areaOf('complete_search'), 'brute_force');
      expect(ProgressCalculator.areaOf('recursion'), 'brute_force');
      expect(ProgressCalculator.areaOf('sorting'), 'techniques');
      expect(ProgressCalculator.areaOf('two_pointers'), 'techniques');
      expect(ProgressCalculator.areaOf('prefix_sum'), 'techniques');
      expect(ProgressCalculator.areaOf('greedy'), 'strategy');
      expect(ProgressCalculator.areaOf('ad_hoc'), 'reasoning');
      expect(ProgressCalculator.areaOf('other'), 'reasoning');
      expect(ProgressCalculator.areaOf('unknown_topic'), 'reasoning');
      expect(ProgressCalculator.areaOf(null), 'reasoning');
    });

    test('filterProblems filters by skill-map area', () {
      final rows = [
        {'id': 1, 'title': 'A', 'topic': 'simulation', 'difficulty': 'easy'},
        {'id': 2, 'title': 'B', 'topic': 'two_pointers', 'difficulty': 'hard'},
        {'id': 3, 'title': 'C', 'topic': 'sorting', 'difficulty': 'easy'},
        {'id': 4, 'title': 'D', 'topic': 'greedy', 'difficulty': 'easy'},
      ];
      List<Object?> ids(List<Map<String, dynamic>> list) =>
          list.map((x) => x['id']).toList();

      expect(ids(filterProblems(rows, area: 'techniques')), [2, 3]);
      expect(
        ids(filterProblems(rows, area: 'techniques', difficulty: 'easy')),
        [3],
      );
      expect(ids(filterProblems(rows, area: 'strategy', query: 'd')), [4]);
    });

    test('curateHomeProblems separates in-progress plus 5 recommendations', () {
      final rawProblems = [
        for (final p in ProgressMock.buildSummary().problems)
          {
            'id': p.problemId,
            'title': p.title,
            'topic': p.topic,
            'difficulty': p.difficulty,
          },
      ];

      final standard = ProgressMock.buildSummary(scenario: MockScenario.standard);
      final curated = ProgressCalculator.curateHomeProblems(
        rawProblems,
        standard,
      );
      final expectedInProgressIds = {
        for (final p in standard.problems)
          if (p.status == ProgressStatus.inProgress) p.problemId,
      };
      final actualInProgressIds = {
        for (final p in curated.inProgress) p['id'] as int,
      };
      expect(actualInProgressIds, expectedInProgressIds);
      expect(curated.recommended.length, 5);
      // Problem 12 is already inProgress in MockScenario.standard so it must not
      // be duplicated in recommended.
      expect(actualInProgressIds.contains(12), isTrue);
      final recIds = {for (final p in curated.recommended) p['id'] as int};
      expect(recIds.intersection(actualInProgressIds), isEmpty);

      // Fresh student: Primeiros Passos first node (2) is recommended first
      final fresh = ProgressMock.buildSummary(scenario: MockScenario.newStudent);
      final freshCurated = ProgressCalculator.curateHomeProblems(
        rawProblems,
        fresh,
      );
      expect(freshCurated.inProgress, isEmpty);
      expect(freshCurated.recommended.length, 5);
      expect(freshCurated.recommended.first['id'], 2);

      // Review fallback when all 18 problems are completed
      final allDone = ProgressMock.buildSummary(
        scenario: MockScenario.allCompleted,
      );
      final review = ProgressCalculator.curateHomeProblems(rawProblems, allDone);
      expect(review.inProgress, isEmpty);
      expect(review.recommended.length, 5);

      // Summary == null (loading/offline fallback)
      final guest = ProgressCalculator.curateHomeProblems(rawProblems, null);
      expect(guest.inProgress, isEmpty);
      expect(guest.recommended.length, 5);
    });
  });
}
