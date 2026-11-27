import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../components/progress_charts.dart';
import '../components/progress_style.dart';
import '../components/progress_widgets.dart';
import '../components/reveal.dart';
import '../components/trail_celebration.dart';
import '../components/trail_cards.dart';
import '../components/trail_emblem.dart';
import '../components/trail_style.dart';
import '../components/trail_toast.dart';
import '../controllers/progress_controller.dart';
import '../models/trail.dart';
import '../services/trail_celebrations.dart';

/// Volta do quiz para a trilha de onde ele foi aberto, ou para a tela inicial
/// se ele não veio de uma trilha (uso: `popUntil(voltarParaTrilhaOuInicio)`).
bool voltarParaTrilhaOuInicio(Route<dynamic> rota) =>
    rota.isFirst || rota.settings.name == TrailScreen.routeName;

/// Uma trilha: caminho sinuoso com um círculo por problema. Tocar abre o
/// detalhe do problema; ao voltar, o sinal do quiz já atualizou o progresso.
class TrailScreen extends StatefulWidget {
  final String trailId;
  final ProgressController controller;
  final Object heroTag;

  /// Nome da rota da trilha (o quiz volta para ela).
  static const routeName = '/trilha';

  const TrailScreen({
    super.key,
    required this.trailId,
    required this.controller,
    required this.heroTag,
  });

  @override
  State<TrailScreen> createState() => _TrailScreenState();
}

