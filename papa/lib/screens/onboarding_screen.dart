import 'dart:math' as math;
import 'dart:ui' show PathMetric, lerpDouble;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import 'login_screen.dart';
import 'main_screen.dart';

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
/// - All 3 steps feature continuous overlapping torso/head breathing and halo pulse.
/// - Step 1: Waving robot with antenna signal and open-to-happy (^ ^) eyes.
/// - Step 2: Focused robot pointing at guided steps (1 -> 2 -> 3) that light up
///   sequentially, closing its eyes into happy arcs (^ ^) once Step 3 is reached.
/// - Step 3: Floating quiz validation card (✓) that pulses on a correct answer
///   while the robot emits an antenna ring and gives a joyful celebration boost.
class OnboardingScreen extends StatefulWidget {
  /// SharedPreferences key used to record that the user has completed onboarding.
  static const String hasSeenOnboardingKey = 'has_seen_onboarding';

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
    with TickerProviderStateMixin {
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
          'Plataforma de Aprendizagem para Programação e Algoritmos',
      buttonLabel: 'Continuar',
      showButtonArrow: true,
      dotOpacities: [1.0, 0.35, 0.15],
    ),
    _OnboardingStepData(
      title: 'Problemas Guiados',
      description:
          'Explore desafios clássicos de programação divididos em etapas claras para você dominar cada conceito lógico.',
      buttonLabel: 'Continuar',
      showButtonArrow: true,
      dotOpacities: [0.35, 1.0, 0.15],
    ),
    _OnboardingStepData(
      title: 'Pratique com Quizzes',
      description:
          'Valide cada passo do seu raciocínio com perguntas rápidas, receba feedback imediato e acompanhe seu progresso diário.',
      buttonLabel: 'Vamos Começar',
      showButtonArrow: false,
      dotOpacities: [0.15, 0.35, 1.0],
    ),
  ];

  late final AnimationController _loopController;
  late final AnimationController _transitionController;

  int _fromStep = 0;
  int _currentStep = 0;
  int _slideDirection = 1;

  @override
  void initState() {
    super.initState();
    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5000),
    )..repeat();

    _transitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _loopController.dispose();
    _transitionController.dispose();
    super.dispose();
  }

  void _goToStep(int targetStep) {
    if (targetStep == _currentStep ||
        targetStep < 0 ||
        targetStep >= _steps.length) {
      return;
    }

    setState(() {
      _fromStep = _currentStep;
      _currentStep = targetStep;
      _slideDirection = targetStep > _fromStep ? 1 : -1;
    });
    _transitionController.forward(from: 0.0);
  }

  Future<void> _handleContinuePressed() async {
    if (_currentStep < _steps.length - 1) {
      _goToStep(_currentStep + 1);
      return;
    }

    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(OnboardingScreen.hasSeenOnboardingKey, true);
    } catch (_) {
      // Ignore local storage errors so navigation is never blocked
    }

    if (!mounted) return;

    if (widget.onCompleted != null) {
      widget.onCompleted!();
      return;
    }

    bool isLoggedIn = false;
    try {
      isLoggedIn = AuthService().isLoggedIn;
    } catch (_) {
      isLoggedIn = false;
    }

    final Widget nextScreen =
        isLoggedIn ? const MainScreen() : const LoginScreen();

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, animation, secondaryAnimation) => nextScreen,
      ),
    );
  }

  /// Computes the Step 1 (PAPA) waving and breathing robot pose.
  _RobotPoseState _computeStep1Pose(double elapsedSec) {
    // 1. Antenna signal ring right before the robot raises its arm (1.35s..1.95s)
    double antennaSignalProgress = 0.0;
    if (elapsedSec >= 1.35 && elapsedSec <= 1.95) {
      final double raw = ((elapsedSec - 1.35) / 0.60).clamp(0.0, 1.0);
      antennaSignalProgress = Curves.easeOutCubic.transform(raw);
    }

    // 2. Subtle antenna tip glow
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

    // 6. Gentle vertical breathing on torso and head while legs stay grounded
    final double breathAngle =
        (elapsedSec / _cycleDurationSeconds) * math.pi * 8.0;
    final double torsoBobY = math.sin(breathAngle) * 1.6;
    final double headBobY = math.sin(breathAngle - 0.55) * 2.2;

    final double clampedP = armRaiseProgress.clamp(0.0, 1.0);
    final double swingOutX = 6.5 * math.sin(clampedP * math.pi);

    const Offset downC1 = Offset(225.346, 323.8);
    const Offset downC2 = Offset(230.946, 343.4);
    const Offset downEnd = Offset(225.346, 358.8);

    final double waveX = 5.2 * armWaveOffset;
    final double waveY = 2.0 * armWaveOffset;
    final Offset upC1 = Offset(229.546 + waveX * 0.35, 307.0);
    final Offset upC2 = Offset(236.546 + waveX * 0.75, 288.8 + waveY * 0.5);
    final Offset upEnd = Offset(233.746 + waveX, 272.0 + waveY);
    final Offset upHandCenter = Offset(233.746 + waveX, 269.2 + waveY);

    final Offset rightC1 =
        Offset.lerp(downC1, upC1, armRaiseProgress)! +
        Offset(swingOutX * 0.5, 0);
    final Offset rightC2 =
        Offset.lerp(downC2, upC2, armRaiseProgress)! + Offset(swingOutX, 0);
    final Offset rightEnd =
        Offset.lerp(downEnd, upEnd, armRaiseProgress)! + Offset(swingOutX, 0);
    final Offset rightHandCenter =
        Offset.lerp(downEnd, upHandCenter, armRaiseProgress)! +
        Offset(swingOutX, 0);
    final double rightHandRadius = lerpDouble(5.6, 8.4, clampedP)!;

    return _RobotPoseState(
      shiftX: 0.0,
      torsoBobY: torsoBobY,
      headBobY: headBobY,
      happyEyesProgress: happyEyesProgress,
      antennaGlow: antennaGlow,
      antennaSignalProgress: antennaSignalProgress,
      leftArmStart: const Offset(144.146, 315.4),
      leftArmC1: const Offset(130.146, 323.8),
      leftArmC2: const Offset(124.546, 343.4),
      leftArmEnd: const Offset(130.146, 358.8),
      rightArmStart: const Offset(211.346, 315.4),
      rightArmC1: rightC1,
      rightArmC2: rightC2,
      rightArmEnd: rightEnd,
      rightHandCenter: rightHandCenter,
      rightHandRadius: rightHandRadius,
    );
  }

  /// Computes the Step 2 (Problemas Guiados - Option 3) robot pose:
  /// - Continuous breathing on torso and head.
  /// - Focused open eyes (0.0) while steps 1 -> 2 -> 3 light up (0.0s..2.5s).
  /// - Closes eyes into happy arcs (^ ^ = 1.0) once Step 3 lights up (2.5s..4.3s),
  ///   with a subtle antenna glow and pointing arm follow-through.
  _RobotPoseState _computeStep2Pose(double elapsedSec) {
    final double breathAngle =
        (elapsedSec / _cycleDurationSeconds) * math.pi * 8.0;
    final double torsoBobY = math.sin(breathAngle) * 1.6;
    final double headBobY = math.sin(breathAngle - 0.55) * 2.2;

    // Eyes stay open and attentive while steps 1 and 2 light up, then close into
    // happy ^ ^ arcs as Step 3 completes (2.35s..4.35s)
    double happyEyesProgress = 0.0;
    if (elapsedSec >= 2.35 && elapsedSec < 2.75) {
      final double raw = ((elapsedSec - 2.35) / 0.40).clamp(0.0, 1.0);
      happyEyesProgress = Curves.easeOutCubic.transform(raw);
    } else if (elapsedSec >= 2.75 && elapsedSec <= 4.25) {
      happyEyesProgress = 1.0;
    } else if (elapsedSec > 4.25 && elapsedSec <= 4.65) {
      final double raw = ((elapsedSec - 4.25) / 0.40).clamp(0.0, 1.0);
      happyEyesProgress = 1.0 - Curves.easeInOutCubic.transform(raw);
    }

    // Subtle antenna signal when Step 3 is mastered (2.35s..2.95s)
    double antennaSignalProgress = 0.0;
    if (elapsedSec >= 2.35 && elapsedSec <= 2.95) {
      final double raw = ((elapsedSec - 2.35) / 0.60).clamp(0.0, 1.0);
      antennaSignalProgress = Curves.easeOutCubic.transform(raw);
    }

    final double baseAntennaPulse =
        (math.sin(elapsedSec * math.pi * 2.0) + 1.0) * 0.5;
    final double antennaGlow = happyEyesProgress > 0.5
        ? 0.45 + 0.55 * baseAntennaPulse
        : 0.25 * baseAntennaPulse;

    // Subtle vertical tracking on the pointing hand as steps 1 -> 2 -> 3 progress
    double pointDeltaY = 0.0;
    if (elapsedSec < 0.95) {
      pointDeltaY = -3.5 * math.sin((elapsedSec / 0.95) * math.pi * 0.5);
    } else if (elapsedSec < 1.85) {
      final double t = (elapsedSec - 0.95) / 0.90;
      pointDeltaY = lerpDouble(-3.5, 0.0, Curves.easeInOut.transform(t))!;
    } else if (elapsedSec < 2.75) {
      final double t = (elapsedSec - 1.85) / 0.90;
      pointDeltaY = lerpDouble(0.0, 3.5, Curves.easeInOut.transform(t))!;
    } else if (elapsedSec < 3.60) {
      final double t = (elapsedSec - 2.75) / 0.85;
      pointDeltaY = lerpDouble(3.5, 0.0, Curves.easeInOut.transform(t))!;
    }

    return _RobotPoseState(
      shiftX: -14.0,
      torsoBobY: torsoBobY,
      headBobY: headBobY,
      happyEyesProgress: happyEyesProgress,
      antennaGlow: antennaGlow,
      antennaSignalProgress: antennaSignalProgress,
      leftArmStart: const Offset(144.146, 315.4),
      leftArmC1: const Offset(130.146, 323.8),
      leftArmC2: const Offset(124.546, 343.4),
      leftArmEnd: const Offset(130.146, 358.8),
      rightArmStart: const Offset(211.346, 318.0),
      rightArmC1: Offset(223.5, 314.0 + pointDeltaY * 0.35),
      rightArmC2: Offset(233.5, 304.0 + pointDeltaY * 0.70),
      rightArmEnd: Offset(241.5, 292.0 + pointDeltaY),
      rightHandCenter: Offset(242.5, 291.0 + pointDeltaY),
      rightHandRadius: 8.4,
    );
  }

  /// Computes the Step 2 guided badges animation state (sequential illumination 1 -> 2 -> 3).
  _Step2BadgesAnimationState _computeStep2BadgesState(double elapsedSec) {
    // Badge 1 active highlight: 0.15s..1.10s (and stays lit during celebration 2.5s..4.2s)
    // Badge 2 active highlight: 1.05s..2.00s
    // Badge 3 active highlight: 1.95s..4.25s
    double b1Highlight = 0.0;
    double b2Highlight = 0.0;
    double b3Highlight = 0.0;

    double b1Pulse = 0.0;
    double b2Pulse = 0.0;
    double b3Pulse = 0.0;

    // Step 1 pulse (0.15s..0.95s)
    if (elapsedSec >= 0.15 && elapsedSec <= 0.95) {
      final double local = (elapsedSec - 0.15) / 0.80;
      b1Pulse = math.sin(local * math.pi);
      b1Highlight = 1.0;
    } else if (elapsedSec < 0.15 || elapsedSec > 4.40) {
      b1Highlight = 1.0;
    }

    // Step 2 pulse (1.00s..1.80s)
    if (elapsedSec >= 1.00 && elapsedSec <= 1.80) {
      final double local = (elapsedSec - 1.00) / 0.80;
      b2Pulse = math.sin(local * math.pi);
      b2Highlight = math.sin(local * math.pi);
    }

    // Step 3 pulse & mastery celebration (1.85s..4.25s)
    if (elapsedSec >= 1.85 && elapsedSec <= 2.65) {
      final double local = (elapsedSec - 1.85) / 0.80;
      b3Pulse = math.sin(local * math.pi);
      b3Highlight = Curves.easeOut.transform((local * 1.5).clamp(0.0, 1.0));
    } else if (elapsedSec > 2.65 && elapsedSec <= 4.10) {
      b3Highlight = 1.0;
      // Gentle celebratory float on all 3 badges while robot smiles (^ ^)
      final double celLocal = (elapsedSec - 2.65) / 1.45;
      final double celWave = math.sin(celLocal * math.pi);
      b1Pulse = 0.35 * celWave;
      b2Pulse = 0.35 * celWave;
      b3Pulse = 0.45 * celWave;
    } else if (elapsedSec > 4.10 && elapsedSec <= 4.50) {
      final double fade = 1.0 - ((elapsedSec - 4.10) / 0.40).clamp(0.0, 1.0);
      b3Highlight = fade;
      b1Highlight = 1.0 - fade;
    }

    final double floatAngle =
        (elapsedSec / _cycleDurationSeconds) * math.pi * 4.0;
    final double floatOffsetY = math.sin(floatAngle) * 1.4;

    return _Step2BadgesAnimationState(
      badge1Scale: 1.0 + 0.13 * b1Pulse,
      badge2Scale: 1.0 + 0.13 * b2Pulse,
      badge3Scale: 1.0 + 0.14 * b3Pulse,
      badge1OrangeMix: b1Highlight.clamp(0.0, 1.0),
      badge2OrangeMix: b2Highlight.clamp(0.0, 1.0),
      badge3OrangeMix: b3Highlight.clamp(0.0, 1.0),
      floatOffsetY: floatOffsetY,
    );
  }

  /// Computes the Step 3 (Pratique com Quizzes - Option 3) robot pose:
  /// - Continuous breathing on torso and head.
  /// - Starts with open attentive eyes (0.0s..1.4s).
  /// - When the Quiz Check (✓) pops at 1.4s, the robot emits an expanding orange
  ///   antenna ring, closes its eyes into happy arcs (^ ^), and gives an enthusiastic
  ///   upward celebration boost with its torso and right arm!
  _RobotPoseState _computeStep3Pose(double elapsedSec) {
    final double breathAngle =
        (elapsedSec / _cycleDurationSeconds) * math.pi * 8.0;
    double torsoBobY = math.sin(breathAngle) * 1.6;
    double headBobY = math.sin(breathAngle - 0.55) * 2.2;

    // Celebration upward boost when the checkmark pops (1.40s..2.20s)
    double celebrationLiftY = 0.0;
    double armCelebrationLift = 0.0;
    if (elapsedSec >= 1.40 && elapsedSec <= 2.30) {
      final double local = (elapsedSec - 1.40) / 0.90;
      final double bounce = math.sin(local * math.pi);
      celebrationLiftY = -3.4 * bounce;
      armCelebrationLift = -4.5 * bounce;
    }

    torsoBobY += celebrationLiftY;
    headBobY += celebrationLiftY * 1.15;

    // Eyes transition from open (0.0) to happy ^ ^ (1.0) during the quiz check celebration (1.35s..4.05s)
    double happyEyesProgress = 0.0;
    if (elapsedSec >= 1.35 && elapsedSec < 1.75) {
      final double raw = ((elapsedSec - 1.35) / 0.40).clamp(0.0, 1.0);
      happyEyesProgress = Curves.easeOutCubic.transform(raw);
    } else if (elapsedSec >= 1.75 && elapsedSec <= 3.75) {
      happyEyesProgress = 1.0;
    } else if (elapsedSec > 3.75 && elapsedSec <= 4.20) {
      final double raw = ((elapsedSec - 3.75) / 0.45).clamp(0.0, 1.0);
      happyEyesProgress = 1.0 - Curves.easeInOutCubic.transform(raw);
    }

    // Expanding antenna signal ring on correct answer (1.40s..2.05s)
    double antennaSignalProgress = 0.0;
    if (elapsedSec >= 1.40 && elapsedSec <= 2.05) {
      final double raw = ((elapsedSec - 1.40) / 0.65).clamp(0.0, 1.0);
      antennaSignalProgress = Curves.easeOutCubic.transform(raw);
    }

    final double baseAntennaPulse =
        (math.sin(elapsedSec * math.pi * 2.0) + 1.0) * 0.5;
    final double antennaGlow = (elapsedSec >= 1.35 && elapsedSec <= 3.85)
        ? 0.50 + 0.50 * baseAntennaPulse
        : 0.25 * baseAntennaPulse;

    return _RobotPoseState(
      shiftX: -16.0,
      torsoBobY: torsoBobY,
      headBobY: headBobY,
      happyEyesProgress: happyEyesProgress,
      antennaGlow: antennaGlow,
      antennaSignalProgress: antennaSignalProgress,
      leftArmStart: const Offset(142.0, 316.0),
      leftArmC1: const Offset(127.0, 324.0),
      leftArmC2: const Offset(126.0, 340.0),
      leftArmEnd: const Offset(138.0, 348.0),
      rightArmStart: const Offset(211.346, 315.4),
      rightArmC1: Offset(226.0, 308.0 + armCelebrationLift * 0.35),
      rightArmC2: Offset(234.0, 294.0 + armCelebrationLift * 0.70),
      rightArmEnd: Offset(238.0, 278.0 + armCelebrationLift),
      rightHandCenter: Offset(238.0, 278.0 + armCelebrationLift),
      rightHandRadius: 5.6,
    );
  }

  /// Computes the Step 3 floating quiz card and checkmark pulse animation state.
  _Step3QuizAnimationState _computeStep3QuizState(double elapsedSec) {
    final double floatAngle =
        (elapsedSec / _cycleDurationSeconds) * math.pi * 4.0;
    double cardFloatY = math.sin(floatAngle - 0.7) * 2.2;

    // Checkmark badge pop & card lift when the answer is validated (1.35s..2.30s)
    double checkBadgeScale = 1.0;
    double wavePulseScale = 1.0;
    if (elapsedSec >= 1.35 && elapsedSec <= 2.25) {
      final double local = (elapsedSec - 1.35) / 0.90;
      final double pulse = math.sin(local * math.pi);
      checkBadgeScale = 1.0 + 0.24 * pulse;
      cardFloatY -= 2.4 * pulse;
      wavePulseScale = 1.0 + 0.16 * pulse;
    }

    return _Step3QuizAnimationState(
      cardFloatY: cardFloatY,
      checkBadgeScale: checkBadgeScale,
      antennaWaveScale: wavePulseScale,
    );
  }

  _RobotPoseState _poseForStep(int stepIndex, double elapsedSec) {
    if (stepIndex == 0) {
      return _computeStep1Pose(elapsedSec);
    }
    if (stepIndex == 1) {
      return _computeStep2Pose(elapsedSec);
    }
    return _computeStep3Pose(elapsedSec);
  }

  /// Computes the pop scale [0.0..1.12..1.0] for additional elements belonging to [stepIndex].
  double _computeElementPopScale(int stepIndex, double rawTransitionT) {
    if (_currentStep == stepIndex && _fromStep == stepIndex) {
      return 1.0;
    }
    if (_currentStep == stepIndex) {
      final double localT = ((rawTransitionT - 0.18) / 0.82).clamp(0.0, 1.0);
      if (localT <= 0.0) return 0.0;
      return Curves.easeOutBack.transform(localT);
    }
    if (_fromStep == stepIndex) {
      final double localT = (rawTransitionT / 0.28).clamp(0.0, 1.0);
      return (1.0 - Curves.easeInCubic.transform(localT)).clamp(0.0, 1.0);
    }
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final _OnboardingStepData stepData = _steps[_currentStep];

    return Scaffold(
      backgroundColor: _screenBg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool useSpacers =
                constraints.maxHeight >= 640 &&
                MediaQuery.textScalerOf(context).scale(1) <= 1.15;
            final content = ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: useSpacers ? MainAxisSize.max : MainAxisSize.min,
                  children: [
                    if (useSpacers)
                      const Spacer(flex: 4)
                    else
                      const SizedBox(height: 20),
                    _buildHeroIllustration(),
                    const SizedBox(height: 16),
                    _buildAnimatedTextSection(),
                    if (useSpacers)
                      const Spacer(flex: 3)
                    else
                      const SizedBox(height: 28),
                    _buildPaginationDots(stepData.dotOpacities),
                    const SizedBox(height: 32),
                    _buildContinueButton(stepData),
                    const SizedBox(height: 39),
                  ],
                ),
              ),
            );

            if (useSpacers) {
              return SizedBox(
                height: constraints.maxHeight,
                child: Center(child: content),
              );
            }

            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(child: content),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeroIllustration() {
    return AnimatedBuilder(
      animation: Listenable.merge([_loopController, _transitionController]),
      builder: (context, _) {
        final double loopT = _loopController.value;
        final double elapsedSec = loopT * _cycleDurationSeconds;
        final double rawTransT = _transitionController.value;
        final double morphT = Curves.easeInOutCubic.transform(rawTransT);

        final _RobotPoseState fromPose = _poseForStep(_fromStep, elapsedSec);
        final _RobotPoseState toPose = _poseForStep(_currentStep, elapsedSec);
        final _RobotPoseState currentPose = _RobotPoseState.lerp(
          fromPose,
          toPose,
          morphT,
        );

        // Outer halo gently breathes across all 3 screens
        final double outerScale = 1.0 + 0.032 * math.sin(loopT * math.pi * 4.0);

        final double step2PopScale = _computeElementPopScale(1, rawTransT);
        final double step3PopScale = _computeElementPopScale(2, rawTransT);

        final _Step2BadgesAnimationState step2Anim = _computeStep2BadgesState(
          elapsedSec,
        );
        final _Step3QuizAnimationState step3Anim = _computeStep3QuizState(
          elapsedSec,
        );

        return _buildCircleFrame(
          outerScale: outerScale,
          child: CustomPaint(
            size: const Size(192, 192),
            painter: _OnboardingUnifiedHeroPainter(
              robotPose: currentPose,
              step2PopScale: step2PopScale,
              step3PopScale: step3PopScale,
              step2Anim: step2Anim,
              step3Anim: step3Anim,
            ),
          ),
        );
      },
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

  Widget _buildAnimatedTextSection() {
    return ClipRect(
      child: AnimatedBuilder(
        animation: _transitionController,
        builder: (context, _) {
          final double rawT = _transitionController.value;
          if (rawT >= 1.0 || _fromStep == _currentStep) {
            return _buildSingleTextColumn(_currentStep);
          }

          final double curvedT = Curves.easeInOutCubic.transform(rawT);
          const double slideDistance = 140.0;

          final double outgoingDx =
              -slideDistance * _slideDirection * curvedT;
          final double incomingDx =
              slideDistance * _slideDirection * (1.0 - curvedT);

          final double outgoingOpacity =
              (1.0 - (rawT / 0.60)).clamp(0.0, 1.0);
          final double incomingOpacity =
              ((rawT - 0.15) / 0.85).clamp(0.0, 1.0);

          return Stack(
            alignment: Alignment.topCenter,
            children: [
              Opacity(
                opacity: outgoingOpacity,
                child: Transform.translate(
                  offset: Offset(outgoingDx, 0),
                  child: _buildSingleTextColumn(_fromStep),
                ),
              ),
              Opacity(
                opacity: incomingOpacity,
                child: Transform.translate(
                  offset: Offset(incomingDx, 0),
                  child: _buildSingleTextColumn(_currentStep),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSingleTextColumn(int stepIndex) {
    final _OnboardingStepData stepData = _steps[stepIndex];
    final bool isFirstStep = stepIndex == 0;

    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              child: Text(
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
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 66),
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
      ),
    );
  }

  Widget _buildPaginationDots(List<double> opacities) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(opacities.length, (index) {
        return GestureDetector(
          onTap: () => _goToStep(index),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: EdgeInsets.only(left: index == 0 ? 0 : 8),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeInOut,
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
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 240, minHeight: 48),
      child: ElevatedButton(
        onPressed: _handleContinuePressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(240, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: FittedBox(
            key: ValueKey<String>(stepData.buttonLabel),
            fit: BoxFit.scaleDown,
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

/// Complete interpolatable pose state for the PAPA robot across all 3 onboarding steps.
class _RobotPoseState {
  final double shiftX;
  final double torsoBobY;
  final double headBobY;
  final double happyEyesProgress;
  final double antennaGlow;
  final double antennaSignalProgress;
  final Offset leftArmStart;
  final Offset leftArmC1;
  final Offset leftArmC2;
  final Offset leftArmEnd;
  final Offset rightArmStart;
  final Offset rightArmC1;
  final Offset rightArmC2;
  final Offset rightArmEnd;
  final Offset rightHandCenter;
  final double rightHandRadius;

  const _RobotPoseState({
    required this.shiftX,
    required this.torsoBobY,
    required this.headBobY,
    required this.happyEyesProgress,
    required this.antennaGlow,
    required this.antennaSignalProgress,
    required this.leftArmStart,
    required this.leftArmC1,
    required this.leftArmC2,
    required this.leftArmEnd,
    required this.rightArmStart,
    required this.rightArmC1,
    required this.rightArmC2,
    required this.rightArmEnd,
    required this.rightHandCenter,
    required this.rightHandRadius,
  });

  static _RobotPoseState lerp(_RobotPoseState a, _RobotPoseState b, double t) {
    return _RobotPoseState(
      shiftX: lerpDouble(a.shiftX, b.shiftX, t)!,
      torsoBobY: lerpDouble(a.torsoBobY, b.torsoBobY, t)!,
      headBobY: lerpDouble(a.headBobY, b.headBobY, t)!,
      happyEyesProgress:
          lerpDouble(a.happyEyesProgress, b.happyEyesProgress, t)!,
      antennaGlow: lerpDouble(a.antennaGlow, b.antennaGlow, t)!,
      antennaSignalProgress:
          lerpDouble(a.antennaSignalProgress, b.antennaSignalProgress, t)!,
      leftArmStart: Offset.lerp(a.leftArmStart, b.leftArmStart, t)!,
      leftArmC1: Offset.lerp(a.leftArmC1, b.leftArmC1, t)!,
      leftArmC2: Offset.lerp(a.leftArmC2, b.leftArmC2, t)!,
      leftArmEnd: Offset.lerp(a.leftArmEnd, b.leftArmEnd, t)!,
      rightArmStart: Offset.lerp(a.rightArmStart, b.rightArmStart, t)!,
      rightArmC1: Offset.lerp(a.rightArmC1, b.rightArmC1, t)!,
      rightArmC2: Offset.lerp(a.rightArmC2, b.rightArmC2, t)!,
      rightArmEnd: Offset.lerp(a.rightArmEnd, b.rightArmEnd, t)!,
      rightHandCenter: Offset.lerp(a.rightHandCenter, b.rightHandCenter, t)!,
      rightHandRadius: lerpDouble(a.rightHandRadius, b.rightHandRadius, t)!,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is _RobotPoseState &&
        other.shiftX == shiftX &&
        other.torsoBobY == torsoBobY &&
        other.headBobY == headBobY &&
        other.happyEyesProgress == happyEyesProgress &&
        other.antennaGlow == antennaGlow &&
        other.antennaSignalProgress == antennaSignalProgress &&
        other.leftArmStart == leftArmStart &&
        other.leftArmC1 == leftArmC1 &&
        other.leftArmC2 == leftArmC2 &&
        other.leftArmEnd == leftArmEnd &&
        other.rightArmStart == rightArmStart &&
        other.rightArmC1 == rightArmC1 &&
        other.rightArmC2 == rightArmC2 &&
        other.rightArmEnd == rightArmEnd &&
        other.rightHandCenter == rightHandCenter &&
        other.rightHandRadius == rightHandRadius;
  }

  @override
  int get hashCode => Object.hash(
    shiftX,
    torsoBobY,
    headBobY,
    happyEyesProgress,
    antennaGlow,
    antennaSignalProgress,
    leftArmStart,
    leftArmC1,
    leftArmC2,
    leftArmEnd,
    rightArmStart,
    rightArmC1,
    rightArmC2,
    rightArmEnd,
    rightHandCenter,
    rightHandRadius,
  );
}

/// Animation snapshot for the Step 2 guided step badges (1 -> 2 -> 3).
class _Step2BadgesAnimationState {
  final double badge1Scale;
  final double badge2Scale;
  final double badge3Scale;
  final double badge1OrangeMix;
  final double badge2OrangeMix;
  final double badge3OrangeMix;
  final double floatOffsetY;

  const _Step2BadgesAnimationState({
    required this.badge1Scale,
    required this.badge2Scale,
    required this.badge3Scale,
    required this.badge1OrangeMix,
    required this.badge2OrangeMix,
    required this.badge3OrangeMix,
    required this.floatOffsetY,
  });

  @override
  bool operator ==(Object other) {
    return other is _Step2BadgesAnimationState &&
        other.badge1Scale == badge1Scale &&
        other.badge2Scale == badge2Scale &&
        other.badge3Scale == badge3Scale &&
        other.badge1OrangeMix == badge1OrangeMix &&
        other.badge2OrangeMix == badge2OrangeMix &&
        other.badge3OrangeMix == badge3OrangeMix &&
        other.floatOffsetY == floatOffsetY;
  }

  @override
  int get hashCode => Object.hash(
    badge1Scale,
    badge2Scale,
    badge3Scale,
    badge1OrangeMix,
    badge2OrangeMix,
    badge3OrangeMix,
    floatOffsetY,
  );
}

/// Animation snapshot for the Step 3 floating quiz card and checkmark badge.
class _Step3QuizAnimationState {
  final double cardFloatY;
  final double checkBadgeScale;
  final double antennaWaveScale;

  const _Step3QuizAnimationState({
    required this.cardFloatY,
    required this.checkBadgeScale,
    required this.antennaWaveScale,
  });

  @override
  bool operator ==(Object other) {
    return other is _Step3QuizAnimationState &&
        other.cardFloatY == cardFloatY &&
        other.checkBadgeScale == checkBadgeScale &&
        other.antennaWaveScale == antennaWaveScale;
  }

  @override
  int get hashCode =>
      Object.hash(cardFloatY, checkBadgeScale, antennaWaveScale);
}

/// Unified hero painter that renders the smoothly morphing and breathing robot
/// mascot along with the animated elements for Steps 2 and 3.
class _OnboardingUnifiedHeroPainter extends CustomPainter {
  final _RobotPoseState robotPose;
  final double step2PopScale;
  final double step3PopScale;
  final _Step2BadgesAnimationState step2Anim;
  final _Step3QuizAnimationState step3Anim;

  const _OnboardingUnifiedHeroPainter({
    required this.robotPose,
    required this.step2PopScale,
    required this.step3PopScale,
    required this.step2Anim,
    required this.step3Anim,
  });

  static const Color _robotBlue = Color(0xFF0047F7);
  static const Color _darkNavy = Color(0xFF14213D);
  static const Color _accentOrange = Color(0xFFFA4802);
  static const Color _softBlueBg = Color(0xFFEAF0FF);

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = math.min(size.width / 192.0, size.height / 192.0);

    final Paint bluePaint = Paint()..color = _robotBlue;
    final Paint darkPaint = Paint()..color = _darkNavy;
    final Paint orangePaint = Paint()..color = _accentOrange;

    canvas.save();
    canvas.scale(scale);
    // Map the 192x192 inner circle directly from the 360x800 SVG space (cx=180, cy=300, r=96)
    canvas.translate(-84.0, -204.0);

    // 1. Draw the Robot Mascot at its interpolated horizontal shift and pose
    canvas.save();
    canvas.translate(robotPose.shiftX, 0.0);

    _drawLegs(canvas, bluePaint);

    // Torso and arms
    canvas.save();
    canvas.translate(0.0, robotPose.torsoBobY);
    _drawArms(canvas, bluePaint);
    _drawTorso(canvas, darkPaint, orangePaint);
    canvas.restore();

    // Head and antenna
    canvas.save();
    canvas.translate(0.0, robotPose.headBobY);
    _drawAntenna(canvas, darkPaint, orangePaint);
    _drawOriginalHeadAndFace(canvas, bluePaint, darkPaint);
    canvas.restore();

    canvas.restore();

    // 2. Step 2 Additional Elements (Guided Steps 1 -> 2 -> 3)
    if (step2PopScale > 0.001) {
      _drawStep2GuidedBadges(canvas, step2PopScale);
    }

    // 3. Step 3 Additional Elements (Quiz Validation Card)
    if (step3PopScale > 0.001) {
      _drawStep3QuizCard(canvas, bluePaint, orangePaint, step3PopScale);
    }

    canvas.restore();
  }

  void _drawLegs(Canvas canvas, Paint bluePaint) {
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

  void _drawArms(Canvas canvas, Paint bluePaint) {
    final Paint armPaint = Paint()
      ..color = _robotBlue
      ..strokeWidth = 11.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final Path leftArm = Path()
      ..moveTo(robotPose.leftArmStart.dx, robotPose.leftArmStart.dy)
      ..cubicTo(
        robotPose.leftArmC1.dx,
        robotPose.leftArmC1.dy,
        robotPose.leftArmC2.dx,
        robotPose.leftArmC2.dy,
        robotPose.leftArmEnd.dx,
        robotPose.leftArmEnd.dy,
      );
    canvas.drawPath(leftArm, armPaint);

    final Path rightArm = Path()
      ..moveTo(robotPose.rightArmStart.dx, robotPose.rightArmStart.dy)
      ..cubicTo(
        robotPose.rightArmC1.dx,
        robotPose.rightArmC1.dy,
        robotPose.rightArmC2.dx,
        robotPose.rightArmC2.dy,
        robotPose.rightArmEnd.dx,
        robotPose.rightArmEnd.dy,
      );
    canvas.drawPath(rightArm, armPaint);

    canvas.drawCircle(
      robotPose.rightHandCenter,
      robotPose.rightHandRadius,
      bluePaint,
    );
  }

  void _drawTorso(Canvas canvas, Paint darkPaint, Paint orangePaint) {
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

  void _drawAntenna(Canvas canvas, Paint darkPaint, Paint orangePaint) {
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

    if (robotPose.antennaGlow > 0.01) {
      canvas.drawCircle(
        tipCenter,
        7.0 + 4.2 * robotPose.antennaGlow,
        Paint()
          ..color = _accentOrange.withValues(
            alpha: (0.28 * robotPose.antennaGlow).clamp(0.0, 1.0),
          ),
      );
    }

    if (robotPose.antennaSignalProgress > 0.0 &&
        robotPose.antennaSignalProgress < 1.0) {
      final double p = robotPose.antennaSignalProgress;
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

    canvas.drawCircle(tipCenter, 7.0, orangePaint);

    // Step 3 antenna side signal waves pop in and pulse when the quiz answer is validated
    if (step3PopScale > 0.001) {
      final double combinedWaveScale =
          step3PopScale * step3Anim.antennaWaveScale;
      canvas.save();
      canvas.translate(tipCenter.dx, tipCenter.dy);
      canvas.scale(combinedWaveScale);
      canvas.translate(-tipCenter.dx, -tipCenter.dy);

      final Paint wavePaint = Paint()
        ..color = _accentOrange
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

      canvas.restore();
    }
  }

  void _drawOriginalHeadAndFace(
    Canvas canvas,
    Paint bluePaint,
    Paint darkPaint,
  ) {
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
    final double happyT = robotPose.happyEyesProgress;
    if (happyT < 0.35) {
      final double openFactor = (1.0 - (happyT / 0.35)).clamp(0.18, 1.0);
      const double eyeWidth = 8.4;
      final double eyeHeight = 8.4 * openFactor;
      final Paint eyeFillPaint = Paint()..color = _softBlueBg;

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
      final double arcProgress = ((happyT - 0.35) / 0.65).clamp(0.0, 1.0);
      final double controlY = lerpDouble(257.3, 252.4, arcProgress)!;
      final Paint eyeStrokePaint = Paint()
        ..color = _softBlueBg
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
        ..color = _accentOrange
        ..strokeWidth = 3.15
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawStep2GuidedBadges(Canvas canvas, double popScale) {
    const Offset groupCenter = Offset(250.0, 284.0);
    canvas.save();
    canvas.translate(0.0, step2Anim.floatOffsetY);
    canvas.translate(groupCenter.dx, groupCenter.dy);
    canvas.scale(popScale);
    canvas.translate(-groupCenter.dx, -groupCenter.dy);

    // Dashed connector line
    final Path connectorPath = Path()
      ..moveTo(248, 250)
      ..lineTo(256, 283)
      ..lineTo(246, 318);

    final Paint dashPaint = Paint()
      ..color = _robotBlue.withValues(alpha: 0.45)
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

    // Step 1 Badge (transitions between primary blue and active orange)
    _drawStepBadge(
      canvas,
      rect: const Rect.fromLTWH(234, 232, 28, 28),
      scale: step2Anim.badge1Scale,
      fillColor: Color.lerp(
        _robotBlue,
        _accentOrange,
        step2Anim.badge1OrangeMix,
      )!,
      label: '1',
      textColor: Colors.white,
    );

    // Step 2 Badge (transitions between primary blue and active orange)
    _drawStepBadge(
      canvas,
      rect: const Rect.fromLTWH(242, 270, 28, 28),
      scale: step2Anim.badge2Scale,
      fillColor: Color.lerp(
        _robotBlue,
        _accentOrange,
        step2Anim.badge2OrangeMix,
      )!,
      label: '2',
      textColor: Colors.white,
    );

    // Step 3 Badge (transitions from outlined soft blue to active orange when Step 3 lights up)
    final double b3Mix = step2Anim.badge3OrangeMix;
    _drawStepBadge(
      canvas,
      rect: const Rect.fromLTWH(232, 308, 28, 28),
      scale: step2Anim.badge3Scale,
      fillColor: Color.lerp(_softBlueBg, _accentOrange, b3Mix)!,
      borderColor: Color.lerp(_robotBlue, _accentOrange, b3Mix),
      label: '3',
      textColor: Color.lerp(_robotBlue, Colors.white, b3Mix)!,
    );

    canvas.restore();
  }

  void _drawStepBadge(
    Canvas canvas, {
    required Rect rect,
    required double scale,
    required Color fillColor,
    Color? borderColor,
    required String label,
    required Color textColor,
  }) {
    final Offset center = rect.center;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    canvas.translate(-center.dx, -center.dy);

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
        center.dx - tp.width / 2,
        center.dy - tp.height / 2,
      ),
    );

    canvas.restore();
  }

  void _drawStep3QuizCard(
    Canvas canvas,
    Paint bluePaint,
    Paint orangePaint,
    double popScale,
  ) {
    const Rect cardRect = Rect.fromLTWH(218, 242, 48, 56);
    final Offset cardCenter = cardRect.center;

    canvas.save();
    canvas.translate(0.0, step3Anim.cardFloatY);
    canvas.translate(cardCenter.dx, cardCenter.dy);
    canvas.scale(popScale);
    canvas.translate(-cardCenter.dx, -cardCenter.dy);

    final RRect cardRRect = RRect.fromRectAndRadius(
      cardRect,
      const Radius.circular(12),
    );
    canvas.drawRRect(cardRRect, Paint()..color = _softBlueBg);
    canvas.drawRRect(
      cardRRect,
      Paint()
        ..color = _robotBlue
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Orange check badge inside card with celebratory pulse scale
    const Offset badgeCenter = Offset(242, 263);
    canvas.save();
    canvas.translate(badgeCenter.dx, badgeCenter.dy);
    canvas.scale(step3Anim.checkBadgeScale);
    canvas.translate(-badgeCenter.dx, -badgeCenter.dy);

    canvas.drawCircle(badgeCenter, 11, orangePaint);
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
    canvas.restore();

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
      Paint()..color = _robotBlue.withValues(alpha: 0.4),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OnboardingUnifiedHeroPainter oldDelegate) {
    return oldDelegate.robotPose != robotPose ||
        oldDelegate.step2PopScale != step2PopScale ||
        oldDelegate.step3PopScale != step3PopScale ||
        oldDelegate.step2Anim != step2Anim ||
        oldDelegate.step3Anim != step3Anim;
  }
}
