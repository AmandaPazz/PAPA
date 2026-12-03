import '../models/problem_progress_detail.dart';
import '../models/profile_data.dart';
import '../models/progress_summary.dart';
import '../models/trail.dart';
import '../services/progress_calculator.dart';

/// Sample scenarios for previewing trails and progress screens without login.
enum MockScenario {
  /// Default sample student (First Steps at 5 of 6).
  standard,

  /// No attempts recorded yet.
  newStudent,

  /// First Steps halfway through: 3 completed and 1 in progress.
  halfFirstSteps,

  /// Only First Steps completed: remaining trails have just unlocked.
  firstStepsCompleted,

  /// All problems completed.
  allCompleted,
}

/// Deterministic mock data for building and animating screens without network.
///
/// Raw rows are processed through [ProgressCalculator] so all metrics remain
/// internally consistent with dates relative to today.
abstract final class ProgressMock {
  /// Full profile for a sample student.
  static ProfileData buildProfile({
    DateTime? now,
    MockScenario scenario = MockScenario.standard,
  }) {
    final today = now ?? DateTime.now();
    return ProgressCalculator.buildProfile(
      problems: _buildRows(today, scenario),
      now: today,
      userRow: {
        'name': 'Ana Exemplo',
        'username': 'ana.exemplo',
        'created_at': _toIso(
          DateTime(today.year, today.month, today.day - 120),
        ),
      },
      email: 'ana@exemplo.com',
      metadata: {'daily_goal_minutes': 20},
    );
  }

  /// Progress summary only.
  static ProgressSummary buildSummary({
    DateTime? now,
    MockScenario scenario = MockScenario.standard,
  }) => buildProfile(now: now, scenario: scenario).summary;

  /// Detail metrics for one of the sample problems (IDs 1..18).
  static ProblemProgressDetail buildDetail(
    int problemId, {
    DateTime? now,
    MockScenario scenario = MockScenario.standard,
  }) {
    final rows = _buildRows(now ?? DateTime.now(), scenario);
    return ProgressCalculator.buildDetail(
      rows.firstWhere((row) => row['id'] == problemId),
    );
  }

  // Title, topic, difficulty, and mistakes on best attempt
  // (null = not started, 0 = mastered, 1 = good, 2 = practice)
  static const _problems = [
    ('Pintura de Cerca', 'ad_hoc', 'easy', 0),
    ('Misturando Leite', 'simulation', 'easy', 0),
    ('Jogo das Conchas', 'simulation', 'easy', 1),
    ('Onde eu estou?', 'complete_search', 'easy', 1),
    ('Controle de Cestos', 'simulation', 'medium', 1),
    ('Treino de Atletismo', 'complete_search', 'easy', 2),
    ('Fila para a Foto', 'complete_search', 'medium', 2),
    ('Medindo o Tráfego', 'simulation', 'hard', null),
    ('Fábrica de Cacau', 'ad_hoc', 'easy', 1),
    ('Adivinhe o Animal', 'complete_search', 'medium', null),
    ('Ordem de Atendimento', 'greedy', 'hard', 1),
    ('Jokenpô Misterioso', 'complete_search', 'easy', 2),
    ('Multa de Velocidade', 'simulation', 'easy', 0),
    ('Jogo da Velha em Equipe', 'ad_hoc', 'easy', null),
    ('Processador de Palavras', 'simulation', 'easy', null),
    ('Líderes', 'ad_hoc', 'hard', null),
    ('Salva-Vidas', 'complete_search', 'medium', null),
    ('Fogos de São João', 'simulation', 'medium', null),
  ];

  // Attempts per day from oldest to today (one row per week).
  // Ends with 6 consecutive days; longest streak is 9.
  static const _attemptsPerDay =
      '0010010'
      '1002000'
      '0100310'
      '0020010'
      '1100020'
      '0013000'
      '2010052'
      '1321421'
      '0001000'
      '2001001'
      '0120030'
      '0100200'
      '1030001'
      '0200110'
      '1005020'
      '0121352';

