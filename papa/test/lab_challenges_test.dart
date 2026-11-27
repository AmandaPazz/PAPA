import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:papa/models/lab_challenge.dart';
import 'package:papa/models/lab_challenge_fireworks.dart';
import 'package:papa/models/lab_challenge_lifeguards.dart';
import 'package:papa/models/lab_challenge_words.dart';
import 'package:papa/models/lab_challenges.dart';
import 'package:papa/models/lab_machine.dart';
import 'package:papa/models/lab_program.dart';

void main() {
  group('15 Processador de Palavras', () {
    const d = WordsChallenge();

    test('exemplo: 3 linhas, a primeira com exatamente K letras', () {
      final r = organizarPalavras(WordsChallenge.palavras, 10);
      expect(r.lines, ['vamos comer', 'acarajé na', 'praia hoje']);
      expect(r.operations, 6);
      expect(d.describeOutput(d.expected(d.example)), contains('3 linhas'));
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

    test('estruturas: palavras, K e as linhas do texto', () {
      final w = d.world(d.example);
      expect(w.vectors['palavras'], WordsChallenge.palavras);
      expect(w.variables, {'K': 10, 'letras': 0});
      expect(w.lines, isTrue);
    });
  });

  group('17 Salva-Vidas', () {
    const d = LifeguardsChallenge();

    test('exemplo: 9 horas', () {
      expect(melhorDispensando(LifeguardsChallenge.turnos).horas, 9);
      expect(melhorDispensandoForcaBruta(LifeguardsChallenge.turnos), 9);
      expect(d.describeOutput(d.expected(d.example)), '9 horas');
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

    test('estruturas: início, fim, contagem e a linha do tempo', () {
      final w = d.world(d.example);
      expect(w.vectors['inicio'], [8, 10, 13, 15]);
      expect(w.vectors['fim'], [12, 14, 17, 16]);
      expect(w.vectors['contagem'], List.filled(24, 0));
      expect(w.markSizes, {'horas': 24});
    });
  });

  group('18 Fogos de São João', () {
    const d = FireworksChallenge();

    test('exemplo: começar na posição 1 estoura 5', () {
      final r = melhorComeco(FireworksChallenge.posicoes);
      expect((r.position, r.count), (1, 5));
      expect(estouramForcaBruta(FireworksChallenge.posicoes, 1), 5);
      expect(melhorTotalForcaBruta(FireworksChallenge.posicoes), 5);
      expect(d.describeOutput(d.expected(d.example)), '5 fogos');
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

    test('estruturas: posições em ordem, marcáveis', () {
      final w = d.world(d.example);
      expect(w.vectors['pos'], [1, 2, 4, 7, 11, 20]);
      expect(w.markSizes, {'pos': 6});
    });
  });

  group('casos escondidos', () {
    for (final d in labChallenges.values) {
      test('${d.problemId}: válidos, até n = 100, com casos grandes', () {
        final r = math.Random(1);
        final grandes = [for (final n in d.scalingSizes) d.scalingInput(n, r)];
        for (final e in [d.example, ...d.edgeInputs(), ...grandes]) {
          expect(d.sizeOf(e), inInclusiveRange(1, 100));
          // A resposta de referência existe e a descrição é legível
          expect(d.describeOutput(d.expected(e)), isNotEmpty);
          expect(d.describeInput(e), isNotEmpty);
        }
        expect(grandes.map(d.sizeOf), d.scalingSizes);
      });
    }

    test('18: casos grandes com fogos juntos (reação longa)', () {
      const d = FireworksChallenge();
      final pos = d.scalingInput(100, math.Random(2)) as List<int>;
      expect(pos, [...pos]..sort());
      expect(pos.toSet(), hasLength(100));
      expect(melhorComeco(pos).count, greaterThan(50));
    });
  });

  test('nenhum texto cita competições', () {
    final proibido = RegExp('usaco|bronze', caseSensitive: false);
    for (final d in labChallenges.values) {
      for (final t in [d.goal, d.outputHint, d.bigONote, d.slowerHint]) {
        expect(t, isNot(matches(proibido)));
      }
    }
  });

  test('palavras do programa ótimo rodam no exemplo e dão 3 linhas', () {
    const d = WordsChallenge();
    final m = LabMachine(d.world(d.example), d.optimalProgram())..run(1000);
    expect(d.output(m), ['vamos comer', 'acarajé na', 'praia hoje']);
    expect(todosOsBlocos(d.optimalProgram()).length, 7);
    expect(explicarBigO(d.optimalExponent), startsWith('O(n)'));
  });
}
