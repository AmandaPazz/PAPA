import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import '../services/auth_service.dart';
import 'home_screen.dart';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'login_screen.dart';

/// Initial onboarding / splash screen introducing the PAPA platform.
/// Plays the initial loading animation and automatically transitions to LoginScreen.
class OnboardingScreen extends StatefulWidget {
  /// Duration before automatically transitioning to the next screen.
  final Duration duration;

  /// Optional callback invoked when the initial loading finishes.
  /// Defaults to replacing the route with [LoginScreen].
  final VoidCallback? onCompleted;

  const OnboardingScreen({
    super.key,
    this.duration = const Duration(seconds: 5),
    this.onCompleted,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  // Design tokens aligned with the PAPA visual identity
  static const Color _screenBg = Color(0xFFEEF3FF);
  static const Color _outerHaloColor = Color(0xFFF6F9FF);
  static const Color _primaryBlue = Color(0xFF0047FF);
  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textMuted = Color(0xFF475569);
  static const Color _accentOrange = Color(0xFFFF4D00);
  static const Color _dotMediumBlue = Color(0xFF9FB8FF);
  static const Color _dotLightBlue = Color(0xFFCCDAFF);

  static const double _cycleDurationSeconds = 5.0;

  late final AnimationController _controller;
  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5000),
    )..repeat();

