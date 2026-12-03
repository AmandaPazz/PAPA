import 'dart:math';

import '../models/problem_progress.dart';
import '../models/problem_progress_detail.dart';
import '../models/profile_data.dart';
import '../models/progress_summary.dart';
import '../models/trail.dart';
import 'progress_rows.dart';

/// Builds progress domain models from raw database rows.
/// Pure computation: does not access Supabase or the system clock (receives [now]).
///
/// Each problem row includes nested student rows: `problem_progression` and
/// `problem_attempts`, where each attempt includes `question_attempts` with
/// `questions(question_order)`.
abstract final class ProgressCalculator {
  static const _difficulties = {
    'easy': 'Fácil',
    'medium': 'Médio',
    'hard': 'Difícil',
  };

  // Key order defines the radar chart axis order.
  static const _topics = {
    'simulation': 'Simulação',
    'sorting': 'Ordenação',
    'complete_search': 'Busca completa',
    'two_pointers': 'Dois ponteiros',
    'prefix_sum': 'Soma de prefixos',
    'ad_hoc': 'Ad hoc',
    'greedy': 'Guloso',
    'recursion': 'Recursão',
    'other': 'Outros',
  };

  // Fixed skill-map areas: key, label, and belonging topics.
  // No area may share the exact same label as a topic.
  static const _areas = [
    ('implementation', 'Implementação', ['simulation']),
    ('brute_force', 'Força bruta', ['complete_search', 'recursion']),
    ('techniques', 'Técnicas', ['sorting', 'two_pointers', 'prefix_sum']),
    ('strategy', 'Estratégia', ['greedy']),
    ('reasoning', 'Raciocínio', ['ad_hoc', 'other']),
  ];

  /// Default daily goal in minutes when the student has not chosen one.
  static const defaultDailyGoal = 15;

  /// Localized difficulty label; falls back to the raw key if unknown.
  static String difficultyLabel(String key) => _difficulties[key] ?? key;

  /// Localized topic label; falls back to the raw key if unknown.
  static String topicLabel(String key) => _topics[key] ?? key;

  /// Ordered skill-map area keys matching the Radar Chart in Progress.
  static List<String> get areaKeys => [for (final a in _areas) a.$1];

  /// Resolves the skill-map area key for a raw database [topic].
  /// Unknown or empty topics default to `'reasoning'`.
  static String areaOf(String? topic) =>
      _areaOf(topic?.trim().toLowerCase() ?? '');

