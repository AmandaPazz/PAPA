import 'dart:math' as math;

import 'lab_challenge.dart';
import 'lab_machine.dart';
import 'lab_program.dart';

/// Wrapped text lines and operation count (one comparison per word).
typedef TextLines = ({List<String> lines, int operations});

/// Wraps [words] into lines of at most [maxWidth] letters (spaces excluded):
/// appends a word to the current line if it fits, otherwise starts a new line.
TextLines arrangeWords(List<String> words, int maxWidth) {
  final lines = <String>[];
  var letters = 0;
  var operations = 0;
  for (final word in words) {
    operations++;
    if (lines.isNotEmpty && letters + word.length <= maxWidth) {
      lines.last = '${lines.last} $word';
      letters += word.length;
    } else {
      lines.add(word);
      letters = word.length;
    }
  }
  return (lines: lines, operations: operations);
}

/// Brute force: each line greedily takes the longest prefix that fits,
/// recomputing the letter sum from scratch on every attempt.
List<String> bruteForceArrangeWords(List<String> words, int maxWidth) {
  final lines = <String>[];
  var start = 0;
  while (start < words.length) {
    var end = start + 1;
    while (end < words.length &&
        words.sublist(start, end + 1).fold(0, (sum, w) => sum + w.length) <=
            maxWidth) {
      end++;
    }
    lines.add(words.sublist(start, end).join(' '));
    start = end;
  }
  return lines;
}

/// Valid random input: [n] words of 1–10 letters and `K` large enough for the
/// longest word.
({List<String> words, int k}) randomWords(int n, math.Random random) {
  final words = [
    for (var i = 0; i < n; i++)
      String.fromCharCodes([
        for (var j = 0; j <= random.nextInt(10); j++) 97 + random.nextInt(26),
      ]),
  ];
  return (words: words, k: 10 + random.nextInt(31));
}

/// Input for problem 15: the list of words and line width limit `K`.
typedef WordInput = ({List<String> words, int k});

/// Challenge for problem 15, Processador de Palavras.
class WordsChallenge extends LabChallenge {
  const WordsChallenge();

  static const sampleWords = ['vamos', 'comer', 'acarajé', 'na', 'praia', 'hoje'];
  static const sampleK = 10;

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
  Object get example => (words: sampleWords, k: sampleK);

  static WordInput _asWordInput(Object input) => input as WordInput;

  @override
  int sizeOf(Object input) => _asWordInput(input).words.length;

  @override
  LabWorld world(Object input) => LabWorld(
    vectors: {'palavras': _asWordInput(input).words},
    variables: {'K': _asWordInput(input).k, 'letras': 0},
    lines: true,
  );

  @override
  Object expected(Object input) =>
      arrangeWords(_asWordInput(input).words, _asWordInput(input).k).lines;

  @override
  Object output(LabMachine machine) => [
    for (final line in machine.lines) line.join(' '),
  ];

  @override
  String describeInput(Object input) {
    final e = _asWordInput(input);
    final preview = e.words.take(12).join(' ');
    return 'K = ${e.k}; palavras: $preview'
        '${e.words.length > 12 ? '… (${e.words.length} palavras)' : ''}';
  }

  @override
  String describeOutput(Object output) {
    final lines = output as List<String>;
    if (lines.isEmpty) return 'nenhuma linha';
    final preview = lines.take(6).map((l) => '"$l"').join(' / ');
    return '${lines.length} ${lines.length == 1 ? 'linha' : 'linhas'}: '
        '$preview${lines.length > 6 ? ' …' : ''}';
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
  Object scalingInput(int n, math.Random random) => randomWords(n, random);

  /// 5-letter words with `K = 10`: always two words per line.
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

  /// `palavras[i]`
  static const _currentWord = ItemExpr('palavras', VarExpr('i'));

  @override
  List<LabStmt> optimalProgram() => [
    NewLineStmt('o1'),
    ForIndexStmt('o2', 'i', 'palavras', [
      IfStmt(
        'o3',
        CmpExpr(
          '>',
          BinExpr('+', const VarExpr('letras'), TextLenExpr(_currentWord)),
          const VarExpr('K'),
        ),
        [
          NewLineStmt('o4'),
          AssignStmt('o5', LabAssign.set, 'letras', const NumExpr(0)),
        ],
      ),
      AppendWordStmt('o6', _currentWord),
      AssignStmt('o7', LabAssign.add, 'letras', TextLenExpr(_currentWord)),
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
