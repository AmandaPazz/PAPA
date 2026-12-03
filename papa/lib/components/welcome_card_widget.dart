import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class WelcomeCardWidget extends StatelessWidget {
  final String userName;
  final String userSubtitle;
  final String buttonText;
  final VoidCallback? onButtonPressed;

  const WelcomeCardWidget({
    super.key,
    required this.userName,
    required this.userSubtitle,
    required this.buttonText,
    this.onButtonPressed,
  });

  @override
  Widget build(BuildContext context) {
    final bool compactWidth = MediaQuery.sizeOf(context).width < 340;
    final double robotWidth = compactWidth ? 80 : 96;
    final double robotHeight = compactWidth ? 94 : 112;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 14, 20),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF3FF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Oi, $userName!',
                  style: GoogleFonts.poppins(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  userSubtitle,
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF334155),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: onButtonPressed ?? () {},
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0047FF),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                  ),
                  child: Text(
                    buttonText,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Animated vector robot mascot (waves, blinks, and thinks)
          _WelcomeRobotIllustration(
            width: robotWidth,
            height: robotHeight,
          ),
        ],
      ),
    );
  }
}

class _WelcomeRobotIllustration extends StatefulWidget {
  final double width;
  final double height;

  const _WelcomeRobotIllustration({
    required this.width,
    required this.height,
  });

  @override
  State<_WelcomeRobotIllustration> createState() =>
      _WelcomeRobotIllustrationState();
}