  /// Curated problem list for the Home screen:
  /// - [inProgress]: all problems with [ProgressStatus.inProgress], most recent first.
  /// - [recommended]: up to [recommendationLimit] additional problems not in
  ///   [inProgress], prioritized via unlocked trail progression ([focusedTrail]
  ///   next node -> other unlocked trail next/open nodes), then uncompleted
  ///   problems prioritizing [weakestArea] and easier difficulty, and finally
  ///   lowest-score completed problems for review if all are completed.
  static ({
    List<Map<String, dynamic>> inProgress,
    List<Map<String, dynamic>> recommended,
  })
  curateHomeProblems(
    List<Map<String, dynamic>> problems,
    ProgressSummary? summary, {
    int recommendationLimit = 5,
  }) {
    final byId = <int, Map<String, dynamic>>{};
    final validProblems = <Map<String, dynamic>>[];
    for (final p in problems) {
      final id = (p['id'] as num?)?.toInt();
      if (id == null) continue;
      byId[id] = p;
      validProblems.add(p);
    }

    int idOf(Map<String, dynamic> p) => (p['id'] as num).toInt();

    int difficultyRank(Map<String, dynamic> p) =>
        switch (_normalizeKey(p['difficulty'])) {
          'easy' => 0,
          'medium' => 1,
          'hard' => 2,
          _ => 3,
        };

    if (summary == null) {
      final firstTrailOrder = <int, int>{
        for (final (idx, id) in trails.first.problemIds.indexed) id: idx,
      };
      final sorted = [...validProblems]
        ..sort((a, b) {
          final ta = firstTrailOrder[idOf(a)] ?? firstTrailOrder.length;
          final tb = firstTrailOrder[idOf(b)] ?? firstTrailOrder.length;
          if (ta != tb) return ta.compareTo(tb);
          final da = difficultyRank(a);
          final db = difficultyRank(b);
          return da != db ? da.compareTo(db) : idOf(a).compareTo(idOf(b));
        });
      return (
        inProgress: const [],
        recommended: sorted.take(recommendationLimit).toList(),
      );
    }

    final progressById = {
      for (final p in summary.problems) p.problemId: p,
    };

    final inProgress = [
      for (final p in validProblems)
        if (progressById[idOf(p)]?.status == ProgressStatus.inProgress) p,
    ]..sort((a, b) {
      final da = progressById[idOf(a)]?.lastAttemptAt;
      final db = progressById[idOf(b)]?.lastAttemptAt;
      if (da != null && db != null) {
        final cmp = db.compareTo(da);
        if (cmp != 0) return cmp;
      } else if (da != null) {
        return -1;
      } else if (db != null) {
        return 1;
      }
      return idOf(a).compareTo(idOf(b));
    });

    final pickedIds = <int>{for (final p in inProgress) idOf(p)};
    final recommended = <Map<String, dynamic>>[];

    void tryAddId(int? id) {
      if (id == null || recommended.length >= recommendationLimit) return;
      final row = byId[id];
      if (row == null) return;
      if (pickedIds.add(id)) {
        recommended.add(row);
      }
    }

    final weakArea = summary.highlights.weakestArea?.key;

    // 1. Trail progression: focused trail first, then other unlocked trails.
    final trailList = computeTrails(summary.problems);
    final focused = focusedTrail(trailList);
    final orderedTrails = <TrailProgress>[
      if (focused != null && !focused.locked) focused,
      for (final t in trailList)
        if (!t.locked && t != focused) t,
    ];

    for (final t in orderedTrails) {
      tryAddId(t.next?.problemId);
    }

    for (final t in orderedTrails) {
      final openNodes = [
        for (final (idx, node) in t.nodes.indexed)
          if (node.state == TrailNodeState.open) (idx: idx, node: node),
      ]..sort((a, b) {
        final rowA = byId[a.node.problem.problemId];
        final rowB = byId[b.node.problem.problemId];
        if (weakArea != null && rowA != null && rowB != null) {
          final wa = areaOf(rowA['topic']?.toString()) == weakArea ? 0 : 1;
          final wb = areaOf(rowB['topic']?.toString()) == weakArea ? 0 : 1;
          if (wa != wb) return wa.compareTo(wb);
        }
        if (rowA != null && rowB != null) {
          final da = difficultyRank(rowA);
          final db = difficultyRank(rowB);
          if (da != db) return da.compareTo(db);
        }
        return a.idx.compareTo(b.idx);
      });
      for (final entry in openNodes) {
        tryAddId(entry.node.problem.problemId);
      }
    }

    // 2. Remaining uncompleted problems (prioritizing weakest area & easier difficulty).
    final uncompleted = [
      for (final p in validProblems)
        if (!pickedIds.contains(idOf(p)) &&
            progressById[idOf(p)]?.status != ProgressStatus.completed)
          p,
    ]..sort((a, b) {
      if (weakArea != null) {
        final wa = areaOf(a['topic']?.toString()) == weakArea ? 0 : 1;
        final wb = areaOf(b['topic']?.toString()) == weakArea ? 0 : 1;
        if (wa != wb) return wa.compareTo(wb);
      }
      final da = difficultyRank(a);
      final db = difficultyRank(b);
      return da != db ? da.compareTo(db) : idOf(a).compareTo(idOf(b));
    });
    for (final p in uncompleted) {
      tryAddId(idOf(p));
    }

    // 3. Review fallback: lowest-score completed problems if fewer than limit remain.
    if (recommended.length < recommendationLimit) {
      final completed = [
        for (final p in validProblems)
          if (!pickedIds.contains(idOf(p))) p,
      ]..sort((a, b) {
        final sa = progressById[idOf(a)]?.bestScore ?? 0;
        final sb = progressById[idOf(b)]?.bestScore ?? 0;
        final scoreCmp = sa.compareTo(sb);
        if (scoreCmp != 0) return scoreCmp;
        final da = difficultyRank(a);
        final db = difficultyRank(b);
        return da != db ? da.compareTo(db) : idOf(a).compareTo(idOf(b));
      });
      for (final p in completed) {
        tryAddId(idOf(p));
      }
    }

    return (inProgress: inProgress, recommended: recommended);
  }

