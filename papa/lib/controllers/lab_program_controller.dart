import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/lab_challenge.dart';
import '../models/lab_program.dart';

/// Block program being assembled: insert, remove, reorder, and custom
/// variables. Notifies listeners on every change so the screen saves and
/// restarts execution.
class LabProgramController extends ChangeNotifier {
  final LabChallenge challenge;
  final List<LabStmt> program;

  /// View-only mode (used for the optimal reference solution).
  final bool readOnly;

  final _created = <String>{};
  int _nextId = 0;

  LabProgramController(
    this.challenge, {
    List<LabStmt>? program,
    this.readOnly = false,
  }) : program = program ?? [];

  /// Names of vectors, mark targets, and available variables.
  late final _world = challenge.world(challenge.example);
  List<String> get vectors => _world.vectors.keys.toList();
  List<String> get markTargets => _world.markSizes.keys.toList();
  bool get hasLines => _world.lines;

  /// Palette variables, variables already referenced in the program, and
  /// student-created variables.
  List<String> get variables => {
    ...challenge.palette.variables,
    ..._world.variables.keys,
    for (final s in allBlocks(program))
      ...switch (s) {
        ForEachStmt(:final varName) ||
        ForIndexStmt(:final varName) ||
        ForRangeStmt(:final varName) ||
        AssignStmt(:final varName) => [varName],
        _ => const <String>[],
      },
    ..._created,
  }.toList();

  /// Variables created by the student: initialized to 0 and saved with the
  /// program.
  List<String> get created => [..._created];

  /// Restores saved student-created variables without notifying listeners.
  void restoreCreated(Iterable<String> names) => _created.addAll(names);

  /// Returns an error reason if [name] cannot be used for a new variable, or
  /// null if valid.
  String? invalidName(String name, {String? renaming}) {
    if (name.isEmpty) return 'Digite um nome.';
    if (!RegExp(r'^[A-Za-zÀ-ÿ_][A-Za-zÀ-ÿ0-9_]*$').hasMatch(name)) {
      return 'Use letras, números e _, sem espaço e sem começar com número.';
    }
    if (name == renaming) return null;
    final reserved = {
      ...variables,
      ...vectors,
      ...markTargets,
      ...labLoopNames,
      ...challenge.palette.pointerNames,
      challenge.palette.elementName,
    };
    return reserved.contains(name) ? 'Já existe algo com esse nome.' : null;
  }

  void addVariable(String name) {
    _created.add(name);
    notifyListeners();
  }

  /// Whether [name] appears anywhere in the program blocks.
  bool inUse(String name) =>
      jsonEncode(LabStmt.listToJson(program))
          .contains(RegExp('"(var|v)":"${RegExp.escape(name)}"'));

  /// Removes a student-created variable if no block references it.
  void removeVariable(String name) {
    if (inUse(name) || !_created.remove(name)) return;
    notifyListeners();
  }

  /// Renames a student-created variable and updates every block that uses it.
  void renameVariable(String from, String to) {
    if (from == to || !_created.contains(from)) return;
    final updatedOrder = [for (final n in _created) n == from ? to : n];
    _created
      ..clear()
      ..addAll(updatedOrder);
    // "var" in statements and {"t": "var", "v": ...} in expressions.
    Object? replaceVar(Object? node) => switch (node) {
      Map<String, dynamic> m => <String, dynamic>{
        for (final MapEntry(:key, :value) in m.entries)
          key: value == from && (key == 'var' || key == 'v' && m['t'] == 'var')
              ? to
              : replaceVar(value),
      },
      List l => [for (final x in l) replaceVar(x)],
      _ => node,
    };
    replaceAll(LabStmt.listFromJson(replaceVar(LabStmt.listToJson(program))));
  }

  String _nextBlockId() =>
      'b${DateTime.now().microsecondsSinceEpoch}_${_nextId++}';

