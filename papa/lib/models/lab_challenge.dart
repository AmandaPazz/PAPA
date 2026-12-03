import 'dart:math' as math;

import 'lab_machine.dart';
import 'lab_program.dart';

/// Command blocks that can appear in the palette.
enum LabBlockType {
  forEach('Para cada elemento em...'),
  forIndex('Para cada posição em...'),
  forRange('Para i de ... até ...'),
  whileLoop('Repetir enquanto...'),
  ifElse('Se... senão...'),
  assignSet('guardar em variável'),
  assignAdd('somar em variável'),
  assignMax('guardar maior'),
  assignMin('guardar menor'),
  vecAdd('somar em vetor[i]'),
  mark('marcar'),
  clearMarks('desmarcar tudo'),
  appendWord('adicionar palavra na linha atual'),
  newLine('começar nova linha'),
  pointer('mover seta');

  const LabBlockType(this.label);
  final String label;

  /// Whether this is a control-flow block (has a body) rather than an action.
  bool get isControl => index <= ifElse.index;
}

/// Value blocks that can appear in the palette.
enum LabValueType {
  number('número'),
  variable('variável'),
  item('vetor[i]'),
  vecLen('tamanho de vetor'),
  textLen('tamanho(palavra)'),
  plus('a + b'),
  minus('a − b'),
  compare('comparação'),
  logic('e / ou'),
  dist('distância(a, b)'),
  markedCount('marcados em'),
  isMarked('está marcado?'),
  linesCount('linhas');

  const LabValueType(this.label);
  final String label;
}

/// Default index-loop counter names in nesting order (`i`, then `j`...).
/// Reserved: never used as the main variable or a pointer name.
const labLoopNames = ['i', 'j', 'k', 'l', 'm'];

/// Available palette items and default names for newly created blocks in a
/// challenge (applied by common code, see `LabProgramController.create`).
class LabPalette {
  /// Command blocks offered in "+ bloco".
  final List<LabBlockType> blocks;

  /// Value blocks offered in expression slots.
  final List<LabValueType> values;

  /// Predefined variable names (students can also create their own).
  final List<String> variables;

  /// Main working variable (a world variable, e.g. `letras`): default target
  /// for "store", "add", and "store max/min" blocks.
  final String mainVariable;

  /// Element variable name in "For each element" (e.g. `palavra`).
  final String elementName;

  /// Preferred names for "move pointer"; the first name not colliding with a
  /// variable or loop counter becomes the default.
  final List<String> pointerNames;

  const LabPalette({
    required this.blocks,
    required this.values,
    required this.variables,
    required this.mainVariable,
    required this.elementName,
    this.pointerNames = const ['marca', 'alvo'],
  });
}

/// Operation count measured for an input of size [n].
class LabComplexityPoint {
  final int n;
  final int operations;

  const LabComplexityPoint(this.n, this.operations);
}

/// Prepared challenge: the student assembles a block algorithm that runs on
/// the problem's data structures and is judged against hidden test cases.
///
/// Template for new challenges: subclasses only declare these members and
/// register themselves in `labChallenges`. Everything else is shared: judging
/// ([judgeProgram]), complexity measurement and chart axes ([measureComplexity],
/// `LabChartAxes`), curve clipping and references (`LabComplexityChart`),
/// default block names (`LabProgramController`), screen UI, and persistence
/// (`LabStorage`). The standard challenge test suite verifies these invariants
/// for every registered challenge.
abstract class LabChallenge {
  const LabChallenge();

  /// Problem ID in the database (matches the trail).
  int get problemId;

  /// Short goal summary ("Descubra...").
  String get goal;

  /// Where the program should leave its answer.
  String get outputHint;

  /// Sample input from the problem statement.
  Object get example;

  /// Input size `n`.
  int sizeOf(Object input);

  /// Initial data structures built for [input].
  LabWorld world(Object input);

  /// Expected answer for [input] (computed by reference solutions).
  Object expected(Object input);

  /// Output extracted from the machine's data structures after execution.
  Object output(LabMachine machine);

  /// Short text representation of [input] for the smallest failing test case.
  String describeInput(Object input);

