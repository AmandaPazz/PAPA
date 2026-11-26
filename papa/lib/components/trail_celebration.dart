import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/trail.dart';
import 'progress_style.dart';
import 'trail_emblem.dart';
import 'trail_style.dart';

/// De onde e para onde os pedaços de um [ConfettiPreset] saem. Distâncias e
/// velocidades são frações da altura da área do confete.
class ConfettiEmitter {
  /// Ponto de saída dentro da área.
  final Alignment origin;

  /// Direção central, em graus (0 = direita, -90 = para cima).
  final double angle;

  /// Abertura total do leque, em graus.
  final double spread;

  final double minSpeed;
  final double maxSpeed;

  /// Largura da faixa de saída, em fração da largura da área (chuva).
  final double band;

  const ConfettiEmitter({
    required this.origin,
    this.angle = -90,
    this.spread = 360,
    required this.minSpeed,
    required this.maxSpeed,
    this.band = 0,
  });
}

/// Configuração de um efeito de confete: quantos pedaços, de onde saem e a
/// física (gravidade, resistência do ar, balanço).
class ConfettiPreset {
  /// Pedaços por emissor.
  final int count;
  final Duration duration;
  final List<ConfettiEmitter> emitters;

  /// Em alturas da área por segundo².
  final double gravity;

  /// Fração da velocidade perdida por segundo (resistência do ar).
  final double drag;

  /// Os pedaços saem espalhados ao longo desta fração da duração.
  final double stagger;

  /// Lado médio de um pedaço, em pixels.
  final double size;

  /// Balanço lateral, em pixels.
  final double wobble;

  const ConfettiPreset({
    required this.count,
    required this.duration,
    required this.emitters,
    required this.gravity,
    this.drag = 0.6,
    this.stagger = 0,
    this.size = 8,
    this.wobble = 0,
  });

  /// Problema concluído: estouro pequeno em volta do círculo.
  static const node = ConfettiPreset(
    count: 14,
    duration: Duration(milliseconds: 700),
    emitters: [
      ConfettiEmitter(origin: Alignment.center, minSpeed: 0.9, maxSpeed: 1.5),
    ],
    gravity: 0.9,
    drag: 0.92,
    size: 6,
  );

  /// Trilha concluída: dois canhões nos cantos de baixo, para cima e para o
  /// meio, cobrindo a tela.
  static const cannons = ConfettiPreset(
    count: 45,
    duration: Duration(milliseconds: 2200),
    emitters: [
      ConfettiEmitter(
        origin: Alignment.bottomLeft,
        angle: -64,
        spread: 30,
        minSpeed: 1.7,
        maxSpeed: 2.3,
      ),
      ConfettiEmitter(
        origin: Alignment.bottomRight,
        angle: -116,
        spread: 30,
        minSpeed: 1.7,
        maxSpeed: 2.3,
      ),
    ],
    gravity: 1.1,
    drag: 0.6,
    stagger: 0.08,
    size: 9,
    wobble: 6,
  );

  /// Chuva leve caindo do topo por cima de tudo.
  static const rain = ConfettiPreset(
    count: 60,
    duration: Duration(milliseconds: 2600),
    emitters: [
      ConfettiEmitter(
        origin: Alignment(0, -1.08),
        angle: 90,
        spread: 30,
        minSpeed: 0.12,
        maxSpeed: 0.28,
        band: 1,
      ),
    ],
    gravity: 0.35,
    drag: 0.9,
    stagger: 0.55,
    size: 8,
    wobble: 14,
  );

  /// Trilha liberada: estouro pequeno de um emblema.
  static const unlock = ConfettiPreset(
    count: 12,
    duration: Duration(milliseconds: 650),
    emitters: [
      ConfettiEmitter(origin: Alignment.center, minSpeed: 0.8, maxSpeed: 1.3),
    ],
    gravity: 0.8,
    drag: 0.9,
    size: 5,
  );

  /// Pouco confete caindo do topo (trilhas liberadas).
  static const sprinkle = ConfettiPreset(
    count: 18,
    duration: Duration(milliseconds: 2000),
    emitters: [
      ConfettiEmitter(
        origin: Alignment(0, -1.05),
        angle: 90,
        spread: 30,
        minSpeed: 0.1,
        maxSpeed: 0.22,
        band: 0.8,
      ),
    ],
    gravity: 0.3,
    drag: 0.9,
    stagger: 0.4,
    size: 7,
    wobble: 12,
  );
}

