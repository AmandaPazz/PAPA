import 'dart:math' as math;

import 'lab_block.dart';

/// Resultado de conferir a resposta do aluno.
class LabAnswerFeedback {
  final bool correct;

  /// Explicação curta e amigável do que está certo ou errado.
  final String message;

  const LabAnswerFeedback(this.correct, this.message);
}

/// Um passo da solução ótima: os blocos depois do passo, a legenda e as
/// operações feitas até aqui.
class LabSolutionStep {
  final String caption;
  final int operations;
  final List<LabBlock> blocks;

  const LabSolutionStep(this.caption, this.operations, this.blocks);
}

/// Operações contadas para uma entrada aleatória de tamanho [n].
class LabComplexityPoint {
  final int n;
  final int operations;

  const LabComplexityPoint(this.n, this.operations);
}

/// Desafio preparado de um problema: estruturas iniciais com o exemplo,
/// objetivo, conferência da resposta, solução passo a passo e teste de
/// complexidade.
abstract class LabChallenge {
  const LabChallenge();

  int get problemId;

  /// Objetivo curto ("Descubra...").
  String get goal;

  /// Rótulo e dica do campo "Minha resposta".
  String get answerLabel;
  String get answerHint;

  /// Resposta em várias linhas (uma por linha).
  bool get multilineAnswer => false;

  /// Estruturas do exemplo, ainda sem resolver.
  List<LabBlock> initialBlocks();

  LabAnswerFeedback check(String answer);

  /// Passos da solução ótima rodando sobre uma cópia de [initialBlocks].
  List<LabSolutionStep> solutionSteps();

  /// Operações da solução para uma entrada aleatória válida de tamanho [n].
  int operationsFor(int n, math.Random random);

  /// Tamanhos testados no gráfico de complexidade.
  List<int> get complexitySizes => const [
    10,
    20,
    30,
    40,
    50,
    60,
    70,
    80,
    90,
    100,
  ];

  /// Uma frase explicando a curva para este problema.
  String get complexityNote;

  /// Mede as operações para cada tamanho de [complexitySizes].
  List<LabComplexityPoint> measure([math.Random? random]) {
    final r = random ?? math.Random(7);
    return [
      for (final n in complexitySizes)
        LabComplexityPoint(n, operationsFor(n, r)),
    ];
  }
}

/// Grava passos da solução: cada [snap] copia os blocos como estão agora.
class LabTrace {
  final List<LabBlock> blocks;
  final steps = <LabSolutionStep>[];
  int operations = 0;

  LabTrace(this.blocks);

  void snap(String caption) => steps.add(
    LabSolutionStep(caption, operations, [for (final b in blocks) b.copy()]),
  );

  T block<T extends LabBlock>(String id) =>
      blocks.firstWhere((b) => b.id == id) as T;

  /// Muda o valor da variável [nome] no bloco [id] (cria se não existir).
  void setVar(String id, String nome, int valor) {
    final lista = block<VariablesBlock>(id).entries;
    for (final e in lista) {
      if (e.name == nome) {
        e.value = valor;
        return;
      }
    }
    lista.add(LabVariable(nome, valor));
  }
}

/// Números inteiros que aparecem no texto, na ordem.
List<int> inteirosDe(String texto) => [
  for (final m in RegExp(r'-?\d+').allMatches(texto)) int.parse(m[0]!),
];
