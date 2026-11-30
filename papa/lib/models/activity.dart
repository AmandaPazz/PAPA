/// Um quadradinho do calendário de estudo: um dia local.
class ActivityDay {
  /// Meia-noite local do dia.
  final DateTime date;

  /// Tentativas feitas nesse dia.
  final int attempts;

  /// Tempo de estudo nesse dia, em segundos.
  final int seconds;

  /// Intensidade da cor pelo tempo de estudo: 0 (sem atividade), 1 (menos de
  /// 5 min), 2 (menos de 10), 3 (menos de 15) e 4 (15 min ou mais).
  int get level => attempts == 0
      ? 0
      : switch (seconds ~/ 60) {
          < 5 => 1,
          < 10 => 2,
          < 15 => 3,
          _ => 4,
        };

  const ActivityDay({
    required this.date,
    required this.attempts,
    required this.seconds,
  });
}

/// Calendário de estudo de um mês.
class MonthActivity {
  /// Primeiro dia do mês.
  final DateTime month;

  /// Uma lista por semana, sempre com 7 posições, de domingo a sábado. As
  /// posições que caem em outro mês vêm nulas (casa vazia).
  final List<List<ActivityDay?>> weeks;

  /// Dias do mês com pelo menos uma tentativa.
  final int studiedDays;

  /// Tentativas feitas no mês.
  final int attempts;

  const MonthActivity({
    required this.month,
    required this.weeks,
    required this.studiedDays,
    required this.attempts,
  });

  /// Monta o calendário a partir da data local e da duração das tentativas.
  factory MonthActivity.of(
    DateTime month,
    Iterable<({DateTime date, int seconds})> tentativas,
  ) {
    final porDia = <int, ({int attempts, int seconds})>{};
    for (final (date: d, seconds: s) in tentativas) {
      if (d.year != month.year || d.month != month.month) continue;
      porDia.update(
        d.day,
        (n) => (attempts: n.attempts + 1, seconds: n.seconds + s),
        ifAbsent: () => (attempts: 1, seconds: s),
      );
    }

    final primeiro = DateTime(month.year, month.month);
    final ultimoDia = DateTime(month.year, month.month + 1, 0).day;
    // weekday vai de 1 (segunda) a 7 (domingo); % 7 = casas vazias no início
    final vazias = primeiro.weekday % 7;
    final semanas = ((vazias + ultimoDia) / 7).ceil();

    return MonthActivity(
      month: primeiro,
      weeks: List.unmodifiable([
        for (var s = 0; s < semanas; s++)
          List<ActivityDay?>.unmodifiable([
            for (var i = 0; i < 7; i++)
              switch (s * 7 + i - vazias + 1) {
                final dia when dia >= 1 && dia <= ultimoDia => ActivityDay(
                  date: DateTime(month.year, month.month, dia),
                  attempts: porDia[dia]?.attempts ?? 0,
                  seconds: porDia[dia]?.seconds ?? 0,
                ),
                _ => null,
              },
          ]),
      ]),
      studiedDays: porDia.length,
      attempts: porDia.values.fold(0, (soma, d) => soma + d.attempts),
    );
  }
}
