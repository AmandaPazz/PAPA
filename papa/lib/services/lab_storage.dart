import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/lab_block.dart';

/// Situação de um desafio preparado do Laboratório.
class LabChallengeStats {
  final bool solved;
  final int attempts;
  final int hints;
  final bool solutionViewed;

  const LabChallengeStats({
    this.solved = false,
    this.attempts = 0,
    this.hints = 0,
    this.solutionViewed = false,
  });

  /// Algo já foi feito no desafio.
  bool get started => solved || attempts > 0 || hints > 0 || solutionViewed;

  LabChallengeStats copyWith({
    bool? solved,
    int? attempts,
    int? hints,
    bool? solutionViewed,
  }) => LabChallengeStats(
    solved: solved ?? this.solved,
    attempts: attempts ?? this.attempts,
    hints: hints ?? this.hints,
    solutionViewed: solutionViewed ?? this.solutionViewed,
  );

  Map<String, dynamic> toJson() => {
    'solved': solved,
    'attempts': attempts,
    'hints': hints,
    'solutionViewed': solutionViewed,
  };

  factory LabChallengeStats.fromJson(Map<String, dynamic> j) =>
      LabChallengeStats(
        solved: j['solved'] as bool? ?? false,
        attempts: j['attempts'] as int? ?? 0,
        hints: j['hints'] as int? ?? 0,
        solutionViewed: j['solutionViewed'] as bool? ?? false,
      );
}

/// Melhor resultado no "Monte os passos" de um problema.
class LabStepsBest {
  final int checks;
  final int hints;

  const LabStepsBest(this.checks, this.hints);

  /// Menos dicas é melhor; no empate, menos verificações.
  bool betterThan(LabStepsBest outro) =>
      hints < outro.hints || (hints == outro.hints && checks < outro.checks);
}

/// Tudo do Laboratório fica no aparelho (shared_preferences), por problema.
class LabStorage {
  const LabStorage();

  static String _area(int id) => 'lab_area_$id';
  static String _desafio(int id) => 'lab_desafio_$id';
  static String _passos(int id) => 'lab_passos_$id';

  /// Blocos salvos do problema [problemId]; nulo se nunca salvou.
  Future<List<LabBlock>?> loadWorkspace(int problemId) async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_area(problemId));
    if (texto == null) return null;
    return [
      for (final b in jsonDecode(texto) as List)
        LabBlock.fromJson(b as Map<String, dynamic>),
    ];
  }

  Future<void> saveWorkspace(int problemId, List<LabBlock> blocos) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _area(problemId),
      jsonEncode([for (final b in blocos) b.toJson()]),
    );
  }

  Future<void> clearWorkspace(int problemId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_area(problemId));
  }

  Future<LabChallengeStats> loadChallenge(int problemId) async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_desafio(problemId));
    return texto == null
        ? const LabChallengeStats()
        : LabChallengeStats.fromJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  Future<void> saveChallenge(int problemId, LabChallengeStats stats) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_desafio(problemId), jsonEncode(stats.toJson()));
  }

  Future<LabStepsBest?> loadStepsBest(int problemId) async {
    final prefs = await SharedPreferences.getInstance();
    final valores = prefs.getStringList(_passos(problemId));
    if (valores == null || valores.length != 2) return null;
    return LabStepsBest(int.parse(valores[0]), int.parse(valores[1]));
  }

  /// Guarda [resultado] se for melhor que o salvo; devolve o melhor.
  Future<LabStepsBest> saveStepsResult(
    int problemId,
    LabStepsBest resultado,
  ) async {
    final antes = await loadStepsBest(problemId);
    if (antes != null && !resultado.betterThan(antes)) return antes;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_passos(problemId), [
      '${resultado.checks}',
      '${resultado.hints}',
    ]);
    return resultado;
  }
}
