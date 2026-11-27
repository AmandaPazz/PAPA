import 'dart:math' as math;

/// Passos da coluna logic: uma linha por passo, sem a numeração ("1. ",
/// "2) "). Aceita também o "\n" literal de dados antigos.
List<String> passosDaLogica(String? logic) => [
  for (final linha in (logic ?? '').replaceAll(r'\n', '\n').split('\n'))
    if (linha.trim().isNotEmpty)
      linha.trim().replaceFirst(RegExp(r'^\d+\s*[\.\)\-]\s*'), ''),
];

/// Ordem embaralhada de 0..[n]-1 que nunca é a ordem certa (com 2 ou mais).
List<int> embaralharPassos(int n, [math.Random? sorte]) {
  final ordem = List.generate(n, (i) => i);
  if (n < 2) return ordem;
  final r = sorte ?? math.Random();
  do {
    ordem.shuffle(r);
  } while (_emOrdem(ordem));
  return ordem;
}

bool _emOrdem(List<int> ordem) {
  for (var i = 0; i < ordem.length; i++) {
    if (ordem[i] != i) return false;
  }
  return true;
}

/// Resultado de uma verificação: posições que ficaram certas agora e as
/// que estão erradas.
class StepsCheck {
  final Set<int> newlyLocked;
  final Set<int> wrong;

  const StepsCheck(this.newlyLocked, this.wrong);
}

/// Exercício "Monte os passos": [order] diz qual passo está em cada posição;
/// posições travadas já estão certas e não mudam mais.
class StepsExercise {
  final List<int> order;
  final Set<int> locked = {};
  int checks = 0;
  int hints = 0;

  StepsExercise(this.order);

  /// Exercício novo com os [n] passos embaralhados.
  factory StepsExercise.shuffled(int n, [math.Random? sorte]) =>
      StepsExercise(embaralharPassos(n, sorte));

  int get length => order.length;
  bool get solved => locked.length == order.length;

  /// Arrasta o bloco de [de] para [para] (índice final). Blocos travados
  /// ficam onde estão; os soltos se reorganizam em volta deles.
  void move(int de, int para) {
    if (locked.contains(de) || de == para) return;
    final soltas = [
      for (var i = 0; i < order.length; i++)
        if (!locked.contains(i)) i,
    ];
    final itens = [for (final i in soltas) order[i]];
    final origem = soltas.indexOf(de);
    // Destino: quantas posições soltas ficam antes de [para]
    var destino = soltas.where((i) => i < para).length;
    if (para > de) destino = soltas.where((i) => i <= para).length - 1;
    final item = itens.removeAt(origem);
    itens.insert(destino.clamp(0, itens.length), item);
    for (final (k, i) in soltas.indexed) {
      order[i] = itens[k];
    }
  }

  /// Troca dois blocos soltos (toque em um, toque no outro).
  void swap(int a, int b) {
    if (a == b || locked.contains(a) || locked.contains(b)) return;
    final t = order[a];
    order[a] = order[b];
    order[b] = t;
  }

  /// Trava as posições certas e devolve as erradas.
  StepsCheck verify() {
    checks++;
    final novas = <int>{};
    final erradas = <int>{};
    for (var i = 0; i < order.length; i++) {
      if (locked.contains(i)) continue;
      if (order[i] == i) {
        locked.add(i);
        novas.add(i);
      } else {
        erradas.add(i);
      }
    }
    return StepsCheck(novas, erradas);
  }

  /// Coloca o passo certo na primeira posição ainda solta e a trava.
  /// Devolve a posição, ou nulo se já está tudo certo.
  int? hint() {
    for (var p = 0; p < order.length; p++) {
      if (locked.contains(p)) continue;
      final onde = order.indexOf(p);
      order[onde] = order[p];
      order[p] = p;
      locked.add(p);
      hints++;
      return p;
    }
    return null;
  }
}
