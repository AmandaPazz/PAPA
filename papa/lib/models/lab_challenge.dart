import 'dart:math' as math;

import 'lab_machine.dart';
import 'lab_program.dart';

/// Blocos de comando que podem aparecer na paleta.
enum LabBlockType {
  forEach('Para cada elemento em...'),
  forIndex('Para cada posição em...'),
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
  pointer('mover seta');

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

/// Nomes dos laços de posição, na ordem em que se aninham (i, depois j...).
/// Reservados: nunca são a variável principal nem o nome de uma seta.
const labLoopNames = ['i', 'j', 'k', 'l', 'm'];

/// O que o aluno pode usar num desafio e os nomes padrão dos blocos novos
/// (aplicados pelo código comum, ver `LabProgramController.create`).
class LabPalette {
  /// Blocos de comando oferecidos em "+ bloco".
  final List<LabBlockType> blocks;

  /// Blocos de valor oferecidos nos encaixes.
  final List<LabValueType> values;

  /// Nomes de variáveis oferecidos (o aluno pode criar outros).
  final List<String> variables;

  /// Variável de trabalho principal (uma variável do mundo, ex.: letras):
  /// padrão dos blocos "guardar em", "somar em", "guardar maior/menor em".
  final String mainVariable;

  /// Nome do elemento em "Para cada elemento" (ex.: palavra).
  final String elementName;

  /// Nomes para "mover seta", na ordem de preferência; o primeiro que não
  /// é variável nem laço vira o padrão.
  final List<String> pointerNames;

  const LabPalette({
    required this.blocks,
    required this.values,
    required this.variables,
    required this.mainVariable,
    required this.elementName,
    this.pointerNames = const ['marca', 'alvo'],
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
///
/// Modelo para novos desafios: a subclasse só declara os dados abaixo e se
/// registra em `labChallenges`. O resto vem do código comum: o juiz
/// ([julgar]), as medidas e os eixos dos gráficos ([medir],
/// `LabChartAxes`), as referências e o corte da curva do aluno
/// (`LabComplexityChart`), os nomes padrão dos blocos
/// (`LabProgramController`), a tela e o salvamento (`LabStorage`). O teste
/// "padrão de todos os desafios" confere essas regras para cada desafio
/// registrado.
abstract class LabChallenge {
  const LabChallenge();

  /// Id do problema no banco (o mesmo da trilha).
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

  /// Entrada em texto curto, para o "menor caso que falhou".
  String describeInput(Object input);

  /// Resposta em texto curto; duas respostas são iguais se os textos são.
  String describeOutput(Object output);

  /// Casos escondidos pequenos e de borda (os grandes vêm de [scalingInput]).
  List<Object> edgeInputs();

  /// Entrada aleatória válida de tamanho [n], perto do pior caso (só para
  /// conferir a resposta; não entra nos gráficos).
  Object scalingInput(int n, math.Random random);

  /// Entrada fixa de tamanho [n] para os gráficos (e também julgada): sempre
  /// a mesma estrutura, de modo que todo passo custe igual. Assim O(n) vira
  /// reta e O(n²) uma parábola limpa.
  Object chartInput(int n);

  /// Tamanhos usados para medir a complexidade.
  List<int> get scalingSizes => const [10, 20, 30, 40, 50, 60, 70, 80, 90, 100];

  /// Blocos, valores e nomes padrão do desafio (ver [LabPalette]).
  LabPalette get palette;

  /// Algoritmo ótimo em blocos: dá os eixos dos gráficos e é mostrado em
  /// "Ver solução ótima" (só para ver e rodar). Precisa passar no juiz.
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

/// Entradas fixas dos gráficos de [d] ([LabChallenge.chartInput]), com o n.
Map<Object, int> entradasDoGrafico(LabChallenge d) =>
    Map.identity()
      ..addAll({for (final n in d.scalingSizes) d.chartInput(n): n});

/// Operações de [programa] nas entradas dos gráficos de [d]; nulo se algum
/// caso não termina bem. A análise e a solução ótima usam os mesmos pontos.
List<LabComplexityPoint>? medir(LabChallenge d, List<LabStmt> programa) {
  final pontos = <LabComplexityPoint>[];
  for (final MapEntry(key: entrada, value: n) in entradasDoGrafico(d).entries) {
    final m = LabMachine(d.world(entrada), programa);
    if (!m.run(d.budget) || m.error != null) return null;
    pontos.add(LabComplexityPoint(n, m.ops));
  }
  return pontos;
}

/// Julga [programa] como num juiz de programação: exemplo, casos de borda,
/// casos grandes aleatórios e as entradas dos gráficos, do menor para o
/// maior; o primeiro que falha decide. Os pontos (e o O(...)) vêm das
/// entradas dos gráficos.
LabVerdict julgar(LabChallenge d, List<LabStmt> programa) {
  final grafico = entradasDoGrafico(d);
  final casos = [
    d.example,
    ...d.edgeInputs(),
    ...entradasDeEscala(d).keys,
    ...grafico.keys,
  ]..sort((a, b) => d.sizeOf(a).compareTo(d.sizeOf(b)));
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
    final medido = grafico[entrada];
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