  /// Builds [ProfileData]. The `users` row may be missing (RLS); falls back to
  /// auth metadata in that case.
  static ProfileData buildProfile({
    required List<Map<String, dynamic>> problems,
    required DateTime now,
    Map<String, dynamic>? userRow,
    Map<String, dynamic>? metadata,
    String? email,
    String? createdAt,
  }) {
    final cleanEmail = email?.trim() ?? '';
    final username = _firstNonEmpty([
      userRow?['username'],
      metadata?['username'],
      metadata?['user_name'],
      cleanEmail.split('@').first,
    ]);
    final name = _firstNonEmpty([
      userRow?['name'],
      metadata?['name'],
      metadata?['full_name'],
      username,
      'Visitante',
    ]);

    return ProfileData(
      displayName: name,
      username: username,
      email: cleanEmail,
      memberSince: parseDate(userRow?['created_at']) ?? parseDate(createdAt),
      initials: _initials(name),
      dailyGoalMinutes: _dailyGoal(metadata),
      summary: buildSummary(problems: problems, now: now),
    );
  }

  /// Builds [ProgressSummary]. [now] defines "today" in local time.
  static ProgressSummary buildSummary({
    required List<Map<String, dynamic>> problems,
    required DateTime now,
  }) {
    final today = now.toLocal();
    final list = <ProblemProgress>[];
    final timeline = <(AttemptRow, ScorePoint)>[];
    var answered = 0;
    var correct = 0;
    var totalTime = 0;
    var todayTime = 0;
    final byTopicCounts = <String, ({int answered, int correct})>{};

    for (final row in problems) {
      final attempts = _attempts(row);
      final problem = _problem(row, attempts);
      list.add(problem);

      for (final t in attempts) {
        final submitted = t.answers.length;
        final right = t.answers.where((r) => r.isCorrect).length;
        answered += submitted;
        correct += right;
        byTopicCounts.update(
          problem.topic,
          (n) => (answered: n.answered + submitted, correct: n.correct + right),
          ifAbsent: () => (answered: submitted, correct: right),
        );
        totalTime += t.timeSeconds;
        if (_day(t.date) == _day(today)) todayTime += t.timeSeconds;
        timeline.add((
          t,
          ScorePoint(
            date: t.date,
            problemId: problem.problemId,
            title: problem.title,
            score: t.score,
            timeSeconds: t.timeSeconds,
            correctCount: t.correctCount,
            totalQuestions: t.totalQuestions,
          ),
        ));
      }
    }

    list.sort(_byStatusAndDifficulty);
    timeline.sort((a, b) => AttemptRow.byDate(a.$1, b.$1));

    final byDay = <DateTime, int>{};
    for (final (t, _) in timeline) {
      byDay.update(_day(t.date), (n) => n + 1, ifAbsent: () => 1);
    }

    final completed = _completedCount(list);
    final topics = _byTopic(list, byTopicCounts);
    final areas = _byArea(list, topics, byTopicCounts);

    return ProgressSummary(
      totalProblems: list.length,
      completedProblems: completed,
      completionRate: _fraction(completed, list.length),
      averageBestScore: _averageScore(list),
      accuracy: _fraction(correct, answered),
      answeredQuestions: answered,
      correctAnswers: correct,
      totalAttempts: timeline.length,
      totalTimeSeconds: totalTime,
      todayTimeSeconds: todayTime,
      currentStreakDays: _currentStreak(byDay, today),
      bestStreakDays: _bestStreak(byDay),
      byDifficulty: List.unmodifiable(_byDifficulty(list)),
      byTopic: List.unmodifiable(topics),
      byArea: List.unmodifiable(areas),
      scoreTimeline: List.unmodifiable(timeline.map((item) => item.$2)),
      problems: List.unmodifiable(list),
      highlights: _highlights(list, topics, areas),
    );
  }

