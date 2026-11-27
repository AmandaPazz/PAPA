import 'dart:math' as math;

import 'lab_program.dart';

/// Estruturas iniciais de um problema: vetores, variáveis, alvos que podem
/// ser marcados (com tamanho) e se há texto em linhas.
class LabWorld {
  final Map<String, List<Object>> vectors;

  /// Valores iniciais (números ou palavras).
  final Map<String, Object> variables;

  /// Alvo → quantidade de posições. Um alvo com o nome de um vetor marca as
  /// células desse vetor.
  final Map<String, int> markSizes;
  final bool lines;

  const LabWorld({
    this.vectors = const {},
    this.variables = const {},
    this.markSizes = const {},
    this.lines = false,
  });
}

/// Erro ao montar ou rodar o programa, no bloco [blockId].
class LabRunError {
  final String message;
  final String? blockId;

  const LabRunError(this.message, this.blockId);
}

class _Falha implements Exception {
  final String mensagem;
  const _Falha(this.mensagem);
}

/// Uma instrução da máquina; [block] é o comando de origem (destacado).
sealed class _Instr {
  final String block;
  const _Instr(this.block);
}

/// Executa um comando simples (ação ou atribuição).
class _Exec extends _Instr {
  final LabStmt stmt;
  const _Exec(super.block, this.stmt);
}

/// Atribuição criada pelo compilador (contadores dos laços).
class _Set extends _Instr {
  final String name;
  final LabExpr value;

  /// Ponteiro (nome, vetor, contador) que passa a mostrar o elemento lido.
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

/// Executa um programa em blocos, uma instrução por passo. Cada instrução
/// conta uma operação. Determinística: o mesmo programa e as mesmas
/// estruturas dão sempre o mesmo resultado.
class LabMachine {
  final Map<String, List<Object>> vectors;
  final Map<String, Object> vars;
  final Map<String, Set<int>> marks;
  final Map<String, int> markSizes;
  final List<List<String>> lines = [];
  final bool hasLines;

  /// Ponteiros para mostrar: nome → (vetor, posição). Os dos laços "Para
  /// cada" usam o nome da variável; as setas soltas, "seta nome".
  final Map<String, (String, int)> pointers = {};

  /// Variáveis dos laços (para dar a cada uma a sua cor).
  final Set<String> loopVars = {};

