import 'dart:math' as math;

import 'lab_block.dart';
import 'lab_challenge.dart';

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
  static const nomes = ['A', 'B', 'C', 'D'];
  static const _primeira = 8;
  static const _ultima = 16;

  static int get resposta => melhorDispensando(turnos).horas;

  @override
  int get problemId => 17;

  @override
  String get goal =>
      'Descubra o maior tempo de piscina protegida dispensando exatamente '
      'um salva-vidas.';

  @override
  String get answerLabel => 'Minha resposta (em horas)';

  @override
  String get answerHint => 'Ex.: 7';

  /// Linha da grade de cada salva-vidas (a 0 tem as horas).
  static int linhaDe(int i) => i + 1;
  static int get linhaTotal => turnos.length + 1;

  @override
  List<LabBlock> initialBlocks() {
    final colunas = _ultima - _primeira + 2;
    final grade = GridBlock(
      id: 'linha_do_tempo',
      title: 'Linha do tempo',
      cells: [
        ['', for (var h = _primeira; h <= _ultima; h++) '${h}h'],
        for (final nome in nomes) [nome, for (var c = 1; c < colunas; c++) ''],
        ['Total', for (var c = 1; c < colunas; c++) ''],
      ],
    );
    for (final (i, t) in turnos.indexed) {
      for (var h = t.inicio; h < t.fim; h++) {
        grade.togglePaint(linhaDe(i), h - _primeira + 1);
      }
    }
    return [
      TableBlock(
        id: 'turnos',
        title: 'Turnos',
        headers: ['Salva-vidas', 'Início', 'Fim'],
        rows: [
          for (final (i, t) in turnos.indexed)
            [nomes[i], '${t.inicio}h', '${t.fim}h'],
        ],
      ),
      grade,
      VariablesBlock(
        id: 'contas',
        title: 'Contas',
        entries: [LabVariable('horas protegidas', 0), LabVariable('melhor', 0)],
      ),
    ];
  }

  @override
  LabAnswerFeedback check(String answer) {
    final numeros = inteirosDe(answer);
    if (numeros.isEmpty) {
      return const LabAnswerFeedback(
        false,
        'Responda com o número de horas protegidas, por exemplo 7.',
      );
    }
    final horas = numeros.first;
    if (horas == resposta) {
      return LabAnswerFeedback(
        true,
        'Isso! Dá para manter $resposta horas: dispensando o salva-vidas das '
        '15h às 16h, o turno das 13h às 17h continua cobrindo esse horário.',
      );
    }
    final soma = turnos.fold(0, (s, t) => s + t.fim - t.inicio);
    if (horas >= soma) {
      return const LabAnswerFeedback(
        false,
        'Parece que horas com dois turnos ao mesmo tempo foram contadas duas '
        'vezes. Na linha do tempo, cada hora protegida conta uma vez só.',
      );
    }
    return LabAnswerFeedback(
      false,
      horas > resposta
          ? 'É mais do que a piscina consegue ter protegida. Pinte na linha '
                'Total as horas cobertas sem um dos salva-vidas e conte.'
          : 'Dá para manter mais que $horas horas. Teste dispensar cada '
                'salva-vidas e veja qual faz menos falta.',
    );
  }

  @override
  List<LabSolutionStep> solutionSteps() {
    final t = LabTrace(initialBlocks());
    final grade = t.block<GridBlock>('linha_do_tempo');
    final linha = linhaTotal;
    final contagem = <int, int>{};
    t.snap(
      'Em vez de testar cada dispensa do zero, contamos na linha Total '
      'quantos salva-vidas cobrem cada hora.',
    );
    for (final (i, turno) in turnos.indexed) {
      for (var h = turno.inicio; h < turno.fim; h++) {
        t.operations++;
        final c = h - _primeira + 1;
        contagem[h] = (contagem[h] ?? 0) + 1;
        grade.cells[linha][c] = '${contagem[h]}';
        if (!grade.isPainted(linha, c)) grade.togglePaint(linha, c);
      }
      t.snap(
        'Turno ${nomes[i]} (${turno.inicio}h às ${turno.fim}h): somamos 1 '
        'em cada hora dele.',
      );
    }
    final total = contagem.length;
    t.setVar('contas', 'horas protegidas', total);
    t.snap(
      'Com todos de turno, $total horas ficam protegidas (as que têm '
      'contagem maior que zero).',
    );
    var menorPerda = total;
    for (final (i, turno) in turnos.indexed) {
      var perda = 0;
      for (var h = turno.inicio; h < turno.fim; h++) {
        t.operations++;
        final c = h - _primeira + 1;
        final so = contagem[h] == 1;
        grade.cells[linhaDe(i)][c] = so ? 'só' : '';
        if (so) perda++;
      }
      menorPerda = math.min(menorPerda, perda);
      t.setVar('contas', 'perda se dispensar ${nomes[i]}', perda);
      t.setVar('contas', 'melhor', total - menorPerda);
      t.snap(
        perda == 0
            ? 'Dispensar ${nomes[i]} não perde nada: toda hora dele tem outro '
                  'salva-vidas.'
            : 'Dispensar ${nomes[i]} perde $perda '
                  '${perda == 1 ? 'hora' : 'horas'}: as marcadas com "só", '
                  'que só ${nomes[i]} cobre.',
      );
    }
    t.snap(
      'A resposta é $total - $menorPerda = ${total - menorPerda} horas, '
      'dispensando quem faz menos falta.',
    );
    return t.steps;
  }

  @override
  int operationsFor(int n, math.Random random) =>
      melhorDispensando(turnosAleatorios(n, random)).operations;

  @override
  String get complexityNote =>
      'O dia tem no máximo 24 horas, então cada turno custa no máximo 24 '
      'passos: as operações crescem como n.';
}
