/// Block-based program model for the Logic Lab: immutable value expressions
/// and mutable statements (with IDs for inserting, removing, and reordering).
library;

/// Value expression block. An empty slot is `null`.
sealed class LabExpr {
  const LabExpr();

  /// Human-readable label shown on screen.
  String get label;

  Map<String, dynamic> toJson();

  static LabExpr? fromJson(Object? json) {
    if (json == null) return null;
    final m = json as Map<String, dynamic>;
    LabExpr? expr(String k) => fromJson(m[k]);
    return switch (m['t']) {
      'num' => NumExpr(m['v'] as int),
      'var' => VarExpr(m['v'] as String),
      'item' => ItemExpr(m['vec'] as String, expr('i')),
      'veclen' => VecLenExpr(m['vec'] as String),
      'textlen' => TextLenExpr(expr('a')),
      'bin' => BinExpr(m['op'] as String, expr('a'), expr('b')),
      'cmp' => CmpExpr(m['op'] as String, expr('a'), expr('b')),
      'logic' => LogicExpr(m['op'] as String, expr('a'), expr('b')),
      'dist' => DistExpr(expr('a'), expr('b')),
      'marked' => MarkedCountExpr(m['alvo'] as String),
      'ismarked' => IsMarkedExpr(m['alvo'] as String, expr('i')),
      'lines' => const LinesCountExpr(),
      _ => throw FormatException('Unknown value block: ${m['t']}'),
    };
  }
}

String _slotLabel(LabExpr? e) => e?.label ?? '?';

/// Constant integer literal.
class NumExpr extends LabExpr {
  final int value;
  const NumExpr(this.value);
  @override
  String get label => '$value';
  @override
  Map<String, dynamic> toJson() => {'t': 'num', 'v': value};
}

/// Variable reference.
class VarExpr extends LabExpr {
  final String name;
  const VarExpr(this.name);
  @override
  String get label => name;
  @override
  Map<String, dynamic> toJson() => {'t': 'var', 'v': name};
}

/// Vector element lookup: `vector[i]`.
class ItemExpr extends LabExpr {
  final String vector;
  final LabExpr? index;
  const ItemExpr(this.vector, this.index);
  @override
  String get label => '$vector[${_slotLabel(index)}]';
  @override
  Map<String, dynamic> toJson() => {
    't': 'item',
    'vec': vector,
    'i': index?.toJson(),
  };
}

/// Number of elements in a vector.
class VecLenExpr extends LabExpr {
  final String vector;
  const VecLenExpr(this.vector);
  @override
  String get label => 'tamanho de $vector';
  @override
  Map<String, dynamic> toJson() => {'t': 'veclen', 'vec': vector};
}

/// Number of characters in a word.
class TextLenExpr extends LabExpr {
  final LabExpr? of;
  const TextLenExpr(this.of);
  @override
  String get label => 'tamanho(${_slotLabel(of)})';
  @override
  Map<String, dynamic> toJson() => {'t': 'textlen', 'a': of?.toJson()};
}

/// Binary arithmetic operation: `+` or `−`.
class BinExpr extends LabExpr {
  final String op;
  final LabExpr? a;
  final LabExpr? b;
  const BinExpr(this.op, this.a, this.b);
  @override
  String get label => '${_slotLabel(a)} $op ${_slotLabel(b)}';
  @override
  Map<String, dynamic> toJson() => {
    't': 'bin',
    'op': op,
    'a': a?.toJson(),
    'b': b?.toJson(),
  };
}

/// Comparison operation: `<`, `≤`, `>`, `≥`, `=`, or `≠`.
class CmpExpr extends LabExpr {
  final String op;
  final LabExpr? a;
  final LabExpr? b;
  const CmpExpr(this.op, this.a, this.b);
  @override
  String get label => '${_slotLabel(a)} $op ${_slotLabel(b)}';
  @override
  Map<String, dynamic> toJson() => {
    't': 'cmp',
    'op': op,
    'a': a?.toJson(),
    'b': b?.toJson(),
  };
}

/// Combines two boolean conditions with `e` (and) or `ou` (or).
class LogicExpr extends LabExpr {
  final String op;
  final LabExpr? a;
  final LabExpr? b;
  const LogicExpr(this.op, this.a, this.b);
  @override
  String get label => '${_slotLabel(a)} $op ${_slotLabel(b)}';
  @override
  Map<String, dynamic> toJson() => {
    't': 'logic',
    'op': op,
    'a': a?.toJson(),
    'b': b?.toJson(),
  };
}

/// Absolute distance between two numbers.
class DistExpr extends LabExpr {
  final LabExpr? a;
  final LabExpr? b;
  const DistExpr(this.a, this.b);
  @override
  String get label => 'distância(${_slotLabel(a)}, ${_slotLabel(b)})';
  @override
  Map<String, dynamic> toJson() => {
    't': 'dist',
    'a': a?.toJson(),
    'b': b?.toJson(),
  };
}

