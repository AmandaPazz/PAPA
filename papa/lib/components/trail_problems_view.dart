import 'package:flutter/material.dart';

import '../controllers/progress_controller.dart';
import '../controllers/trail_progress.dart';
import '../models/trail.dart';
import '../services/progress_calculator.dart';
import 'progress_style.dart';
import 'trail_style.dart';
import 'reveal.dart';
import 'trail_cards.dart';
import 'trail_filter.dart';

/// Texto sem acentos e em minúsculas, para a busca.
String semAcento(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final minusculo = texto.toLowerCase();
  final saida = StringBuffer();
  for (final letra in minusculo.split('')) {
    final i = de.indexOf(letra);
    saida.write(i < 0 ? letra : para[i]);
  }
  return saida.toString();
}

/// Problemas cujo título contém [busca] (sem ligar para acentos) e que batem
/// com o tópico e a dificuldade escolhidos (nulo = todos).
List<Map<String, dynamic>> filtrarProblemas(
  List<Map<String, dynamic>> problemas, {
  String busca = '',
  String? topico,
  String? dificuldade,
}) {
  final termo = semAcento(busca.trim());
  return [
    for (final p in problemas)
      if (semAcento(p['title']?.toString() ?? '').contains(termo) &&
          (topico == null || p['topic'] == topico) &&
          (dificuldade == null || p['difficulty'] == dificuldade))
        p,
  ];
}

/// Corpo da aba Problemas: trilhas no topo e, embaixo, a lista completa com
/// busca e filtros (tudo no próprio aparelho).
class TrailProblemsView extends StatefulWidget {
  final List<Map<String, dynamic>> problems;
  final Future<void> Function() onRefresh;
  final Widget Function(Map<String, dynamic> problema) cardBuilder;

  /// Por padrão, o progresso compartilhado das trilhas.
  final ProgressController? controller;

  /// Conteúdo logo abaixo das trilhas (ex.: o cartão do Laboratório).
  final Widget? belowTrails;

  const TrailProblemsView({
    super.key,
    required this.problems,
    required this.onRefresh,
    required this.cardBuilder,
    this.controller,
    this.belowTrails,
  });

  @override
  State<TrailProblemsView> createState() => _TrailProblemsViewState();
}

class _TrailProblemsViewState extends State<TrailProblemsView> {
  late final _progresso = widget.controller ?? trailProgress;
  final _busca = TextEditingController();
  final _rolagemTrilhas = ScrollController();

  // Trilha que a lista horizontal já centralizou
  String? _centrada;

  static const _larguraCartao = 230.0;
  static const _espaco = 12.0;
  static const _margem = 20.0;
  String? _topico;
  String? _dificuldade;

  @override
  void dispose() {
    _busca.dispose();
    _rolagemTrilhas.dispose();
    super.dispose();
  }

  /// Centraliza a trilha em foco na lista horizontal quando ela muda, só com
  /// a aba visível. Anima, a não ser com animações reduzidas.
  void _centralizarFoco(
    BuildContext local,
    List<TrailProgress> lista,
    TrailProgress? foco,
  ) {
    if (foco == null ||
        foco.trail.id == _centrada ||
        !TickerMode.valuesOf(local).enabled) {
      return;
    }
    _centrada = foco.trail.id;
    final indice = lista.indexOf(foco);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_rolagemTrilhas.hasClients) return;
      final posicao = _rolagemTrilhas.position;
      final alvo =
          (_margem +
                  indice * (_larguraCartao + _espaco) +
                  _larguraCartao / 2 -
                  posicao.viewportDimension / 2)
              .clamp(posicao.minScrollExtent, posicao.maxScrollExtent);
      if (MediaQuery.disableAnimationsOf(context)) {
        _rolagemTrilhas.jumpTo(alvo);
      } else {
        _rolagemTrilhas.animateTo(
          alvo,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  void _limpar() => setState(() {
    _busca.clear();
    _topico = null;
    _dificuldade = null;
  });

  @override
  Widget build(BuildContext context) {
    final lista = filtrarProblemas(
      widget.problems,
      busca: _busca.text,
      topico: _topico,
      dificuldade: _dificuldade,
    );
    final topicos = {
      for (final p in widget.problems)
        if (p['topic'] != null) p['topic'].toString(),
    };
    final dificuldades = [
      for (final d in const ['easy', 'medium', 'hard'])
        if (widget.problems.any((p) => p['difficulty'] == d)) d,
    ];

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([widget.onRefresh(), _progresso.refresh()]);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: const Align(
                alignment: Alignment.centerLeft,
                child: BetaTitle('Trilhas'),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: TrailsLoader(
              controller: _progresso,
              placeholderHeight: 230,
              builder: (context, trilhas, c) {
                final foco = trilhaEmFoco(trilhas);
                _centralizarFoco(context, trilhas, foco);
                return SingleChildScrollView(
                  controller: _rolagemTrilhas,
                  scrollDirection: Axis.horizontal,
                  // Folga em cima e embaixo: a sombra dos cartões não é cortada
                  padding: const EdgeInsets.fromLTRB(_margem, 12, _margem, 28),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, t) in trilhas.indexed)
                          Padding(
                            padding: const EdgeInsets.only(right: _espaco),
                            child: SizedBox(
                              width: _larguraCartao,
                              child: RevealCard(
                                index: i,
                                child: TrailCard(
                                  progress: t,
                                  heroTag: ('lista', t.trail.id),
                                  trigger: c.summary,
                                  focused: t == foco,
                                  onTap: () => abrirTrilha(context, t, c, (
                                    'lista',
                                    t.trail.id,
                                  )),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (widget.belowTrails case final abaixo?)
            SliverToBoxAdapter(child: abaixo),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Todos os problemas', style: ProgressStyle.title(18)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _busca,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Buscar pelo título',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _busca.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpar busca',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(_busca.clear),
                            ),
                      filled: true,
                      fillColor: ProgressStyle.neutral,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TrailFilterChip(
                        name: 'Dificuldade',
                        value: _dificuldade,
                        options: {
                          for (final d in dificuldades)
                            d: ProgressCalculator.rotuloDificuldade(d),
                        },
                        onChanged: (v) => setState(() => _dificuldade = v),
                      ),
                      TrailFilterChip(
                        name: 'Tópico',
                        value: _topico,
                        options: {
                          for (final t in topicos)
                            t: ProgressCalculator.rotuloTopico(t),
                        },
                        onChanged: (v) => setState(() => _topico = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lista.length == widget.problems.length
                        ? '${lista.length} problemas'
                        : '${lista.length} de ${widget.problems.length} '
                              'problemas',
                    style: ProgressStyle.text(12.5),
                  ),
                ],
              ),
            ),
          ),
          if (lista.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Text(
                      'Nenhum problema encontrado.',
                      style: ProgressStyle.strong(14),
                    ),
                    TextButton(
                      onPressed: _limpar,
                      child: const Text('Limpar filtros'),
                    ),
                  ],
                ),
              ),
            ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverList.builder(
              itemCount: lista.length,
              itemBuilder: (_, i) => Padding(
                key: ValueKey(lista[i]['id']),
                padding: const EdgeInsets.only(bottom: 12),
                child: widget.cardBuilder(lista[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
