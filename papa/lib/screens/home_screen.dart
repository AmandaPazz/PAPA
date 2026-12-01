import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../components/header_widget.dart';
import '../components/home_loading_view.dart';
import '../components/problem_card_widget.dart';
import '../components/progress_card_widget.dart';
import '../components/section_title_widget.dart';
import '../components/trail_cards.dart';
import '../components/welcome_card_widget.dart';
import '../controllers/progress_controller.dart';
import '../controllers/trail_progress.dart';
import '../models/problem_progress.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';
import 'problem_detail_screen.dart';
import 'progress_screen.dart';

class HomeScreen extends StatefulWidget {
  final ProgressController? progressController;

  const HomeScreen({super.key, this.progressController});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();
  late final ProgressController _progressController =
      widget.progressController ?? ProgressController();

  late Future<List<dynamic>> _problemasFuture;
  String _userName = 'Estudante';

  // A tela inteira mostra o carregamento até a lista, o perfil, o progresso e
  // as trilhas chegarem (com sucesso ou erro): "Estudante" não pisca
  bool _perfilPronto = false;
  bool _problemasProntos = false;

  bool get _inicioPronto {
    bool pronto(ProgressController c) =>
        c.profile != null || c.errorMessage != null;
    return _perfilPronto &&
        _problemasProntos &&
        pronto(_progressController) &&
        pronto(trailProgress);
  }

