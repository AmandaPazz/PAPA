/// Ferramentas de desenvolvedor da Oficina. Só existem em modo debug: a
/// tela usa [LabDevTools] dentro de `if (kDebugMode)`, que é constante falsa
/// em release, então este código sai do app compilado (tree shaking).
library;

import 'package:flutter/material.dart';

import '../controllers/lab_program_controller.dart';
import '../models/lab_challenge_fireworks.dart';
import '../models/lab_challenge_lifeguards.dart';
import '../models/lab_program.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';

/// Programas certos, mas uma classe de complexidade acima da solução ótima,
/// por desafio (para testar a análise e o gráfico).
final labSlowPresets = <int, List<LabStmt> Function()>{
  15: _lento15,
  17: LifeguardsChallenge.programaDispensandoCadaUm,
  18: _lento18,
};

/// 15, O(n²): para cada palavra i, reconta as letras da linha atual
/// passando por todas as palavras de 0 até i ("Se j ≥ inicio").
List<LabStmt> _lento15() {
  LabExpr tamanho(String v) => TextLenExpr(ItemExpr('palavras', VarExpr(v)));
  return [
    NewLineStmt('dev1'),
    AssignStmt('dev2', LabAssign.set, 'inicio', const NumExpr(0)),
    ForIndexStmt('dev3', 'i', 'palavras', [
      AssignStmt('dev4', LabAssign.set, 'letras', const NumExpr(0)),
      ForRangeStmt('dev5', 'j', const NumExpr(0), const VarExpr('i'), [
        IfStmt('dev6', const CmpExpr('≥', VarExpr('j'), VarExpr('inicio')), [
          AssignStmt('dev7', LabAssign.add, 'letras', tamanho('j')),
        ]),
      ]),
      IfStmt('dev8', const CmpExpr('>', VarExpr('letras'), VarExpr('K')), [
        NewLineStmt('dev9'),
        AssignStmt('dev10', LabAssign.set, 'inicio', const VarExpr('i')),
      ]),
      AppendWordStmt('dev11', ItemExpr('palavras', const VarExpr('i'))),
    ]),
  ];
}

/// 18, O(n³): a solução ótima com uma volta dupla à toa em cada começo.
List<LabStmt> _lento18() {
  final p = const FireworksChallenge().optimalProgram();
  (p.first as ForIndexStmt).body.insert(
    0,
    ForIndexStmt('dev1', 'j', 'pos', [
      ForRangeStmt('dev2', 'k', const NumExpr(0), const VarExpr('j'), []),
    ]),
  );
  return p;
}

/// Botão pequeno "Ferramentas de desenvolvedor" (só em modo debug): abre
/// uma folha com "Carregar exemplo lento", que troca o programa do aluno
/// pelo exemplo lento do desafio. Some se o desafio não tem exemplo.
class LabDevTools extends StatelessWidget {
  final LabProgramController controller;

  const LabDevTools({super.key, required this.controller});

  Future<void> _abrir(BuildContext context, List<LabStmt> Function() lento) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.speed_rounded),
          title: Text(
            'Carregar exemplo lento',
            style: ProgressStyle.strong(14.5, ProgressStyle.dark),
          ),
          subtitle: Text(
            'Troca o algoritmo por um certo, mas uma classe de '
            'complexidade acima da solução ótima.',
            style: ProgressStyle.text(12.5),
          ),
          onTap: () {
            controller.replaceAll(lento());
            Navigator.pop(context);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lento = labSlowPresets[controller.challenge.problemId];
    if (lento == null || controller.readOnly) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: LabPillButton(
          label: 'Ferramentas de desenvolvedor',
          icon: Icons.developer_mode_rounded,
          color: ProgressStyle.muted,
          onPressed: () => _abrir(context, lento),
        ),
      ),
    );
  }
}
