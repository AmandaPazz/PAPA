import 'package:flutter_test/flutter_test.dart';
import 'package:papa/models/problem_progress.dart';
import 'package:papa/models/progress_summary.dart';
import 'package:papa/services/progress_calculator.dart';

// Quarta-feira, 25/11/2026, ao meio-dia (horário local)
final agora = DateTime(2026, 11, 25, 12);

var _proximoId = 0;

/// Horário local de [diasAtras], no formato do banco (UTC, sem fuso).
String quando(int diasAtras, [int hora = 12, int minuto = 0]) {
  final local = DateTime(2026, 11, 25 - diasAtras, hora, minuto);
  return local.toUtc().toIso8601String().replaceAll('Z', '');
}

Map<String, dynamic> tentativa(
  List<bool> respostas, {
  String? data,
  double? nota,
  int? total,
  int? tempo = 60,
  int numero = 1,
}) {
  final id = ++_proximoId;
  final acertos = respostas.where((r) => r).length;
  return {
    'id': id,
    'attempt_number': numero,
    'correct_count': acertos,
    'total_questions': total ?? respostas.length,
    'score_percentage': nota ?? acertos / (total ?? respostas.length) * 100,
    'time_seconds': tempo,
    'completed_at': data ?? quando(0),
    'question_attempts': [
      for (final (i, certa) in respostas.indexed)
        {
          'question_id': i + 1,
          'is_correct': certa,
          'questions': {'question_order': i + 1},
        },
    ],
  };
}

Map<String, dynamic> problema(
  int id, {
  String topico = 'simulation',
  String dificuldade = 'easy',
  String? status,
  double? nota,
  List<Map<String, dynamic>> tentativas = const [],
}) => {
  'id': id,
  'title': 'Problema $id',
  'topic': topico,
  'difficulty': dificuldade,
  'description': 'Descrição $id',
  'problem_progression': [
    if (status != null) {'status': status, 'best_score': nota ?? 0},
  ],
  'problem_attempts': tentativas,
};

ProgressSummary resumo(List<Map<String, dynamic>> problemas, [DateTime? em]) =>
    ProgressCalculator.resumo(problemas: problemas, agora: em ?? agora);

/// Resumo de um problema com uma tentativa em cada data.
ProgressSummary comDatas(List<String> datas, [DateTime? em]) => resumo([
  problema(
    1,
    status: 'completed',
    tentativas: [
      for (final d in datas) tentativa([true], data: d),
    ],
  ),
], em);

ProgressLevel nivelDa(double nota) =>
    resumo([problema(1, status: 'completed', nota: nota)])
        .problems
        .single
        .level;

