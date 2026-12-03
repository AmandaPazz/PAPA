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

/// Runs [program] in [world] until completion and returns the machine.
LabMachine runProgram(
  List<LabStmt> program, [
  LabWorld world = const LabWorld(),
]) => LabMachine(world, program)..run(100000);

void main() {
  const sampleWorld = LabWorld(
    vectors: {
      'v': [3, 1, 4, 1, 5],
      'w': ['ab', 'cde'],
    },
    variables: {'s': 0},
    markSizes: {'v': 5, 'horas': 24},
    lines: true,
  );

  group('blocks', () {
    test('for-each sums vector values', () {
      final m = runProgram([
        ForEachStmt('a', 'x', 'v', [_add('b', 's', _v('x'))]),
      ], sampleWorld);
      expect(m.error, isNull);
      expect(m.vars['s'], 14);
      expect(m.visibleVars.keys.any((k) => k.startsWith('#')), isFalse);
    });

    test('for-index and for-range (inclusive)', () {
      final m = runProgram([
        ForIndexStmt('a', 'i', 'v', [_add('b', 's', _v('i'))]),
        ForRangeStmt('c', 'k', _n(2), _n(4), [_add('d', 't', _v('k'))]),
      ], sampleWorld);
      expect(m.vars['s'], 0 + 1 + 2 + 3 + 4);
      expect(m.vars['t'], 2 + 3 + 4);
    });

    test('while, if, and else', () {
      final m = runProgram([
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
      ], sampleWorld);
      // i = 0 reads v[-1]: error in the "if" condition.
      expect(m.error?.message, contains('fora de v'));
      expect(m.error?.blockId, 'c');
    });

    test('if/else nested inside loop', () {
      final m = runProgram([
        ForEachStmt('a', 'x', 'v', [
          IfStmt(
            'b',
            CmpExpr('>', _v('x'), _n(2)),
            [_add('c', 'grandes', _n(1))],
            [_add('d', 'pequenos', _n(1))],
          ),
        ]),
      ], sampleWorld);
      expect((m.vars['grandes'], m.vars['pequenos']), (3, 2));
    });

    test('assign max/min and add to vector cell', () {
      final m = runProgram([
        _set('a', 'menor', _n(99)),
        ForEachStmt('b', 'x', 'v', [
          AssignStmt('c', LabAssign.max, 'maior', _v('x')),
          AssignStmt('d', LabAssign.min, 'menor', _v('x')),
        ]),
        VecAddStmt('e', 'v', _n(0), _n(10)),
      ], sampleWorld);
      expect((m.vars['maior'], m.vars['menor']), (5, 1));
      expect(m.vectors['v']!.first, 13);
      // Initial world structures remain immutable.
      expect(sampleWorld.vectors['v']!.first, 3);
    });

    test('mark, clearMarks, markedCount, and isMarked', () {
      final m = runProgram([
        MarkStmt('a', 'horas', _n(8)),
        MarkStmt('b', 'horas', _n(9)),
        MarkStmt('c', 'horas', _n(8)),
        _set('d', 'conta', const MarkedCountExpr('horas')),
        IfStmt('e', IsMarkedExpr('horas', _n(9)), [_set('f', 'tem9', _n(1))]),
        ClearMarksStmt('g', 'horas'),
        _set('h', 'depois', const MarkedCountExpr('horas')),
      ], sampleWorld);
      expect((m.vars['conta'], m.vars['tem9'], m.vars['depois']), (2, 1, 0));
    });

    test('lines, text length, distance, and pointer', () {
      final m = runProgram([
        NewLineStmt('a'),
        ForEachStmt('b', 'p', 'w', [
          AppendWordStmt('c', _v('p')),
          _add('d', 'letras', TextLenExpr(_v('p'))),
        ]),
        NewLineStmt('e'),
        _set('f', 'qtd', const LinesCountExpr()),
        _set('g', 'd', DistExpr(_n(3), _n(10))),
        PointerStmt('h', 'j', 'v', _n(4)),
      ], sampleWorld);
      expect(m.lines, [
        ['ab', 'cde'],
        [],
      ]);
      expect((m.vars['letras'], m.vars['qtd'], m.vars['d']), (5, 2, 7));
      expect(m.pointers['seta j'], ('v', 4));
    });

    test('logical "and" short-circuits when left side is false', () {
      final m = runProgram([
        IfStmt(
          'a',
          LogicExpr(
            'e',
            CmpExpr('<', _n(9), const VecLenExpr('v')),
            CmpExpr('=', ItemExpr('v', _n(9)), _n(0)),
          ),
          [_set('b', 'x', _n(1))],
        ),
      ], sampleWorld);
      expect(m.error, isNull);
    });

    test('step by step: each instruction increments ops and highlights block', () {
      final m = LabMachine(sampleWorld, [
        _set('a', 'x', _n(1)),
        _add('b', 'x', _n(2)),
      ]);
      expect(m.currentBlock, 'a');
      m.step();
      expect((m.ops, m.currentBlock, m.vars['x']), (1, 'b', 1));
      m.step();
      expect((m.ops, m.finished, m.vars['x']), (2, true, 3));
    });

    test('pointer follows index loop', () {
      final m = LabMachine(sampleWorld, [ForIndexStmt('a', 'i', 'v', [])]);
      for (var k = 0; k < 4; k++) {
        m.step();
      }
      expect(m.pointers['i']?.$1, 'v');
    });

    test('program round-trips identically through JSON', () {
      for (final c in labChallenges.values) {
        final p = c.optimalProgram();
        expect(LabStmt.listToJson(copyProgram(p)), LabStmt.listToJson(p));
      }
    });

    test('removeBlock removes a statement inside a control body', () {
      final p = [
        ForEachStmt('a', 'x', 'v', [_set('b', 'x', _n(0))]),
      ];
      expect(removeBlock(p, 'b'), isTrue);
      expect(p.first.body, isEmpty);
      expect(removeBlock(p, 'z'), isFalse);
    });
  });

  group('runtime guards', () {
    test('incomplete block reports block ID', () {
      final m = runProgram([
        AssignStmt('a', LabAssign.set, 'x', null),
      ], sampleWorld);
      expect(m.error?.message, contains('Complete'));
      expect(m.error?.blockId, 'a');
    });

    test('out-of-bounds index and empty vector', () {
      expect(
        runProgram([
          _set('a', 'x', ItemExpr('v', _n(5))),
        ], sampleWorld).error?.message,
        contains('fora de v'),
      );
      final empty = runProgram([
        _set('a', 'x', ItemExpr('v', _n(0))),
      ], const LabWorld(vectors: {'v': []}));
      expect(empty.error?.message, contains('vazio'));
    });

    test('type mismatches explain the problem clearly', () {
      expect(
        runProgram([
          _set('a', 'x', TextLenExpr(_n(3))),
        ], sampleWorld).error?.message,
        contains('palavras'),
      );
      expect(
        runProgram([IfStmt('a', _n(1), [])], sampleWorld).error?.message,
        contains('condição'),
      );
      expect(
        runProgram([
          AppendWordStmt('a', ItemExpr('w', _n(0))),
        ], sampleWorld).error?.message,
        contains('começar nova linha'),
      );
    });

    test('infinite loop stops at operation budget', () {
      final m = LabMachine(sampleWorld, [
        WhileStmt('a', CmpExpr('<', _n(1), _n(2)), []),
      ]);
      expect(m.run(500), isFalse);
      expect(m.ops, 500);
      expect(m.error, isNull);
      expect(m.currentBlock, 'a');
    });
  });

  group('Big O', () {
    /// Operation count for [depth] nested loops over a vector of length `n`.
    LabComplexityPoint measureLoop(int depth, int n) {
      LabStmt buildLoop(int level) => ForIndexStmt(
        'l$level',
        'i$level',
        'v',
        level < depth ? [buildLoop(level + 1)] : [_add('c', 's', _n(1))],
      );
      final m = LabMachine(
        LabWorld(vectors: {'v': List<Object>.filled(n, 0)}),
        [buildLoop(1)],
      )..run(100000000);
      return LabComplexityPoint(n, m.ops);
    }

    List<LabComplexityPoint> measureLoops(int depth) => [
      for (var n = 10; n <= 100; n += 10) measureLoop(depth, n),
    ];

    test('estimates O(n), O(n²), and O(n³) for known loop nests', () {
      expect(estimateExponent(measureLoops(1)), 1);
      expect(estimateExponent(measureLoops(2)), 2);
      expect(estimateExponent(measureLoops(3)), 3);
      expect(bigO(1), 'O(n)');
      expect(bigO(2), 'O(n²)');
      expect(bigO(3), 'O(n³)');
      expect(explainBigO(2), contains('4 vezes'));
    });

    test('round y-axis scale with headroom for highest curve', () {
      expect(computeChartScale(731), (750, 250));
      expect(computeChartScale(292954), (300000, 100000));
      expect(computeChartScale(1000), (1000, 250));
      expect(computeChartScale(0), (3, 1));
      expect(computeChartScale(22417), (25000, 5000));
      expect(computeChartScale(1693621), (2000000, 500000));
    });

    test('thousands formatted with dot separator', () {
      expect(
        [formatThousands(7), formatThousands(1000), formatThousands(3000000)],
        ['7', '1.000', '3.000.000'],
      );
    });

    test('constant cost is O(1)', () {
      expect(
        estimateExponent([
          for (var n = 10; n <= 100; n += 10) LabComplexityPoint(n, 50),
        ]),
        0,
      );
    });
  });

  group('judge', () {
    for (final c in labChallenges.values) {
      test('${c.problemId}: optimal solution accepted as optimal', () {
        final v = judgeProgram(c, c.optimalProgram());
        expect(v.kind, LabVerdictKind.accepted, reason: v.message ?? v.input);
        expect(v.exponent, c.optimalExponent);
        expect(v.optimal, isTrue);
        expect(v.points.map((p) => p.n), c.scalingSizes);
        // Also matches expected output directly on the sample input.
        final m = LabMachine(c.world(c.example), c.optimalProgram())
          ..run(c.budget);
        expect(
          c.describeOutput(c.output(m)),
          c.describeOutput(c.expected(c.example)),
        );
      });
    }

    test('17: skipping each lifeguard is accepted, but not optimal', () {
      final v = judgeProgram(
        const LifeguardsChallenge(),
        LifeguardsChallenge.buildSkipEachProgram(),
      );
      expect(v.kind, LabVerdictKind.accepted);
      expect(v.exponent, 2);
      expect(v.optimal, isFalse);
    });

    test('wrong answer reports the smallest failing case', () {
      // Always returns 9: passes example, fails single-lifeguard case.
      final v = judgeProgram(const LifeguardsChallenge(), [
        _set('a', 'melhor', _n(9)),
      ]);
      expect(v.kind, LabVerdictKind.wrongAnswer);
      expect(v.n, 1);
      expect((v.expected, v.obtained), ('0 horas', '9 horas'));
      expect(v.input, contains('9h–10h'));
    });

    test('time limit exceeded includes failing case size', () {
      final v = judgeProgram(const FireworksChallenge(), [
        WhileStmt('a', CmpExpr('<', _n(1), _n(2)), []),
      ]);
      expect(v.kind, LabVerdictKind.timeLimit);
      expect(v.n, 1);
      expect(v.blockId, 'a');
    });

    test('runtime error includes failing block ID and message', () {
      final v = judgeProgram(const FireworksChallenge(), [
        MarkStmt('a', 'pos', const VecLenExpr('pos')),
      ]);
      expect(v.kind, LabVerdictKind.runtimeError);
      expect(v.blockId, 'a');
      expect(v.message, contains('fora de pos'));
    });

    test('15: forgetting initial newLine triggers runtime error', () {
      final program = const WordsChallenge().optimalProgram()..removeAt(0);
      final v = judgeProgram(const WordsChallenge(), program);
      expect(v.kind, LabVerdictKind.runtimeError);
      expect(v.message, contains('começar nova linha'));
    });
  });

  group('charts', () {
    List<int> deltas(List<LabComplexityPoint> p) => [
      for (var i = 1; i < p.length; i++) p[i].operations - p[i - 1].operations,
    ];

    test('fixed chart inputs are deterministic, one per size', () {
      for (final c in labChallenges.values) {
        final a = measureComplexity(c, c.optimalProgram())!;
        final b = measureComplexity(c, c.optimalProgram())!;
        expect(
          a.map((p) => (p.n, p.operations)),
          b.map((p) => (p.n, p.operations)),
        );
        expect(a.map((p) => p.n), c.scalingSizes);
        expect(chartInputs(c).keys.map(c.sizeOf), c.scalingSizes);
      }
    });

    test('O(n) optimal for 15 and 17 is a straight line (constant step)', () {
      for (final c in [const WordsChallenge(), const LifeguardsChallenge()]) {
        expect(
          deltas(measureComplexity(c, c.optimalProgram())!).toSet(),
          hasLength(1),
        );
      }
    });

    test('O(n²) brute-force for 17 is a clean parabola', () {
      final p = measureComplexity(
        const LifeguardsChallenge(),
        LifeguardsChallenge.buildSkipEachProgram(),
      )!;
      // Constant second differences => exact parabola.
      expect(
        deltas([
          for (final (i, d) in deltas(p).indexed) LabComplexityPoint(i, d),
        ]).toSet(),
        hasLength(1),
      );
    });

    test('verdict optimalPoints matches measureComplexity of optimal program', () {
      final v = judgeProgram(
        const LifeguardsChallenge(),
        LifeguardsChallenge.buildSkipEachProgram(),
      );
      final optimal = measureComplexity(
        const LifeguardsChallenge(),
        const LifeguardsChallenge().optimalProgram(),
      )!;
      expect(
        v.optimalPoints.map((p) => (p.n, p.operations)),
        optimal.map((p) => (p.n, p.operations)),
      );
      expect(v.points.map((p) => p.n), optimal.map((p) => p.n));
    });
  });

  group('student-created variables', () {
    test('name validated; rename updates blocks; remove only when unused', () {
      final c = LabProgramController(const LifeguardsChallenge());
      expect(c.invalidName(''), isNotNull);
      expect(c.invalidName('1x'), isNotNull);
      expect(c.invalidName('dois nomes'), isNotNull);
      for (final reserved in ['total', 'i', 'j', 'inicio', 'hora']) {
        expect(c.invalidName(reserved), isNotNull, reason: reserved);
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

      c.removeVariable('soma'); // still in use: kept
      expect(c.created, ['soma']);
      c.replaceAll([]);
      c.removeVariable('soma');
      expect(c.created, isEmpty);
      c.dispose();
    });
  });

  group('loop variables', () {
    test('default block names follow challenge palette', () {
      final c = LabProgramController(const WordsChallenge());
      for (final t in [
        LabBlockType.assignSet,
        LabBlockType.assignAdd,
        LabBlockType.assignMax,
        LabBlockType.assignMin,
      ]) {
        expect((c.create(t) as AssignStmt).varName, 'letras');
      }
      // Nested: i, then j, then k; element: palavra, palavra2.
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
      final sibling = c.create(LabBlockType.forIndex);
      c.add(c.program, sibling);
      String loopVar(LabStmt s) => switch (s) {
        ForIndexStmt(:final varName) ||
        ForRangeStmt(:final varName) ||
        ForEachStmt(:final varName) => varName,
        _ => '',
      };
      expect([a, b, e, k, e2, sibling].map(loopVar), [
        'i',
        'j',
        'palavra',
        'k',
        'palavra2',
        'i',
      ]);
      // Pointer: first free name from palette, never a variable or loop counter.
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

    test('loop pointer follows index; standalone pointers use "seta"', () {
      // Step-by-step mode updates pointers (judge fast-run skips pointers).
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

    test('distinct colors for i, j, k, p, x', () {
      expect(
        ['i', 'j', 'k', 'p', 'x'].map(variableColor).toSet(),
        hasLength(5),
      );
      expect(pointerColor('i'), variableColor('i'));
      expect(pointerColor('seta esq'), isNot(variableColor('esq')));
    });
  });

  // Shared invariants across all Logic Lab challenges: any new challenge in
  // labChallenges violating these fails this group.
  group('shared challenge invariants', () {
    for (final c in labChallenges.values) {
      test('${c.problemId}: charts, references, and default names', () {
        final optimal = measureComplexity(c, c.optimalProgram())!;
        final slow = measureComplexity(c, labSlowPresets[c.problemId]!())!;

        void checkModel(LabChartModel m) {
          // x from 0 to nMax; y from 0 to slightly above peak.
          expect(m.nMax, c.scalingSizes.last);
          expect((m.xTicks.first, m.xTicks.last), (0, m.nMax));
          expect(m.yTicks.first, 0);
          expect(m.top, greaterThanOrEqualTo(m.peak));
          expect(m.top, lessThanOrEqualTo(m.peak * 1.6));
          // Curves plotted at true linear scale.
          for (final curve in m.curves) {
            for (final (i, (n, y)) in curve.drawn.indexed) {
              expect(n, curve.measured[i].n);
              expect(y, curve.measured[i].operations);
            }
          }
          // References start at optimal first point: 10x and 100x at n = 100.
          final first = optimal.first;
          expect((m.startN, m.startOps), (first.n, first.operations));
          expect(m.reference(1, m.nMax), closeTo(10 * m.startOps, 1e-6));
          expect(m.reference(2, m.nMax), closeTo(100 * m.startOps, 1e-6));
          // References exceeding top clip cleanly at top.
          for (final e in m.references) {
            final exitN = m.exitN(e);
            if (exitN == null) {
              expect(m.reference(e, m.nMax), lessThanOrEqualTo(m.top));
            } else {
              expect(m.reference(e, exitN), closeTo(m.top, 1e-6));
            }
          }
        }

        // Optimal solution alone.
        final optimalOnly = LabChartModel.of(optimal);
        checkModel(optimalOnly);
        expect(optimalOnly.curves.single.name, 'Solução ótima');
        expect(
          optimalOnly.peak,
          optimal.map((p) => p.operations).reduce(math.max),
        );
        expect(optimalOnly.showsSlowNote, isFalse);
        expect(
          optimalOnly.totals,
          'Solução ótima: ${formatThousands(optimal.last.operations)} operações',
        );

        // Slower student analysis: y-axis scales to student, optimal stays below.
        final withSlow = LabChartModel.of(optimal, slow);
        checkModel(withSlow);
        expect(withSlow.peak, slow.last.operations);
        expect(withSlow.curves.last.drawn, optimalOnly.curves.single.drawn);
        expect(withSlow.references.take(2), [1, 2]);
        final ratio = slow.last.operations / optimal.last.operations;
        expect(withSlow.showsSlowNote, ratio >= 3);
        expect(
          withSlow.totals,
          startsWith(
            'Seu algoritmo: ${formatThousands(slow.last.operations)} operações · '
            'Solução ótima: ${formatThousands(optimal.last.operations)} operações · ≈ ',
          ),
        );
        expect(withSlow.totals, endsWith('x mais'));

        // Default names: mainVariable in world, not a loop or pointer;
        // loops i/j/k; free pointer name.
        final p = c.palette;
        expect(c.world(c.example).variables.keys, contains(p.mainVariable));
        expect(labLoopNames, isNot(contains(p.mainVariable)));
        expect(p.pointerNames, isNot(contains(p.mainVariable)));
        final ctrl = LabProgramController(c);
        for (final t in LabBlockType.values) {
          final s = ctrl.create(t);
          if (s is AssignStmt) expect(s.varName, p.mainVariable);
          if (s is ForIndexStmt) expect(s.varName, 'i');
          if (s is ForRangeStmt) expect(s.varName, 'i');
          if (s is ForEachStmt) {
            expect(s.varName, p.elementName);
            expect(labLoopNames, isNot(contains(s.varName)));
          }
          if (s is PointerStmt) {
            expect(ctrl.variables, isNot(contains(s.pointer)));
            expect(labLoopNames, isNot(contains(s.pointer)));
          }
        }
        ctrl.dispose();
      });
    }
  });

  group('chart: real scale and references', () {
    List<LabComplexityPoint> curve(num Function(int n) f) => [
      for (var n = 10; n <= 100; n += 10) LabComplexityPoint(n, f(n).round()),
    ];

    test('student 30x slower: totals include ratio and slowNote', () {
      final m = LabChartModel.of(
        curve((n) => 7 * n),
        curve((n) => 2.1 * n * n),
      );
      expect(m.peak, 21000);
      expect(m.curves.map((c) => c.name), ['Seu algoritmo', 'Solução ótima']);
      expect(
        m.totals,
        'Seu algoritmo: 21.000 operações · Solução ótima: 700 operações · '
        '≈ 30x mais',
      );
      expect(m.showsSlowNote, isTrue);
      // References from (10, 70): O(n) reaches 700, O(n²) reaches 7,000.
      expect(m.reference(1, 100), closeTo(700, 1e-9));
      expect(m.reference(2, 100), closeTo(7000, 1e-9));
      expect(m.exitN(1), isNull);
      expect(m.exitN(2), isNull);
    });

    test('optimal O(n) alone: O(n²) clips at top border', () {
      final m = LabChartModel.of(curve((n) => 7 * n));
      expect(m.top, greaterThanOrEqualTo(700));
      expect(m.exitN(1), isNull);
      final exitN = m.exitN(2)!;
      expect(exitN, greaterThan(10));
      expect(exitN, lessThan(100));
      expect(m.reference(2, exitN), closeTo(m.top, 1e-6));
    });

    test('small ratio: omits "≈" and slowNote', () {
      final m = LabChartModel.of(curve((n) => 10 * n), curve((n) => 11 * n));
      expect(m.totals, isNot(contains('≈')));
      expect(m.showsSlowNote, isFalse);
      final slightlySlower = LabChartModel.of(
        curve((n) => 10 * n),
        curve((n) => 25 * n),
      );
      expect(slightlySlower.totals, endsWith('≈ 2,5x mais'));
      expect(slightlySlower.showsSlowNote, isFalse);
    });

    test('deviationNote only shown when optimal diverges from reference', () {
      // Exact line: sits right on O(n) reference.
      expect(LabChartModel.of(curve((n) => 7 * n)).deviates, isFalse);
      // Line with initial constant offset: grows slower than 10x.
      expect(LabChartModel.of(curve((n) => 50 + 7 * n)).deviates, isTrue);
      // Student curve is excluded from deviation check.
      expect(
        LabChartModel.of(curve((n) => 7 * n), curve((n) => 2 * n * n)).deviates,
        isFalse,
      );
      // Real challenges: 15 is exact linear; 18 has visible lower-order terms.
      for (final (c, shouldDeviate) in [
        (const WordsChallenge(), false),
        (const FireworksChallenge(), true),
      ]) {
        final m = LabChartModel.of(measureComplexity(c, c.optimalProgram())!);
        expect(m.deviates, shouldDeviate, reason: '${c.problemId}');
      }
    });

    test('O(n³) only included when a curve needs it', () {
      expect(LabChartModel.of(curve((n) => n * n)).references, [1, 2]);
      expect(
        LabChartModel.of(
          curve((n) => n * n),
          curve((n) => n * n * n),
        ).references,
        [1, 2, 3],
      );
    });
  });

  test('slow presets (dev tool): accepted and one class above optimal', () {
    for (final c in labChallenges.values) {
      final v = judgeProgram(c, labSlowPresets[c.problemId]!());
      expect(v.kind, LabVerdictKind.accepted, reason: '${c.problemId}');
      expect(v.exponent, c.optimalExponent + 1, reason: '${c.problemId}');
    }
  });

  group('persistence', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('unreadable saved program falls back to null without error', () async {
      SharedPreferences.setMockInitialValues({
        'lab_programa_15': '[{"t": "???"}]',
      });
      expect(await const LabStorage().loadProgram(15), isNull);
    });

    test('student program round-trips', () async {
      const s = LabStorage();
      expect(await s.loadProgram(15), isNull);
      final p = const WordsChallenge().optimalProgram();
      await s.saveProgram(15, p);
      final loaded = await s.loadProgram(15);
      expect(LabStmt.listToJson(loaded!), LabStmt.listToJson(p));
    });

    test('verdict: accepted persists and retains lowest exponent', () async {
      const s = LabStorage();
      var stats = const LabChallengeStats();
      stats = stats.withVerdict(const LabVerdict(LabVerdictKind.wrongAnswer));
      expect(
        (stats.attempts, stats.bestVerdict, stats.solved),
        (1, LabVerdictKind.wrongAnswer, false),
      );
      stats = stats.withVerdict(
        const LabVerdict(LabVerdictKind.accepted, exponent: 2),
      );
      stats = stats.withVerdict(const LabVerdict(LabVerdictKind.timeLimit));
      stats = stats.withVerdict(
        const LabVerdict(LabVerdictKind.accepted, exponent: 1),
      );
      expect(
        (stats.attempts, stats.bestVerdict, stats.exponent),
        (4, LabVerdictKind.accepted, 1),
      );
      await s.saveChallenge(17, stats);
      final loaded = await s.loadChallenge(17);
      expect(
        (loaded.bestVerdict, loaded.exponent, loaded.solved),
        (LabVerdictKind.accepted, 1, true),
      );
    });
  });
}
