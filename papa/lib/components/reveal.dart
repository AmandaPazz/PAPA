import 'dart:math';

import 'package:flutter/material.dart';

/// Anima de 0 a 1 quando aparece na tela pela primeira vez e de novo sempre que
/// [trigger] muda (ex.: um novo resumo depois do quiz).
///
/// Espera até ser realmente visto: não anima numa aba escondida, atrás de outra
/// tela nem abaixo da dobra. Com animações reduzidas, já mostra o final.
class Reveal extends StatefulWidget {
  /// Valor que reinicia a animação quando muda.
  final Object? trigger;

  /// Espera entrar na área visível da rolagem. Desligue quando o conteúdo no
  /// estado 0 fica invisível e a lista pode encolher sem rolar.
  final bool waitUntilSeen;
  final Duration duration;
  final Curve curve;
  final Widget Function(BuildContext context, double t) builder;

  const Reveal({
    super.key,
    this.trigger,
    this.waitUntilSeen = true,
    this.duration = const Duration(milliseconds: 900),
    this.curve = Curves.easeOutCubic,
    required this.builder,
  });

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  // Folga abaixo da tela: um cartão que encolhe pode puxar outros para cima
  // sem rolagem, e eles não podem ficar parados no zero
  static const _folga = 160.0;

  late final _controle = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late var _animacao = CurvedAnimation(parent: _controle, curve: widget.curve);
  ScrollPosition? _rolagem;
  bool _pendente = true;
  bool _visivel = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visivel = TickerMode.valuesOf(context).enabled;
    final rolagem = Scrollable.maybeOf(context)?.position;
    if (rolagem != _rolagem) {
      _rolagem?.removeListener(_tentar);
      _rolagem = rolagem?..addListener(_tentar);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _pendente = false;
      _controle.value = 1;
    }
    _agendar();
  }

  @override
  void didUpdateWidget(Reveal antigo) {
    super.didUpdateWidget(antigo);
    _controle.duration = widget.duration;
    if (widget.curve != antigo.curve) {
      _animacao.dispose();
      _animacao = CurvedAnimation(parent: _controle, curve: widget.curve);
    }
    if (widget.trigger != antigo.trigger &&
        !MediaQuery.disableAnimationsOf(context)) {
      _pendente = true;
      _controle.value = 0;
    }
    _agendar();
  }

  void _agendar() {
    if (!_pendente) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _tentar());
  }

  void _tentar() {
    if (!mounted || !_pendente || !_visivel) return;
    final caixa = context.findRenderObject();
    if (caixa is! RenderBox || !caixa.hasSize) return;
    final topo = caixa.localToGlobal(Offset.zero).dy;
    if (widget.waitUntilSeen &&
        topo > MediaQuery.sizeOf(context).height + _folga) {
      return;
    }
    _pendente = false;
    _controle.forward(from: 0);
  }

  @override
  void dispose() {
    _rolagem?.removeListener(_tentar);
    _animacao.dispose();
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animacao,
    builder: (context, _) => widget.builder(context, _animacao.value),
  );
}

/// Cartão que surge subindo e clareando; [index] atrasa em cascata.
class RevealCard extends StatelessWidget {
  final int index;
  final Widget child;

  const RevealCard({super.key, this.index = 0, required this.child});

  @override
  Widget build(BuildContext context) {
    final atraso = min(index, 6) * 70;
    final total = 350 + atraso;
    return Reveal(
      waitUntilSeen: false,
      duration: Duration(milliseconds: total),
      curve: Interval(atraso / total, 1, curve: Curves.easeOutCubic),
      builder: (_, t) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - t)),
          child: child,
        ),
      ),
    );
  }
}

/// Número que conta de 0 até [value]. [format] transforma o valor em texto.
class CountUp extends StatelessWidget {
  final double value;
  final Object? trigger;
  final String Function(double value) format;
  final TextStyle style;

  const CountUp({
    super.key,
    required this.value,
    required this.trigger,
    required this.format,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    // O leitor de tela lê só o valor final
    return Semantics(
      label: format(value),
      excludeSemantics: true,
      child: Reveal(
        trigger: trigger,
        builder: (_, t) => Text(format(value * t), style: style),
      ),
    );
  }
}