/// Number of marked positions in [target].
class MarkedCountExpr extends LabExpr {
  final String target;
  const MarkedCountExpr(this.target);
  @override
  String get label => 'marcados em $target';
  @override
  Map<String, dynamic> toJson() => {'t': 'marked', 'alvo': target};
}

/// Whether [index] in [target] is currently marked.
class IsMarkedExpr extends LabExpr {
  final String target;
  final LabExpr? index;
  const IsMarkedExpr(this.target, this.index);
  @override
  String get label => '$target[${_slotLabel(index)}] marcado';
  @override
  Map<String, dynamic> toJson() => {
    't': 'ismarked',
    'alvo': target,
    'i': index?.toJson(),
  };
}

/// Current number of lines in the text output.
class LinesCountExpr extends LabExpr {
  const LinesCountExpr();
  @override
  String get label => 'linhas';
  @override
  Map<String, dynamic> toJson() => {'t': 'lines'};
}

/// Assignment mode for an [AssignStmt].
enum LabAssign {
  set('guardar em', 'set'),
  add('somar em', 'add'),
  max('guardar maior em', 'max'),
  min('guardar menor em', 'min');

  const LabAssign(this.label, this.key);
  final String label;
  final String key;
}

/// Statement block. Control blocks contain nested statement bodies.
sealed class LabStmt {
  final String id;
  LabStmt(this.id);

  /// Nested statement bodies inside this block (empty for action blocks).
  List<List<LabStmt>> get bodies => const [];

  Map<String, dynamic> toJson();

  static List<Map<String, dynamic>> listToJson(List<LabStmt> list) => [
    for (final s in list) s.toJson(),
  ];

  static List<LabStmt> listFromJson(Object? json) => [
    for (final s in json as List? ?? []) fromJson(s as Map<String, dynamic>),
  ];

  static LabStmt fromJson(Map<String, dynamic> m) {
    final id = m['id'] as String;
    LabExpr? expr(String k) => LabExpr.fromJson(m[k]);
    List<LabStmt> body(String k) => listFromJson(m[k]);
    return switch (m['t']) {
      'foreach' => ForEachStmt(
        id,
        m['var'] as String,
        m['vec'] as String,
        body('body'),
      ),
      'forindex' => ForIndexStmt(
        id,
        m['var'] as String,
        m['vec'] as String,
        body('body'),
      ),
      'forrange' => ForRangeStmt(
        id,
        m['var'] as String,
        expr('from'),
        expr('to'),
        body('body'),
      ),
      'while' => WhileStmt(id, expr('cond'), body('body')),
      'if' => IfStmt(id, expr('cond'), body('then'), body('else')),
      'assign' => AssignStmt(
        id,
        LabAssign.values.firstWhere((a) => a.key == m['kind']),
        m['var'] as String,
        expr('expr'),
      ),
      'vecadd' => VecAddStmt(id, m['vec'] as String, expr('i'), expr('expr')),
      'mark' => MarkStmt(id, m['alvo'] as String, expr('i')),
      'clear' => ClearMarksStmt(id, m['alvo'] as String),
      'append' => AppendWordStmt(id, expr('expr')),
      'newline' => NewLineStmt(id),
      'pointer' => PointerStmt(
        id,
        m['p'] as String,
        m['vec'] as String,
        expr('i'),
      ),
      _ => throw FormatException('Unknown statement block: ${m['t']}'),
    };
  }
}

/// "Para cada elemento [varName] de [vector]".
class ForEachStmt extends LabStmt {
  String varName;
  String vector;
  final List<LabStmt> body;
  ForEachStmt(super.id, this.varName, this.vector, [List<LabStmt>? body])
    : body = body ?? [];
  @override
  List<List<LabStmt>> get bodies => [body];
  @override
  Map<String, dynamic> toJson() => {
    't': 'foreach',
    'id': id,
    'var': varName,
    'vec': vector,
    'body': LabStmt.listToJson(body),
  };
}

/// "Para cada posição [varName] de [vector]" (`0` to `length - 1`).
class ForIndexStmt extends LabStmt {
  String varName;
  String vector;
  final List<LabStmt> body;
  ForIndexStmt(super.id, this.varName, this.vector, [List<LabStmt>? body])
    : body = body ?? [];
  @override
  List<List<LabStmt>> get bodies => [body];
  @override
  Map<String, dynamic> toJson() => {
    't': 'forindex',
    'id': id,
    'var': varName,
    'vec': vector,
    'body': LabStmt.listToJson(body),
  };
}

