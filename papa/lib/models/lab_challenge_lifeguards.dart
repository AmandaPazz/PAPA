import 'dart:math' as math;

import 'lab_challenge.dart';
import 'lab_machine.dart';
import 'lab_program.dart';

/// Turno de um salva-vidas: protege as horas de [inicio] até [fim] - 1.
typedef Turno = ({int inicio, int fim});

/// Maior tempo protegido dispensando exatamente um salva-vidas, e operações.
///
/// Conta quantos salva-vidas cobrem cada hora; o total protegido são as horas
/// com contagem > 0. Dispensar alguém perde só as horas que só ele cobre
/// (contagem 1), então dispensa quem tem menos horas "só dele".
({int horas, int operations}) melhorDispensando(List<Turno> turnos) {
  final fim = turnos.fold(0, (m, t) => math.max(m, t.fim));
  final contagem = List.filled(fim + 1, 0);
  var operacoes = 0;
  for (final t in turnos) {
    for (var h = t.inicio; h < t.fim; h++) {
      contagem[h]++;
      operacoes++;
    }
  }
  final total = contagem.where((c) => c > 0).length;
  var menorPerda = fim;
  for (final t in turnos) {
    var perda = 0;
    for (var h = t.inicio; h < t.fim; h++) {
      if (contagem[h] == 1) perda++;
      operacoes++;
    }
    menorPerda = math.min(menorPerda, perda);
  }
  return (horas: total - menorPerda, operations: operacoes);
}

/// Força bruta (como na lógica do problema): dispensa cada um, marca a linha
/// do tempo com os outros e conta.
int melhorDispensandoForcaBruta(List<Turno> turnos) {
  var melhor = 0;
  for (var fora = 0; fora < turnos.length; fora++) {
    final marcadas = <int>{};
    for (final (i, t) in turnos.indexed) {
      if (i == fora) continue;
      for (var h = t.inicio; h < t.fim; h++) {
        marcadas.add(h);
      }
    }
    melhor = math.max(melhor, marcadas.length);
  }
  return melhor;
}

/// [n] turnos aleatórios dentro de um dia (0h a 24h).
List<Turno> turnosAleatorios(int n, math.Random r) {
  final turnos = <Turno>[];
  for (var i = 0; i < n; i++) {
    final inicio = r.nextInt(24);
    turnos.add((inicio: inicio, fim: inicio + 1 + r.nextInt(24 - inicio)));
  }
  return turnos;
}

/// Desafio do problema 17, Salva-Vidas.
class LifeguardsChallenge extends LabChallenge {
  const LifeguardsChallenge();

  static const List<Turno> turnos = [
    (inicio: 8, fim: 12),
    (inicio: 10, fim: 14),
    (inicio: 13, fim: 17),
    (inicio: 15, fim: 16),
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
  Object get example => turnos;

  static List<Turno> _e(Object input) => input as List<Turno>;

  @override
  int sizeOf(Object input) => _e(input).length;

  @override
  LabWorld world(Object input) => LabWorld(
    vectors: {
      'inicio': [for (final t in _e(input)) t.inicio],
      'fim': [for (final t in _e(input)) t.fim],
      'contagem': List<Object>.filled(24, 0),
    },
    variables: {'total': 0, 'perda': 0, 'menor': 0, 'melhor': 0},
    markSizes: {'horas': 24},
  );

  @override
  Object expected(Object input) => melhorDispensando(_e(input)).horas;

  @override
  Object output(LabMachine machine) => machine.vars['melhor'] ?? 0;

  @override
  String describeInput(Object input) {
    final t = _e(input);
    final mostrar = t.take(8).map((x) => '${x.inicio}h–${x.fim}h').join(', ');
    return 'turnos: $mostrar${t.length > 8 ? '… (${t.length} turnos)' : ''}';
  }

  @override
  String describeOutput(Object output) => '$output horas';

  @override
  List<Object> edgeInputs() => <List<Turno>>[
    [(inicio: 9, fim: 10)],
    [(inicio: 0, fim: 24), (inicio: 0, fim: 24)],
    [(inicio: 0, fim: 5), (inicio: 10, fim: 12)],
    [(inicio: 2, fim: 20), (inicio: 5, fim: 6), (inicio: 18, fim: 23)],
  ];

  @override
  Object scalingInput(int n, math.Random random) => turnosAleatorios(n, random);

  /// Turnos de 4 horas alternando 8h–12h e 10h–14h: todo turno custa o
  /// mesmo, então as contas crescem sempre no mesmo passo.
  @override
  Object chartInput(int n) => <Turno>[
    for (var i = 0; i < n; i++)
      i.isEven ? (inicio: 8, fim: 12) : (inicio: 10, fim: 14),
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

  static LabExpr _inicio(String k) => ItemExpr('inicio', VarExpr(k));
  static LabExpr _ultimaHora(String k) =>
      BinExpr('−', ItemExpr('fim', VarExpr(k)), const NumExpr(1));
  static LabExpr _contagem(String h) => ItemExpr('contagem', VarExpr(h));

  @override
  List<LabStmt> optimalProgram() => [
    ForIndexStmt('o1', 'i', 'inicio', [
      ForRangeStmt('o2', 'j', _inicio('i'), _ultimaHora('i'), [
        VecAddStmt('o3', 'contagem', const VarExpr('j'), const NumExpr(1)),
      ]),
    ]),
    ForIndexStmt('o4', 'i', 'contagem', [
      IfStmt('o5', CmpExpr('>', _contagem('i'), const NumExpr(0)), [
        AssignStmt('o6', LabAssign.add, 'total', const NumExpr(1)),
      ]),
    ]),
    AssignStmt('o7', LabAssign.set, 'menor', const NumExpr(24)),
    ForIndexStmt('o8', 'i', 'inicio', [
      AssignStmt('o9', LabAssign.set, 'perda', const NumExpr(0)),
      ForRangeStmt('o10', 'j', _inicio('i'), _ultimaHora('i'), [
        IfStmt('o11', CmpExpr('=', _contagem('j'), const NumExpr(1)), [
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

  /// O jeito da lógica do problema: para cada dispensado, marca as horas
  /// dos outros e conta. Funciona, mas é O(n²).
  static List<LabStmt> programaDispensandoCadaUm() => [
    ForIndexStmt('d1', 'i', 'inicio', [
      ClearMarksStmt('d2', 'horas'),
      ForIndexStmt('d3', 'j', 'inicio', [
        IfStmt('d4', CmpExpr('≠', const VarExpr('j'), const VarExpr('i')), [
          ForRangeStmt('d5', 'k', _inicio('j'), _ultimaHora('j'), [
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
