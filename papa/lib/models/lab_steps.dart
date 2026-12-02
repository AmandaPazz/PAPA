import 'dart:math' as math;

/// Extracts steps from the logic column: one line per step, stripping leading
/// numbering ("1. ", "2) "). Also normalizes literal "\n" from legacy data.
List<String> extractLogicSteps(String? logic) => [
  for (final line in (logic ?? '').replaceAll(r'\n', '\n').split('\n'))
    if (line.trim().isNotEmpty)
      line.trim().replaceFirst(RegExp(r'^\d+\s*[\.\)\-]\s*'), ''),
];

/// Returns a shuffled permutation of `0..n-1` that is never already sorted
/// when `n >= 2`.
List<int> shuffleSteps(int n, [math.Random? random]) {
  final order = List.generate(n, (i) => i);
  if (n < 2) return order;
  final rng = random ?? math.Random();
  do {
    order.shuffle(rng);
  } while (_isSorted(order));
  return order;
}

bool _isSorted(List<int> order) {
  for (var i = 0; i < order.length; i++) {
    if (order[i] != i) return false;
  }
  return true;
}

/// Result of a step-order verification: positions newly locked and positions
/// that are still wrong.
class StepsCheck {
  final Set<int> newlyLocked;
  final Set<int> wrong;

  const StepsCheck(this.newlyLocked, this.wrong);
}

/// "Assemble the steps" exercise: [order] maps each slot to its step index;
/// locked slots are already correct and cannot move.
class StepsExercise {
  final List<int> order;
  final Set<int> locked = {};
  int checks = 0;
  int hints = 0;

  StepsExercise(this.order);

  /// Creates a new exercise with [n] shuffled steps.
  factory StepsExercise.shuffled(int n, [math.Random? random]) =>
      StepsExercise(shuffleSteps(n, random));

  int get length => order.length;
  bool get solved => locked.length == order.length;

  /// Moves the block from [from] to [to] (final index). Locked blocks stay in
  /// place while unlocked blocks shift around them.
  void move(int from, int to) {
    if (locked.contains(from) || from == to) return;
    final unlocked = [
      for (var i = 0; i < order.length; i++)
        if (!locked.contains(i)) i,
    ];
    final items = [for (final i in unlocked) order[i]];
    final sourcePos = unlocked.indexOf(from);
    // Target: how many unlocked slots appear before [to].
    var targetPos = unlocked.where((i) => i < to).length;
    if (to > from) targetPos = unlocked.where((i) => i <= to).length - 1;
    final item = items.removeAt(sourcePos);
    items.insert(targetPos.clamp(0, items.length), item);
    for (final (k, i) in unlocked.indexed) {
      order[i] = items[k];
    }
  }

  /// Swaps two unlocked blocks (tap one, then tap the other).
  void swap(int a, int b) {
    if (a == b || locked.contains(a) || locked.contains(b)) return;
    final temp = order[a];
    order[a] = order[b];
    order[b] = temp;
  }

  /// Locks all currently correct positions and returns the check summary.
  StepsCheck verify() {
    checks++;
    final newlyLocked = <int>{};
    final wrong = <int>{};
    for (var i = 0; i < order.length; i++) {
      if (locked.contains(i)) continue;
      if (order[i] == i) {
        locked.add(i);
        newlyLocked.add(i);
      } else {
        wrong.add(i);
      }
    }
    return StepsCheck(newlyLocked, wrong);
  }

  /// Places the correct step into the first unlocked slot and locks it.
  /// Returns the locked slot index, or null if all slots are already locked.
  int? hint() {
    for (var p = 0; p < order.length; p++) {
      if (locked.contains(p)) continue;
      final currentPos = order.indexOf(p);
      order[currentPos] = order[p];
      order[p] = p;
      locked.add(p);
      hints++;
      return p;
    }
    return null;
  }
}
