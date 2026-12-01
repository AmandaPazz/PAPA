import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controllers/progress_controller.dart';
import '../controllers/trail_progress.dart';
import '../models/trail.dart';
import '../screens/problem_detail_screen.dart';
import '../screens/trail_screen.dart';
import '../services/trail_celebrations.dart';
import 'progress_charts.dart';
import 'progress_style.dart';
import 'trail_celebration.dart';
import 'trail_emblem.dart';
import 'trail_style.dart';
import 'trail_toast.dart';

/// Dica das trilhas fechadas.
final dicaTrilhaFechada = 'Conclua ${trilhas.first.name} para liberar';

/// Abre a tela da trilha; fechada, só mostra a dica.
void abrirTrilha(
  BuildContext context,
  TrailProgress trilha,
  ProgressController controller,
  Object heroTag,
) {
  if (trilha.locked) {
    showTrailToast(context, dicaTrilhaFechada);
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(
      settings: const RouteSettings(name: TrailScreen.routeName),
      builder: (_) => TrailScreen(
        trailId: trilha.trail.id,
        controller: controller,
        heroTag: heroTag,
      ),
    ),
  );
}

/// Abre o detalhe do problema (o mesmo fluxo do resto do app).
void abrirProblema(BuildContext context, int problemId) => Navigator.push(
  context,
  MaterialPageRoute(builder: (_) => ProblemDetailScreen(problemId: problemId)),
);

/// Carrega o progresso e monta [builder] com as trilhas; enquanto isso mostra
/// um bloco cinza, e um aviso se der erro.
class TrailsLoader extends StatefulWidget {
  /// Por padrão, o progresso compartilhado das trilhas.
  final ProgressController? controller;
  final double placeholderHeight;
  final Widget Function(
    BuildContext context,
    List<TrailProgress> trilhas,
    ProgressController controller,
  )
  builder;

  const TrailsLoader({
    super.key,
    this.controller,
    required this.placeholderHeight,
    required this.builder,
  });

  @override
  State<TrailsLoader> createState() => _TrailsLoaderState();
}

class _TrailsLoaderState extends State<TrailsLoader> {
  late final _controller = widget.controller ?? trailProgress;

