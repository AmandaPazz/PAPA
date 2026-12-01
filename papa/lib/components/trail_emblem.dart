import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/trail.dart';
import 'progress_style.dart';
import 'reveal.dart';

/// Emblema da trilha: objeto isométrico "3D desenhado" (bandeira, escada, lupa
/// ou lâmpada) em faces chapadas e saturadas, com um brilho branco. Fechada,
/// fica cinza com um cadeado; concluída, ganha um visto verde.
class TrailEmblem extends StatelessWidget {
  final Trail trail;
  final double size;
  final bool locked;

  /// Mostra o cadeado quando [locked] (a animação de liberar desenha o dela).
  final bool lockBadge;

  /// Trilha concluída: um visto verde no canto.
  final bool done;

  const TrailEmblem({
    super.key,
    required this.trail,
    this.size = 64,
    this.locked = false,
    this.lockBadge = true,
    this.done = false,
  });

  /// Cadeado no canto do emblema de lado [size].
  static Widget badge(double size) => Container(
    padding: EdgeInsets.all(size * 0.06),
    decoration: BoxDecoration(
      color: ProgressStyle.dark,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: size * 0.03),
    ),
    child: Icon(Icons.lock_rounded, size: size * 0.2, color: Colors.white),
  );

  /// Tira a cor e clareia um pouco (trilha fechada).
  static const _cinza = ColorFilter.matrix([
    0.25, 0.6, 0.15, 0, 40, //
    0.25, 0.6, 0.15, 0, 44, //
    0.25, 0.6, 0.15, 0, 52, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    Widget desenho = CustomPaint(painter: _EmblemaPainter(trail.symbol));
    if (locked) desenho = ColorFiltered(colorFilter: _cinza, child: desenho);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: desenho),
            if (locked && lockBadge)
              Positioned(
                right: -size * 0.08,
                bottom: -size * 0.08,
                child: badge(size),
              ),
            if (done && !locked)
              Positioned(
                right: -size * 0.08,
                bottom: -size * 0.08,
                child: Container(
                  padding: EdgeInsets.all(size * 0.06),
                  decoration: BoxDecoration(
                    color: ProgressStyle.green,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: size * 0.03),
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: size * 0.2,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Cores de um bloco: cada face com o seu tom chapado.
class _Faces {
  final Color top;
  final Color left;
  final Color right;

  const _Faces(this.top, this.left, this.right);
}

/// Desenho isométrico sem contorno: o objeto ocupa de 0 a 1 em x e y no chão,
/// [u] é o tamanho dessa unidade em pixels.
class _Iso {
  final Canvas canvas;
  final double u;
  final Offset origem;
  final _tinta = Paint();

  _Iso(this.canvas, this.u, this.origem);

  /// Ponto na tela de ([x], [y]) no chão, a uma altura [z].
  Offset p(double x, double y, [double z = 0]) =>
      origem + Offset((x - y) * 0.866 * u, ((x + y) * 0.5 - z) * u);

  void face(List<Offset> pontos, Color cor) =>
      canvas.drawPath(Path()..addPolygon(pontos, true), _tinta..color = cor);

  /// Prisma reto sobre a base convexa [base] (sentido horário no chão), de
  /// [z] até [z] + [h]. Só as faces viradas para quem olha.
  void prisma(List<Offset> base, double z, double h, _Faces f) {
    for (var i = 0; i < base.length; i++) {
      final a = base[i];
      final b = base[(i + 1) % base.length];
      final normal = Offset(b.dy - a.dy, a.dx - b.dx);
      if (normal.dx + normal.dy <= 0.0001) continue;
      face([
        p(a.dx, a.dy, z),
        p(b.dx, b.dy, z),
        p(b.dx, b.dy, z + h),
        p(a.dx, a.dy, z + h),
      ], normal.dy > normal.dx ? f.left : f.right);
    }
    face([for (final v in base) p(v.dx, v.dy, z + h)], f.top);
  }

  /// Caixa alinhada aos eixos.
  void caixa(
    double x,
    double y,
    double l,
    double d,
    double z,
    double h,
    _Faces f,
  ) => prisma(
    [Offset(x, y), Offset(x + l, y), Offset(x + l, y + d), Offset(x, y + d)],
    z,
    h,
    f,
  );

  /// Elipse do círculo de raio [r] em ([x], [y]) na altura [z].
  Rect circulo(double x, double y, double r, double z) => Rect.fromCenter(
    center: p(x, y, z),
    width: r * 2.449 * u,
    height: r * 1.414 * u,
  );

  /// Cilindro em pé: lado esquerdo e direito em tons diferentes.
  void cilindro(double x, double y, double r, double z, double h, _Faces f) {
    final baixo = circulo(x, y, r, z);
    final cima = circulo(x, y, r, z + h);
    final lado = Path()
      ..moveTo(cima.left, cima.center.dy)
      ..lineTo(baixo.left, baixo.center.dy)
      ..arcTo(baixo, math.pi, -math.pi, false)
      ..lineTo(cima.right, cima.center.dy)
      ..close();
    canvas
      ..drawPath(lado, _tinta..color = f.left)
      ..save()
      ..clipPath(lado)
      ..drawRect(
        Rect.fromLTRB(cima.center.dx, cima.top, baixo.right, baixo.bottom),
        _tinta..color = f.right,
      )
      ..restore()
      ..drawOval(cima, _tinta..color = f.top);
  }

  /// Desenha [desenho] num plano vertical em y = [y]: o canvas recebe
  /// coordenadas (a ao longo de x, b para cima) já em perspectiva.
  void plano(double y, void Function(Canvas canvas) desenho) {
    canvas
      ..save()
      ..transform(
        Float64List.fromList([
          0.866 * u, 0.5 * u, 0, 0, //
          0, -u, 0, 0, //
          0, 0, 1, 0, //
          origem.dx - 0.866 * u * y, origem.dy + 0.5 * u * y, 0, 1, //
        ]),
      );
    desenho(canvas);
    canvas.restore();
  }

  /// Brilho branco de quatro pontas, com um ponto ao lado.
  void brilho(Offset c, double r) {
    final k = r * 0.22;
    canvas
      ..drawPath(
        Path()
          ..moveTo(c.dx, c.dy - r)
          ..quadraticBezierTo(c.dx + k, c.dy - k, c.dx + r, c.dy)
          ..quadraticBezierTo(c.dx + k, c.dy + k, c.dx, c.dy + r)
          ..quadraticBezierTo(c.dx - k, c.dy + k, c.dx - r, c.dy)
          ..quadraticBezierTo(c.dx - k, c.dy - k, c.dx, c.dy - r),
        _tinta..color = Colors.white,
      )
      ..drawCircle(c + Offset(r * 1.1, -r * 0.9), r * 0.18, _tinta);
  }
}

/// Objeto isométrico "3D desenhado" da trilha: faces chapadas em tons
/// saturados, sem contorno nem sombra, com um brilho branco.
class _EmblemaPainter extends CustomPainter {
  final TrailSymbol simbolo;

  _EmblemaPainter(this.simbolo);

  // Tons das faces (topo, esquerda, direita)
  static const _azul = _Faces(
    Color(0xFF4F86FF),
    Color(0xFF0047FF),
    Color(0xFF0034C2),
  );
  static const _marinho = _Faces(
    Color(0xFF3B4C74),
    Color(0xFF14213D),
    Color(0xFF0B1328),
  );
  static const _laranja = _Faces(
    Color(0xFFFFA866),
    Color(0xFFFF6A13),
    Color(0xFFD94A00),
  );
  static const _amarelo = _Faces(
    Color(0xFFFFE066),
    Color(0xFFFFC21A),
    Color(0xFFF29900),
  );
  static const _roxo = _Faces(
    Color(0xFFFFD23F),
    Color(0xFF8B5CF6),
    Color(0xFF6527D9),
  );
  static const _rosa = _Faces(
    Color(0xFFFF7EB6),
    Color(0xFFEC4899),
    Color(0xFFBE185D),
  );
  static const _cinza = _Faces(
    Color(0xFFE2E8F0),
    Color(0xFFB4BFCE),
    Color(0xFF8592A6),
  );
  static const _verdeAgua = _Faces(
    Color(0xFF2DD4BF),
    Color(0xFF0E9488),
    Color(0xFF0E7490),
  );

  @override
  void paint(Canvas canvas, Size tamanho) {
    final u = math.min(tamanho.width, tamanho.height) / 1.75;
    final iso = _Iso(
      canvas,
      u,
      Offset(tamanho.width / 2, tamanho.height * 0.04 + 0.86 * u),
    );
    switch (simbolo) {
      case TrailSymbol.flag:
        _bandeira(iso);
      case TrailSymbol.stairs:
        _escada(iso);
      case TrailSymbol.search:
        _lupa(iso);
      case TrailSymbol.bulb:
        _lampada(iso);
    }
  }

  /// Bloco azul, mastro marinho, pano laranja grosso e bola amarela.
  void _bandeira(_Iso iso) {
    iso
      ..caixa(0.16, 0.16, 0.62, 0.62, 0, 0.26, _azul)
      ..caixa(0.36, 0.4, 0.13, 0.13, 0.26, 0.88, _marinho)
      ..caixa(0.49, 0.42, 0.46, 0.09, 0.72, 0.4, _laranja);
    final bola = iso.p(0.425, 0.465, 1.2);
    iso.canvas
      ..drawCircle(bola, iso.u * 0.1, iso._tinta..color = _amarelo.right)
      ..drawCircle(
        bola - Offset(iso.u * 0.025, iso.u * 0.025),
        iso.u * 0.075,
        iso._tinta..color = _amarelo.top,
      );
    iso.brilho(iso.p(0.8, 0.51, 1.0), iso.u * 0.1);
  }

  /// Três degraus: topos amarelos e frentes roxas.
  void _escada(_Iso iso) {
    for (final (i, h) in const [0.85, 0.57, 0.29].indexed) {
      iso.caixa(0.08 + i * 0.28, 0.16, 0.28, 0.7, 0, h, _roxo);
    }
    final bola = iso.p(0.22, 0.51, 0.97);
    iso.canvas
      ..drawCircle(bola, iso.u * 0.11, iso._tinta..color = _laranja.right)
      ..drawCircle(
        bola - Offset(iso.u * 0.03, iso.u * 0.03),
        iso.u * 0.08,
        iso._tinta..color = _laranja.top,
      );
    iso.brilho(iso.p(0.8, 0.42, 0.29), iso.u * 0.1);
  }

  /// Lupa em pé, de frente para a esquerda: aro grosso verde-água, vidro
  /// claro com reflexo e cabo laranja, com espessura nas bordas.
  void _lupa(_Iso iso) {
    // Coordenadas no plano vertical: a ao longo de x, b para cima
    const centro = Offset(0.45, 0.78);
    void desenhar(Canvas c, bool frente) {
      final aro = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.13
        ..color = frente ? _verdeAgua.top : _verdeAgua.right;
      final cabo = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.15
        ..strokeCap = StrokeCap.round
        ..color = frente ? _laranja.left : _laranja.right;
      c
        ..drawLine(const Offset(0.66, 0.55), const Offset(0.92, 0.24), cabo)
        ..drawCircle(centro, 0.31, aro);
    }

    // Espessura: cópias escuras de trás para a frente, depois a frente clara
    const fundo = 0.4;
    const frente = 0.56;
    for (var i = 0; i <= 6; i++) {
      iso.plano(fundo + (frente - fundo) * i / 6, (c) => desenhar(c, false));
    }
    iso.plano(frente, (c) {
      final vidro = Path()
        ..addOval(Rect.fromCircle(center: centro, radius: 0.25));
      c
        ..drawPath(vidro, iso._tinta..color = const Color(0xFFA5F3FC))
        ..save()
        ..clipPath(vidro)
        ..drawPath(
          Path()..addPolygon(const [
            Offset(0.22, 0.9),
            Offset(0.34, 1.02),
            Offset(0.62, 0.62),
            Offset(0.5, 0.52),
          ], true),
          iso._tinta..color = const Color(0xFFE6FDFF),
        )
        ..restore();
      desenhar(c, true);
    });
    iso.brilho(iso.p(0.3, frente, 1.0), iso.u * 0.1);
  }

  /// Rosca rosa e cinza, bulbo amarelo com sombra chapada, filamento e raios.
  void _lampada(_Iso iso) {
    iso
      ..cilindro(0.5, 0.5, 0.22, 0, 0.12, _rosa)
      ..cilindro(0.5, 0.5, 0.19, 0.12, 0.08, _cinza)
      ..cilindro(0.5, 0.5, 0.19, 0.2, 0.08, _marinho)
      ..cilindro(0.5, 0.5, 0.19, 0.28, 0.08, _cinza);
    final centro = iso.p(0.5, 0.5, 0.72);
    final r = iso.u * 0.38;
    final bulbo = Path()..addOval(Rect.fromCircle(center: centro, radius: r));
    iso.canvas
      ..drawPath(bulbo, iso._tinta..color = _amarelo.right)
      ..save()
      ..clipPath(bulbo)
      ..drawCircle(
        centro - Offset(r * 0.16, r * 0.16),
        r * 0.9,
        iso._tinta..color = _amarelo.left,
      )
      ..drawCircle(
        centro - Offset(r * 0.38, r * 0.38),
        r * 0.42,
        iso._tinta..color = _amarelo.top,
      )
      ..restore();
    final traco = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = iso.u * 0.06
      ..color = _laranja.left;
    iso.canvas.drawPath(
      Path()
        ..moveTo(centro.dx - r * 0.34, centro.dy + r * 0.2)
        ..lineTo(centro.dx - r * 0.14, centro.dy - r * 0.12)
        ..lineTo(centro.dx, centro.dy + r * 0.16)
        ..lineTo(centro.dx + r * 0.14, centro.dy - r * 0.12)
        ..lineTo(centro.dx + r * 0.34, centro.dy + r * 0.2),
      traco,
    );
    for (final graus in const [-90.0, -40.0, -140.0]) {
      final d = Offset.fromDirection(graus * math.pi / 180);
      iso.canvas.drawLine(centro + d * r * 1.22, centro + d * r * 1.45, traco);
    }
    iso.brilho(centro + Offset(r * 0.62, -r * 0.55), iso.u * 0.1);
  }

  @override
  bool shouldRepaint(_EmblemaPainter antigo) => antigo.simbolo != simbolo;
}

/// Encolhe um pouco enquanto o dedo está apertando.
class PressScale extends StatefulWidget {
  final Widget child;

  const PressScale({super.key, required this.child});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _apertado = false;

  void _marcar(bool valor) {
    if (_apertado != valor) setState(() => _apertado = valor);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _marcar(true),
      onPointerUp: (_) => _marcar(false),
      onPointerCancel: (_) => _marcar(false),
      child: AnimatedScale(
        scale: _apertado ? 0.96 : 1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 120),
        child: widget.child,
      ),
    );
  }
}

/// Anel de progresso que enche ao aparecer, com "2/6" no meio.
class TrailRing extends StatelessWidget {
  final double value;
  final Color color;
  final String label;
  final Object? trigger;
  final double size;

  const TrailRing({
    super.key,
    required this.value,
    required this.color,
    required this.label,
    required this.trigger,
    this.size = 56,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Reveal(
        trigger: trigger,
        builder: (_, t) => CustomPaint(
          painter: _AnelPainter(value.clamp(0, 1) * t, color),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(size * 0.16),
              child: FittedBox(
                child: Text(label, style: ProgressStyle.title(14, color)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnelPainter extends CustomPainter {
  final double valor;
  final Color cor;

  _AnelPainter(this.valor, this.cor);

  // Reaproveitada a cada quadro (a pintura é síncrona)
  static final _tinta = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size tamanho) {
    final largura = tamanho.width * 0.11;
    final area = (Offset.zero & tamanho).deflate(largura / 2);
    final tinta = _tinta..strokeWidth = largura;
    canvas.drawArc(
      area,
      0,
      math.pi * 2,
      false,
      tinta..color = cor.withValues(alpha: 0.15),
    );
    if (valor > 0) {
      canvas.drawArc(
        area,
        -math.pi / 2,
        math.pi * 2 * valor,
        false,
        tinta..color = cor,
      );
    }
  }

  @override
  bool shouldRepaint(_AnelPainter antigo) =>
      antigo.valor != valor || antigo.cor != cor;
}