  /// Short text representation of [output]; two answers match iff their
  /// descriptions are equal.
  String describeOutput(Object output);

  /// Small and edge hidden test cases (large ones come from [scalingInput]).
  List<Object> edgeInputs();

  /// Valid random input of size [n], near worst case (used only to verify
  /// correctness; excluded from complexity charts).
  Object scalingInput(int n, math.Random random);

  /// Fixed input of size [n] for complexity charts (also judged): always the
  /// same structure so every step has uniform cost, making O(n) linear and
  /// O(n²) a clean parabola.
  Object chartInput(int n);

  /// Input sizes used to measure time complexity.
  List<int> get scalingSizes => const [10, 20, 30, 40, 50, 60, 70, 80, 90, 100];

  /// Blocks, values, and default names for the challenge (see [LabPalette]).
  LabPalette get palette;

  /// Optimal block algorithm: defines chart axes and is shown in "Ver solução
  /// ótima" (read-only and runnable). Must pass the judge.
  List<LabStmt> optimalProgram();

  /// Exponent of the optimal solution: 1 for O(n), 2 for O(n²), etc.
  int get optimalExponent;

  /// Short sentence explaining big-O notation for this problem.
  String get bigONote;

  /// Hint explaining where extra cost comes from when above optimal complexity.
  String get slowerHint;

  /// Maximum operations allowed per test case.
  int get budget => 3000000;
}

