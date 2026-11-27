import 'dart:math' as math;

import 'lab_block.dart';
import 'lab_challenge.dart';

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

/// Desafio do problema 15, Processador de Palavras.
class WordsChallenge extends LabChallenge {
  const WordsChallenge();

  static const palavras = ['vamos', 'comer', 'acarajé', 'na', 'praia', 'hoje'];
  static const k = 10;

  static List<String> get resposta => organizarPalavras(palavras, k).lines;

  @override
  int get problemId => 15;

  @override
  String get goal =>
      'Descubra como a frase fica organizada em linhas de no máximo '
      'K = $k letras.';

  @override
  String get answerLabel => 'Minha resposta (uma linha por linha)';

  @override
  String get answerHint => 'vamos ...';

  @override
  bool get multilineAnswer => true;

  @override
  List<LabBlock> initialBlocks() => [
    VectorBlock(
      id: 'palavras',
      title: 'Palavras',
      values: [...palavras],
      pointers: {'i': 0},
    ),
    VariablesBlock(
      id: 'contas',
      title: 'Contas',
      entries: [LabVariable('K', k), LabVariable('letras na linha', 0)],
    ),
    TableBlock(
      id: 'linhas',
      title: 'Linhas',
      headers: ['Linha', 'Texto', 'Letras'],
      rows: [],
    ),
  ];

  static String _normalizar(String linha) => linha
      .trim()
      .replaceAll(RegExp(r'''^["'“”]+|["'“”]+$'''), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .toLowerCase();

  @override
  LabAnswerFeedback check(String answer) {
    final linhas = [
      for (final l in answer.split('\n'))
        if (_normalizar(l).isNotEmpty) _normalizar(l),
    ];
    final certas = resposta;
    if (linhas.isEmpty) {
      return const LabAnswerFeedback(
        false,
        'Escreva as linhas do texto, uma em cada linha da resposta.',
      );
    }
    for (final (i, l) in linhas.indexed) {
      final letras = l.replaceAll(' ', '').length;
      if (letras > k) {
        return LabAnswerFeedback(
          false,
          'A linha ${i + 1} tem $letras letras, mais que K = $k. '
          'Lembre que os espaços não contam.',
        );
      }
    }
    if (linhas.join(' ') != certas.join(' ')) {
      return const LabAnswerFeedback(
        false,
        'As palavras precisam aparecer todas, na mesma ordem da frase.',
      );
    }
    if (linhas.length != certas.length) {
      return LabAnswerFeedback(
        false,
        'Quase! Você usou ${linhas.length} linhas. Antes de pular de linha, '
        'confira se a próxima palavra ainda cabia na linha atual.',
      );
    }
    return LabAnswerFeedback(
      true,
      'Isso! O texto fica em ${certas.length} linhas: '
      '${certas.map((l) => '"$l"').join(', ')}.',
    );
  }

  @override
  List<LabSolutionStep> solutionSteps() {
    final t = LabTrace(initialBlocks());
    final vetor = t.block<VectorBlock>('palavras');
    final tabela = t.block<TableBlock>('linhas');
    t.snap('Começamos com K = $k e nenhuma linha escrita.');
    var letras = 0;
    for (final (i, p) in palavras.indexed) {
      t.operations++;
      vetor
        ..highlighted.clear()
        ..highlighted.add(i)
        ..pointers['i'] = i;
      if (i > 0 && letras + p.length <= k) {
        final total = letras + p.length;
        final linha = tabela.rows.last;
        linha[1] = '${linha[1]} $p';
        linha[2] = '$total';
        t.setVar('contas', 'letras na linha', total);
        t.snap(
          '"$p" tem ${p.length} letras: $letras + ${p.length} = $total, '
          'não passa de $k. Entra na linha ${tabela.rows.length}.',
        );
        letras = total;
      } else {
        tabela.rows.add(['${tabela.rows.length + 1}', p, '${p.length}']);
        t.setVar('contas', 'letras na linha', p.length);
        t.snap(
          i == 0
              ? '"$p" começa a linha 1 com ${p.length} letras.'
              : '"$p": $letras + ${p.length} = ${letras + p.length} passa '
                    'de $k. Começa a linha ${tabela.rows.length} com '
                    '${p.length} letras.',
        );
        letras = p.length;
      }
    }
    vetor.highlighted.clear();
    t.snap(
      'Pronto: ${tabela.rows.length} linhas, olhando cada palavra uma vez só.',
    );
    return t.steps;
  }

  @override
  int operationsFor(int n, math.Random random) {
    final e = palavrasAleatorias(n, random);
    return organizarPalavras(e.words, e.k).operations;
  }

  @override
  String get complexityNote =>
      'Cada palavra é olhada uma vez só, então as operações crescem como n: '
      'o dobro de palavras dá o dobro de trabalho.';
}
