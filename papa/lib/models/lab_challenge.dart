import 'dart:math' as math;

import 'lab_machine.dart';
import 'lab_program.dart';

/// Blocos de comando que podem aparecer na paleta.
enum LabBlockType {
  forEach('Para cada elemento de...'),
  forIndex('Para cada posição de...'),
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
  pointer('mover ponteiro');

  const LabBlockType(this.label);
  final String label;

  /// Controle (tem corpo) ou ação.
  bool get isControl => index <= ifElse.index;
}

/// Blocos de valor que podem aparecer na paleta.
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

/// O que o aluno pode usar num desafio.
class LabPalette {
  final List<LabBlockType> blocks;
  final List<LabValueType> values;

  /// Nomes de variáveis oferecidos (o aluno pode criar outros).
  final List<String> variables;

  const LabPalette({
    required this.blocks,
    required this.values,
    required this.variables,
  });
}

/// Operações para uma entrada de tamanho [n].
class LabComplexityPoint {
  final int n;
  final int operations;

  const LabComplexityPoint(this.n, this.operations);
}

/// Desafio preparado: o aluno monta um algoritmo em blocos que roda nas
/// estruturas do problema e é julgado em casos escondidos.
abstract class LabChallenge {
  const LabChallenge();

  int get problemId;

  /// Objetivo curto ("Descubra...").
  String get goal;

  /// Onde o programa deve deixar a resposta.
  String get outputHint;

  /// Entrada do exemplo do enunciado.
  Object get example;

  /// Tamanho n de uma entrada.
  int sizeOf(Object input);

  /// Estruturas montadas para a entrada.
  LabWorld world(Object input);

  /// Resposta certa para a entrada (pelas soluções de referência).
  Object expected(Object input);

  /// Resposta que o programa deixou nas estruturas.
  Object output(LabMachine machine);

  String describeInput(Object input);
  String describeOutput(Object output);

  /// Casos escondidos pequenos e de borda (os grandes vêm de [scalingInput]).
  List<Object> edgeInputs();

  /// Entrada válida de tamanho [n] que puxa pelo pior caso.
  Object scalingInput(int n, math.Random random);

  /// Tamanhos usados para medir a complexidade.
  List<int> get scalingSizes => const [10, 20, 30, 40, 50, 60, 70, 80, 90, 100];

  LabPalette get palette;

  /// Algoritmo ótimo em blocos (mostrado só para ver e rodar).
  List<LabStmt> optimalProgram();

  /// Expoente da solução ótima: 1 para O(n), 2 para O(n²)...
  int get optimalExponent;

  /// Frase curta explicando a notação O(...) para este problema.
  String get bigONote;

  /// Dica de onde vem o custo extra quando o aluno fica acima do ótimo.
  String get slowerHint;

  /// Limite de operações por caso de teste.
  int get budget => 3000000;
}

/// Número com ponto de milhar, como em 3.000.000.
String milhares(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');

/// Notação O(...) para o expoente [e].
String bigO(int e) => switch (e) {
  <= 0 => 'O(1)',
  1 => 'O(n)',
  2 => 'O(n²)',
  3 => 'O(n³)',
  4 => 'O(n⁴)',
  _ => 'O(n^$e)',
};

/// Inclinação da reta log(operações) × log(n) (mínimos quadrados).
double inclinacao(List<LabComplexityPoint> pontos) {
  final xs = [for (final p in pontos) math.log(p.n)];
  final ys = [for (final p in pontos) math.log(math.max(p.operations, 1))];
  final mx = xs.reduce((a, b) => a + b) / xs.length;
  final my = ys.reduce((a, b) => a + b) / ys.length;
  var cima = 0.0;
  var baixo = 0.0;
  for (var i = 0; i < xs.length; i++) {
    cima += (xs[i] - mx) * (ys[i] - my);
    baixo += (xs[i] - mx) * (xs[i] - mx);
  }
  return baixo == 0 ? 0 : cima / baixo;
}

/// Expoente estimado: a inclinação arredondada (abaixo de 0,5 é O(1)).
int estimarExpoente(List<LabComplexityPoint> pontos) {
  final s = inclinacao(pontos);
  return s < 0.5 ? 0 : s.round();
}

/// Resultado do juiz.
enum LabVerdictKind {
  accepted('Aceito'),
  wrongAnswer('Resposta errada'),
  timeLimit('Tempo limite excedido'),
  runtimeError('Erro de execução');

  const LabVerdictKind(this.label);
  final String label;
}

/// Veredito com os detalhes do primeiro caso que falhou (o menor) ou, se
/// aceito, as medições de complexidade.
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

  /// Aceito e com a mesma complexidade (ou melhor) que a solução ótima.
  bool get optimal => accepted && exponent! <= optimalExponent;
}

