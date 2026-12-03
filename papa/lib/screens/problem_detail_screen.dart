import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'quiz_screen.dart';

class ProblemDetailScreen extends StatefulWidget {
  final int problemId;

  const ProblemDetailScreen({super.key, required this.problemId});

  @override
  State<ProblemDetailScreen> createState() => _ProblemDetailScreenState();
}

class _ProblemDetailScreenState extends State<ProblemDetailScreen> {
  late Future<Map<String, dynamic>> _problemFuture;

  // Color palette matching the Figma prototype
  static const Color _primaryBlue = Color(0xFF0047FF);
  static const Color _softBlueBg = Color(0xFFEEF3FF);
  static const Color _badgeBlueBg = Color(0xFFE5EDFF);
  static const Color _badgeBlueText = Color(0xFF0047FF);
  static const Color _badgeNeutralBg = Color(0xFFF1F5F9);
  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textMuted = Color(0xFF475569);
  static const Color _textSubtle = Color(0xFF64748B);
  static const Color _borderLight = Color(0xFFE2E8F0);

  // Difficulty colors (easy -> green, medium -> yellow, hard -> red)
  static const Color _easyGreen = Color(0xFF16A34A);
  static const Color _mediumYellow = Color(0xFFEAB308);
  static const Color _hardRed = Color(0xFFDC2626);

  @override
  void initState() {
    super.initState();
    _problemFuture = _fetchProblemDetails();
  }

  Future<Map<String, dynamic>> _fetchProblemDetails() async {
    try {
      final response = await Supabase.instance.client
          .from('problems')
          .select(
            'id, title, summary, topic, difficulty, logic, contest, year, questions(id)',
          )
          .eq('id', widget.problemId)
          .single()
          .timeout(const Duration(seconds: 8));

      return response;
    } catch (_) {
      final response = await Supabase.instance.client
          .from('problems')
          .select('id, title, summary, topic, difficulty, logic, contest, year')
          .eq('id', widget.problemId)
          .single()
          .timeout(const Duration(seconds: 8));

      return response;
    }
  }

  void _retryFetch() {
    setState(() {
      _problemFuture = _fetchProblemDetails();
    });
  }

  // Maps raw database topic keys to localized display labels
  String _formatTopic(String? rawTopic) {
    if (rawTopic == null || rawTopic.trim().isEmpty) {
      return 'Lógica Geral';
    }
    const topicMap = {
      'simulation': 'Simulação',
      'sorting': 'Ordenação',
      'complete_search': 'Busca Completa',
      'two_pointers': 'Dois Ponteiros',
      'prefix_sum': 'Soma de Prefixos',
      'ad_hoc': 'Geometria Básica',
      'greedy': 'Algoritmo Guloso',
      'recursion': 'Recursão',
      'other': 'Outros',
    };
    final key = rawTopic.trim().toLowerCase();
    return topicMap[key] ?? rawTopic;
  }

  // Fixed "Bronze" label; difficulty is conveyed by signal bars and color
  String _formatDifficultyLabel(String? difficulty) {
    return 'Bronze';
  }

  int _difficultyLevel(String? difficulty) {
    switch (difficulty?.toLowerCase()) {
      case 'easy':
        return 1;
      case 'medium':
        return 2;
      case 'hard':
        return 3;
      default:
        return 1;
    }
  }

  Color _difficultyColor(String? difficulty) {
    switch (difficulty?.toLowerCase()) {
      case 'easy':
        return _easyGreen;
      case 'medium':
        return _mediumYellow;
      case 'hard':
        return _hardRed;
      default:
        return _easyGreen;
    }
  }

