/// Programa em blocos da Oficina: valores (expressões, imutáveis) e comandos
/// (mutáveis, com id, para o editor inserir, remover e reordenar).
library;

/// Bloco de valor. Um encaixe vazio é `null`.
sealed class LabExpr {
  const LabExpr();

  /// Texto do bloco como aparece na tela.
  String get label;

  Map<String, dynamic> toJson();

  static LabExpr? fromJson(Object? j) {
    if (j == null) return null;
    final m = j as Map<String, dynamic>;
    LabExpr? e(String k) => fromJson(m[k]);
    return switch (m['t']) {
      'num' => NumExpr(m['v'] as int),
      'var' => VarExpr(m['v'] as String),
      'item' => ItemExpr(m['vec'] as String, e('i')),
      'veclen' => VecLenExpr(m['vec'] as String),
      'textlen' => TextLenExpr(e('a')),
      'bin' => BinExpr(m['op'] as String, e('a'), e('b')),
      'cmp' => CmpExpr(m['op'] as String, e('a'), e('b')),
      'logic' => LogicExpr(m['op'] as String, e('a'), e('b')),
      'dist' => DistExpr(e('a'), e('b')),
      'marked' => MarkedCountExpr(m['alvo'] as String),
      'ismarked' => IsMarkedExpr(m['alvo'] as String, e('i')),
      'lines' => const LinesCountExpr(),
      _ => throw FormatException('Bloco de valor desconhecido: ${m['t']}'),
    };
  }
}

String _rotulo(LabExpr? e) => e?.label ?? '?';

/// Número fixo.
class NumExpr extends LabExpr {
  final int value;
  const NumExpr(this.value);
  @override
  String get label => '$value';
  @override
  Map<String, dynamic> toJson() => {'t': 'num', 'v': value};
}

/// Valor de uma variável.
class VarExpr extends LabExpr {
  final String name;
  const VarExpr(this.name);
  @override
  String get label => name;
  @override
  Map<String, dynamic> toJson() => {'t': 'var', 'v': name};
}

/// Elemento de um vetor: `vetor[i]`.
class ItemExpr extends LabExpr {
  final String vector;
  final LabExpr? index;
  const ItemExpr(this.vector, this.index);
  @override
  String get label => '$vector[${_rotulo(index)}]';
  @override
  Map<String, dynamic> toJson() => {
    't': 'item',
    'vec': vector,
    'i': index?.toJson(),
  };
}

/// Quantidade de elementos de um vetor.
class VecLenExpr extends LabExpr {
  final String vector;
  const VecLenExpr(this.vector);
  @override
  String get label => 'tamanho de $vector';
  @override
  Map<String, dynamic> toJson() => {'t': 'veclen', 'vec': vector};
}

/// Quantidade de letras de uma palavra.
class TextLenExpr extends LabExpr {
  final LabExpr? of;
  const TextLenExpr(this.of);
  @override
  String get label => 'tamanho(${_rotulo(of)})';
  @override
  Map<String, dynamic> toJson() => {'t': 'textlen', 'a': of?.toJson()};
}

/// Conta com dois números: `+` ou `−`.
class BinExpr extends LabExpr {
  final String op;
  final LabExpr? a;
  final LabExpr? b;
  const BinExpr(this.op, this.a, this.b);
  @override
  String get label => '${_rotulo(a)} $op ${_rotulo(b)}';
  @override
  Map<String, dynamic> toJson() => {
    't': 'bin',
    'op': op,
    'a': a?.toJson(),
    'b': b?.toJson(),
  };
}

/// Comparação: `<`, `≤`, `>`, `≥`, `=` ou `≠`.
class CmpExpr extends LabExpr {
  final String op;
  final LabExpr? a;
  final LabExpr? b;
  const CmpExpr(this.op, this.a, this.b);
  @override
  String get label => '${_rotulo(a)} $op ${_rotulo(b)}';
  @override
  Map<String, dynamic> toJson() => {
    't': 'cmp',
    'op': op,
    'a': a?.toJson(),
    'b': b?.toJson(),
  };
}

/// Junta duas condições com `e` ou `ou`.
class LogicExpr extends LabExpr {
  final String op;
  final LabExpr? a;
  final LabExpr? b;
  const LogicExpr(this.op, this.a, this.b);
  @override
  String get label => '${_rotulo(a)} $op ${_rotulo(b)}';
  @override
  Map<String, dynamic> toJson() => {
    't': 'logic',
    'op': op,
    'a': a?.toJson(),
    'b': b?.toJson(),
  };
}

/// Distância entre dois números (sempre positiva).
class DistExpr extends LabExpr {
  final LabExpr? a;
  final LabExpr? b;
  const DistExpr(this.a, this.b);
  @override
  String get label => 'distância(${_rotulo(a)}, ${_rotulo(b)})';
  @override
  Map<String, dynamic> toJson() => {
    't': 'dist',
    'a': a?.toJson(),
    'b': b?.toJson(),
  };
}

