import 'dart:math';

import 'package:flutter/material.dart';

/// Animates from 0 to 1 when first appearing on screen and replays whenever
/// [trigger] changes (e.g., a new summary after finishing a quiz).
///
/// Waits until actually visible: skips animation inside hidden tabs, off-route
/// screens, or below the viewport fold. Jumps straight to 1 when reduced motion
/// is enabled.
class Reveal extends StatefulWidget {
  /// Value whose change restarts the reveal animation.
  final Object? trigger;

  /// Whether to wait until entering the visible scroll viewport. Disable when
  /// content at progress 0 has zero size and a shrinking list stops scrolling.
  final bool waitUntilSeen;
  final Duration duration;
  final Curve curve;
  final Widget Function(BuildContext context, double t) builder;

  const Reveal({
    super.key,
    this.trigger,
    this.waitUntilSeen = true,
    this.duration = const Duration(milliseconds: 900),
    this.curve = Curves.easeOutCubic,
    required this.builder,
  });

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  // Buffer below viewport: a shrinking card above can pull cards upward
  // without scrolling, so they should not stay stuck at zero.
  static const _viewportBuffer = 160.0;

  late final _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late var _animation = CurvedAnimation(
    parent: _controller,
    curve: widget.curve,
  );
  ScrollPosition? _scrollPosition;
  bool _pending = true;
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _scrollPosition) {
      _scrollPosition?.removeListener(_tryStart);
      _scrollPosition = position?..addListener(_tryStart);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _pending = false;
      _controller.value = 1;
    }
    _scheduleCheck();
  }

  @override
  void didUpdateWidget(Reveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (widget.curve != oldWidget.curve) {
      _animation.dispose();
      _animation = CurvedAnimation(parent: _controller, curve: widget.curve);
    }
    if (widget.trigger != oldWidget.trigger &&
        !MediaQuery.disableAnimationsOf(context)) {
      _pending = true;
      _controller.value = 0;
    }
    _scheduleCheck();
  }

  void _scheduleCheck() {
    if (!_pending) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryStart());
  }

  void _tryStart() {
    if (!mounted || !_pending || !_visible) return;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    final top = renderObject.localToGlobal(Offset.zero).dy;
    if (widget.waitUntilSeen &&
        top > MediaQuery.sizeOf(context).height + _viewportBuffer) {
      return;
    }
    _pending = false;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _scrollPosition?.removeListener(_tryStart);
    _animation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animation,
    builder: (context, _) => widget.builder(context, _animation.value),
  );
}

/// Card that fades in and slides up with staggered delay based on [index].
class RevealCard extends StatelessWidget {
  final int index;
  final Widget child;

  const RevealCard({super.key, this.index = 0, required this.child});

  @override
  Widget build(BuildContext context) {
    final delayMs = min(index, 6) * 70;
    final totalMs = 350 + delayMs;
    return Reveal(
      waitUntilSeen: false,
      duration: Duration(milliseconds: totalMs),
      curve: Interval(delayMs / totalMs, 1, curve: Curves.easeOutCubic),
      builder: (_, t) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - t)),
          child: child,
        ),
      ),
    );
  }
}

/// Animated counter from 0 to [value]; [format] turns the value into text.
class CountUp extends StatelessWidget {
  final double value;
  final Object? trigger;
  final String Function(double value) format;
  final TextStyle style;

  const CountUp({
    super.key,
    required this.value,
    required this.trigger,
    required this.format,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    // Screen readers announce only the final value
    return Semantics(
      label: format(value),
      excludeSemantics: true,
      child: Reveal(
        trigger: trigger,
        builder: (_, t) => Text(format(value * t), style: style),
      ),
    );
  }
}
