import 'dart:math' as math;

import 'lab_program.dart';

/// Initial data structures of a problem: vectors, variables, markable targets
/// (with size), and whether line-based text output is enabled.
class LabWorld {
  final Map<String, List<Object>> vectors;

  /// Initial variable values (integers or words).
  final Map<String, Object> variables;

  /// Target name -> number of positions. A target matching a vector name
  /// marks cells of that vector.
  final Map<String, int> markSizes;
  final bool lines;

  const LabWorld({
    this.vectors = const {},
    this.variables = const {},
    this.markSizes = const {},
    this.lines = false,
  });
}

/// Error while compiling or running the program, at [blockId].
class LabRunError {
  final String message;
  final String? blockId;

  const LabRunError(this.message, this.blockId);
}

class _Failure implements Exception {
  final String message;
  const _Failure(this.message);
}

/// A compiled VM instruction; [block] is the source statement ID (highlighted).
sealed class _Instr {
  final String block;
  const _Instr(this.block);
}

/// Executes a simple statement (action or assignment).
class _Exec extends _Instr {
  final LabStmt stmt;
  const _Exec(super.block, this.stmt);
}

/// Compiler-generated assignment (loop counters).
class _Set extends _Instr {
  final String name;
  final LabExpr value;

  /// Pointer `(name, vector, counter)` updated to track the current element.
  final (String, String, String)? follow;
  const _Set(super.block, this.name, this.value, {this.follow});
}

class _JumpIfFalse extends _Instr {
  final LabExpr cond;
  int target = -1;
  _JumpIfFalse(super.block, this.cond);
}

class _Jump extends _Instr {
  int target = -1;
  _Jump(super.block);
}

/// Executes a block program one instruction per step. Every instruction
/// counts as one operation. Deterministic: the same program and world always
/// produce the same result.
class LabMachine {
  final Map<String, List<Object>> vectors;
  final Map<String, Object> vars;
  final Map<String, Set<int>> marks;
  final Map<String, int> markSizes;
  final List<List<String>> lines = [];
  final bool hasLines;

  /// Pointers to display: `name -> (vector, index)`. "For each" loops use
  /// the variable name; standalone pointers use `"seta $name"`.
  final Map<String, (String, int)> pointers = {};

  /// Loop counter variables (each gets its own color).
  final Set<String> loopVars = {};

  final _code = <_Instr>[];
  final _followers = <(String, String, String)>[];
  int _pc = 0;
  int ops = 0;
  LabRunError? error;

  LabMachine(LabWorld world, List<LabStmt> program)
    : vectors = {
        for (final MapEntry(:key, :value) in world.vectors.entries)
          key: [...value],
      },
      vars = {...world.variables},
      marks = {for (final k in world.markSizes.keys) k: <int>{}},
      markSizes = {...world.markSizes},
      hasLines = world.lines {
    try {
      _compile(program);
    } on LabRunError catch (e) {
      error = e;
    }
  }

  /// Whether execution finished (normally or with an error).
  bool get finished => error != null || _pc >= _code.length;

  /// Block ID about to execute next, or null when finished.
  String? get currentBlock => finished ? null : _code[_pc].block;

  /// Visible variables (excluding internal `#`-prefixed loop counters).
  Map<String, Object> get visibleVars => {
    for (final MapEntry(:key, :value) in vars.entries)
      if (!key.startsWith('#')) key: value,
  };

  // ---------------------------------------------------------------- compile

  void _compile(List<LabStmt> program) {
    for (final s in program) {
      _compileStmt(s);
    }
  }

  static Never _incomplete(String id) =>
      throw LabRunError('Complete o bloco: falta um valor.', id);

  void _requireExpr(LabExpr? e, String id) {
    if (e == null) _incomplete(id);
    switch (e) {
      case ItemExpr(:final index):
        _requireExpr(index, id);
      case TextLenExpr(:final of):
        _requireExpr(of, id);
      case BinExpr(:final a, :final b) ||
          CmpExpr(:final a, :final b) ||
          LogicExpr(:final a, :final b) ||
          DistExpr(:final a, :final b):
        _requireExpr(a, id);
        _requireExpr(b, id);
      case IsMarkedExpr(:final index):
        _requireExpr(index, id);
      case NumExpr() ||
          VarExpr() ||
          VecLenExpr() ||
          MarkedCountExpr() ||
          LinesCountExpr():
        break;
    }
  }

  void _emitLoop(
    String id,
    LabExpr cond,
    void Function() compileBody,
    _Instr increment,
  ) {
    final test = _JumpIfFalse(id, cond);
    final start = _code.length;
    _code.add(test);
    compileBody();
    _code.add(increment);
    _code.add(_Jump(id)..target = start);
    test.target = _code.length;
  }