  /// Builds detail metrics for a single problem. [problem] includes `questions`.
  static ProblemProgressDetail buildDetail(Map<String, dynamic> problem) {
    final attempts = _attempts(problem);
    final questions = parseRows(problem['questions']);
    questions.sort(
      (a, b) => parseInt(
        a['question_order'],
      ).compareTo(parseInt(b['question_order'])),
    );

    final stats = [
      for (final q in questions)
        _questionStats(q, [
          for (final t in attempts)
            ...t.answers.where((r) => r.questionId == parseInt(q['id'])),
        ]),
    ];

    QuestionStats? mostMissed;
    for (final s in stats.where((s) => s.timesWrong > 0)) {
      if (mostMissed == null ||
          s.timesWrong > mostMissed.timesWrong ||
          (s.timesWrong == mostMissed.timesWrong &&
              s.accuracy < mostMissed.accuracy)) {
        mostMissed = s;
      }
    }

    return ProblemProgressDetail(
      attempts: List.unmodifiable([
        for (final t in attempts)
          AttemptRecord(
            attemptNumber: t.attemptNumber,
            score: t.score,
            correctCount: t.correctCount,
            totalQuestions: t.totalQuestions,
            timeSeconds: t.timeSeconds,
            completedAt: t.date,
          ),
      ]),
      perQuestion: List.unmodifiable(stats),
      mostMissedQuestion: mostMissed,
    );
  }

  // --- Problems ---

  static List<AttemptRow> _attempts(Map<String, dynamic> problem) =>
      parseRows(problem['problem_attempts'])
          .map(AttemptRow.fromMap)
          .toList()
        ..sort(AttemptRow.byDate);

  static ProblemProgress _problem(
    Map<String, dynamic> row,
    List<AttemptRow> attempts,
  ) {
    final progression = parseRows(row['problem_progression']).firstOrNull;
    final latest = attempts.lastOrNull;
    final started = progression != null || attempts.isNotEmpty;

    // Consolidated score may be absent if saving stopped midway
    final bestScore = started
        ? attempts
              .map((t) => t.score)
              .fold(parseDouble(progression?['best_score']), max)
        : null;

    final ProgressStatus status;
    if (!started) {
      status = ProgressStatus.notStarted;
    } else if (progression?['status'] == 'completed') {
      status = ProgressStatus.completed;
    } else {
      status = ProgressStatus.inProgress;
    }

    final difficulty = _normalizeKey(row['difficulty']);
    final topic = _normalizeKey(row['topic']);

    return ProblemProgress(
      problemId: parseInt(row['id']),
      title: row['title']?.toString() ?? '',
      description: row['description']?.toString() ?? '',
      difficulty: difficulty,
      difficultyLabel: difficultyLabel(difficulty),
      topic: topic,
      topicLabel: topicLabel(topic),
      status: status,
      bestScore: bestScore,
      attempts: attempts.length,
      lastAttemptAt: latest?.date,
      lastAttemptResults: List.unmodifiable([
        if (latest != null)
          for (final r in latest.answers) r.isCorrect,
      ]),
      level: _level(bestScore),
    );
  }

  static ProgressLevel _level(double? bestScore) {
    if (bestScore == null) return ProgressLevel.none;
    if (bestScore >= 100) return ProgressLevel.mastered;
    if (bestScore >= 70) return ProgressLevel.good;
    return ProgressLevel.practice;
  }