/// Quantas posições estão marcadas em [target].
class MarkedCountExpr extends LabExpr {
  final String target;
  const MarkedCountExpr(this.target);
  @override
  String get label => 'marcados em $target';
  @override
  Map<String, dynamic> toJson() => {'t': 'marked', 'alvo': target};
}

/// Se a posição de [target] está marcada.
class IsMarkedExpr extends LabExpr {
  final String target;
  final LabExpr? index;
  const IsMarkedExpr(this.target, this.index);
  @override
  String get label => '$target[${_rotulo(index)}] marcado';
  @override
  Map<String, dynamic> toJson() => {
    't': 'ismarked',
    'alvo': target,
    'i': index?.toJson(),
  };
}

/// Quantas linhas o texto já tem.
class LinesCountExpr extends LabExpr {
  const LinesCountExpr();
  @override
  String get label => 'linhas';
  @override
  Map<String, dynamic> toJson() => {'t': 'lines'};
}

/// Como a variável recebe o valor num [AssignStmt].
enum LabAssign {
  set('guardar em', 'set'),
  add('somar em', 'add'),
  max('guardar maior em', 'max'),
  min('guardar menor em', 'min');

  const LabAssign(this.label, this.key);
  final String label;
  final String key;
}

/// Bloco de comando. Os controles têm corpos (listas) com outros comandos.
sealed class LabStmt {
  final String id;
  LabStmt(this.id);

  /// Corpos de comandos dentro deste (vazio para ações).
  List<List<LabStmt>> get bodies => const [];

  Map<String, dynamic> toJson();

  static List<Map<String, dynamic>> listToJson(List<LabStmt> l) => [
    for (final s in l) s.toJson(),
  ];

  static List<LabStmt> listFromJson(Object? j) => [
    for (final s in j as List? ?? []) fromJson(s as Map<String, dynamic>),
  ];

  static LabStmt fromJson(Map<String, dynamic> m) {
    final id = m['id'] as String;
    LabExpr? e(String k) => LabExpr.fromJson(m[k]);
    List<LabStmt> corpo(String k) => listFromJson(m[k]);
    return switch (m['t']) {
      'foreach' => ForEachStmt(
        id,
        m['var'] as String,
        m['vec'] as String,
        corpo('body'),
      ),
      'forindex' => ForIndexStmt(
        id,
        m['var'] as String,
        m['vec'] as String,
        corpo('body'),
      ),
      'forrange' => ForRangeStmt(
        id,
        m['var'] as String,
        e('from'),
        e('to'),
        corpo('body'),
      ),
      'while' => WhileStmt(id, e('cond'), corpo('body')),
      'if' => IfStmt(id, e('cond'), corpo('then'), corpo('else')),
      'assign' => AssignStmt(
        id,
        LabAssign.values.firstWhere((a) => a.key == m['kind']),
        m['var'] as String,
        e('expr'),
      ),
      'vecadd' => VecAddStmt(id, m['vec'] as String, e('i'), e('expr')),
      'mark' => MarkStmt(id, m['alvo'] as String, e('i')),
      'clear' => ClearMarksStmt(id, m['alvo'] as String),
      'append' => AppendWordStmt(id, e('expr')),
      'newline' => NewLineStmt(id),
      'pointer' => PointerStmt(
        id,
        m['p'] as String,
        m['vec'] as String,
        e('i'),
      ),
      _ => throw FormatException('Bloco desconhecido: ${m['t']}'),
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

/// "Para cada posição [varName] de [vector]" (0 até o tamanho − 1).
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

/// "guardar em", "somar em", "guardar maior em", "guardar menor em".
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

/// "mover ponteiro [pointer] de [vector] para [index]" (só para ver).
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

/// Todos os comandos de [programa], em profundidade.
Iterable<LabStmt> todosOsBlocos(List<LabStmt> programa) sync* {
  for (final s in programa) {
    yield s;
    for (final corpo in s.bodies) {
      yield* todosOsBlocos(corpo);
    }
  }
}

/// Remove o comando [id] de onde estiver; devolve se achou.
bool removerBloco(List<LabStmt> programa, String id) {
  final i = programa.indexWhere((s) => s.id == id);
  if (i >= 0) {
    programa.removeAt(i);
    return true;
  }
  for (final s in programa) {
    for (final corpo in s.bodies) {
      if (removerBloco(corpo, id)) return true;
    }
  }
  return false;
}

/// Cópia independente de [programa].
List<LabStmt> copiarPrograma(List<LabStmt> programa) =>
    LabStmt.listFromJson(LabStmt.listToJson(programa));
