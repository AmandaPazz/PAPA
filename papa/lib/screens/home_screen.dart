import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../components/header_widget.dart';
import '../components/home_loading_view.dart';
import '../components/problem_card_widget.dart';
import '../components/progress_card_widget.dart';
import '../components/progress_style.dart';
import '../components/section_title_widget.dart';
import '../components/trail_cards.dart';
import '../components/welcome_card_widget.dart';
import '../controllers/progress_controller.dart';
import '../controllers/trail_progress.dart';
import '../models/problem_progress.dart';
import '../services/auth_service.dart';
import '../services/progress_calculator.dart';
import 'login_screen.dart';
import 'problem_detail_screen.dart';
import 'problems_screen.dart';
import 'progress_screen.dart';

class HomeScreen extends StatefulWidget {
  final ProgressController? progressController;
  final VoidCallback? onOpenProblems;

  const HomeScreen({
    super.key,
    this.progressController,
    this.onOpenProblems,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();
  late final ProgressController _progressController =
      widget.progressController ?? ProgressController();

  late Future<List<dynamic>> _problemsFuture;
  String _userName = 'Estudante';

  // Show the full-screen loading skeleton until problems, profile, progress,
  // and trails have settled so fallback text never flickers.
  bool _isProfileReady = false;
  bool _areProblemsReady = false;

  bool get _isHomeReady {
    bool isLoaded(ProgressController controller) =>
        controller.profile != null || controller.errorMessage != null;
    return _isProfileReady &&
        _areProblemsReady &&
        isLoaded(_progressController) &&
        isLoaded(trailProgress);
  }

  @override
  void initState() {
    super.initState();
    _loadProblems();
    _problemsFuture.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (mounted) {
        setState(() {
          _areProblemsReady = true;
        });
      }
    });
    _loadProfile();
    _progressController.load();
    trailProgress.load();
  }

  @override
  void dispose() {
    if (widget.progressController == null) {
      _progressController.dispose();
    }
    super.dispose();
  }