  void _compileStmt(LabStmt s) {
    final id = s.id;
    switch (s) {
      case ForEachStmt(:final varName, :final vector, :final body):
        loopVars.add(varName);
        final k = '#$id';
        _code.add(_Set(id, k, const NumExpr(0)));
        _emitLoop(id, CmpExpr('<', VarExpr(k), VecLenExpr(vector)), () {
          _code.add(
            _Set(
              id,
              varName,
              ItemExpr(vector, VarExpr(k)),
              follow: (varName, vector, k),
            ),
          );
          body.forEach(_compileStmt);
        }, _Set(id, k, BinExpr('+', VarExpr(k), const NumExpr(1))));
      case ForIndexStmt(:final varName, :final vector, :final body):
        loopVars.add(varName);
        _code.add(_Set(id, varName, const NumExpr(0)));
        _followers.add((varName, vector, varName));
        _emitLoop(
          id,
          CmpExpr('<', VarExpr(varName), VecLenExpr(vector)),
          () => body.forEach(_compileStmt),
          _Set(id, varName, BinExpr('+', VarExpr(varName), const NumExpr(1))),
        );
      case ForRangeStmt(:final varName, :final from, :final to, :final body):
        loopVars.add(varName);
        _requireExpr(from, id);
        _requireExpr(to, id);
        _code.add(_Set(id, varName, from!));
        _emitLoop(
          id,
          CmpExpr('≤', VarExpr(varName), to!),
          () => body.forEach(_compileStmt),
          _Set(id, varName, BinExpr('+', VarExpr(varName), const NumExpr(1))),
        );
      case WhileStmt(:final cond, :final body):
        _requireExpr(cond, id);
        final test = _JumpIfFalse(id, cond!);
        final start = _code.length;
        _code.add(test);
        body.forEach(_compileStmt);
        _code.add(_Jump(id)..target = start);
        test.target = _code.length;
      case IfStmt(:final cond, :final then, :final otherwise):
        _requireExpr(cond, id);
        final test = _JumpIfFalse(id, cond!);
        _code.add(test);
        then.forEach(_compileStmt);
        if (otherwise.isEmpty) {
          test.target = _code.length;
        } else {
          final skipElse = _Jump(id);
          _code.add(skipElse);
          test.target = _code.length;
          otherwise.forEach(_compileStmt);
          skipElse.target = _code.length;
        }
      case AssignStmt(:final expr):
        _requireExpr(expr, id);
        _code.add(_Exec(id, s));
      case VecAddStmt(:final index, :final expr):
        _requireExpr(index, id);
        _requireExpr(expr, id);
        _code.add(_Exec(id, s));
      case MarkStmt(:final index) || PointerStmt(:final index):
        _requireExpr(index, id);
        _code.add(_Exec(id, s));
      case AppendWordStmt(:final expr):
        _requireExpr(expr, id);
        _code.add(_Exec(id, s));
      case ClearMarksStmt() || NewLineStmt():
        _code.add(_Exec(id, s));
    }
  }

  // ---------------------------------------------------------------- execute

  /// Runs a single instruction.
  void step() {
    if (finished) return;
    final instr = _code[_pc];
    ops++;
    try {
      _pc = _execute(instr);
      _updatePointers();
    } on _Failure catch (f) {
      error = LabRunError(f.message, instr.block);
    }
  }

  /// Runs until completion or [budget] operations are reached; returns whether
  /// execution completed within the budget.
  bool run(int budget) {
    while (!finished) {
      if (ops >= budget) return false;
      final instr = _code[_pc];
      ops++;
      try {
        _pc = _execute(instr);
      } on _Failure catch (f) {
        error = LabRunError(f.message, instr.block);
      }
    }
    _updatePointers();
    return true;
  }

  void _updatePointers() {
    for (final (name, vector, counter) in _followers) {
      final i = vars[counter];
      final v = vectors[vector];
      if (i is int && v != null && i >= 0 && i < v.length) {
        pointers[name] = (vector, i);
      }
    }
  }

  int _execute(_Instr instr) {
    switch (instr) {
      case _Set(:final name, :final value, :final follow):
        vars[name] = _eval(value);
        if (follow case (final p, final v, final k)) {
          pointers[p] = (v, vars[k]! as int);
        }
      case _Jump(:final target):
        return target;
      case _JumpIfFalse(:final cond, :final target):
        if (!_evalCondition(cond)) return target;
      case _Exec(:final stmt):
        _executeAction(stmt);
    }
    return _pc + 1;
  }