  @override
  void initState() {
    super.initState();
    _carregarProblemas();
    _problemasFuture.then<void>((_) {}, onError: (Object _) {}).whenComplete(
      () {
        if (mounted) {
          setState(() {
            _problemasProntos = true;
          });
        }
      },
    );
    _carregarPerfil();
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

  void _abrirProgresso() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ProgressScreen(controller: _progressController),
      ),
    );
  }

  void _carregarProblemas() {
    setState(() {
      _problemasFuture = buscarProblemas();
    });
  }

  Future<void> _carregarPerfil() async {
    UserProfile? profile;
    try {
      profile = await _authService.getCurrentUserProfile();
    } finally {
      if (mounted) {
        setState(() {
          if (profile != null) _userName = profile.displayUsername;
          _perfilPronto = true;
        });
      }
    }
  }

  Future<void> _confirmarLogout() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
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

    if (confirmar != true) return;

    await _authService.signOut();
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<List<dynamic>> buscarProblemas() async {
    final prefs = await SharedPreferences.getInstance();

    try {
      final resposta = await Supabase.instance.client
          .from('problems')
          .select('id, title, difficulty, topic, summary, logic')
          .order('id', ascending: true);

      await prefs.setString('cache_problemas', jsonEncode(resposta));
      return resposta;
    } catch (erro) {
      debugPrint('Erro ao buscar problemas no Supabase: $erro');
      final dadosSalvos = prefs.getString('cache_problemas');

      if (dadosSalvos != null) {
        return jsonDecode(dadosSalvos);
      } else {
        rethrow;
      }
    }
  }

  // Traduz e define a cor da tag pelo nível de dificuldade do problema
  ({String label, Color textColor, Color bgColor}) _difficultyTagStyle(
    String? difficulty,
  ) {
    switch (difficulty?.trim().toLowerCase()) {
      case 'easy':
        return (
          label: 'Fácil',
          textColor: const Color(
            0xFF16A34A,
          ), // Verde (como "Concluído" no Figma)
          bgColor: Colors.white,
        );
      case 'medium':
        return (
          label: 'Médio',
          textColor: const Color(
            0xFFFF4D00,
          ), // Laranja (como "Em andamento" no Figma)
          bgColor: Colors.white,
        );
      case 'hard':
        return (
          label: 'Difícil',
          textColor: const Color(0xFFDC2626), // Vermelho para nível difícil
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

  // Formata o tópico vindo do banco para português
  String _formatTopic(String? rawTopic) {
    if (rawTopic == null || rawTopic.trim().isEmpty) {
      return 'Lógica Geral';
    }
    const topicMap = {
      'simulation': 'Simulação passo a passo',
      'sorting': 'Ordenação de dados',
      'complete_search': 'Busca completa',
      'two_pointers': 'Dois ponteiros',
      'prefix_sum': 'Soma de prefixos',
      'ad_hoc': 'Geometria básica e áreas',
      'greedy': 'Estratégia gulosa',
      'recursion': 'Recursão',
      'other': 'Raciocínio lógico',
    };
    final key = rawTopic.trim().toLowerCase();
    return topicMap[key] ?? rawTopic;
  }

  // Conta quantas etapas existem na coluna 'logic' para exibir "X etapas" como no Figma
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
          // O padding inferior inclui a barra de navegação flutuante
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          child: ListenableBuilder(
            listenable: Listenable.merge([_progressController, trailProgress]),
            builder: (context, _) {
              if (!_inicioPronto) return const HomeLoadingView();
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
                  // 1. Cabeçalho (Logo, Streak real e botão de Sair)
                  Row(
                    children: [
                      Expanded(child: HeaderWidget(streakDays: streakDays)),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: _confirmarLogout,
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

                  // 2. Card de Boas-vindas com o Robô Animado
                  WelcomeCardWidget(
                    userName: greetingName,
                    userSubtitle: 'Vamos destravar\nmais um raciocínio hoje?',
                    buttonText: 'PAPA Bronze',
                  ),
                  const SizedBox(height: 24),

                  // Trilhas (lib/components/trail_cards.dart)
                  const TrailHomeCard(),
                  const SizedBox(height: 24),

                  // 3. Seção de Progresso (conectada ao ProgressController + clicável)
                  const SectionTitleWidget(title: 'Seu progresso'),
                  const SizedBox(height: 12),
                  ProgressCardWidget(
                    title: 'Trilha Lógica Bronze',
                    progressPercentage: percentageText,
                    progressValue: completionRate,
                    completedText: completedText,
                    inProgressText: inProgressText,
                    onTap: _abrirProgresso,
                  ),
                  const SizedBox(height: 24),

              // 4. Seção de Problemas Disponíveis (Dinâmica via Supabase)
              const SectionTitleWidget(title: 'Problemas disponíveis'),
              const SizedBox(height: 12),

              FutureBuilder<List<dynamic>>(
                future: _problemasFuture,
                builder: (context, snapshot) {
                  // Estado A: Carregando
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

                  // Estado B: Erro (Com estratégia de Retry)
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
                            onPressed: _carregarProblemas,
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

                  final problemas = snapshot.data;

                  // Estado C: Vazio
                  if (problemas == null || problemas.isEmpty) {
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

                  // Estado D: Sucesso - Renderiza os cards fieis ao Figma
                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: problemas.length,
                    itemBuilder: (context, index) {
                      final problema = problemas[index];
                      final int? problemId = (problema['id'] as num?)?.toInt();

                      final titulo = (problema['title'] ?? 'Sem título')
                          .toString();
                      final tagStyle = _difficultyTagStyle(
                        problema['difficulty']?.toString(),
                      );
                      final topicoFormatado = _formatTopic(
                        problema['topic']?.toString(),
                      );
                      final etapas = _countLogicSteps(
                        problema['logic']?.toString(),
                      );
                      final subtitulo = '$topicoFormatado • $etapas etapas';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: ProblemCardWidget(
                          status: tagStyle.label,
                          statusColor: tagStyle.textColor,
                          statusBgColor: tagStyle.bgColor,
                          title: '${problemId ?? (index + 1)}. $titulo',
                          description: subtitulo,
                          onTap: () {
                            if (problemId != null) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      ProblemDetailScreen(problemId: problemId),
                                ),
                              );
                            }
                          },
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          );
            },
          ),
        ),
      ),
    );
  }
}
