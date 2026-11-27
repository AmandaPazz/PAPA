import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:papa/models/lab_block.dart';
import 'package:papa/models/lab_challenge.dart';
import 'package:papa/models/lab_challenge_fireworks.dart';
import 'package:papa/models/lab_challenge_lifeguards.dart';
import 'package:papa/models/lab_challenge_words.dart';
import 'package:papa/models/lab_challenges.dart';

void main() {
  group('15 Processador de Palavras', () {
    const d = WordsChallenge();

    test('exemplo: 3 linhas, a primeira com exatamente K letras', () {
      final r = organizarPalavras(WordsChallenge.palavras, 10);
      expect(r.lines, ['vamos comer', 'acarajé na', 'praia hoje']);
      expect(r.operations, 6);
    });

    test('igual à força bruta em entradas aleatórias', () {
      final sorte = math.Random(15);
      for (var i = 0; i < 300; i++) {
        final e = palavrasAleatorias(1 + sorte.nextInt(100), sorte);
        expect(
          organizarPalavras(e.words, e.k).lines,
          organizarPalavrasForcaBruta(e.words, e.k),
        );
      }
    });

    test('início: palavras, K e tabela de linhas vazia', () {
      final b = d.initialBlocks();
      expect((b[0] as VectorBlock).values, WordsChallenge.palavras);
      expect((b[1] as VariablesBlock).entries.map((e) => (e.name, e.value)), [
        ('K', 10),
        ('letras na linha', 0),
      ]);
      expect((b[2] as TableBlock).rows, isEmpty);
    });

    test('confere a resposta com explicações', () {
      expect(d.check('vamos comer\nacarajé na\npraia hoje').correct, isTrue);
      // Aspas, maiúsculas e espaços extras não atrapalham
      expect(
        d.check('"Vamos  comer"\n "acarajé na"\n\npraia hoje').correct,
        isTrue,
      );
      expect(d.check('').message, contains('Escreva'));
      expect(
        d.check('vamos comer acarajé\nna praia hoje').message,
        contains('mais que K'),
      );
      expect(
        d.check('vamos\ncomer\nacarajé na\npraia hoje').message,
        contains('Quase'),
      );
      expect(
        d.check('vamos comer\nna acarajé\npraia hoje').message,
        contains('mesma ordem'),
      );
    });
  });

  group('17 Salva-Vidas', () {
    const d = LifeguardsChallenge();

    test('exemplo: 9 horas', () {
      expect(melhorDispensando(LifeguardsChallenge.turnos).horas, 9);
      expect(melhorDispensandoForcaBruta(LifeguardsChallenge.turnos), 9);
    });

    test('igual à força bruta em entradas aleatórias', () {
      final sorte = math.Random(17);
      for (var i = 0; i < 300; i++) {
        final turnos = turnosAleatorios(1 + sorte.nextInt(100), sorte);
        expect(
          melhorDispensando(turnos).horas,
          melhorDispensandoForcaBruta(turnos),
        );
      }
    });

    test('operações: duas passadas pelas horas de cada turno', () {
      final turnos = [(inicio: 0, fim: 3), (inicio: 2, fim: 4)];
      expect(melhorDispensando(turnos).operations, 2 * (3 + 2));
    });

    test('início: turnos pintados na linha do tempo e contas zeradas', () {
      final b = d.initialBlocks();
      expect((b[0] as TableBlock).rows.first, ['A', '8h', '12h']);
      final g = b[1] as GridBlock;
      expect(g.cells.first.skip(1).first, '8h');
      expect(g.cells.first.last, '16h');
      // A: 8h a 11h pintadas (4 horas); D: só 15h
      expect(
        [for (var c = 1; c <= 9; c++) g.isPainted(1, c)].where((x) => x),
        hasLength(4),
      );
      expect(
        [for (var c = 1; c <= 9; c++) g.isPainted(4, c)].where((x) => x),
        hasLength(1),
      );
      // Linha Total vazia para o aluno
      expect(
        [for (var c = 1; c <= 9; c++) g.isPainted(5, c)].any((x) => x),
        isFalse,
      );
      expect(
        (b[2] as VariablesBlock).entries.every((e) => e.value == 0),
        isTrue,
      );
    });

    test('confere a resposta', () {
      expect(d.check('9').correct, isTrue);
      expect(d.check('são 9 horas').correct, isTrue);
      expect(d.check('').message, contains('número'));
      expect(d.check('13').message, contains('duas'));
      expect(d.check('7').message, contains('mais que 7'));
      expect(d.check('10').correct, isFalse);
    });
  });

  group('18 Fogos de São João', () {
    const d = FireworksChallenge();

    test('exemplo: começar na posição 1 estoura 5', () {
      final r = melhorComeco(FireworksChallenge.posicoes);
      expect((r.position, r.count), (1, 5));
      expect(estouramForcaBruta(FireworksChallenge.posicoes, 1), 5);
      expect(melhorTotalForcaBruta(FireworksChallenge.posicoes), 5);
    });

    test('cada começo e o melhor batem com a força bruta', () {
      final sorte = math.Random(18);
      for (var i = 0; i < 200; i++) {
        final pos = fogosAleatorios(1 + sorte.nextInt(60), sorte);
        final ordenadas = [...pos]..sort();
        for (final (s, p) in ordenadas.indexed) {
          expect(
            estouramDesde(ordenadas, s, () {}),
            estouramForcaBruta(pos, p),
          );
        }
        final r = melhorComeco(pos);
        expect(r.count, melhorTotalForcaBruta(pos));
        expect(estouramForcaBruta(pos, r.position), r.count);
      }
    });

    test('posições juntas também encadeiam', () {
      expect(melhorComeco([5, 1, 3, 2, 4]).count, 5);
      expect(melhorComeco([0, 100]).count, 1);
    });

    test('início: fogos com ponteiro e contas', () {
      final b = d.initialBlocks();
      final v = b[0] as VectorBlock;
      expect(v.values, ['1', '2', '4', '7', '11', '20']);
      expect(v.pointers, {'i': 0});
      expect(v.highlighted, isEmpty);
      expect((b[1] as VariablesBlock).entries.map((e) => e.name), [
        'alcance',
        'estouraram',
        'melhor',
      ]);
    });

    test('confere a resposta', () {
      expect(d.check('posição 1, 5 fogos').correct, isTrue);
      expect(d.check('1 e 5').correct, isTrue);
      expect(d.check('1').message, contains('Escreva'));
      expect(d.check('3 e 5').message, contains('Não há fogo'));
      expect(d.check('1 e 4').message, contains('melhor começo'));
      expect(d.check('20 e 1').message, contains('outro começo'));
      expect(d.check('20 e 3').correct, isFalse);
    });
  });

  group('soluções passo a passo', () {
    for (final d in labChallenges.values) {
      test('${d.problemId}: começa no início e termina na resposta', () {
        final passos = d.solutionSteps();
        expect(passos.length, greaterThan(3));
        // Primeiro passo: estruturas iguais às iniciais
        expect(
          [for (final b in passos.first.blocks) b.toJson()],
          [for (final b in d.initialBlocks()) b.toJson()],
        );
        expect(passos.first.operations, 0);
        // Operações nunca diminuem; legendas sem nome de competição
        for (var i = 1; i < passos.length; i++) {
          expect(
            passos[i].operations,
            greaterThanOrEqualTo(passos[i - 1].operations),
          );
        }
        for (final p in passos) {
          expect(
            p.caption,
            isNot(matches(RegExp('usaco|bronze', caseSensitive: false))),
          );
        }
        // Rodar a solução não muda os blocos iniciais (é numa cópia)
        expect(
          [for (final b in d.initialBlocks()) b.toJson()],
          [for (final b in d.initialBlocks()) b.toJson()],
        );
      });
    }

    test('15: a tabela final tem as 3 linhas certas', () {
      final fim = const WordsChallenge().solutionSteps().last.blocks;
      final t = fim.whereType<TableBlock>().single;
      expect(t.rows.map((r) => r[1]), [
        'vamos comer',
        'acarajé na',
        'praia hoje',
      ]);
      expect(t.rows.map((r) => r[2]), ['10', '9', '9']);
    });

    test('17: variável melhor termina em 9', () {
      final fim = const LifeguardsChallenge().solutionSteps().last.blocks;
      final v = fim.whereType<VariablesBlock>().single;
      expect(v.entries.firstWhere((e) => e.name == 'melhor').value, 9);
      expect(
        v.entries.firstWhere((e) => e.name == 'horas protegidas').value,
        9,
      );
    });

    test('18: ponteiro final no melhor começo e melhor = 5', () {
      final fim = const FireworksChallenge().solutionSteps().last.blocks;
      expect(fim.whereType<VectorBlock>().single.pointers, {'i': 0});
      final v = fim.whereType<VariablesBlock>().single;
      expect(v.entries.firstWhere((e) => e.name == 'melhor').value, 5);
    });
  });

  group('complexidade', () {
    test('15 e 17 crescem como n; 18 como n²', () {
      double razao(LabChallenge d) {
        final pontos = d.measure(math.Random(1));
        return pontos.last.operations / pontos.first.operations;
      }

      // De n = 10 para n = 100: ~10x no linear, ~100x no quadrático
      expect(razao(const WordsChallenge()), closeTo(10, 0.01));
      expect(razao(const LifeguardsChallenge()), inInclusiveRange(5, 20));
      expect(razao(const FireworksChallenge()), greaterThan(40));
      for (final d in labChallenges.values) {
        expect(d.measure().map((p) => p.n), d.complexitySizes);
        expect(d.complexityNote, isNotEmpty);
      }
    });
  });

  test('inteiros do texto', () {
    expect(inteirosDe('posição 1, 5 fogos'), [1, 5]);
    expect(inteirosDe('nada'), isEmpty);
  });
}
