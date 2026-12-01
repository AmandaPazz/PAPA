import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:papa/components/lab_complexity_chart.dart';
import 'package:papa/components/lab_dev_presets.dart';
import 'package:papa/components/lab_vector_block.dart';
import 'package:papa/controllers/lab_program_controller.dart';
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
      expect(m.pointers['seta j'], ('v', 4));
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

    test('eixo y redondo, com folga para a curva mais alta', () {
      expect(escalaDoGrafico(731), (750, 250));
      expect(escalaDoGrafico(292954), (300000, 100000));
      expect(escalaDoGrafico(1000), (1000, 250));
      expect(escalaDoGrafico(0), (3, 1));
      expect(escalaDoGrafico(22417), (25000, 5000));
      expect(escalaDoGrafico(1693621), (2000000, 500000));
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

  group('gráficos', () {
    List<int> diferencas(List<LabComplexityPoint> p) => [
      for (var i = 1; i < p.length; i++) p[i].operations - p[i - 1].operations,
    ];

    test('entradas fixas: o mesmo resultado sempre, uma por tamanho', () {
      for (final d in labChallenges.values) {
        final a = medir(d, d.optimalProgram())!;
        final b = medir(d, d.optimalProgram())!;
        expect(
          a.map((p) => (p.n, p.operations)),
          b.map((p) => (p.n, p.operations)),
        );
        expect(a.map((p) => p.n), d.scalingSizes);
        expect(entradasDoGrafico(d).keys.map(d.sizeOf), d.scalingSizes);
      }
    });

    test('O(n) ótimo do 15 e do 17 é uma reta (passos iguais)', () {
      for (final d in [const WordsChallenge(), const LifeguardsChallenge()]) {
        expect(diferencas(medir(d, d.optimalProgram())!).toSet(), hasLength(1));
      }
    });

    test('O(n²) dispensando cada um no 17 é uma parábola limpa', () {
      final p = medir(
        const LifeguardsChallenge(),
        LifeguardsChallenge.programaDispensandoCadaUm(),
      )!;
      // Segundas diferenças iguais: parábola
      expect(
        diferencas([
          for (final (i, d) in diferencas(p).indexed) LabComplexityPoint(i, d),
        ]).toSet(),
        hasLength(1),
      );
    });

    test('a análise usa exatamente os pontos da solução ótima', () {
      final v = julgar(
        const LifeguardsChallenge(),
        LifeguardsChallenge.programaDispensandoCadaUm(),
      );
      final otima = medir(
        const LifeguardsChallenge(),
        const LifeguardsChallenge().optimalProgram(),
      )!;
      expect(
        v.optimalPoints.map((p) => (p.n, p.operations)),
        otima.map((p) => (p.n, p.operations)),
      );
      expect(v.points.map((p) => p.n), otima.map((p) => p.n));
    });
  });

  group('variáveis criadas pelo aluno', () {
    test('nome validado; renomear troca nos blocos; apagar só sem uso', () {
      final c = LabProgramController(const LifeguardsChallenge());
      expect(c.invalidName(''), isNotNull);
      expect(c.invalidName('1x'), isNotNull);
      expect(c.invalidName('dois nomes'), isNotNull);
      for (final ocupado in ['total', 'i', 'j', 'inicio', 'hora']) {
        expect(c.invalidName(ocupado), isNotNull, reason: ocupado);
      }
      expect(c.invalidName('contador'), isNull);

      c.addVariable('contador');
      expect(c.variables, contains('contador'));
      expect(c.invalidName('contador'), isNotNull);
      expect(c.invalidName('contador', renaming: 'contador'), isNull);

      c.program.add(
        AssignStmt('a', LabAssign.add, 'contador', const VarExpr('contador')),
      );
      expect(c.inUse('contador'), isTrue);
      c.renameVariable('contador', 'soma');
      final a = c.program.single as AssignStmt;
      expect(a.varName, 'soma');
      expect((a.expr! as VarExpr).name, 'soma');
      expect(c.created, ['soma']);

      c.removeVariable('soma'); // em uso: fica
      expect(c.created, ['soma']);
      c.replaceAll([]);
      c.removeVariable('soma');
      expect(c.created, isEmpty);
      c.dispose();
    });
  });

  group('variáveis de laço', () {
    test('nomes padrão de cada bloco seguem a paleta do desafio', () {
      final c = LabProgramController(const WordsChallenge());
      for (final t in [
        LabBlockType.assignSet,
        LabBlockType.assignAdd,
        LabBlockType.assignMax,
        LabBlockType.assignMin,
      ]) {
        expect((c.create(t) as AssignStmt).varName, 'letras');
      }
      // Aninhados: i, depois j, depois k; elemento: palavra, palavra2
      final a = c.create(LabBlockType.forIndex);
      c.add(c.program, a);
      final b = c.create(LabBlockType.forRange);
      c.add(a.bodies.first, b);
      final e = c.create(LabBlockType.forEach);
      c.add(b.bodies.first, e);
      final k = c.create(LabBlockType.forIndex);
      c.add(e.bodies.first, k);
      final e2 = c.create(LabBlockType.forEach);
      c.add(k.bodies.first, e2);
      final irmao = c.create(LabBlockType.forIndex);
      c.add(c.program, irmao);
      String nome(LabStmt s) => switch (s) {
        ForIndexStmt(:final varName) ||
        ForRangeStmt(:final varName) ||
        ForEachStmt(:final varName) => varName,
        _ => '',
      };
      expect([a, b, e, k, e2, irmao].map(nome), [
        'i',
        'j',
        'palavra',
        'k',
        'palavra2',
        'i',
      ]);
      // Seta: o primeiro nome livre da paleta, nunca uma variável ou laço
      expect((c.create(LabBlockType.pointer) as PointerStmt).pointer, 'começo');
      c.dispose();

      final f = LabProgramController(const FireworksChallenge());
      expect(
        (f.create(LabBlockType.assignAdd) as AssignStmt).varName,
        'melhor',
      );
      expect((f.create(LabBlockType.forEach) as ForEachStmt).varName, 'fogo');
      expect((f.create(LabBlockType.pointer) as PointerStmt).pointer, 'marca');
      f.dispose();
      final g = LabProgramController(const LifeguardsChallenge());
      expect((g.create(LabBlockType.assignSet) as AssignStmt).varName, 'total');
      expect((g.create(LabBlockType.forEach) as ForEachStmt).varName, 'hora');
      g.dispose();
    });

    test('a seta do laço anda com a posição; setas soltas são "seta"', () {
      // Como na tela: passo a passo (o modo rápido do juiz não move setas)
      final m = LabMachine(
        const FireworksChallenge().world(const FireworksChallenge().example),
        const FireworksChallenge().optimalProgram(),
      );
      for (var k = 0; k < 200; k++) {
        m.step();
      }
      expect(m.loopVars, contains('i'));
      expect(m.pointers.keys, containsAll(['i', 'seta dir']));
      expect(
        m.pointers.keys.where((k) => k.startsWith('seta ')),
        everyElement(isIn(['seta esq', 'seta dir'])),
      );
    });

    test('cores diferentes para i, j, k, p, x', () {
      expect(
        ['i', 'j', 'k', 'p', 'x'].map(corDaVariavel).toSet(),
        hasLength(5),
      );
      expect(corDoPonteiro('i'), corDaVariavel('i'));
      expect(corDoPonteiro('seta esq'), isNot(corDaVariavel('esq')));
    });
  });

  // Regras comuns a todo desafio da Oficina: um desafio novo registrado em
  // labChallenges que fuja do padrão quebra este grupo.
  group('padrão de todos os desafios', () {
    for (final d in labChallenges.values) {
      test('${d.problemId}: gráficos, referências e nomes padrão', () {
        final otima = medir(d, d.optimalProgram())!;
        final lento = medir(d, labSlowPresets[d.problemId]!())!;

        void confere(LabChartModel m) {
          // x de 0 ao maior n; y de 0 até um pouco acima da maior medida
          expect(m.nMax, d.scalingSizes.last);
          expect((m.xTicks.first, m.xTicks.last), (0, m.nMax));
          expect(m.yTicks.first, 0);
          expect(m.top, greaterThanOrEqualTo(m.peak));
          expect(m.top, lessThanOrEqualTo(m.peak * 1.6));
          // Curvas em escala real, sem ampliação
          for (final c in m.curves) {
            for (final (i, (n, y)) in c.drawn.indexed) {
              expect(n, c.measured[i].n);
              expect(y, c.measured[i].operations);
            }
          }
          // Referências saem do 1º ponto da ótima: 10× e 100× em n = 100
          final inicio = otima.first;
          expect((m.startN, m.startOps), (inicio.n, inicio.operations));
          expect(m.reference(1, m.nMax), closeTo(10 * m.startOps, 1e-6));
          expect(m.reference(2, m.nMax), closeTo(100 * m.startOps, 1e-6));
          // A que passa do topo é cortada exatamente nele
          for (final e in m.references) {
            final saida = m.exitN(e);
            if (saida == null) {
              expect(m.reference(e, m.nMax), lessThanOrEqualTo(m.top));
            } else {
              expect(m.reference(e, saida), closeTo(m.top, 1e-6));
            }
          }
        }

        // Solução ótima sozinha
        final so = LabChartModel.of(otima);
        confere(so);
        expect(so.curves.single.name, 'Solução ótima');
        expect(so.peak, otima.map((p) => p.operations).reduce(math.max));
        expect(so.showsSlowNote, isFalse);
        expect(
          so.totals,
          'Solução ótima: ${milhares(otima.last.operations)} operações',
        );

        // Análise de um aluno mais lento: o eixo vai até o aluno e a ótima
        // fica embaixo, com os mesmos números de antes
        final an = LabChartModel.of(otima, lento);
        confere(an);
        expect(an.peak, lento.last.operations);
        expect(an.curves.last.drawn, so.curves.single.drawn);
        expect(an.references.take(2), [1, 2]);
        final razao = lento.last.operations / otima.last.operations;
        expect(an.showsSlowNote, razao >= 3);
        expect(
          an.totals,
          startsWith(
            'Seu algoritmo: ${milhares(lento.last.operations)} operações · '
            'Solução ótima: ${milhares(otima.last.operations)} operações · ≈ ',
          ),
        );
        expect(an.totals, endsWith('x mais'));

        // Nomes padrão: guardar/somar na variável principal do mundo, que não
        // é laço nem seta; laços i/j/k; seta livre
        final p = d.palette;
        expect(d.world(d.example).variables.keys, contains(p.mainVariable));
        expect(labLoopNames, isNot(contains(p.mainVariable)));
        expect(p.pointerNames, isNot(contains(p.mainVariable)));
        final c = LabProgramController(d);
        for (final t in LabBlockType.values) {
          final s = c.create(t);
          if (s is AssignStmt) expect(s.varName, p.mainVariable);
          if (s is ForIndexStmt) expect(s.varName, 'i');
          if (s is ForRangeStmt) expect(s.varName, 'i');
          if (s is ForEachStmt) {
            expect(s.varName, p.elementName);
            expect(labLoopNames, isNot(contains(s.varName)));
          }
          if (s is PointerStmt) {
            expect(c.variables, isNot(contains(s.pointer)));
            expect(labLoopNames, isNot(contains(s.pointer)));
          }
        }
        c.dispose();
      });
    }
  });

  group('gráfico: escala real e referências', () {
    List<LabComplexityPoint> curva(num Function(int n) f) => [
      for (var n = 10; n <= 100; n += 10) LabComplexityPoint(n, f(n).round()),
    ];

    test('aluno 30× mais lento: totais com a razão e a frase da ótima', () {
      final m = LabChartModel.of(
        curva((n) => 7 * n),
        curva((n) => 2.1 * n * n),
      );
      expect(m.peak, 21000);
      expect(m.curves.map((c) => c.name), ['Seu algoritmo', 'Solução ótima']);
      expect(
        m.totals,
        'Seu algoritmo: 21.000 operações · Solução ótima: 700 operações · '
        '≈ 30x mais',
      );
      expect(m.showsSlowNote, isTrue);
      // Referências a partir de (10, 70): O(n) chega a 700, O(n²) a 7.000
      expect(m.reference(1, 100), closeTo(700, 1e-9));
      expect(m.reference(2, 100), closeTo(7000, 1e-9));
      expect(m.exitN(1), isNull);
      expect(m.exitN(2), isNull);
    });

    test('só a ótima O(n): O(n²) passa do topo e é cortada', () {
      final m = LabChartModel.of(curva((n) => 7 * n));
      expect(m.top, greaterThanOrEqualTo(700));
      expect(m.exitN(1), isNull);
      final saida = m.exitN(2)!;
      expect(saida, greaterThan(10));
      expect(saida, lessThan(100));
      expect(m.reference(2, saida), closeTo(m.top, 1e-6));
    });

    test('razão pequena: sem "≈" e sem a frase', () {
      final m = LabChartModel.of(curva((n) => 10 * n), curva((n) => 11 * n));
      expect(m.totals, isNot(contains('≈')));
      expect(m.showsSlowNote, isFalse);
      final pouco = LabChartModel.of(
        curva((n) => 10 * n),
        curva((n) => 25 * n),
      );
      expect(pouco.totals, endsWith('≈ 2,5x mais'));
      expect(pouco.showsSlowNote, isFalse);
    });

    test('nota de desvio só quando a ótima se afasta da referência', () {
      // Reta exata: em cima da referência O(n)
      expect(LabChartModel.of(curva((n) => 7 * n)).deviates, isFalse);
      // Reta com custo fixo no começo: cresce menos que 10×
      expect(LabChartModel.of(curva((n) => 50 + 7 * n)).deviates, isTrue);
      // O aluno não entra na conta: a ótima continua exata
      expect(
        LabChartModel.of(curva((n) => 7 * n), curva((n) => 2 * n * n)).deviates,
        isFalse,
      );
      // Desafios reais: 15 é uma reta exata; 18 tem termos menores visíveis
      for (final (d, desvia) in [
        (const WordsChallenge(), false),
        (const FireworksChallenge(), true),
      ]) {
        final m = LabChartModel.of(medir(d, d.optimalProgram())!);
        expect(m.deviates, desvia, reason: '${d.problemId}');
      }
    });

    test('O(n³) só entra se alguma curva precisa', () {
      expect(LabChartModel.of(curva((n) => n * n)).references, [1, 2]);
      expect(
        LabChartModel.of(
          curva((n) => n * n),
          curva((n) => n * n * n),
        ).references,
        [1, 2, 3],
      );
    });
  });

  test('exemplos lentos (ferramenta de desenvolvimento): aceitos e uma '
      'classe acima da ótima', () {
    for (final d in labChallenges.values) {
      final v = julgar(d, labSlowPresets[d.problemId]!());
      expect(v.kind, LabVerdictKind.accepted, reason: '${d.problemId}');
      expect(v.exponent, d.optimalExponent + 1, reason: '${d.problemId}');
    }
  });
  group('salvar', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('programa salvo que não se lê mais volta vazio, sem erro', () async {
      SharedPreferences.setMockInitialValues({
        'lab_programa_15': '[{"t": "???"}]',
      });
      expect(await const LabStorage().loadProgram(15), isNull);
    });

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