/// Entradas de escala de [d], sempre as mesmas (semente fixa), com o n.
Map<Object, int> entradasDeEscala(LabChallenge d) {
  final r = math.Random(42);
  final entradas = Map<Object, int>.identity();
  for (final n in d.scalingSizes) {
    entradas[d.scalingInput(n, r)] = n;
  }
  return entradas;
}

/// Operações de [programa] nas entradas de escala de [d]; nulo se algum caso
/// não termina bem.
List<LabComplexityPoint>? medir(LabChallenge d, List<LabStmt> programa) {
  final pontos = <LabComplexityPoint>[];
  for (final MapEntry(key: entrada, value: n) in entradasDeEscala(d).entries) {
    final m = LabMachine(d.world(entrada), programa);
    if (!m.run(d.budget) || m.error != null) return null;
    pontos.add(LabComplexityPoint(n, m.ops));
  }
  return pontos;
}

/// Julga [programa] como num juiz de programação: exemplo, casos de borda e
/// casos grandes, do menor para o maior; o primeiro que falha decide.
LabVerdict julgar(LabChallenge d, List<LabStmt> programa) {
  final escala = entradasDeEscala(d);
  final casos = [d.example, ...d.edgeInputs(), ...escala.keys]
    ..sort((a, b) => d.sizeOf(a).compareTo(d.sizeOf(b)));
  final pontos = <LabComplexityPoint>[];

  for (final entrada in casos) {
    final n = d.sizeOf(entrada);
    final m = LabMachine(d.world(entrada), programa);
    final terminou = m.run(d.budget);
    final erro = m.error;
    if (erro != null) {
      return LabVerdict(
        LabVerdictKind.runtimeError,
        n: n,
        input: d.describeInput(entrada),
        message: erro.message,
        blockId: erro.blockId,
        optimalExponent: d.optimalExponent,
      );
    }
    if (!terminou) {
      return LabVerdict(
        LabVerdictKind.timeLimit,
        n: n,
        input: d.describeInput(entrada),
        message:
            'Passou de ${milhares(d.budget)} operações com n = $n. Pode ser um laço '
            'que não termina ou trabalho repetido demais.',
        blockId: m.currentBlock,
        optimalExponent: d.optimalExponent,
      );
    }
    final certo = d.describeOutput(d.expected(entrada));
    final obtido = d.describeOutput(d.output(m));
    if (certo != obtido) {
      return LabVerdict(
        LabVerdictKind.wrongAnswer,
        n: n,
        input: d.describeInput(entrada),
        expected: certo,
        obtained: obtido,
        optimalExponent: d.optimalExponent,
      );
    }
    final medido = escala[entrada];
    if (medido != null) pontos.add(LabComplexityPoint(medido, m.ops));
  }
  pontos.sort((a, b) => a.n.compareTo(b.n));
  return LabVerdict(
    LabVerdictKind.accepted,
    points: pontos,
    optimalPoints: medir(d, d.optimalProgram()) ?? const [],
    exponent: estimarExpoente(pontos),
    optimalExponent: d.optimalExponent,
  );
}

/// Frase curta para iniciantes sobre o que [bigO] de [e] significa.
String explicarBigO(int e) => switch (e) {
  <= 0 => '${bigO(e)}: o trabalho quase não muda quando a entrada cresce.',
  1 => '${bigO(e)}: com o dobro de dados, mais ou menos o dobro de operações.',
  2 => '${bigO(e)}: com o dobro de dados, umas 4 vezes mais operações.',
  3 => '${bigO(e)}: com o dobro de dados, umas 8 vezes mais operações.',
  _ => '${bigO(e)}: o trabalho cresce muito rápido quando a entrada aumenta.',
};