  static int _byStatusAndDifficulty(ProblemProgress a, ProblemProgress b) {
    final status = a.status.index.compareTo(b.status.index);
    return status != 0 ? status : _byDifficultyAndId(a, b);
  }

  static int _byDifficultyAndId(ProblemProgress a, ProblemProgress b) {
    final diff = _indexIn(
      _difficulties,
      a.difficulty,
    ).compareTo(_indexIn(_difficulties, b.difficulty));
    return diff != 0 ? diff : a.problemId.compareTo(b.problemId);
  }

  // --- Aggregations ---

  static List<DifficultyProgress> _byDifficulty(List<ProblemProgress> list) {
    return _difficulties.entries.map((d) {
      final group = list.where((p) => p.difficulty == d.key).toList();
      final completed = _completedCount(group);
      return DifficultyProgress(
        key: d.key,
        label: d.value,
        total: group.length,
        completed: completed,
        completionRate: _fraction(completed, group.length),
        averageScore: _averageScore(group),
      );
    }).toList();
  }

  static List<TopicProgress> _byTopic(
    List<ProblemProgress> list,
    Map<String, ({int answered, int correct})> byTopicCounts,
  ) {
    final keys = list.map((p) => p.topic).toSet().toList()
      ..sort((a, b) {
        final pos = _indexIn(_topics, a).compareTo(_indexIn(_topics, b));
        return pos != 0 ? pos : a.compareTo(b);
      });

    return keys.map((key) {
      final group = list.where((p) => p.topic == key).toList();
      final avg = _averageScore(group);
      return TopicProgress(
        key: key,
        label: topicLabel(key),
        total: group.length,
        attempted: group.where((p) => p.bestScore != null).length,
        completed: _completedCount(group),
        averageScore: avg,
        normalized: avg / 100,
        accuracy: _fraction(
          byTopicCounts[key]?.correct ?? 0,
          byTopicCounts[key]?.answered ?? 0,
        ),
      );
    }).toList();
  }

  static List<SkillArea> _byArea(
    List<ProblemProgress> list,
    List<TopicProgress> topics,
    Map<String, ({int answered, int correct})> byTopicCounts,
  ) {
    return _areas.map((area) {
      final (key, label, _) = area;
      final group = list.where((p) => _areaOf(p.topic) == key).toList();
      final answers = byTopicCounts.entries.where((e) => _areaOf(e.key) == key);
      final submitted = answers.fold(0, (n, e) => n + e.value.answered);
      final right = answers.fold(0, (n, e) => n + e.value.correct);
      return SkillArea(
        key: key,
        label: label,
        total: group.length,
        attempted: group.where((p) => p.bestScore != null).length,
        accuracy: _fraction(right, submitted),
        answered: submitted,
        correct: right,
        topics: List.unmodifiable(topics.where((t) => _areaOf(t.key) == key)),
      );
    }).toList();
  }

  /// Resolves the skill area for [topic]; unknown topics default to reasoning ("other").
  static String _areaOf(String topic) => _areas
      .firstWhere((a) => a.$3.contains(topic), orElse: () => _areas.last)
      .$1;

