import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/lab_challenge.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Cores das curvas de referência O(n), O(n²) e O(n³).
const _corDaReferencia = {
  1: ProgressStyle.green,
  2: Color(0xFF7C3AED),
  3: Color(0xFFBE185D),
};

/// Cores das curvas do aluno e da solução ótima.
abstract final class LabChartColors {
  static const student = TrailStyle.accent;
  static const optimal = ProgressStyle.blue;
}

/// Topo e passo "redondos" do eixo y: o menor topo ≥ [maior] com 3 a 6
/// linhas de grade e passo 1, 2, 2,5 ou 5 × 10^k (no empate, o passo maior).
(int topo, int passo) escalaDoGrafico(num maior) {
  final alvo = math.max(maior, 1);
  (int, int)? melhor;
  for (var k = 0; k < 12; k++) {
    for (final m in const [10, 20, 25, 50]) {
      if (k == 0 && m == 25) continue; // 2,5 não é inteiro
      final passo = m * math.pow(10, k) ~/ 10;
      final linhas = math.max((alvo / passo).ceil(), 3);
      if (linhas > 6) continue;
      final topo = passo * linhas;
      if (melhor == null ||
          topo < melhor.$1 ||
          (topo == melhor.$1 && passo > melhor.$2)) {
        melhor = (topo, passo);
      }
    }
  }
  return melhor!;
}

/// "30" para fatores grandes, "2,5" para pequenos.
String _fator(double f) =>
    f >= 10 ? '${f.round()}' : f.toStringAsFixed(1).replaceAll('.', ',');

/// Uma curva medida, desenhada em escala real.
class LabChartCurve {
  final String name;
  final Color color;

  /// Medidas reais, do menor ao maior n.
  final List<LabComplexityPoint> measured;

  const LabChartCurve._(this.name, this.color, this.measured);

  /// Pontos desenhados (n, operações reais).
  List<(int, double)> get drawn => [
    for (final p in measured) (p.n, p.operations.toDouble()),
  ];
}

/// Gráfico de crescimento comum a todo desafio e a todo lugar (solução
/// ótima e análise do aluno), em números reais:
/// - x: tamanho n de 0 ao maior n; y: operações reais, de 0 até um pouco
///   acima da maior medida (do aluno ou da ótima). Nada é ampliado.
/// - Referências O(n), O(n²) (e O(n³) se alguma curva precisar) saem do
///   primeiro ponto medido da solução ótima e crescem dali: com n 10× maior,
///   O(n) fica 10× maior e O(n²) 100×. A que passa do topo é cortada na
///   borda com a marca "continua subindo" ([exitN]).
class LabChartModel {
  final int nMax;

  /// Primeiro ponto medido da solução ótima: onde as referências começam.
  final int startN;
  final double startOps;

  /// Maior medida de todas as curvas.
  final int peak;
  final int top;
  final int step;

  /// Curvas medidas, a do aluno primeiro (se houver).
  final List<LabChartCurve> curves;

  /// Expoentes das referências tracejadas.
  final List<int> references;

  const LabChartModel._(
    this.nMax,
    this.startN,
    this.startOps,
    this.peak,
    this.top,
    this.step,
    this.curves,
    this.references,
  );

  factory LabChartModel.of(
    List<LabComplexityPoint> optimal, [
    List<LabComplexityPoint>? student,
  ]) {
    final seu = student != null && student.length >= 2 ? student : null;
    final peak = [
      ...optimal,
      ...?seu,
    ].map((p) => p.operations).reduce(math.max);
    final curves = [
      if (seu != null)
        LabChartCurve._('Seu algoritmo', LabChartColors.student, seu),
      LabChartCurve._('Solução ótima', LabChartColors.optimal, optimal),
    ];
    final precisaCubo = curves.any((c) => estimarExpoente(c.measured) >= 3);
    final (top, step) = escalaDoGrafico(peak * 1.05);
    return LabChartModel._(
      optimal.last.n,
      optimal.first.n,
      math.max(optimal.first.operations, 1).toDouble(),
      peak,
      top,
      step,
      curves,
      [1, 2, if (precisaCubo) 3],
    );
  }

  /// Marcas do eixo x: 0, ¼, ½, ¾ e o maior n.
  List<int> get xTicks => [for (var t = 0; t <= 4; t++) (nMax * t / 4).round()];

