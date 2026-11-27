import 'dart:async';

import 'package:flutter/material.dart';

import '../components/lab_block_card.dart';
import '../components/lab_complexity_chart.dart';
import '../components/lab_widgets.dart';
import '../components/progress_style.dart';
import '../components/trail_style.dart';
import '../models/lab_challenge.dart';

/// Solução ótima rodando passo a passo numa cópia das estruturas do
/// exemplo: legenda, contador de operações, Play/Pausa, Próximo passo,
/// Reiniciar e velocidade.
class LabSolutionScreen extends StatefulWidget {
  final LabChallenge challenge;
  final String title;

  const LabSolutionScreen({
    super.key,
    required this.challenge,
    required this.title,
  });

  @override
  State<LabSolutionScreen> createState() => _LabSolutionScreenState();
}

class _LabSolutionScreenState extends State<LabSolutionScreen> {
  late final _passos = widget.challenge.solutionSteps();
  int _atual = 0;
  double _velocidade = 1;
  Timer? _relogio;

  bool get _tocando => _relogio != null;
  bool get _noFim => _atual == _passos.length - 1;

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  void _proximo() {
    if (_noFim) {
      _pausar();
      return;
    }
    setState(() => _atual++);
    if (_noFim) _pausar();
  }

  void _tocar() {
    if (_noFim) setState(() => _atual = 0);
    _relogio?.cancel();
    setState(() {
      _relogio = Timer.periodic(
        Duration(milliseconds: (1800 / _velocidade).round()),
        (_) => _proximo(),
      );
    });
  }

  void _pausar() {
    _relogio?.cancel();
    if (mounted) setState(() => _relogio = null);
  }

  void _reiniciar() {
    _pausar();
    setState(() => _atual = 0);
  }

  void _mudarVelocidade(double v) {
    setState(() => _velocidade = v);
    if (_tocando) _tocar();
  }

  @override
  Widget build(BuildContext context) {
    final passo = _passos[_atual];
    return Scaffold(
      backgroundColor: ProgressStyle.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text('Solução ótima', style: ProgressStyle.title(18)),
      ),
      bottomNavigationBar: _Controles(
        tocando: _tocando,
        velocidade: _velocidade,
        noFim: _noFim,
        onPlay: _tocando ? _pausar : _tocar,
        onProximo: _noFim
            ? null
            : () {
                _pausar();
                _proximo();
              },
        onReiniciar: _atual == 0 ? null : _reiniciar,
        onVelocidade: _mudarVelocidade,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          _Legenda(
            titulo: widget.title,
            texto: passo.caption,
            atual: _atual,
            total: _passos.length,
            operacoes: passo.operations,
          ),
          const SizedBox(height: 14),
          for (final bloco in passo.blocks)
            Padding(
              key: ValueKey(bloco.id),
              padding: const EdgeInsets.only(bottom: 12),
              child: LabCard(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(bloco.title, style: ProgressStyle.title(15)),
                    const SizedBox(height: 8),
                    conteudoDoBloco(bloco, () {}, readOnly: true),
                  ],
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: () => mostrarComplexidade(context, widget.challenge),
            icon: const Icon(Icons.insights_rounded),
            label: const Text('Testar complexidade'),
            style: OutlinedButton.styleFrom(
              foregroundColor: ProgressStyle.blue,
              minimumSize: const Size(48, 50),
              side: const BorderSide(color: ProgressStyle.blue),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Legenda do passo atual, com o progresso e o contador de operações.
class _Legenda extends StatelessWidget {
  final String titulo;
  final String texto;
  final int atual;
  final int total;
  final int operacoes;

  const _Legenda({
    required this.titulo,
    required this.texto,
    required this.atual,
    required this.total,
    required this.operacoes,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ProgressStyle.softBlue,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: TrailTag(
                  text: 'Passo ${atual + 1} de $total',
                  color: ProgressStyle.blue,
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                container: true,
                label: 'Operações: $operacoes',
                excludeSemantics: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: TrailStyle.accent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.bolt_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      TweenAnimationBuilder<double>(
                        key: ValueKey(operacoes),
                        tween: Tween(begin: 1.3, end: 1),
                        duration: labDuration(context, 260),
                        curve: Curves.easeOutBack,
                        builder: (_, escala, filho) =>
                            Transform.scale(scale: escala, child: filho),
                        child: Text(
                          '$operacoes operações',
                          style: ProgressStyle.strong(12, Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(titulo, style: ProgressStyle.text(12.5)),
          const SizedBox(height: 4),
          Semantics(
            container: true,
            liveRegion: true,
            child: AnimatedSwitcher(
              duration: labDuration(context, 250),
              child: Text(
                texto,
                key: ValueKey(atual),
                style: ProgressStyle.title(15.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Controles extends StatelessWidget {
  final bool tocando;
  final double velocidade;
  final bool noFim;
  final VoidCallback onPlay;
  final VoidCallback? onProximo;
  final VoidCallback? onReiniciar;
  final ValueChanged<double> onVelocidade;

  const _Controles({
    required this.tocando,
    required this.velocidade,
    required this.noFim,
    required this.onPlay,
    required this.onProximo,
    required this.onReiniciar,
    required this.onVelocidade,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: ProgressStyle.dark.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final v in const [0.5, 1.0, 2.0]) ...[
                    LabPillButton(
                      label: '${v == 0.5 ? '0,5' : v.round()}x',
                      selected: velocidade == v,
                      onPressed: () => onVelocidade(v),
                    ),
                    if (v != 2.0) const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  LabIconButton(
                    icon: Icons.replay_rounded,
                    tooltip: 'Reiniciar',
                    onPressed: onReiniciar,
                  ),
                  SizedBox(
                    width: 64,
                    height: 64,
                    child: FilledButton(
                      onPressed: onPlay,
                      style: FilledButton.styleFrom(
                        backgroundColor: TrailStyle.accent,
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                      ),
                      child: Icon(
                        tocando
                            ? Icons.pause_rounded
                            : noFim
                            ? Icons.replay_rounded
                            : Icons.play_arrow_rounded,
                        size: 34,
                        semanticLabel: tocando ? 'Pausar' : 'Tocar',
                      ),
                    ),
                  ),
                  LabIconButton(
                    icon: Icons.skip_next_rounded,
                    tooltip: 'Próximo passo',
                    onPressed: onProximo,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