class _TrailScreenState extends State<TrailScreen>
    with SingleTickerProviderStateMixin {
  // Comemorações em andamento (problemas e trilha inteira)
  Set<int> _festaNos = const {};
  bool _festaTrilha = false;

  // Trilha concluída: o caminho fica verde do primeiro ao último círculo.
  // Parado em 1 fora da comemoração
  late final _verde = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    widget.controller.load();
  }

  @override
  void dispose() {
    _verde.dispose();
    super.dispose();
  }

  /// Compara com a última vez que a trilha apareceu. Só roda com a tela
  /// visível: atrás do quiz espera o aluno voltar.
  void _verificar(BuildContext local, List<TrailProgress> lista) {
    if (!TickerMode.valuesOf(local).enabled) return;
    final trilha = lista.firstWhere((t) => t.trail.id == widget.trailId);
    final festa = trailCelebrations.onShown(trilha);
    final liberou = trailCelebrations.unlockedTrails(lista);
    if (festa.isEmpty && !liberou) return;
    final semMovimento = MediaQuery.disableAnimationsOf(local);
    // Já neste quadro: o caminho começa na cor da trilha, sem piscar verde
    if (festa.trailCompleted && !semMovimento) _verde.value = 0;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      setState(() {
        if (festa.problems.isNotEmpty) _festaNos = festa.problems;
        if (festa.trailCompleted) _festaTrilha = true;
      });
      if (festa.trailCompleted && !semMovimento) _verde.forward();
      if (!liberou && !festa.trailCompleted) return;
      // Primeiro os canhões de confete, depois o robô comemorando
      if (festa.trailCompleted && !semMovimento) {
        await Future<void>.delayed(const Duration(milliseconds: 900));
      }
      if (!mounted) return;
      await (liberou
          ? mostrarTrilhasLiberadas(context)
          : mostrarTrilhaConcluida(context, trilha.trail));
    });
  }

  @override
  Widget build(BuildContext context) {
    final trilha = trilhas.firstWhere((t) => t.id == widget.trailId);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(trilha.name, style: ProgressStyle.title(18)),
      ),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final resumo = widget.controller.summary;
          if (resumo == null) {
            if (widget.controller.errorMessage == null) {
              return const ProgressSkeleton();
            }
            return ProgressMessage(
              icon: Icons.cloud_off_rounded,
              title: widget.controller.errorMessage!,
              buttonLabel: 'Tentar novamente',
              onPressed: widget.controller.refresh,
            );
          }
          final lista = calcularTrilhas(resumo.problems);
          _verificar(context, lista);
          final progresso = lista.firstWhere(
            (t) => t.trail.id == widget.trailId,
          );
          return Stack(
            children: [
              RefreshIndicator(
                onRefresh: widget.controller.refresh,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    32 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    _Cabecalho(progresso, widget.heroTag, resumo),
                    const SizedBox(height: 24),
                    AnimatedBuilder(
                      animation: _verde,
                      builder: (_, _) => _Caminho(
                        progresso,
                        trigger: resumo,
                        festa: _festaNos,
                        verde: _verde.value,
                      ),
                    ),
                  ],
                ),
              ),
              // Trilha concluída: canhões nos cantos de baixo, pela tela toda
              if (_festaTrilha)
                Positioned.fill(
                  child: ConfettiBurst(
                    preset: ConfettiPreset.cannons,
                    onEnd: () => setState(() => _festaTrilha = false),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Cabecalho extends StatelessWidget {
  final TrailProgress progresso;
  final Object heroTag;
  final Object trigger;

  const _Cabecalho(this.progresso, this.heroTag, this.trigger);

  @override
  Widget build(BuildContext context) {
    final t = progresso.trail;
    return Column(
      children: [
        Hero(
          tag: heroTag,
          child: TrailEmblem(trail: t, size: 96),
        ),
        const SizedBox(height: 12),
        Text(
          t.description,
          textAlign: TextAlign.center,
          style: ProgressStyle.text(14, ProgressStyle.body),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: AnimatedBar(
                value: progresso.fraction,
                trigger: trigger,
                color: TrailStyle.of(progresso),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${progresso.completed} de ${progresso.nodes.length}',
              style: ProgressStyle.strong(13),
            ),
          ],
        ),
        if (progresso.finished && progresso.nodes.isNotEmpty) ...[
          const SizedBox(height: 12),
          const TrailTag(
            text: 'Trilha concluída!',
            color: ProgressStyle.green,
            icon: Icons.check_rounded,
          ),
        ] else if (t.sequential) ...[
          const SizedBox(height: 8),
          Text(
            'Os problemas abrem um de cada vez, na ordem.',
            textAlign: TextAlign.center,
            style: ProgressStyle.text(12.5),
          ),
        ],
        if (progresso.completed > 0) ...[
          const SizedBox(height: 10),
          const _NotaConcluidos(),
        ],
      ],
    );
  }
}

/// Os círculos em zigue-zague, ligados por uma curva.
class _Caminho extends StatelessWidget {
  final TrailProgress progresso;
  final Object trigger;

  /// Problemas que acabaram de ser concluídos (comemoram).
  final Set<int> festa;

  /// Trilha recém-concluída: de 0 a 1, o verde avança do primeiro ao último
  /// círculo. Fora da comemoração é 1.
  final double verde;

  const _Caminho(
    this.progresso, {
    required this.trigger,
    required this.festa,
    this.verde = 1,
  });

  static const _passo = 124.0;
  static const _lado = 76.0;

  // Deslocamento de cada círculo em relação ao centro, em ciclo. Nunca 0: o
  // nome fica do lado com mais espaço, longe da curva
  static const _ondas = [-0.6, -0.2, 0.2, 0.6, 0.2, -0.2];

  @override
  Widget build(BuildContext context) {
    final nos = progresso.nodes;
    final cor = TrailStyle.of(progresso);
    final antes = verde < 1 ? progresso.trail.color : cor;
    Color corDo(int i) =>
        Color.lerp(antes, cor, (verde * nos.length - i).clamp(0.0, 1.0))!;
    return LayoutBuilder(
      builder: (context, limites) {
        final largura = limites.maxWidth;
        final amplitude = math.min(largura / 2 - _lado / 2, 130.0);
        final centros = [
          for (final (i, _) in nos.indexed)
            Offset(
              largura / 2 + _ondas[i % _ondas.length] * math.max(amplitude, 0),
              _lado / 2 + i * _passo,
            ),
        ];
        // A linha colorida vai até o último círculo já alcançado
        final alcancados = nos.lastIndexWhere(
          (n) =>
              n.state == TrailNodeState.completed ||
              n.state == TrailNodeState.current,
        );

        return SizedBox(
          height: nos.isEmpty ? 0 : (nos.length - 1) * _passo + _lado + 48,
          child: Stack(
            // O confete de um círculo pode passar da borda
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Reveal(
                  trigger: trigger,
                  duration: const Duration(milliseconds: 1200),
                  builder: (_, t) => CustomPaint(
                    painter: _CurvaPainter(
                      centros,
                      alcancados,
                      t,
                      antes,
                      nova: cor,
                      verde: verde,
                    ),
                  ),
                ),
              ),
              for (final (i, no) in nos.indexed)
                // A curva entra e sai do círculo na vertical; o nome fica ao
                // lado, na altura do círculo, onde a linha nunca passa
                if (centros[i].dx < largura / 2)
                  Positioned(
                    left: centros[i].dx - _lado / 2,
                    right: 0,
                    top: centros[i].dy - _passo / 2,
                    height: _passo,
                    child: _no(no, i, corDo(i), nomeADireita: true),
                  )
                else
                  Positioned(
                    left: 0,
                    right: largura - centros[i].dx - _lado / 2,
                    top: centros[i].dy - _passo / 2,
                    height: _passo,
                    child: _no(no, i, corDo(i), nomeADireita: false),
                  ),
            ],
          ),
        );
      },
    );
  }

  Widget _no(TrailNode no, int i, Color cor, {required bool nomeADireita}) =>
      Align(
        alignment: nomeADireita ? Alignment.centerLeft : Alignment.centerRight,
        child: _No(
          no: no,
          indice: i,
          cor: cor,
          // A entrada em cascata só toca ao abrir a trilha; ao voltar do quiz
          // só o círculo que comemora se mexe
          trigger: progresso.trail.id,
          nomeADireita: nomeADireita,
          comemorar: festa.contains(no.problem.problemId),
        ),
      );
}

