import 'dart:math' as math;

import 'lab_challenge.dart';
import 'lab_machine.dart';
import 'lab_program.dart';

/// Melhor começo: posição do primeiro fogo, quantos estouram e operações.
typedef MelhorComeco = ({int position, int count, int operations});

/// Quantos estouram acendendo o fogo de índice [s] de [pos] (em ordem), com
/// as fronteiras da esquerda e da direita andando para fora. Soma em
/// [contar] cada comparação feita e chama [onda] depois de cada onda que
/// acendeu fogos novos (fronteiras e o alcance que a causou).
int estouramDesde(
  List<int> pos,
  int s,
  void Function() contar, {
  void Function(int esq, int dir, int raio)? onda,
}) {
  var esq = s;
  var dir = s;
  var vivaEsq = true;
  var vivaDir = true;
  for (var raio = 1; vivaEsq || vivaDir; raio++) {
    if (vivaDir) {
      final alcance = pos[dir] + raio;
      var novo = dir;
      while (novo + 1 < pos.length && pos[novo + 1] <= alcance) {
        contar();
        novo++;
      }
      contar();
      vivaDir = novo != dir;
      dir = novo;
    }
    if (vivaEsq) {
      final alcance = pos[esq] - raio;
      var novo = esq;
      while (novo - 1 >= 0 && pos[novo - 1] >= alcance) {
        contar();
        novo--;
      }
      contar();
      vivaEsq = novo != esq;
      esq = novo;
    }
    if (vivaEsq || vivaDir) onda?.call(esq, dir, raio);
  }
  return dir - esq + 1;
}

/// Testa cada começo com as fronteiras: no total, cerca de n² operações.
MelhorComeco melhorComeco(List<int> posicoes) {
  final pos = [...posicoes]..sort();
  var operacoes = 0;
  var melhor = (position: pos.first, count: 0);
  for (var s = 0; s < pos.length; s++) {
    final total = estouramDesde(pos, s, () => operacoes++);
    if (total > melhor.count) melhor = (position: pos[s], count: total);
  }
  return (
    position: melhor.position,
    count: melhor.count,
    operations: operacoes,
  );
}

/// Força bruta (como na lógica): simula as ondas da reação com conjuntos.
int estouramForcaBruta(List<int> posicoes, int inicio) {
  final estourados = {inicio};
  var onda = {inicio};
  for (var raio = 1; onda.isNotEmpty; raio++) {
    final r = raio;
    final proxima = {
      for (final p in posicoes)
        if (!estourados.contains(p) && onda.any((q) => (p - q).abs() <= r)) p,
    };
    estourados.addAll(proxima);
    onda = proxima;
  }
  return estourados.length;
}

/// Maior total entre todos os começos, pela força bruta.
int melhorTotalForcaBruta(List<int> posicoes) =>
    posicoes.map((p) => estouramForcaBruta(posicoes, p)).reduce(math.max);

/// [n] posições diferentes entre 0 e 2n metros (fogos próximos, quando a
/// reação pode correr a fila inteira).
List<int> fogosAleatorios(int n, math.Random r) {
  final posicoes = <int>{};
  while (posicoes.length < n) {
    posicoes.add(r.nextInt(2 * n + 1));
  }
  return posicoes.toList();
}

/// Desafio do problema 18, Fogos de São João.
class FireworksChallenge extends LabChallenge {
  const FireworksChallenge();

  static const posicoes = [1, 2, 4, 7, 11, 20];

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
  Object get example => posicoes;

  static List<int> _e(Object input) => input as List<int>;

  @override
  int sizeOf(Object input) => _e(input).length;

  @override
  LabWorld world(Object input) => LabWorld(
    vectors: {'pos': _e(input)},
    variables: {'raio': 1, 'melhor': 0},
    markSizes: {'pos': _e(input).length},
  );

  @override
  Object expected(Object input) => melhorComeco(_e(input)).count;

  @override
  Object output(LabMachine machine) => machine.vars['melhor'] ?? 0;

  @override
  String describeInput(Object input) {
    final p = _e(input);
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
    // Bem juntos: a reação corre a fila e o custo de cada começo aparece
    final posicoes = <int>{};
    while (posicoes.length < n) {
      posicoes.add(random.nextInt(n + n ~/ 5 + 1));
    }
    return posicoes.toList()..sort();
  }

  /// Fogos de 1 em 1: qualquer começo encadeia a fila toda.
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
  static LabExpr _mais(String v, int k) =>
      BinExpr(k < 0 ? '−' : '+', VarExpr(v), NumExpr(k.abs()));
  static LabExpr _igual(String v, int k) =>
      CmpExpr('=', VarExpr(v), NumExpr(k));

  /// Um lado da reação: anda a fronteira [lado] enquanto o próximo fogo está
  /// no alcance; se não andou, o lado apaga.
  static List<LabStmt> _lado(String id, String lado, String viva, int passo) {
    final proximo = _mais('novo', passo);
    final dentro = passo > 0
        ? LogicExpr(
            'e',
            CmpExpr('<', proximo, const VecLenExpr('pos')),
            CmpExpr(
              '≤',
              _pos(proximo),
              BinExpr('+', _pos(VarExpr(lado)), const VarExpr('raio')),
            ),
          )
        : LogicExpr(
            'e',
            CmpExpr('>', const VarExpr('novo'), const NumExpr(0)),
            CmpExpr(
              '≥',
              _pos(proximo),
              BinExpr('−', _pos(VarExpr(lado)), const VarExpr('raio')),
            ),
          );
    return [
      IfStmt('${id}a', _igual(viva, 1), [
        _set('${id}b', 'novo', VarExpr(lado)),
        WhileStmt('${id}c', dentro, [_set('${id}d', 'novo', proximo)]),
        IfStmt('${id}e', CmpExpr('=', const VarExpr('novo'), VarExpr(lado)), [
          _set('${id}f', viva, const NumExpr(0)),
        ]),
        _set('${id}g', lado, const VarExpr('novo')),
        PointerStmt('${id}h', lado, 'pos', VarExpr(lado)),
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
          ..._lado('d', 'dir', 'vivaD', 1),
          ..._lado('e', 'esq', 'vivaE', -1),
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
