import 'dart:math' as math;
import 'dart:ui' show PathMetric, lerpDouble;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'login_screen.dart';

/// Data model for each step in the initial onboarding flow.
class _OnboardingStepData {
  final String title;
  final String description;
  final String buttonLabel;
  final bool showButtonArrow;
  final List<double> dotOpacities;

  const _OnboardingStepData({
    required this.title,
    required this.description,
    required this.buttonLabel,
    required this.showButtonArrow,
    required this.dotOpacities,
  });
}

/// Three-step interactive onboarding screen introducing the PAPA platform.
/// - Step 1 keeps the animated waving robot mascot.
/// - Steps 2 and 3 render their static SVG poses and floating illustrations
///   so animations can be added incrementally step by step.
class OnboardingScreen extends StatefulWidget {
  /// Optional callback invoked when the user finishes the third step.
  /// Defaults to navigating to [LoginScreen].
  final VoidCallback? onCompleted;

  const OnboardingScreen({
    super.key,
    this.onCompleted,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  // Exact design tokens from the 360x800 onboarding Figma SVGs
  static const Color _screenBg = Color(0xFFEAF0FF);
  static const Color _primaryBlue = Color(0xFF0047F7);
  static const Color _textDark = Color(0xFF14213D);
  static const Color _accentOrange = Color(0xFFFA4802);

  static const double _cycleDurationSeconds = 5.0;

  static const List<_OnboardingStepData> _steps = [
    _OnboardingStepData(
      title: 'PAPA',
      description:
          'Plataforma de Aprendizagem\npara Programação e Algoritmos',
      buttonLabel: 'Continuar',
      showButtonArrow: true,
      dotOpacities: [1.0, 0.35, 0.15],
    ),
    _OnboardingStepData(
      title: 'Problemas Guiados',
      description:
          'Explore desafios clássicos de programação\ndivididos em etapas claras para você\ndominar cada conceito lógico.',
      buttonLabel: 'Continuar',
      showButtonArrow: true,
      dotOpacities: [0.35, 1.0, 0.15],
    ),
    _OnboardingStepData(
      title: 'Pratique com Quizzes',
      description:
          'Valide cada passo do seu raciocínio com\nperguntas rápidas, receba feedback imediato\ne acompanhe seu progresso diário.',
      buttonLabel: 'Vamos Começar',
      showButtonArrow: false,
      dotOpacities: [0.15, 0.35, 1.0],
    ),
  ];

  late final AnimationController _controller;
  int _currentStep = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleContinuePressed() {
    if (_currentStep < _steps.length - 1) {
      setState(() {
        _currentStep += 1;
      });
      return;
    }

    if (widget.onCompleted != null) {
      widget.onCompleted!();
      return;
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, animation, secondaryAnimation) =>
            const LoginScreen(),
      ),
    );
  }