/// Nota discreta do cabeçalho: concluídos fora da trilha também contam.
class _NotaConcluidos extends StatelessWidget {
  const _NotaConcluidos();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(
            Icons.info_outline_rounded,
            size: 15,
            color: ProgressStyle.muted,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'Problemas que você já resolveu fora da trilha também aparecem '
            'como concluídos aqui.',
            style: ProgressStyle.text(12),
          ),
        ),
      ],
    );
  }
}

class _CurvaPainter extends CustomPainter {
  final List<Offset> centros;
  final int alcancados;
  final double t;
  final Color cor;

  /// Cor que cobre a parte percorrida até a fração [verde] (trilha concluída).
  final Color nova;
  final double verde;

  _CurvaPainter(
    this.centros,
    this.alcancados,
    this.t,
    this.cor, {
    required this.nova,
    required this.verde,
  });

  // A pintura anima a cada quadro, mas a curva só muda com o layout: a
  // tinta é uma só e as curvas (e suas medidas) ficam guardadas por centros.
  static final _tinta = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 10
    ..strokeCap = StrokeCap.round;
  static List<Offset> _centrosGuardados = const [];
  static final _curvas = <int, Path>{};
  static final _medidas = <int, List<PathMetric>>{};

  Path _curva(int ate) {
    if (!listEquals(_centrosGuardados, centros)) {
      _centrosGuardados = List.of(centros);
      _curvas.clear();
      _medidas.clear();
    }
    return _curvas.putIfAbsent(ate, () {
      final caminho = Path();
      if (centros.isEmpty) return caminho;
      caminho.moveTo(centros.first.dx, centros.first.dy);
      for (var i = 1; i <= ate && i < centros.length; i++) {
        final a = centros[i - 1];
        final b = centros[i];
        final meio = (a.dy + b.dy) / 2;
        caminho.cubicTo(a.dx, meio, b.dx, meio, b.dx, b.dy);
      }
      return caminho;
    });
  }

  List<PathMetric> _trechos(int ate) =>
      _medidas[ate] ??= _curva(ate).computeMetrics().toList();

  @override
  void paint(Canvas canvas, Size tamanho) {
    final tinta = _tinta;
    canvas.drawPath(
      _curva(centros.length - 1),
      tinta..color = TrailStyle.tint(cor),
    );
    if (alcancados <= 0 || t == 0) return;
    // A parte já percorrida "corre" pela curva ao aparecer
    for (final trecho in _trechos(alcancados)) {
      canvas.drawPath(
        trecho.extractPath(0, trecho.length * t),
        tinta..color = Color.lerp(cor, Colors.white, 0.45)!,
      );
      if (verde < 1 && verde > 0) {
        canvas.drawPath(
          trecho.extractPath(0, trecho.length * t * verde),
          tinta..color = Color.lerp(nova, Colors.white, 0.45)!,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CurvaPainter antigo) =>
      antigo.t != t ||
      antigo.alcancados != alcancados ||
      antigo.cor != cor ||
      antigo.nova != nova ||
      antigo.verde != verde ||
      antigo.centros.length != centros.length ||
      (centros.isNotEmpty && antigo.centros.first != centros.first);
}

/// Um círculo da trilha, com o título embaixo.
class _No extends StatefulWidget {
  final TrailNode no;
  final int indice;
  final Color cor;
  final Object trigger;

  /// O nome fica à direita do círculo (senão, à esquerda).
  final bool nomeADireita;

  /// Brilha e solta confete uma vez quando passa a true.
  final bool comemorar;

  const _No({
    required this.no,
    required this.indice,
    required this.cor,
    required this.trigger,
    required this.nomeADireita,
    this.comemorar = false,
  });

  @override
  State<_No> createState() => _NoState();
}

class _NoState extends State<_No> with TickerProviderStateMixin {
  // Problema recém-concluído: o círculo salta, o visto se desenha e sai um
  // estouro pequeno em volta dele
  late final _festa =
      AnimationController(vsync: this, duration: ConfettiPreset.node.duration)
        ..addStatusListener((_) {
          if (mounted) setState(() {});
        });
  int _festas = 0;

  late final _pulso = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  static final _salto = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.22,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 30,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.22,
        end: 0.95,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 30,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.95,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 40,
    ),
  ]);