/// Um pedaço de confete. Criado uma vez; a física só muda os números.
class _Pedaco {
  double x = 0;
  double y = 0;
  double vx = 0;
  double vy = 0;
  double giro = 0;
  double velocidadeGiro = 0;
  double fase = 0;
  double atraso = 0;
  int cor = 0;
  int forma = 0;
  Rect retangulo = Rect.zero;
}

/// Confete com física, num único CustomPainter e um único ticker. Toca uma
/// vez, chama [onEnd] e deixa de desenhar; com animações reduzidas não toca e
/// chama [onEnd] logo.
class ConfettiBurst extends StatefulWidget {
  final ConfettiPreset preset;
  final VoidCallback? onEnd;

  const ConfettiBurst({super.key, required this.preset, this.onEnd});

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final _controle = AnimationController(
    vsync: this,
    duration: widget.preset.duration,
  )..addListener(_passo);
  final _pedacos = <_Pedaco>[];
  Size? _area;
  double _ultimo = 0;
  bool _comecou = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou) return;
    _comecou = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onEnd?.call();
      });
      return;
    }
    _controle.forward().whenComplete(() {
      if (mounted) widget.onEnd?.call();
    });
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  void _criar(Size area) {
    final p = widget.preset;
    final sorte = math.Random(area.width.toInt() ^ p.count);
    for (final e in p.emitters) {
      final saida = e.origin.alongSize(area);
      for (var i = 0; i < p.count; i++) {
        final angulo =
            (e.angle + (sorte.nextDouble() - 0.5) * e.spread) * math.pi / 180;
        final v =
            (e.minSpeed + sorte.nextDouble() * (e.maxSpeed - e.minSpeed)) *
            area.height;
        final lado = p.size * (0.7 + sorte.nextDouble() * 0.6);
        final forma = sorte.nextInt(3);
        _pedacos.add(
          _Pedaco()
            ..x = saida.dx + (sorte.nextDouble() - 0.5) * e.band * area.width
            ..y = saida.dy
            ..vx = math.cos(angulo) * v
            ..vy = math.sin(angulo) * v
            ..giro = sorte.nextDouble() * math.pi * 2
            ..velocidadeGiro = (sorte.nextDouble() - 0.5) * 14
            ..fase = sorte.nextDouble() * math.pi * 2
            ..atraso = sorte.nextDouble() * p.stagger
            ..cor = sorte.nextInt(_Cores.base.length)
            ..forma = forma
            ..retangulo = switch (forma) {
              0 => Rect.fromCenter(
                center: Offset.zero,
                width: lado,
                height: lado,
              ),
              1 => Rect.fromCenter(
                center: Offset.zero,
                width: lado * 1.8,
                height: lado * 0.5,
              ),
              _ => Rect.fromCircle(center: Offset.zero, radius: lado * 0.45),
            },
        );
      }
    }
  }

  /// Física: só números mudam, nada é alocado por quadro.
  void _passo() {
    final area = _area;
    if (area == null) return;
    if (_pedacos.isEmpty) _criar(area);
    final p = widget.preset;
    final agora = _controle.value;
    final segundos = (agora - _ultimo) * p.duration.inMicroseconds / 1e6;
    _ultimo = agora;
    final freio = math.pow(1 - p.drag, segundos).toDouble();
    final g = p.gravity * area.height;
    for (final q in _pedacos) {
      if (agora < q.atraso) continue;
      q
        ..vx *= freio
        ..vy = q.vy * freio + g * segundos
        ..x += q.vx * segundos
        ..y += q.vy * segundos
        ..giro += q.velocidadeGiro * segundos;
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (_, limites) {
            _area = limites.biggest;
            return CustomPaint(
              size: Size.infinite,
              painter: _ConfetePainter(
                _controle,
                _pedacos,
                widget.preset.wobble,
                widget.preset.duration,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Cores do confete com a transparência em degraus, calculadas uma vez.
abstract final class _Cores {
  static const base = [
    ProgressStyle.blue,
    ProgressStyle.orange,
    ProgressStyle.green,
    ProgressStyle.dark,
  ];
  static const degraus = 10;

  /// [cor][degrau]: degrau 0 transparente, [degraus] opaco.
  static final tabela = [
    for (final c in base)
      [for (var i = 0; i <= degraus; i++) c.withValues(alpha: i / degraus)],
  ];
}

class _ConfetePainter extends CustomPainter {
  final Animation<double> animacao;
  final List<_Pedaco> pedacos;
  final double balanco;
  final Duration duracao;
  final _tinta = Paint();

  _ConfetePainter(this.animacao, this.pedacos, this.balanco, this.duracao)
    : super(repaint: animacao);

  @override
  void paint(Canvas canvas, Size tamanho) {
    final t = animacao.value;
    if (t == 0 || t == 1 || pedacos.isEmpty) return;
    // Some nos últimos 25%
    final alfa = t < 0.75 ? 1.0 : (1 - t) / 0.25;
    final degrau = (alfa * _Cores.degraus).round();
    final segundos = t * duracao.inMicroseconds / 1e6;
    for (final q in pedacos) {
      if (t < q.atraso) continue;
      _tinta.color = _Cores.tabela[q.cor][degrau];
      canvas
        ..save()
        ..translate(q.x + math.sin(q.fase + segundos * 5) * balanco, q.y)
        ..rotate(q.giro);
      if (q.forma == 2) {
        canvas.drawOval(q.retangulo, _tinta);
      } else {
        // Vira no ar: a altura encolhe e volta
        canvas
          ..scale(1, math.cos(q.fase + segundos * 9))
          ..drawRect(q.retangulo, _tinta);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfetePainter antigo) =>
      antigo.pedacos != pedacos || antigo.balanco != balanco;
}

/// Aviso de uma vez só: terminar a trilha de entrada liberou as outras. Os
/// emblemas novos começam cinza e se liberam um por um.
Future<void> mostrarTrilhasLiberadas(BuildContext context) {
  final novas = trilhas.skip(1).toList();
  return _mostrarComemoracao(
    context,
    titulo: 'Novas trilhas liberadas!',
    texto:
        'Você concluiu ${trilhas.first.name}. Agora pode seguir '
        '${novas.map((t) => t.name).join(', ')}.',
    extra: EmblemsUnlocking(trails: novas),
    confete: ConfettiPreset.sprinkle,
  );
}

/// Comemoração de quando o aluno termina uma trilha: chuva de confete por
/// cima de tudo.
Future<void> mostrarTrilhaConcluida(BuildContext context, Trail trilha) =>
    _mostrarComemoracao(
      context,
      titulo: 'Trilha concluída!',
      texto: 'Você dominou a trilha',
      destaque: trilha.name,
      confete: ConfettiPreset.rain,
    );

/// Diálogo no estilo da tela de desafio concluído do Figma: entra crescendo
/// com um leve passo além, o robô pula uma vez e o [confete] cai por cima.
Future<void> _mostrarComemoracao(
  BuildContext context, {
  required String titulo,
  required String texto,
  required ConfettiPreset confete,
  String? destaque,
  Widget? extra,
}) {
  final semMovimento = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black54,
    transitionDuration: semMovimento
        ? Duration.zero
        : const Duration(milliseconds: 450),
    transitionBuilder: (_, _, _, filho) => filho,
    pageBuilder: (context, animacao, _) {
      final cartao = Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _RoboPulando(),
              const SizedBox(height: 8),
              Text(
                titulo,
                textAlign: TextAlign.center,
                style: ProgressStyle.title(22),
              ),
              const SizedBox(height: 6),
              Text(
                texto,
                textAlign: TextAlign.center,
                style: ProgressStyle.text(14, ProgressStyle.body),
              ),
              if (destaque != null)
                Text(
                  destaque,
                  textAlign: TextAlign.center,
                  style: ProgressStyle.title(14, ProgressStyle.blue),
                ),
              if (extra != null) ...[const SizedBox(height: 16), extra],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TrailStyle.ctaButton.copyWith(
                  minimumSize: const WidgetStatePropertyAll(
                    Size(double.infinity, 52),
                  ),
                ),
                child: const Text('Vamos lá!'),
              ),
            ],
          ),
        ),
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          FadeTransition(
            opacity: CurvedAnimation(
              parent: animacao,
              curve: const Interval(0, 0.5),
            ),
            child: ScaleTransition(
              scale: Tween(begin: 0.8, end: 1.0).animate(
                CurvedAnimation(parent: animacao, curve: Curves.easeOutBack),
              ),
              child: cartao,
            ),
          ),
          Positioned.fill(child: _ConfeteUmaVez(confete)),
        ],
      );
    },
  );
}