  // Extracts numbered steps from the database `logic` column
  List<String> _parseLogicSteps(String? rawLogic) {
    if (rawLogic == null || rawLogic.trim().isEmpty) {
      return const [
        'Encontre os limites externos: pegue o menor X, maior X, menor Y e maior Y.',
        'Calcule largura e altura totais: subtraia os extremos de cada eixo.',
      ];
    }

    // Handle both real newlines and literal '\n' sequences from seed.sql
    final normalized = rawLogic.replaceAll(r'\n', '\n');
    final lines = normalized
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    return lines.map((line) {
      // Strip prefixes such as "1. ", "2) ", or "- "
      return line.replaceFirst(RegExp(r'^(\d+[\.\)\-]\s*|\-\s*)'), '');
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: FutureBuilder<Map<String, dynamic>>(
              future: _problemFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return _buildLoadingState();
                }

                if (snapshot.hasError || !snapshot.hasData) {
                  return _buildErrorState(context);
                }

                return _buildNormalState(context, snapshot.data!);
              },
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // A. NORMAL STATE (detalhes_problema_normal)
  // ===========================================================================
  Widget _buildNormalState(BuildContext context, Map<String, dynamic> problem) {
    final int id = (problem['id'] as num?)?.toInt() ?? widget.problemId;
    final String title = (problem['title'] ?? 'Problema sem título').toString();
    final String summary = (problem['summary'] ?? 'Sem resumo disponível.')
        .toString();
    final String topic = _formatTopic(problem['topic']?.toString());
    final String? difficulty = problem['difficulty']?.toString();
    final String contest = (problem['contest'] ?? '').toString().trim();
    final String year = (problem['year'] ?? '').toString().trim();

    final steps = _parseLogicSteps(problem['logic']?.toString());

    final dynamic rawQuestions = problem['questions'];
    final int questionCount = (rawQuestions is List && rawQuestions.isNotEmpty)
        ? rawQuestions.length
        : (steps.isNotEmpty ? steps.length : 3);
    final String questionsLabel = questionCount == 1
        ? '1 pergunta de lógica'
        : '$questionCount perguntas de lógica';

    final String sourceDetails = [
      'PAPA Bronze',
      if (contest.isNotEmpty || year.isNotEmpty)
        [contest, year].where((s) => s.isNotEmpty).join(' '),
      questionsLabel,
    ].join(' • ');

    return Column(
      children: [
        _buildTopBar(context),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 2. Top badges (Topic and Difficulty)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _badgeBlueBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          topic,
                          style: GoogleFonts.inter(
                            color: _badgeBlueText,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _badgeNeutralBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _SignalBarsIcon(
                            activeBars: _difficultyLevel(difficulty),
                            activeColor: _difficultyColor(difficulty),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _formatDifficultyLabel(difficulty),
                            style: GoogleFonts.inter(
                              color: _textDark,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 3. Problem header (Numbered title + metadata)
                Text(
                  '$id. $title',
                  style: GoogleFonts.poppins(
                    color: _textDark,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sourceDetails,
                  style: GoogleFonts.inter(
                    color: _textSubtle,
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 18),

                // 4. Summary card ("RESUMO DO PROBLEMA")
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: _softBlueBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'RESUMO DO PROBLEMA',
                        style: GoogleFonts.poppins(
                          color: _primaryBlue,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        summary,
                        textAlign: TextAlign.justify,
                        style: GoogleFonts.inter(
                          color: _textDark,
                          fontSize: 14.5,
                          height: 1.48,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 5. Reasoning section ("Como pensar na lógica")
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _borderLight, width: 1.2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Illustrative subcard with robot mascot and initial tip
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: _softBlueBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const _RobotIllustration(
                              mood: _RobotMood.happyFullBody,
                              width: 58,
                              height: 70,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Como pensar na lógica',
                                    style: GoogleFonts.poppins(
                                      color: _textDark,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Olhe para os extremos antes de escrever qualquer fórmula!',
                                    textAlign: TextAlign.justify,
                                    style: GoogleFonts.inter(
                                      color: _textMuted,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w400,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Sequential numbered steps in blue circles
                      ...List.generate(steps.length, (index) {
                        final stepText = steps[index];
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: index == steps.length - 1 ? 0 : 14,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                margin: const EdgeInsets.only(top: 1),
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  color: _primaryBlue,
                                  shape: BoxShape.circle,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '${index + 1}',
                                      style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  stepText,
                                  textAlign: TextAlign.justify,
                                  style: GoogleFonts.inter(
                                    color: _textDark,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // 6. Fixed bottom CTA button ("Iniciar quiz")
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFF1F5F9), width: 1)),
          ),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        QuizScreen(problemId: id, problemTitle: title),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                'Iniciar quiz',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // B. LOADING STATE (detalhes_problema_loading)
  // ===========================================================================
  Widget _buildLoadingState() {
    return Column(
      children: [
        // AppBar skeleton
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
          child: Row(
            children: [
              _buildSkeletonBox(width: 38, height: 38, radius: 12),
              const SizedBox(width: 12),
              _buildSkeletonBox(width: 170, height: 18, radius: 9),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Badges skeleton
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildSkeletonBox(width: 118, height: 28, radius: 14),
                    _buildSkeletonBox(width: 88, height: 28, radius: 14),
                  ],
                ),
                const SizedBox(height: 16),

                // Title and subtitle skeleton
                _buildSkeletonBox(width: 220, height: 24, radius: 8),
                const SizedBox(height: 8),
                _buildSkeletonBox(width: 160, height: 14, radius: 7),
                const SizedBox(height: 18),

                // Central card with robot illustration and loading copy
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 28,
                  ),
                  decoration: BoxDecoration(
                    color: _softBlueBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _RobotIllustration(
                        mood: _RobotMood.thinkingHead,
                        width: 88,
                        height: 74,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Preparando o raciocínio...',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          color: _textDark,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Logic steps skeleton below
                _buildSkeletonBox(
                  width: double.infinity,
                  height: 310,
                  radius: 18,
                ),
              ],
            ),
          ),
        ),

        // Bottom fixed button skeleton
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: _buildSkeletonBox(
            width: double.infinity,
            height: 52,
            radius: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildSkeletonBox({
    required double width,
    required double height,
    required double radius,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: _softBlueBg,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  // ===========================================================================
  // C. ERROR STATE (detalhes_problema_erro)
  // ===========================================================================
  Widget _buildErrorState(BuildContext context) {
    const double contentMaxWidth = 250.0;

    return Column(
      children: [
        _buildTopBar(context),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 40,
                ),
                decoration: BoxDecoration(
                  color: _softBlueBg,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const _RobotIllustration(
                      mood: _RobotMood.sadHead,
                      width: 116,
                      height: 102,
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Não abriu o enunciado',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        color: _textDark,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: contentMaxWidth,
                      child: Text(
                        'Quase lá! Tivemos um problema para buscar os detalhes deste desafio.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          color: _textMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          height: 1.45,
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: contentMaxWidth,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _retryFetch,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            minimumSize: const Size.fromHeight(52),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            'Tentar novamente',
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // TOP APP BAR (Custom AppBar matching Figma)
  // ===========================================================================
  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: Row(
        children: [
          InkWell(
            onTap: () => Navigator.of(context).pop(),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _softBlueBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.chevron_left_rounded,
                color: _textDark,
                size: 26,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Detalhes do problema',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                color: _textDark,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// UI HELPER WIDGETS & VECTOR ILLUSTRATIONS
// =============================================================================

/// Signal-bars icon representing difficulty inside the "Bronze" badge.
/// Color adapts by difficulty: green (easy), yellow (medium), red (hard).
class _SignalBarsIcon extends StatelessWidget {
  final int activeBars; // 1 a 3
  final Color activeColor;

  const _SignalBarsIcon({required this.activeBars, required this.activeColor});

  @override
  Widget build(BuildContext context) {
    const Color inactiveColor = Color(0xFFCBD5E1);

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _buildBar(
          height: 6,
          isActive: activeBars >= 1,
          activeColor: activeColor,
          inactiveColor: inactiveColor,
        ),
        const SizedBox(width: 2.5),
        _buildBar(
          height: 10,
          isActive: activeBars >= 2,
          activeColor: activeColor,
          inactiveColor: inactiveColor,
        ),
        const SizedBox(width: 2.5),
        _buildBar(
          height: 14,
          isActive: activeBars >= 3,
          activeColor: activeColor,
          inactiveColor: inactiveColor,
        ),
      ],
    );
  }

  Widget _buildBar({
    required double height,
    required bool isActive,
    required Color activeColor,
    required Color inactiveColor,
  }) {
    return Container(
      width: 3.2,
      height: height,
      decoration: BoxDecoration(
        color: isActive ? activeColor : inactiveColor,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

enum _RobotMood { happyFullBody, thinkingHead, sadHead }

/// Vector illustration of the PAPA robot mascot matching all 3 Figma states
class _RobotIllustration extends StatefulWidget {
  final _RobotMood mood;
  final double width;
  final double height;

  const _RobotIllustration({
    required this.mood,
    required this.width,
    required this.height,
  });

  @override
  State<_RobotIllustration> createState() => _RobotIllustrationState();
}

class _RobotIllustrationState extends State<_RobotIllustration>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  final Stopwatch _stopwatch = Stopwatch();

  @override
  void initState() {
    super.initState();
    _setupAnimation();
  }

  @override
  void didUpdateWidget(covariant _RobotIllustration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mood != widget.mood) {
      _setupAnimation();
    }
  }

  void _setupAnimation() {
    _stopwatch
      ..reset()
      ..start();
    _controller ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _stopwatch.stop();
    _controller?.dispose();
    super.dispose();
  }

  // Computes vertical eye openness: 2 quick blinks followed by an open interval
  double _computeEyeOpenFactor(double t) {
    // 1st quick blink: t in [0.04, 0.12]
    if (t >= 0.04 && t <= 0.12) {
      final local = (t - 0.04) / 0.08; // 0 -> 1
      final closeAmount = 1.0 - (2.0 * local - 1.0).abs(); // 0 -> 1 -> 0
      return 1.0 - 0.88 * closeAmount;
    }
    // 2nd quick blink: t in [0.16, 0.24]
    if (t >= 0.16 && t <= 0.24) {
      final local = (t - 0.16) / 0.08; // 0 -> 1
      final closeAmount = 1.0 - (2.0 * local - 1.0).abs(); // 0 -> 1 -> 0
      return 1.0 - 0.88 * closeAmount;
    }
    // Open eyes interval for the rest of the cycle
    return 1.0;
  }

  // Computes antenna tip blink between orange (0.0) and white (1.0)
  double _computeAntennaBlinkFactor(double t) {
    // Blinks 3 times per 2.4s cycle (alternates between orange and white every 800ms)
    final cycle = (t * 3.0) % 1.0;
    return 1.0 - (2.0 * cycle - 1.0).abs();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: CustomPaint(painter: _RobotPainter(mood: widget.mood)),
      );
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = controller.value;
        final double elapsedSec = _stopwatch.elapsedMilliseconds / 1000.0;

        double fullBodyThinkTransition = 0.0;
        double fullBodyArmWave = 0.0;
        double fullBodyHeadScratch = 0.0;
        double thinkingProgress = 0.0;

        if (widget.mood == _RobotMood.happyFullBody) {
          if (elapsedSec < 3.0) {
            // First 3s: waves raised pointing arm toward the logic section
            fullBodyThinkTransition = 0.0;
            fullBodyArmWave = math.sin(elapsedSec * math.pi * 3.0);
          } else if (elapsedSec < 3.5) {
            // Smooth 0.5s transition tilting head and raising hand to head
            final raw = ((elapsedSec - 3.0) / 0.5).clamp(0.0, 1.0);
            fullBodyThinkTransition = Curves.easeInOut.transform(raw);
          } else {
            // Continuous thinking loop thereafter
            fullBodyThinkTransition = 1.0;
            final thinkSec = elapsedSec - 3.5;
            fullBodyHeadScratch = math.sin(thinkSec * math.pi * 4.5);
            thinkingProgress = (thinkSec / 1.2) % 1.0;
          }
        } else if (widget.mood == _RobotMood.thinkingHead) {
          thinkingProgress = (t * 2.0) % 1.0;
        }

        return SizedBox(
          width: widget.width,
          height: widget.height,
          child: CustomPaint(
            painter: _RobotPainter(
              mood: widget.mood,
              eyeOpenFactor: _computeEyeOpenFactor(t),
              antennaWhiteFactor: widget.mood == _RobotMood.sadHead
                  ? _computeAntennaBlinkFactor(t)
                  : 0.0,
              thinkingProgress: thinkingProgress,
              fullBodyThinkTransition: fullBodyThinkTransition,
              fullBodyArmWave: fullBodyArmWave,
              fullBodyHeadScratch: fullBodyHeadScratch,
            ),
          ),
        );
      },
    );
  }
}

class _RobotPainter extends CustomPainter {
  final _RobotMood mood;
  final double eyeOpenFactor;
  final double antennaWhiteFactor;
  final double thinkingProgress;
  final double fullBodyThinkTransition;
  final double fullBodyArmWave;
  final double fullBodyHeadScratch;

  _RobotPainter({
    required this.mood,
    this.eyeOpenFactor = 1.0,
    this.antennaWhiteFactor = 0.0,
    this.thinkingProgress = 0.0,
    this.fullBodyThinkTransition = 0.0,
    this.fullBodyArmWave = 0.0,
    this.fullBodyHeadScratch = 0.0,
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

    if (mood == _RobotMood.happyFullBody) {
      // Full-body variant ("Como pensar na lógica")
      final double cx = w * 0.43;

      // 0. Thought bubbles rising diagonally after entering the thinking pose
      if (fullBodyThinkTransition > 0.6) {
        final double bubbleVisibility = ((fullBodyThinkTransition - 0.6) / 0.4)
            .clamp(0.0, 1.0);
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

      // Head group (tilts slightly right while thinking)
      canvas.save();
      final Offset headPivot = Offset(cx, h * 0.42);
      canvas.translate(headPivot.dx, headPivot.dy);
      canvas.rotate(0.14 * fullBodyThinkTransition);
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
      canvas.drawCircle(Offset(cx, h * 0.09), w * 0.044, orangePaint);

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

      // 4. Light eyes (blinking) and mouth (smile -> neutral expression while thinking)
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

      final double mouthStartY = h * (0.322 + 0.008 * fullBodyThinkTransition);
      final double mouthControlY =
          h * (0.355 - 0.025 * fullBodyThinkTransition);
      final Path mouthPath = Path()
        ..moveTo(cx - w * 0.052, mouthStartY)
        ..quadraticBezierTo(cx, mouthControlY, cx + w * 0.052, mouthStartY);
      canvas.drawPath(
        mouthPath,
        Paint()
          ..color = Color.lerp(accentOrange, eyeWhite, fullBodyThinkTransition)!
          ..strokeWidth = w * 0.024
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );

      canvas.restore();

      // 5. Blue arms (drawn behind the torso so shoulders connect cleanly)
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

      final Offset pointingControl = Offset(
        cx + w * 0.34,
        h * 0.57 + h * 0.02 * fullBodyArmWave,
      );
      final Offset pointingHand = Offset(
        cx + w * 0.44 + w * 0.025 * fullBodyArmWave,
        h * 0.495 + h * 0.048 * fullBodyArmWave,
      );

      final Offset scratchingControl = Offset(
        cx + w * 0.45,
        h * 0.45 + h * 0.015 * fullBodyHeadScratch,
      );
      final Offset scratchingHand = Offset(
        cx + w * 0.285,
        h * 0.315 + h * 0.032 * fullBodyHeadScratch,
      );

      final Offset rightArmControl = Offset.lerp(
        pointingControl,
        scratchingControl,
        fullBodyThinkTransition,
      )!;
      final Offset rightHandCenter = Offset.lerp(
        pointingHand,
        scratchingHand,
        fullBodyThinkTransition,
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

      canvas.drawCircle(rightHandCenter, w * 0.052, bluePaint);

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

      canvas.drawCircle(Offset(cx, h * 0.675), w * 0.095, orangePaint);
      return;
    }

    // =========================================================================
    // Large Head Variant (Loading - State 2 | Error - State 3)
    // On the loading screen (h = 74), the blue head is ~46.2px tall
    // =========================================================================
    final double cx = mood == _RobotMood.thinkingHead ? w * 0.48 : w * 0.50;
    final double headCenterY = h * 0.625;
    final double headWidth = w * 0.68;
    final double headHeight = h * 0.625; // 74 * 0.625 = 46.25px in Loading

    // 1. Antenna stem
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.24),
          width: w * 0.036,
          height: h * 0.16,
        ),
        const Radius.circular(2),
      ),
      darkPaint,
    );

    // 2. Antenna tip (blinks between orange and white on the error screen)
    final Paint antennaPaint = Paint()
      ..color = Color.lerp(accentOrange, Colors.white, antennaWhiteFactor)!
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, h * 0.135), w * 0.062, antennaPaint);

    // 3. Thought bubbles rising diagonally and growing before fading out (Loading)
    if (mood == _RobotMood.thinkingHead) {
      final Offset startPos = Offset(cx + w * 0.255, h * 0.28);
      final Offset endPos = Offset(cx + w * 0.365, h * 0.17);
      final double maxRadius = w * 0.036;

      for (int i = 0; i < 2; i++) {
        final double phase = (thinkingProgress + i * 0.5) % 1.0;
        final Offset center = Offset.lerp(startPos, endPos, phase)!;

        // Grows progressively up to 85% of the path, then fades out at the top
        final double growth = (phase / 0.85).clamp(0.0, 1.0);
        final double fadeOut = phase <= 0.85
            ? 1.0
            : 1.0 - ((phase - 0.85) / 0.15).clamp(0.0, 1.0);

        final double radius = maxRadius * growth * fadeOut;
        if (radius > 0.2) {
          final Paint bubblePaint = Paint()
            ..color = accentOrange.withValues(alpha: fadeOut)
            ..style = PaintingStyle.fill;
          canvas.drawCircle(center, radius, bubblePaint);
        }
      }
    }

    // 4. Pill-shaped dark side ears
    final double earOffsetX = (headWidth * 0.5) + (w * 0.046);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx - earOffsetX, h * 0.61),
          width: w * 0.066,
          height: h * 0.255,
        ),
        Radius.circular(w * 0.035),
      ),
      darkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + earOffsetX, h * 0.61),
          width: w * 0.066,
          height: h * 0.255,
        ),
        Radius.circular(w * 0.035),
      ),
      darkPaint,
    );

    // 5. Taller rounded blue head
    final RRect headRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, headCenterY),
        width: headWidth,
        height: headHeight,
      ),
      Radius.circular(h * 0.21),
    );
    canvas.drawRRect(headRect, bluePaint);

    // 6. Dark inner visor positioned in the upper/center half of the head
    final double visorCenterY = h * 0.555;
    final RRect visorRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, visorCenterY),
        width: w * 0.525,
        height: h * 0.33,
      ),
      Radius.circular(h * 0.115),
    );
    canvas.drawRRect(visorRect, darkPaint);

    // 7. White eyes (with blinking animation on the error screen)
    final double eyeY = h * 0.52;
    final double eyeDiameter = w * 0.096;
    final double eyeHeight = (eyeDiameter * eyeOpenFactor).clamp(
      h * 0.018,
      eyeDiameter,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx - w * 0.135, eyeY),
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
          center: Offset(cx + w * 0.135, eyeY),
          width: eyeDiameter,
          height: eyeHeight,
        ),
        Radius.circular(eyeDiameter * 0.5),
      ),
      whitePaint,
    );

    // 8. State-dependent mouth (flat white on Loading / wavy orange on Error)
    if (mood == _RobotMood.thinkingHead) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, h * 0.625),
            width: w * 0.125,
            height: h * 0.036,
          ),
          Radius.circular(h * 0.02),
        ),
        whitePaint,
      );
    } else if (mood == _RobotMood.sadHead) {
      final Path mouthPath = Path();
      final double startX = cx - w * 0.092;
      final double endX = cx + w * 0.092;
      final double mouthY = h * 0.618;

      mouthPath.moveTo(startX, mouthY);
      mouthPath.quadraticBezierTo(
        cx - w * 0.046,
        mouthY - h * 0.055,
        cx,
        mouthY,
      );
      mouthPath.quadraticBezierTo(
        cx + w * 0.046,
        mouthY + h * 0.055,
        endX,
        mouthY - h * 0.005,
      );

      canvas.drawPath(
        mouthPath,
        Paint()
          ..color = accentOrange
          ..strokeWidth = w * 0.034
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RobotPainter oldDelegate) {
    return oldDelegate.mood != mood ||
        oldDelegate.eyeOpenFactor != eyeOpenFactor ||
        oldDelegate.antennaWhiteFactor != antennaWhiteFactor ||
        oldDelegate.thinkingProgress != thinkingProgress ||
        oldDelegate.fullBodyThinkTransition != fullBodyThinkTransition ||
        oldDelegate.fullBodyArmWave != fullBodyArmWave ||
        oldDelegate.fullBodyHeadScratch != fullBodyHeadScratch;
  }
}