  final _code = <_Instr>[];
  final _seguidores = <(String, String, String)>[];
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
      _compilar(program);
    } on LabRunError catch (e) {
      error = e;
    }
  }

  /// Terminou (normalmente ou com erro).
  bool get finished => error != null || _pc >= _code.length;

  /// Bloco que vai rodar agora; nulo quando terminou.
  String? get currentBlock => finished ? null : _code[_pc].block;

  /// Variáveis visíveis (sem os contadores internos dos laços).
  Map<String, Object> get visibleVars => {
    for (final MapEntry(:key, :value) in vars.entries)
      if (!key.startsWith('#')) key: value,
  };

  // ---------------------------------------------------------------- compilar

  void _compilar(List<LabStmt> programa) {
    for (final s in programa) {
      _comando(s);
    }
  }

  static Never _incompleto(String id) =>
      throw LabRunError('Complete o bloco: falta um valor.', id);

  void _exigir(LabExpr? e, String id) {
    if (e == null) _incompleto(id);
    switch (e) {
      case ItemExpr(:final index):
        _exigir(index, id);
      case TextLenExpr(:final of):
        _exigir(of, id);
      case BinExpr(:final a, :final b) ||
          CmpExpr(:final a, :final b) ||
          LogicExpr(:final a, :final b) ||
          DistExpr(:final a, :final b):
        _exigir(a, id);
        _exigir(b, id);
      case IsMarkedExpr(:final index):
        _exigir(index, id);
      case NumExpr() ||
          VarExpr() ||
          VecLenExpr() ||
          MarkedCountExpr() ||
          LinesCountExpr():
        break;
    }
  }

  void _laco(String id, LabExpr cond, void Function() corpo, _Instr passo) {
    final teste = _JumpIfFalse(id, cond);
    final inicio = _code.length;
    _code.add(teste);
    corpo();
    _code.add(passo);
    _code.add(_Jump(id)..target = inicio);
    teste.target = _code.length;
  }

  void _comando(LabStmt s) {
    final id = s.id;
    switch (s) {
      case ForEachStmt(:final varName, :final vector, :final body):
        loopVars.add(varName);
        final k = '#$id';
        _code.add(_Set(id, k, const NumExpr(0)));
        _laco(id, CmpExpr('<', VarExpr(k), VecLenExpr(vector)), () {
          _code.add(
            _Set(
              id,
              varName,
              ItemExpr(vector, VarExpr(k)),
              follow: (varName, vector, k),
            ),
          );
          body.forEach(_comando);
        }, _Set(id, k, BinExpr('+', VarExpr(k), const NumExpr(1))));
      case ForIndexStmt(:final varName, :final vector, :final body):
        loopVars.add(varName);
        _code.add(_Set(id, varName, const NumExpr(0)));
        _seguidores.add((varName, vector, varName));
        _laco(
          id,
          CmpExpr('<', VarExpr(varName), VecLenExpr(vector)),
          () => body.forEach(_comando),
          _Set(id, varName, BinExpr('+', VarExpr(varName), const NumExpr(1))),
        );
      case ForRangeStmt(:final varName, :final from, :final to, :final body):
        loopVars.add(varName);
        _exigir(from, id);
        _exigir(to, id);
        _code.add(_Set(id, varName, from!));
        _laco(
          id,
          CmpExpr('≤', VarExpr(varName), to!),
          () => body.forEach(_comando),
          _Set(id, varName, BinExpr('+', VarExpr(varName), const NumExpr(1))),
        );
      case WhileStmt(:final cond, :final body):
        _exigir(cond, id);
        final teste = _JumpIfFalse(id, cond!);
        final inicio = _code.length;
        _code.add(teste);
        body.forEach(_comando);
        _code.add(_Jump(id)..target = inicio);
        teste.target = _code.length;
      case IfStmt(:final cond, :final then, :final otherwise):
        _exigir(cond, id);
        final teste = _JumpIfFalse(id, cond!);
        _code.add(teste);
        then.forEach(_comando);
        if (otherwise.isEmpty) {
          teste.target = _code.length;
        } else {
          final pula = _Jump(id);
          _code.add(pula);
          teste.target = _code.length;
          otherwise.forEach(_comando);
          pula.target = _code.length;
        }
      case AssignStmt(:final expr):
        _exigir(expr, id);
        _code.add(_Exec(id, s));
      case VecAddStmt(:final index, :final expr):
        _exigir(index, id);
        _exigir(expr, id);
        _code.add(_Exec(id, s));
      case MarkStmt(:final index) || PointerStmt(:final index):
        _exigir(index, id);
        _code.add(_Exec(id, s));
      case AppendWordStmt(:final expr):
        _exigir(expr, id);
        _code.add(_Exec(id, s));
      case ClearMarksStmt() || NewLineStmt():
        _code.add(_Exec(id, s));
    }
  }

  // ---------------------------------------------------------------- executar

  /// Roda uma instrução.
  void step() {
    if (finished) return;
    final instr = _code[_pc];
    ops++;
    try {
      _pc = _executar(instr);
      _seguirPonteiros();
    } on _Falha catch (f) {
      error = LabRunError(f.mensagem, instr.block);
    }
  }

  /// Roda até terminar ou passar de [budget] operações; devolve se
  /// terminou dentro do limite.
  bool run(int budget) {
    while (!finished) {
      if (ops >= budget) return false;
      final instr = _code[_pc];
      ops++;
      try {
        _pc = _executar(instr);
      } on _Falha catch (f) {
        error = LabRunError(f.mensagem, instr.block);
      }
    }
    _seguirPonteiros();
    return true;
  }

  void _seguirPonteiros() {
    for (final (nome, vetor, contador) in _seguidores) {
      final i = vars[contador];
      final v = vectors[vetor];
      if (i is int && v != null && i >= 0 && i < v.length) {
        pointers[nome] = (vetor, i);
      }
    }
  }

  int _executar(_Instr instr) {
    switch (instr) {
      case _Set(:final name, :final value, :final follow):
        vars[name] = _valor(value);
        if (follow case (final p, final v, final k)) {
          pointers[p] = (v, vars[k]! as int);
        }
      case _Jump(:final target):
        return target;
      case _JumpIfFalse(:final cond, :final target):
        if (!_condicao(cond)) return target;
      case _Exec(:final stmt):
        _acao(stmt);
    }
    return _pc + 1;
  }

  void _acao(LabStmt s) {
    switch (s) {
      case AssignStmt(:final kind, :final varName, :final expr):
        final valor = _valor(expr!);
        if (kind == LabAssign.set) {
          vars[varName] = valor;
          return;
        }
        final v = _inteiro(valor, 'o valor');
        final antes = _inteiro(vars[varName] ?? 0, varName);
        vars[varName] = switch (kind) {
          LabAssign.set => v,
          LabAssign.add => antes + v,
          LabAssign.max => math.max(antes, v),
          LabAssign.min => math.min(antes, v),
        };
      case VecAddStmt(:final vector, :final index, :final expr):
        final lista = _vetor(vector);
        final i = _posicao(vector, lista.length, _valor(index!));
        lista[i] =
            _inteiro(lista[i], '$vector[$i]') +
            _inteiro(_valor(expr!), 'o valor');
      case MarkStmt(:final target, :final index):
        final tamanho = _tamanhoDoAlvo(target);
        marks[target]!.add(_posicao(target, tamanho, _valor(index!)));
      case ClearMarksStmt(:final target):
        _tamanhoDoAlvo(target);
        marks[target]!.clear();
      case AppendWordStmt(:final expr):
        final palavra = _valor(expr!);
        if (palavra is! String) {
          throw const _Falha('Só dá para adicionar palavras na linha.');
        }
        if (lines.isEmpty) {
          throw const _Falha(
            'Não há linha para a palavra: use "começar nova linha" antes.',
          );
        }
        lines.last.add(palavra);
      case NewLineStmt():
        if (!hasLines) throw const _Falha('Este problema não tem linhas.');
        lines.add([]);
      case PointerStmt(:final pointer, :final vector, :final index):
        final lista = _vetor(vector);
        pointers['seta $pointer'] = (
          vector,
          _posicao(vector, lista.length, _valor(index!)),
        );
      case ForEachStmt() ||
          ForIndexStmt() ||
          ForRangeStmt() ||
          WhileStmt() ||
          IfStmt():
        break;
    }
  }

  List<Object> _vetor(String nome) =>
      vectors[nome] ?? (throw _Falha('Não existe o vetor $nome.'));

  int _tamanhoDoAlvo(String alvo) =>
      markSizes[alvo] ?? (throw _Falha('Não dá para marcar em $alvo.'));

  int _posicao(String nome, int tamanho, Object v) {
    final i = _inteiro(v, 'a posição');
    if (tamanho == 0) throw _Falha('$nome está vazio.');
    if (i < 0 || i >= tamanho) {
      throw _Falha('Posição $i fora de $nome (vai de 0 a ${tamanho - 1}).');
    }
    return i;
  }

  static int _inteiro(Object v, String oQue) => v is int
      ? v
      : throw _Falha('Era para $oQue ser um número, mas é ${_tipo(v)}.');

  static String _tipo(Object v) => switch (v) {
    String() => 'uma palavra',
    bool() => 'verdadeiro ou falso',
    _ => 'outra coisa',
  };

  bool _condicao(LabExpr e) {
    final v = _valor(e);
    if (v is bool) return v;
    throw _Falha('A condição precisa ser uma comparação, mas é ${_tipo(v)}.');
  }

  Object _valor(LabExpr e) {
    switch (e) {
      case NumExpr(:final value):
        return value;
      case VarExpr(:final name):
        return vars[name] ?? 0;
      case ItemExpr(:final vector, :final index):
        final lista = _vetor(vector);
        return lista[_posicao(vector, lista.length, _valor(index!))];
      case VecLenExpr(:final vector):
        return _vetor(vector).length;
      case TextLenExpr(:final of):
        final v = _valor(of!);
        if (v is String) return v.length;
        throw _Falha('tamanho(...) é para palavras, mas recebeu ${_tipo(v)}.');
      case BinExpr(:final op, :final a, :final b):
        final x = _inteiro(_valor(a!), 'a conta');
        final y = _inteiro(_valor(b!), 'a conta');
        return op == '+' ? x + y : x - y;
      case DistExpr(:final a, :final b):
        return (_inteiro(_valor(a!), 'a distância') -
                _inteiro(_valor(b!), 'a distância'))
            .abs();
      case CmpExpr(:final op, :final a, :final b):
        final x = _valor(a!);
        final y = _valor(b!);
        if (op == '=' || op == '≠') return (x == y) == (op == '=');
        final p = _inteiro(x, 'a comparação');
        final q = _inteiro(y, 'a comparação');
        return switch (op) {
          '<' => p < q,
          '≤' => p <= q,
          '>' => p > q,
          _ => p >= q,
        };
      case LogicExpr(:final op, :final a, :final b):
        final x = _condicao(a!);
        // Como nas linguagens de verdade: só olha o segundo se precisar
        if (op == 'e') return x && _condicao(b!);
        return x || _condicao(b!);
      case MarkedCountExpr(:final target):
        _tamanhoDoAlvo(target);
        return marks[target]?.length ?? 0;
      case IsMarkedExpr(:final target, :final index):
        final tamanho = _tamanhoDoAlvo(target);
        return marks[target]!.contains(
          _posicao(target, tamanho, _valor(index!)),
        );
      case LinesCountExpr():
        return lines.length;
    }
  }
}
