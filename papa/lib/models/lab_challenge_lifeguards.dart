import 'dart:math' as math;

import 'lab_challenge.dart';
import 'lab_machine.dart';
import 'lab_program.dart';

/// Lifeguard shift covering hours `[start, end - 1]`.
typedef LifeguardShift = ({int start, int end});

/// Maximum covered time after dismissing exactly one lifeguard, plus ops count.
///
/// Counts how many lifeguards cover each hour; total coverage is hours with
/// count > 0. Dismissing someone loses only hours covered exclusively by them
/// (count == 1), so we dismiss the lifeguard with the fewest unique hours.
({int hours, int operations}) bestCoveredDismissingOne(
  List<LifeguardShift> shifts,
) {
  final maxEnd = shifts.fold(0, (m, s) => math.max(m, s.end));
  final counts = List.filled(maxEnd + 1, 0);
  var operations = 0;
  for (final s in shifts) {
    for (var h = s.start; h < s.end; h++) {
      counts[h]++;
      operations++;
    }
  }
  final total = counts.where((c) => c > 0).length;
  var minLoss = maxEnd;
  for (final s in shifts) {
    var loss = 0;
    for (var h = s.start; h < s.end; h++) {
      if (counts[h] == 1) loss++;
      operations++;
    }
    minLoss = math.min(minLoss, loss);
  }
  return (hours: total - minLoss, operations: operations);
}

/// Brute force reference: dismisses each lifeguard, marks timeline hours of
/// the remaining ones, and takes the maximum.
int bruteForceBestSkippingOne(List<LifeguardShift> shifts) {
  var best = 0;
  for (var skipped = 0; skipped < shifts.length; skipped++) {
    final marked = <int>{};
    for (final (i, s) in shifts.indexed) {
      if (i == skipped) continue;
      for (var h = s.start; h < s.end; h++) {
        marked.add(h);
      }
    }
    best = math.max(best, marked.length);
  }
  return best;
}

/// Generates [n] random shifts within a 24-hour day (0h to 24h).
List<LifeguardShift> randomShifts(int n, math.Random random) {
  final shifts = <LifeguardShift>[];
  for (var i = 0; i < n; i++) {
    final start = random.nextInt(24);
    shifts.add((start: start, end: start + 1 + random.nextInt(24 - start)));
  }
  return shifts;
}

/// Challenge for problem 17, Salva-Vidas.
class LifeguardsChallenge extends LabChallenge {
  const LifeguardsChallenge();

  static const List<LifeguardShift> sampleShifts = [
    (start: 8, end: 12),
    (start: 10, end: 14),
    (start: 13, end: 17),
    (start: 15, end: 16),
  ];

  @override
  int get problemId => 17;

  @override
  String get goal =>
      'Monte um algoritmo que descubra o maior tempo de piscina protegida '
      'dispensando exatamente um salva-vidas.';

  @override
  String get outputHint =>
      'Deixe a resposta (em horas) na variável melhor. O turno i vai de '
      'inicio[i] até fim[i] − 1.';

  @override
  Object get example => sampleShifts;

  static List<LifeguardShift> _asShifts(Object input) =>
      input as List<LifeguardShift>;

  @override
  int sizeOf(Object input) => _asShifts(input).length;

  @override
  LabWorld world(Object input) => LabWorld(
    vectors: {
      'inicio': [for (final s in _asShifts(input)) s.start],
      'fim': [for (final s in _asShifts(input)) s.end],
      'contagem': List<Object>.filled(24, 0),
    },
    variables: {'total': 0, 'perda': 0, 'menor': 0, 'melhor': 0},
    markSizes: {'horas': 24},
  );

  @override
  Object expected(Object input) =>
      bestCoveredDismissingOne(_asShifts(input)).hours;

  @override
  Object output(LabMachine machine) => machine.vars['melhor'] ?? 0;

  @override
  String describeInput(Object input) {
    final t = _asShifts(input);
    final preview = t.take(8).map((x) => '${x.start}h–${x.end}h').join(', ');
    return 'turnos: $preview${t.length > 8 ? '… (${t.length} turnos)' : ''}';
  }

  @override
  String describeOutput(Object output) => '$output horas';

  @override
  List<Object> edgeInputs() => <List<LifeguardShift>>[
    [(start: 9, end: 10)],
    [(start: 0, end: 24), (start: 0, end: 24)],
    [(start: 0, end: 5), (start: 10, end: 12)],
    [(start: 2, end: 20), (start: 5, end: 6), (start: 18, end: 23)],
  ];

