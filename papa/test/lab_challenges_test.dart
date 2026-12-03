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
    const challenge = WordsChallenge();

    test('example: 3 lines, first with exactly K letters', () {
      final r = arrangeWords(WordsChallenge.sampleWords, 10);
      expect(r.lines, ['vamos comer', 'acarajé na', 'praia hoje']);
      expect(r.operations, 6);
      expect(
        challenge.describeOutput(challenge.expected(challenge.example)),
        contains('3 linhas'),
      );
    });

    test('matches brute force on random inputs', () {
      final random = math.Random(15);
      for (var i = 0; i < 300; i++) {
        final input = randomWords(1 + random.nextInt(100), random);
        expect(
          arrangeWords(input.words, input.k).lines,
          bruteForceArrangeWords(input.words, input.k),
        );
      }
    });

    test('world: palavras, K, and text lines', () {
      final w = challenge.world(challenge.example);
      expect(w.vectors['palavras'], WordsChallenge.sampleWords);
      expect(w.variables, {'K': 10, 'letras': 0});
      expect(w.lines, isTrue);
    });
  });

  group('17 Salva-Vidas', () {
    const challenge = LifeguardsChallenge();

    test('example: 9 hours', () {
      expect(
        bestCoveredDismissingOne(LifeguardsChallenge.sampleShifts).hours,
        9,
      );
      expect(bruteForceBestSkippingOne(LifeguardsChallenge.sampleShifts), 9);
      expect(
        challenge.describeOutput(challenge.expected(challenge.example)),
        '9 horas',
      );
    });

    test('matches brute force on random inputs', () {
      final random = math.Random(17);
      for (var i = 0; i < 300; i++) {
        final shifts = randomShifts(1 + random.nextInt(100), random);
        expect(
          bestCoveredDismissingOne(shifts).hours,
          bruteForceBestSkippingOne(shifts),
        );
      }
    });

    test('operations: two passes over each shift hours', () {
      final shifts = [(start: 0, end: 3), (start: 2, end: 4)];
      expect(bestCoveredDismissingOne(shifts).operations, 2 * (3 + 2));
    });

    test('world: inicio, fim, contagem, and horas timeline', () {
      final w = challenge.world(challenge.example);
      expect(w.vectors['inicio'], [8, 10, 13, 15]);
      expect(w.vectors['fim'], [12, 14, 17, 16]);
      expect(w.vectors['contagem'], List.filled(24, 0));
      expect(w.markSizes, {'horas': 24});
    });
  });

  group('18 Fogos de São João', () {
    const challenge = FireworksChallenge();

    test('example: starting at position 1 explodes 5', () {
      final r = findBestStart(FireworksChallenge.samplePositions);
      expect((r.position, r.count), (1, 5));
      expect(bruteForceExplosionsFrom(FireworksChallenge.samplePositions, 1), 5);
      expect(bruteForceBestTotal(FireworksChallenge.samplePositions), 5);
      expect(
        challenge.describeOutput(challenge.expected(challenge.example)),
        '5 fogos',
      );
    });

    test('every start and the best start match brute force', () {
      final random = math.Random(18);
      for (var i = 0; i < 200; i++) {
        final pos = randomFireworks(1 + random.nextInt(60), random);
        final sorted = [...pos]..sort();
        for (final (s, p) in sorted.indexed) {
          expect(
            countExplosionsFrom(sorted, s, () {}),
            bruteForceExplosionsFrom(pos, p),
          );
        }
        final r = findBestStart(pos);
        expect(r.count, bruteForceBestTotal(pos));
        expect(bruteForceExplosionsFrom(pos, r.position), r.count);
      }
    });

    test('adjacent positions chain together', () {
      expect(findBestStart([5, 1, 3, 2, 4]).count, 5);
      expect(findBestStart([0, 100]).count, 1);
    });

    test('world: sorted positions and markable pos target', () {
      final w = challenge.world(challenge.example);
      expect(w.vectors['pos'], [1, 2, 4, 7, 11, 20]);
      expect(w.markSizes, {'pos': 6});
    });
  });

  group('hidden test cases', () {
    for (final c in labChallenges.values) {
      test('${c.problemId}: valid, up to n = 100, with large cases', () {
        final random = math.Random(1);
        final large = [for (final n in c.scalingSizes) c.scalingInput(n, random)];
        for (final input in [c.example, ...c.edgeInputs(), ...large]) {
          expect(c.sizeOf(input), inInclusiveRange(1, 100));
          expect(c.describeOutput(c.expected(input)), isNotEmpty);
          expect(c.describeInput(input), isNotEmpty);
        }
        expect(large.map(c.sizeOf), c.scalingSizes);
      });
    }

    test('18: large dense firework cases (long chain reaction)', () {
      const c = FireworksChallenge();
      final pos = c.scalingInput(100, math.Random(2)) as List<int>;
      expect(pos, [...pos]..sort());
      expect(pos.toSet(), hasLength(100));
      expect(findBestStart(pos).count, greaterThan(50));
    });
  });

  test('no text mentions competitions', () {
    final forbidden = RegExp('usaco|bronze', caseSensitive: false);
    for (final c in labChallenges.values) {
      for (final text in [c.goal, c.outputHint, c.bigONote, c.slowerHint]) {
        expect(text, isNot(matches(forbidden)));
      }
    }
  });

  test('words optimal program runs on example and yields 3 lines', () {
    const c = WordsChallenge();
    final m = LabMachine(c.world(c.example), c.optimalProgram())..run(1000);
    expect(c.output(m), ['vamos comer', 'acarajé na', 'praia hoje']);
    expect(allBlocks(c.optimalProgram()).length, 7);
    expect(explainBigO(c.optimalExponent), startsWith('O(n)'));
  });
}