  @override
  void initState() {
    super.initState();
    // Depois do build: o load avisa os ouvintes na hora, e quem está em volta
    // (o início) também ouve este controller
    Future.microtask(_controller.load);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final resumo = _controller.summary;
        if (resumo != null) {
          return widget.builder(
            context,
            calcularTrilhas(resumo.problems),
            _controller,
          );
        }
        if (_controller.errorMessage == null) {
          return Semantics(
            label: 'Carregando trilhas',
            child: Container(
              height: widget.placeholderHeight,
              decoration: BoxDecoration(
                color: ProgressStyle.neutral,
                borderRadius: BorderRadius.circular(22),
              ),
            ),
          );
        }
        final saiu = _controller.isSignedOut;
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          decoration: BoxDecoration(
            color: ProgressStyle.neutral,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              const Icon(Icons.route_rounded, color: ProgressStyle.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  saiu
                      ? 'Entre na sua conta para seguir as trilhas.'
                      : 'Não foi possível carregar suas trilhas.',
                  style: ProgressStyle.text(13, ProgressStyle.dark),
                ),
              ),
              if (!saiu)
                TextButton(
                  onPressed: _controller.refresh,
                  child: const Text('Tentar de novo'),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Cartão grande de uma trilha (lista horizontal da aba Problemas).
class TrailCard extends StatelessWidget {
  final TrailProgress progress;
  final Object heroTag;
  final Object? trigger;
  final VoidCallback onTap;

  /// Trilha em foco (a atual ou a próxima): borda azul fina.
  final bool focused;

  const TrailCard({
    super.key,
    required this.progress,
    required this.heroTag,
    required this.trigger,
    required this.onTap,
    this.focused = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = progress.trail;
    final proximo = progress.next;
    final raio = BorderRadius.circular(22);

    final cor = progress.locked ? ProgressStyle.muted : TrailStyle.of(progress);
    // Concluída: borda, anel, etiqueta e visto verdes para destacar
    final concluida = progress.finished && progress.nodes.isNotEmpty;

    final Widget rodape;
    if (progress.locked) {
      rodape = _Linha(
        Icons.lock_rounded,
        dicaTrilhaFechada,
        ProgressStyle.muted,
      );
    } else if (progress.finished) {
      rodape = const TrailTag(
        text: 'Concluída',
        color: ProgressStyle.green,
        icon: Icons.check_rounded,
      );
    } else {
      rodape = _Linha(
        Icons.play_circle_fill_rounded,
        'Próximo: ${proximo?.title ?? ''}',
        TrailStyle.accent,
      );
    }

    // Fechada: o cartão balança de lado antes do aviso
    return _Tremor(
      ativo: progress.locked,
      onTap: onTap,
      builder: (tocar) => PressScale(
        // Cartão branco "flutuando": a sombra fica fora do recorte do toque
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: raio,
            boxShadow: TrailStyle.floatingShadow,
            border: concluida
                ? Border.all(color: ProgressStyle.green, width: 2)
                : focused
                ? Border.all(color: ProgressStyle.blue, width: 1.5)
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: raio,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: tocar,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Hero(
                          tag: heroTag,
                          child: TrailEmblem(
                            trail: t,
                            size: 60,
                            locked: progress.locked,
                            done: concluida,
                          ),
                        ),
                        const Spacer(),
                        if (!progress.locked)
                          TrailRing(
                            value: progress.fraction,
                            color: cor,
                            label:
                                '${progress.completed}/${progress.nodes.length}',
                            trigger: trigger,
                            size: 48,
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (!progress.locked &&
                        !progress.finished &&
                        progress.completed > 0) ...[
                      const TrailTag(
                        text: 'Em andamento',
                        color: TrailStyle.accent,
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      t.name,
                      style: ProgressStyle.title(
                        16,
                        progress.locked
                            ? ProgressStyle.muted
                            : ProgressStyle.dark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ProgressStyle.text(12.5),
                    ),
                    const Spacer(),
                    const SizedBox(height: 12),
                    rodape,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Linha extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _Linha(this.icon, this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ProgressStyle.strong(12.5, TrailStyle.ink(color)),
          ),
        ),
      ],
    );
  }
}

/// Cartão de trilhas do início: destaca a trilha em foco ([trilhaEmFoco]):
/// Primeiros Passos, a em andamento ou a próxima depois de concluir uma. Com
/// todas concluídas, lista as trilhas em verde.
class TrailHomeCard extends StatelessWidget {
  final ProgressController? controller;

  const TrailHomeCard({super.key, this.controller});

  @override
  Widget build(BuildContext context) {
    return TrailsLoader(
      controller: controller,
      placeholderHeight: 220,
      builder: (context, lista, c) {
        // Terminou Primeiros Passos por aqui (pelo "Continuar"): avisa uma vez
        if (TickerMode.valuesOf(context).enabled &&
            trailCelebrations.unlockedTrails(lista)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) mostrarTrilhasLiberadas(context);
          });
        }
        final entrada = lista.first;
        if (!entrada.finished) {
          return _Destaque(entrada, 'Sua primeira trilha', c);
        }
        final foco = trilhaEmFoco(lista);
        if (foco == null) return _TodasConcluidas(lista, c);
        // Em andamento ou, depois de concluir uma, a próxima na ordem
        final emAndamento = trilhaParaContinuar(lista) == foco;
        return _Destaque(
          foco,
          emAndamento ? 'Continue sua trilha' : 'Próxima trilha',
          c,
        );
      },
    );
  }
}

class _Destaque extends StatelessWidget {
  final TrailProgress progress;
  final String rotulo;
  final ProgressController controller;

  const _Destaque(this.progress, this.rotulo, this.controller);

  @override
  Widget build(BuildContext context) {
    final t = progress.trail;
    final proximo = progress.next;
    final raio = BorderRadius.circular(24);
    final heroTag = ('inicio', t.id);

    return PressScale(
      child: Material(
        color: Colors.transparent,
        borderRadius: raio,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: raio,
            color: TrailStyle.tint(t.color),
            border: Border.all(color: t.color.withValues(alpha: 0.2)),
          ),
          child: InkWell(
            onTap: () => abrirTrilha(context, progress, controller, heroTag),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: TrailTag(
                                    text: rotulo,
                                    color: progress.completed == 0
                                        ? t.color
                                        : TrailStyle.accent,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                betaPill,
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(t.name, style: ProgressStyle.title(20)),
                            const SizedBox(height: 4),
                            Text(
                              '${progress.completed} de '
                              '${progress.nodes.length} concluídos',
                              style: ProgressStyle.text(13, ProgressStyle.body),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Hero(
                        tag: heroTag,
                        child: TrailEmblem(trail: t, size: 72),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AnimatedBar(
                    value: progress.fraction,
                    trigger: controller.summary,
                    color: t.color,
                  ),
                  if (proximo != null) ...[
                    const SizedBox(height: 16),
                    _Linha(
                      Icons.play_circle_fill_rounded,
                      'Próximo: ${proximo.title}',
                      TrailStyle.accent,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () =>
                          abrirProblema(context, proximo.problemId),
                      style: TrailStyle.ctaButton,
                      child: Text(
                        progress.completed == 0 ? 'Começar' : 'Continuar',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Todas as trilhas concluídas: a lista delas em verde, para rever.
class _TodasConcluidas extends StatelessWidget {
  final List<TrailProgress> lista;
  final ProgressController controller;

  const _TodasConcluidas(this.lista, this.controller);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ProgressStyle.softBlue,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BetaTitle('Você concluiu todas as trilhas!'),
          const SizedBox(height: 4),
          Text(
            'Continue treinando com os problemas da lista.',
            style: ProgressStyle.text(13, ProgressStyle.body),
          ),
          for (final t in lista) ...[
            const SizedBox(height: 10),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () =>
                    abrirTrilha(context, t, controller, ('inicio', t.trail.id)),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Hero(
                        tag: ('inicio', t.trail.id),
                        child: TrailEmblem(
                          trail: t.trail,
                          size: 40,
                          done: true,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.trail.name, style: ProgressStyle.strong(14)),
                            const SizedBox(height: 2),
                            const TrailTag(
                              text: 'Concluída',
                              color: ProgressStyle.green,
                              icon: Icons.check_rounded,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: ProgressStyle.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Quando [ativo], o toque balança o [builder] de um lado para o outro e só
/// depois chama [onTap]; senão chama [onTap] direto. Com animações reduzidas
/// não balança.
class _Tremor extends StatefulWidget {
  final bool ativo;
  final VoidCallback onTap;
  final Widget Function(VoidCallback tocar) builder;

  const _Tremor({
    required this.ativo,
    required this.onTap,
    required this.builder,
  });

  @override
  State<_Tremor> createState() => _TremorState();
}

class _TremorState extends State<_Tremor> with SingleTickerProviderStateMixin {
  late final _controle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  void _tocar() {
    if (!widget.ativo || MediaQuery.disableAnimationsOf(context)) {
      widget.onTap();
      return;
    }
    _controle.forward(from: 0).whenComplete(() {
      if (mounted) widget.onTap();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controle,
      child: widget.builder(_tocar),
      builder: (_, filho) {
        // Três idas e voltas que vão diminuindo
        final t = _controle.value;
        return Transform.translate(
          offset: Offset(math.sin(t * math.pi * 6) * 9 * (1 - t), 0),
          child: filho,
        );
      },
    );
  }
}
