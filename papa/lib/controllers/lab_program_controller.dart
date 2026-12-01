import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/lab_challenge.dart';
import '../models/lab_program.dart';

/// Programa em blocos sendo montado: inserir, remover, reordenar e
/// variáveis novas. Avisa a cada mudança (a tela salva e reinicia a
/// execução).
class LabProgramController extends ChangeNotifier {
  final LabChallenge challenge;
  final List<LabStmt> program;

  /// Só para ver (a solução ótima).
  final bool readOnly;

  final _criadas = <String>{};
  int _proximo = 0;

  LabProgramController(
    this.challenge, {
    List<LabStmt>? program,
    this.readOnly = false,
  }) : program = program ?? [];

  /// Nomes dos vetores, dos alvos de marcação e das variáveis disponíveis.
  late final _mundo = challenge.world(challenge.example);
  List<String> get vectors => _mundo.vectors.keys.toList();
  List<String> get markTargets => _mundo.markSizes.keys.toList();
  bool get hasLines => _mundo.lines;

  /// Variáveis da paleta, as já usadas no programa e as criadas agora.
  List<String> get variables => {
    ...challenge.palette.variables,
    ..._mundo.variables.keys,
    for (final s in todosOsBlocos(program))
      ...switch (s) {
        ForEachStmt(:final varName) ||
        ForIndexStmt(:final varName) ||
        ForRangeStmt(:final varName) ||
        AssignStmt(:final varName) => [varName],
        _ => const <String>[],
      },
    ..._criadas,
  }.toList();

  /// Variáveis criadas pelo aluno: começam em 0 e são salvas com o
  /// programa.
  List<String> get created => [..._criadas];

  /// Restaura as variáveis criadas salvas (sem avisar).
  void restoreCreated(Iterable<String> nomes) => _criadas.addAll(nomes);

  /// Por que [nome] não serve para uma variável nova; nulo se serve.
  String? invalidName(String nome, {String? renaming}) {
    if (nome.isEmpty) return 'Digite um nome.';
    if (!RegExp(r'^[A-Za-zÀ-ÿ_][A-Za-zÀ-ÿ0-9_]*$').hasMatch(nome)) {
      return 'Use letras, números e _, sem espaço e sem começar com número.';
    }
    if (nome == renaming) return null;
    final usados = {
      ...variables,
      ...vectors,
      ...markTargets,
      ...labLoopNames,
      ...challenge.palette.pointerNames,
      challenge.palette.elementName,
    };
    return usados.contains(nome) ? 'Já existe algo com esse nome.' : null;
  }

  void addVariable(String nome) {
    _criadas.add(nome);
    notifyListeners();
  }

  /// [nome] aparece em algum bloco do programa.
  bool inUse(String nome) =>
      jsonEncode(LabStmt.listToJson(program))
          .contains(RegExp('"(var|v)":"${RegExp.escape(nome)}"'));

  /// Apaga uma variável criada que nenhum bloco usa.
  void removeVariable(String nome) {
    if (inUse(nome) || !_criadas.remove(nome)) return;
    notifyListeners();
  }

  /// Renomeia uma variável criada e todos os blocos que a usam.
  void renameVariable(String de, String para) {
    if (de == para || !_criadas.contains(de)) return;
    final ordem = [for (final n in _criadas) n == de ? para : n];
    _criadas
      ..clear()
      ..addAll(ordem);
    // "var" nos comandos e {"t": "var", "v": ...} nos valores
    Object? trocar(Object? j) => switch (j) {
      Map<String, dynamic> m => <String, dynamic>{
        for (final MapEntry(:key, :value) in m.entries)
          key: value == de && (key == 'var' || key == 'v' && m['t'] == 'var')
              ? para
              : trocar(value),
      },
      List l => [for (final x in l) trocar(x)],
      _ => j,
    };
    replaceAll(LabStmt.listFromJson(trocar(LabStmt.listToJson(program))));
  }

  String _id() => 'b${DateTime.now().microsecondsSinceEpoch}_${_proximo++}';