    _navigationTimer = Timer(widget.duration, _handleLoadCompleted);
  }

  void _handleLoadCompleted() {
    if (!mounted) return;
    if (widget.onCompleted != null) {
      widget.onCompleted!();
      return;
    }

    final Widget nextScreen = AuthService().isLoggedIn
        ? const HomeScreen()
        : const LoginScreen();

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (context, animation, secondaryAnimation) => nextScreen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            ),
            child: child,
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Computes the animation state for a given elapsed time in [0.0, 5.0] seconds:
  /// - 0.00s..1.55s: Idle pose (both arms down, open eyes, subtle breathing)
  /// - 1.35s..1.95s: Antenna emits an expanding signal ring
  /// - 1.55s..1.95s: Right arm raises smoothly and eyes transition to happy arcs (^ ^)
  /// - 1.95s..3.95s: Waving for 2.0 seconds with happy closed-arc eyes (^ ^)
  /// - 3.95s..4.40s: Right arm lowers and eyes open back up to the idle state
  /// - 4.40s..5.00s: Idle rest before repeating the loop
  _RobotAnimationState _computeRobotState(double elapsedSec) {
    // 1. antenna signal ring right before the robot raises its arm (1.35s..1.95s)
    double antennaSignalProgress = 0.0;
    if (elapsedSec >= 1.35 && elapsedSec <= 1.95) {
      final raw = ((elapsedSec - 1.35) / 0.60).clamp(0.0, 1.0);
      antennaSignalProgress = Curves.easeOutCubic.transform(raw);
    }

    // 2. Subtle antenna tip glow (stronger during signal emission and waving)
    final double baseAntennaPulse =
        (math.sin(elapsedSec * math.pi * 2.0) + 1.0) * 0.5;
    final bool isSignalOrWaving = elapsedSec >= 1.35 && elapsedSec <= 4.00;
    final double antennaGlow = isSignalOrWaving
        ? 0.45 + 0.55 * baseAntennaPulse
        : 0.25 * baseAntennaPulse;

    // 3. Right arm raise progress (0.0 = resting down, 1.0 = raised SVG pose)
    double armRaiseProgress = 0.0;
    if (elapsedSec >= 1.55 && elapsedSec < 1.95) {
      final raw = ((elapsedSec - 1.55) / 0.40).clamp(0.0, 1.0);
      armRaiseProgress = Curves.easeOutBack.transform(raw);
    } else if (elapsedSec >= 1.95 && elapsedSec <= 3.95) {
      armRaiseProgress = 1.0;
    } else if (elapsedSec > 3.95 && elapsedSec <= 4.40) {
      final raw = ((elapsedSec - 3.95) / 0.45).clamp(0.0, 1.0);
      armRaiseProgress = 1.0 - Curves.easeInOutCubic.transform(raw);
    }

    // 4. Eyes stay open (0.0) when idle and close into happy arcs (^ ^ = 1.0) while waving
    final double happyEyesProgress = armRaiseProgress.clamp(0.0, 1.0);

    // 5. Waving oscillation for exactly 2.0 seconds (1.95s..3.95s)
    double armWaveOffset = 0.0;
    if (elapsedSec >= 1.95 && elapsedSec <= 3.95) {
      final waveProgress = ((elapsedSec - 1.95) / 2.00).clamp(0.0, 1.0);
      final envelope = math.sin(waveProgress * math.pi);
      armWaveOffset = math.sin(waveProgress * math.pi * 6.0) * envelope;
    }

    // 6. Gentle vertical breathing on torso and head (with slight phase lag on the head)
    // while legs stay planted on the ground
    final double breathAngle =
        (elapsedSec / _cycleDurationSeconds) * math.pi * 8.0;
    final double torsoBobY = math.sin(breathAngle) * 1.6;
    final double headBobY = math.sin(breathAngle - 0.55) * 2.2;

    return _RobotAnimationState(
      happyEyesProgress: happyEyesProgress,
      antennaGlow: antennaGlow,
      antennaSignalProgress: antennaSignalProgress,
      armRaiseProgress: armRaiseProgress,
      armWaveOffset: armWaveOffset,
      torsoBobY: torsoBobY,
      headBobY: headBobY,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _screenBg,
      body: SafeArea(
        child: SizedBox(
          width: double.infinity,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final double t = _controller.value;
              final double elapsedSec = t * _cycleDurationSeconds;
              final _RobotAnimationState robotState = _computeRobotState(
                elapsedSec,
              );

              return Column(
                children: [
                  const Spacer(flex: 3),
                  _buildRobotHalo(t, robotState),
                  const SizedBox(height: 18),
                  child!,
                  const Spacer(flex: 3),
                  _buildLoadingDots(t),
                  const SizedBox(height: 44),
                ],
              );
            },
            child: _buildBrandSection(),
          ),
        ),
      ),
    );
  }

  Widget _buildRobotHalo(double t, _RobotAnimationState robotState) {
    // Subtle breathing scale on the outer soft-white ring
    final double outerScale = 1.0 + 0.032 * math.sin(t * math.pi * 4.0);

    return SizedBox(
      width: 264,
      height: 264,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.scale(
            scale: outerScale,
            child: Container(
              width: 264,
              height: 264,
              decoration: const BoxDecoration(
                color: _outerHaloColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Container(
            width: 196,
            height: 196,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Padding(
              padding: const EdgeInsets.only(left: 4),
              child: SizedBox(
                width: 112,
                height: 169,
                child: CustomPaint(
                  painter: _OnboardingRobotPainter(state: robotState),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandSection() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'PAPA',
          style: GoogleFonts.poppins(
            color: _textDark,
            fontSize: 38,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.8,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: 38,
          height: 4,
          decoration: BoxDecoration(
            color: _accentOrange,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Plataforma de Aprendizagem\npara Programação e Algoritmos',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            color: _textMuted,
            fontSize: 14,
            fontWeight: FontWeight.w400,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingDots(double t) {
    // 3 wave cycles per 5s loop so the dots travel smoothly left-to-right
    final double wavePosition = (t * 3.0) % 1.0 * 3.0;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (index) {
        double distance = (wavePosition - index).abs();
        if (distance > 1.5) {
          distance = 3.0 - distance;
        }
        final double activity = (1.0 - distance).clamp(0.0, 1.0);
        final double easedActivity = Curves.easeInOut.transform(activity);

        final Color baseColor = index == 1 ? _dotMediumBlue : _dotLightBlue;
        final Color dotColor = Color.lerp(
          baseColor,
          _primaryBlue,
          easedActivity,
        )!;
        final double dotScale = 1.0 + 0.16 * easedActivity;

        return Padding(
          padding: EdgeInsets.only(left: index == 0 ? 0 : 10),
          child: Transform.scale(
            scale: dotScale,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// Immutable snapshot of the robot animation parameters for a single frame.
class _RobotAnimationState {
  final double happyEyesProgress;
  final double antennaGlow;
  final double antennaSignalProgress;
  final double armRaiseProgress;
  final double armWaveOffset;
  final double torsoBobY;
  final double headBobY;

  const _RobotAnimationState({
    required this.happyEyesProgress,
    required this.antennaGlow,
    required this.antennaSignalProgress,
    required this.armRaiseProgress,
    required this.armWaveOffset,
    required this.torsoBobY,
    required this.headBobY,
  });

  @override
  bool operator ==(Object other) {
    return other is _RobotAnimationState &&
        other.happyEyesProgress == happyEyesProgress &&
        other.antennaGlow == antennaGlow &&
        other.antennaSignalProgress == antennaSignalProgress &&
        other.armRaiseProgress == armRaiseProgress &&
        other.armWaveOffset == armWaveOffset &&
        other.torsoBobY == torsoBobY &&
        other.headBobY == headBobY;
  }

  @override
  int get hashCode => Object.hash(
    happyEyesProgress,
    antennaGlow,
    antennaSignalProgress,
    armRaiseProgress,
    armWaveOffset,
    torsoBobY,
    headBobY,
  );
}

/// Vector painter of the PAPA robot mascot built directly from the official
/// 120x181 SVG geometry, with animated antenna signal, blinking eyes, and
/// right arm transitioning between idle and waving poses.
class _OnboardingRobotPainter extends CustomPainter {
  final _RobotAnimationState state;

  const _OnboardingRobotPainter({required this.state});

  static const double _svgWidth = 120.0;
  static const double _svgHeight = 181.0;

  static const Color _robotBlue = Color(0xFF0047F7);
  static const Color _darkNavy = Color(0xFF14213D);
  static const Color _accentOrange = Color(0xFFFA4802);
  static const Color _eyeWhite = Color(0xFFEAF0FF);

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = math.min(
      size.width / _svgWidth,
      size.height / _svgHeight,
    );
    final double offsetX = (size.width - _svgWidth * scale) / 2;
    final double offsetY = (size.height - _svgHeight * scale) / 2;

    final Paint bluePaint = Paint()..color = _robotBlue;
    final Paint darkPaint = Paint()..color = _darkNavy;
    final Paint orangePaint = Paint()..color = _accentOrange;

    canvas.save();
    canvas.translate(offsetX, offsetY);
    canvas.scale(scale);

    // Legs stay grounded while torso/arms and head/antenna bob with a slight phase offset
    _drawLegs(canvas, bluePaint);

    canvas.save();
    canvas.translate(0, state.torsoBobY);
    _drawArms(canvas, bluePaint);
    _drawTorso(canvas, darkPaint, orangePaint);
    canvas.restore();

    canvas.save();
    canvas.translate(0, state.headBobY);
    _drawAntenna(canvas, darkPaint, orangePaint);
    _drawHead(canvas, bluePaint, darkPaint);
    canvas.restore();

    canvas.restore();
  }

  void _drawLegs(Canvas canvas, Paint bluePaint) {
    canvas.drawRRect(
      RRect.fromLTRBR(
        30.1369,
        156.8,
        45.5369,
        180.6,
        const Radius.circular(7.7),
      ),
      bluePaint,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        65.1369,
        156.8,
        80.5369,
        180.6,
        const Radius.circular(7.7),
      ),
      bluePaint,
    );
  }

  void _drawArms(Canvas canvas, Paint bluePaint) {
    final Paint armPaint = Paint()
      ..color = _robotBlue
      ..strokeWidth = 11.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Left arm curving down along the torso
    final Path leftArm = Path()
      ..moveTo(21.7369, 106.4)
      ..cubicTo(7.73688, 114.8, 2.13688, 134.4, 7.73688, 149.8);
    canvas.drawPath(leftArm, armPaint);

    // Right arm: interpolates smoothly between resting down (0.0) and raised SVG pose (1.0)
    final double p = state.armRaiseProgress;
    final double clampedP = p.clamp(0.0, 1.0);
    // Outward arc during shoulder rotation so the arm swings around the torso
    final double swingOutX = 6.5 * math.sin(clampedP * math.pi);

    // Resting down control points (exact horizontal mirror of the left arm around x = 55.3369)
    const Offset downC1 = Offset(102.9369, 114.8);
    const Offset downC2 = Offset(108.5369, 134.4);
    const Offset downEnd = Offset(102.9369, 149.8);

    // Raised SVG control points, modulated by the 2-second waving motion
    final double waveX = 5.2 * state.armWaveOffset;
    final double waveY = 2.0 * state.armWaveOffset;
    final Offset upC1 = Offset(107.137 + waveX * 0.35, 98.0);
    final Offset upC2 = Offset(114.137 + waveX * 0.75, 79.8 + waveY * 0.5);
    final Offset upEnd = Offset(111.337 + waveX, 63.0 + waveY);
    final Offset upHandCenter = Offset(111.337 + waveX, 60.2 + waveY);

    final Offset c1 =
        Offset.lerp(downC1, upC1, p)! + Offset(swingOutX * 0.5, 0);
    final Offset c2 = Offset.lerp(downC2, upC2, p)! + Offset(swingOutX, 0);
    final Offset endPos =
        Offset.lerp(downEnd, upEnd, p)! + Offset(swingOutX, 0);
    final Offset handCenter =
        Offset.lerp(downEnd, upHandCenter, p)! + Offset(swingOutX, 0);

    final Path rightArm = Path()
      ..moveTo(88.9369, 106.4)
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, endPos.dx, endPos.dy);
    canvas.drawPath(rightArm, armPaint);

    // Hand ball scales smoothly from the stroke cap radius (5.6) to the raised SVG hand radius (8.4)
    final double handRadius = lerpDouble(5.6, 8.4, clampedP)!;
    canvas.drawCircle(handCenter, handRadius, bluePaint);
  }

  void _drawTorso(Canvas canvas, Paint darkPaint, Paint orangePaint) {
    canvas.drawRRect(
      RRect.fromLTRBR(
        16.1369,
        93.8,
        94.5369,
        163.8,
        const Radius.circular(22.4),
      ),
      darkPaint,
    );
    // Static central orange circle on the torso (no glow/pulse)
    canvas.drawCircle(const Offset(55.3369, 128.8), 15.4, orangePaint);
  }

  void _drawAntenna(Canvas canvas, Paint darkPaint, Paint orangePaint) {
    const Offset tipCenter = Offset(55.3369, 7.0);

    // Antenna stem
    canvas.drawRRect(
      RRect.fromLTRBR(53.2369, 11.2, 57.4369, 25.2, const Radius.circular(2.1)),
      darkPaint,
    );

    // Subtle soft glow behind the antenna ball
    if (state.antennaGlow > 0.01) {
      canvas.drawCircle(
        tipCenter,
        7.0 + 4.2 * state.antennaGlow,
        Paint()
          ..color = _accentOrange.withValues(
            alpha: (0.28 * state.antennaGlow).clamp(0.0, 1.0),
          ),
      );
    }

    // Expanding signal ring emitted right before raising the arm to wave
    if (state.antennaSignalProgress > 0.0 &&
        state.antennaSignalProgress < 1.0) {
      final double p = state.antennaSignalProgress;
      final double ringRadius = lerpDouble(7.5, 19.5, p)!;
      final double ringAlpha = (1.0 - p).clamp(0.0, 1.0) * 0.75;

      canvas.drawCircle(
        tipCenter,
        ringRadius,
        Paint()
          ..color = _accentOrange.withValues(alpha: ringAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = lerpDouble(2.4, 0.9, p)!,
      );
    }

    // Main orange antenna ball
    canvas.drawCircle(tipCenter, 7.0, orangePaint);
  }

  void _drawHead(Canvas canvas, Paint bluePaint, Paint darkPaint) {
    // Side ears
    canvas.drawRRect(
      RRect.fromLTRBR(9.1369, 42.0, 16.8369, 61.6, const Radius.circular(3.85)),
      darkPaint,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        93.8369,
        42.0,
        101.537,
        61.6,
        const Radius.circular(3.85),
      ),
      darkPaint,
    );

    // Rounded blue head
    canvas.drawRRect(
      RRect.fromLTRBR(
        16.1369,
        23.8,
        94.5369,
        82.6,
        const Radius.circular(19.6),
      ),
      bluePaint,
    );

    // Dark visor
    canvas.drawRRect(
      RRect.fromLTRBR(
        24.5369,
        33.6,
        86.1369,
        64.4,
        const Radius.circular(11.2),
      ),
      darkPaint,
    );

    // Eyes: open round eyes when idle (happyEyesProgress == 0.0),
    // closing into happy curved arcs (^ ^) when waving (happyEyesProgress == 1.0)
    final double happyT = state.happyEyesProgress;
    if (happyT < 0.35) {
      // Open round/pill eyes during idle, vertically squishing as they transition to ^ ^
      final double openFactor = (1.0 - (happyT / 0.35)).clamp(0.18, 1.0);
      final double eyeWidth = 8.4;
      final double eyeHeight = 8.4 * openFactor;
      final Paint eyeFillPaint = Paint()..color = _eyeWhite;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: const Offset(39.9369, 46.5),
            width: eyeWidth,
            height: eyeHeight,
          ),
          Radius.circular(eyeHeight * 0.5),
        ),
        eyeFillPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: const Offset(70.7369, 46.5),
            width: eyeWidth,
            height: eyeHeight,
          ),
          Radius.circular(eyeHeight * 0.5),
        ),
        eyeFillPaint,
      );
    } else {
      // Happy closed-arc eyes (^ ^) during the wave
      final double arcProgress = ((happyT - 0.35) / 0.65).clamp(0.0, 1.0);
      final double controlY = lerpDouble(48.3, 43.4, arcProgress)!;
      final Paint eyeStrokePaint = Paint()
        ..color = _eyeWhite
        ..strokeWidth = 3.15
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      final Path leftEye = Path()
        ..moveTo(35.0369, 48.3)
        ..cubicTo(37.1369, controlY, 42.7369, controlY, 44.8369, 48.3);
      canvas.drawPath(leftEye, eyeStrokePaint);

      final Path rightEye = Path()
        ..moveTo(65.8369, 48.3)
        ..cubicTo(67.9369, controlY, 73.5369, controlY, 75.6369, 48.3);
      canvas.drawPath(rightEye, eyeStrokePaint);
    }

    // Orange smile
    final Path smile = Path()
      ..moveTo(46.9369, 53.9)
      ..cubicTo(50.4369, 57.4, 60.2369, 57.4, 63.7369, 53.9);
    canvas.drawPath(
      smile,
      Paint()
        ..color = _accentOrange
        ..strokeWidth = 3.15
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _OnboardingRobotPainter oldDelegate) {
    return oldDelegate.state != state;
  }
}