  /// Mistakes in the best attempt for problem [id] under [scenario]
  /// (`null` = not started, `0` or `1` = completed, `2` = in progress).
  static int? _mistakes(int id, MockScenario scenario) {
    final defaultVal = _problems[id - 1].$4;
    final entryIds = trails.first.problemIds;
    return switch (scenario) {
      MockScenario.standard => defaultVal,
      MockScenario.newStudent => null,
      // First 3 completed, 4th in progress
      MockScenario.halfFirstSteps => switch (entryIds.indexOf(id)) {
        0 || 1 || 2 => 0,
        3 => 2,
        _ => null,
      },
      MockScenario.firstStepsCompleted =>
        entryIds.contains(id) ? (defaultVal ?? 0).clamp(0, 1) : null,
      MockScenario.allCompleted => (defaultVal ?? 0).clamp(0, 1),
    };
  }

  static List<Map<String, dynamic>> _buildRows(
    DateTime today, [
    MockScenario scenario = MockScenario.standard,
  ]) {
    final rows = [
      for (final (i, p) in _problems.indexed)
        <String, dynamic>{
          'id': i + 1,
          'title': p.$1,
          'topic': p.$2,
          'difficulty': p.$3,
          'description': 'Frase curta de exemplo sobre "${p.$1}".',
          'questions': _buildQuestions(i + 1),
          'problem_progression': <Map<String, dynamic>>[],
          'problem_attempts': <Map<String, dynamic>>[],
          'mistakes': _mistakes(i + 1, scenario),
        },
    ];
    final started = [
      for (final row in rows)
        if (row['mistakes'] != null) row,
    ];
    if (started.isEmpty) return rows;

    // Distribute attempts across days, cycling through started problems
    var attemptSeq = 0;
    for (var d = 0; d < _attemptsPerDay.length; d++) {
      final daysAgo = _attemptsPerDay.length - 1 - d;
      for (var i = 0; i < int.parse(_attemptsPerDay[d]); i++) {
        // Today uses the current timestamp so it never falls in the future
        final date = daysAgo == 0
            ? today
            : DateTime(today.year, today.month, today.day - daysAgo, 19, i * 9);
        _appendAttempt(started[attemptSeq % started.length], ++attemptSeq, date);
      }
    }
    return rows;
  }

  static List<Map<String, dynamic>> _buildQuestions(int problemId) {
    const statements = [
      'O que o problema pede como resposta?',
      'Qual informação você precisa guardar a cada passo?',
      'Que caso especial quebra a solução mais simples?',
      'Qual estratégia resolve o problema?',
      'Quantas operações essa solução faz, no pior caso?',
    ];
    // 4 or 5 questions per problem
    return [
      for (var i = 0; i < 4 + problemId % 2; i++)
        {
          'id': problemId * 10 + i,
          'question_order': i + 1,
          'statement': statements[i],
        },
    ];
  }

  /// Appends an attempt: the student improves toward the problem's final score.
  static void _appendAttempt(
    Map<String, dynamic> row,
    int id,
    DateTime date,
  ) {
    final questions = row['questions'] as List<Map<String, dynamic>>;
    final attempts = row['problem_attempts'] as List<Map<String, dynamic>>;
    final mistakes = row['mistakes'] as int;
    final total = questions.length;

    final attemptNumber = attempts.length + 1;
    final correctCount = attemptNumber < total - mistakes
        ? attemptNumber
        : total - mistakes;

    attempts.add({
      'id': id,
      'attempt_number': attemptNumber,
      'correct_count': correctCount,
      'total_questions': total,
      'score_percentage': correctCount / total * 100,
      'time_seconds': 420 - attemptNumber * 25 + (id * 37) % 60,
      'completed_at': _toIso(date),
      'question_attempts': [
        for (final (i, q) in questions.indexed)
          {
            'question_id': q['id'],
            // Vary which questions are missed across attempts
            'is_correct': (i + attemptNumber) % total < correctCount,
            'questions': {'question_order': q['question_order']},
          },
      ],
    });

    row['problem_progression'] = [
      {
        'status': mistakes < 2 ? 'completed' : 'in_progress',
        'best_score': (total - mistakes) / total * 100,
      },
    ];
  }

  static String _toIso(DateTime date) => date.toUtc().toIso8601String();
}
