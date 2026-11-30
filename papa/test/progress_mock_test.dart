import 'package:flutter_test/flutter_test.dart';
import 'package:papa/mocks/progress_mock.dart';
import 'package:papa/models/problem_progress.dart';

void main() {
  // Vários horários e dias da semana, inclusive logo após a meia-noite
  for (final agora in [
    DateTime(2026, 11, 25, 15),
    DateTime(2026, 11, 22, 0, 0, 1),
    DateTime(2026, 11, 28, 23, 59),
  ]) {
    test('mock cobre todos os estados da tela em $agora', () {
      final perfil = ProgressMock.perfil(agora: agora);
      final r = perfil.summary;

      expect(perfil.initials, 'AE');
      expect(r.totalProblems, 18);
      expect(
        r.problems.map((p) => p.status).toSet(),
        ProgressStatus.values.toSet(),
      );
      expect(
        r.problems.map((p) => p.level).toSet(),
        ProgressLevel.values.toSet(),
      );
      expect(r.currentStreakDays, 6);
      expect(r.bestStreakDays, 9);
      expect(r.todayTimeSeconds, greaterThan(0));
      expect(perfil.dailyGoalMinutes, 20);

      // Calendário: os últimos 4 meses têm estudo e cobrem todos os níveis
      final dias = [
        for (var m = 0; m < 4; m++)
          ...r
              .activityOf(DateTime(agora.year, agora.month - m))
              .weeks
              .expand((semana) => semana)
              .nonNulls,
      ];
      expect(dias.map((d) => d.level).toSet(), {0, 1, 2, 3, 4});

      // Áreas: com notas, sem problemas (apagada) e destaques diferentes
      expect(r.byArea, hasLength(5));
      expect(r.byArea.any((a) => a.total == 0), isTrue);
      expect(r.highlights.strongestArea, isNotNull);
      expect(r.highlights.weakestArea, isNotNull);
      expect(
        r.highlights.weakestArea!.key,
        isNot(r.highlights.strongestArea!.key),
      );
      expect(r.byTopic.length, greaterThanOrEqualTo(3));
      expect(r.highlights.suggestedNextProblem, isNotNull);
      expect(r.scoreTimeline.any((p) => p.date.isAfter(agora)), isFalse);

      for (final p in r.problems) {
        final d = ProgressMock.detalhe(p.problemId, agora: agora);
        expect(d.attempts, hasLength(p.attempts));
        expect(d.perQuestion, isNotEmpty);
        // A melhor nota consolidada bate com o histórico
        final notas = d.attempts.map((a) => a.score).toList()..sort();
        expect(notas.lastOrNull, p.bestScore);
        // Acertos declarados batem com as respostas de cada pergunta
        expect(
          d.perQuestion.fold(0, (soma, q) => soma + q.timesCorrect),
          d.attempts.fold(0, (soma, a) => soma + a.correctCount),
        );
      }
    });
  }
}
