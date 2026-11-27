import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/lab_challenge.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Gráfico de operações × n com as curvas de referência n e n², ajustadas
/// para passar pelo último ponto medido.
class LabComplexityChart extends StatelessWidget {
  final List<LabComplexityPoint> points;

  const LabComplexityChart({super.key, required this.points});

  /// Cores: medido, referência n e referência n².
  static const medido = ProgressStyle.blue;
  static const linear = ProgressStyle.green;
  static const quadratico = TrailStyle.accent;

  @override
  Widget build(BuildContext context) {
    final maior = _ChartPainter.maiorValor(points);
    return Semantics(
      container: true,
      label:
          'Gráfico de operações por tamanho: '
          '${points.map((p) => 'n ${p.n}, ${p.operations}').join('; ')}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$maior operações', style: ProgressStyle.text(11)),
          const SizedBox(height: 4),
          AspectRatio(
            aspectRatio: 1.5,
            child: CustomPaint(painter: _ChartPainter(points)),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('n = ${points.first.n}', style: ProgressStyle.text(11)),
              Text('n = ${points.last.n}', style: ProgressStyle.text(11)),
            ],
          ),
          const SizedBox(height: 10),
          const Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _Legenda('Medido', medido, tracejada: false),
              _Legenda('Referência n', linear, tracejada: true),
              _Legenda('Referência n²', quadratico, tracejada: true),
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

/// Desenha o gráfico (estático: só repinta quando os pontos mudam).
class _ChartPainter extends CustomPainter {
  final List<LabComplexityPoint> points;

  _ChartPainter(this.points);

  static int maiorValor(List<LabComplexityPoint> pontos) {
    final ultimo = pontos.last.operations;
    return pontos.fold(ultimo, (m, p) => math.max(m, p.operations));
  }

  @override
  void paint(Canvas canvas, Size tamanho) {
    if (points.length < 2) return;
    final nMin = points.first.n.toDouble();
    final nMax = points.last.n.toDouble();
    final yMax = maiorValor(points).toDouble();
    final ultimo = points.last;

    Offset ponto(double n, double ops) => Offset(
      (n - nMin) / (nMax - nMin) * tamanho.width,
      tamanho.height - ops / yMax * tamanho.height,
    );

    // Grade de fundo
    final grade = Paint()
      ..color = ProgressStyle.border
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = tamanho.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(tamanho.width, y), grade);
    }

    // Referências: c·n e c·n², passando pelo último ponto medido
    void referencia(double Function(double n) f, Color cor) {
      final c = ultimo.operations / f(ultimo.n.toDouble());
      final caminho = Path();
      for (var i = 0; i <= 40; i++) {
        final n = nMin + (nMax - nMin) * i / 40;
        final p = ponto(n, c * f(n));
        i == 0 ? caminho.moveTo(p.dx, p.dy) : caminho.lineTo(p.dx, p.dy);
      }
      final tinta = Paint()
        ..color = cor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (final metrica in caminho.computeMetrics()) {
        for (var d = 0.0; d < metrica.length; d += 10) {
          canvas.drawPath(metrica.extractPath(d, d + 6), tinta);
        }
      }
    }

    // Medido
    final linha = Path();
    for (final (i, p) in points.indexed) {
      final o = ponto(p.n.toDouble(), p.operations.toDouble());
      i == 0 ? linha.moveTo(o.dx, o.dy) : linha.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      linha,
      Paint()
        ..color = LabComplexityChart.medido
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
    // Referências por cima: continuam visíveis quando coincidem com o medido
    referencia((n) => n, LabComplexityChart.linear);
    referencia((n) => n * n, LabComplexityChart.quadratico);
    final bolinha = Paint()..color = LabComplexityChart.medido;
    for (final p in points) {
      canvas.drawCircle(
        ponto(p.n.toDouble(), p.operations.toDouble()),
        4,
        bolinha,
      );
    }
  }

  @override
  bool shouldRepaint(_ChartPainter antigo) => antigo.points != points;
}

/// Folha "Testar complexidade": mede, desenha e explica.
Future<void> mostrarComplexidade(BuildContext context, LabChallenge desafio) {
  final pontos = desafio.measure();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Testar complexidade', style: ProgressStyle.title(19)),
          const SizedBox(height: 6),
          Text(
            'Geramos entradas aleatórias válidas de vários tamanhos n e '
            'contamos as operações da solução em cada uma.',
            style: ProgressStyle.text(13, ProgressStyle.body),
          ),
          const SizedBox(height: 16),
          LabComplexityChart(points: pontos),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: ProgressStyle.softBlue,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              desafio.complexityNote,
              style: ProgressStyle.strong(13.5, ProgressStyle.dark),
            ),
          ),
        ],
      ),
    ),
  );
}