/// Formats an integer with dot thousands separators, e.g. `3.000.000`.
String formatThousands(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');

/// Big-O notation for exponent [e].
String bigO(int e) => switch (e) {
  <= 0 => 'O(1)',
  1 => 'O(n)',
  2 => 'O(n²)',
  3 => 'O(n³)',
  4 => 'O(n⁴)',
  _ => 'O(n^$e)',
};

/// Slope of log(operations) vs. log(n) via least squares regression.
double logLogSlope(List<LabComplexityPoint> points) {
  final xs = [for (final p in points) math.log(p.n)];
  final ys = [for (final p in points) math.log(math.max(p.operations, 1))];
  final meanX = xs.reduce((a, b) => a + b) / xs.length;
  final meanY = ys.reduce((a, b) => a + b) / ys.length;
  var numerator = 0.0;
  var denominator = 0.0;
  for (var i = 0; i < xs.length; i++) {
    numerator += (xs[i] - meanX) * (ys[i] - meanY);
    denominator += (xs[i] - meanX) * (xs[i] - meanX);
  }
  return denominator == 0 ? 0 : numerator / denominator;
}

/// Estimated complexity exponent: rounded log-log slope (below 0.5 is O(1)).
int estimateExponent(List<LabComplexityPoint> points) {
  final slope = logLogSlope(points);
  return slope < 0.5 ? 0 : slope.round();
}

/// Judge verdict outcome.
enum LabVerdictKind {
  accepted('Aceito'),
  wrongAnswer('Resposta errada'),
  timeLimit('Tempo limite excedido'),
  runtimeError('Erro de execução');

  const LabVerdictKind(this.label);
  final String label;
}

/// Judge verdict with details of the first (smallest) failing case or, when
/// accepted, the measured complexity points.
class LabVerdict {
  final LabVerdictKind kind;
  final int? n;
  final String? input;
  final String? expected;
  final String? obtained;
  final String? message;
  final String? blockId;
  final List<LabComplexityPoint> points;
  final List<LabComplexityPoint> optimalPoints;
  final int? exponent;
  final int optimalExponent;

  const LabVerdict(
    this.kind, {
    this.n,
    this.input,
    this.expected,
    this.obtained,
    this.message,
    this.blockId,
    this.points = const [],
    this.optimalPoints = const [],
    this.exponent,
    this.optimalExponent = 1,
  });

  bool get accepted => kind == LabVerdictKind.accepted;

  /// Accepted with the same (or better) complexity as the optimal solution.
  bool get optimal => accepted && exponent! <= optimalExponent;
}

/// Deterministic scaling inputs for [challenge] (fixed seed), mapped to `n`.
Map<Object, int> scaleInputs(LabChallenge challenge) {
  final random = math.Random(42);
  final inputs = Map<Object, int>.identity();
  for (final n in challenge.scalingSizes) {
    inputs[challenge.scalingInput(n, random)] = n;
  }
  return inputs;
}

/// Fixed chart inputs for [challenge] ([LabChallenge.chartInput]), mapped to `n`.
Map<Object, int> chartInputs(LabChallenge challenge) =>
    Map.identity()
      ..addAll({for (final n in challenge.scalingSizes) challenge.chartInput(n): n});

/// Measures operation counts of [program] on [challenge]'s chart inputs;
/// returns null if any run fails to finish cleanly. Used identically for
/// student submissions and the optimal reference.
List<LabComplexityPoint>? measureComplexity(
  LabChallenge challenge,
  List<LabStmt> program,
) {
  final points = <LabComplexityPoint>[];
  for (final MapEntry(key: input, value: n)
      in chartInputs(challenge).entries) {
    final machine = LabMachine(challenge.world(input), program);
    if (!machine.run(challenge.budget) || machine.error != null) return null;
    points.add(LabComplexityPoint(n, machine.ops));
  }
  return points;
}

/// Judges [program] like an online judge: example, edge cases, random large
/// cases, and chart inputs sorted smallest-to-largest; the first failure stops
/// judging. Complexity points and O(...) come from chart inputs.
LabVerdict judgeProgram(LabChallenge challenge, List<LabStmt> program) {
  final chart = chartInputs(challenge);
  final cases = [
    challenge.example,
    ...challenge.edgeInputs(),
    ...scaleInputs(challenge).keys,
    ...chart.keys,
  ]..sort((a, b) => challenge.sizeOf(a).compareTo(challenge.sizeOf(b)));
  final points = <LabComplexityPoint>[];

  for (final input in cases) {
    final n = challenge.sizeOf(input);
    final machine = LabMachine(challenge.world(input), program);
    final finished = machine.run(challenge.budget);
    final error = machine.error;
    if (error != null) {
      return LabVerdict(
        LabVerdictKind.runtimeError,
        n: n,
        input: challenge.describeInput(input),
        message: error.message,
        blockId: error.blockId,
        optimalExponent: challenge.optimalExponent,
      );
    }
    if (!finished) {
      return LabVerdict(
        LabVerdictKind.timeLimit,
        n: n,
        input: challenge.describeInput(input),
        message:
            'Passou de ${formatThousands(challenge.budget)} operações com n = $n. '
            'Pode ser um laço que não termina ou trabalho repetido demais.',
        blockId: machine.currentBlock,
        optimalExponent: challenge.optimalExponent,
      );
    }
    final expectedText = challenge.describeOutput(challenge.expected(input));
    final obtainedText = challenge.describeOutput(challenge.output(machine));
    if (expectedText != obtainedText) {
      return LabVerdict(
        LabVerdictKind.wrongAnswer,
        n: n,
        input: challenge.describeInput(input),
        expected: expectedText,
        obtained: obtainedText,
        optimalExponent: challenge.optimalExponent,
      );
    }
    final chartN = chart[input];
    if (chartN != null) points.add(LabComplexityPoint(chartN, machine.ops));
  }
  points.sort((a, b) => a.n.compareTo(b.n));
  return LabVerdict(
    LabVerdictKind.accepted,
    points: points,
    optimalPoints:
        measureComplexity(challenge, challenge.optimalProgram()) ?? const [],
    exponent: estimateExponent(points),
    optimalExponent: challenge.optimalExponent,
  );
}

/// Short beginner-friendly explanation of what `bigO(e)` means.
String explainBigO(int e) => switch (e) {
  <= 0 => '${bigO(e)}: o trabalho quase não muda quando a entrada cresce.',
  1 => '${bigO(e)}: com o dobro de dados, mais ou menos o dobro de operações.',
  2 => '${bigO(e)}: com o dobro de dados, umas 4 vezes mais operações.',
  3 => '${bigO(e)}: com o dobro de dados, umas 8 vezes mais operações.',
  _ => '${bigO(e)}: o trabalho cresce muito rápido quando a entrada aumenta.',
};
