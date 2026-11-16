import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProblemDetailScreen extends StatefulWidget {
  final int problemId;

  const ProblemDetailScreen({
    super.key,
    required this.problemId,
  });

  @override
  State<ProblemDetailScreen> createState() => _ProblemDetailScreenState();
}

class _ProblemDetailScreenState extends State<ProblemDetailScreen> {
  late Future<Map<String, dynamic>> _problemFuture;

  // Paleta de cores fiel ao protótipo do Figma
  static const Color _primaryBlue = Color(0xFF0047FF);
  static const Color _softBlueBg = Color(0xFFEEF3FF);
  static const Color _badgeBlueBg = Color(0xFFE5EDFF);
  static const Color _badgeBlueText = Color(0xFF0047FF);
  static const Color _badgeNeutralBg = Color(0xFFF1F5F9);
  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textMuted = Color(0xFF475569);
  static const Color _textSubtle = Color(0xFF64748B);
  static const Color _borderLight = Color(0xFFE2E8F0);
  static const Color _terminalBg = Color(0xFF111827);
  static const Color _terminalOrange = Color(0xFFFF6B4A);

  // Cores de dificuldade (easy -> verde, medium -> amarelo, hard -> vermelho)
  static const Color _easyGreen = Color(0xFF16A34A);
  static const Color _mediumYellow = Color(0xFFEAB308);
  static const Color _hardRed = Color(0xFFDC2626);

  @override
  void initState() {
    super.initState();
    _problemFuture = _fetchProblemDetails();
  }

  Future<Map<String, dynamic>> _fetchProblemDetails() async {
    final response = await Supabase.instance.client
        .from('problems')
        .select('id, title, summary, topic, difficulty, logic, contest, year')
        .eq('id', widget.problemId)
        .single();

    return response;
  }

  void _retryFetch() {
    setState(() {
      _problemFuture = _fetchProblemDetails();
    });
  }

  // Formata o tópico vindo do banco para exibição amigável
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

  // Rótulo fixo "Bronze"; a dificuldade é representada pelas barras e cores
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

  // Extrai os passos numerados da coluna 'logic' do banco
  List<_LogicStep> _parseLogicSteps(String? rawLogic) {
    if (rawLogic == null || rawLogic.trim().isEmpty) {
      return [
        const _LogicStep(
          title: 'Encontre os limites externos',
          subtitle: 'Pegue o menor X, maior X, menor Y e maior Y.',
        ),
        const _LogicStep(
          title: 'Calcule largura e altura totais',
          subtitle: 'Subtraia os extremos de cada eixo.',
        ),
      ];
    }

    // Trata tanto quebras de linha reais quanto '\n' literal salvo no seed.sql
    final normalized = rawLogic.replaceAll(r'\n', '\n');
    final lines = normalized
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    return lines.map((line) {
      // Remove prefixos como "1. ", "2) ", "- "
      final cleaned = line.replaceFirst(RegExp(r'^(\d+[\.\)\-]\s*|\-\s*)'), '');

      // Se a frase tiver dois-pontos ou vírgula separando ideia central e detalhe,
      // divide em título em negrito e subtítulo explicativo como no Figma
      final colonIndex = cleaned.indexOf(':');
      if (colonIndex > 0 && colonIndex < cleaned.length - 1) {
        return _LogicStep(
          title: cleaned.substring(0, colonIndex).trim(),
          subtitle: cleaned.substring(colonIndex + 1).trim(),
        );
      }

      final commaIndex = cleaned.indexOf(',');
      if (commaIndex > 12 && commaIndex < 48 && commaIndex < cleaned.length - 1) {
        return _LogicStep(
          title: cleaned.substring(0, commaIndex).trim(),
          subtitle: cleaned.substring(commaIndex + 1).trim(),
        );
      }

      return _LogicStep(title: cleaned, subtitle: null);
    }).toList();
  }

  // Retorna as linhas do bloco de código estilizado de acordo com o problema
  List<_CodeLine> _getCodeLinesForProblem(Map<String, dynamic> problem) {
    final id = problem['id'];
    final title = (problem['title'] ?? '').toString().toLowerCase();

    if (id == 1 || title.contains('cerca') || title.contains('cercado')) {
      return const [
        _CodeLine('largura = maxX - minX'),
        _CodeLine('altura = maxY - minY'),
        _CodeLine('lado = max(largura, altura)', isHighlighted: true),
      ];
    } else if (id == 2 || title.contains('leite')) {
      return const [
        _CodeLine('espacoLivre = capDestino - leiteDestino'),
        _CodeLine('transferir = min(leiteOrigem, espacoLivre)'),
        _CodeLine('leiteDestino += transferir', isHighlighted: true),
      ];
    } else if (id == 3 || title.contains('concha')) {
      return const [
        _CodeLine('se (pedrinha == a) pedrinha = b'),
        _CodeLine('senao se (pedrinha == b) pedrinha = a'),
        _CodeLine('se (palpite == pedrinha) pontos++', isHighlighted: true),
      ];
    }

    return const [
      _CodeLine('largura = maxX - minX'),
      _CodeLine('altura = maxY - minY'),
      _CodeLine('lado = max(largura, altura)', isHighlighted: true),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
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
    );
  }