class _WelcomeRobotIllustrationState extends State<_WelcomeRobotIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final Stopwatch _stopwatch = Stopwatch();

  @override
  void initState() {
    super.initState();
    _stopwatch.start();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _stopwatch.stop();
    _controller.dispose();
    super.dispose();
  }

  double _computeEyeOpenFactor(double t) {
    if (t >= 0.04 && t <= 0.12) {
      final local = (t - 0.04) / 0.08;
      final closeAmount = 1.0 - (2.0 * local - 1.0).abs();
      return 1.0 - 0.88 * closeAmount;
    }
    if (t >= 0.16 && t <= 0.24) {
      final local = (t - 0.16) / 0.08;
      final closeAmount = 1.0 - (2.0 * local - 1.0).abs();
      return 1.0 - 0.88 * closeAmount;
    }
    return 1.0;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final double elapsedSec = _stopwatch.elapsedMilliseconds / 1000.0;

        // Continuous 8s cycle:
        // 0.0s..4.5s -> Waving happily at the student
        // 4.5s..5.0s -> Smooth transition raising hand to head (thinking)
        // 5.0s..7.5s -> Thinking with rising orange thought bubbles
        // 7.5s..8.0s -> Returns to happy waving
        final double cycleSec = elapsedSec % 8.0;
        double thinkTransition = 0.0;
        double armWave = 0.0;
        double headScratch = 0.0;
        double thinkingProgress = 0.0;

        if (cycleSec < 4.5) {
          thinkTransition = 0.0;
          armWave = math.sin(cycleSec * math.pi * 2.8);
        } else if (cycleSec < 5.0) {
          final raw = ((cycleSec - 4.5) / 0.5).clamp(0.0, 1.0);
          thinkTransition = Curves.easeInOut.transform(raw);
        } else if (cycleSec < 7.5) {
          thinkTransition = 1.0;
          final thinkSec = cycleSec - 5.0;
          headScratch = math.sin(thinkSec * math.pi * 4.2);
          thinkingProgress = (thinkSec / 1.25) % 1.0;
        } else {
          final raw = 1.0 - ((cycleSec - 7.5) / 0.5).clamp(0.0, 1.0);
          thinkTransition = Curves.easeInOut.transform(raw);
        }

        // Gentle vertical hover (robot breathing effect)
        final double floatOffsetY = math.sin(elapsedSec * math.pi * 1.2) * 1.8;

        return Transform.translate(
          offset: Offset(0, floatOffsetY),
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: CustomPaint(
              painter: _WelcomeRobotPainter(
                eyeOpenFactor: _computeEyeOpenFactor(t),
                thinkingProgress: thinkingProgress,
                thinkTransition: thinkTransition,
                armWave: armWave,
                headScratch: headScratch,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WelcomeRobotPainter extends CustomPainter {
  final double eyeOpenFactor;
  final double thinkingProgress;
  final double thinkTransition;
  final double armWave;
  final double headScratch;

  _WelcomeRobotPainter({
    required this.eyeOpenFactor,
    required this.thinkingProgress,
    required this.thinkTransition,
    required this.armWave,
    required this.headScratch,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const Color robotBlue = Color(0xFF0052FF);
    const Color darkNavy = Color(0xFF131B2E);
    const Color accentOrange = Color(0xFFFF4D00);
    const Color eyeWhite = Color(0xFFEEF3FF);

    final Paint bluePaint = Paint()
      ..color = robotBlue
      ..style = PaintingStyle.fill;

    final Paint darkPaint = Paint()
      ..color = darkNavy
      ..style = PaintingStyle.fill;

    final Paint orangePaint = Paint()
      ..color = accentOrange
      ..style = PaintingStyle.fill;

    final Paint whitePaint = Paint()
      ..color = eyeWhite
      ..style = PaintingStyle.fill;

    final double w = size.width;
    final double h = size.height;
    final double cx = w * 0.46;

    // 0. Thought bubbles during the thinking phase of the cycle
    if (thinkTransition > 0.6) {
      final double bubbleVisibility =
          ((thinkTransition - 0.6) / 0.4).clamp(0.0, 1.0);
      final Offset startPos = Offset(cx + w * 0.25, h * 0.20);
      final Offset endPos = Offset(cx + w * 0.41, h * 0.05);
      final double maxRadius = w * 0.033;

      for (int i = 0; i < 2; i++) {
        final double phase = (thinkingProgress + i * 0.5) % 1.0;
        final Offset center = Offset.lerp(startPos, endPos, phase)!;

        final double growth = (phase / 0.85).clamp(0.0, 1.0);
        final double fadeOut = phase <= 0.85
            ? 1.0
            : 1.0 - ((phase - 0.85) / 0.15).clamp(0.0, 1.0);

        final double radius = maxRadius * growth * fadeOut;
        if (radius > 0.2) {
          final Paint bubblePaint = Paint()
            ..color = accentOrange.withValues(
              alpha: (fadeOut * bubbleVisibility).clamp(0.0, 1.0),
            )
            ..style = PaintingStyle.fill;
          canvas.drawCircle(center, radius, bubblePaint);
        }
      }
    }

    // Head group
    canvas.save();
    final Offset headPivot = Offset(cx, h * 0.42);
    canvas.translate(headPivot.dx, headPivot.dy);
    canvas.rotate(0.12 * thinkTransition - 0.03 * armWave);
    canvas.translate(-headPivot.dx, -headPivot.dy);

    // 1. Antenna stem and orange tip at the top
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.145),
          width: w * 0.032,
          height: h * 0.09,
        ),
        const Radius.circular(2),
      ),
      darkPaint,
    );
    canvas.drawCircle(
      Offset(cx, h * 0.09),
      w * 0.044,
      orangePaint,
    );

    // 2. Rounded blue head
    final RRect headRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.315),
        width: w * 0.48,
        height: h * 0.265,
      ),
      Radius.circular(w * 0.115),
    );
    canvas.drawRRect(headRect, bluePaint);

    // 3. Dark visor on the head
    final RRect visorRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.30),
        width: w * 0.37,
        height: h * 0.155,
      ),
      Radius.circular(w * 0.07),
    );
    canvas.drawRRect(visorRect, darkPaint);

    // 4. Light eyes (blinking) and smiling mouth
    final double eyeDiameter = w * 0.066;
    final double eyeHeight = (eyeDiameter * eyeOpenFactor).clamp(
      h * 0.012,
      eyeDiameter,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx - w * 0.095, h * 0.288),
          width: eyeDiameter,
          height: eyeHeight,
        ),
        Radius.circular(eyeDiameter * 0.5),
      ),
      whitePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + w * 0.095, h * 0.288),
          width: eyeDiameter,
          height: eyeHeight,
        ),
        Radius.circular(eyeDiameter * 0.5),
      ),
      whitePaint,
    );

    final double mouthStartY = h * (0.322 + 0.008 * thinkTransition);
    final double mouthControlY = h * (0.358 - 0.025 * thinkTransition);
    final Path mouthPath = Path()
      ..moveTo(cx - w * 0.052, mouthStartY)
      ..quadraticBezierTo(cx, mouthControlY, cx + w * 0.052, mouthStartY);
    canvas.drawPath(
      mouthPath,
      Paint()
        ..color = Color.lerp(
          accentOrange,
          eyeWhite,
          thinkTransition,
        )!
        ..strokeWidth = w * 0.024
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();

    // 5. Blue arms
    final Paint armStrokePaint = Paint()
      ..color = robotBlue
      ..strokeWidth = w * 0.074
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final Path leftArmPath = Path()
      ..moveTo(cx - w * 0.18, h * 0.56)
      ..cubicTo(
        cx - w * 0.32,
        h * 0.58,
        cx - w * 0.31,
        h * 0.69,
        cx - w * 0.285,
        h * 0.77,
      );
    canvas.drawPath(leftArmPath, armStrokePaint);

    // Right arm raised waving (matching Figma prototype)
    final Offset wavingControl = Offset(
      cx + w * 0.35,
      h * 0.56 + h * 0.015 * armWave,
    );
    final Offset wavingHand = Offset(
      cx + w * 0.36 + w * 0.045 * armWave,
      h * 0.38 + h * 0.035 * armWave,
    );

    final Offset scratchingControl = Offset(
      cx + w * 0.45,
      h * 0.45 + h * 0.015 * headScratch,
    );
    final Offset scratchingHand = Offset(
      cx + w * 0.285,
      h * 0.315 + h * 0.032 * headScratch,
    );

    final Offset rightArmControl = Offset.lerp(
      wavingControl,
      scratchingControl,
      thinkTransition,
    )!;
    final Offset rightHandCenter = Offset.lerp(
      wavingHand,
      scratchingHand,
      thinkTransition,
    )!;

    final Path rightArmPath = Path()
      ..moveTo(cx + w * 0.18, h * 0.57)
      ..quadraticBezierTo(
        rightArmControl.dx,
        rightArmControl.dy,
        rightHandCenter.dx,
        rightHandCenter.dy,
      );
    canvas.drawPath(rightArmPath, armStrokePaint);

    canvas.drawCircle(
      rightHandCenter,
      w * 0.048,
      bluePaint,
    );

    // 6. Lower blue legs
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx - w * 0.105, h * 0.865),
          width: w * 0.095,
          height: h * 0.13,
        ),
        Radius.circular(w * 0.045),
      ),
      bluePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + w * 0.105, h * 0.865),
          width: w * 0.095,
          height: h * 0.13,
        ),
        Radius.circular(w * 0.045),
      ),
      bluePaint,
    );

    // 7. Rounded dark torso with central orange core
    final RRect torsoRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.675),
        width: w * 0.48,
        height: h * 0.345,
      ),
      Radius.circular(w * 0.125),
    );
    canvas.drawRRect(torsoRect, darkPaint);

    canvas.drawCircle(
      Offset(cx, h * 0.675),
      w * 0.095,
      orangePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _WelcomeRobotPainter oldDelegate) {
    return oldDelegate.eyeOpenFactor != eyeOpenFactor ||
        oldDelegate.thinkingProgress != thinkingProgress ||
        oldDelegate.thinkTransition != thinkTransition ||
        oldDelegate.armWave != armWave ||
        oldDelegate.headScratch != headScratch;
  }
}
