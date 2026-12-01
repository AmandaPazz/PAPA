import 'package:flutter/foundation.dart';

import '../models/trail.dart';

/// O que comemorar ao mostrar uma trilha.
class TrailCelebration {
  /// Problemas concluídos desde a última vez que a trilha apareceu.
  final Set<int> problems;

  /// A trilha acabou de ser concluída.
  final bool trailCompleted;

  const TrailCelebration({
    this.problems = const {},
    this.trailCompleted = false,
  });

  bool get isEmpty => problems.isEmpty && !trailCompleted;
}

/// Lembra o que o aluno já viu e o que já foi comemorado, só na memória
/// (vale até fechar o app). Cada evento é comemorado uma vez.
class TrailCelebrations {
  final _vistos = <String, Set<int>>{};
  final _comemorados = <Object>{};
  bool? _entradaTerminada;

  /// Compara a trilha com a última vez que ela apareceu. Na primeira vez só
  /// guarda o estado, sem comemorar.
  TrailCelebration onShown(TrailProgress trilha) {
    final id = trilha.trail.id;
    final agora = {
      for (final n in trilha.nodes)
        if (n.state == TrailNodeState.completed) n.problem.problemId,
    };
    final antes = _vistos[id];
    _vistos[id] = agora;
    if (antes == null) return const TrailCelebration();

    final novos = agora.difference(antes);
    return TrailCelebration(
      problems: {
        for (final p in novos)
          if (_comemorados.add(('problema', id, p))) p,
      },
      trailCompleted:
          novos.isNotEmpty &&
          trilha.finished &&
          _comemorados.add(('trilha', id)),
    );
  }

  /// True uma única vez: quando a trilha de entrada passa de não concluída
  /// para concluída diante do aluno (e libera as outras).
  bool unlockedTrails(List<TrailProgress> lista) {
    final terminou = lista.first.finished && lista.first.nodes.isNotEmpty;
    final antes = _entradaTerminada;
    _entradaTerminada = terminou;
    return antes == false && terminou && _comemorados.add('liberou');
  }

  @visibleForTesting
  void clear() {
    _vistos.clear();
    _comemorados.clear();
    _entradaTerminada = null;
  }
}

/// As comemorações do app (uma só memória para todas as telas).
final trailCelebrations = TrailCelebrations();
