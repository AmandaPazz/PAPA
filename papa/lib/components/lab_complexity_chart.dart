import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/lab_challenge.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Uma curva medida do gráfico.
class LabSeries {
  final String label;
  final Color color;
  final List<LabComplexityPoint> points;

  const LabSeries(this.label, this.color, this.points);
}

/// Cores das curvas de referência O(n), O(n²) e O(n³).
const _corDaReferencia = {
  1: ProgressStyle.green,
  2: Color(0xFF7C3AED),
  3: Color(0xFFBE185D),
};

/// Operações × n: as curvas medidas e as de referência ([references], em
/// expoentes) tracejadas, ajustadas para passar pelo último ponto da
/// primeira curva.
class LabComplexityChart extends StatelessWidget {
  final List<LabSeries> series;
  final List<int> references;

  const LabComplexityChart({
    super.key,
    required this.series,
    this.references = const [1, 2],
  });

  @override
  Widget build(BuildContext context) {
    final com = series.where((s) => s.points.length >= 2).toList();
    if (com.isEmpty) return const SizedBox.shrink();
    final maior = _ChartPainter.maiorValor(com);
    return Semantics(
      container: true,
      label:
          'Gráfico de operações por tamanho n: '
          '${com.map((s) => '${s.label}, ${s.points.last.operations} '
              'operações com n ${s.points.last.n}').join('; ')}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${milhares(maior)} operações', style: ProgressStyle.text(11)),
          const SizedBox(height: 4),
          AspectRatio(
            aspectRatio: 1.5,
            child: CustomPaint(painter: _ChartPainter(com, references)),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'n = ${com.first.points.first.n}',
                style: ProgressStyle.text(11),
              ),
              Text(
                'n = ${com.first.points.last.n}',
                style: ProgressStyle.text(11),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final s in com) _Legenda(s.label, s.color, tracejada: false),
              for (final e in references)
                _Legenda(
                  'Referência ${bigO(e)}',
                  _corDaReferencia[e] ?? ProgressStyle.muted,
                  tracejada: true,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legenda extends StatelessWidget {
  final String texto;
  final Color cor;
  final bool tracejada;

  const _Legenda(this.texto, this.cor, {required this.tracejada});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: tracejada ? 2 : 4,
          decoration: BoxDecoration(
            color: cor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(texto, style: ProgressStyle.strong(12, ProgressStyle.body)),
      ],
    );
  }
}

/// Desenha o gráfico (estático: só repinta quando os dados mudam).
class _ChartPainter extends CustomPainter {
  final List<LabSeries> series;
  final List<int> references;

  _ChartPainter(this.series, this.references);

  static int maiorValor(List<LabSeries> series) => series
      .expand((s) => s.points)
      .fold(1, (m, p) => math.max(m, p.operations));

  @override
  void paint(Canvas canvas, Size tamanho) {
    final base = series.first.points;
    final nMin = base.first.n.toDouble();
    final nMax = base.last.n.toDouble();
    final yMax = maiorValor(series).toDouble();
    final ultimo = base.last;

    Offset ponto(double n, double ops) => Offset(
      (n - nMin) / (nMax - nMin) * tamanho.width,
      tamanho.height - math.min(ops / yMax, 1) * tamanho.height,
    );

    final grade = Paint()
      ..color = ProgressStyle.border
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = tamanho.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(tamanho.width, y), grade);
    }

    // Medidas primeiro (a primeira série por cima das outras); as referências
    // por cima continuam visíveis quando coincidem com uma medida
    for (final s in series.reversed) {
      final linha = Path();
      for (final (i, p) in s.points.indexed) {
        final o = ponto(p.n.toDouble(), p.operations.toDouble());
        i == 0 ? linha.moveTo(o.dx, o.dy) : linha.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(
        linha,
        Paint()
          ..color = s.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round,
      );
    }

    for (final e in references) {
      final c = ultimo.operations / math.pow(ultimo.n, e);
      final caminho = Path();
      for (var i = 0; i <= 40; i++) {
        final n = nMin + (nMax - nMin) * i / 40;
        final p = ponto(n, c * math.pow(n, e));
        i == 0 ? caminho.moveTo(p.dx, p.dy) : caminho.lineTo(p.dx, p.dy);
      }
      final tinta = Paint()
        ..color = _corDaReferencia[e] ?? ProgressStyle.muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (final metrica in caminho.computeMetrics()) {
        for (var d = 0.0; d < metrica.length; d += 10) {
          canvas.drawPath(metrica.extractPath(d, d + 6), tinta);
        }
      }
    }

    for (final s in series.reversed) {
      final bolinha = Paint()..color = s.color;
      for (final p in s.points) {
        canvas.drawCircle(
          ponto(p.n.toDouble(), p.operations.toDouble()),
          3.5,
          bolinha,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ChartPainter antigo) =>
      antigo.series != series || antigo.references != references;
}

/// Cores das curvas do aluno e da solução ótima.
abstract final class LabChartColors {
  static const student = TrailStyle.accent;
  static const optimal = ProgressStyle.blue;
}
