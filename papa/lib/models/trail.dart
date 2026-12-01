import 'dart:ui' show Color;

import 'problem_progress.dart';

/// Símbolo desenhado no emblema da trilha.
enum TrailSymbol { flag, stairs, search, bulb }

/// Trilha fixa: uma sequência de problemas do banco, pelo id.
class Trail {
  final String id;
  final String name;
  final String description;
  final Color color;
  final TrailSymbol symbol;

  /// Ids dos problemas, na ordem da trilha.
  final List<int> problemIds;

  /// Os problemas abrem um de cada vez, na ordem.
  final bool sequential;

  const Trail({
    required this.id,
    required this.name,
    required this.description,
    required this.color,
    required this.symbol,
    required this.problemIds,
    this.sequential = false,
  });
}

/// As trilhas do app. A primeira é a de entrada: as outras só abrem quando ela
/// termina. As cores vêm da paleta do app (ProgressStyle: azul, petróleo e os
/// azuis das áreas); laranja é o destaque e verde marca trilha concluída.
const trilhas = [
  Trail(
    id: 'primeiros_passos',
    name: 'Primeiros Passos',
    description: 'Comece por aqui: problemas curtos para pegar o jeito.',
    color: Color(0xFF0047F7) /* ProgressStyle.blue */,
    symbol: TrailSymbol.flag,
    problemIds: [2, 13, 4, 12, 1, 9],
    sequential: true,
  ),
  Trail(
    id: 'passo_a_passo',
    name: 'Passo a passo',
    description: 'Siga as regras do problema, uma etapa de cada vez.',
    color: Color(0xFF0284C7) /* areaColors techniques */,
    symbol: TrailSymbol.stairs,
    problemIds: [3, 15, 5, 18, 8],
  ),
  Trail(
    id: 'testar_possibilidades',
    name: 'Testar todas as possibilidades',
    description: 'Experimente cada caso até achar o que funciona.',
    color: Color(0xFF0E9488) /* azul-petróleo da lupa do emblema */,
    symbol: TrailSymbol.search,
    problemIds: [6, 7, 10, 17],
  ),
  Trail(
    id: 'pensar_diferente',
    name: 'Pensar diferente',
    description: 'Problemas que pedem uma ideia criativa.',
    color: Color(0xFF2563EB) /* areaColors brute_force */,
    symbol: TrailSymbol.bulb,
    problemIds: [14, 11, 16],
  ),
];

/// Situação de um problema dentro da trilha.
enum TrailNodeState {
  completed('Concluído'),

  /// O próximo a fazer (na trilha em ordem, o único aberto ainda não feito).
  current('Próximo'),
  open('Liberado'),
  locked('Bloqueado');

  const TrailNodeState(this.label);
  final String label;
}

/// Um problema da trilha e a situação dele para o aluno.
class TrailNode {
  final ProblemProgress problem;
  final TrailNodeState state;

  const TrailNode(this.problem, this.state);
}

/// Progresso do aluno numa trilha.
class TrailProgress {
  final Trail trail;

  /// Um por problema da trilha que existe no banco, na ordem da trilha.
  final List<TrailNode> nodes;

  /// A trilha inteira está fechada (a de entrada ainda não terminou).
  final bool locked;

  const TrailProgress(this.trail, this.nodes, {required this.locked});

  int get completed =>
      nodes.where((n) => n.state == TrailNodeState.completed).length;

  /// completed / problemas, de 0 a 1.
  double get fraction => nodes.isEmpty ? 0 : completed / nodes.length;

  bool get finished => completed == nodes.length;

  /// Próximo problema sugerido; nulo se terminou ou está fechada.
  ProblemProgress? get next => nodes
      .where((n) => n.state == TrailNodeState.current)
      .firstOrNull
      ?.problem;

  /// Última tentativa em algum problema da trilha; nula se nenhuma.
  DateTime? get lastActivity {
    DateTime? ultima;
    for (final n in nodes) {
      final data = n.problem.lastAttemptAt;
      if (data != null && (ultima == null || data.isAfter(ultima))) {
        ultima = data;
      }
    }
    return ultima;
  }
}

/// Progresso de cada trilha, na ordem de [lista]. "Concluído" é o mesmo status
/// da tela de progresso. Problemas que não existem no banco ficam de fora.
List<TrailProgress> calcularTrilhas(
  List<ProblemProgress> problemas, {
  List<Trail> lista = trilhas,
}) {
  final porId = {for (final p in problemas) p.problemId: p};

  TrailProgress montar(Trail trilha, {required bool fechada}) {
    final itens = trilha.problemIds.map((id) => porId[id]).nonNulls.toList();
    final atual = itens.indexWhere((p) => p.status != ProgressStatus.completed);
    return TrailProgress(trilha, locked: fechada, [
      for (final (i, p) in itens.indexed)
        TrailNode(p, switch (i) {
          _ when p.status == ProgressStatus.completed =>
            TrailNodeState.completed,
          _ when fechada || (trilha.sequential && i > atual) =>
            TrailNodeState.locked,
          _ when i == atual => TrailNodeState.current,
          _ => TrailNodeState.open,
        }),
    ]);
  }

  final entrada = montar(lista.first, fechada: false);
  return [
    entrada,
    for (final t in lista.skip(1)) montar(t, fechada: !entrada.finished),
  ];
}

/// Trilha aberta e não terminada com a tentativa mais recente; nula se o aluno
/// ainda não começou nenhuma.
TrailProgress? trilhaParaContinuar(List<TrailProgress> lista) {
  TrailProgress? melhor;
  for (final t in lista) {
    final data = t.lastActivity;
    if (t.locked || t.finished || data == null) continue;
    if (melhor == null || data.isAfter(melhor.lastActivity!)) melhor = t;
  }
  return melhor;
}

/// Trilha em foco no início e na aba Problemas: Primeiros Passos até ela
/// terminar; depois a trilha em andamento mais recente; senão a próxima aberta
/// depois da última concluída, na ordem de [lista]. Nula se todas terminaram.
TrailProgress? trilhaEmFoco(List<TrailProgress> lista) {
  if (lista.isEmpty) return null;
  if (!lista.first.finished) return lista.first;
  final continuar = trilhaParaContinuar(lista);
  if (continuar != null) return continuar;

  // Última concluída: a de tentativa mais recente (no empate, a mais adiante)
  var ultima = -1;
  DateTime? quando;
  for (final (i, t) in lista.indexed) {
    final data = t.lastActivity;
    if (!t.finished || data == null) continue;
    if (quando == null || !data.isBefore(quando)) {
      ultima = i;
      quando = data;
    }
  }
  for (var k = 1; k <= lista.length; k++) {
    final t = lista[(ultima + k) % lista.length];
    if (!t.locked && !t.finished) return t;
  }
  return null;
}