/// "Para [varName] de [from] até [to]" (inclusive).
class ForRangeStmt extends LabStmt {
  String varName;
  LabExpr? from;
  LabExpr? to;
  final List<LabStmt> body;
  ForRangeStmt(
    super.id,
    this.varName,
    this.from,
    this.to, [
    List<LabStmt>? body,
  ]) : body = body ?? [];
  @override
  List<List<LabStmt>> get bodies => [body];
  @override
  Map<String, dynamic> toJson() => {
    't': 'forrange',
    'id': id,
    'var': varName,
    'from': from?.toJson(),
    'to': to?.toJson(),
    'body': LabStmt.listToJson(body),
  };
}

/// "Repetir enquanto [cond]".
class WhileStmt extends LabStmt {
  LabExpr? cond;
  final List<LabStmt> body;
  WhileStmt(super.id, this.cond, [List<LabStmt>? body]) : body = body ?? [];
  @override
  List<List<LabStmt>> get bodies => [body];
  @override
  Map<String, dynamic> toJson() => {
    't': 'while',
    'id': id,
    'cond': cond?.toJson(),
    'body': LabStmt.listToJson(body),
  };
}

/// "Se [cond] ... senão ...".
class IfStmt extends LabStmt {
  LabExpr? cond;
  final List<LabStmt> then;
  final List<LabStmt> otherwise;
  IfStmt(super.id, this.cond, [List<LabStmt>? then, List<LabStmt>? otherwise])
    : then = then ?? [],
      otherwise = otherwise ?? [];
  @override
  List<List<LabStmt>> get bodies => [then, otherwise];
  @override
  Map<String, dynamic> toJson() => {
    't': 'if',
    'id': id,
    'cond': cond?.toJson(),
    'then': LabStmt.listToJson(then),
    'else': LabStmt.listToJson(otherwise),
  };
}

/// "guardar em", "somar em", "guardar maior em", or "guardar menor em".
class AssignStmt extends LabStmt {
  LabAssign kind;
  String varName;
  LabExpr? expr;
  AssignStmt(super.id, this.kind, this.varName, this.expr);
  @override
  Map<String, dynamic> toJson() => {
    't': 'assign',
    'id': id,
    'kind': kind.key,
    'var': varName,
    'expr': expr?.toJson(),
  };
}

/// "somar em [vector][[index]]".
class VecAddStmt extends LabStmt {
  String vector;
  LabExpr? index;
  LabExpr? expr;
  VecAddStmt(super.id, this.vector, this.index, this.expr);
  @override
  Map<String, dynamic> toJson() => {
    't': 'vecadd',
    'id': id,
    'vec': vector,
    'i': index?.toJson(),
    'expr': expr?.toJson(),
  };
}

/// "marcar [target][[index]]".
class MarkStmt extends LabStmt {
  String target;
  LabExpr? index;
  MarkStmt(super.id, this.target, this.index);
  @override
  Map<String, dynamic> toJson() => {
    't': 'mark',
    'id': id,
    'alvo': target,
    'i': index?.toJson(),
  };
}

/// "desmarcar tudo em [target]".
class ClearMarksStmt extends LabStmt {
  String target;
  ClearMarksStmt(super.id, this.target);
  @override
  Map<String, dynamic> toJson() => {'t': 'clear', 'id': id, 'alvo': target};
}

/// "adicionar [expr] na linha atual".
class AppendWordStmt extends LabStmt {
  LabExpr? expr;
  AppendWordStmt(super.id, this.expr);
  @override
  Map<String, dynamic> toJson() => {
    't': 'append',
    'id': id,
    'expr': expr?.toJson(),
  };
}

/// "começar nova linha".
class NewLineStmt extends LabStmt {
  NewLineStmt(super.id);
  @override
  Map<String, dynamic> toJson() => {'t': 'newline', 'id': id};
}

/// "mover ponteiro [pointer] de [vector] para [index]" (visual only).
class PointerStmt extends LabStmt {
  String pointer;
  String vector;
  LabExpr? index;
  PointerStmt(super.id, this.pointer, this.vector, this.index);
  @override
  Map<String, dynamic> toJson() => {
    't': 'pointer',
    'id': id,
    'p': pointer,
    'vec': vector,
    'i': index?.toJson(),
  };
}

/// Depth-first traversal of all statements in [program].
Iterable<LabStmt> allBlocks(List<LabStmt> program) sync* {
  for (final s in program) {
    yield s;
    for (final body in s.bodies) {
      yield* allBlocks(body);
    }
  }
}

/// Removes the statement with [id] from [program]; returns whether it was found.
bool removeBlock(List<LabStmt> program, String id) {
  final i = program.indexWhere((s) => s.id == id);
  if (i >= 0) {
    program.removeAt(i);
    return true;
  }
  for (final s in program) {
    for (final body in s.bodies) {
      if (removeBlock(body, id)) return true;
    }
  }
  return false;
}

/// Independent deep copy of [program].
List<LabStmt> copyProgram(List<LabStmt> program) =>
    LabStmt.listFromJson(LabStmt.listToJson(program));
