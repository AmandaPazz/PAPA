import 'package:flutter/material.dart';

import '../models/lab_challenge.dart';
import 'lab_complexity_chart.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Cor e ícone de cada veredito.
(Color, IconData) visualDoVeredito(LabVerdictKind k) => switch (k) {
  LabVerdictKind.accepted => (ProgressStyle.green, Icons.check_circle_rounded),
  LabVerdictKind.wrongAnswer => (TrailStyle.accent, Icons.cancel_rounded),
  LabVerdictKind.timeLimit => (ProgressStyle.red, Icons.timer_off_rounded),
  LabVerdictKind.runtimeError => (ProgressStyle.red, Icons.error_rounded),
};

/// Resultado de "Analisar meu algoritmo", como num juiz de programação.
class LabVerdictCard extends StatelessWidget {
  final LabVerdict verdict;
  final LabChallenge challenge;

  const LabVerdictCard({
    super.key,
    required this.verdict,
    required this.challenge,
  });

  @override
  Widget build(BuildContext context) {
    final v = verdict;
    final (cor, icone) = visualDoVeredito(v.kind);
    return Semantics(
      container: true,
      liveRegion: true,
      child: LabCard(
        borderColor: cor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icone, color: cor, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    v.kind.label,
                    style: ProgressStyle.title(18, cor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...switch (v.kind) {
              LabVerdictKind.accepted => _aceito(v),
              LabVerdictKind.wrongAnswer => [
                _Linha('Menor caso que falhou (n = ${v.n})', v.input!),
                _Linha('Esperado', v.expected!),
                _Linha('Seu algoritmo deu', v.obtained!),
              ],
              LabVerdictKind.timeLimit => [
                _Linha('No caso com n = ${v.n}', v.input!),
                Text(
                  v.message!,
                  style: ProgressStyle.text(13, ProgressStyle.dark),
                ),
              ],
              LabVerdictKind.runtimeError => [
                _Linha('No caso com n = ${v.n}', v.input!),
                _Linha('O que aconteceu', v.message!),
                Text(
                  'O bloco com o problema está marcado em vermelho.',
                  style: ProgressStyle.text(12.5),
                ),
              ],
            },
          ],
        ),
      ),
    );
  }

  List<Widget> _aceito(LabVerdict v) {
    final seu = v.exponent!;
    final otimo = v.optimalExponent;
    return [
      Text(
        'Passou no exemplo e em todos os casos escondidos.',
        style: ProgressStyle.text(13, ProgressStyle.dark),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          TrailTag(
            text: 'Seu algoritmo: ${bigO(seu)}',
            color: LabChartColors.student,
          ),
          TrailTag(
            text: 'Solução ótima: ${bigO(otimo)}',
            color: LabChartColors.optimal,
          ),
        ],
      ),
      const SizedBox(height: 12),
      LabComplexityChart(
        series: [
          LabSeries('Seu algoritmo', LabChartColors.student, v.points),
          LabSeries('Solução ótima', LabChartColors.optimal, v.optimalPoints),
        ],
        references: {1, 2, if (seu >= 3) 3}.toList(),
      ),
      const SizedBox(height: 12),
      _Nota(
        titulo: v.optimal ? 'Igual à solução ótima!' : 'Dá para fazer melhor',
        texto: v.optimal
            ? explicarBigO(seu)
            : '${explicarBigO(seu)} '
                  '${challenge.slowerHint}',
        cor: v.optimal ? ProgressStyle.green : TrailStyle.accent,
      ),
    ];
  }
}

class _Linha extends StatelessWidget {
  final String titulo;
  final String texto;

  const _Linha(this.titulo, this.texto);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: ProgressStyle.strong(12, ProgressStyle.muted)),
          const SizedBox(height: 2),
          Text(texto, style: ProgressStyle.text(13.5, ProgressStyle.dark)),
        ],
      ),
    );
  }
}

/// Caixa colorida com título e explicação.
class _Nota extends StatelessWidget {
  final String titulo;
  final String texto;
  final Color cor;

  const _Nota({required this.titulo, required this.texto, required this.cor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TrailStyle.tint(cor),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: ProgressStyle.title(14, TrailStyle.ink(cor))),
          const SizedBox(height: 4),
          Text(texto, style: ProgressStyle.text(13, ProgressStyle.dark)),
        ],
      ),
    );
  }
}
