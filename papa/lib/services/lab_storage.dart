import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../models/lab_block.dart';
import '../models/lab_challenge.dart';
import '../models/lab_program.dart';

/// Situação de um desafio preparado do Laboratório.
class LabChallengeStats {
  /// Já teve um programa aceito.
  final bool solved;

  /// Quantas vezes o programa foi analisado.
  final int attempts;
  final int hints;
  final bool solutionViewed;

  /// Melhor veredito até agora (aceito vence os outros).
  final LabVerdictKind? bestVerdict;

  /// Menor expoente de complexidade alcançado num programa aceito.
  final int? exponent;

  const LabChallengeStats({
    this.solved = false,
    this.attempts = 0,
    this.hints = 0,
    this.solutionViewed = false,
    this.bestVerdict,
    this.exponent,
  });

  /// Algo já foi feito no desafio.
  bool get started => solved || attempts > 0 || hints > 0 || solutionViewed;

  LabChallengeStats copyWith({
    bool? solved,
    int? attempts,
    int? hints,
    bool? solutionViewed,
    LabVerdictKind? bestVerdict,
    int? exponent,
  }) => LabChallengeStats(
    solved: solved ?? this.solved,
    attempts: attempts ?? this.attempts,
    hints: hints ?? this.hints,
    solutionViewed: solutionViewed ?? this.solutionViewed,
    bestVerdict: bestVerdict ?? this.bestVerdict,
    exponent: exponent ?? this.exponent,
  );

  /// Soma uma análise com o veredito [v]: guarda o melhor resultado.
  LabChallengeStats withVerdict(LabVerdict v) => LabChallengeStats(
    solved: solved || v.accepted,
    attempts: attempts + 1,
    hints: hints,
    solutionViewed: solutionViewed,
    // Uma vez aceito, fica aceito; senão vale o último veredito
    bestVerdict: solved || v.accepted ? LabVerdictKind.accepted : v.kind,
    exponent: v.accepted
        ? (exponent == null ? v.exponent : math.min(exponent!, v.exponent!))
        : exponent,
  );

  Map<String, dynamic> toJson() => {
    'solved': solved,
    'attempts': attempts,
    'hints': hints,
    'solutionViewed': solutionViewed,
    'bestVerdict': bestVerdict?.name,
    'exponent': exponent,
  };

  factory LabChallengeStats.fromJson(Map<String, dynamic> j) =>
      LabChallengeStats(
        solved: j['solved'] as bool? ?? false,
        attempts: j['attempts'] as int? ?? 0,
        hints: j['hints'] as int? ?? 0,
        solutionViewed: j['solutionViewed'] as bool? ?? false,
        bestVerdict: switch (j['bestVerdict']) {
          final String nome => LabVerdictKind.values.byName(nome),
          _ => null,
        },
        exponent: j['exponent'] as int?,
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
  static String _programa(int id) => 'lab_programa_$id';
  static String _variaveis(int id) => 'lab_variaveis_$id';

  /// Último programa do aluno no desafio [problemId]; nulo se não há ou se
  /// foi salvo num formato que não se lê mais (o aluno recomeça vazio).
  Future<List<LabStmt>?> loadProgram(int problemId) async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_programa(problemId));
    if (texto == null) return null;
    try {
      return LabStmt.listFromJson(jsonDecode(texto));
    } on Object {
      return null;
    }
  }

  /// Salva o programa e as [variables] criadas pelo aluno.
  Future<void> saveProgram(
    int problemId,
    List<LabStmt> programa, [
    List<String> variables = const [],
  ]) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _programa(problemId),
      jsonEncode(LabStmt.listToJson(programa)),
    );
    await prefs.setStringList(_variaveis(problemId), variables);
  }

  /// Variáveis criadas pelo aluno no desafio [problemId].
  Future<List<String>> loadVariables(int problemId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_variaveis(problemId)) ?? const [];
  }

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
