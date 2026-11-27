import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../components/lab_finish_card.dart';
import '../components/lab_widgets.dart';
import '../components/progress_style.dart';
import '../components/trail_celebration.dart';
import '../components/trail_style.dart';
import '../models/lab_steps.dart';
import '../services/lab_service.dart';
import '../services/lab_storage.dart';

/// "Monte os passos": os passos da solução embaralhados para pôr em ordem,
/// arrastando ou tocando em um e depois no outro.
class LabStepsScreen extends StatefulWidget {
  final LabProblem problem;
  final LabStorage storage;

  /// Sorteio do embaralhamento (fixo nos testes).
  final math.Random? random;

  const LabStepsScreen({
    super.key,
    required this.problem,
    this.storage = const LabStorage(),
    this.random,
  });

  @override
  State<LabStepsScreen> createState() => _LabStepsScreenState();
}

class _LabStepsScreenState extends State<LabStepsScreen> {
  late final _passos = passosDaLogica(widget.problem.logic);
  late var _exercicio = StepsExercise.shuffled(_passos.length, widget.random);

  /// Posição tocada esperando o segundo toque.
  int? _escolhida;

  /// Posições erradas na última verificação (balançam).
  Set<int> _erradas = {};
  int _rodada = 0;
  LabStepsBest? _melhor;
  bool _confete = false;

  void _tocar(int posicao) {
    if (_exercicio.locked.contains(posicao)) return;
    setState(() {
      final escolhida = _escolhida;
      if (escolhida == null) {
        _escolhida = posicao;
      } else {
        _exercicio.swap(escolhida, posicao);
        _escolhida = null;
      }
      _erradas = {};
    });
  }

  void _mover(int de, int para) => setState(() {
    _exercicio.move(de, para);
    _escolhida = null;
    _erradas = {};
  });

  Future<void> _verificar() async {
    final resultado = _exercicio.verify();
    setState(() {
      _escolhida = null;
      _erradas = resultado.wrong;
      _rodada++;
    });
    if (_exercicio.solved) await _terminar();
  }

  Future<void> _dica() async {
    setState(() {
      _exercicio.hint();
      _escolhida = null;
      _erradas = {};
    });
    if (_exercicio.solved) await _terminar();
  }

  Future<void> _terminar() async {
    final melhor = await widget.storage.saveStepsResult(
      widget.problem.id,
      LabStepsBest(_exercicio.checks, _exercicio.hints),
    );
    if (!mounted) return;
    setState(() {
      _melhor = melhor;
      _confete = true;
    });
  }

  void _recomecar() => setState(() {
    _exercicio = StepsExercise.shuffled(_passos.length, widget.random);
    _escolhida = null;
    _erradas = {};
    _melhor = null;
  });

  @override
  Widget build(BuildContext context) {
    final resolvido = _exercicio.solved && _passos.length >= 2;
    return Scaffold(
      backgroundColor: ProgressStyle.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text('Monte os passos', style: ProgressStyle.title(18)),
      ),
      bottomNavigationBar: _passos.length < 2 || resolvido
          ? null
          : _Acoes(onDica: _dica, onVerificar: _verificar),
      body: Stack(
        children: [
          if (_passos.length < 2)
            const _SemPassos()
          else
            ReorderableListView.builder(
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.only(bottom: 24),
              header: _Topo(
                problema: widget.problem,
                verificacoes: _exercicio.checks,
                dicas: _exercicio.hints,
              ),
              footer: resolvido
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      child: LabFinishCard(
                        title: 'Passos em ordem!',
                        message: [
                          'Você montou a solução de ${widget.problem.title}.',
                          if (_melhor case final m?)
                            'Seu recorde: ${formatarQuantidade(m.checks, 'verificação', 'verificações')} '
                                'e ${formatarQuantidade(m.hints, 'dica', 'dicas')}.',
                        ].join(' '),
                        stats: [
                          LabStat(
                            'Verificações',
                            '${_exercicio.checks}',
                            ProgressStyle.blue,
                          ),
                          LabStat(
                            'Dicas',
                            '${_exercicio.hints}',
                            TrailStyle.accent,
                          ),
                        ],
                        actions: [
                          FilledButton(
                            style: TrailStyle.ctaButton,
                            onPressed: _recomecar,
                            child: const Text('Jogar de novo'),
                          ),
                        ],
                      ),
                    )
                  : null,
              itemCount: _passos.length,
              onReorderItem: _mover,
              proxyDecorator: (filho, _, _) =>
                  Material(color: Colors.transparent, child: filho),
              itemBuilder: (context, posicao) {
                final passo = _exercicio.order[posicao];
                return _Passo(
                  key: ValueKey(passo),
                  posicao: posicao,
                  texto: _passos[passo],
                  travado: _exercicio.locked.contains(posicao),
                  escolhido: _escolhida == posicao,
                  errado: _erradas.contains(posicao),
                  rodada: _rodada,
                  onTap: () => _tocar(posicao),
                );
              },
            ),
          if (_confete)
            Positioned.fill(
              child: ConfettiBurst(
                preset: ConfettiPreset.cannons,
                onEnd: () => setState(() => _confete = false),
              ),
            ),
        ],
      ),
    );
  }
}

