import 'dart:math' as math;

import 'lab_challenge.dart';
import 'lab_machine.dart';
import 'lab_program.dart';

/// Best start result: first firework position, burst count, and operations.
typedef BestStartResult = ({int position, int count, int operations});

/// Counts how many fireworks explode when lighting index [startIndex] of sorted
/// [positions], advancing left and right reaction fronts outward. Invokes
/// [onCompare] for each comparison and optionally [onWave] after each wave
/// that ignites new fireworks (`left`, `right`, and current `radius`).
int countExplosionsFrom(
  List<int> positions,
  int startIndex,
  void Function() onCompare, {
  void Function(int left, int right, int radius)? onWave,
}) {
  var left = startIndex;
  var right = startIndex;
  var leftAlive = true;
  var rightAlive = true;
  for (var radius = 1; leftAlive || rightAlive; radius++) {
    if (rightAlive) {
      final reach = positions[right] + radius;
      var next = right;
      while (next + 1 < positions.length && positions[next + 1] <= reach) {
        onCompare();
        next++;
      }
      onCompare();
      rightAlive = next != right;
      right = next;
    }
    if (leftAlive) {
      final reach = positions[left] - radius;
      var next = left;
      while (next - 1 >= 0 && positions[next - 1] >= reach) {
        onCompare();
        next--;
      }
      onCompare();
      leftAlive = next != left;
      left = next;
    }
    if (leftAlive || rightAlive) onWave?.call(left, right, radius);
  }
  return right - left + 1;
}

/// Tests every starting position with expanding fronts: roughly n² total ops.
BestStartResult findBestStart(List<int> positions) {
  final sorted = [...positions]..sort();
  var operations = 0;
  var best = (position: sorted.first, count: 0);
  for (var s = 0; s < sorted.length; s++) {
    final total = countExplosionsFrom(sorted, s, () => operations++);
    if (total > best.count) best = (position: sorted[s], count: total);
  }
  return (
    position: best.position,
    count: best.count,
    operations: operations,
  );
}

/// Brute force reference: simulates reaction waves using sets.
int bruteForceExplosionsFrom(List<int> positions, int startPos) {
  final exploded = {startPos};
  var wave = {startPos};
  for (var radius = 1; wave.isNotEmpty; radius++) {
    final r = radius;
    final nextWave = {
      for (final p in positions)
        if (!exploded.contains(p) && wave.any((q) => (p - q).abs() <= r)) p,
    };
    exploded.addAll(nextWave);
    wave = nextWave;
  }
  return exploded.length;
}

/// Maximum total explosions across all starting positions via brute force.
int bruteForceBestTotal(List<int> positions) =>
    positions.map((p) => bruteForceExplosionsFrom(positions, p)).reduce(math.max);

/// Generates [n] distinct positions between 0 and `2n` meters (dense fireworks
/// where the chain reaction can sweep across the row).
List<int> randomFireworks(int n, math.Random random) {
  final positions = <int>{};
  while (positions.length < n) {
    positions.add(random.nextInt(2 * n + 1));
  }
  return positions.toList();
}

/// Challenge for problem 18, Fogos de São João.
class FireworksChallenge extends LabChallenge {
  const FireworksChallenge();

  static const samplePositions = [1, 2, 4, 7, 11, 20];

  @override
  int get problemId => 18;

  @override
  String get goal =>
      'Monte um algoritmo que descubra quantos fogos estouram, no máximo, '
      'escolhendo bem o primeiro fogo aceso.';

  @override
  String get outputHint =>
      'As posições já estão em ordem. Deixe o maior total na variável '
      'melhor.';

  @override
  Object get example => samplePositions;

  static List<int> _asPositions(Object input) => input as List<int>;

  @override
  int sizeOf(Object input) => _asPositions(input).length;

  @override
  LabWorld world(Object input) => LabWorld(
    vectors: {'pos': _asPositions(input)},
    variables: {'raio': 1, 'melhor': 0},
    markSizes: {'pos': _asPositions(input).length},
  );

  @override
  Object expected(Object input) => findBestStart(_asPositions(input)).count;

  @override
  Object output(LabMachine machine) => machine.vars['melhor'] ?? 0;

  @override
  String describeInput(Object input) {
    final p = _asPositions(input);
    return 'posições: ${p.take(12).join(', ')}'
        '${p.length > 12 ? '… (${p.length} fogos)' : ''}';
  }

  @override
  String describeOutput(Object output) => '$output fogos';

  @override
  List<Object> edgeInputs() => <List<int>>[
    [5],
    [0, 100],
    [1, 2],
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
    [0, 3, 4, 10, 30, 31],
  ];