  /// Bloco novo do tipo [t] com nomes já escolhidos (os valores ficam vazios).
  LabStmt create(LabBlockType t) {
    final id = _id();
    final vetor = vectors.firstOrNull ?? '';
    final alvo = markTargets.firstOrNull ?? '';
    final conta = challenge.palette.mainVariable;
    return switch (t) {
      LabBlockType.forEach => ForEachStmt(id, elementDefault(), vetor),
      LabBlockType.forIndex => ForIndexStmt(id, loopDefault(), vetor),
      LabBlockType.forRange => ForRangeStmt(id, loopDefault(), null, null),
      LabBlockType.whileLoop => WhileStmt(id, null),
      LabBlockType.ifElse => IfStmt(id, null),
      LabBlockType.assignSet => AssignStmt(id, LabAssign.set, conta, null),
      LabBlockType.assignAdd => AssignStmt(id, LabAssign.add, conta, null),
      LabBlockType.assignMax => AssignStmt(id, LabAssign.max, conta, null),
      LabBlockType.assignMin => AssignStmt(id, LabAssign.min, conta, null),
      LabBlockType.vecAdd => VecAddStmt(id, vetor, null, null),
      LabBlockType.mark => MarkStmt(id, alvo, null),
      LabBlockType.clearMarks => ClearMarksStmt(id, alvo),
      LabBlockType.appendWord => AppendWordStmt(id, null),
      LabBlockType.newLine => NewLineStmt(id),
      LabBlockType.pointer => PointerStmt(id, pointerDefault(), vetor, null),
    };
  }

  /// Laço de posição: i, ou o primeiro de [labLoopNames] que nenhum laço em
  /// volta ([acima]) usa.
  String loopDefault([Set<String> acima = const {}]) => labLoopNames.firstWhere(
    (v) => !acima.contains(v),
    orElse: () => labLoopNames.last,
  );

  /// Laço de elemento: o nome do desafio (ex.: palavra); se um laço em volta
  /// já usa, palavra2, palavra3...
  String elementDefault([Set<String> acima = const {}]) {
    final base = challenge.palette.elementName;
    var nome = base;
    for (var k = 2; acima.contains(nome); k++) {
      nome = '$base$k';
    }
    return nome;
  }

  /// Seta solta: o primeiro nome da paleta que não é variável nem laço.
  String pointerDefault() {
    final ocupados = {...variables, ...loopVariables, ...labLoopNames};
    return challenge.palette.pointerNames.firstWhere(
      (p) => !ocupados.contains(p),
      orElse: () => 'seta${challenge.palette.pointerNames.length + 1}',
    );
  }

  /// Variáveis dos laços do programa (cada uma tem a sua cor).
  Set<String> get loopVariables => {
    for (final s in todosOsBlocos(program))
      if (s
          case ForEachStmt(:final varName) ||
              ForIndexStmt(:final varName) ||
              ForRangeStmt(:final varName))
        varName,
  };

  /// Variáveis dos laços que envolvem [corpo] (vazio no programa).
  Set<String> loopsAround(List<LabStmt> corpo) {
    Set<String>? busca(List<LabStmt> lista, Set<String> acima) {
      if (identical(lista, corpo)) return acima;
      for (final s in lista) {
        final dentro = switch (s) {
          ForEachStmt(:final varName) ||
          ForIndexStmt(:final varName) ||
          ForRangeStmt(:final varName) => {...acima, varName},
          _ => acima,
        };
        for (final b in s.bodies) {
          if (busca(b, dentro) case final r?) return r;
        }
      }
      return null;
    }

    return busca(program, const {}) ?? const {};
  }

  /// Põe [bloco] no fim de [corpo] (o programa ou o corpo de um controle).
  /// Um laço novo recebe o nome padrão que não colide com os laços em volta
  /// (i, depois j, depois k).
  void add(List<LabStmt> corpo, LabStmt bloco) {
    final acima = loopsAround(corpo);
    switch (bloco) {
      case ForEachStmt b:
        b.varName = elementDefault(acima);
      case ForIndexStmt b:
        b.varName = loopDefault(acima);
      case ForRangeStmt b:
        b.varName = loopDefault(acima);
      case _:
    }
    corpo.add(bloco);
    changed();
  }

  void remove(String id) {
    removerBloco(program, id);
    changed();
  }

  /// Move dentro de [corpo] de [de] para [para] (índice final).
  void reorder(List<LabStmt> corpo, int de, int para) {
    if (de == para) return;
    corpo.insert(para, corpo.removeAt(de));
    changed();
  }

  /// Troca todo o programa (exemplo pronto ou limpar).
  void replaceAll(List<LabStmt> novo) {
    program
      ..clear()
      ..addAll(novo);
    changed();
  }

  /// Avise depois de mudar um bloco no lugar.
  void changed() => notifyListeners();
}
