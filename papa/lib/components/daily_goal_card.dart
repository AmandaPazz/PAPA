import 'package:flutter/material.dart';

import '../controllers/progress_controller.dart';
import 'progress_charts.dart';
import 'progress_style.dart';
import 'progress_widgets.dart';

/// Meta diária de estudo: tempo de hoje, barra e edição da meta.
class DailyGoalCard extends StatelessWidget {
  final ProgressController controller;

  const DailyGoalCard({super.key, required this.controller});

  /// Metas disponíveis, em minutos.
  static const opcoes = [5, 10, 15, 20, 30];

  Future<void> _editar(BuildContext context) async {
    final atual = controller.dailyGoalMinutes;
    final mensageiro = ScaffoldMessenger.of(context);

    final escolha = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Meta diária de estudo', style: ProgressStyle.title(16)),
              const SizedBox(height: 8),
              for (final minutos in opcoes)
                ListTile(
                  title: Text('$minutos min por dia'),
                  selected: minutos == atual,
                  trailing: minutos == atual
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(context, minutos),
                ),
            ],
          ),
        ),
      ),
    );
    if (escolha == null || escolha == atual) return;

    final salvou = await controller.setDailyGoal(escolha);
    if (!salvou && mensageiro.mounted) {
      mensageiro.showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Não foi possível salvar a meta. Ela vale só até fechar o app.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final resumo = controller.summary;
    if (resumo == null) return const SizedBox.shrink();

    final meta = controller.dailyGoalMinutes;
    final segundos = resumo.todayTimeSeconds;
    final bateu = segundos >= meta * 60;

    return ProgressCard(
      title: 'Meta diária de estudo',
      trailing: TextButton(
        onPressed: () => _editar(context),
        style: TextButton.styleFrom(foregroundColor: ProgressStyle.blue),
        child: const Text('Editar'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${segundos ~/ 60} de $meta min hoje',
                  style: ProgressStyle.strong(14),
                ),
              ),
              if (bateu)
                const Icon(
                  Icons.check_circle_rounded,
                  color: ProgressStyle.green,
                  semanticLabel: 'Meta atingida',
                ),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedBar(
            value: segundos / (meta * 60),
            trigger: (resumo, meta),
            color: bateu ? ProgressStyle.green : ProgressStyle.blue,
          ),
        ],
      ),
    );
  }
}
