import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/progress_summary.dart';
import 'progress_style.dart';
import 'reveal.dart';

/// Arco semicircular que enche até [value] (0..1), com [child] no centro.
class SemicircleProgress extends StatelessWidget {
  final double value;
  final Object? trigger;

  /// Recebe a fração animada, para o número contar junto com o arco.
  final Widget Function(double animatedValue) builder;

  const SemicircleProgress({
    super.key,
    required this.value,
    required this.trigger,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return Reveal(
      trigger: trigger,
      duration: const Duration(milliseconds: 1200),
      builder: (_, t) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260),
          child: AspectRatio(
            aspectRatio: 1.75,
            child: CustomPaint(
              painter: _ArcoPainter(value * t),
              child: Align(
                alignment: const Alignment(0, 0.9),
                // Com letras grandes, o texto encolhe para caber no arco
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: builder(value * t),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcoPainter extends CustomPainter {
  final double valor;

  const _ArcoPainter(this.valor);

  @override
  void paint(Canvas canvas, Size size) {
    const espessura = 18.0;
    final raio = math.min(size.width / 2, size.height) - espessura / 2;
    final area = Rect.fromCircle(
      center: Offset(size.width / 2, size.height - espessura / 2),
      radius: raio - espessura / 2,
    );
    final pincel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = espessura
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      area,
      math.pi,
      math.pi,
      false,
      pincel..color = ProgressStyle.softBlue,
    );
    if (valor > 0) {
      canvas.drawArc(
        area,
        math.pi,
        math.pi * valor.clamp(0, 1),
        false,
        pincel..color = ProgressStyle.blue,
      );
    }
  }

  @override
  bool shouldRepaint(_ArcoPainter antigo) => antigo.valor != valor;
}

/// Barra horizontal que enche até [value] (0..1).
class AnimatedBar extends StatelessWidget {
  final double value;
  final Object? trigger;
  final Color color;
  final double height;

  const AnimatedBar({
    super.key,
    required this.value,
    required this.trigger,
    this.color = ProgressStyle.blue,
    this.height = 10,
  });

  @override
  Widget build(BuildContext context) {
    // O texto ao lado já diz o valor: a barra não precisa ser lida em voz alta
    return ExcludeSemantics(
      child: Reveal(
        trigger: trigger,
        builder: (_, t) => ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: LinearProgressIndicator(
            value: value.clamp(0, 1) * t,
            minHeight: height,
            color: color,
            backgroundColor: ProgressStyle.neutral,
          ),
        ),
      ),
    );
  }
}

/// Radar da taxa de acerto por área. Áreas sem notas ficam com o rótulo apagado. Tocar perto de um
/// vértice ou rótulo chama [onSelect]: é um atalho para a lista de áreas.
class AreaRadar extends StatelessWidget {
  final List<SkillArea> areas;
  final int? selected;
  final ValueChanged<int> onSelect;
  final Object? trigger;

  const AreaRadar({
    super.key,
    required this.areas,
    required this.selected,
    required this.onSelect,
    required this.trigger,
  });

  /// Área mais próxima do toque; nula se tocou bem no centro.
  int? _areaEm(Offset toque, Size tamanho) {
    final d = toque - tamanho.center(Offset.zero);
    if (d.distance < 12) return null;
    final volta = 2 * math.pi;
    final angulo = (math.atan2(d.dy, d.dx) + math.pi / 2 + volta) % volta;
    return (angulo / volta * areas.length).round() % areas.length;
  }

  @override
  Widget build(BuildContext context) {
    final escala = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);

    // A lista abaixo do radar oferece as mesmas áreas ao leitor de tela
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 1.25,
        child: LayoutBuilder(
          builder: (_, limites) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (toque) {
              final area = _areaEm(toque.localPosition, limites.biggest);
              if (area != null) onSelect(area);
            },
            child: Reveal(
              trigger: trigger,
              builder: (_, t) => CustomPaint(
                size: limites.biggest,
                painter: _RadarPainter(areas, selected, t, escala),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final List<SkillArea> areas;
  final int? selecionada;
  final double t;
  final TextScaler escala;

  const _RadarPainter(this.areas, this.selecionada, this.t, this.escala);

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final raio = math.min(size.width, size.height) / 2 - 34;

    Offset ponto(int i, double distancia) {
      final angulo = -math.pi / 2 + 2 * math.pi * i / areas.length;
      return centro +
          Offset(math.cos(angulo), math.sin(angulo)) * raio * distancia;
    }

    Path poligono(double Function(int i) distancia) => Path()
      ..addPolygon([
        for (var i = 0; i < areas.length; i++) ponto(i, distancia(i)),
      ], true);

    final grade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = ProgressStyle.grid;
    for (final anel in [0.25, 0.5, 0.75, 1.0]) {
      canvas.drawPath(poligono((_) => anel), grade);
    }
    for (var i = 0; i < areas.length; i++) {
      if (i == selecionada) continue;
      canvas.drawLine(centro, ponto(i, 1), grade);
    }

    final forma = poligono((i) => areas[i].accuracy * t);
    canvas.drawPath(
      forma,
      Paint()..color = ProgressStyle.blue.withValues(alpha: 0.28),
    );
    canvas.drawPath(
      forma,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..color = ProgressStyle.blue,
    );

    // O eixo escolhido fica por cima da área preenchida
    if (selecionada case final i?) {
      canvas.drawLine(
        centro,
        ponto(i, 1),
        Paint()
          ..strokeWidth = 3
          ..color = ProgressStyle.area(areas[i].key),
      );
    }

    for (final (i, area) in areas.indexed) {
      final apagada = area.attempted == 0;
      final cor = i == selecionada
          ? ProgressStyle.area(area.key)
          : apagada
          ? ProgressStyle.grid
          : ProgressStyle.blue;
      canvas.drawCircle(
        ponto(i, area.accuracy * t),
        i == selecionada ? 6 : 4,
        Paint()..color = cor,
      );

      final rotulo = TextPainter(
        text: TextSpan(
          text: area.label,
          style: ProgressStyle.strong(
            11.5,
            i == selecionada
                ? ProgressStyle.area(area.key)
                : apagada
                ? ProgressStyle.muted
                : ProgressStyle.dark,
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: escala,
      )..layout();
      // Rótulo fora do vértice, sem passar das bordas laterais
      final vertice = ponto(i, 1);
      final lado = (vertice.dx - centro.dx) / raio;
      final altura = (vertice.dy - centro.dy) / raio;
      final x = vertice.dx - rotulo.width * (1 - lado) / 2 + lado * 8;
      final y = vertice.dy - rotulo.height * (1 - altura) / 2 + altura * 8;
      rotulo.paint(
        canvas,
        Offset(x.clamp(0, math.max(0, size.width - rotulo.width)), y),
      );
      rotulo.dispose();
    }
  }

  @override
  bool shouldRepaint(_RadarPainter antigo) =>
      antigo.t != t ||
      antigo.selecionada != selecionada ||
      antigo.areas != areas ||
      antigo.escala != escala;
}

/// Linha das notas por tentativa, com a menor e a última em destaque.
class ScoreLineChart extends StatelessWidget {
  final List<ScorePoint> points;
  final Object? trigger;

  const ScoreLineChart({
    super.key,
    required this.points,
    required this.trigger,
  });

  @override
  Widget build(BuildContext context) {
    final menor = points.map((p) => p.score).reduce(math.min);
    return Semantics(
      image: true,
      label:
          'Gráfico de notas de ${points.length} tentativas. '
          'Menor nota ${formatarNota(menor)}, '
          'última nota ${formatarNota(points.last.score)}.',
      child: SizedBox(
        height: 190,
        width: double.infinity,
        child: Reveal(
          trigger: trigger,
          duration: const Duration(milliseconds: 1400),
          builder: (_, t) => CustomPaint(
            painter: _LinhaPainter(
              points,
              t,
              MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinhaPainter extends CustomPainter {
  final List<ScorePoint> pontos;
  final double t;
  final TextScaler escala;

  const _LinhaPainter(this.pontos, this.t, this.escala);

  @override
  void paint(Canvas canvas, Size size) {
    // Folga em cima e embaixo para os rótulos dos destaques
    final area = Rect.fromLTRB(30, 24, size.width - 16, size.height - 24);
    final grade = Paint()..color = ProgressStyle.border;

    for (final nota in [0, 5, 10]) {
      final y = area.bottom - area.height * nota / 10;
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), grade);
      _texto(canvas, size, '$nota', Offset(10, y), ProgressStyle.muted);
    }

    Offset posicao(int i) => Offset(
      pontos.length == 1
          ? area.center.dx
          : area.left + area.width * i / (pontos.length - 1),
      area.bottom - area.height * (pontos[i].score / 100).clamp(0, 1),
    );

    final linha = Path()..moveTo(posicao(0).dx, posicao(0).dy);
    for (var i = 1; i < pontos.length; i++) {
      linha.lineTo(posicao(i).dx, posicao(i).dy);
    }

    // A linha é revelada da esquerda para a direita
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(0, 0, area.left + (area.width + 16) * t, size.height),
    );
    if (pontos.length > 1) {
      final fundo = Path.from(linha)
        ..lineTo(area.right, area.bottom)
        ..lineTo(area.left, area.bottom)
        ..close();
      canvas.drawPath(
        fundo,
        Paint()..color = ProgressStyle.blue.withValues(alpha: 0.08),
      );
      canvas.drawPath(
        linha,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..color = ProgressStyle.blue,
      );
    }

    var menor = 0;
    for (var i = 1; i < pontos.length; i++) {
      if (pontos[i].score < pontos[menor].score) menor = i;
    }
    final ultimo = pontos.length - 1;
    if (menor != ultimo) {
      _destaque(canvas, size, posicao(menor), menor, ProgressStyle.orange);
    }
    _destaque(canvas, size, posicao(ultimo), ultimo, ProgressStyle.blue);
    canvas.restore();
  }

  void _destaque(Canvas canvas, Size size, Offset p, int i, Color cor) {
    canvas.drawCircle(p, 7, Paint()..color = Colors.white);
    canvas.drawCircle(p, 5, Paint()..color = cor);
    // Nota baixa: rótulo embaixo do ponto; senão, em cima
    final deslocamento = pontos[i].score < 50 ? 15.0 : -15.0;
    final nota = formatarNota(pontos[i].score);
    _texto(canvas, size, nota, p.translate(0, deslocamento), cor);
  }

  /// Texto centrado em [centro], sem passar das bordas laterais.
  void _texto(Canvas canvas, Size size, String texto, Offset centro, Color c) {
    final pintor = TextPainter(
      text: TextSpan(text: texto, style: ProgressStyle.strong(11, c)),
      textDirection: TextDirection.ltr,
      textScaler: escala,
    )..layout();
    final x = (centro.dx - pintor.width / 2).clamp(
      0.0,
      math.max<double>(0, size.width - pintor.width),
    );
    pintor.paint(canvas, Offset(x, centro.dy - pintor.height / 2));
    pintor.dispose();
  }

  @override
  bool shouldRepaint(_LinhaPainter antigo) =>
      antigo.t != t || antigo.pontos != pontos || antigo.escala != escala;
}