class _Topo extends StatelessWidget {
  final LabProblem problema;
  final int verificacoes;
  final int dicas;

  const _Topo({
    required this.problema,
    required this.verificacoes,
    required this.dicas,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ProgressStyle.softBlue,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TrailTag(
            text: '${problema.id}. ${problema.title}',
            color: ProgressStyle.blue,
          ),
          const SizedBox(height: 8),
          Text(
            'Coloque os passos da solução na ordem certa.',
            style: ProgressStyle.title(16),
          ),
          const SizedBox(height: 4),
          Text(
            'Arraste pela alça ou toque em um passo e depois em outro para '
            'trocar os dois.',
            style: ProgressStyle.text(12.5),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              TrailTag(
                text: 'Verificações: $verificacoes',
                color: ProgressStyle.blue,
              ),
              TrailTag(text: 'Dicas: $dicas', color: TrailStyle.accent),
            ],
          ),
        ],
      ),
    );
  }
}

/// Um passo: travado fica verde; errado balança; escolhido fica azul.
class _Passo extends StatelessWidget {
  final int posicao;
  final String texto;
  final bool travado;
  final bool escolhido;
  final bool errado;

  /// Muda a cada verificação para o balanço tocar de novo.
  final int rodada;
  final VoidCallback onTap;

  const _Passo({
    super.key,
    required this.posicao,
    required this.texto,
    required this.travado,
    required this.escolhido,
    required this.errado,
    required this.rodada,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final duracao = labDuration(context, 280);
    final cor = travado
        ? ProgressStyle.green
        : escolhido
        ? ProgressStyle.blue
        : errado
        ? ProgressStyle.red
        : ProgressStyle.border;
    final cartao = AnimatedContainer(
      duration: duracao,
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      decoration: BoxDecoration(
        color: travado
            ? TrailStyle.tint(ProgressStyle.green)
            : escolhido
            ? ProgressStyle.softBlue
            : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cor, width: travado || escolhido ? 2 : 1),
        boxShadow: travado ? null : TrailStyle.floatingShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: travado ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: duracao,
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: travado
                        ? ProgressStyle.green
                        : ProgressStyle.softBlue,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: travado
                      ? TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: duracao,
                          curve: Curves.easeOutBack,
                          builder: (_, t, filho) =>
                              Transform.scale(scale: t, child: filho),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        )
                      : Text(
                          '${posicao + 1}',
                          style: ProgressStyle.title(14, ProgressStyle.blue),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    texto,
                    style: ProgressStyle.text(13.5, ProgressStyle.dark),
                  ),
                ),
                if (travado)
                  const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(
                      Icons.lock_rounded,
                      size: 18,
                      color: ProgressStyle.green,
                    ),
                  )
                else
                  ReorderableDragStartListener(
                    index: posicao,
                    child: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        color: ProgressStyle.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      label:
          'Posição ${posicao + 1}: $texto'
          '${travado ? ', certo' : ''}${escolhido ? ', escolhido' : ''}',
      child: errado
          ? TweenAnimationBuilder<double>(
              key: ValueKey('tremor_$rodada'),
              tween: Tween(begin: 0, end: 1),
              duration: labDuration(context, 420),
              builder: (_, t, filho) => Transform.translate(
                offset: Offset(math.sin(t * math.pi * 6) * 8 * (1 - t), 0),
                child: filho,
              ),
              child: cartao,
            )
          : cartao,
    );
  }
}

class _Acoes extends StatelessWidget {
  final VoidCallback onDica;
  final VoidCallback onVerificar;

  const _Acoes({required this.onDica, required this.onVerificar});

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
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onDica,
                  icon: const Icon(Icons.lightbulb_outline_rounded),
                  label: const Text('Dica'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TrailStyle.accent,
                    minimumSize: const Size(48, 52),
                    side: const BorderSide(color: TrailStyle.accent),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: onVerificar,
                  style: FilledButton.styleFrom(
                    backgroundColor: ProgressStyle.blue,
                    minimumSize: const Size(48, 52),
                    textStyle: ProgressStyle.title(15, Colors.white),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Verificar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SemPassos extends StatelessWidget {
  const _SemPassos();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'Este problema ainda não tem passos para montar.',
          textAlign: TextAlign.center,
          style: ProgressStyle.title(16),
        ),
      ),
    );
  }
}
