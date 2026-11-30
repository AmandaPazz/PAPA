import 'package:flutter/material.dart';

import '../controllers/progress_controller.dart';
import '../services/device_feedback_service.dart';
import 'progress_charts.dart';
import 'progress_style.dart';
import 'progress_widgets.dart';

/// Meta diária de estudo: tempo de hoje, barra e ajuste via slider.
class DailyGoalCard extends StatefulWidget {
  final ProgressController controller;

  const DailyGoalCard({super.key, required this.controller});

  /// Limites do slider em minutos.
  static const int minMinutos = 5;
  static const int maxMinutos = 60;

  @override
  State<DailyGoalCard> createState() => _DailyGoalCardState();
}

class _DailyGoalCardState extends State<DailyGoalCard> {
  double? _valorArrastado;

  Future<void> _salvar(int minutos) async {
    final atual = widget.controller.dailyGoalMinutes;
    setState(() => _valorArrastado = null);

    if (minutos == atual) return;

    final mensageiro = ScaffoldMessenger.of(context);
    final salvou = await widget.controller.setDailyGoal(minutos);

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
    final resumo = widget.controller.summary;
    if (resumo == null) return const SizedBox.shrink();

    final metaSalva = widget.controller.dailyGoalMinutes;
    final metaExibida = (_valorArrastado ?? metaSalva.toDouble()).round();
    final valorSlider = metaExibida
        .clamp(DailyGoalCard.minMinutos, DailyGoalCard.maxMinutos)
        .toDouble();

    final segundos = resumo.todayTimeSeconds;
    final bateu = segundos >= metaExibida * 60;

    return ProgressCard(
      title: 'Meta diária de estudo',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: ProgressStyle.softBlue,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '$metaExibida min/dia',
          style: ProgressStyle.strong(12, ProgressStyle.blue),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${segundos ~/ 60} de $metaExibida min hoje',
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
            value: segundos / (metaExibida * 60),
            trigger: (resumo, metaExibida),
            color: bateu ? ProgressStyle.green : ProgressStyle.blue,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                '${DailyGoalCard.minMinutos}m',
                style: ProgressStyle.text(11.5, ProgressStyle.muted),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: ProgressStyle.blue,
                    inactiveTrackColor: ProgressStyle.softBlue,
                    thumbColor: ProgressStyle.blue,
                    overlayColor: ProgressStyle.blue.withValues(alpha: 0.14),
                    trackHeight: 5,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 8,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 16,
                    ),
                    valueIndicatorColor: ProgressStyle.dark,
                    valueIndicatorTextStyle: ProgressStyle.strong(
                      12,
                      Colors.white,
                    ),
                    showValueIndicator: ShowValueIndicator.onDrag,
                  ),
                  child: Slider(
                    value: valorSlider,
                    min: DailyGoalCard.minMinutos.toDouble(),
                    max: DailyGoalCard.maxMinutos.toDouble(),
                    divisions:
                        (DailyGoalCard.maxMinutos - DailyGoalCard.minMinutos) ~/
                        5,
                    label: '$metaExibida min',
                    semanticFormatterCallback: (v) => '${v.round()} minutos',
                    onChanged: (novoValor) {
                      final arredondado = novoValor.round();
                      if (arredondado != metaExibida) {
                        DeviceFeedbackService.instance.selection();
                      }
                      setState(() => _valorArrastado = novoValor);
                    },
                    onChangeEnd: (valorFinal) => _salvar(valorFinal.round()),
                  ),
                ),
              ),
              Text(
                '${DailyGoalCard.maxMinutos}m',
                style: ProgressStyle.text(11.5, ProgressStyle.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