  /// Creates a new block of type [type] with default names prefilled (value
  /// slots remain empty).
  LabStmt create(LabBlockType type) {
    final id = _nextBlockId();
    final vector = vectors.firstOrNull ?? '';
    final target = markTargets.firstOrNull ?? '';
    final mainVar = challenge.palette.mainVariable;
    return switch (type) {
      LabBlockType.forEach => ForEachStmt(id, elementDefault(), vector),
      LabBlockType.forIndex => ForIndexStmt(id, loopDefault(), vector),
      LabBlockType.forRange => ForRangeStmt(id, loopDefault(), null, null),
      LabBlockType.whileLoop => WhileStmt(id, null),
      LabBlockType.ifElse => IfStmt(id, null),
      LabBlockType.assignSet => AssignStmt(id, LabAssign.set, mainVar, null),
      LabBlockType.assignAdd => AssignStmt(id, LabAssign.add, mainVar, null),
      LabBlockType.assignMax => AssignStmt(id, LabAssign.max, mainVar, null),
      LabBlockType.assignMin => AssignStmt(id, LabAssign.min, mainVar, null),
      LabBlockType.vecAdd => VecAddStmt(id, vector, null, null),
      LabBlockType.mark => MarkStmt(id, target, null),
      LabBlockType.clearMarks => ClearMarksStmt(id, target),
      LabBlockType.appendWord => AppendWordStmt(id, null),
      LabBlockType.newLine => NewLineStmt(id),
      LabBlockType.pointer => PointerStmt(id, pointerDefault(), vector, null),
    };
  }

  /// Index loop counter: `i`, or the first name in [labLoopNames] not already
  /// used by an enclosing loop ([enclosing]).
  String loopDefault([Set<String> enclosing = const {}]) =>
      labLoopNames.firstWhere(
        (v) => !enclosing.contains(v),
        orElse: () => labLoopNames.last,
      );

  /// Element loop variable: the challenge's element name (e.g. `palavra`), or
  /// `palavra2`, `palavra3`... if already used by an enclosing loop.
  String elementDefault([Set<String> enclosing = const {}]) {
    final base = challenge.palette.elementName;
    var name = base;
    for (var k = 2; enclosing.contains(name); k++) {
      name = '$base$k';
    }
    return name;
  }

  /// Standalone pointer: the first palette pointer name not colliding with
  /// variables or loop counters.
  String pointerDefault() {
    final used = {...variables, ...loopVariables, ...labLoopNames};
    return challenge.palette.pointerNames.firstWhere(
      (p) => !used.contains(p),
      orElse: () => 'seta${challenge.palette.pointerNames.length + 1}',
    );
  }

  /// Loop counter variables used anywhere in the program (each gets a color).
  Set<String> get loopVariables => {
    for (final s in allBlocks(program))
      if (s
          case ForEachStmt(:final varName) ||
              ForIndexStmt(:final varName) ||
              ForRangeStmt(:final varName))
        varName,
  };

  /// Loop variables enclosing [body] (empty for top-level program).
  Set<String> loopsAround(List<LabStmt> body) {
    Set<String>? search(List<LabStmt> list, Set<String> enclosing) {
      if (identical(list, body)) return enclosing;
      for (final s in list) {
        final inner = switch (s) {
          ForEachStmt(:final varName) ||
          ForIndexStmt(:final varName) ||
          ForRangeStmt(:final varName) => {...enclosing, varName},
          _ => enclosing,
        };
        for (final b in s.bodies) {
          if (search(b, inner) case final found?) return found;
        }
      }
      return null;
    }

    return search(program, const {}) ?? const {};
  }

  /// Appends [block] to [body] (top-level program or a control block's body).
  /// A new loop receives a default name that does not collide with enclosing
  /// loops (`i`, then `j`, then `k`).
  void add(List<LabStmt> body, LabStmt block) {
    final enclosing = loopsAround(body);
    switch (block) {
      case ForEachStmt b:
        b.varName = elementDefault(enclosing);
      case ForIndexStmt b:
        b.varName = loopDefault(enclosing);
      case ForRangeStmt b:
        b.varName = loopDefault(enclosing);
      case _:
    }
    body.add(block);
    changed();
  }

  void remove(String id) {
    removeBlock(program, id);
    changed();
  }

  /// Moves a block inside [body] from [fromIndex] to [toIndex].
  void reorder(List<LabStmt> body, int fromIndex, int toIndex) {
    if (fromIndex == toIndex) return;
    body.insert(toIndex, body.removeAt(fromIndex));
    changed();
  }

  /// Replaces the entire program (e.g. loading an example or clearing).
  void replaceAll(List<LabStmt> nextProgram) {
    program
      ..clear()
      ..addAll(nextProgram);
    changed();
  }

  /// Notifies listeners after mutating a block in place.
  void changed() => notifyListeners();
}
