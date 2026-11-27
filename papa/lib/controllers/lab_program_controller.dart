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

  void addVariable(String nome) {
    _criadas.add(nome);
    notifyListeners();
  }

  String _id() => 'b${DateTime.now().microsecondsSinceEpoch}_${_proximo++}';

  /// Bloco novo do tipo [t] com nomes já escolhidos (os valores ficam vazios).
  LabStmt create(LabBlockType t) {
    final id = _id();
    final vetor = vectors.firstOrNull ?? '';
    final alvo = markTargets.firstOrNull ?? '';
    final indice = variables.firstWhere(
      (v) => const ['i', 'k', 's', 'h'].contains(v),
      orElse: () => 'i',
    );
    final conta = variables.firstWhere(
      (v) => !const ['i', 'k', 's', 'h', 'p'].contains(v),
      orElse: () => 'x',
    );
    return switch (t) {
      LabBlockType.forEach => ForEachStmt(
        id,
        variables.contains('p') ? 'p' : indice,
        vetor,
      ),
      LabBlockType.forIndex => ForIndexStmt(id, indice, vetor),
      LabBlockType.forRange => ForRangeStmt(id, indice, null, null),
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
      LabBlockType.pointer => PointerStmt(id, 'i', vetor, null),
    };
  }

  /// Põe [bloco] no fim de [corpo] (o programa ou o corpo de um controle).
  void add(List<LabStmt> corpo, LabStmt bloco) {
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