  @override
  Object scalingInput(int n, math.Random random) => randomShifts(n, random);

  /// 4-hour shifts alternating 8h–12h and 10h–14h: every shift has equal cost,
  /// so operations grow linearly with `n`.
  @override
  Object chartInput(int n) => <LifeguardShift>[
    for (var i = 0; i < n; i++)
      i.isEven ? (start: 8, end: 12) : (start: 10, end: 14),
  ];

  @override
  LabPalette get palette => const LabPalette(
    blocks: [
      LabBlockType.forIndex,
      LabBlockType.forEach,
      LabBlockType.forRange,
      LabBlockType.whileLoop,
      LabBlockType.ifElse,
      LabBlockType.assignSet,
      LabBlockType.assignAdd,
      LabBlockType.assignMax,
      LabBlockType.assignMin,
      LabBlockType.vecAdd,
      LabBlockType.mark,
      LabBlockType.clearMarks,
    ],
    values: [
      LabValueType.number,
      LabValueType.variable,
      LabValueType.item,
      LabValueType.vecLen,
      LabValueType.plus,
      LabValueType.minus,
      LabValueType.compare,
      LabValueType.logic,
      LabValueType.markedCount,
      LabValueType.isMarked,
    ],
    variables: ['i', 'j', 'k', 'total', 'perda', 'menor', 'melhor'],
    mainVariable: 'total',
    elementName: 'hora',
  );

  static LabExpr _startHour(String k) => ItemExpr('inicio', VarExpr(k));
  static LabExpr _lastHour(String k) =>
      BinExpr('−', ItemExpr('fim', VarExpr(k)), const NumExpr(1));
  static LabExpr _hourCount(String h) => ItemExpr('contagem', VarExpr(h));

  @override
  List<LabStmt> optimalProgram() => [
    ForIndexStmt('o1', 'i', 'inicio', [
      ForRangeStmt('o2', 'j', _startHour('i'), _lastHour('i'), [
        VecAddStmt('o3', 'contagem', const VarExpr('j'), const NumExpr(1)),
      ]),
    ]),
    ForIndexStmt('o4', 'i', 'contagem', [
      IfStmt('o5', CmpExpr('>', _hourCount('i'), const NumExpr(0)), [
        AssignStmt('o6', LabAssign.add, 'total', const NumExpr(1)),
      ]),
    ]),
    AssignStmt('o7', LabAssign.set, 'menor', const NumExpr(24)),
    ForIndexStmt('o8', 'i', 'inicio', [
      AssignStmt('o9', LabAssign.set, 'perda', const NumExpr(0)),
      ForRangeStmt('o10', 'j', _startHour('i'), _lastHour('i'), [
        IfStmt('o11', CmpExpr('=', _hourCount('j'), const NumExpr(1)), [
          AssignStmt('o12', LabAssign.add, 'perda', const NumExpr(1)),
        ]),
      ]),
      AssignStmt('o13', LabAssign.min, 'menor', const VarExpr('perda')),
    ]),
    AssignStmt(
      'o14',
      LabAssign.set,
      'melhor',
      BinExpr('−', const VarExpr('total'), const VarExpr('menor')),
    ),
  ];

  /// Brute-force approach from the problem logic: for each dismissed lifeguard,
  /// mark all other shifts' hours and count. Works, but is O(n²).
  static List<LabStmt> buildSkipEachProgram() => [
    ForIndexStmt('d1', 'i', 'inicio', [
      ClearMarksStmt('d2', 'horas'),
      ForIndexStmt('d3', 'j', 'inicio', [
        IfStmt('d4', CmpExpr('≠', const VarExpr('j'), const VarExpr('i')), [
          ForRangeStmt('d5', 'k', _startHour('j'), _lastHour('j'), [
            MarkStmt('d6', 'horas', const VarExpr('k')),
          ]),
        ]),
      ]),
      AssignStmt('d7', LabAssign.max, 'melhor', const MarkedCountExpr('horas')),
    ]),
  ];

  @override
  int get optimalExponent => 1;

  @override
  String get bigONote =>
      'O(n) quer dizer que o trabalho cresce como o número de salva-vidas: '
      'cada turno é olhado poucas vezes, porque o dia só tem 24 horas.';

  @override
  String get slowerHint =>
      'Para cada salva-vidas dispensado, seu algoritmo marca de novo os '
      'turnos de todos os outros (n × n turnos). Conte uma vez só quantos '
      'cobrem cada hora; dispensar alguém só perde as horas que só ele cobre.';
}
