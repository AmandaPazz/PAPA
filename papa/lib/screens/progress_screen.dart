import 'package:flutter/material.dart';

import '../components/progress_evolution_tab.dart';
import '../components/progress_overview_tab.dart';
import '../components/progress_problems_tab.dart';
import '../components/progress_style.dart';
import '../components/progress_widgets.dart';
import '../controllers/progress_controller.dart';
import 'quiz_screen.dart';

/// Tela "Meu Progresso", com as abas Visão Geral, Evolução e Problemas.
class ProgressScreen extends StatefulWidget {
  final ProgressController controller;

  const ProgressScreen({super.key, required this.controller});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  ProgressController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  void _abrirQuiz(int problemId, String titulo) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => QuizScreen(problemId: problemId, problemTitle: titulo),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              // Cabeçalho customizado estilo Figma
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.maybePop(context),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: ProgressStyle.softBlue,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.chevron_left_rounded,
                          color: ProgressStyle.dark,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        'Meu Progresso',
                        style: ProgressStyle.title(20),
                      ),
                    ),
                  ],
                ),
              ),

              // Seletor de Abas Estilo Pill (#EAF0FF + #0047F7)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: ProgressStyle.softBlue,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: TabBar(
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      color: ProgressStyle.blue,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    labelColor: Colors.white,
                    unselectedLabelColor: ProgressStyle.muted,
                    labelStyle: ProgressStyle.strong(12.5, Colors.white),
                    unselectedLabelStyle: ProgressStyle.text(12.5),
                    tabs: const [
                      Tab(text: 'Visão Geral'),
                      Tab(text: 'Evolução'),
                      Tab(text: 'Problemas'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Conteúdo das Abas
              Expanded(
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) => _conteudo(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _conteudo() {
    final resumo = _controller.summary;
    if (resumo == null) {
      if (_controller.isLoading) return const ProgressSkeleton();
      return ProgressMessage(
        icon: Icons.cloud_off_rounded,
        title: _controller.errorMessage ?? 'Sem dados de progresso.',
        buttonLabel: 'Tentar novamente',
        onPressed: _controller.refresh,
      );
    }

    final erro = _controller.errorMessage;
    return Column(
      children: [
        if (erro != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: ProgressErrorBanner(text: erro),
          ),
        Expanded(
          child: TabBarView(
            children: [
              ProgressOverviewTab(
                summary: resumo,
                onRefresh: _controller.refresh,
                onOpenQuiz: _abrirQuiz,
              ),
              ProgressEvolutionTab(
                summary: resumo,
                onRefresh: _controller.refresh,
              ),
              ProgressProblemsTab(
                summary: resumo,
                onRefresh: _controller.refresh,
                loadDetail: _controller.loadDetail,
                onOpenQuiz: _abrirQuiz,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
