import 'package:flutter/foundation.dart';

import '../models/lab_block.dart';
import '../services/lab_storage.dart';

/// Área de trabalho de um problema: a lista de blocos, salva no aparelho a
/// cada mudança.
class LabWorkspace extends ChangeNotifier {
  final int problemId;
  final LabStorage storage;

  /// Blocos de quando a área está vazia (desafios preparados).
  final List<LabBlock> Function()? initial;

  final List<LabBlock> blocks = [];
  bool _carregou = false;
  int _proximoId = 0;

  LabWorkspace(
    this.problemId, {
    this.storage = const LabStorage(),
    this.initial,
  });

  bool get loaded => _carregou;

  /// Carrega os blocos salvos ou, sem nada salvo, os [initial].
  Future<void> load() async {
    final salvos = await storage.loadWorkspace(problemId);
    blocks
      ..clear()
      ..addAll(salvos ?? initial?.call() ?? const []);
    _carregou = true;
    notifyListeners();
  }

  /// Adiciona um bloco novo do tipo [kind] no fim e devolve ele.
  LabBlock add(LabBlockKind kind) {
    final iguais = blocks.where((b) => b.kind == kind).length;
    final bloco = LabBlock.create(
      kind,
      '${kind.name}_${DateTime.now().microsecondsSinceEpoch}_${_proximoId++}',
      '${kind.label} ${iguais + 1}',
    );
    blocks.add(bloco);
    changed();
    return bloco;
  }

  void remove(String id) {
    blocks.removeWhere((b) => b.id == id);
    changed();
  }

  /// Move o bloco de [de] para [para] (índice final na lista).
  void reorder(int de, int para) {
    if (de == para) return;
    blocks.insert(para, blocks.removeAt(de));
    changed();
  }

  void toggleCollapsed(LabBlock bloco) {
    bloco.collapsed = !bloco.collapsed;
    changed();
  }

  /// Avise depois de mudar um bloco: redesenha e salva.
  void changed() {
    notifyListeners();
    storage.saveWorkspace(problemId, blocks);
  }

  /// Apaga tudo; um desafio preparado volta ao começo.
  Future<void> clear() async {
    await storage.clearWorkspace(problemId);
    blocks
      ..clear()
      ..addAll(initial?.call() ?? const []);
    notifyListeners();
  }
}
