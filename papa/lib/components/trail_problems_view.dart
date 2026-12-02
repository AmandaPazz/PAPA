import 'package:flutter/material.dart';

import '../controllers/progress_controller.dart';
import '../controllers/trail_progress.dart';
import '../models/trail.dart';
import '../services/progress_calculator.dart';
import 'progress_style.dart';
import 'reveal.dart';
import 'trail_cards.dart';
import 'trail_filter.dart';
import 'trail_style.dart';

/// Lowercase, accent-stripped version of [text] for diacritic-insensitive search.
String stripDiacritics(String text) {
  const fromChars = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const toChars = 'aaaaaeeeeiiiiooooouuuuc';
  final lower = text.toLowerCase();
  final buffer = StringBuffer();
  for (final ch in lower.split('')) {
    final idx = fromChars.indexOf(ch);
    buffer.write(idx < 0 ? ch : toChars[idx]);
  }
  return buffer.toString();
}

/// Filters [problems] whose title matches [query] (ignoring accents) and whose
/// [topic] / [difficulty] match when provided (null = all).
List<Map<String, dynamic>> filterProblems(
  List<Map<String, dynamic>> problems, {
  String query = '',
  String? topic,
  String? difficulty,
}) {
  final term = stripDiacritics(query.trim());
  return [
    for (final p in problems)
      if (stripDiacritics(p['title']?.toString() ?? '').contains(term) &&
          (topic == null || p['topic'] == topic) &&
          (difficulty == null || p['difficulty'] == difficulty))
        p,
  ];
}

/// Body of the Problems tab: learning trails carousel on top followed by the
/// searchable, filterable full problem list (all computed on-device).
class TrailProblemsView extends StatefulWidget {
  final List<Map<String, dynamic>> problems;
  final Future<void> Function() onRefresh;
  final Widget Function(Map<String, dynamic> problem) cardBuilder;

  /// Defaults to the shared trail progress controller.
  final ProgressController? controller;

  /// Optional widget placed directly below the trails carousel (e.g., Logic Lab card).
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
  late final _progressController = widget.controller ?? trailProgress;
  final _searchController = TextEditingController();
  final _trailsScrollController = ScrollController();

  // Trail ID already centered in the horizontal carousel
  String? _centeredTrailId;

  static const _cardWidth = 230.0;
  static const _cardGap = 12.0;
  static const _horizontalPadding = 20.0;
  String? _selectedTopic;
  String? _selectedDifficulty;

  @override
  void dispose() {
    _searchController.dispose();
    _trailsScrollController.dispose();
    super.dispose();
  }

  /// Centers [focused] in the horizontal trail carousel when it changes and
  /// the tab is visible. Animates unless reduced motion is enabled.
  void _centerFocusedTrail(
    BuildContext localContext,
    List<TrailProgress> trailList,
    TrailProgress? focused,
  ) {
    if (focused == null ||
        focused.trail.id == _centeredTrailId ||
        !TickerMode.valuesOf(localContext).enabled) {
      return;
    }
    _centeredTrailId = focused.trail.id;
    final index = trailList.indexOf(focused);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_trailsScrollController.hasClients) return;
      final position = _trailsScrollController.position;
      final target =
          (_horizontalPadding +
                  index * (_cardWidth + _cardGap) +
                  _cardWidth / 2 -
                  position.viewportDimension / 2)
              .clamp(position.minScrollExtent, position.maxScrollExtent);
      if (MediaQuery.disableAnimationsOf(context)) {
        _trailsScrollController.jumpTo(target);
      } else {
        _trailsScrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  void _clearFilters() => setState(() {
    _searchController.clear();
    _selectedTopic = null;
    _selectedDifficulty = null;
  });

  @override
  Widget build(BuildContext context) {
    final filtered = filterProblems(
      widget.problems,
      query: _searchController.text,
      topic: _selectedTopic,
      difficulty: _selectedDifficulty,
    );
    final topics = {
      for (final p in widget.problems)
        if (p['topic'] != null) p['topic'].toString(),
    };
    final difficulties = [
      for (final d in const ['easy', 'medium', 'hard'])
        if (widget.problems.any((p) => p['difficulty'] == d)) d,
    ];

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([widget.onRefresh(), _progressController.refresh()]);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: BetaTitle('Trilhas'),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: TrailsLoader(
              controller: _progressController,
              placeholderHeight: 230,
              builder: (context, trailList, controller) {
                final focused = focusedTrail(trailList);
                _centerFocusedTrail(context, trailList, focused);
                return SingleChildScrollView(
                  controller: _trailsScrollController,
                  scrollDirection: Axis.horizontal,
                  // Extra top/bottom padding prevents clipping card shadows
                  padding: const EdgeInsets.fromLTRB(
                    _horizontalPadding,
                    12,
                    _horizontalPadding,
                    28,
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, t) in trailList.indexed)
                          Padding(
                            padding: const EdgeInsets.only(right: _cardGap),
                            child: SizedBox(
                              width: _cardWidth,
                              child: RevealCard(
                                index: i,
                                child: TrailCard(
                                  progress: t,
                                  heroTag: ('lista', t.trail.id),
                                  trigger: controller.summary,
                                  focused: t == focused,
                                  onTap: () => openTrail(context, t, controller, (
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
          if (widget.belowTrails case final below?)
            SliverToBoxAdapter(child: below),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Todos os problemas', style: ProgressStyle.title(18)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Buscar pelo título',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpar busca',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () =>
                                  setState(_searchController.clear),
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
                        value: _selectedDifficulty,
                        options: {
                          for (final d in difficulties)
                            d: ProgressCalculator.difficultyLabel(d),
                        },
                        onChanged: (v) =>
                            setState(() => _selectedDifficulty = v),
                      ),
                      TrailFilterChip(
                        name: 'Tópico',
                        value: _selectedTopic,
                        options: {
                          for (final t in topics)
                            t: ProgressCalculator.topicLabel(t),
                        },
                        onChanged: (v) => setState(() => _selectedTopic = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    filtered.length == widget.problems.length
                        ? '${filtered.length} problemas'
                        : '${filtered.length} de ${widget.problems.length} '
                              'problemas',
                    style: ProgressStyle.text(12.5),
                  ),
                ],
              ),
            ),
          ),
          if (filtered.isEmpty)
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
                      onPressed: _clearFilters,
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
              itemCount: filtered.length,
              itemBuilder: (_, i) => Padding(
                key: ValueKey(filtered[i]['id']),
                padding: const EdgeInsets.only(bottom: 12),
                child: widget.cardBuilder(filtered[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
