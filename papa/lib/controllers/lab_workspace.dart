import 'package:flutter/foundation.dart';

import '../models/lab_block.dart';
import '../services/lab_storage.dart';

/// Workspace state for a problem: the list of blocks, persisted locally on
/// every change.
class LabWorkspace extends ChangeNotifier {
  final int problemId;
  final LabStorage storage;

  final List<LabBlock> blocks = [];
  bool _loaded = false;
  int _nextId = 0;

  LabWorkspace(this.problemId, {this.storage = const LabStorage()});

  bool get loaded => _loaded;

  /// Loads saved blocks (or leaves empty if none were saved).
  Future<void> load() async {
    final saved = await storage.loadWorkspace(problemId);
    blocks
      ..clear()
      ..addAll(saved ?? const []);
    _loaded = true;
    notifyListeners();
  }

  /// Appends a new block of type [kind] and returns it.
  LabBlock add(LabBlockKind kind) {
    final existingCount = blocks.where((b) => b.kind == kind).length;
    final block = LabBlock.create(
      kind,
      '${kind.name}_${DateTime.now().microsecondsSinceEpoch}_${_nextId++}',
      '${kind.label} ${existingCount + 1}',
    );
    blocks.add(block);
    changed();
    return block;
  }

  void remove(String id) {
    blocks.removeWhere((b) => b.id == id);
    changed();
  }

  /// Moves the block at [fromIndex] to [toIndex].
  void reorder(int fromIndex, int toIndex) {
    if (fromIndex == toIndex) return;
    blocks.insert(toIndex, blocks.removeAt(fromIndex));
    changed();
  }

  void toggleCollapsed(LabBlock block) {
    block.collapsed = !block.collapsed;
    changed();
  }

  /// Call after mutating a block to notify listeners and persist changes.
  void changed() {
    notifyListeners();
    storage.saveWorkspace(problemId, blocks);
  }

  /// Clears all saved blocks for this problem.
  Future<void> clear() async {
    await storage.clearWorkspace(problemId);
    blocks.clear();
    notifyListeners();
  }
}
