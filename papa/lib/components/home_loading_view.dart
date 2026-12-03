import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Full-screen skeleton placeholder for the home screen (`home_papa_loading`
/// Figma frame). Shown until profile, problems, progress, and trails arrive so
/// fallback text like `"Estudante"` never flickers.
class HomeLoadingView extends StatelessWidget {
  const HomeLoadingView({super.key});

  static const _blockColor = Color(0xFFEAF0FF);
  static const _lightBlockColor = Color(0xFFF2F6FF);

  /// Height of the home trail card (`TrailHomeCard`) on a mobile viewport.
  static const trailCardHeight = 248.0;

  static Widget _placeholderBox(
    double height, {
    double? width,
    Color color = _blockColor,
    double radius = 16,
  }) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Carregando seus problemas',
      liveRegion: true,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: logo and streak pill
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  _placeholderBox(32, width: 100, radius: 12),
                  const Spacer(),
                  _placeholderBox(28, width: 72, radius: 14),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Welcome card: loading message and robot head
            Container(
              constraints: const BoxConstraints(minHeight: 128),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              decoration: BoxDecoration(
                color: _blockColor,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Carregando seus\nproblemas...',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _placeholderBox(
                          12,
                          width: 110,
                          color: Colors.white,
                          radius: 6,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Crop to the robot's head only
                  SizedBox(
                    width: 70,
                    height: 64,
                    child: ClipRect(
                      child: OverflowBox(
                        maxWidth: 92,
                        maxHeight: double.infinity,
                        // Frame only the head (waving hand stays outside)
                        alignment: const Alignment(-0.45, -1),
                        child: Image.asset(
                          'assets/images/robo_papa.png',
                          width: 92,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Trail card placeholder matching real height
            _placeholderBox(trailCardHeight, radius: 24),
            const SizedBox(height: 20),

            // Progress section placeholder
            _placeholderBox(16, width: 120, radius: 8),
            const SizedBox(height: 10),
            _placeholderBox(96, color: _lightBlockColor, radius: 20),
            const SizedBox(height: 20),

            // Available problems section placeholder
            _placeholderBox(16, width: 160, radius: 8),
            const SizedBox(height: 12),
            for (var i = 0; i < 3; i++) ...[
              _placeholderBox(84, radius: 20),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}
