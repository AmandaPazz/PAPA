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

/// Uma curva medida como desenhada: começa na origem e, se não é a mais
/// alta, é ampliada ([factor]) para terminar no mesmo ponto que ela.
class LabChartCurve {
  final String name;
  final Color color;

  /// Medidas reais (sem a origem).
  final List<LabComplexityPoint> measured;

  /// Quantas vezes a curva foi ampliada (1 para a mais alta).
  final double factor;

  /// Nome da outra curva no texto da ampliação ("do seu algoritmo").
  final String _daOutra;
  final bool _feminino;

  const LabChartCurve._(
    this.name,
    this.color,
    this.measured,
    this.factor,
    this._daOutra,
    this._feminino,
  );

  /// Pontos desenhados (n, operações na escala do gráfico), da origem até o
  /// canto de cima à direita.
  List<(int, double)> get drawn => [
    (0, 0),
    for (final p in measured) (p.n, p.operations * factor),
  ];

  /// Legenda: o nome e, se ampliada 1,2× ou mais, quanto e por quê.
  String get legend {
    if (factor < 1.2) return name;
    final pct = 100 / factor;
    final parte = pct >= 1 ? '${pct.round()}%' : 'menos de 1%';
    return '$name (ampliad${_feminino ? 'a' : 'o'} ${_fator(factor)}×: '
        'faz só $parte do trabalho $_daOutra)';
  }
}

/// Gráfico de crescimento comum a todo desafio e a todo lugar (solução
/// ótima e análise do aluno). Mostra a forma do crescimento com números
/// reais:
/// - x: tamanho n de 0 ao maior n; y: operações reais de 0 até um pouco
///   acima do valor da curva mais alta no maior n ([peak]).
/// - A curva mais alta fica em escala real; a outra é ampliada para terminar
///   no mesmo canto de cima à direita (e a legenda diz quanto).
/// - Referências O(n), O(n²) (e O(n³) se alguma curva precisar) vão da origem
///   até esse mesmo canto: um programa O(n) fica na diagonal, um O(n²) na
///   parábola.
class LabChartModel {
  final int nMax;

  /// Operações da curva mais alta no maior n: o canto de cima à direita.
  final int peak;
  final int top;
  final int step;

  /// Curvas medidas, a do aluno primeiro (se houver).
  final List<LabChartCurve> curves;

  /// Expoentes das referências tracejadas.
  final List<int> references;

  const LabChartModel._(
    this.nMax,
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
    final peak = math.max(optimal.last.operations, seu?.last.operations ?? 0);
    double fator(List<LabComplexityPoint> p) =>
        peak / math.max(p.last.operations, 1);
    final curves = [
      if (seu != null)
        LabChartCurve._(
          'Seu algoritmo',
          LabChartColors.student,
          seu,
          fator(seu),
          'da solução ótima',
          false,
        ),
      LabChartCurve._(
        'Solução ótima',
        LabChartColors.optimal,
        optimal,
        fator(optimal),
        seu == null ? '' : 'do seu algoritmo',
        true,
      ),
    ];
    final precisaCubo = curves.any((c) => estimarExpoente(c.measured) >= 3);
    final (top, step) = escalaDoGrafico(peak * 1.05);
    return LabChartModel._(optimal.last.n, peak, top, step, curves, [
      1,
      2,
      if (precisaCubo) 3,
    ]);
  }

  /// Marcas do eixo x: 0, ¼, ½, ¾ e o maior n.
  List<int> get xTicks => [for (var t = 0; t <= 4; t++) (nMax * t / 4).round()];

  /// Marcas do eixo y: de 0 ao topo, de [step] em [step].
  List<int> get yTicks => [for (var v = 0; v <= top; v += step) v];

  /// Valor em n da referência O(n^[e]): da origem até (nMax, peak).
  double reference(int e, num n) => peak * math.pow(n / nMax, e).toDouble();

  /// Nota mostrada quando alguma curva se afasta da sua referência.
  static const deviationNote =
      'A curva real não fica exatamente em cima da referência: o Big O olha '
      'só para a parte que mais cresce e ignora o resto.';

  /// Se alguma curva medida se afasta visivelmente da referência do seu
  /// O(...) estimado: algum ponto a mais de 1,5% da altura do gráfico.
  bool get deviates => curves.any((c) {
    final e = estimarExpoente(c.measured);
    if (e < 1) return false;
    return c.drawn.any((p) => (p.$2 - reference(e, p.$1)).abs() > 0.015 * top);
  });

  /// Totais reais no maior n ("Seu algoritmo: 21.350 operações · ...").
  String get totals => [
    for (final c in curves)
      '${c.name}: ${milhares(c.measured.last.operations)} operações',
  ].join(' · ');
}

/// O gráfico de [LabChartModel] com a linha de totais, a legenda e, se
/// alguma curva se afasta da referência, [LabChartModel.deviationNote].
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
      label: 'Gráfico de operações por tamanho n. ${m.totals}',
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
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final c in m.curves)
                _Legenda(c.legend, c.color, tracejada: false),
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

    // Referências tracejadas, da origem ao canto de cima à direita
    for (final e in m.references) {
      final caminho = Path();
      for (var i = 0; i <= _amostras; i++) {
        final n = m.nMax * i / _amostras;
        final p = ponto(n, m.reference(e, n));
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

  @override
  bool shouldRepaint(_ChartPainter antigo) =>
      antigo.m.curves.length != m.curves.length ||
      [
        for (final (i, c) in m.curves.indexed)
          identical(antigo.m.curves[i].measured, c.measured),
      ].contains(false);
}
