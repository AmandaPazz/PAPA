import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:papa/controllers/lab_workspace.dart';
import 'package:papa/models/lab_block.dart';
import 'package:papa/models/lab_steps.dart';
import 'package:papa/services/lab_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('passos da lógica', () {
    test('uma linha por passo, sem a numeração', () {
      expect(
        passosDaLogica('1. Leia N.\n2) Some tudo.\n\n3 - Mostre a soma.'),
        ['Leia N.', 'Some tudo.', 'Mostre a soma.'],
      );
    });

    test('aceita o \\n literal e linhas com espaços', () {
      expect(passosDaLogica(r'1. A\n  2. B  '), ['A', 'B']);
      expect(passosDaLogica(null), isEmpty);
      expect(passosDaLogica('   '), isEmpty);
    });

    test('número no meio do texto continua', () {
      expect(passosDaLogica('1. Some 2 números'), ['Some 2 números']);
    });
  });

  group('embaralhar', () {
    test('nunca começa resolvido e usa todos os passos', () {
      for (var semente = 0; semente < 200; semente++) {
        final n = 2 + semente % 6;
        final ordem = embaralharPassos(n, math.Random(semente));
        expect(ordem.toSet(), {for (var i = 0; i < n; i++) i});
        expect(ordem, isNot(List.generate(n, (i) => i)));
      }
    });

    test('com menos de dois passos não há o que embaralhar', () {
      expect(embaralharPassos(1), [0]);
      expect(embaralharPassos(0), isEmpty);
    });
  });

  group('exercício', () {
    test('verificar trava as certas e devolve as erradas', () {
      final e = StepsExercise([0, 2, 1, 3]);
      final r = e.verify();
      expect(r.newlyLocked, {0, 3});
      expect(r.wrong, {1, 2});
      expect(e.locked, {0, 3});
      expect(e.checks, 1);
      expect(e.solved, isFalse);
      e.swap(1, 2);
      e.verify();
      expect(e.solved, isTrue);
      expect(e.checks, 2);
    });

    test('travados não trocam nem se movem', () {
      final e = StepsExercise([0, 2, 1])..verify();
      e.swap(0, 1);
      expect(e.order, [0, 2, 1]);
      e.move(0, 2);
      expect(e.order, [0, 2, 1]);
    });

    test('mover passa por cima dos travados', () {
      // Posição 1 travada (passo 1); move o passo da posição 3 para a 0
      final e = StepsExercise([3, 1, 0, 2])..locked.add(1);
      e.move(3, 0);
      expect(e.order, [2, 1, 3, 0]);
      expect(e.order[1], 1);
      // E para baixo
      e.move(0, 3);
      expect(e.order, [3, 1, 0, 2]);
    });

    test('dica põe o passo certo na primeira posição livre', () {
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

  group('blocos', () {
    test('todos os tipos vão e voltam do JSON', () {
      final blocos = [
        for (final k in LabBlockKind.values)
          LabBlock.create(k, k.name, k.label),
      ];
      (blocos[0] as VectorBlock)
        ..highlighted.add(2)
        ..pointers['i'] = 3;
      (blocos[2] as GridBlock).togglePaint(1, 2);
      (blocos[4] as NoteBlock).text = 'oi';
      for (final b in blocos) {
        b.collapsed = true;
        expect(b.copy().toJson(), b.toJson());
      }
    });

    test('vetor: remover ajusta destaques e ponteiros', () {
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

    test('tabela: linhas e colunas', () {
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

    test('grade: mudar o tamanho mantém o que cabe', () {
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

  group('armazenamento', () {
    test('área salva e lida por problema', () async {
      const s = LabStorage();
      expect(await s.loadWorkspace(3), isNull);
      final v = LabBlock.create(LabBlockKind.vector, 'a', 'Vetor 1');
      await s.saveWorkspace(3, [v]);
      final lido = await s.loadWorkspace(3);
      expect(lido!.single.toJson(), v.toJson());
      expect(await s.loadWorkspace(4), isNull);
      await s.clearWorkspace(3);
      expect(await s.loadWorkspace(3), isNull);
    });

    test('situação do desafio', () async {
      const s = LabStorage();
      expect((await s.loadChallenge(15)).started, isFalse);
      await s.saveChallenge(15, const LabChallengeStats(attempts: 2, hints: 1));
      final lida = await s.loadChallenge(15);
      expect(lida.attempts, 2);
      expect(lida.hints, 1);
      expect(lida.started, isTrue);
      expect(lida.solved, isFalse);
    });

    test('melhor resultado dos passos só melhora', () async {
      const s = LabStorage();
      expect(await s.loadStepsBest(1), isNull);
      await s.saveStepsResult(1, const LabStepsBest(3, 1));
      var melhor = await s.saveStepsResult(1, const LabStepsBest(1, 2));
      expect((melhor.checks, melhor.hints), (3, 1));
      melhor = await s.saveStepsResult(1, const LabStepsBest(2, 1));
      expect((melhor.checks, melhor.hints), (2, 1));
      final lido = await s.loadStepsBest(1);
      expect((lido!.checks, lido.hints), (2, 1));
    });
  });

  group('área de trabalho', () {
    test('adiciona, reordena, remove, salva e limpa', () async {
      final a = LabWorkspace(7);
      await a.load();
      expect(a.blocks, isEmpty);
      final v = a.add(LabBlockKind.vector);
      final n = a.add(LabBlockKind.note);
      a.add(LabBlockKind.vector);
      expect(a.blocks.map((b) => b.title), [
        'Vetor 1',
        'Anotação 1',
        'Vetor 2',
      ]);
      a.reorder(0, 2);
      expect(a.blocks.last, v);
      a.remove(n.id);
      a.toggleCollapsed(v);
      await pumpEventQueue();

      final outra = LabWorkspace(7);
      await outra.load();
      expect(outra.blocks.map((b) => b.title), ['Vetor 2', 'Vetor 1']);
      expect(outra.blocks.last.collapsed, isTrue);

      await outra.clear();
      expect(outra.blocks, isEmpty);
      final terceira = LabWorkspace(7);
      await terceira.load();
      expect(terceira.blocks, isEmpty);
    });

    test('desafio vazio começa e volta aos blocos iniciais', () async {
      List<LabBlock> iniciais() => [
        LabBlock.create(LabBlockKind.vector, 'x', 'Palavras'),
      ];
      final a = LabWorkspace(15, initial: iniciais);
      await a.load();
      expect(a.blocks.single.title, 'Palavras');
      a.add(LabBlockKind.note);
      await a.clear();
      expect(a.blocks.single.title, 'Palavras');
    });
  });
}
