import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../models/lab_block.dart';
import '../models/lab_challenge.dart';
import '../models/lab_program.dart';

/// Persisted status of a guided Logic Lab challenge.
class LabChallengeStats {
  /// Whether at least one program was accepted.
  final bool solved;

  /// Number of times the program was evaluated.
  final int attempts;
  final int hints;
  final bool solutionViewed;

  /// Best verdict achieved so far (accepted overrides all others).
  final LabVerdictKind? bestVerdict;

  /// Lowest complexity exponent achieved in an accepted program.
  final int? exponent;

  const LabChallengeStats({
    this.solved = false,
    this.attempts = 0,
    this.hints = 0,
    this.solutionViewed = false,
    this.bestVerdict,
    this.exponent,
  });

  /// Whether the student has interacted with this challenge.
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

  /// Records a new evaluation with [verdict], keeping the best outcome.
  LabChallengeStats withVerdict(LabVerdict verdict) => LabChallengeStats(
    solved: solved || verdict.accepted,
    attempts: attempts + 1,
    hints: hints,
    solutionViewed: solutionViewed,
    // Once accepted, keep accepted status; otherwise keep latest verdict
    bestVerdict: solved || verdict.accepted
        ? LabVerdictKind.accepted
        : verdict.kind,
    exponent: verdict.accepted
        ? (exponent == null
              ? verdict.exponent
              : math.min(exponent!, verdict.exponent!))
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

  factory LabChallengeStats.fromJson(Map<String, dynamic> json) =>
      LabChallengeStats(
        solved: json['solved'] as bool? ?? false,
        attempts: json['attempts'] as int? ?? 0,
        hints: json['hints'] as int? ?? 0,
        solutionViewed: json['solutionViewed'] as bool? ?? false,
        bestVerdict: switch (json['bestVerdict']) {
          final String name => LabVerdictKind.values.byName(name),
          _ => null,
        },
        exponent: json['exponent'] as int?,
      );
}

/// Best result achieved in the "Order the Steps" activity for a problem.
class LabStepsBest {
  final int checks;
  final int hints;

  const LabStepsBest(this.checks, this.hints);

  /// Fewer hints is better; ties are broken by fewer checks.
  bool betterThan(LabStepsBest other) =>
      hints < other.hints || (hints == other.hints && checks < other.checks);
}

/// Local device storage (`SharedPreferences`) for Logic Lab progress per problem.
class LabStorage {
  const LabStorage();

  // Storage keys kept unchanged for backward compatibility with existing installs
  static String _workspaceKey(int id) => 'lab_area_$id';
  static String _challengeKey(int id) => 'lab_desafio_$id';
  static String _stepsKey(int id) => 'lab_passos_$id';
  static String _programKey(int id) => 'lab_programa_$id';
  static String _variablesKey(int id) => 'lab_variaveis_$id';

  /// Loads the student's last program for [problemId]; returns null if absent or
  /// stored in an obsolete format (allowing a clean restart).
  Future<List<LabStmt>?> loadProgram(int problemId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_programKey(problemId));
    if (raw == null) return null;
    try {
      return LabStmt.listFromJson(jsonDecode(raw));
    } on Object {
      return null;
    }
  }

  /// Saves the [program] and student-created [variables].
  Future<void> saveProgram(
    int problemId,
    List<LabStmt> program, [
    List<String> variables = const [],
  ]) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _programKey(problemId),
      jsonEncode(LabStmt.listToJson(program)),
    );
    await prefs.setStringList(_variablesKey(problemId), variables);
  }

  /// Loads student-created variables for [problemId].
  Future<List<String>> loadVariables(int problemId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_variablesKey(problemId)) ?? const [];
  }

  /// Loads saved workspace blocks for [problemId]; returns null if never saved.
  Future<List<LabBlock>?> loadWorkspace(int problemId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_workspaceKey(problemId));
    if (raw == null) return null;
    return [
      for (final b in jsonDecode(raw) as List)
        LabBlock.fromJson(b as Map<String, dynamic>),
    ];
  }

  Future<void> saveWorkspace(int problemId, List<LabBlock> blocks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _workspaceKey(problemId),
      jsonEncode([for (final b in blocks) b.toJson()]),
    );
  }

  Future<void> clearWorkspace(int problemId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_workspaceKey(problemId));
  }

  Future<LabChallengeStats> loadChallenge(int problemId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_challengeKey(problemId));
    return raw == null
        ? const LabChallengeStats()
        : LabChallengeStats.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveChallenge(int problemId, LabChallengeStats stats) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_challengeKey(problemId), jsonEncode(stats.toJson()));
  }

  Future<LabStepsBest?> loadStepsBest(int problemId) async {
    final prefs = await SharedPreferences.getInstance();
    final values = prefs.getStringList(_stepsKey(problemId));
    if (values == null || values.length != 2) return null;
    return LabStepsBest(int.parse(values[0]), int.parse(values[1]));
  }

  /// Saves [result] if it improves on the previous best; returns the best.
  Future<LabStepsBest> saveStepsResult(
    int problemId,
    LabStepsBest result,
  ) async {
    final previous = await loadStepsBest(problemId);
    if (previous != null && !result.betterThan(previous)) return previous;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_stepsKey(problemId), [
      '${result.checks}',
      '${result.hints}',
    ]);
    return result;
  }
}