void main() {
  group('aluno sem tentativas', () {
    test('tudo zerado, sem NaN e sem destaques', () {
      final r = resumo([problema(1), problema(2, dificuldade: 'hard')]);

      expect(r.totalProblems, 2);
      expect(r.completedProblems, 0);
      expect(r.completionRate, 0);
      expect(r.averageBestScore, 0);
      expect(r.accuracy, 0);
      expect(r.totalAttempts, 0);
      expect(r.totalTimeSeconds, 0);
      expect(r.currentStreakDays, 0);
      expect(r.bestStreakDays, 0);
      expect(r.scoreTimeline, isEmpty);
      expect(r.todayTimeSeconds, 0);
      expect(r.scoreEvolution, isNull);
      expect(r.answeredProblems, isEmpty);
      expect(r.activityOf(agora).attempts, 0);
      expect(r.byArea, hasLength(5));
      expect(r.byArea.every((a) => a.accuracy == 0), isTrue);
      expect(r.highlights.strongestArea, isNull);
      expect(r.highlights.weakestArea, isNull);
      expect(r.highlights.strongestTopic, isNull);
      expect(r.highlights.weakestTopic, isNull);
      expect(r.highlights.suggestedNextProblem, isNull);

      final p = r.problems.first;
      expect(p.status, ProgressStatus.notStarted);
      expect(p.level, ProgressLevel.none);
      expect(p.bestScore, isNull);
      expect(p.lastAttemptAt, isNull);
      expect(p.lastAttemptResults, isEmpty);
    });

    test('sem nenhum problema cadastrado', () {
      final r = resumo([]);
      expect(r.completionRate, 0);
      expect(r.byDifficulty, hasLength(3));
      expect(r.byDifficulty.every((d) => d.completionRate == 0), isTrue);
      expect(r.byTopic, isEmpty);
    });
  });

  group('totais', () {
    final r = resumo([
      problema(
        1,
        status: 'completed',
        nota: 100,
        tentativas: [
          tentativa([true, false], tempo: 30, data: quando(2)),
          tentativa([true, true], tempo: 40, data: quando(1)),
        ],
      ),
      problema(
        2,
        dificuldade: 'hard',
        status: 'in_progress',
        nota: 25,
        // Perdeu as vidas: respondeu 3 das 4 perguntas
        tentativas: [
          tentativa([true, false, false], total: 4, tempo: null),
        ],
      ),
      problema(3),
      problema(4),
    ]);

    test('conclusão, média, acerto, tentativas e tempo', () {
      expect(r.completedProblems, 1);
      expect(r.completionRate, 0.25);
      expect(r.averageBestScore, 62.5);
      expect(r.accuracy, closeTo(4 / 7, 1e-9));
      expect(r.totalAttempts, 3);
      expect(r.totalTimeSeconds, 70);
    });

    test('por dificuldade, sempre em ordem', () {
      expect(r.byDifficulty.map((d) => d.label), ['Fácil', 'Médio', 'Difícil']);
      final [facil, medio, dificil] = r.byDifficulty;
      expect((facil.total, facil.completed), (3, 1));
      expect(facil.completionRate, closeTo(1 / 3, 1e-9));
      expect(facil.averageScore, 100);
      expect((medio.total, medio.averageScore), (0, 0));
      expect((dificil.completed, dificil.averageScore), (0, 25));
    });

    test('linha do tempo em ordem de data', () {
      expect(r.scoreTimeline.map((p) => p.score), [50, 100, 25]);
      expect(r.scoreTimeline.first.title, 'Problema 1');
    });

    test('problemas por status, dificuldade e id', () {
      expect(r.problems.map((p) => p.problemId), [3, 4, 2, 1]);
    });

    test('última tentativa vem na ordem das perguntas', () {
      final t = tentativa([true, false, false]);
      t['question_attempts'] = (t['question_attempts'] as List).reversed
          .toList();
      final p = resumo([
        problema(1, status: 'in_progress', tentativas: [t]),
      ]).problems.single;
      expect(p.lastAttemptResults, [true, false, false]);
      expect(p.lastAttemptAt, DateTime(2026, 11, 25, 12));
    });

    test('tentativa sem progresso consolidado conta como em andamento', () {
      final p = resumo([
        problema(
          1,
          tentativas: [
            tentativa([true], total: 2),
          ],
        ),
      ]).problems.single;
      expect(p.status, ProgressStatus.inProgress);
      expect(p.bestScore, 50);
    });

    test('numeric como texto e nota nula não quebram', () {
      final t = tentativa([true])..['score_percentage'] = null;
      final p = problema(1, status: 'completed', tentativas: [t]);
      (p['problem_progression'] as List).first['best_score'] = '66.67';
      final r = resumo([p]);
      expect(r.averageBestScore, 66.67);
      expect(r.scoreTimeline.single.score, 0);
    });
  });

  group('sequência de dias', () {
    test('terminando hoje', () {
      final r = comDatas([quando(0), quando(1), quando(2), quando(2)]);
      expect(r.currentStreakDays, 3);
      expect(r.bestStreakDays, 3);
    });

    test('terminando ontem ainda vale', () {
      expect(comDatas([quando(1), quando(2)]).currentStreakDays, 2);
    });

    test('terminando anteontem quebrou, mas a melhor fica', () {
      final r = comDatas([quando(2), quando(3), quando(4)]);
      expect(r.currentStreakDays, 0);
      expect(r.bestStreakDays, 3);
    });

    test('melhor sequência pode ser antiga', () {
      final r = comDatas([quando(0), for (var d = 10; d < 15; d++) quando(d)]);
      expect(r.currentStreakDays, 1);
      expect(r.bestStreakDays, 5);
    });

    test('virada do dia: 23:59 e 00:00 são dias diferentes', () {
      final r = comDatas([quando(1, 23, 59), quando(0, 0, 0)]);
      expect(r.currentStreakDays, 2);
      final mesmoDia = comDatas([quando(0, 0, 0), quando(0, 23, 59)]);
      expect(mesmoDia.currentStreakDays, 1);
    });

    test('logo depois da meia-noite, ontem à noite ainda vale', () {
      final r = comDatas([quando(1, 23, 59)], DateTime(2026, 11, 25, 0, 0, 1));
      expect(r.currentStreakDays, 1);
    });

    test('atravessa mês e ano', () {
      final r = comDatas([
        for (final d in [DateTime(2026, 12, 31, 20), DateTime(2027, 1, 1, 8)])
          d.toUtc().toIso8601String(),
      ], DateTime(2027, 1, 1, 9));
      expect(r.currentStreakDays, 2);
    });

    test('timestamp sem fuso é lido como UTC; com fuso, respeita o fuso', () {
      final esperado = DateTime.utc(2026, 11, 25, 2, 30).toLocal();
      for (final texto in [
        '2026-11-25T02:30:00',
        '2026-11-25T02:30:00Z',
        '2026-11-25T02:30:00+00:00',
        '2026-11-24T23:30:00-03:00',
      ]) {
        expect(comDatas([texto]).scoreTimeline.single.date, esperado);
      }
    });

    test('sem completed_at usa created_at', () {
      final t = tentativa([true])
        ..['completed_at'] = null
        ..['created_at'] = quando(3);
      final r = resumo([
        problema(1, tentativas: [t]),
      ]);
      expect(r.scoreTimeline.single.date, DateTime(2026, 11, 22, 12));
    });
  });

  test('níveis: abaixo de 70, a partir de 70 e 100', () {
    expect(nivelDa(0), ProgressLevel.practice);
    expect(nivelDa(69.99), ProgressLevel.practice);
    expect(nivelDa(70), ProgressLevel.good);
    expect(nivelDa(99.99), ProgressLevel.good);
    expect(nivelDa(100), ProgressLevel.mastered);
    expect(ProgressLevel.mastered.label, 'Dominado');
  });

  group('tópicos e destaques', () {
    test('só tópicos existentes, com rótulo e valor do radar', () {
      final r = resumo([
        problema(1, topico: 'greedy'),
        problema(2, topico: 'complete_search', status: 'completed', nota: 80),
        problema(3, topico: 'complete_search'),
        problema(4, topico: 'novo_topico'),
      ]);
      expect(r.byTopic.map((t) => t.label), [
        'Busca completa',
        'Guloso',
        'novo_topico',
      ]);
      final busca = r.byTopic.first;
      expect((busca.total, busca.attempted, busca.completed), (2, 1, 1));
      expect(busca.averageScore, 80);
      expect(busca.normalized, closeTo(0.8, 1e-9));
    });

    test('mais forte e mais fraco ignoram tópicos não tentados', () {
      final h = resumo([
        problema(1, topico: 'greedy', status: 'completed', nota: 90),
        problema(2, topico: 'ad_hoc', status: 'in_progress', nota: 40),
        problema(3, topico: 'sorting'),
      ]).highlights;
      expect(h.strongestTopic!.key, 'greedy');
      expect(h.weakestTopic!.key, 'ad_hoc');
    });

    test('nota 0 ainda conta como tópico tentado', () {
      final h = resumo([
        problema(1, topico: 'greedy', status: 'completed', nota: 90),
        problema(2, topico: 'ad_hoc', status: 'in_progress', nota: 0),
      ]).highlights;
      expect(h.weakestTopic!.key, 'ad_hoc');
    });

    test('sugere o não iniciado mais fácil do tópico mais fraco', () {
      final h = resumo([
        problema(1, topico: 'greedy', status: 'completed', nota: 90),
        problema(2, topico: 'greedy'),
        problema(3, topico: 'ad_hoc', status: 'in_progress', nota: 40),
        problema(4, topico: 'ad_hoc', dificuldade: 'hard'),
        problema(5, topico: 'ad_hoc', dificuldade: 'medium'),
      ]).highlights;
      expect(h.suggestedNextProblem!.problemId, 5);
    });

    test('sem não iniciado nesse tópico, sugere a menor nota', () {
      final h = resumo([
        problema(1, topico: 'greedy', status: 'completed', nota: 90),
        problema(2, topico: 'greedy'),
        problema(3, topico: 'ad_hoc', status: 'in_progress', nota: 60),
        problema(4, topico: 'ad_hoc', status: 'in_progress', nota: 40),
      ]).highlights;
      expect(h.suggestedNextProblem!.problemId, 4);
    });
  });

  group('detalhe do problema', () {
    Map<String, dynamic> linha(List<Map<String, dynamic>> tentativas) => {
      'questions': [
        for (final ordem in [3, 1, 2])
          {'id': ordem, 'question_order': ordem, 'statement': 'P$ordem'},
      ],
      'problem_attempts': tentativas,
    };

    test('histórico, acerto por pergunta e a mais errada', () {
      final d = ProgressCalculator.detalhe(
        linha([
          tentativa([true, true, false], data: quando(0), numero: 2),
          tentativa([true, false, false], data: quando(1), numero: 1),
          tentativa([true, true], data: quando(2), total: 3, numero: 0),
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

    test('sem tentativas ou sem erros não há mais errada', () {
      final vazio = ProgressCalculator.detalhe(linha([]));
      expect(vazio.perQuestion, hasLength(3));
      expect(vazio.perQuestion.every((q) => q.accuracy == 0), isTrue);
      expect(vazio.mostMissedQuestion, isNull);

      final perfeito = ProgressCalculator.detalhe(
        linha([
          tentativa([true, true, true]),
        ]),
      );
      expect(perfeito.mostMissedQuestion, isNull);
    });
  });

  group('perfil', () {
    test('usa a tabela users quando disponível', () {
      final p = ProgressCalculator.perfil(
        problemas: [],
        agora: agora,
        linhaUsuario: {
          'name': 'ana  maria de souza',
          'username': 'ana',
          'created_at': quando(10),
        },
        email: 'outro@exemplo.com',
      );
      expect(p.displayName, 'ana  maria de souza');
      expect(p.username, 'ana');
      expect(p.initials, 'AS');
      expect(p.memberSince, DateTime(2026, 11, 15, 12));
    });

    test('sem a tabela, usa metadados e depois o e-mail', () {
      final comMeta = ProgressCalculator.perfil(
        problemas: [],
        agora: agora,
        metadados: {'full_name': 'Érica', 'username': ' '},
        email: 'erica.l@exemplo.com',
        contaCriadaEm: '2026-11-01T12:00:00.000Z',
      );
      expect(comMeta.displayName, 'Érica');
      expect(comMeta.username, 'erica.l');
      expect(comMeta.initials, 'É');
      expect(comMeta.memberSince, DateTime.utc(2026, 11, 1, 12).toLocal());

      final soEmail = ProgressCalculator.perfil(
        problemas: [],
        agora: agora,
        email: 'erica.l@exemplo.com',
      );
      expect(soEmail.displayName, 'erica.l');
    });

    test('sessão anônima', () {
      final p = ProgressCalculator.perfil(problemas: [], agora: agora);
      expect(p.displayName, 'Visitante');
      expect((p.username, p.email, p.initials), ('', '', 'V'));
      expect(p.memberSince, isNull);
    });
  });
}