/// Mostra o confete [preset] uma vez e sai da árvore quando ele termina.
class _ConfeteUmaVez extends StatefulWidget {
  final ConfettiPreset preset;

  const _ConfeteUmaVez(this.preset);

  @override
  State<_ConfeteUmaVez> createState() => _ConfeteUmaVezState();
}

class _ConfeteUmaVezState extends State<_ConfeteUmaVez> {
  bool _acabou = false;

  @override
  Widget build(BuildContext context) => _acabou
      ? const SizedBox.shrink()
      : ConfettiBurst(
          preset: widget.preset,
          onEnd: () => setState(() => _acabou = true),
        );
}

/// O robô comemorando, que dá um pulo quando o diálogo aparece.
class _RoboPulando extends StatefulWidget {
  const _RoboPulando();

  @override
  State<_RoboPulando> createState() => _RoboPulandoState();
}

class _RoboPulandoState extends State<_RoboPulando>
    with SingleTickerProviderStateMixin {
  late final _controle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && _controle.value == 0) {
      _controle.forward();
    }
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const robo = ExcludeSemantics(
      child: Image(
        image: AssetImage('assets/images/papa_comemorando.png'),
        width: 160,
        height: 160,
      ),
    );
    return AnimatedBuilder(
      animation: _controle,
      child: robo,
      builder: (_, filho) {
        // Espera o cartão entrar, sobe e cai uma vez
        final u = ((_controle.value - 0.35) / 0.65).clamp(0.0, 1.0);
        return Transform.translate(
          offset: Offset(0, -16 * math.sin(u * math.pi)),
          child: filho,
        );
      },
    );
  }
}