  @override
  Object scalingInput(int n, math.Random random) {
    // Tightly packed: the reaction sweeps the row, revealing per-start cost.
    final positions = <int>{};
    while (positions.length < n) {
      positions.add(random.nextInt(n + n ~/ 5 + 1));
    }
    return positions.toList()..sort();
  }

  /// Fireworks spaced by 1m: any start triggers the whole row.
  @override
  Object chartInput(int n) => [for (var i = 0; i < n; i++) i];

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
      LabBlockType.mark,
      LabBlockType.clearMarks,
      LabBlockType.pointer,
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
      LabValueType.dist,
      LabValueType.markedCount,
      LabValueType.isMarked,
    ],
    variables: [
      'i',
      'j',
      'raio',
      'esq',
      'dir',
      'novo',
      'vivaE',
      'vivaD',
      'melhor',
    ],
    mainVariable: 'melhor',
    elementName: 'fogo',
    pointerNames: ['marca', 'alvo'],
  );

  static LabStmt _set(String id, String v, LabExpr e) =>
      AssignStmt(id, LabAssign.set, v, e);
  static LabExpr _pos(LabExpr i) => ItemExpr('pos', i);
  static LabExpr _offset(String v, int k) =>
      BinExpr(k < 0 ? '−' : '+', VarExpr(v), NumExpr(k.abs()));
  static LabExpr _equals(String v, int k) =>
      CmpExpr('=', VarExpr(v), NumExpr(k));

  /// One side of the reaction: advances frontier [sideVar] while the next
  /// firework is within radius; if it did not advance, that side extinguishes.
  static List<LabStmt> _buildSide(
    String id,
    String sideVar,
    String aliveVar,
    int step,
  ) {
    final next = _offset('novo', step);
    final withinRange = step > 0
        ? LogicExpr(
            'e',
            CmpExpr('<', next, const VecLenExpr('pos')),
            CmpExpr(
              '≤',
              _pos(next),
              BinExpr('+', _pos(VarExpr(sideVar)), const VarExpr('raio')),
            ),
          )
        : LogicExpr(
            'e',
            CmpExpr('>', const VarExpr('novo'), const NumExpr(0)),
            CmpExpr(
              '≥',
              _pos(next),
              BinExpr('−', _pos(VarExpr(sideVar)), const VarExpr('raio')),
            ),
          );
    return [
      IfStmt('${id}a', _equals(aliveVar, 1), [
        _set('${id}b', 'novo', VarExpr(sideVar)),
        WhileStmt('${id}c', withinRange, [_set('${id}d', 'novo', next)]),
        IfStmt('${id}e', CmpExpr('=', const VarExpr('novo'), VarExpr(sideVar)), [
          _set('${id}f', aliveVar, const NumExpr(0)),
        ]),
        _set('${id}g', sideVar, const VarExpr('novo')),
        PointerStmt('${id}h', sideVar, 'pos', VarExpr(sideVar)),
      ]),
    ];
  }

  @override
  List<LabStmt> optimalProgram() => [
    ForIndexStmt('o1', 'i', 'pos', [
      _set('o2', 'esq', const VarExpr('i')),
      _set('o3', 'dir', const VarExpr('i')),
      _set('o4', 'raio', const NumExpr(1)),
      _set('o5', 'vivaE', const NumExpr(1)),
      _set('o6', 'vivaD', const NumExpr(1)),
      WhileStmt(
        'o7',
        CmpExpr(
          '>',
          BinExpr('+', const VarExpr('vivaE'), const VarExpr('vivaD')),
          const NumExpr(0),
        ),
        [
          ..._buildSide('d', 'dir', 'vivaD', 1),
          ..._buildSide('e', 'esq', 'vivaE', -1),
          AssignStmt('o8', LabAssign.add, 'raio', const NumExpr(1)),
        ],
      ),
      AssignStmt(
        'o9',
        LabAssign.max,
        'melhor',
        BinExpr(
          '+',
          BinExpr('−', const VarExpr('dir'), const VarExpr('esq')),
          const NumExpr(1),
        ),
      ),
    ]),
  ];

  @override
  int get optimalExponent => 2;

  @override
  String get bigONote =>
      'O(n²) quer dizer que, com o dobro de fogos, o trabalho fica umas 4 '
      'vezes maior: para cada um dos n começos, a reação pode passar pela '
      'fila toda.';

  @override
  String get slowerHint =>
      'Seu algoritmo refaz contas demais a cada instante da reação. Guarde '
      'até onde ela já chegou de cada lado (esquerda e direita) e olhe só os '
      'próximos fogos depois dessas fronteiras.';
}
