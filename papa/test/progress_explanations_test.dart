import 'package:flutter_test/flutter_test.dart';
import 'package:papa/components/progress_explanations.dart';
import 'package:papa/models/progress_summary.dart';
import 'package:papa/services/progress_calculator.dart';

final agora = DateTime(2026, 11, 25, 12);

/// Problema com uma tentativa por item de [tentativas]: (acertos, dia).
Map<String, dynamic> problema(
  int id,
  String topico, {
  String dificuldade = 'easy',
  String status = 'completed',
  List<(int, int)> tentativas = const [],
  int total = 4,
  int? respondidas,
}) => {
  'id': id,
  'title': 'Problema $id',
  'topic': topico,
  'difficulty': dificuldade,
  'problem_progression': [
    if (tentativas.isNotEmpty) {'status': status, 'best_score': 0},
  ],
  'problem_attempts': [
    for (final (i, (certas, dia)) in tentativas.indexed)
      {
        'id': id * 10 + i,
        'correct_count': certas,
        'total_questions': total,
        'score_percentage': certas / total * 100,
        'time_seconds': 90,
        'completed_at': DateTime(2026, 11, dia, 9).toUtc().toIso8601String(),
        'question_attempts': [
          for (var q = 0; q < (respondidas ?? total); q++)
            {'question_id': q, 'is_correct': q < certas},
        ],
      },
  ],
};

ProgressSummary resumo(List<Map<String, dynamic>> problemas) =>
    ProgressCalculator.resumo(problemas: problemas, agora: agora);

final exemplo = resumo([
  problema(1, 'ad_hoc', tentativas: [(1, 24), (3, 25)]),
  // As vidas acabaram: respondeu 3 das 4 perguntas
  problema(
    2,
    'greedy',
    dificuldade: 'hard',
    status: 'in_progress',
    tentativas: [(0, 20)],
    respondidas: 3,
  ),
  problema(3, 'greedy'),
]);

void main() {
  test('mapa: só a taxa de acerto, por área, e áreas vazias', () {
    final textos = explicarMapa(exemplo);
    expect(textos.join(' '), isNot(contains('média')));
    expect(textos.join(' '), isNot(contains('nota')));
    expect(
      textos,
      contains('Em Raciocínio você acertou 50% (4 de 8 respostas).'),
    );
    expect(
      textos,
      contains('Em Estratégia você acertou 0% (0 de 3 respostas).'),
    );
    expect(
      textos.last,
      'Sem tentativas ainda, no centro do mapa: Implementação, Força bruta, '
      'Técnicas.',
    );
  });

  test('mapa: área tentada sem respostas registradas', () {
    final r = resumo([
      problema(1, 'greedy', tentativas: [(2, 25)], respondidas: 0),
    ]);
    expect(
      explicarMapa(r),
      contains('Em Estratégia ainda não há respostas registradas.'),
    );
  });

  test('dificuldades: concluídos, média, sem notas e sem problemas', () {
    final textos = explicarDificuldades(exemplo);
    expect(
      textos[1],
      'Fácil: 1 de 2 concluídos (50%). A média 7,5 é a sua melhor nota no '
      'único problema que tentou.',
    );
    expect(textos[2], 'Médio: nenhum problema cadastrado.');
    expect(textos[3], startsWith('Difícil: 0 de 1 concluídos (0%).'));

    final semNotas = explicarDificuldades(resumo([problema(1, 'greedy')]));
    expect(semNotas[1], endsWith('você ainda não tentou nenhum.'));

    final varios = explicarDificuldades(
      resumo([
        problema(1, 'greedy', tentativas: [(4, 25)]),
        problema(2, 'greedy', tentativas: [(2, 25)]),
      ]),
    );
    expect(
      varios[1],
      endsWith(
        'A média 7,5 é das suas melhores notas nos 2 problemas que tentou.',
      ),
    );
  });

  test('notas: última, menor e diferença, com a conta de cada uma', () {
    final textos = explicarNotas(exemplo);
    expect(
      textos[1],
      'O ponto azul, 7,5, é a sua última tentativa em "Problema 1", no dia '
      '25/11/2026, com 3 de 4 perguntas certas.',
    );
    expect(
      textos[2],
      'O ponto laranja, 0,0, é a sua menor nota: tentativa em "Problema 2", '
      'no dia 20/11/2026, com 0 de 4 perguntas certas.',
    );
    expect(
      textos[3],
      startsWith(
        'O selo +7,5 é a diferença entre a última nota (7,5) e a primeira '
        '(0,0, tentativa em "Problema 2"',
      ),
    );
  });

  test('notas: uma tentativa só não fala de menor nem de selo', () {
    final uma = explicarNotas(
      resumo([
        problema(1, 'greedy', tentativas: [(2, 25)]),
      ]),
    );
    expect(uma, hasLength(2));
    expect(uma.last, startsWith('O ponto azul, 5,0'));
    expect(explicarNotas(resumo([])).last, 'Você ainda não tem tentativas.');
  });

  test('números: cada cartão usa os valores do aluno', () {
    expect(
      explicarConcluidos(exemplo).first,
      'Você concluiu 1 de 3 problemas (33%).',
    );
    expect(
      explicarMedia(exemplo).first,
      '3,8 é a média das suas melhores notas em 2 problemas que você já '
      'tentou.',
    );
    expect(
      explicarAcerto(exemplo).first,
      startsWith('Sua taxa de acerto é de 36% (4 de 11 respostas)'),
    );
    expect(
      explicarTentativas(exemplo).first,
      'Você fez 3 tentativas em 2 problemas.',
    );
    expect(
      explicarTempo(exemplo).first,
      'Você estudou 4m no total, somando 3 tentativas. Hoje: 1m.',
    );
    expect(
      explicarOfensiva(exemplo).first,
      startsWith('Sua ofensiva é de 2 dias'),
    );
    expect(explicarOfensiva(exemplo).last, endsWith('foi de 2 dias.'));
  });

  test('aluno sem tentativas: nenhum texto com número sem sentido', () {
    final r = resumo([problema(1, 'greedy')]);
    final todos = [
      ...explicarMapa(r),
      ...explicarDificuldades(r),
      ...explicarNotas(r),
      ...explicarConcluidos(r),
      ...explicarMedia(r),
      ...explicarAcerto(r),
      ...explicarTentativas(r),
      ...explicarTempo(r),
      ...explicarOfensiva(r),
    ].join(' ');
    expect(todos, isNot(contains('NaN')));
    expect(todos, contains('Você ainda não tentou nenhum problema'));
    expect(todos, contains('Você ainda não respondeu nenhuma pergunta.'));
    expect(todos, contains('Você está sem ofensiva'));
  });
}
