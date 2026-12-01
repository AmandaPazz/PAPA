import 'package:flutter/material.dart';

import 'progress_style.dart';
import 'trail_style.dart';

OverlayEntry? _atual;

/// Mostra [message] num aviso flutuante no topo da tela, que some sozinho.
/// Um novo aviso substitui o anterior.
void showTrailToast(
  BuildContext context,
  String message, {
  IconData icon = Icons.lock_rounded,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  if (_atual?.mounted ?? false) _atual!.remove();
  late final OverlayEntry entrada;
  entrada = OverlayEntry(
    builder: (_) => TrailToast(
      message: message,
      icon: icon,
      onDone: () {
        if (entrada.mounted) entrada.remove();
        if (_atual == entrada) _atual = null;
      },
    ),
  );
  _atual = entrada;
  overlay.insert(entrada);
}

/// Aviso arredondado: entra deslizando, fica [visible] e sai esmaecendo. Com
/// animações reduzidas aparece e some sem movimento.
class TrailToast extends StatefulWidget {
  final String message;
  final IconData icon;
  final Duration visible;
  final VoidCallback onDone;

  const TrailToast({
    super.key,
    required this.message,
    required this.onDone,
    this.icon = Icons.lock_rounded,
    this.visible = const Duration(milliseconds: 2400),
  });

  @override
  State<TrailToast> createState() => _TrailToastState();
}

class _TrailToastState extends State<TrailToast>
    with SingleTickerProviderStateMixin {
  static const _transicao = Duration(milliseconds: 220);

  // Entrada, espera e saída numa só animação: nenhum Timer solto
  late final _controle = AnimationController(
    vsync: this,
    duration: _transicao * 2 + widget.visible,
  );

  late final double _fimEntrada =
      _transicao.inMilliseconds / _controle.duration!.inMilliseconds;

  @override
  void initState() {
    super.initState();
    // Também com animações reduzidas: é o relógio que fecha o aviso
    _controle.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  /// 0 fora da tela, 1 visível.
  double _presenca(double t) {
    if (t < _fimEntrada) return Curves.easeOutCubic.transform(t / _fimEntrada);
    if (t > 1 - _fimEntrada) return (1 - t) / _fimEntrada;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final semMovimento = MediaQuery.disableAnimationsOf(context);
    final cartao = DecoratedBox(
      decoration: BoxDecoration(
        color: ProgressStyle.dark,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: ProgressStyle.dark.withValues(alpha: 0.18),
            offset: const Offset(0, 6),
            blurRadius: 16,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: const BoxDecoration(
                color: TrailStyle.accent,
                shape: BoxShape.circle,
              ),
              child: Icon(widget.icon, size: 18, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                widget.message,
                style: ProgressStyle.strong(13.5, Colors.white),
              ),
            ),
          ],
        ),
      ),
    );

    return Positioned(
      left: 16,
      right: 16,
      top: MediaQuery.paddingOf(context).top + 12,
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          liveRegion: true,
          child: semMovimento
              ? cartao
              : AnimatedBuilder(
                  animation: _controle,
                  child: cartao,
                  builder: (_, filho) {
                    final p = _presenca(_controle.value);
                    return Opacity(
                      opacity: p.clamp(0, 1),
                      child: Transform.translate(
                        offset: Offset(0, -24 * (1 - p)),
                        child: filho,
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
