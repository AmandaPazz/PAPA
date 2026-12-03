import 'package:flutter/foundation.dart';

import '../models/trail.dart';

/// Events to celebrate when displaying a learning trail.
class TrailCelebration {
  /// Problems completed since the trail was last displayed.
  final Set<int> problems;

  /// Whether the trail was just completed.
  final bool trailCompleted;

  const TrailCelebration({
    this.problems = const {},
    this.trailCompleted = false,
  });

  bool get isEmpty => problems.isEmpty && !trailCompleted;
}

/// Remembers in memory (for the current app session) what the student has seen
/// and celebrated, ensuring each milestone is celebrated only once.
class TrailCelebrations {
  final _seen = <String, Set<int>>{};
  final _celebrated = <Object>{};
  bool? _entryFinished;

  /// Compares [trail] against its last displayed state. On the first display,
  /// stores the initial state without celebrating.
  TrailCelebration onShown(TrailProgress trail) {
    final id = trail.trail.id;
    final current = {
      for (final n in trail.nodes)
        if (n.state == TrailNodeState.completed) n.problem.problemId,
    };
    final previous = _seen[id];
    _seen[id] = current;
    if (previous == null) return const TrailCelebration();

    final newlyCompleted = current.difference(previous);
    return TrailCelebration(
      problems: {
        for (final p in newlyCompleted)
          if (_celebrated.add(('problem', id, p))) p,
      },
      trailCompleted:
          newlyCompleted.isNotEmpty &&
          trail.finished &&
          _celebrated.add(('trail', id)),
    );
  }

  /// Returns true once when the entry trail transitions from incomplete to
  /// completed in front of the student (unlocking subsequent trails).
  bool unlockedTrails(List<TrailProgress> trailList) {
    final finished = trailList.first.finished && trailList.first.nodes.isNotEmpty;
    final previous = _entryFinished;
    _entryFinished = finished;
    return previous == false && finished && _celebrated.add('unlocked');
  }

  @visibleForTesting
  void clear() {
    _seen.clear();
    _celebrated.clear();
    _entryFinished = null;
  }
}

/// Shared celebration tracker across all screens.
final trailCelebrations = TrailCelebrations();