  static ProgressHighlights _highlights(
    List<ProblemProgress> list,
    List<TopicProgress> topics,
    List<SkillArea> areas,
  ) {
    SkillArea? strongestArea;
    SkillArea? weakestArea;
    final attemptedAreas = areas.where((a) => a.attempted > 0).toList();
    for (final a in attemptedAreas) {
      if (strongestArea == null || a.accuracy > strongestArea.accuracy) {
        strongestArea = a;
      }
    }
    // Weakest area is always distinct: strongest and weakest never repeat
    for (final a in attemptedAreas.where((a) => a != strongestArea)) {
      if (weakestArea == null || a.accuracy < weakestArea.accuracy) {
        weakestArea = a;
      }
    }

    TopicProgress? strongestTopic;
    TopicProgress? weakestTopic;
    for (final t in topics.where((t) => t.attempted > 0)) {
      if (strongestTopic == null ||
          t.averageScore > strongestTopic.averageScore) {
        strongestTopic = t;
      }
      if (weakestTopic == null || t.averageScore < weakestTopic.averageScore) {
        weakestTopic = t;
      }
    }

    final unstarted = list
        .where((p) => p.bestScore == null && p.topic == weakestTopic?.key)
        .toList();
    unstarted.sort(_byDifficultyAndId);

    final attempted = list.where((p) => p.bestScore != null).toList();
    attempted.sort((a, b) {
      final score = a.bestScore!.compareTo(b.bestScore!);
      return score != 0 ? score : _byDifficultyAndId(a, b);
    });

    return ProgressHighlights(
      strongestTopic: strongestTopic,
      weakestTopic: weakestTopic,
      strongestArea: strongestArea,
      weakestArea: weakestArea,
      suggestedNextProblem: unstarted.firstOrNull ?? attempted.firstOrNull,
    );
  }

  static int _completedCount(List<ProblemProgress> list) =>
      list.where((p) => p.status == ProgressStatus.completed).length;

  static double _averageScore(List<ProblemProgress> list) {
    final scores = list.map((p) => p.bestScore).nonNulls.toList();
    if (scores.isEmpty) return 0;
    return scores.reduce((a, b) => a + b) / scores.length;
  }

  // --- Days and streaks ---
  // Days are stepped via calendar arithmetic (day + 1) rather than 24h
  // increments to avoid daylight-saving-time drift.

  static DateTime _day(DateTime d, [int offset = 0]) =>
      DateTime(d.year, d.month, d.day + offset);

  static int _currentStreak(Map<DateTime, int> byDay, DateTime today) {
    // Streak stays alive if the latest attempt occurred yesterday
    var day = _day(today);
    if (!byDay.containsKey(day)) day = _day(day, -1);

    var streak = 0;
    while (byDay.containsKey(day)) {
      streak++;
      day = _day(day, -1);
    }
    return streak;
  }

  static int _bestStreak(Map<DateTime, int> byDay) {
    var best = 0;
    for (final start in byDay.keys) {
      // Only start counting from the first day of each contiguous run
      if (byDay.containsKey(_day(start, -1))) continue;
      var length = 1;
      while (byDay.containsKey(_day(start, length))) {
        length++;
      }
      best = max(best, length);
    }
    return best;
  }

  // --- Questions and text helpers ---

  static QuestionStats _questionStats(
    Map<String, dynamic> question,
    List<AnswerRow> answers,
  ) {
    final right = answers.where((r) => r.isCorrect).length;
    return QuestionStats(
      questionOrder: parseInt(question['question_order']),
      statement: question['statement']?.toString() ?? '',
      timesAnswered: answers.length,
      timesCorrect: right,
      accuracy: _fraction(right, answers.length),
    );
  }

  static String _normalizeKey(dynamic value) =>
      value?.toString().trim().toLowerCase() ?? '';

  /// Index of [key] in [map]; unknown keys sort to the end.
  static int _indexIn(Map<String, String> map, String key) {
    final idx = map.keys.toList().indexOf(key);
    return idx == -1 ? map.length : idx;
  }

  static double _fraction(int part, int total) => total == 0 ? 0 : part / total;

  static int _dailyGoal(Map<String, dynamic>? metadata) {
    final goal = parseInt(metadata?['daily_goal_minutes']);
    return goal > 0 ? goal : defaultDailyGoal;
  }

  static String _firstNonEmpty(List<dynamic> options) => options
      .map((o) => o?.toString().trim() ?? '')
      .firstWhere((text) => text.isNotEmpty, orElse: () => '');

  /// First character of the first and last name segments.
  static String _initials(String name) {
    final parts = name.split(RegExp(r'\s+'));
    return [
      parts.first,
      if (parts.length > 1) parts.last,
    ].map((p) => String.fromCharCode(p.runes.first)).join().toUpperCase();
  }
}
