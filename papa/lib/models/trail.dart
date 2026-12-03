import 'dart:ui' show Color;

import 'problem_progress.dart';

/// Symbol drawn inside a learning trail emblem.
enum TrailSymbol { flag, stairs, search, bulb }

/// Static definition of a learning trail: an ordered sequence of problem IDs.
class Trail {
  final String id;
  final String name;
  final String description;
  final Color color;
  final TrailSymbol symbol;

  /// Problem IDs in trail order.
  final List<int> problemIds;

  /// Whether problems unlock one at a time in strict order.
  final bool sequential;

  const Trail({
    required this.id,
    required this.name,
    required this.description,
    required this.color,
    required this.symbol,
    required this.problemIds,
    this.sequential = false,
  });
}

/// Application learning trails. The first trail is the entry point; subsequent
/// trails unlock once it is completed. Colors come from the app palette.
const trails = [
  Trail(
    id: 'primeiros_passos',
    name: 'Primeiros Passos',
    description: 'Comece por aqui: problemas curtos para pegar o jeito.',
    color: Color(0xFF0047F7) /* ProgressStyle.blue */,
    symbol: TrailSymbol.flag,
    problemIds: [2, 13, 4, 12, 1, 9],
    sequential: true,
  ),
  Trail(
    id: 'passo_a_passo',
    name: 'Passo a passo',
    description: 'Siga as regras do problema, uma etapa de cada vez.',
    color: Color(0xFF0284C7) /* areaColors techniques */,
    symbol: TrailSymbol.stairs,
    problemIds: [3, 15, 5, 18, 8],
  ),
  Trail(
    id: 'testar_possibilidades',
    name: 'Testar todas as possibilidades',
    description: 'Experimente cada caso até achar o que funciona.',
    color: Color(0xFF0E9488) /* teal accent matching the search emblem */,
    symbol: TrailSymbol.search,
    problemIds: [6, 7, 10, 17],
  ),
  Trail(
    id: 'pensar_diferente',
    name: 'Pensar diferente',
    description: 'Problemas que pedem uma ideia criativa.',
    color: Color(0xFF2563EB) /* areaColors brute_force */,
    symbol: TrailSymbol.bulb,
    problemIds: [14, 11, 16],
  ),
];

/// State of a problem inside a learning trail.
enum TrailNodeState {
  completed('Concluído'),

  /// Next recommended problem (in sequential trails, the only unlocked uncompleted node).
  current('Próximo'),
  open('Liberado'),
  locked('Bloqueado');

  const TrailNodeState(this.label);
  final String label;
}

/// Pairs a problem with its current state inside a trail.
class TrailNode {
  final ProblemProgress problem;
  final TrailNodeState state;

  const TrailNode(this.problem, this.state);
}

/// Student progress within a single learning trail.
class TrailProgress {
  final Trail trail;

  /// One node per trail problem present in the database, in trail order.
  final List<TrailNode> nodes;

  /// Whether the entire trail is locked (the entry trail is not finished yet).
  final bool locked;

  const TrailProgress(this.trail, this.nodes, {required this.locked});

  int get completed =>
      nodes.where((n) => n.state == TrailNodeState.completed).length;

  /// Completion fraction (`completed / nodes.length`), from 0 to 1.
  double get fraction => nodes.isEmpty ? 0 : completed / nodes.length;

  bool get finished => completed == nodes.length;

  /// Next suggested problem; null if finished or locked.
  ProblemProgress? get next => nodes
      .where((n) => n.state == TrailNodeState.current)
      .firstOrNull
      ?.problem;

  /// Latest attempt timestamp across all problems in the trail; null if none.
  DateTime? get lastActivity {
    DateTime? latest;
    for (final n in nodes) {
      final date = n.problem.lastAttemptAt;
      if (date != null && (latest == null || date.isAfter(latest))) {
        latest = date;
      }
    }
    return latest;
  }
}

/// Computes progress for each trail in [trailList]. Problems not found in the
/// database are omitted.
List<TrailProgress> computeTrails(
  List<ProblemProgress> problems, {
  List<Trail> trailList = trails,
}) {
  final byId = {for (final p in problems) p.problemId: p};

  TrailProgress buildTrail(Trail trail, {required bool isLocked}) {
    final items = trail.problemIds.map((id) => byId[id]).nonNulls.toList();
    final currentIdx = items.indexWhere(
      (p) => p.status != ProgressStatus.completed,
    );
    return TrailProgress(trail, locked: isLocked, [
      for (final (i, p) in items.indexed)
        TrailNode(p, switch (i) {
          _ when p.status == ProgressStatus.completed =>
            TrailNodeState.completed,
          _ when isLocked || (trail.sequential && i > currentIdx) =>
            TrailNodeState.locked,
          _ when i == currentIdx => TrailNodeState.current,
          _ => TrailNodeState.open,
        }),
    ]);
  }

  final entry = buildTrail(trailList.first, isLocked: false);
  return [
    entry,
    for (final t in trailList.skip(1)) buildTrail(t, isLocked: !entry.finished),
  ];
}

/// Returns the unlocked, unfinished trail with the most recent activity; null
/// if the student has not started any.
TrailProgress? nextTrailToContinue(List<TrailProgress> trailList) {
  TrailProgress? best;
  for (final t in trailList) {
    final date = t.lastActivity;
    if (t.locked || t.finished || date == null) continue;
    if (best == null || date.isAfter(best.lastActivity!)) best = t;
  }
  return best;
}

/// Returns the trail to highlight on Home and Problems tabs: the entry trail
/// until finished, then the most recently active trail, or the next unlocked
/// trail after the last completed one. Null if all trails are finished.
TrailProgress? focusedTrail(List<TrailProgress> trailList) {
  if (trailList.isEmpty) return null;
  if (!trailList.first.finished) return trailList.first;
  final toContinue = nextTrailToContinue(trailList);
  if (toContinue != null) return toContinue;

  // Most recently completed trail (ties broken by later position in list).
  var lastCompletedIdx = -1;
  DateTime? latestDate;
  for (final (i, t) in trailList.indexed) {
    final date = t.lastActivity;
    if (!t.finished || date == null) continue;
    if (latestDate == null || !date.isBefore(latestDate)) {
      lastCompletedIdx = i;
      latestDate = date;
    }
  }
  for (var k = 1; k <= trailList.length; k++) {
    final t = trailList[(lastCompletedIdx + k) % trailList.length];
    if (!t.locked && !t.finished) return t;
  }
  return null;
}
