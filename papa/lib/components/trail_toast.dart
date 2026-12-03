import 'package:flutter/material.dart';

import 'progress_style.dart';
import 'trail_style.dart';

OverlayEntry? _activeToastEntry;

/// Displays [message] in a self-dismissing top floating toast.
/// Any previous toast is immediately replaced.
void showTrailToast(
  BuildContext context,
  String message, {
  IconData icon = Icons.lock_rounded,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  if (_activeToastEntry?.mounted ?? false) _activeToastEntry!.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => TrailToast(
      message: message,
      icon: icon,
      onDone: () {
        if (entry.mounted) entry.remove();
        if (_activeToastEntry == entry) _activeToastEntry = null;
      },
    ),
  );
  _activeToastEntry = entry;
  overlay.insert(entry);
}

/// Rounded top toast: slides in, remains for [visible], and fades out.
/// Respects reduced-motion accessibility settings.
class TrailToast extends StatefulWidget {
  final String message;
  final IconData icon;
  final Duration visible;
  final VoidCallback onDone;

  const TrailToast({
    super.key,
    required this.message,
    required this.onDone,
    this.icon = Icons.lock_rounded,
    this.visible = const Duration(milliseconds: 2400),
  });

  @override
  State<TrailToast> createState() => _TrailToastState();
}

class _TrailToastState extends State<TrailToast>
    with SingleTickerProviderStateMixin {
  static const _transitionDuration = Duration(milliseconds: 220);

  // Single controller drives enter, hold, and exit without a separate Timer
  late final _controller = AnimationController(
    vsync: this,
    duration: _transitionDuration * 2 + widget.visible,
  );

  late final double _enterFraction =
      _transitionDuration.inMilliseconds /
      _controller.duration!.inMilliseconds;

  @override
  void initState() {
    super.initState();
    // Even under reduced motion, the animation clock schedules dismissal
    _controller.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Visibility factor: 0 off-screen, 1 fully visible.
  double _visibilityAt(double t) {
    if (t < _enterFraction) {
      return Curves.easeOutCubic.transform(t / _enterFraction);
    }
    if (t > 1 - _enterFraction) return (1 - t) / _enterFraction;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: ProgressStyle.dark,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: ProgressStyle.dark.withValues(alpha: 0.18),
            offset: const Offset(0, 6),
            blurRadius: 16,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: const BoxDecoration(
                color: TrailStyle.accent,
                shape: BoxShape.circle,
              ),
              child: Icon(widget.icon, size: 18, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                widget.message,
                style: ProgressStyle.strong(13.5, Colors.white),
              ),
            ),
          ],
        ),
      ),
    );

    return Positioned(
      left: 16,
      right: 16,
      top: MediaQuery.paddingOf(context).top + 12,
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          liveRegion: true,
          child: disableAnimations
              ? card
              : AnimatedBuilder(
                  animation: _controller,
                  child: card,
                  builder: (_, child) {
                    final progress = _visibilityAt(_controller.value);
                    return Opacity(
                      opacity: progress.clamp(0, 1),
                      child: Transform.translate(
                        offset: Offset(0, -24 * (1 - progress)),
                        child: child,
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
