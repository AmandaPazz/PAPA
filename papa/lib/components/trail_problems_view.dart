import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../controllers/progress_controller.dart';
import '../controllers/trail_progress.dart';
import '../models/trail.dart';
import '../services/progress_calculator.dart';
import 'container_dot.dart';
import 'progress_style.dart';
import 'reveal.dart';
import 'trail_cards.dart';
import 'trail_filter.dart';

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
/// [area] / [topic] / [difficulty] match when provided (null = all).
List<Map<String, dynamic>> filterProblems(
  List<Map<String, dynamic>> problems, {
  String query = '',
  String? area,
  String? topic,
  String? difficulty,
}) {
  final term = stripDiacritics(query.trim());
  return [
    for (final p in problems)
      if (stripDiacritics(p['title']?.toString() ?? '').contains(term) &&
          (area == null ||
              ProgressCalculator.areaOf(p['topic']?.toString()) == area) &&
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

  /// Triggers automatic scrolling to the catalog section when incremented.
  final ValueListenable<int>? scrollToCatalogSignal;

  const TrailProblemsView({
    super.key,
    required this.problems,
    required this.onRefresh,
    required this.cardBuilder,
    this.controller,
    this.belowTrails,
    this.scrollToCatalogSignal,
  });

  @override
  State<TrailProblemsView> createState() => _TrailProblemsViewState();
}

sealed class _CatalogItem {
  const _CatalogItem();
}

final class _CategoryHeaderItem extends _CatalogItem {
  final String areaKey;
  final int count;
  final bool isFirst;

  const _CategoryHeaderItem(
    this.areaKey,
    this.count, {
    this.isFirst = false,
  });
}

final class _ProblemEntryItem extends _CatalogItem {
  final Map<String, dynamic> problem;

  const _ProblemEntryItem(this.problem);
}

class _TrailProblemsViewState extends State<TrailProblemsView> {
  late final _progressController = widget.controller ?? trailProgress;
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _trailsScrollController = ScrollController();
  final _catalogSectionKey = GlobalKey();
  int _handledScrollSignal = 0;

  // Trail ID already centered in the horizontal carousel
  String? _centeredTrailId;

  static const _cardWidth = 230.0;
  static const _cardGap = 12.0;
  static const _horizontalPadding = 20.0;
  String? _selectedArea;
  String? _selectedTopic;
  String? _selectedDifficulty;

  @override
  void initState() {
    super.initState();
    widget.scrollToCatalogSignal?.addListener(_onScrollSignalChanged);
    if ((widget.scrollToCatalogSignal?.value ?? 0) > _handledScrollSignal) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCatalog());
    }
  }

  @override
  void didUpdateWidget(covariant TrailProblemsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollToCatalogSignal != widget.scrollToCatalogSignal) {
      oldWidget.scrollToCatalogSignal?.removeListener(_onScrollSignalChanged);
      widget.scrollToCatalogSignal?.addListener(_onScrollSignalChanged);
      if ((widget.scrollToCatalogSignal?.value ?? 0) > _handledScrollSignal) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCatalog());
      }
    }
  }

  @override
  void dispose() {
    widget.scrollToCatalogSignal?.removeListener(_onScrollSignalChanged);
    _searchController.dispose();
    _scrollController.dispose();
    _trailsScrollController.dispose();
    super.dispose();
  }

  void _onScrollSignalChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCatalog());
  }

  void _scrollToCatalog() {
    final signalValue = widget.scrollToCatalogSignal?.value ?? 0;
    if (!mounted || signalValue <= _handledScrollSignal) return;
    _handledScrollSignal = signalValue;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 450);

    final ctx = _catalogSectionKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: duration,
        curve: Curves.easeOutCubic,
        alignment: 0.0,
      );
      return;
    }

    if (_scrollController.hasClients) {
      final approx = math.min(
        360.0,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.jumpTo(approx);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final mountedCtx = _catalogSectionKey.currentContext;
        if (mountedCtx != null) {
          Scrollable.ensureVisible(
            mountedCtx,
            duration: duration,
            curve: Curves.easeOutCubic,
            alignment: 0.0,
          );
        }
      });
    }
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
    _selectedArea = null;
    _selectedTopic = null;
    _selectedDifficulty = null;
  });

  Widget _buildCategoryChip({
    required String label,
    required bool selected,
    Color? color,
    required VoidCallback onTap,
  }) {
    final activeColor = color ?? ProgressStyle.blue;
    return Material(
      color: selected ? activeColor : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: selected ? activeColor : ProgressStyle.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (color != null) ...[
                  ContainerDot(
                    color: selected ? Colors.white : color,
                    size: 8,
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: ProgressStyle.strong(
                    12.5,
                    selected ? Colors.white : ProgressStyle.dark,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryHeader(_CategoryHeaderItem header) {
    final areaColor = ProgressStyle.area(header.areaKey);
    final label = ProgressStyle.areaLabel(header.areaKey);
    return Padding(
      padding: EdgeInsets.only(top: header.isFirst ? 4 : 12, bottom: 10),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
              color: areaColor,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: ProgressStyle.title(15))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: areaColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Semantics(
              label: header.count == 1
                  ? '1 problema'
                  : '${header.count} problemas',
              excludeSemantics: true,
              child: Text(
                '${header.count}',
                style: ProgressStyle.strong(11.5, areaColor),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = filterProblems(
      widget.problems,
      query: _searchController.text,
      area: _selectedArea,
      topic: _selectedTopic,
      difficulty: _selectedDifficulty,
    );
    final availableAreas = [
      for (final areaKey in ProgressCalculator.areaKeys)
        if (widget.problems.any(
          (p) => ProgressCalculator.areaOf(p['topic']?.toString()) == areaKey,
        ))
          areaKey,
    ];
    final topics = {
      for (final p in widget.problems)
        if (p['topic'] != null &&
            (_selectedArea == null ||
                ProgressCalculator.areaOf(p['topic']?.toString()) ==
                    _selectedArea))
          p['topic'].toString(),
    };
    final difficulties = [
      for (final d in const ['easy', 'medium', 'hard'])
        if (widget.problems.any((p) => p['difficulty'] == d)) d,
    ];
    final bool showGrouped =
        _selectedArea == null &&
        _selectedTopic == null &&
        _searchController.text.trim().isEmpty;

    final List<_CatalogItem> groupedItems = [];
    if (showGrouped && filtered.isNotEmpty) {
      var isFirstHeader = true;
      for (final areaKey in ProgressCalculator.areaKeys) {
        final inArea = [
          for (final p in filtered)
            if (ProgressCalculator.areaOf(p['topic']?.toString()) == areaKey) p,
        ];
        if (inArea.isEmpty) continue;
        groupedItems.add(
          _CategoryHeaderItem(areaKey, inArea.length, isFirst: isFirstHeader),
        );
        isFirstHeader = false;
        for (final p in inArea) {
          groupedItems.add(_ProblemEntryItem(p));
        }
      }
    }

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([widget.onRefresh(), _progressController.refresh()]);
      },
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Trilhas', style: ProgressStyle.title(18)),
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
                key: _catalogSectionKey,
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
                  if (availableAreas.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildCategoryChip(
                            label: 'Todos',
                            selected: _selectedArea == null,
                            onTap: () => setState(() => _selectedArea = null),
                          ),
                          for (final areaKey in availableAreas) ...[
                            const SizedBox(width: 8),
                            _buildCategoryChip(
                              label: ProgressStyle.areaLabel(areaKey),
                              selected: _selectedArea == areaKey,
                              color: ProgressStyle.area(areaKey),
                              onTap: () => setState(() {
                                _selectedArea = _selectedArea == areaKey
                                    ? null
                                    : areaKey;
                                if (_selectedTopic != null &&
                                    _selectedArea != null &&
                                    ProgressCalculator.areaOf(_selectedTopic) !=
                                        _selectedArea) {
                                  _selectedTopic = null;
                                }
                              }),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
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
            sliver: showGrouped
                ? SliverList.builder(
                    itemCount: groupedItems.length,
                    itemBuilder: (_, i) => switch (groupedItems[i]) {
                      final _CategoryHeaderItem h => _buildCategoryHeader(h),
                      final _ProblemEntryItem entry => Padding(
                        key: ValueKey(entry.problem['id']),
                        padding: const EdgeInsets.only(bottom: 12),
                        child: widget.cardBuilder(entry.problem),
                      ),
                    },
                  )
                : SliverList.builder(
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