  // Folga entre o círculo e o anel do problema atual
  static const _folgaAnel = 7.0;

  bool get _atual => widget.no.state == TrailNodeState.current;

  @override
  void initState() {
    super.initState();
    if (widget.comemorar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _comemorar();
      });
    }
    // Ao abrir a trilha, rola até o próximo problema
    if (!_atual) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
      );
    });
  }

  // O pulso do problema atual só anda enquanto o círculo está na tela
  ScrollPosition? _rolagem;

  bool get _naTela {
    final caixa = context.findRenderObject() as RenderBox?;
    final tela =
        _rolagem?.context.notificationContext?.findRenderObject() as RenderBox?;
    if (caixa == null || tela == null || !caixa.hasSize || !tela.hasSize) {
      return true;
    }
    final aqui = caixa.localToGlobal(Offset.zero) & caixa.size;
    return aqui.overlaps(tela.localToGlobal(Offset.zero) & tela.size);
  }

  // A posição na tela só muda no layout do quadro seguinte: confere depois
  // dele, uma vez por quadro
  bool _conferir = false;

  void _rolou() {
    if (!_atual || _conferir) return;
    _conferir = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _conferir = false;
      if (mounted) _ajustarPulso();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rolagem?.removeListener(_rolou);
    _rolagem = Scrollable.maybeOf(context)?.position?..addListener(_rolou);
    _ajustarPulso();
  }

  @override
  void didUpdateWidget(_No antigo) {
    super.didUpdateWidget(antigo);
    _ajustarPulso();
    if (widget.comemorar && !antigo.comemorar) _comemorar();
  }

  void _comemorar() {
    // Com animações reduzidas o círculo só aparece concluído
    if (MediaQuery.disableAnimationsOf(context)) return;
    _festas++;
    _festa.forward(from: 0);
  }

  void _ajustarPulso() {
    if (_atual && !MediaQuery.disableAnimationsOf(context) && _naTela) {
      if (!_pulso.isAnimating) _pulso.repeat();
    } else {
      _pulso
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _rolagem?.removeListener(_rolou);
    _pulso.dispose();
    _festa.dispose();
    super.dispose();
  }

  void _tocar() {
    final p = widget.no.problem;
    if (widget.no.state == TrailNodeState.locked) {
      showTrailToast(context, 'Conclua o problema anterior para liberar este');
      return;
    }
    abrirProblema(context, p.problemId);
  }

  @override
  Widget build(BuildContext context) {
    final no = widget.no;
    final cor = widget.cor;
    final lado = _Caminho._lado;
    const destaque = TrailStyle.accent;

    final (Color fundo, Widget simbolo) = switch (no.state) {
      TrailNodeState.completed => (
        cor,
        SizedBox.square(
          dimension: 38,
          child: CustomPaint(painter: _VistoPainter(_festa)),
        ),
      ),
      TrailNodeState.current => (
        destaque,
        const Icon(Icons.play_arrow_rounded, size: 42, color: Colors.white),
      ),
      TrailNodeState.open => (
        Colors.white,
        Text('${widget.indice + 1}', style: ProgressStyle.title(24, cor)),
      ),
      TrailNodeState.locked => (
        ProgressStyle.neutral,
        const Icon(Icons.lock_rounded, size: 30, color: Color(0xFF94A3B8)),
      ),
    };

    final circulo = Container(
      width: lado,
      height: lado,
      decoration: BoxDecoration(
        color: fundo,
        shape: BoxShape.circle,
        // Círculo chapado, sem relevo nem sombra
        border: switch (no.state) {
          TrailNodeState.open => Border.all(color: cor, width: 3),
          TrailNodeState.locked => Border.all(
            color: ProgressStyle.border,
            width: 2,
          ),
          _ => null,
        },
      ),
      alignment: Alignment.center,
      child: simbolo,
    );

    // Halo e anel são concêntricos ao círculo: os dois ocupam o mesmo
    // quadrado de lado [lado]
    final face = SizedBox.square(
      dimension: lado,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (_atual) ...[
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _pulso,
                builder: (_, _) => Transform.scale(
                  scale:
                      1 +
                      (_folgaAnel / (_Caminho._lado / 2)) +
                      0.4 * _pulso.value,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: destaque.withValues(
                        alpha: 0.25 * (1 - _pulso.value),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: -_folgaAnel,
              top: -_folgaAnel,
              right: -_folgaAnel,
              bottom: -_folgaAnel,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  // Fundo branco: a linha do caminho não aparece na folga
                  color: Colors.white,
                  border: Border.all(
                    color: destaque.withValues(alpha: 0.4),
                    width: 3,
                  ),
                ),
              ),
            ),
          ],
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _festa,
              child: circulo,
              builder: (_, filho) {
                // Salta passando do tamanho e assenta
                final escala = _festa.isAnimating
                    ? _salto.transform(_festa.value)
                    : 1.0;
                return Transform.scale(scale: escala, child: filho);
              },
            ),
          ),
          // O confete sai da árvore quando termina
          if (_festa.isAnimating)
            Positioned(
              left: -60,
              top: -60,
              right: -60,
              bottom: -60,
              child: ConfettiBurst(
                key: ValueKey(_festas),
                preset: ConfettiPreset.node,
              ),
            ),
        ],
      ),
    );

    final direita = widget.nomeADireita;
    final nome = Flexible(
      child: Text(
        no.problem.title,
        textAlign: direita ? TextAlign.left : TextAlign.right,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: no.state == TrailNodeState.locked
            ? ProgressStyle.text(12.5)
            : ProgressStyle.strong(12.5),
      ),
    );

    // Entrada em cascata, com um leve salto a partir do círculo
    final atraso = math.min(widget.indice, 8) * 90;
    final total = 400 + atraso;
    return Semantics(
      button: true,
      label: '${widget.indice + 1}. ${no.problem.title}: ${no.state.label}',
      excludeSemantics: true,
      child: Reveal(
        trigger: widget.trigger,
        waitUntilSeen: false,
        duration: Duration(milliseconds: total),
        curve: Interval(atraso / total, 1, curve: Curves.easeOutBack),
        builder: (_, t) => Opacity(
          opacity: t.clamp(0, 1),
          child: Transform.scale(
            scale: 0.6 + 0.4 * t,
            alignment: direita ? Alignment.centerLeft : Alignment.centerRight,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _tocar,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: direita
                    ? [PressScale(child: face), const SizedBox(width: 24), nome]
                    : [
                        nome,
                        const SizedBox(width: 24),
                        PressScale(child: face),
                      ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Visto branco do círculo concluído. Durante a comemoração [festa] ele se
/// desenha da ponta curta para a longa; fora dela fica inteiro.
class _VistoPainter extends CustomPainter {
  final Animation<double> festa;

  _VistoPainter(this.festa) : super(repaint: festa);

  static const _a = Offset(0.2, 0.52);
  static const _b = Offset(0.42, 0.72);
  static const _c = Offset(0.8, 0.3);

  @override
  void paint(Canvas canvas, Size tamanho) {
    final p = festa.isAnimating
        ? Curves.easeOut.transform(((festa.value - 0.1) / 0.45).clamp(0, 1))
        : 1.0;
    if (p == 0) return;
    // Duas retas com ponta redonda (a junta fica redonda): sem Path por quadro
    final tinta = _tinta..strokeWidth = tamanho.width * 0.12;
    final l1 = (_b - _a).distance;
    final l2 = (_c - _b).distance;
    final feito = p * (l1 + l2);
    Offset px(Offset o) => Offset(o.dx * tamanho.width, o.dy * tamanho.height);
    final fim1 = Offset.lerp(_a, _b, (feito / l1).clamp(0, 1))!;
    canvas.drawLine(px(_a), px(fim1), tinta);
    if (feito > l1) {
      final fim2 = Offset.lerp(_b, _c, ((feito - l1) / l2).clamp(0, 1))!;
      canvas.drawLine(px(_b), px(fim2), tinta);
    }
  }

  static final _tinta = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  bool shouldRepaint(_VistoPainter antigo) => antigo.festa != festa;
}