  // ===========================================================================
  // A. ESTADO NORMAL (detalhes_problema_normal)
  // ===========================================================================
  Widget _buildNormalState(BuildContext context, Map<String, dynamic> problem) {
    final int id = (problem['id'] as num?)?.toInt() ?? widget.problemId;
    final String title = (problem['title'] ?? 'Problema sem título').toString();
    final String summary =
        (problem['summary'] ?? 'Sem resumo disponível.').toString();
    final String topic = _formatTopic(problem['topic']?.toString());
    final String? difficulty = problem['difficulty']?.toString();
    final String contest = (problem['contest'] ?? '').toString().trim();
    final String year = (problem['year'] ?? '').toString().trim();

    final String sourceDetails = [
      'USACO Bronze',
      if (contest.isNotEmpty || year.isNotEmpty)
        [contest, year].where((s) => s.isNotEmpty).join(' '),
      '3 perguntas de lógica',
    ].join(' • ');

    final steps = _parseLogicSteps(problem['logic']?.toString());
    final codeLines = _getCodeLinesForProblem(problem);

    return Column(
      children: [
        _buildTopBar(context),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 2. Badges Superiores (Tópico e Nível/Dificuldade)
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

                // 3. Cabeçalho do Problema (Título numerado + Metadados)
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

                // 4. Card de Resumo ("RESUMO DO PROBLEMA")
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
                          fontSize: 12,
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

                // 5. Seção de Raciocínio ("Como pensar na lógica")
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
                      // Subcard ilustrativo com robô e dica inicial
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

                      // Passos sequenciais numerados em círculos azuis
                      ...List.generate(steps.length, (index) {
                        final step = steps[index];
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: index == steps.length - 1 ? 18 : 14,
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
                                child: Text(
                                  '${index + 1}',
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      step.title,
                                      textAlign: TextAlign.justify,
                                      style: step.subtitle != null
                                          ? GoogleFonts.poppins(
                                              color: _textDark,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              height: 1.35,
                                            )
                                          : GoogleFonts.inter(
                                              color: _textDark,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w400,
                                              height: 1.35,
                                            ),
                                    ),
                                    if (step.subtitle != null) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        step.subtitle!,
                                        textAlign: TextAlign.justify,
                                        style: GoogleFonts.inter(
                                          color: _textMuted,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w400,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),

                      // Bloco de Código Estilizado (formato terminal escuro)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: _terminalBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: codeLines.map((line) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2.5),
                              child: Text(
                                line.code,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13,
                                  height: 1.4,
                                  fontWeight: line.isHighlighted
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: line.isHighlighted
                                      ? _terminalOrange
                                      : const Color(0xFFE2E8F0),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // 6. Botão Inferior Fixo ("Iniciar quiz")
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
              top: BorderSide(color: Color(0xFFF1F5F9), width: 1),
            ),
          ),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Quiz do problema em breve!',
                      style: GoogleFonts.inter(),
                    ),
                    behavior: SnackBarBehavior.floating,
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
  // B. ESTADO DE CARREGAMENTO (detalhes_problema_loading)
  // ===========================================================================
  Widget _buildLoadingState() {
    return Column(
      children: [
        // Skeleton do cabeçalho (AppBar)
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
                // Skeleton das badges
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildSkeletonBox(width: 118, height: 28, radius: 14),
                    _buildSkeletonBox(width: 88, height: 28, radius: 14),
                  ],
                ),
                const SizedBox(height: 16),

                // Skeleton do título e subtítulo
                _buildSkeletonBox(width: 220, height: 24, radius: 8),
                const SizedBox(height: 8),
                _buildSkeletonBox(width: 160, height: 14, radius: 7),
                const SizedBox(height: 18),

                // Card central com ilustração do robô e "Preparando o raciocínio..."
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

                // Skeleton da seção de lógica abaixo
                _buildSkeletonBox(
                  width: double.infinity,
                  height: 310,
                  radius: 18,
                ),
              ],
            ),
          ),
        ),

