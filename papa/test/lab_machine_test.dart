import 'package:flutter_test/flutter_test.dart';
import 'package:papa/models/lab_challenge.dart';
import 'package:papa/models/lab_challenge_fireworks.dart';
import 'package:papa/models/lab_challenge_lifeguards.dart';
import 'package:papa/models/lab_challenge_words.dart';
import 'package:papa/models/lab_challenges.dart';
import 'package:papa/models/lab_machine.dart';
import 'package:papa/models/lab_program.dart';
import 'package:papa/services/lab_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _v = VarExpr.new;
const _n = NumExpr.new;

LabStmt _set(String id, String v, LabExpr e) =>
    AssignStmt(id, LabAssign.set, v, e);
LabStmt _add(String id, String v, LabExpr e) =>
    AssignStmt(id, LabAssign.add, v, e);

/// Roda [programa] em [mundo] até o fim e devolve a máquina.
LabMachine rodar(List<LabStmt> programa, [LabWorld mundo = const LabWorld()]) =>
    LabMachine(mundo, programa)..run(100000);

void main() {
  const mundo = LabWorld(
    vectors: {
      'v': [3, 1, 4, 1, 5],
      'w': ['ab', 'cde'],
    },
    variables: {'s': 0},
    markSizes: {'v': 5, 'horas': 24},
    lines: true,
  );

  group('blocos', () {
    test('para cada elemento soma os valores', () {
      final m = rodar([
        ForEachStmt('a', 'x', 'v', [_add('b', 's', _v('x'))]),
      ], mundo);
      expect(m.error, isNull);
      expect(m.vars['s'], 14);
      expect(m.visibleVars.keys.any((k) => k.startsWith('#')), isFalse);
    });

    test('para cada posição e para de/até (inclusive)', () {
      final m = rodar([
        ForIndexStmt('a', 'i', 'v', [_add('b', 's', _v('i'))]),
        ForRangeStmt('c', 'k', _n(2), _n(4), [_add('d', 't', _v('k'))]),
      ], mundo);
      expect(m.vars['s'], 0 + 1 + 2 + 3 + 4);
      expect(m.vars['t'], 2 + 3 + 4);
    });

    test('repetir enquanto, se e senão', () {
      final m = rodar([
        _set('a', 'i', _n(0)),
        WhileStmt('b', CmpExpr('<', _v('i'), _n(6)), [
          IfStmt(
            'c',
            CmpExpr('>', ItemExpr('v', BinExpr('−', _v('i'), _n(1))), _n(2)),
            [_add('d', 'grandes', _n(1))],
            [_add('e', 'pequenos', _n(1))],
          ),
          _add('f', 'i', _n(1)),
        ]),
      ], mundo);
      // i = 0 lê v[−1]: erro na comparação do "se"
      expect(m.error?.message, contains('fora de v'));
      expect(m.error?.blockId, 'c');
    });

    test('se/senão aninhado num laço', () {
      final m = rodar([
        ForEachStmt('a', 'x', 'v', [
          IfStmt(
            'b',
            CmpExpr('>', _v('x'), _n(2)),
            [_add('c', 'grandes', _n(1))],
            [_add('d', 'pequenos', _n(1))],
          ),
        ]),
      ], mundo);
      expect((m.vars['grandes'], m.vars['pequenos']), (3, 2));
    });

    test('guardar maior e menor; somar em vetor', () {
      final m = rodar([
        _set('a', 'menor', _n(99)),
        ForEachStmt('b', 'x', 'v', [
          AssignStmt('c', LabAssign.max, 'maior', _v('x')),
          AssignStmt('d', LabAssign.min, 'menor', _v('x')),
        ]),
        VecAddStmt('e', 'v', _n(0), _n(10)),
      ], mundo);
      expect((m.vars['maior'], m.vars['menor']), (5, 1));
      expect(m.vectors['v']!.first, 13);
      // As estruturas do mundo não mudam
      expect(mundo.vectors['v']!.first, 3);
    });

    test('marcar, desmarcar, contar e perguntar se está marcado', () {
      final m = rodar([
        MarkStmt('a', 'horas', _n(8)),
        MarkStmt('b', 'horas', _n(9)),
        MarkStmt('c', 'horas', _n(8)),
        _set('d', 'conta', const MarkedCountExpr('horas')),
        IfStmt('e', IsMarkedExpr('horas', _n(9)), [_set('f', 'tem9', _n(1))]),
        ClearMarksStmt('g', 'horas'),
        _set('h', 'depois', const MarkedCountExpr('horas')),
      ], mundo);
      expect((m.vars['conta'], m.vars['tem9'], m.vars['depois']), (2, 1, 0));
    });

    test('linhas, tamanho de palavra, distância e ponteiro', () {
      final m = rodar([
        NewLineStmt('a'),
        ForEachStmt('b', 'p', 'w', [
          AppendWordStmt('c', _v('p')),
          _add('d', 'letras', TextLenExpr(_v('p'))),
        ]),
        NewLineStmt('e'),
        _set('f', 'qtd', const LinesCountExpr()),
        _set('g', 'd', DistExpr(_n(3), _n(10))),
        PointerStmt('h', 'j', 'v', _n(4)),
      ], mundo);
      expect(m.lines, [
        ['ab', 'cde'],
        [],
      ]);
      expect((m.vars['letras'], m.vars['qtd'], m.vars['d']), (5, 2, 7));
      expect(m.pointers['j'], ('v', 4));
    });

    test('"e" não olha o segundo lado se o primeiro já é falso', () {
      final m = rodar([
        IfStmt(
          'a',
          LogicExpr(
            'e',
            CmpExpr('<', _n(9), const VecLenExpr('v')),
            CmpExpr('=', ItemExpr('v', _n(9)), _n(0)),
          ),
          [_set('b', 'x', _n(1))],
        ),
      ], mundo);
      expect(m.error, isNull);
    });

    test('passo a passo: cada instrução conta e destaca o bloco', () {
      final m = LabMachine(mundo, [
        _set('a', 'x', _n(1)),
        _add('b', 'x', _n(2)),
      ]);
      expect(m.currentBlock, 'a');
      m.step();
      expect((m.ops, m.currentBlock, m.vars['x']), (1, 'b', 1));
      m.step();
      expect((m.ops, m.finished, m.vars['x']), (2, true, 3));
    });

    test('ponteiro acompanha o laço de posições', () {
      final m = LabMachine(mundo, [ForIndexStmt('a', 'i', 'v', [])]);
      for (var k = 0; k < 4; k++) {
        m.step();
      }
      expect(m.pointers['i']?.$1, 'v');
    });

    test('programa vai e volta do JSON igual', () {
      for (final d in labChallenges.values) {
        final p = d.optimalProgram();
        expect(LabStmt.listToJson(copiarPrograma(p)), LabStmt.listToJson(p));
      }
    });

    test('remover bloco de dentro de um controle', () {
      final p = [
        ForEachStmt('a', 'x', 'v', [_set('b', 'x', _n(0))]),
      ];
      expect(removerBloco(p, 'b'), isTrue);
      expect(p.first.body, isEmpty);
      expect(removerBloco(p, 'z'), isFalse);
    });
  });

  group('proteções', () {
    test('bloco incompleto aponta o bloco', () {
      final m = rodar([AssignStmt('a', LabAssign.set, 'x', null)], mundo);
      expect(m.error?.message, contains('Complete'));
      expect(m.error?.blockId, 'a');
    });

    test('posição fora do vetor e vetor vazio', () {
      expect(
        rodar([_set('a', 'x', ItemExpr('v', _n(5)))], mundo).error?.message,
        contains('fora de v'),
      );
      final vazio = rodar([
        _set('a', 'x', ItemExpr('v', _n(0))),
      ], const LabWorld(vectors: {'v': []}));
      expect(vazio.error?.message, contains('vazio'));
    });

    test('tipos errados explicam o problema', () {
      expect(
        rodar([_set('a', 'x', TextLenExpr(_n(3)))], mundo).error?.message,
        contains('palavras'),
      );
      expect(
        rodar([IfStmt('a', _n(1), [])], mundo).error?.message,
        contains('condição'),
      );
      expect(
        rodar([
          AppendWordStmt('a', ItemExpr('w', _n(0))),
        ], mundo).error?.message,
        contains('começar nova linha'),
      );
    });

    test('laço sem fim para no limite de operações', () {
      final m = LabMachine(mundo, [
        WhileStmt('a', CmpExpr('<', _n(1), _n(2)), []),
      ]);
      expect(m.run(500), isFalse);
      expect(m.ops, 500);
      expect(m.error, isNull);
      expect(m.currentBlock, 'a');
    });
  });

  group('Big O', () {
    /// Operações de [profundidade] laços aninhados sobre um vetor de n.
    LabComplexityPoint medirLaco(int profundidade, int n) {
      LabStmt laco(int nivel) => ForIndexStmt(
        'l$nivel',
        'i$nivel',
        'v',
        nivel < profundidade ? [laco(nivel + 1)] : [_add('c', 's', _n(1))],
      );
      final m = LabMachine(
        LabWorld(vectors: {'v': List<Object>.filled(n, 0)}),
        [laco(1)],
      )..run(100000000);
      return LabComplexityPoint(n, m.ops);
    }

    List<LabComplexityPoint> medirLacos(int profundidade) => [
      for (var n = 10; n <= 100; n += 10) medirLaco(profundidade, n),
    ];

    test('estima O(n), O(n²) e O(n³) em laços conhecidos', () {
      expect(estimarExpoente(medirLacos(1)), 1);
      expect(estimarExpoente(medirLacos(2)), 2);
      expect(estimarExpoente(medirLacos(3)), 3);
      expect(bigO(1), 'O(n)');
      expect(bigO(2), 'O(n²)');
      expect(bigO(3), 'O(n³)');
      expect(explicarBigO(2), contains('4 vezes'));
    });

    test('milhares com ponto', () {
      expect(
        [milhares(7), milhares(1000), milhares(3000000)],
        ['7', '1.000', '3.000.000'],
      );
    });

    test('custo fixo é O(1)', () {
      expect(
        estimarExpoente([
          for (var n = 10; n <= 100; n += 10) LabComplexityPoint(n, 50),
        ]),
        0,
      );
    });
  });

  group('juiz', () {
    for (final d in labChallenges.values) {
      test('${d.problemId}: solução ótima aceita e igual à ótima', () {
        final v = julgar(d, d.optimalProgram());
        expect(v.kind, LabVerdictKind.accepted, reason: v.message ?? v.input);
        expect(v.exponent, d.optimalExponent);
        expect(v.optimal, isTrue);
        expect(v.points.map((p) => p.n), d.scalingSizes);
        // Também passa na resposta certa de cada caso, sem o juiz
        final m = LabMachine(d.world(d.example), d.optimalProgram())
          ..run(d.budget);
        expect(
          d.describeOutput(d.output(m)),
          d.describeOutput(d.expected(d.example)),
        );
      });
    }

    test('17: dispensar cada um é aceito, mas dá para fazer melhor', () {
      final v = julgar(
        const LifeguardsChallenge(),
        LifeguardsChallenge.programaDispensandoCadaUm(),
      );
      expect(v.kind, LabVerdictKind.accepted);
      expect(v.exponent, 2);
      expect(v.optimal, isFalse);
    });

    test('resposta errada mostra o menor caso que falhou', () {
      // Sempre 9: acerta o exemplo, erra o caso com um salva-vidas só
      final v = julgar(const LifeguardsChallenge(), [
        _set('a', 'melhor', _n(9)),
      ]);
      expect(v.kind, LabVerdictKind.wrongAnswer);
      expect(v.n, 1);
      expect((v.expected, v.obtained), ('0 horas', '9 horas'));
      expect(v.input, contains('9h–10h'));
    });

    test('tempo limite excedido com o tamanho do caso', () {
      final v = julgar(const FireworksChallenge(), [
        WhileStmt('a', CmpExpr('<', _n(1), _n(2)), []),
      ]);
      expect(v.kind, LabVerdictKind.timeLimit);
      expect(v.n, 1);
      expect(v.blockId, 'a');
    });

    test('erro de execução com o bloco e a explicação', () {
      final v = julgar(const FireworksChallenge(), [
        MarkStmt('a', 'pos', const VecLenExpr('pos')),
      ]);
      expect(v.kind, LabVerdictKind.runtimeError);
      expect(v.blockId, 'a');
      expect(v.message, contains('fora de pos'));
    });

    test('15: esquecer de começar a primeira linha é erro de execução', () {
      final programa = const WordsChallenge().optimalProgram()..removeAt(0);
      final v = julgar(const WordsChallenge(), programa);
      expect(v.kind, LabVerdictKind.runtimeError);
      expect(v.message, contains('começar nova linha'));
    });
  });

  group('salvar', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('programa do aluno vai e volta', () async {
      const s = LabStorage();
      expect(await s.loadProgram(15), isNull);
      final p = const WordsChallenge().optimalProgram();
      await s.saveProgram(15, p);
      final lido = await s.loadProgram(15);
      expect(LabStmt.listToJson(lido!), LabStmt.listToJson(p));
    });

    test('veredito: aceito fica e guarda a menor complexidade', () async {
      const s = LabStorage();
      var e = const LabChallengeStats();
      e = e.withVerdict(const LabVerdict(LabVerdictKind.wrongAnswer));
      expect(
        (e.attempts, e.bestVerdict, e.solved),
        (1, LabVerdictKind.wrongAnswer, false),
      );
      e = e.withVerdict(const LabVerdict(LabVerdictKind.accepted, exponent: 2));
      e = e.withVerdict(const LabVerdict(LabVerdictKind.timeLimit));
      e = e.withVerdict(const LabVerdict(LabVerdictKind.accepted, exponent: 1));
      expect(
        (e.attempts, e.bestVerdict, e.exponent),
        (4, LabVerdictKind.accepted, 1),
      );
      await s.saveChallenge(17, e);
      final lido = await s.loadChallenge(17);
      expect(
        (lido.bestVerdict, lido.exponent, lido.solved),
        (LabVerdictKind.accepted, 1, true),
      );
    });
  });
}
