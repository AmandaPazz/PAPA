import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:papa/controllers/lab_workspace.dart';
import 'package:papa/models/lab_block.dart';
import 'package:papa/models/lab_steps.dart';
import 'package:papa/services/lab_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('logic steps', () {
    test('one line per step, stripping leading numbering', () {
      expect(
        extractLogicSteps('1. Leia N.\n2) Some tudo.\n\n3 - Mostre a soma.'),
        ['Leia N.', 'Some tudo.', 'Mostre a soma.'],
      );
    });

    test('accepts literal \\n and whitespace-padded lines', () {
      expect(extractLogicSteps(r'1. A\n  2. B  '), ['A', 'B']);
      expect(extractLogicSteps(null), isEmpty);
      expect(extractLogicSteps('   '), isEmpty);
    });

    test('numbers in the middle of text are preserved', () {
      expect(extractLogicSteps('1. Some 2 números'), ['Some 2 números']);
    });
  });

  group('shuffle', () {
    test('never starts solved and includes every step', () {
      for (var seed = 0; seed < 200; seed++) {
        final n = 2 + seed % 6;
        final order = shuffleSteps(n, math.Random(seed));
        expect(order.toSet(), {for (var i = 0; i < n; i++) i});
        expect(order, isNot(List.generate(n, (i) => i)));
      }
    });

    test('fewer than two steps leaves order unchanged', () {
      expect(shuffleSteps(1), [0]);
      expect(shuffleSteps(0), isEmpty);
    });
  });

  group('steps exercise', () {
    test('verify locks correct positions and returns wrong ones', () {
      final e = StepsExercise([0, 2, 1, 3]);
      final result = e.verify();
      expect(result.newlyLocked, {0, 3});
      expect(result.wrong, {1, 2});
      expect(e.locked, {0, 3});
      expect(e.checks, 1);
      expect(e.solved, isFalse);
      e.swap(1, 2);
      e.verify();
      expect(e.solved, isTrue);
      expect(e.checks, 2);
    });

    test('locked slots cannot be swapped or moved', () {
      final e = StepsExercise([0, 2, 1])..verify();
      e.swap(0, 1);
      expect(e.order, [0, 2, 1]);
      e.move(0, 2);
      expect(e.order, [0, 2, 1]);
    });

    test('move skips over locked positions', () {
      // Position 1 locked (step 1); move step from position 3 to 0.
      final e = StepsExercise([3, 1, 0, 2])..locked.add(1);
      e.move(3, 0);
      expect(e.order, [2, 1, 3, 0]);
      expect(e.order[1], 1);
      // And downward.
      e.move(0, 3);
      expect(e.order, [3, 1, 0, 2]);
    });

    test('hint places the right step into the first unlocked position', () {
      final e = StepsExercise([2, 0, 1]);
      expect(e.hint(), 0);
      expect(e.order, [0, 2, 1]);
      expect(e.locked, {0});
      expect(e.hint(), 1);
      expect(e.hint(), 2);
      expect(e.solved, isTrue);
      expect(e.hints, 3);
      expect(e.hint(), isNull);
    });
  });

  group('blocks', () {
    test('all block kinds round-trip through JSON', () {
      final blocks = [
        for (final k in LabBlockKind.values)
          LabBlock.create(k, k.name, k.label),
      ];
      (blocks[0] as VectorBlock)
        ..highlighted.add(2)
        ..pointers['i'] = 3;
      (blocks[2] as GridBlock).togglePaint(1, 2);
      (blocks[4] as NoteBlock).text = 'oi';
      for (final b in blocks) {
        b.collapsed = true;
        expect(b.copy().toJson(), b.toJson());
      }
    });

    test('vector: removeLast adjusts highlights and pointers', () {
      final v = LabBlock.create(LabBlockKind.vector, 'v', 'V') as VectorBlock
        ..highlighted.add(4);
      expect(v.pointers, {'i': 0, 'j': 4});
      v.removeLast();
      expect(v.values, hasLength(4));
      expect(v.highlighted, isEmpty);
      expect(v.pointers['j'], 3);
      v.movePointer('i', -5);
      expect(v.pointers['i'], 0);
      v.movePointer('i', 10);
      expect(v.pointers['i'], 3);
      v.togglePointer('i');
      expect(v.pointers.containsKey('i'), isFalse);
    });

    test('table: rows and columns', () {
      final t = LabBlock.create(LabBlockKind.table, 't', 'T') as TableBlock;
      t
        ..addColumn()
        ..addRow();
      expect(t.headers, hasLength(4));
      expect(t.rows, hasLength(4));
      expect(t.rows.every((r) => r.length == 4), isTrue);
      t.removeColumn();
      expect(t.rows.first, hasLength(3));
    });

    test('grid: resize preserves values and painted cells in bounds', () {
      final g = LabBlock.create(LabBlockKind.grid, 'g', 'G') as GridBlock;
      g.cells[3][3] = 'x';
      g
        ..togglePaint(0, 1)
        ..togglePaint(3, 3);
      g.resize(3, 5);
      expect(g.rowCount, 3);
      expect(g.columnCount, 5);
      expect(g.isPainted(0, 1), isTrue);
      expect(g.painted, hasLength(1));
      g.resize(5, 5);
      expect(g.cells[3][3], '');
    });
  });

  group('storage', () {
    test('workspace saved and loaded per problem', () async {
      const s = LabStorage();
      expect(await s.loadWorkspace(3), isNull);
      final v = LabBlock.create(LabBlockKind.vector, 'a', 'Vetor 1');
      await s.saveWorkspace(3, [v]);
      final loaded = await s.loadWorkspace(3);
      expect(loaded!.single.toJson(), v.toJson());
      expect(await s.loadWorkspace(4), isNull);
      await s.clearWorkspace(3);
      expect(await s.loadWorkspace(3), isNull);
    });

    test('challenge stats persistence', () async {
      const s = LabStorage();
      expect((await s.loadChallenge(15)).started, isFalse);
      await s.saveChallenge(15, const LabChallengeStats(attempts: 2, hints: 1));
      final loaded = await s.loadChallenge(15);
      expect(loaded.attempts, 2);
      expect(loaded.hints, 1);
      expect(loaded.started, isTrue);
      expect(loaded.solved, isFalse);
    });

    test('steps best score only improves', () async {
      const s = LabStorage();
      expect(await s.loadStepsBest(1), isNull);
      await s.saveStepsResult(1, const LabStepsBest(3, 1));
      var best = await s.saveStepsResult(1, const LabStepsBest(1, 2));
      expect((best.checks, best.hints), (3, 1));
      best = await s.saveStepsResult(1, const LabStepsBest(2, 1));
      expect((best.checks, best.hints), (2, 1));
      final loaded = await s.loadStepsBest(1);
      expect((loaded!.checks, loaded.hints), (2, 1));
    });
  });

  group('workspace', () {
    test('adds, reorders, removes, persists, and clears', () async {
      final w1 = LabWorkspace(7);
      await w1.load();
      expect(w1.blocks, isEmpty);
      final v = w1.add(LabBlockKind.vector);
      final n = w1.add(LabBlockKind.note);
      w1.add(LabBlockKind.vector);
      expect(w1.blocks.map((b) => b.title), [
        'Vetor 1',
        'Anotação 1',
        'Vetor 2',
      ]);
      w1.reorder(0, 2);
      expect(w1.blocks.last, v);
      w1.remove(n.id);
      w1.toggleCollapsed(v);
      await pumpEventQueue();

      final w2 = LabWorkspace(7);
      await w2.load();
      expect(w2.blocks.map((b) => b.title), ['Vetor 2', 'Vetor 1']);
      expect(w2.blocks.last.collapsed, isTrue);

      await w2.clear();
      expect(w2.blocks, isEmpty);
      final w3 = LabWorkspace(7);
      await w3.load();
      expect(w3.blocks, isEmpty);
    });
  });
}
