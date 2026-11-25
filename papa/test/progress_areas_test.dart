import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:papa/components/progress_style.dart';
import 'package:papa/models/activity.dart';
import 'package:papa/models/progress_summary.dart';
import 'package:papa/services/progress_calculator.dart';

final agora = DateTime(2026, 11, 25, 12);

/// Problema com uma tentativa de [certas] acertos em [total] perguntas.
Map<String, dynamic> problema(
  int id,
  String topico, {
  int? certas,
  int total = 4,
  int tempo = 60,
  DateTime? data,
}) => {
  'id': id,
  'title': 'Problema $id',
  'topic': topico,
  'difficulty': 'easy',
  'problem_progression': [
    if (certas != null)
      {'status': 'completed', 'best_score': certas / total * 100},
  ],
  'problem_attempts': [
    if (certas != null)
      {
        'id': id,
        'attempt_number': 1,
        'correct_count': certas,
        'total_questions': total,
        'score_percentage': certas / total * 100,
        'time_seconds': tempo,
        'completed_at': (data ?? agora).toUtc().toIso8601String(),
        'question_attempts': [
          for (var i = 0; i < total; i++)
            {'question_id': i, 'is_correct': i < certas},
        ],
      },
  ],
};

ProgressSummary resumo(List<Map<String, dynamic>> problemas) =>
    ProgressCalculator.resumo(problemas: problemas, agora: agora);

int meta(Map<String, dynamic>? metadados) => ProgressCalculator.perfil(
  problemas: [],
  agora: agora,
  metadados: metadados,
).dailyGoalMinutes;

