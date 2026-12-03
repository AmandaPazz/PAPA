/// Developer tools for the Logic Lab. Debug-only: the screen wraps
/// [LabDevTools] in `if (kDebugMode)`, which is constant false in release
/// builds so this code is tree-shaken out of production binaries.
library;

import 'package:flutter/material.dart';

import '../controllers/lab_program_controller.dart';
import '../models/lab_challenge_fireworks.dart';
import '../models/lab_challenge_lifeguards.dart';
import '../models/lab_program.dart';
import 'lab_widgets.dart';
import 'progress_style.dart';

/// Correct programs that are one complexity class slower than optimal, keyed
/// by problem ID (for testing analysis and complexity charts).
final labSlowPresets = <int, List<LabStmt> Function()>{
  15: _slowWords15,
  17: LifeguardsChallenge.buildSkipEachProgram,
  18: _slowFireworks18,
};

/// 15, O(n²): for each word i, recounts the current line's letters by looping
/// over all words `0..i` (`If j >= inicio`).
List<LabStmt> _slowWords15() {
  LabExpr wordLen(String v) => TextLenExpr(ItemExpr('palavras', VarExpr(v)));
  return [
    NewLineStmt('dev1'),
    AssignStmt('dev2', LabAssign.set, 'inicio', const NumExpr(0)),
    ForIndexStmt('dev3', 'i', 'palavras', [
      AssignStmt('dev4', LabAssign.set, 'letras', const NumExpr(0)),
      ForRangeStmt('dev5', 'j', const NumExpr(0), const VarExpr('i'), [
        IfStmt('dev6', const CmpExpr('≥', VarExpr('j'), VarExpr('inicio')), [
          AssignStmt('dev7', LabAssign.add, 'letras', wordLen('j')),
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

/// 18, O(n³): optimal solution with a redundant nested loop at each start.
List<LabStmt> _slowFireworks18() {
  final p = const FireworksChallenge().optimalProgram();
  (p.first as ForIndexStmt).body.insert(
    0,
    ForIndexStmt('dev1', 'j', 'pos', [
      ForRangeStmt('dev2', 'k', const NumExpr(0), const VarExpr('j'), []),
    ]),
  );
  return p;
}

/// Small "Ferramentas de desenvolvedor" button (debug mode only): opens a sheet
/// with "Carregar exemplo lento" that replaces the student's program with the
/// challenge's slow preset. Hidden if the challenge has no preset.
class LabDevTools extends StatelessWidget {
  final LabProgramController controller;

  const LabDevTools({super.key, required this.controller});

  Future<void> _openSheet(
    BuildContext context,
    List<LabStmt> Function() slowBuilder,
  ) {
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
            controller.replaceAll(slowBuilder());
            Navigator.pop(context);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final slowBuilder = labSlowPresets[controller.challenge.problemId];
    if (slowBuilder == null || controller.readOnly) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: LabPillButton(
          label: 'Ferramentas de desenvolvedor',
          icon: Icons.developer_mode_rounded,
          color: ProgressStyle.muted,
          onPressed: () => _openSheet(context, slowBuilder),
        ),
      ),
    );
  }
}