/// Emblemas das trilhas recém-liberadas: começam cinza com o cadeado e, um por
/// um, o cadeado salta fora, a cor volta e sai um estouro pequeno. Com
/// animações reduzidas aparecem já liberados.
class EmblemsUnlocking extends StatefulWidget {
  final List<Trail> trails;

  /// Lado de cada emblema.
  final double size;

  const EmblemsUnlocking({super.key, required this.trails, this.size = 52});

  @override
  State<EmblemsUnlocking> createState() => _EmblemsUnlockingState();
}

class _EmblemsUnlockingState extends State<EmblemsUnlocking>
    with SingleTickerProviderStateMixin {
  static const _espera = 450;
  static const _intervalo = 450;
  static const _troca = 260;

  late final _total =
      _espera +
      _intervalo * widget.trails.length +
      ConfettiPreset.unlock.duration.inMilliseconds;
  late final _controle = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _total),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controle.value = 1;
    } else if (_controle.value == 0) {
      _controle.forward();
    }
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lado = widget.size;
    return AnimatedBuilder(
      animation: _controle,
      builder: (context, _) {
        final agora = _controle.value * _total;
        return Wrap(
          spacing: 14,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final (i, t) in widget.trails.indexed)
              _emblema(t, lado, agora - _espera - i * _intervalo),
          ],
        );
      },
    );
  }

  /// [desde] = milissegundos desde que este emblema começou a se liberar.
  Widget _emblema(Trail t, double lado, double desde) {
    final f = (desde / _troca).clamp(0.0, 1.0);
    final estourando =
        desde >= 0 && desde < ConfettiPreset.unlock.duration.inMilliseconds;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        TrailEmblem(trail: t, size: lado),
        if (f < 1)
          Opacity(
            opacity: 1 - f,
            child: TrailEmblem(
              trail: t,
              size: lado,
              locked: true,
              lockBadge: false,
            ),
          ),
        if (f < 1)
          Positioned(
            right: -lado * 0.08,
            bottom: -lado * 0.08,
            child: Opacity(
              opacity: 1 - f,
              child: Transform.translate(
                offset: Offset(lado * 0.2 * f, -lado * 0.5 * f),
                child: Transform.scale(
                  scale: 1 + 0.5 * math.sin(f * math.pi),
                  child: TrailEmblem.badge(lado),
                ),
              ),
            ),
          ),
        if (estourando)
          Positioned(
            left: -lado,
            top: -lado,
            right: -lado,
            bottom: -lado,
            child: const ConfettiBurst(preset: ConfettiPreset.unlock),
          ),
      ],
    );
  }
}
