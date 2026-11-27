import 'dart:math' as math;

import 'lab_block.dart';
import 'lab_challenge.dart';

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

  static MelhorComeco get resposta => melhorComeco(posicoes);

  @override
  int get problemId => 18;

  @override
  String get goal =>
      'Descubra qual fogo acender primeiro para estourar o maior número de '
      'fogos, e quantos estouram.';

  @override
  String get answerLabel => 'Minha resposta (posição e total)';

  @override
  String get answerHint => 'Ex.: posição 4, 3 fogos';

  @override
  List<LabBlock> initialBlocks() => [
    VectorBlock(
      id: 'fogos',
      title: 'Fogos (posição em metros)',
      values: [for (final p in posicoes) '$p'],
      pointers: {'i': 0},
    ),
    VariablesBlock(
      id: 'contas',
      title: 'Contas',
      entries: [
        LabVariable('alcance', 1),
        LabVariable('estouraram', 0),
        LabVariable('melhor', 0),
      ],
    ),
  ];

  @override
  LabAnswerFeedback check(String answer) {
    final numeros = inteirosDe(answer);
    final certo = resposta;
    if (numeros.length < 2) {
      return const LabAnswerFeedback(
        false,
        'Escreva a posição do primeiro fogo e quantos estouram, por exemplo: '
        'posição 4, 3 fogos.',
      );
    }
    final (inicio, total) = (numeros[0], numeros[1]);
    if (!posicoes.contains(inicio)) {
      return LabAnswerFeedback(
        false,
        'Não há fogo na posição $inicio. As posições são '
        '${posicoes.join(', ')}.',
      );
    }
    final daqui = estouramForcaBruta(posicoes, inicio);
    final melhores = {
      for (final p in posicoes)
        if (estouramForcaBruta(posicoes, p) == certo.count) p,
    };
    if (melhores.contains(inicio) && total == certo.count) {
      return LabAnswerFeedback(
        true,
        'Isso! Acendendo o fogo da posição $inicio estouram ${certo.count} '
        'fogos, e nenhum outro começo estoura tantos.',
      );
    }
    if (melhores.contains(inicio)) {
      return const LabAnswerFeedback(
        false,
        'Esse é o melhor começo! Mas confira quantos estouram, contando o '
        'primeiro fogo também.',
      );
    }
    if (total == daqui) {
      return LabAnswerFeedback(
        false,
        'Certo, começando em $inicio estouram $daqui. Mas outro começo '
        'estoura mais: teste os outros fogos.',
      );
    }
    return LabAnswerFeedback(
      false,
      'Começando em $inicio, confira de novo a reação: a cada instante o '
      'alcance aumenta 1.',
    );
  }

  @override
  List<LabSolutionStep> solutionSteps() {
    final t = LabTrace(initialBlocks());
    final vetor = t.block<VectorBlock>('fogos');
    t.snap(
      'Testamos cada fogo como o primeiro. Os ponteiros i e j marcam até onde '
      'a reação chegou à esquerda e à direita.',
    );
    var melhor = 0;
    for (var s = 0; s < posicoes.length; s++) {
      vetor
        ..highlighted.clear()
        ..highlighted.add(s)
        ..pointers['i'] = s
        ..pointers['j'] = s;
      t
        ..setVar('contas', 'alcance', 1)
        ..setVar('contas', 'estouraram', 1)
        ..snap('Acendemos o fogo da posição ${posicoes[s]}.');
      var antes = (s, s);
      final total = estouramDesde(
        posicoes,
        s,
        () => t.operations++,
        onda: (esq, dir, raio) {
          final novos = [
            for (var k = esq; k < antes.$1; k++) posicoes[k],
            for (var k = antes.$2 + 1; k <= dir; k++) posicoes[k],
          ];
          antes = (esq, dir);
          for (var k = esq; k <= dir; k++) {
            vetor.highlighted.add(k);
          }
          vetor
            ..pointers['i'] = esq
            ..pointers['j'] = dir;
          t
            ..setVar('contas', 'alcance', raio + 1)
            ..setVar('contas', 'estouraram', dir - esq + 1)
            ..snap(
              'Com alcance $raio, estoura${novos.length > 1 ? 'm' : ''} '
              '${novos.join(' e ')}. Agora o alcance é ${raio + 1}.',
            );
        },
      );
      final recorde = total > melhor;
      if (recorde) melhor = total;
      t
        ..setVar('contas', 'melhor', melhor)
        ..snap(
          'Começando em ${posicoes[s]}, estouram $total '
          '${total == 1 ? 'fogo' : 'fogos'}'
          '${recorde ? ': novo melhor!' : '.'}',
        );
    }
    final r = resposta;
    vetor
      ..highlighted.clear()
      ..pointers['i'] = posicoes.indexOf(r.position)
      ..pointers.remove('j');
    t.snap(
      'Resposta: acender o fogo da posição ${r.position}, que estoura '
      '${r.count} fogos.',
    );
    return t.steps;
  }

  @override
  int operationsFor(int n, math.Random random) =>
      melhorComeco(fogosAleatorios(n, random)).operations;

  @override
  String get complexityNote =>
      'Com os fogos próximos, cada um dos n começos pode fazer a reação '
      'correr a fila inteira: as operações crescem como n².';
}