        // Skeleton do botão fixo inferior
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
  // C. ESTADO DE ERRO (detalhes_problema_erro)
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
                    SizedBox(
                      width: contentMaxWidth,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _retryFetch,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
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
  // BARRA SUPERIOR (AppBar Customizada fiel ao Figma)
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
          Text(
            'Detalhes do problema',
            style: GoogleFonts.poppins(
              color: _textDark,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// COMPONENTES AUXILIARES DE UI E ILUSTRAÇÕES VETORIAIS
// =============================================================================

class _LogicStep {
  final String title;
  final String? subtitle;

  const _LogicStep({required this.title, this.subtitle});
}

class _CodeLine {
  final String code;
  final bool isHighlighted;

  const _CodeLine(this.code, {this.isHighlighted = false});
}

/// Ícone de barras de sinal (nível de dificuldade) do badge "Bronze"
/// Muda de cor conforme a dificuldade: verde (easy), amarelo (medium), vermelho (hard)
class _SignalBarsIcon extends StatelessWidget {
  final int activeBars; // 1 a 3
  final Color activeColor;

  const _SignalBarsIcon({
    required this.activeBars,
    required this.activeColor,
  });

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

enum _RobotMood {
  happyFullBody,
  thinkingHead,
  sadHead,
}

/// Ilustração vetorial do mascote robô do PAPA fiel aos 3 estados do Figma
class _RobotIllustration extends StatelessWidget {
  final _RobotMood mood;
  final double width;
  final double height;

  const _RobotIllustration({
    required this.mood,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _RobotPainter(mood: mood),
      ),
    );
  }
}

class _RobotPainter extends CustomPainter {
  final _RobotMood mood;

  _RobotPainter({required this.mood});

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
      // Versão de corpo inteiro ("Como pensar na lógica" - Imagem 1)
      final double cx = w * 0.43;

      // 1. Haste da antena e bolinha laranja no topo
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

      // 2. Cabeça azul arredondada (sem orelhas laterais, fiel à Imagem 1)
      final RRect headRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.315),
          width: w * 0.48,
          height: h * 0.265,
        ),
        Radius.circular(w * 0.115),
      );
      canvas.drawRRect(headRect, bluePaint);

      // 3. Visor escuro da cabeça
      final RRect visorRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.30),
          width: w * 0.37,
          height: h * 0.155,
        ),
        Radius.circular(w * 0.07),
      );
      canvas.drawRRect(visorRect, darkPaint);

      // 4. Olhos claros e sorriso laranja dentro do visor
      canvas.drawCircle(
        Offset(cx - w * 0.095, h * 0.288),
        w * 0.033,
        whitePaint,
      );
      canvas.drawCircle(
        Offset(cx + w * 0.095, h * 0.288),
        w * 0.033,
        whitePaint,
      );

      final Path smilePath = Path()
        ..moveTo(cx - w * 0.052, h * 0.322)
        ..quadraticBezierTo(cx, h * 0.355, cx + w * 0.052, h * 0.322);
      canvas.drawPath(
        smilePath,
        Paint()
          ..color = accentOrange
          ..strokeWidth = w * 0.024
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );

      // 5. Braços azuis (esquerdo caído curvo e direito acenando com mão redonda)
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

      final Path rightArmPath = Path()
        ..moveTo(cx + w * 0.18, h * 0.57)
        ..quadraticBezierTo(
          cx + w * 0.34,
          h * 0.57,
          cx + w * 0.43,
          h * 0.50,
        );
      canvas.drawPath(rightArmPath, armStrokePaint);

      // Mãozinha redonda na ponta do braço direito
      canvas.drawCircle(
        Offset(cx + w * 0.44, h * 0.495),
        w * 0.052,
        bluePaint,
      );

      // 6. Perninhas azuis inferiores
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

      // 7. Tronco escuro arredondado com círculo laranja central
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
      return;
    }

    // =========================================================================
    // Versão Cabeça Grande (Loading - Imagem 2 | Erro - Imagem 3)
    // Na tela de loading (h = 74), a cabeça azul fica com ~46.2 de altura
    // =========================================================================
    final double cx = mood == _RobotMood.thinkingHead ? w * 0.48 : w * 0.50;
    final double headCenterY = h * 0.625;
    final double headWidth = w * 0.68;
    final double headHeight = h * 0.625; // 74 * 0.625 = 46.25px no Loading

    // 1. Haste da antena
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

    // 2. Bolinha laranja da antena
    canvas.drawCircle(
      Offset(cx, h * 0.135),
      w * 0.062,
      orangePaint,
    );

    // 3. Pontinhos de pensamento no estado Loading (Imagem 2)
    if (mood == _RobotMood.thinkingHead) {
      canvas.drawCircle(
        Offset(cx + w * 0.285, h * 0.25),
        w * 0.023,
        orangePaint,
      );
      canvas.drawCircle(
        Offset(cx + w * 0.355, h * 0.18),
        w * 0.036,
        orangePaint,
      );
    }

    // 4. Orelhas laterais escuras em formato pílula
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

    // 5. Cabeça azul arredondada com altura maior
    final RRect headRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, headCenterY),
        width: headWidth,
        height: headHeight,
      ),
      Radius.circular(h * 0.21),
    );
    canvas.drawRRect(headRect, bluePaint);

    // 6. Visor interno escuro posicionado na metade superior/central da cabeça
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

    // 7. Olhos brancos
    final double eyeY = h * 0.52;
    canvas.drawCircle(
      Offset(cx - w * 0.135, eyeY),
      w * 0.048,
      whitePaint,
    );
    canvas.drawCircle(
      Offset(cx + w * 0.135, eyeY),
      w * 0.048,
      whitePaint,
    );

    // 8. Boca conforme o estado (Branca reta no Loading / Laranja ondulada no Erro)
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
    return oldDelegate.mood != mood;
  }
}