void main() {
  group('áreas do mapa de habilidades', () {
    test('são sempre 5, na mesma ordem', () {
      expect(resumo([]).byArea.map((a) => a.label), [
        'Implementação',
        'Força bruta',
        'Técnicas',
        'Estratégia',
        'Raciocínio',
      ]);
    });

    test('cada tópico cai na área certa', () {
      const esperado = {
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
      esperado.forEach((topico, area) {
        final comProblema = resumo([problema(1, topico)]).byArea
            .where((a) => a.total > 0)
            .single;
        expect(comProblema.key, area, reason: topico);
        expect(comProblema.topics.single.key, topico);
      });
    });

    test('acerto somando as respostas de todos os tópicos da área', () {
      final area = resumo([
        problema(1, 'complete_search', certas: 4),
        problema(2, 'recursion', certas: 1, total: 2),
        problema(3, 'recursion'),
        problema(4, 'simulation', certas: 0),
      ]).byArea[1];
      expect((area.total, area.attempted), (3, 2));
      expect(area.accuracy, closeTo(5 / 6, 1e-9));
      expect(area.topics.map((t) => t.label), ['Busca completa', 'Recursão']);
      expect(area.topics.map((t) => t.accuracy), [1, 0.5]);
      expect((area.correct, area.answered), (5, 6));

      final semNotas = resumo([problema(1, 'greedy')]).byTopic.single;
      expect((semNotas.attempted, semNotas.accuracy), (0, 0));
    });

    test('nenhuma área tem o mesmo nome de um tópico', () {
      const topicos = [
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
      final rotulos = topicos.map(ProgressCalculator.rotuloTopico).toSet();
      for (final area in resumo([]).byArea) {
        expect(rotulos, isNot(contains(area.label)));
      }
    });

    test('cada área tem sua cor, legível, e tons próprios nos tópicos', () {
      double contraste(Color cor) => 1.05 / (cor.computeLuminance() + 0.05);
      final areas = resumo([]).byArea;
      final cores = areas.map((a) => ProgressStyle.area(a.key)).toSet();
      expect(cores, hasLength(5));
      expect(cores, isNot(contains(ProgressStyle.blue)));

      for (final a in areas) {
        final cor = ProgressStyle.area(a.key);
        expect(contraste(cor), greaterThanOrEqualTo(4.5), reason: a.label);
        final tons = [
          cor,
          for (var i = 0; i < 3; i++) ProgressStyle.topicShade(a.key, i),
        ];
        expect(tons.toSet(), hasLength(4), reason: a.label);
        for (final tom in tons) {
          expect(contraste(tom), greaterThanOrEqualTo(3), reason: a.label);
        }
      }
    });

    test('área sem problemas fica zerada', () {
      final tecnicas = resumo([problema(1, 'greedy', certas: 4)]).byArea[2];
      expect((tecnicas.total, tecnicas.accuracy), (0, 0));
      expect(tecnicas.topics, isEmpty);
    });

    test('destaques pela taxa de acerto, ignorando áreas não tentadas', () {
      final h = resumo([
        problema(1, 'greedy', certas: 4),
        problema(2, 'ad_hoc', certas: 1),
        problema(3, 'simulation', certas: 3),
        problema(4, 'sorting'),
      ]).highlights;
      expect(h.strongestArea!.label, 'Estratégia');
      expect(h.weakestArea!.label, 'Raciocínio');
    });

    test('com uma área só não há "a melhorar"; no empate, não se repetem', () {
      final uma = resumo([problema(1, 'greedy', certas: 2)]).highlights;
      expect(uma.strongestArea!.key, 'strategy');
      expect(uma.weakestArea, isNull);

      final empate = resumo([
        problema(1, 'greedy', certas: 4),
        problema(2, 'ad_hoc', certas: 4),
      ]).highlights;
      expect(empate.weakestArea!.key, isNot(empate.strongestArea!.key));
    });
  });

  group('calendário do mês', () {
    test('semanas de domingo a sábado, com casas vazias fora do mês', () {
      // Novembro de 2026 começa num domingo e termina numa segunda
      final nov = MonthActivity.of(DateTime(2026, 11, 25), []);
      expect(nov.month, DateTime(2026, 11));
      expect(nov.weeks, hasLength(5));
      expect(nov.weeks.every((s) => s.length == 7), isTrue);
      expect(nov.weeks.first.first!.date, DateTime(2026, 11, 1));
      expect(nov.weeks.last[1]!.date, DateTime(2026, 11, 30));
      expect(nov.weeks.last.sublist(2), everyElement(isNull));
    });

    test('4, 5 e 6 semanas, ano bissexto e todos os dias uma vez', () {
      for (final (mes, semanas, dias) in [
        (DateTime(2026, 2), 4, 28),
        (DateTime(2028, 2), 5, 29),
        (DateTime(2026, 8), 6, 31),
        (DateTime(2026, 12), 5, 31),
      ]) {
        final m = MonthActivity.of(mes, []);
        expect(m.weeks, hasLength(semanas), reason: '$mes');
        final todos = m.weeks.expand((s) => s).nonNulls.toList();
        expect(todos.map((d) => d.date.day), List.generate(dias, (i) => i + 1));
        for (final s in m.weeks) {
          for (final (coluna, dia) in s.indexed) {
            if (dia != null) expect(dia.date.weekday % 7, coluna);
          }
        }
      }
    });

    test('nível pelo tempo de estudo do dia: 5, 10 e 15 min', () {
      // (segundos de cada tentativa do dia, nível esperado)
      final casos = <(List<int>, int)>[
        ([], 0),
        ([0], 1), // tentativa sem tempo registrado ainda é atividade
        ([299], 1),
        ([150, 150], 2),
        ([599], 2),
        ([600], 3),
        ([899], 3),
        ([300, 600], 4),
        ([7200], 4),
      ];
      final m = MonthActivity.of(DateTime(2026, 11), [
        for (final (i, (tempos, _)) in casos.indexed)
          for (final s in tempos)
            (date: DateTime(2026, 11, i + 1, 10), seconds: s),
      ]);
      final dias = m.weeks.expand((s) => s).nonNulls.toList();
      for (final (i, (tempos, nivel)) in casos.indexed) {
        expect(dias[i].level, nivel, reason: '$tempos');
        expect(dias[i].attempts, tempos.length);
        expect(dias[i].seconds, tempos.fold(0, (a, b) => a + b));
      }
    });

    test('resumo conta só o mês pedido e respeita a virada', () {
      final r = resumo([
        problema(1, 'greedy', certas: 1, data: DateTime(2026, 10, 31, 23, 59)),
        problema(2, 'greedy', certas: 1, data: DateTime(2026, 11, 1)),
        problema(3, 'greedy', certas: 1, data: DateTime(2026, 11, 1, 8)),
        problema(4, 'greedy', certas: 1, data: DateTime(2025, 11, 1)),
      ]);
      final nov = r.activityOf(DateTime(2026, 11, 20));
      expect((nov.studiedDays, nov.attempts), (1, 2));
      expect(nov.weeks.first.first!.seconds, 120);
      final out = r.activityOf(DateTime(2026, 10));
      expect((out.studiedDays, out.attempts), (1, 1));
      expect(r.activityOf(DateTime(2026, 9)).attempts, 0);
    });
  });

  test('tempo de hoje soma só as tentativas do dia local', () {
    final r = resumo([
      problema(1, 'greedy', certas: 1, tempo: 10, data: DateTime(2026, 11, 25)),
      problema(
        2,
        'greedy',
        certas: 1,
        tempo: 20,
        data: DateTime(2026, 11, 25, 23, 59),
      ),
      problema(
        3,
        'greedy',
        certas: 1,
        tempo: 40,
        data: DateTime(2026, 11, 24, 23, 59),
      ),
    ]);
    expect(r.todayTimeSeconds, 30);
    expect(r.totalTimeSeconds, 70);
  });

  test('meta diária vem dos metadados; inválida ou ausente vira 15', () {
    expect(meta(null), 15);
    expect(meta({}), 15);
    expect(meta({'daily_goal_minutes': 30}), 30);
    expect(meta({'daily_goal_minutes': '10'}), 10);
    expect(meta({'daily_goal_minutes': 0}), 15);
    expect(meta({'daily_goal_minutes': 'abc'}), 15);
  });

  test('evolução e problemas respondidos do mais recente ao mais antigo', () {
    final r = resumo([
      problema(1, 'greedy', certas: 2, data: DateTime(2026, 11, 20)),
      problema(2, 'greedy', certas: 3, data: DateTime(2026, 11, 22)),
      problema(3, 'greedy'),
    ]);
    expect(r.scoreEvolution, 25);
    expect((r.correctAnswers, r.answeredQuestions), (5, 8));
    final ultimo = r.scoreTimeline.last;
    expect((ultimo.correctCount, ultimo.totalQuestions), (3, 4));
    expect(r.answeredProblems.map((p) => p.problemId), [2, 1]);
  });

  test('evolução fecha com as notas arredondadas da tela', () {
    final r = resumo([
      problema(1, 'greedy', certas: 1, total: 3, data: DateTime(2026, 11, 20)),
      problema(2, 'greedy', certas: 2, total: 3, data: DateTime(2026, 11, 22)),
    ]);
    // 6,7 - 3,3 = 3,4, e não 3,3 (66,67 - 33,33)
    expect(formatarNota(r.scoreTimeline.first.score), '3,3');
    expect(formatarNota(r.scoreTimeline.last.score), '6,7');
    expect(formatarEvolucao(r.scoreEvolution!), '+3,4');
  });

  test('rótulo da semana cobre só os dias do mês', () {
    List<String> semanas(DateTime mes) =>
        MonthActivity.of(mes, []).weeks.map(formatarSemana).toList();
    expect(semanas(DateTime(2026, 11)), [
      '1–7',
      '8–14',
      '15–21',
      '22–28',
      '29–30',
    ]);
    expect(semanas(DateTime(2026, 8)).first, '1'); // começa num sábado
    expect(semanas(DateTime(2026, 8)).last, '30–31');
  });

  test('formatos para a tela', () {
    expect(formatarNota(84), '8,4');
    expect(formatarNota(100), '10,0');
    expect(formatarEvolucao(18), '+1,8');
    expect(formatarEvolucao(-25), '-2,5');
    expect(formatarEvolucao(0), '0,0');
    expect(formatarEvolucao(-0.1), '0,0');
    expect(formatarPorcentagem(7 / 18), '39%');
    expect(formatarTempo(0), '0m');
    expect(formatarTempo(45), '45s');
    expect(formatarTempo(20 * 60), '20m');
    expect(formatarTempo(4 * 3600 + 20 * 60 + 59), '4h 20m');
    expect(formatarQuantidade(1, 'dia', 'dias'), '1 dia');
    expect(formatarQuantidade(0, 'dia', 'dias'), '0 dias');
    expect(formatarDiaMes(DateTime(2026, 11, 12)), '12 nov');
    expect(formatarMes(DateTime(2026, 11)), 'Novembro 2026');
  });
}