  void _openProgress() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ProgressScreen(controller: _progressController),
      ),
    );
  }

  void _loadProblems() {
    setState(() {
      _problemsFuture = fetchProblems();
    });
  }

  Future<void> _loadProfile() async {
    UserProfile? profile;
    try {
      profile = await _authService.getCurrentUserProfile();
    } finally {
      if (mounted) {
        setState(() {
          if (profile != null) _userName = profile.displayUsername;
          _isProfileReady = true;
        });
      }
    }
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        backgroundColor: Colors.white,
        title: const Text('Sair da conta?'),
        content: const Text(
          'Você precisará entrar com seu e-mail e senha novamente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _authService.signOut();
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<List<dynamic>> fetchProblems() async {
    final prefs = await SharedPreferences.getInstance();

    try {
      final response = await Supabase.instance.client
          .from('problems')
          .select('id, title, difficulty, topic, summary, logic')
          .order('id', ascending: true);

      await prefs.setString('cache_problemas', jsonEncode(response));
      return response;
    } catch (error) {
      debugPrint('Error fetching problems from Supabase: $error');
      final cachedData = prefs.getString('cache_problemas');

      if (cachedData != null) {
        return jsonDecode(cachedData);
      } else {
        rethrow;
      }
    }
  }

  // Maps database difficulty values to localized labels and tag colors
  ({String label, Color textColor, Color bgColor}) _difficultyTagStyle(
    String? difficulty,
  ) {
    switch (difficulty?.trim().toLowerCase()) {
      case 'easy':
        return (
          label: 'Fácil',
          textColor: const Color(0xFF16A34A),
          bgColor: Colors.white,
        );
      case 'medium':
        return (
          label: 'Médio',
          textColor: const Color(0xFFFF4D00),
          bgColor: Colors.white,
        );
      case 'hard':
        return (
          label: 'Difícil',
          textColor: const Color(0xFFDC2626),
          bgColor: Colors.white,
        );
      default:
        return (
          label: 'Iniciante',
          textColor: const Color(0xFF0047FF),
          bgColor: Colors.white,
        );
    }
  }

  void _openProblemsCatalog() {
    if (widget.onOpenProblems != null) {
      widget.onOpenProblems!();
      return;
    }
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ProblemsScreen()));
  }

  Widget _buildCuratedProblemCard(
    Map<String, dynamic> problem, {
    bool inProgress = false,
  }) {
    final int? problemId = (problem['id'] as num?)?.toInt();
    final title = (problem['title'] ?? 'Sem título').toString();
    final tagStyle = _difficultyTagStyle(problem['difficulty']?.toString());
    final areaKey = ProgressCalculator.areaOf(problem['topic']?.toString());
    final categoryLabel = ProgressStyle.areaLabel(areaKey);
    final stepCount = _countLogicSteps(problem['logic']?.toString());
    final subtitle = inProgress
        ? 'Em andamento • $categoryLabel • $stepCount etapas'
        : '$categoryLabel • $stepCount etapas';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: ProblemCardWidget(
        status: tagStyle.label,
        statusColor: tagStyle.textColor,
        statusBgColor: tagStyle.bgColor,
        title: problemId != null ? '$problemId. $title' : title,
        description: subtitle,
        onTap: () {
          if (problemId != null) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ProblemDetailScreen(problemId: problemId),
              ),
            );
          }
        },
      ),
    );
  }

  // Counts non-empty lines in the `logic` column to display step count
  int _countLogicSteps(String? rawLogic) {
    if (rawLogic == null || rawLogic.trim().isEmpty) return 3;
    final normalized = rawLogic.replaceAll(r'\n', '\n');
    final count = normalized
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .length;
    return count > 0 ? count : 3;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          // Bottom padding accommodates the floating navigation bar
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListenableBuilder(
            listenable: Listenable.merge([_progressController, trailProgress]),
            builder: (context, _) {
              if (!_isHomeReady) return const HomeLoadingView();
              final summary = _progressController.summary;
              final profileUsername =
                  _progressController.profile?.username.trim() ?? '';
              final greetingName = profileUsername.isNotEmpty
                  ? profileUsername
                  : _userName;
              final streakDays = summary?.currentStreakDays ?? 0;
              final completionRate = (summary?.completionRate ?? 0.0).clamp(
                0.0,
                1.0,
              );
              final percentageText = '${(completionRate * 100).round()}%';
              final completedCount = summary?.completedProblems ?? 0;
              final inProgressCount =
                  summary?.problems
                      .where((p) => p.status == ProgressStatus.inProgress)
                      .length ??
                  0;
              final completedText = completedCount == 1
                  ? '1 concluído'
                  : '$completedCount concluídos';
              final inProgressText = '$inProgressCount em andamento';

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Header (Logo, live streak, and sign-out button)
                  Row(
                    children: [
                      Expanded(child: HeaderWidget(streakDays: streakDays)),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: _confirmSignOut,
                        tooltip: 'Sair da conta',
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFEEF3FF),
                          foregroundColor: const Color(0xFF0F172A),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 2. Welcome card with animated robot mascot
                  WelcomeCardWidget(
                    userName: greetingName,
                    userSubtitle: 'Vamos destravar mais um raciocínio hoje?',
                    buttonText: 'PAPA Bronze',
                  ),
                  const SizedBox(height: 24),

                  // Learning trails highlight card
                  const TrailHomeCard(),
                  const SizedBox(height: 24),

                  // 3. Progress section (bound to ProgressController and clickable)
                  const SectionTitleWidget(title: 'Seu progresso'),
                  const SizedBox(height: 12),
                  ProgressCardWidget(
                    title: 'Trilha Lógica Bronze',
                    progressPercentage: percentageText,
                    progressValue: completionRate,
                    completedText: completedText,
                    inProgressText: inProgressText,
                    onTap: _openProgress,
                  ),
                  const SizedBox(height: 24),

                  // 4. Curated action-focused problems (in-progress + 5 recommendations)
                  Row(
                    children: [
                      const Expanded(
                        child: SectionTitleWidget(title: 'Para você hoje'),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: _openProblemsCatalog,
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF0047FF),
                          textStyle: ProgressStyle.strong(
                            13,
                            const Color(0xFF0047FF),
                          ),
                        ),
                        child: const Text('Ver todos'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  FutureBuilder<List<dynamic>>(
                    future: _problemsFuture,
                    builder: (context, snapshot) {
                      // State A: Loading
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20.0),
                            child: CircularProgressIndicator(
                              color: Color(0xFF0047FF),
                            ),
                          ),
                        );
                      }

                      // State B: Error (with retry button)
                      if (snapshot.hasError) {
                        return Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Ops! Tivemos um problema de conexão.',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                onPressed: _loadProblems,
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('Tentar novamente'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0047FF),
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      final problems = snapshot.data;

                      // State C: Empty
                      if (problems == null || problems.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.all(12.0),
                          child: Text(
                            'Nenhum problema encontrado no momento.',
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 13,
                            ),
                          ),
                        );
                      }

                      // State D: Success - render in-progress + up to 5 recommendations
                      final problemMaps = problems
                          .whereType<Map>()
                          .map((e) => Map<String, dynamic>.from(e))
                          .toList();
                      final curated = ProgressCalculator.curateHomeProblems(
                        problemMaps,
                        summary,
                        recommendationLimit: 5,
                      );

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (curated.inProgress.isNotEmpty) ...[
                            Text(
                              'Em andamento (${curated.inProgress.length})',
                              style: ProgressStyle.strong(
                                13.5,
                                const Color(0xFFFF4D00),
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (final problem in curated.inProgress)
                              _buildCuratedProblemCard(
                                problem,
                                inProgress: true,
                              ),
                            if (curated.recommended.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Recomendados para você',
                                style: ProgressStyle.strong(
                                  13.5,
                                  const Color(0xFF475569),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
                          for (final problem in curated.recommended)
                            _buildCuratedProblemCard(problem),
                          const SizedBox(height: 4),
                          OutlinedButton.icon(
                            onPressed: _openProblemsCatalog,
                            icon: const Icon(Icons.grid_view_rounded, size: 18),
                            label: Text(
                              'Explorar todos os ${problemMaps.length} problemas por categoria',
                              textAlign: TextAlign.center,
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF0047FF),
                              side: const BorderSide(
                                color: Color(0xFFDBEAFE),
                                width: 1.5,
                              ),
                              backgroundColor: const Color(0xFFEEF3FF),
                              minimumSize: const Size.fromHeight(48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              textStyle: ProgressStyle.strong(
                                13,
                                const Color(0xFF0047FF),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              );
            },
          ),
          ),
          ),
        ),
      ),
    );
  }
}