  /// Marcas do eixo y: de 0 ao topo, de [step] em [step].
  List<int> get yTicks => [for (var v = 0; v <= top; v += step) v];

  /// Valor em n da referência O(n^[e]): parte de ([startN], [startOps]).
  double reference(int e, num n) =>
      startOps * math.pow(n / startN, e).toDouble();

  /// n em que a referência O(n^[e]) chega ao topo, ou null se ela cabe
  /// inteira no gráfico.
  double? exitN(int e) => reference(e, nMax) <= top
      ? null
      : startN * math.pow(top / startOps, 1 / e).toDouble();

  /// O aluno faz quantas vezes as operações da ótima no maior n (null sem
  /// aluno).
  double? get ratio => curves.length < 2
      ? null
      : curves.first.measured.last.operations /
            math.max(curves.last.measured.last.operations, 1);

  /// Frase para quando a curva do aluno sobe muito mais que a ótima.
  static const slowNote =
      'A solução ótima quase não sobe: ela cresce muito mais devagar.';

  /// Mostra [slowNote]: o aluno faz 3× ou mais operações.
  bool get showsSlowNote => (ratio ?? 0) >= 3;

  /// Nota mostrada quando a solução ótima se afasta da sua referência.
  static const deviationNote =
      'A curva da solução ótima não fica exatamente em cima da referência '
      'do seu Big O: o Big O olha só para a parte que mais cresce e ignora '
      'o resto.';

  /// Se a solução ótima se afasta visivelmente da referência do seu O(...)
  /// estimado: algum ponto visível a mais de 1,5% da altura do gráfico.
  bool get deviates {
    final otima = curves.last;
    final e = estimarExpoente(otima.measured);
    if (e < 1) return false;
    return otima.drawn.any((p) {
      final ref = reference(e, p.$1);
      return ref <= top && (p.$2 - ref).abs() > 0.015 * top;
    });
  }

  /// Totais reais no maior n ("Seu algoritmo: 21.350 operações · ... ·
  /// ≈ 30x mais").
  String get totals => [
    for (final c in curves)
      '${c.name}: ${milhares(c.measured.last.operations)} operações',
    if ((ratio ?? 0) >= 1.2) '≈ ${_fator(ratio!)}x mais',
  ].join(' · ');
}

/// O gráfico de [LabChartModel] com a linha de totais, a legenda e, quando
/// valem, [LabChartModel.slowNote] e [LabChartModel.deviationNote].
class LabComplexityChart extends StatelessWidget {
  final List<LabComplexityPoint> optimal;
  final List<LabComplexityPoint>? student;

  const LabComplexityChart({super.key, required this.optimal, this.student});

  LabChartModel get model => LabChartModel.of(optimal, student);

  @override
  Widget build(BuildContext context) {
    if (optimal.length < 2) return const SizedBox.shrink();
    final m = model;
    return Semantics(
      container: true,
      label:
          'Gráfico de operações por tamanho n. ${m.totals}'
          '${m.showsSlowNote ? '. ${LabChartModel.slowNote}' : ''}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Operações × tamanho n', style: ProgressStyle.text(11)),
          const SizedBox(height: 12),
          AspectRatio(
            aspectRatio: 1.3,
            child: CustomPaint(painter: _ChartPainter(m)),
          ),
          const SizedBox(height: 8),
          Text(
            'Em n = ${m.nMax}: ${m.totals}',
            style: ProgressStyle.strong(12, ProgressStyle.dark),
          ),
          if (m.showsSlowNote) ...[
            const SizedBox(height: 4),
            Text(LabChartModel.slowNote, style: ProgressStyle.text(12)),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final c in m.curves)
                _Legenda(c.name, c.color, tracejada: false),
              for (final e in m.references)
                _Legenda(
                  'Referência ${bigO(e)}',
                  _corDaReferencia[e] ?? ProgressStyle.muted,
                  tracejada: true,
                ),
            ],
          ),
          if (m.deviates) ...[
            const SizedBox(height: 8),
            Text(LabChartModel.deviationNote, style: ProgressStyle.text(12)),
          ],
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
        Flexible(
          child: Text(
            texto,
            style: ProgressStyle.strong(12, ProgressStyle.body),
          ),
        ),
      ],
    );
  }
}

