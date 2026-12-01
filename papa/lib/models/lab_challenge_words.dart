import 'dart:math' as math;

import 'lab_challenge.dart';
import 'lab_machine.dart';
import 'lab_program.dart';

/// Linhas do texto e operações (uma comparação por palavra).
typedef LinhasDoTexto = ({List<String> lines, int operations});

/// Organiza [palavras] em linhas de no máximo [k] letras (espaços não
/// contam): a palavra entra na linha se couber, senão começa outra.
LinhasDoTexto organizarPalavras(List<String> palavras, int k) {
  final linhas = <String>[];
  var letras = 0;
  var operacoes = 0;
  for (final p in palavras) {
    operacoes++;
    if (linhas.isNotEmpty && letras + p.length <= k) {
      linhas.last = '${linhas.last} $p';
      letras += p.length;
    } else {
      linhas.add(p);
      letras = p.length;
    }
  }
  return (lines: linhas, operations: operacoes);
}

/// Força bruta: cada linha pega o maior pedaço que cabe, recalculando a
/// soma de letras do zero a cada tentativa.
List<String> organizarPalavrasForcaBruta(List<String> palavras, int k) {
  final linhas = <String>[];
  var inicio = 0;
  while (inicio < palavras.length) {
    var fim = inicio + 1;
    while (fim < palavras.length &&
        palavras.sublist(inicio, fim + 1).fold(0, (s, p) => s + p.length) <=
            k) {
      fim++;
    }
    linhas.add(palavras.sublist(inicio, fim).join(' '));
    inicio = fim;
  }
  return linhas;
}

/// Entrada aleatória válida: [n] palavras de 1 a 10 letras e K que cabe a
/// maior palavra.
({List<String> words, int k}) palavrasAleatorias(int n, math.Random r) {
  final palavras = [
    for (var i = 0; i < n; i++)
      String.fromCharCodes([
        for (var j = 0; j <= r.nextInt(10); j++) 97 + r.nextInt(26),
      ]),
  ];
  return (words: palavras, k: 10 + r.nextInt(31));
}

/// Entrada do problema 15: as palavras e o limite K.
typedef EntradaPalavras = ({List<String> words, int k});

/// Desafio do problema 15, Processador de Palavras.
class WordsChallenge extends LabChallenge {
  const WordsChallenge();

  static const palavras = ['vamos', 'comer', 'acarajé', 'na', 'praia', 'hoje'];
  static const k = 10;

  @override
  int get problemId => 15;

  @override
  String get goal =>
      'Monte um algoritmo que organize as palavras em linhas de no máximo '
      'K letras (os espaços não contam).';

  @override
  String get outputHint =>
      'O texto fica nas linhas: use "começar nova linha" e "adicionar '
      'palavra na linha atual".';

  @override
  Object get example => (words: palavras, k: k);

  static EntradaPalavras _e(Object input) => input as EntradaPalavras;

  @override
  int sizeOf(Object input) => _e(input).words.length;

  @override
  LabWorld world(Object input) => LabWorld(
    vectors: {'palavras': _e(input).words},
    variables: {'K': _e(input).k, 'letras': 0},
    lines: true,
  );

  @override
  Object expected(Object input) =>
      organizarPalavras(_e(input).words, _e(input).k).lines;

  @override
  Object output(LabMachine machine) => [
    for (final l in machine.lines) l.join(' '),
  ];

  @override
  String describeInput(Object input) {
    final e = _e(input);
    final mostrar = e.words.take(12).join(' ');
    return 'K = ${e.k}; palavras: $mostrar'
        '${e.words.length > 12 ? '… (${e.words.length} palavras)' : ''}';
  }

  @override
  String describeOutput(Object output) {
    final linhas = output as List<String>;
    if (linhas.isEmpty) return 'nenhuma linha';
    final mostrar = linhas.take(6).map((l) => '"$l"').join(' / ');
    return '${linhas.length} ${linhas.length == 1 ? 'linha' : 'linhas'}: '
        '$mostrar${linhas.length > 6 ? ' …' : ''}';
  }

  @override
  List<Object> edgeInputs() => [
    (words: ['sol'], k: 5),
    (words: ['exatamente', 'dez'], k: 10),
    (words: ['aa', 'bb', 'cc', 'dd'], k: 2),
    (words: ['a', 'b', 'c', 'd', 'e', 'f', 'g'], k: 3),
    (words: ['tudo', 'numa', 'linha', 'so'], k: 40),
  ];

  @override
  Object scalingInput(int n, math.Random random) =>
      palavrasAleatorias(n, random);

  /// Palavras de 5 letras e K = 10: duas palavras por linha, sempre.
  @override
  Object chartInput(int n) => (
    words: [
      for (var i = 0; i < n; i++)
        String.fromCharCodes([for (var j = 0; j < 5; j++) 97 + (i + j) % 26]),
    ],
    k: 10,
  );

  @override
  LabPalette get palette => const LabPalette(
    blocks: [
      LabBlockType.forEach,
      LabBlockType.forIndex,
      LabBlockType.forRange,
      LabBlockType.whileLoop,
      LabBlockType.ifElse,
      LabBlockType.assignSet,
      LabBlockType.assignAdd,
      LabBlockType.newLine,
      LabBlockType.appendWord,
      LabBlockType.pointer,
    ],
    values: [
      LabValueType.number,
      LabValueType.variable,
      LabValueType.item,
      LabValueType.vecLen,
      LabValueType.textLen,
      LabValueType.plus,
      LabValueType.minus,
      LabValueType.compare,
      LabValueType.logic,
      LabValueType.linesCount,
    ],
    variables: ['i', 'j', 'palavra', 'letras', 'K'],
    mainVariable: 'letras',
    elementName: 'palavra',
    pointerNames: ['começo', 'marca'],
  );

  /// palavras[i]
  static const _palavra = ItemExpr('palavras', VarExpr('i'));

  @override
  List<LabStmt> optimalProgram() => [
    NewLineStmt('o1'),
    ForIndexStmt('o2', 'i', 'palavras', [
      IfStmt(
        'o3',
        CmpExpr(
          '>',
          BinExpr('+', const VarExpr('letras'), TextLenExpr(_palavra)),
          const VarExpr('K'),
        ),
        [
          NewLineStmt('o4'),
          AssignStmt('o5', LabAssign.set, 'letras', const NumExpr(0)),
        ],
      ),
      AppendWordStmt('o6', _palavra),
      AssignStmt('o7', LabAssign.add, 'letras', TextLenExpr(_palavra)),
    ]),
  ];

  @override
  int get optimalExponent => 1;

  @override
  String get bigONote =>
      'O(n) quer dizer que o trabalho cresce na mesma proporção que o número '
      'de palavras: com o dobro de palavras, mais ou menos o dobro de passos.';

  @override
  String get slowerHint =>
      'Seu algoritmo passa pelas palavras mais de uma vez. Dá para decidir a '
      'linha de cada palavra numa passada só, guardando quantas letras a '
      'linha atual já tem.';
}
