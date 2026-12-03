import 'package:flutter/material.dart';

import 'lab_widgets.dart';
import 'progress_style.dart';
import 'trail_style.dart';

/// Playback bar: speed selector, Reset, Play/Pause, and Step forward, plus a
/// status line (current step and operation count) and any runtime error.
class LabPlayerControls extends StatelessWidget {
  final bool playing;
  final bool finished;
  final double speed;
  final String status;
  final String? error;
  final VoidCallback? onPlay;
  final VoidCallback? onStep;
  final VoidCallback? onReset;
  final ValueChanged<double> onSpeed;

  const LabPlayerControls({
    super.key,
    required this.playing,
    required this.finished,
    required this.speed,
    required this.status,
    required this.onPlay,
    required this.onStep,
    required this.onReset,
    required this.onSpeed,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final compactLandscape = MediaQuery.sizeOf(context).height < 450;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: ProgressStyle.dark.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                compactLandscape ? 4 : 8,
                16,
                compactLandscape ? 4 : 8,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    container: true,
                    liveRegion: true,
                    child: error == null
                        ? Text(
                            status,
                            maxLines: compactLandscape ? 1 : 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: ProgressStyle.strong(
                              12.5,
                              ProgressStyle.body,
                            ),
                          )
                        : Text(
                            error!,
                            maxLines: compactLandscape ? 1 : 3,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: ProgressStyle.strong(
                              12.5,
                              ProgressStyle.red,
                            ),
                          ),
                  ),
                  SizedBox(height: compactLandscape ? 4 : 8),
                  Row(
                    children: [
                      // Speed pills shrink if space is tight; action buttons stay fixed.
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              for (final v in const [0.5, 1.0, 2.0]) ...[
                                LabPillButton(
                                  label: '${v == 0.5 ? '0,5' : v.round()}x',
                                  selected: speed == v,
                                  onPressed: () => onSpeed(v),
                                ),
                                const SizedBox(width: 4),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      LabIconButton(
                        icon: Icons.replay_rounded,
                        tooltip: 'Reiniciar',
                        onPressed: onReset,
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 52,
                        height: 52,
                        child: FilledButton(
                          onPressed: onPlay,
                          style: FilledButton.styleFrom(
                            backgroundColor: TrailStyle.accent,
                            shape: const CircleBorder(),
                            padding: EdgeInsets.zero,
                          ),
                          child: Icon(
                            playing
                                ? Icons.pause_rounded
                                : finished
                                ? Icons.replay_rounded
                                : Icons.play_arrow_rounded,
                            size: 30,
                            semanticLabel: playing ? 'Pausar' : 'Tocar',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      LabIconButton(
                        icon: Icons.skip_next_rounded,
                        tooltip: 'Próximo passo',
                        onPressed: onStep,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
