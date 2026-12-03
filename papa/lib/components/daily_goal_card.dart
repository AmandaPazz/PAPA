import 'package:flutter/material.dart';

import '../controllers/progress_controller.dart';
import '../services/device_feedback_service.dart';
import 'progress_charts.dart';
import 'progress_style.dart';
import 'progress_widgets.dart';

/// Daily study goal card: today's study time, progress bar, and slider.
class DailyGoalCard extends StatefulWidget {
  final ProgressController controller;

  const DailyGoalCard({super.key, required this.controller});

  /// Slider bounds in minutes.
  static const int minMinutes = 5;
  static const int maxMinutes = 60;

  @override
  State<DailyGoalCard> createState() => _DailyGoalCardState();
}

class _DailyGoalCardState extends State<DailyGoalCard> {
  double? _draggedValue;

  Future<void> _saveGoal(int minutes) async {
    final current = widget.controller.dailyGoalMinutes;
    setState(() => _draggedValue = null);

    if (minutes == current) return;

    final messenger = ScaffoldMessenger.of(context);
    final saved = await widget.controller.setDailyGoal(minutes);

    if (!saved && messenger.mounted) {
      messenger.showSnackBar(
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
    final summary = widget.controller.summary;
    if (summary == null) return const SizedBox.shrink();

    final savedGoal = widget.controller.dailyGoalMinutes;
    final displayedGoal = (_draggedValue ?? savedGoal.toDouble()).round();
    final sliderValue = displayedGoal
        .clamp(DailyGoalCard.minMinutes, DailyGoalCard.maxMinutes)
        .toDouble();

    final seconds = summary.todayTimeSeconds;
    final goalMet = seconds >= displayedGoal * 60;

    return ProgressCard(
      title: 'Meta diária de estudo',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: ProgressStyle.softBlue,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '$displayedGoal min/dia',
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
                  '${seconds ~/ 60} de $displayedGoal min hoje',
                  style: ProgressStyle.strong(14),
                ),
              ),
              if (goalMet)
                const Icon(
                  Icons.check_circle_rounded,
                  color: ProgressStyle.green,
                  semanticLabel: 'Meta atingida',
                ),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedBar(
            value: seconds / (displayedGoal * 60),
            trigger: (summary, displayedGoal),
            color: goalMet ? ProgressStyle.green : ProgressStyle.blue,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                '${DailyGoalCard.minMinutes}m',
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
                    value: sliderValue,
                    min: DailyGoalCard.minMinutes.toDouble(),
                    max: DailyGoalCard.maxMinutes.toDouble(),
                    divisions:
                        (DailyGoalCard.maxMinutes - DailyGoalCard.minMinutes) ~/
                        5,
                    label: '$displayedGoal min',
                    semanticFormatterCallback: (v) => '${v.round()} minutos',
                    onChanged: (nextValue) {
                      final rounded = nextValue.round();
                      if (rounded != displayedGoal) {
                        DeviceFeedbackService.instance.selection();
                      }
                      setState(() => _draggedValue = nextValue);
                    },
                    onChangeEnd: (finalValue) => _saveGoal(finalValue.round()),
                  ),
                ),
              ),
              Text(
                '${DailyGoalCard.maxMinutes}m',
                style: ProgressStyle.text(11.5, ProgressStyle.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
