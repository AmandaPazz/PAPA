import 'package:flutter_test/flutter_test.dart';
import 'package:papa/components/trail_problems_view.dart';
import 'package:papa/mocks/progress_mock.dart';
import 'package:papa/models/problem_progress.dart';
import 'package:papa/models/trail.dart';
import 'package:papa/services/trail_celebrations.dart';

/// Problema com status e, se tentado, a data da última tentativa (dia de nov).
ProblemProgress p(
  int id, [
  ProgressStatus s = ProgressStatus.notStarted,
  int? dia,
]) => ProblemProgress(
  problemId: id,
  title: 'P$id',
  description: '',
  difficulty: 'easy',
  difficultyLabel: 'Fácil',
  topic: 'greedy',
  topicLabel: 'Guloso',
  status: s,
  bestScore: dia == null ? null : 50,
  attempts: dia == null ? 0 : 1,
  lastAttemptAt: dia == null ? null : DateTime(2026, 11, dia),
  lastAttemptResults: const [],
  level: ProgressLevel.none,
);

const c = ProgressStatus.completed;
const andamento = ProgressStatus.inProgress;

List<TrailNodeState> estados(TrailProgress t) =>
    t.nodes.map((n) => n.state).toList();

void main() {
  final todos = [for (var id = 1; id <= 18; id++) p(id)];

  test('as trilhas usam os ids pedidos, sem repetir problema', () {
    expect(trilhas.map((t) => t.name), [
      'Primeiros Passos',
      'Passo a passo',
      'Testar todas as possibilidades',
      'Pensar diferente',
    ]);
    expect(trilhas.first.problemIds, [2, 13, 4, 12, 1, 9]);
    final ids = trilhas.expand((t) => t.problemIds).toList();
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.toSet(), {for (var i = 1; i <= 18; i++) i});
    expect(trilhas.where((t) => t.sequential), [trilhas.first]);
  });

  test('aluno novo: só o primeiro problema abre, o resto fica fechado', () {
    final r = calcularTrilhas(todos);
    expect(estados(r.first), [
      TrailNodeState.current,
      ...List.filled(5, TrailNodeState.locked),
    ]);
    expect(r.first.next!.problemId, 2);
    for (final t in r.skip(1)) {
      expect(t.locked, isTrue);
      expect(t.next, isNull);
      expect(estados(t).toSet(), {TrailNodeState.locked});
    }
  });

  test('Primeiros Passos abre em ordem; feito fora de ordem conta', () {
    final lista = [...todos];
    lista[2 - 1] = p(2, c, 20);
    lista[12 - 1] = p(12, c, 21); // feito pela lista de problemas
    lista[13 - 1] = p(13, andamento, 22);
    final r = calcularTrilhas(lista).first;
    expect(estados(r), [
      TrailNodeState.completed,
      TrailNodeState.current,
      TrailNodeState.locked,
      TrailNodeState.completed,
      TrailNodeState.locked,
      TrailNodeState.locked,
    ]);
    expect((r.completed, r.fraction), (2, 2 / 6));
    expect(r.lastActivity, DateTime(2026, 11, 22));
  });

  test('ao terminar Primeiros Passos, as outras abrem por inteiro', () {
    final lista = [...todos];
    for (final id in trilhas.first.problemIds) {
      lista[id - 1] = p(id, c, 10);
    }
    lista[15 - 1] = p(15, c, 12);
    final r = calcularTrilhas(lista);
    expect(r.first.finished, isTrue);
    expect(r.first.next, isNull);
    final passo = r[1];
    expect(passo.locked, isFalse);
    // A ordem só sugere: o primeiro não feito é o "próximo", o resto já abre
    expect(estados(passo), [
      TrailNodeState.current,
      TrailNodeState.completed,
      TrailNodeState.open,
      TrailNodeState.open,
      TrailNodeState.open,
    ]);
    expect(passo.next!.problemId, 3);
  });

  test(
    'continuar: trilha aberta e não terminada com a tentativa mais recente',
    () {
      final lista = [...todos];
      for (final id in trilhas.first.problemIds) {
        lista[id - 1] = p(id, c, 25); // a mais recente, mas já terminou
      }
      expect(trilhaParaContinuar(calcularTrilhas(lista)), isNull);

      lista[3 - 1] = p(3, andamento, 15);
      lista[14 - 1] = p(14, c, 18);
      expect(
        trilhaParaContinuar(calcularTrilhas(lista))!.trail.id,
        'pensar_diferente',
      );
    },
  );

  test('trilha fechada não é sugerida para continuar', () {
    final lista = [...todos];
    lista[3 - 1] = p(3, andamento, 15);
    lista[2 - 1] = p(2, andamento, 10);
    expect(
      trilhaParaContinuar(calcularTrilhas(lista))!.trail.id,
      'primeiros_passos',
    );
  });

  test('problema que não existe no banco fica fora da trilha', () {
    final r = calcularTrilhas(todos.where((x) => x.problemId != 13).toList());
    expect(r.first.nodes.map((n) => n.problem.problemId), [2, 4, 12, 1, 9]);
  });

  test('busca ignora acentos e maiúsculas e combina com os filtros', () {
    final linhas = [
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
    List<Object?> ids(List<Map<String, dynamic>> l) =>
        l.map((x) => x['id']).toList();
    expect(ids(filtrarProblemas(linhas, busca: ' JOKENPO ')), [1]);
    expect(ids(filtrarProblemas(linhas, busca: 'sao')), [3]);
    expect(ids(filtrarProblemas(linhas, dificuldade: 'hard')), [2, 3]);
    expect(
      ids(filtrarProblemas(linhas, dificuldade: 'hard', topico: 'greedy')),
      [2],
    );
    expect(
      ids(filtrarProblemas(linhas, busca: 'fi', topico: 'ad_hoc')),
      isEmpty,
    );
    expect(ids(filtrarProblemas(linhas)), [1, 2, 3]);
  });

  group('comemorações', () {
    List<TrailProgress> com(Set<int> ids) => calcularTrilhas([
      for (var id = 1; id <= 18; id++)
        p(id, ids.contains(id) ? c : ProgressStatus.notStarted, 20),
    ]);

    test('primeira vez só guarda; depois comemora só o que é novo', () {
      final memoria = TrailCelebrations();
      expect(memoria.onShown(com({2}).first).isEmpty, isTrue);
      expect(memoria.onShown(com({2}).first).isEmpty, isTrue);
      final festa = memoria.onShown(com({2, 13}).first);
      expect(festa.problems, {13});
      expect(festa.trailCompleted, isFalse);
      expect(memoria.onShown(com({2, 13}).first).isEmpty, isTrue);
    });

    test('trilha concluída e trilhas liberadas: uma vez cada', () {
      final memoria = TrailCelebrations();
      final todosPP = {...trilhas.first.problemIds};
      final quase = {...todosPP}..remove(9);
      memoria.onShown(com(quase).first);
      expect(memoria.unlockedTrails(com(quase)), isFalse);

      final festa = memoria.onShown(com(todosPP).first);
      expect(festa.problems, {9});
      expect(festa.trailCompleted, isTrue);
      expect(memoria.unlockedTrails(com(todosPP)), isTrue);
      expect(memoria.unlockedTrails(com(todosPP)), isFalse);
      expect(memoria.onShown(com(todosPP).first).isEmpty, isTrue);
    });

    test('quem já abre com Primeiros Passos pronta não vê o aviso', () {
      final memoria = TrailCelebrations();
      final todosPP = {...trilhas.first.problemIds};
      expect(memoria.unlockedTrails(com(todosPP)), isFalse);
      expect(memoria.unlockedTrails(com(todosPP)), isFalse);
    });
  });

  test('cenários do mock: cada estado das trilhas', () {
    List<TrailProgress> de(CenarioMock cenario) =>
        calcularTrilhas(ProgressMock.resumo(cenario: cenario).problems);

    final padrao = de(CenarioMock.padrao);
    expect((padrao.first.completed, padrao.first.next!.problemId), (5, 12));

    final novo = de(CenarioMock.alunoNovo);
    expect(novo.every((t) => t.completed == 0), isTrue);
    expect(novo.first.next!.problemId, 2);
    expect(novo.skip(1).every((t) => t.locked), isTrue);

    final meio = de(CenarioMock.meioPrimeirosPassos);
    expect((meio.first.completed, meio.first.next!.problemId), (3, 12));
    expect(meio.skip(1).every((t) => t.locked), isTrue);

    final entrada = de(CenarioMock.primeirosPassosConcluida);
    expect(entrada.first.finished, isTrue);
    expect(entrada.skip(1).every((t) => !t.locked && t.completed == 0), isTrue);
    expect(trilhaParaContinuar(entrada), isNull);

    expect(de(CenarioMock.tudoConcluido).every((t) => t.finished), isTrue);
  });

  group('trilha em foco', () {
    /// Problemas com os [ids] concluídos, cada um no dia indicado.
    List<ProblemProgress> com(Map<int, int> concluidosNoDia) => [
      for (var id = 1; id <= 18; id++)
        concluidosNoDia.containsKey(id) ? p(id, c, concluidosNoDia[id]) : p(id),
    ];
    Map<int, int> noDia(Iterable<int> ids, int dia) => {
      for (final i in ids) i: dia,
    };

    test('Primeiros Passos até terminar', () {
      expect(trilhaEmFoco(calcularTrilhas(todos))!.trail, trilhas.first);
    });

    test('depois, a próxima na ordem da última concluída', () {
      final pp = noDia(trilhas.first.problemIds, 10);
      expect(trilhaEmFoco(calcularTrilhas(com(pp)))!.trail, trilhas[1]);
      // Concluiu Pensar diferente por último: volta para a primeira aberta
      final r = calcularTrilhas(
        com({...pp, ...noDia(trilhas[3].problemIds, 12)}),
      );
      expect(trilhaEmFoco(r)!.trail, trilhas[1]);
      // Concluiu Passo a passo por último: Testar todas as possibilidades
      final s = calcularTrilhas(
        com({...pp, ...noDia(trilhas[1].problemIds, 12)}),
      );
      expect(trilhaEmFoco(s)!.trail, trilhas[2]);
    });

    test('trilha em andamento tem prioridade', () {
      final r = calcularTrilhas(
        com({
          ...noDia(trilhas.first.problemIds, 10),
          trilhas[3].problemIds.first: 11,
        }),
      );
      expect(trilhaEmFoco(r)!.trail, trilhas[3]);
    });

    test('todas concluídas: nenhuma', () {
      expect(
        trilhaEmFoco(
          calcularTrilhas(com(noDia(List.generate(18, (i) => i + 1), 5))),
        ),
        isNull,
      );
    });
  });
}