  void _executeAction(LabStmt s) {
    switch (s) {
      case AssignStmt(:final kind, :final varName, :final expr):
        final value = _eval(expr!);
        if (kind == LabAssign.set) {
          vars[varName] = value;
          return;
        }
        final v = _requireInt(value, 'o valor');
        final prev = _requireInt(vars[varName] ?? 0, varName);
        vars[varName] = switch (kind) {
          LabAssign.set => v,
          LabAssign.add => prev + v,
          LabAssign.max => math.max(prev, v),
          LabAssign.min => math.min(prev, v),
        };
      case VecAddStmt(:final vector, :final index, :final expr):
        final list = _getVector(vector);
        final i = _requireIndex(vector, list.length, _eval(index!));
        list[i] =
            _requireInt(list[i], '$vector[$i]') +
            _requireInt(_eval(expr!), 'o valor');
      case MarkStmt(:final target, :final index):
        final size = _getTargetSize(target);
        marks[target]!.add(_requireIndex(target, size, _eval(index!)));
      case ClearMarksStmt(:final target):
        _getTargetSize(target);
        marks[target]!.clear();
      case AppendWordStmt(:final expr):
        final word = _eval(expr!);
        if (word is! String) {
          throw const _Failure('Só dá para adicionar palavras na linha.');
        }
        if (lines.isEmpty) {
          throw const _Failure(
            'Não há linha para a palavra: use "começar nova linha" antes.',
          );
        }
        lines.last.add(word);
      case NewLineStmt():
        if (!hasLines) throw const _Failure('Este problema não tem linhas.');
        lines.add([]);
      case PointerStmt(:final pointer, :final vector, :final index):
        final list = _getVector(vector);
        pointers['seta $pointer'] = (
          vector,
          _requireIndex(vector, list.length, _eval(index!)),
        );
      case ForEachStmt() ||
          ForIndexStmt() ||
          ForRangeStmt() ||
          WhileStmt() ||
          IfStmt():
        break;
    }
  }

  List<Object> _getVector(String name) =>
      vectors[name] ?? (throw _Failure('Não existe o vetor $name.'));

  int _getTargetSize(String target) =>
      markSizes[target] ?? (throw _Failure('Não dá para marcar em $target.'));

  int _requireIndex(String name, int size, Object v) {
    final i = _requireInt(v, 'a posição');
    if (size == 0) throw _Failure('$name está vazio.');
    if (i < 0 || i >= size) {
      throw _Failure('Posição $i fora de $name (vai de 0 a ${size - 1}).');
    }
    return i;
  }

  static int _requireInt(Object v, String what) => v is int
      ? v
      : throw _Failure('Era para $what ser um número, mas é ${_typeName(v)}.');

  static String _typeName(Object v) => switch (v) {
    String() => 'uma palavra',
    bool() => 'verdadeiro ou falso',
    _ => 'outra coisa',
  };

  bool _evalCondition(LabExpr e) {
    final v = _eval(e);
    if (v is bool) return v;
    throw _Failure('A condição precisa ser uma comparação, mas é ${_typeName(v)}.');
  }

  Object _eval(LabExpr e) {
    switch (e) {
      case NumExpr(:final value):
        return value;
      case VarExpr(:final name):
        return vars[name] ?? 0;
      case ItemExpr(:final vector, :final index):
        final list = _getVector(vector);
        return list[_requireIndex(vector, list.length, _eval(index!))];
      case VecLenExpr(:final vector):
        return _getVector(vector).length;
      case TextLenExpr(:final of):
        final v = _eval(of!);
        if (v is String) return v.length;
        throw _Failure(
          'tamanho(...) é para palavras, mas recebeu ${_typeName(v)}.',
        );
      case BinExpr(:final op, :final a, :final b):
        final x = _requireInt(_eval(a!), 'a conta');
        final y = _requireInt(_eval(b!), 'a conta');
        return op == '+' ? x + y : x - y;
      case DistExpr(:final a, :final b):
        return (_requireInt(_eval(a!), 'a distância') -
                _requireInt(_eval(b!), 'a distância'))
            .abs();
      case CmpExpr(:final op, :final a, :final b):
        final x = _eval(a!);
        final y = _eval(b!);
        if (op == '=' || op == '≠') return (x == y) == (op == '=');
        final p = _requireInt(x, 'a comparação');
        final q = _requireInt(y, 'a comparação');
        return switch (op) {
          '<' => p < q,
          '≤' => p <= q,
          '>' => p > q,
          _ => p >= q,
        };
      case LogicExpr(:final op, :final a, :final b):
        final x = _evalCondition(a!);
        // Short-circuit like real languages: only evaluate RHS when needed.
        if (op == 'e') return x && _evalCondition(b!);
        return x || _evalCondition(b!);
      case MarkedCountExpr(:final target):
        _getTargetSize(target);
        return marks[target]?.length ?? 0;
      case IsMarkedExpr(:final target, :final index):
        final size = _getTargetSize(target);
        return marks[target]!.contains(
          _requireIndex(target, size, _eval(index!)),
        );
      case LinesCountExpr():
        return lines.length;
    }
  }
}