  /// Computes the animation state for Step 1 in [0.0, 5.0] seconds:
  /// - 0.00s..1.55s: Idle pose (both arms down, open eyes, subtle breathing)
  /// - 1.35s..1.95s: Antenna emits an expanding signal ring
  /// - 1.55s..1.95s: Right arm raises smoothly and eyes transition to happy arcs (^ ^)
  /// - 1.95s..3.95s: Waving for 2.0 seconds with happy closed-arc eyes (^ ^)
  /// - 3.95s..4.40s: Right arm lowers and eyes open back up to the idle state
  /// - 4.40s..5.00s: Idle rest before repeating the loop
  _RobotAnimationState _computeRobotState(double elapsedSec) {
    // 1. Antenna signal ring right before the robot raises its arm (1.35s..1.95s)
    double antennaSignalProgress = 0.0;
    if (elapsedSec >= 1.35 && elapsedSec <= 1.95) {
      final double raw = ((elapsedSec - 1.35) / 0.60).clamp(0.0, 1.0);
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
      final double raw = ((elapsedSec - 1.55) / 0.40).clamp(0.0, 1.0);
      armRaiseProgress = Curves.easeOutBack.transform(raw);
    } else if (elapsedSec >= 1.95 && elapsedSec <= 3.95) {
      armRaiseProgress = 1.0;
    } else if (elapsedSec > 3.95 && elapsedSec <= 4.40) {
      final double raw = ((elapsedSec - 3.95) / 0.45).clamp(0.0, 1.0);
      armRaiseProgress = 1.0 - Curves.easeInOutCubic.transform(raw);
    }

    // 4. Eyes stay open (0.0) when idle and close into happy arcs (^ ^ = 1.0) while waving
    final double happyEyesProgress = armRaiseProgress.clamp(0.0, 1.0);

    // 5. Waving oscillation for 2.0 seconds (1.95s..3.95s)
    double armWaveOffset = 0.0;
    if (elapsedSec >= 1.95 && elapsedSec <= 3.95) {
      final double waveProgress = ((elapsedSec - 1.95) / 2.00).clamp(0.0, 1.0);
      final double envelope = math.sin(waveProgress * math.pi);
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
    final _OnboardingStepData stepData = _steps[_currentStep];

    return Scaffold(
      backgroundColor: _screenBg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  const Spacer(flex: 4),
                  _buildHeroIllustration(),
                  const SizedBox(height: 16),
                  _buildTextSection(stepData),
                  const Spacer(flex: 3),
                  _buildPaginationDots(stepData.dotOpacities),
                  const SizedBox(height: 32),
                  _buildContinueButton(stepData),
                  const SizedBox(height: 39),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroIllustration() {
    if (_currentStep == 0) {
      return AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final double t = _controller.value;
          final double elapsedSec = t * _cycleDurationSeconds;
          final _RobotAnimationState robotState = _computeRobotState(
            elapsedSec,
          );
          final double outerScale = 1.0 + 0.032 * math.sin(t * math.pi * 4.0);

          return _buildCircleFrame(
            outerScale: outerScale,
            child: CustomPaint(
              size: const Size(192, 192),
              painter: _OnboardingStep1RobotPainter(state: robotState),
            ),
          );
        },
      );
    }

    if (_currentStep == 1) {
      return _buildCircleFrame(
        outerScale: 1.0,
        child: const CustomPaint(
          size: Size(192, 192),
          painter: _OnboardingStep2StaticPainter(),
        ),
      );
    }

    return _buildCircleFrame(
      outerScale: 1.0,
      child: const CustomPaint(
        size: Size(192, 192),
        painter: _OnboardingStep3StaticPainter(),
      ),
    );
  }

  Widget _buildCircleFrame({
    required double outerScale,
    required Widget child,
  }) {
    return SizedBox(
      width: 260,
      height: 260,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.scale(
            scale: outerScale,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.6),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Container(
            width: 192,
            height: 192,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.9),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: SizedBox(
              width: 192,
              height: 192,
              child: child,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextSection(_OnboardingStepData stepData) {
    final bool isFirstStep = _currentStep == 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          stepData.title,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            color: _textDark,
            fontSize: isFirstStep ? 42 : 28,
            fontWeight: FontWeight.w800,
            letterSpacing: isFirstStep ? 0.5 : -0.3,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: _accentOrange,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 66,
          child: Text(
            stepData.description,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: _textDark.withValues(alpha: 0.85),
              fontSize: 14,
              fontWeight: FontWeight.w400,
              height: 1.43,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaginationDots(List<double> opacities) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(opacities.length, (index) {
        return GestureDetector(
          onTap: () {
            setState(() {
              _currentStep = index;
            });
          },
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: EdgeInsets.only(left: index == 0 ? 0 : 8),
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: _primaryBlue.withValues(alpha: opacities[index]),
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildContinueButton(_OnboardingStepData stepData) {
    return SizedBox(
      width: 240,
      height: 48,
      child: ElevatedButton(
        onPressed: _handleContinuePressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              stepData.buttonLabel,
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 1.0,
              ),
            ),
            if (stepData.showButtonArrow) ...[
              const SizedBox(width: 8),
              const SizedBox(
                width: 16,
                height: 16,
                child: CustomPaint(
                  painter: _ButtonArrowPainter(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Draws the exact right arrow icon from the 360x800 onboarding button SVG.
class _ButtonArrowPainter extends CustomPainter {
  const _ButtonArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final double cy = size.height / 2;
    canvas.drawLine(Offset(1, cy), Offset(15, cy), paint);

    final Path head = Path()
      ..moveTo(9.3, cy - 5.7)
      ..lineTo(15, cy)
      ..lineTo(9.3, cy + 5.7);
    canvas.drawPath(head, paint);
  }

  @override
  bool shouldRepaint(covariant _ButtonArrowPainter oldDelegate) => false;
}

/// Immutable snapshot of the Step 1 robot animation parameters for a single frame.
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

/// Shared helper methods for drawing the original PAPA robot parts in the
/// 360x800 SVG coordinate space.
class _RobotSvgGeometry {
  static const Color robotBlue = Color(0xFF0047F7);
  static const Color darkNavy = Color(0xFF14213D);
  static const Color accentOrange = Color(0xFFFA4802);
  static const Color softBlueBg = Color(0xFFEAF0FF);

  static void drawLegs(Canvas canvas, Paint bluePaint) {
    canvas.drawRRect(
      RRect.fromLTRBR(
        152.546,
        365.8,
        167.946,
        389.6,
        const Radius.circular(7.7),
      ),
      bluePaint,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        187.546,
        365.8,
        202.946,
        389.6,
        const Radius.circular(7.7),
      ),
      bluePaint,
    );
  }

  static void drawTorso(Canvas canvas, Paint darkPaint, Paint orangePaint) {
    canvas.drawRRect(
      RRect.fromLTRBR(
        138.546,
        302.8,
        216.946,
        372.8,
        const Radius.circular(22.4),
      ),
      darkPaint,
    );
    canvas.drawCircle(const Offset(177.746, 337.8), 15.4, orangePaint);
  }

  static void drawStaticAntenna(
    Canvas canvas,
    Paint darkPaint,
    Paint orangePaint, {
    bool drawSignalWaves = false,
  }) {
    canvas.drawRRect(
      RRect.fromLTRBR(
        175.646,
        220.2,
        179.846,
        234.2,
        const Radius.circular(2.1),
      ),
      darkPaint,
    );
    canvas.drawCircle(const Offset(177.746, 216.0), 7.0, orangePaint);

    if (drawSignalWaves) {
      final Paint wavePaint = Paint()
        ..color = accentOrange
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      final Path leftWave = Path()
        ..moveTo(164.0, 210.0)
        ..cubicTo(161.0, 213.0, 161.0, 219.0, 164.0, 222.0);
      canvas.drawPath(leftWave, wavePaint);

      final Path rightWave = Path()
        ..moveTo(191.5, 210.0)
        ..cubicTo(194.5, 213.0, 194.5, 219.0, 191.5, 222.0);
      canvas.drawPath(rightWave, wavePaint);
    }
  }

  static void drawOriginalHeadAndFace(
    Canvas canvas,
    Paint bluePaint,
    Paint darkPaint, {
    double happyEyesProgress = 1.0,
  }) {
    // Side ears
    canvas.drawRRect(
      RRect.fromLTRBR(
        131.546,
        251.0,
        139.246,
        270.6,
        const Radius.circular(3.85),
      ),
      darkPaint,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        216.246,
        251.0,
        223.946,
        270.6,
        const Radius.circular(3.85),
      ),
      darkPaint,
    );

    // Rounded blue head
    canvas.drawRRect(
      RRect.fromLTRBR(
        138.546,
        232.8,
        216.946,
        291.6,
        const Radius.circular(19.6),
      ),
      bluePaint,
    );

    // Dark navy visor
    canvas.drawRRect(
      RRect.fromLTRBR(
        146.946,
        242.6,
        208.546,
        273.4,
        const Radius.circular(11.2),
      ),
      darkPaint,
    );

    // Eyes: open round eyes when happyEyesProgress < 0.35, happy ^ ^ arcs otherwise
    if (happyEyesProgress < 0.35) {
      final double openFactor =
          (1.0 - (happyEyesProgress / 0.35)).clamp(0.18, 1.0);
      const double eyeWidth = 8.4;
      final double eyeHeight = 8.4 * openFactor;
      final Paint eyeFillPaint = Paint()..color = softBlueBg;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: const Offset(162.346, 255.5),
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
            center: const Offset(193.146, 255.5),
            width: eyeWidth,
            height: eyeHeight,
          ),
          Radius.circular(eyeHeight * 0.5),
        ),
        eyeFillPaint,
      );
    } else {
      final double arcProgress =
          ((happyEyesProgress - 0.35) / 0.65).clamp(0.0, 1.0);
      final double controlY = lerpDouble(257.3, 252.4, arcProgress)!;
      final Paint eyeStrokePaint = Paint()
        ..color = softBlueBg
        ..strokeWidth = 3.15
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      final Path leftEye = Path()
        ..moveTo(157.446, 257.3)
        ..cubicTo(159.546, controlY, 165.146, controlY, 167.246, 257.3);
      canvas.drawPath(leftEye, eyeStrokePaint);

      final Path rightEye = Path()
        ..moveTo(188.246, 257.3)
        ..cubicTo(190.346, controlY, 195.946, controlY, 198.046, 257.3);
      canvas.drawPath(rightEye, eyeStrokePaint);
    }

    // Orange smile
    final Path smile = Path()
      ..moveTo(169.346, 262.9)
      ..cubicTo(172.846, 266.4, 182.646, 266.4, 186.146, 262.9);
    canvas.drawPath(
      smile,
      Paint()
        ..color = accentOrange
        ..strokeWidth = 3.15
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
  }
}

/// Step 1 animated robot painter (waving cycle + torso/head breathing + antenna signal).
class _OnboardingStep1RobotPainter extends CustomPainter {
  final _RobotAnimationState state;

  const _OnboardingStep1RobotPainter({required this.state});

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = math.min(size.width / 192.0, size.height / 192.0);

    final Paint bluePaint = Paint()..color = _RobotSvgGeometry.robotBlue;
    final Paint darkPaint = Paint()..color = _RobotSvgGeometry.darkNavy;
    final Paint orangePaint = Paint()..color = _RobotSvgGeometry.accentOrange;

    canvas.save();
    canvas.scale(scale);
    // Map the 192x192 inner circle directly from the 360x800 SVG space (cx=180, cy=300, r=96)
    canvas.translate(-84.0, -204.0);

    // Grounded legs
    _RobotSvgGeometry.drawLegs(canvas, bluePaint);

    // Torso and arms with vertical breathing
    canvas.save();
    canvas.translate(0, state.torsoBobY);
    _drawAnimatedArms(canvas, bluePaint);
    _RobotSvgGeometry.drawTorso(canvas, darkPaint, orangePaint);
    canvas.restore();

    // Head and antenna with slightly lagged vertical breathing
    canvas.save();
    canvas.translate(0, state.headBobY);
    _drawAnimatedAntenna(canvas, darkPaint, orangePaint);
    _RobotSvgGeometry.drawOriginalHeadAndFace(
      canvas,
      bluePaint,
      darkPaint,
      happyEyesProgress: state.happyEyesProgress,
    );
    canvas.restore();

    canvas.restore();
  }

  void _drawAnimatedArms(Canvas canvas, Paint bluePaint) {
    final Paint armPaint = Paint()
      ..color = _RobotSvgGeometry.robotBlue
      ..strokeWidth = 11.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Left arm curving down along the torso
    final Path leftArm = Path()
      ..moveTo(144.146, 315.4)
      ..cubicTo(130.146, 323.8, 124.546, 343.4, 130.146, 358.8);
    canvas.drawPath(leftArm, armPaint);

    // Right arm interpolating between resting down (0.0) and raised waving pose (1.0)
    final double p = state.armRaiseProgress;
    final double clampedP = p.clamp(0.0, 1.0);
    final double swingOutX = 6.5 * math.sin(clampedP * math.pi);

    const Offset downC1 = Offset(225.346, 323.8);
    const Offset downC2 = Offset(230.946, 343.4);
    const Offset downEnd = Offset(225.346, 358.8);

    final double waveX = 5.2 * state.armWaveOffset;
    final double waveY = 2.0 * state.armWaveOffset;
    final Offset upC1 = Offset(229.546 + waveX * 0.35, 307.0);
    final Offset upC2 = Offset(236.546 + waveX * 0.75, 288.8 + waveY * 0.5);
    final Offset upEnd = Offset(233.746 + waveX, 272.0 + waveY);
    final Offset upHandCenter = Offset(233.746 + waveX, 269.2 + waveY);

    final Offset c1 =
        Offset.lerp(downC1, upC1, p)! + Offset(swingOutX * 0.5, 0);
    final Offset c2 = Offset.lerp(downC2, upC2, p)! + Offset(swingOutX, 0);
    final Offset endPos =
        Offset.lerp(downEnd, upEnd, p)! + Offset(swingOutX, 0);
    final Offset handCenter =
        Offset.lerp(downEnd, upHandCenter, p)! + Offset(swingOutX, 0);

    final Path rightArm = Path()
      ..moveTo(211.346, 315.4)
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, endPos.dx, endPos.dy);
    canvas.drawPath(rightArm, armPaint);

    final double handRadius = lerpDouble(5.6, 8.4, clampedP)!;
    canvas.drawCircle(handCenter, handRadius, bluePaint);
  }

  void _drawAnimatedAntenna(
    Canvas canvas,
    Paint darkPaint,
    Paint orangePaint,
  ) {
    const Offset tipCenter = Offset(177.746, 216.0);

    canvas.drawRRect(
      RRect.fromLTRBR(
        175.646,
        220.2,
        179.846,
        234.2,
        const Radius.circular(2.1),
      ),
      darkPaint,
    );

    if (state.antennaGlow > 0.01) {
      canvas.drawCircle(
        tipCenter,
        7.0 + 4.2 * state.antennaGlow,
        Paint()
          ..color = _RobotSvgGeometry.accentOrange.withValues(
            alpha: (0.28 * state.antennaGlow).clamp(0.0, 1.0),
          ),
      );
    }

    if (state.antennaSignalProgress > 0.0 &&
        state.antennaSignalProgress < 1.0) {
      final double p = state.antennaSignalProgress;
      final double ringRadius = lerpDouble(7.5, 19.5, p)!;
      final double ringAlpha = (1.0 - p).clamp(0.0, 1.0) * 0.75;

      canvas.drawCircle(
        tipCenter,
        ringRadius,
        Paint()
          ..color = _RobotSvgGeometry.accentOrange.withValues(alpha: ringAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = lerpDouble(2.4, 0.9, p)!,
      );
    }

    canvas.drawCircle(tipCenter, 7.0, orangePaint);
  }

  @override
  bool shouldRepaint(covariant _OnboardingStep1RobotPainter oldDelegate) {
    return oldDelegate.state != state;
  }
}

/// Step 2 static painter matching `onboarding2.svg`:
/// Original robot shifted slightly left, pointing towards the 3 guided step badges (1 -> 2 -> 3).
class _OnboardingStep2StaticPainter extends CustomPainter {
  const _OnboardingStep2StaticPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = math.min(size.width / 192.0, size.height / 192.0);

    final Paint bluePaint = Paint()..color = _RobotSvgGeometry.robotBlue;
    final Paint darkPaint = Paint()..color = _RobotSvgGeometry.darkNavy;
    final Paint orangePaint = Paint()..color = _RobotSvgGeometry.accentOrange;

    canvas.save();
    canvas.scale(scale);
    canvas.translate(-84.0, -204.0);

    // 1. Robot Mascot shifted -14px left
    canvas.save();
    canvas.translate(-14.0, 0.0);

    _RobotSvgGeometry.drawLegs(canvas, bluePaint);

    final Paint armPaint = Paint()
      ..color = _RobotSvgGeometry.robotBlue
      ..strokeWidth = 11.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Left arm relaxed down
    final Path leftArm = Path()
      ..moveTo(144.146, 315.4)
      ..cubicTo(130.146, 323.8, 124.546, 343.4, 130.146, 358.8);
    canvas.drawPath(leftArm, armPaint);

    // Right arm pointing towards the floating steps
    final Path rightArm = Path()
      ..moveTo(211.346, 318.0)
      ..cubicTo(223.5, 314.0, 233.5, 304.0, 241.5, 292.0);
    canvas.drawPath(rightArm, armPaint);
    canvas.drawCircle(const Offset(242.5, 291.0), 8.4, bluePaint);

    _RobotSvgGeometry.drawTorso(canvas, darkPaint, orangePaint);
    _RobotSvgGeometry.drawStaticAntenna(canvas, darkPaint, orangePaint);
    _RobotSvgGeometry.drawOriginalHeadAndFace(canvas, bluePaint, darkPaint);

    canvas.restore();

    // 2. Floating Guided Steps (1 -> 2 -> 3)
    _drawDashedConnector(canvas);

    _drawStepBadge(
      canvas,
      rect: const Rect.fromLTWH(234, 232, 28, 28),
      fillColor: _RobotSvgGeometry.accentOrange,
      label: '1',
      textColor: Colors.white,
    );
    _drawStepBadge(
      canvas,
      rect: const Rect.fromLTWH(242, 270, 28, 28),
      fillColor: _RobotSvgGeometry.robotBlue,
      label: '2',
      textColor: Colors.white,
    );
    _drawStepBadge(
      canvas,
      rect: const Rect.fromLTWH(232, 308, 28, 28),
      fillColor: _RobotSvgGeometry.softBlueBg,
      borderColor: _RobotSvgGeometry.robotBlue,
      label: '3',
      textColor: _RobotSvgGeometry.robotBlue,
    );

    canvas.restore();
  }

  void _drawDashedConnector(Canvas canvas) {
    final Path connectorPath = Path()
      ..moveTo(248, 250)
      ..lineTo(256, 283)
      ..lineTo(246, 318);

    final Paint dashPaint = Paint()
      ..color = _RobotSvgGeometry.robotBlue.withValues(alpha: 0.45)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (final PathMetric metric in connectorPath.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final double next = math.min(distance + 4.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), dashPaint);
        distance += 8.0;
      }
    }
  }

  void _drawStepBadge(
    Canvas canvas, {
    required Rect rect,
    required Color fillColor,
    Color? borderColor,
    required String label,
    required Color textColor,
  }) {
    final RRect rrect = RRect.fromRectAndRadius(rect, const Radius.circular(9));
    canvas.drawRRect(rrect, Paint()..color = fillColor);

    if (borderColor != null) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }

    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: label,
        style: GoogleFonts.poppins(
          color: textColor,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    tp.paint(
      canvas,
      Offset(
        rect.center.dx - tp.width / 2,
        rect.center.dy - tp.height / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _OnboardingStep2StaticPainter oldDelegate) =>
      false;
}

/// Step 3 static painter matching `onboarding3.svg`:
/// Original robot shifted slightly left with signal waves on antenna, presenting
/// the floating Quiz Validation Card (✓).
class _OnboardingStep3StaticPainter extends CustomPainter {
  const _OnboardingStep3StaticPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = math.min(size.width / 192.0, size.height / 192.0);

    final Paint bluePaint = Paint()..color = _RobotSvgGeometry.robotBlue;
    final Paint darkPaint = Paint()..color = _RobotSvgGeometry.darkNavy;
    final Paint orangePaint = Paint()..color = _RobotSvgGeometry.accentOrange;

    canvas.save();
    canvas.scale(scale);
    canvas.translate(-84.0, -204.0);

    // 1. Robot Mascot shifted -16px left
    canvas.save();
    canvas.translate(-16.0, 0.0);

    _RobotSvgGeometry.drawLegs(canvas, bluePaint);

    final Paint armPaint = Paint()
      ..color = _RobotSvgGeometry.robotBlue
      ..strokeWidth = 11.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Left arm confident on hip
    final Path leftArm = Path()
      ..moveTo(142.0, 316.0)
      ..cubicTo(127.0, 324.0, 126.0, 340.0, 138.0, 348.0);
    canvas.drawPath(leftArm, armPaint);

    // Right arm raised presenting the Quiz Check Card
    final Path rightArm = Path()
      ..moveTo(211.346, 315.4)
      ..cubicTo(226.0, 308.0, 234.0, 294.0, 238.0, 278.0);
    canvas.drawPath(rightArm, armPaint);

    _RobotSvgGeometry.drawTorso(canvas, darkPaint, orangePaint);
    _RobotSvgGeometry.drawStaticAntenna(
      canvas,
      darkPaint,
      orangePaint,
      drawSignalWaves: true,
    );
    _RobotSvgGeometry.drawOriginalHeadAndFace(canvas, bluePaint, darkPaint);

    canvas.restore();

    // 2. Floating Quiz Validation Card
    final RRect cardRRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(218, 242, 48, 56),
      const Radius.circular(12),
    );
    canvas.drawRRect(
      cardRRect,
      Paint()..color = _RobotSvgGeometry.softBlueBg,
    );
    canvas.drawRRect(
      cardRRect,
      Paint()
        ..color = _RobotSvgGeometry.robotBlue
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Orange check badge inside card
    canvas.drawCircle(const Offset(242, 263), 11, orangePaint);
    final Path checkPath = Path()
      ..moveTo(237.5, 263.0)
      ..lineTo(240.5, 266.0)
      ..lineTo(246.5, 260.0);
    canvas.drawPath(
      checkPath,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Quiz option lines inside card
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(228, 281, 28, 3.5),
        const Radius.circular(1.75),
      ),
      bluePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(232, 288, 20, 3.5),
        const Radius.circular(1.75),
      ),
      Paint()..color = _RobotSvgGeometry.robotBlue.withValues(alpha: 0.4),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OnboardingStep3StaticPainter oldDelegate) =>
      false;
}
