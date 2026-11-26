import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../components/container_dot.dart';

/// Initial onboarding / splash screen introducing the PAPA platform.
/// Currently renders the static layout and mascot before adding complex animations.
class OnboardingScreen extends StatelessWidget {
  /// Optional callback invoked when the onboarding flow finishes.
  final VoidCallback? onCompleted;

  const OnboardingScreen({super.key, this.onCompleted});

  // Design tokens aligned with the PAPA visual identity
  static const Color _screenBg = Color(0xFFEEF3FF);
  static const Color _outerHaloColor = Color(0xFFF6F9FF);
  static const Color _primaryBlue = Color(0xFF0047FF);
  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textMuted = Color(0xFF475569);
  static const Color _accentOrange = Color(0xFFFF4D00);
  static const Color _dotMediumBlue = Color(0xFF9FB8FF);
  static const Color _dotLightBlue = Color(0xFFCCDAFF);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _screenBg,
      body: SafeArea(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              const Spacer(flex: 3),
              _buildRobotHalo(),
              const SizedBox(height: 18),
              _buildBrandSection(),
              const Spacer(flex: 3),
              _buildLoadingDots(),
              const SizedBox(height: 44),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRobotHalo() {
    return Container(
      width: 264,
      height: 264,
      decoration: const BoxDecoration(
        color: _outerHaloColor,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 196,
        height: 196,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: const Padding(
          padding: EdgeInsets.only(left: 4),
          child: SizedBox(
            width: 112,
            height: 169,
            child: CustomPaint(painter: _OnboardingRobotPainter()),
          ),
        ),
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

  Widget _buildLoadingDots() {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ContainerDot(color: _primaryBlue, size: 9),
        SizedBox(width: 10),
        ContainerDot(color: _dotMediumBlue, size: 9),
        SizedBox(width: 10),
        ContainerDot(color: _dotLightBlue, size: 9),
      ],
    );
  }
}

/// Static vector painter of the PAPA robot mascot built directly from the
/// official 120x181 SVG geometry, structured in modular parts for animation.
class _OnboardingRobotPainter extends CustomPainter {
  const _OnboardingRobotPainter();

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

    _drawLegs(canvas, bluePaint);
    _drawArms(canvas, bluePaint);
    _drawTorso(canvas, darkPaint, orangePaint);
    _drawAntenna(canvas, darkPaint, orangePaint);
    _drawHead(canvas, bluePaint, darkPaint);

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

    // Right arm raised in a waving pose with round hand
    final Path rightArm = Path()
      ..moveTo(88.9369, 106.4)
      ..cubicTo(107.137, 98.0, 114.137, 79.8, 111.337, 63.0);
    canvas.drawPath(rightArm, armPaint);
    canvas.drawCircle(const Offset(111.337, 60.2), 8.4, bluePaint);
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
    canvas.drawCircle(const Offset(55.3369, 128.8), 15.4, orangePaint);
  }

  void _drawAntenna(Canvas canvas, Paint darkPaint, Paint orangePaint) {
    canvas.drawRRect(
      RRect.fromLTRBR(
        53.2369,
        11.2,
        57.4369,
        25.2,
        const Radius.circular(2.1),
      ),
      darkPaint,
    );
    canvas.drawCircle(const Offset(55.3369, 7.0), 7.0, orangePaint);
  }

  void _drawHead(Canvas canvas, Paint bluePaint, Paint darkPaint) {
    // Side ears
    canvas.drawRRect(
      RRect.fromLTRBR(
        9.1369,
        42.0,
        16.8369,
        61.6,
        const Radius.circular(3.85),
      ),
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

    // Happy curved eyes (^ ^)
    final Paint eyeStrokePaint = Paint()
      ..color = _eyeWhite
      ..strokeWidth = 3.15
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final Path leftEye = Path()
      ..moveTo(35.0369, 48.3)
      ..cubicTo(37.1369, 43.4, 42.7369, 43.4, 44.8369, 48.3);
    canvas.drawPath(leftEye, eyeStrokePaint);

    final Path rightEye = Path()
      ..moveTo(65.8369, 48.3)
      ..cubicTo(67.9369, 43.4, 73.5369, 43.4, 75.6369, 48.3);
    canvas.drawPath(rightEye, eyeStrokePaint);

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
  bool shouldRepaint(covariant _OnboardingRobotPainter oldDelegate) => false;
}
