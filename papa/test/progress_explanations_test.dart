import 'package:flutter_test/flutter_test.dart';
import 'package:papa/components/progress_explanations.dart';
import 'package:papa/models/progress_summary.dart';
import 'package:papa/services/progress_calculator.dart';

final now = DateTime(2026, 11, 25, 12);

/// Problem with one attempt per entry in [attempts]: `(correctCount, day)`.
Map<String, dynamic> buildProblem(
  int id,
  String topic, {
  String difficulty = 'easy',
  String status = 'completed',
  List<(int, int)> attempts = const [],
  int total = 4,
  int? answered,
}) => {
  'id': id,
  'title': 'Problema $id',
  'topic': topic,
  'difficulty': difficulty,
  'problem_progression': [
    if (attempts.isNotEmpty) {'status': status, 'best_score': 0},
  ],
  'problem_attempts': [
    for (final (i, (correct, day)) in attempts.indexed)
      {
        'id': id * 10 + i,
        'correct_count': correct,
        'total_questions': total,
        'score_percentage': correct / total * 100,
        'time_seconds': 90,
        'completed_at': DateTime(2026, 11, day, 9).toUtc().toIso8601String(),
        'question_attempts': [
          for (var q = 0; q < (answered ?? total); q++)
            {'question_id': q, 'is_correct': q < correct},
        ],
      },
  ],
};

ProgressSummary buildSummary(List<Map<String, dynamic>> problems) =>
    ProgressCalculator.buildSummary(problems: problems, now: now);

final sampleSummary = buildSummary([
  buildProblem(1, 'ad_hoc', attempts: [(1, 24), (3, 25)]),
  // Ran out of lives: answered 3 of 4 questions.
  buildProblem(
    2,
    'greedy',
    difficulty: 'hard',
    status: 'in_progress',
    attempts: [(0, 20)],
    answered: 3,
  ),
  buildProblem(3, 'greedy'),
]);

void main() {
  test('skill map: only accuracy rate per area, and empty areas', () {
    final texts = explainSkillMap(sampleSummary);
    expect(texts.join(' '), isNot(contains('média')));
    expect(texts.join(' '), isNot(contains('nota')));
    expect(
      texts,
      contains('Em Raciocínio você acertou 50% (4 de 8 respostas).'),
    );
    expect(
      texts,
      contains('Em Estratégia você acertou 0% (0 de 3 respostas).'),
    );
    expect(
      texts.last,
      'Sem tentativas ainda, no centro do mapa: Implementação, Força bruta, '
      'Técnicas.',
    );
  });

  test('skill map: attempted area with zero recorded answers', () {
    final s = buildSummary([
      buildProblem(1, 'greedy', attempts: [(2, 25)], answered: 0),
    ]);
    expect(
      explainSkillMap(s),
      contains('Em Estratégia ainda não há respostas registradas.'),
    );
  });

  test('difficulties: completed, average, no scores, and no problems', () {
    final texts = explainDifficulties(sampleSummary);
    expect(
      texts[1],
      'Fácil: 1 de 2 concluídos (50%). A média 7,5 é a sua melhor nota no '
      'único problema que tentou.',
    );
    expect(texts[2], 'Médio: nenhum problema cadastrado.');
    expect(texts[3], startsWith('Difícil: 0 de 1 concluídos (0%).'));

    final unattempted = explainDifficulties(
      buildSummary([buildProblem(1, 'greedy')]),
    );
    expect(unattempted[1], endsWith('você ainda não tentou nenhum.'));

    final multiple = explainDifficulties(
      buildSummary([
        buildProblem(1, 'greedy', attempts: [(4, 25)]),
        buildProblem(2, 'greedy', attempts: [(2, 25)]),
      ]),
    );
    expect(
      multiple[1],
      endsWith(
        'A média 7,5 é das suas melhores notas nos 2 problemas que tentou.',
      ),
    );
  });

  test('scores: latest, lowest, and difference with each breakdown', () {
    final texts = explainScores(sampleSummary);
    expect(
      texts[1],
      'O ponto azul, 7,5, é a sua última tentativa em "Problema 1", no dia '
      '25/11/2026, com 3 de 4 perguntas certas.',
    );
    expect(
      texts[2],
      'O ponto laranja, 0,0, é a sua menor nota: tentativa em "Problema 2", '
      'no dia 20/11/2026, com 0 de 4 perguntas certas.',
    );
    expect(
      texts[3],
      startsWith(
        'O selo +7,5 é a diferença entre a última nota (7,5) e a primeira '
        '(0,0, tentativa em "Problema 2"',
      ),
    );
  });

  test('scores: single attempt omits lowest and difference badge', () {
    final single = explainScores(
      buildSummary([
        buildProblem(1, 'greedy', attempts: [(2, 25)]),
      ]),
    );
    expect(single, hasLength(2));
    expect(single.last, startsWith('O ponto azul, 5,0'));
    expect(explainScores(buildSummary([])).last, 'Você ainda não tem tentativas.');
  });

  test('numbers: each card uses the student values', () {
    expect(
      explainCompleted(sampleSummary).first,
      'Você concluiu 1 de 3 problemas (33%).',
    );
    expect(
      explainAverage(sampleSummary).first,
      '3,8 é a média das suas melhores notas em 2 problemas que você já '
      'tentou.',
    );
    expect(
      explainAccuracy(sampleSummary).first,
      startsWith('Sua taxa de acerto é de 36% (4 de 11 respostas)'),
    );
    expect(
      explainAttempts(sampleSummary).first,
      'Você fez 3 tentativas em 2 problemas.',
    );
    expect(
      explainStudyTime(sampleSummary).first,
      'Você estudou 4m no total, somando 3 tentativas. Hoje: 1m.',
    );
    expect(
      explainStreak(sampleSummary).first,
      startsWith('Sua ofensiva é de 2 dias'),
    );
    expect(explainStreak(sampleSummary).last, endsWith('foi de 2 dias.'));
  });

  test('student without attempts: no nonsensical numbers in any explanation', () {
    final s = buildSummary([buildProblem(1, 'greedy')]);
    final allText = [
      ...explainSkillMap(s),
      ...explainDifficulties(s),
      ...explainScores(s),
      ...explainCompleted(s),
      ...explainAverage(s),
      ...explainAccuracy(s),
      ...explainAttempts(s),
      ...explainStudyTime(s),
      ...explainStreak(s),
    ].join(' ');
    expect(allText, isNot(contains('NaN')));
    expect(allText, contains('Você ainda não tentou nenhum problema'));
    expect(allText, contains('Você ainda não respondeu nenhuma pergunta.'));
    expect(allText, contains('Você está sem ofensiva'));
  });
}