/// Desenha o gráfico (estático: só repinta quando os dados mudam).
class _ChartPainter extends CustomPainter {
  final LabChartModel m;

  _ChartPainter(this.m);

  static const _margemBaixo = 20.0;
  static const _margemTopo = 8.0;
  static const _amostras = 40;

  static TextPainter _rotulo(String s) => TextPainter(
    text: TextSpan(text: s, style: ProgressStyle.text(10)),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size tamanho) {
    final rotulosY = [for (final v in m.yTicks) (v, _rotulo(milhares(v)))];
    final margemEsq = rotulosY.last.$2.width + 8;
    final area = Rect.fromLTRB(
      margemEsq,
      _margemTopo,
      tamanho.width - 12,
      tamanho.height - _margemBaixo,
    );

    Offset ponto(num n, num ops) => Offset(
      area.left + n / m.nMax * area.width,
      area.bottom - ops / m.top * area.height,
    );

    final grade = Paint()
      ..color = ProgressStyle.border
      ..strokeWidth = 1;
    for (final (v, tp) in rotulosY) {
      final y = ponto(0, v).dy;
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), grade);
      tp.paint(canvas, Offset(area.left - 6 - tp.width, y - tp.height / 2));
      tp.dispose();
    }
    for (final n in m.xTicks) {
      final tp = _rotulo(n == m.nMax ? 'n = $n' : '$n');
      final x = ponto(n, 0).dx - tp.width / 2;
      tp.paint(
        canvas,
        Offset(
          x.clamp(area.left - 6, tamanho.width - tp.width),
          area.bottom + 5,
        ),
      );
      tp.dispose();
    }

    // Referências tracejadas: saem do primeiro ponto da ótima e, se passam
    // do topo, param na borda com a marca "continua subindo"
    var saidas = 0;
    for (final e in m.references) {
      final cor = _corDaReferencia[e] ?? ProgressStyle.muted;
      final saida = m.exitN(e);
      final fimN = saida ?? m.nMax.toDouble();
      final caminho = Path();
      for (var i = 0; i <= _amostras; i++) {
        final n = m.startN + (fimN - m.startN) * i / _amostras;
        final p = ponto(n, math.min(m.reference(e, n), m.top.toDouble()));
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
      if (saida != null) {
        _continuaSubindo(canvas, ponto(saida, m.top), cor, area, saidas++);
      }
    }

    // Ótima embaixo, a do aluno por cima (fica visível quando coincidem)
    for (final c in m.curves.reversed) {
      final linha = Path();
      for (final (i, (n, y)) in c.drawn.indexed) {
        final o = ponto(n, y);
        i == 0 ? linha.moveTo(o.dx, o.dy) : linha.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(
        linha,
        Paint()
          ..color = c.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round,
      );
      final bolinha = Paint()..color = c.color;
      for (final (n, y) in c.drawn.skip(1)) {
        canvas.drawCircle(ponto(n, y), 3.5, bolinha);
      }
    }
  }

  /// Seta para cima na borda e o texto "continua subindo" ao lado; com mais
  /// de uma referência cortada, os textos descem um pouco cada.
  void _continuaSubindo(
    Canvas canvas,
    Offset borda,
    Color cor,
    Rect area,
    int ordem,
  ) {
    final seta = Path()
      ..moveTo(borda.dx, borda.dy - 4)
      ..lineTo(borda.dx - 5, borda.dy + 4)
      ..lineTo(borda.dx + 5, borda.dy + 4)
      ..close();
    canvas.drawPath(seta, Paint()..color = cor);
    final tp = TextPainter(
      text: TextSpan(
        text: 'continua subindo',
        style: ProgressStyle.strong(9.5, cor),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // À direita da seta se couber; senão, à esquerda
    final x = borda.dx + 8 + tp.width <= area.right
        ? borda.dx + 8
        : borda.dx - 8 - tp.width;
    tp.paint(canvas, Offset(x, borda.dy + 2 + ordem * (tp.height + 2)));
    tp.dispose();
  }

  @override
  bool shouldRepaint(_ChartPainter antigo) =>
      antigo.m.curves.length != m.curves.length ||
      [
        for (final (i, c) in m.curves.indexed)
          identical(antigo.m.curves[i].measured, c.measured),
      ].contains(false);
}
