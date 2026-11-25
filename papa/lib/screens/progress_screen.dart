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
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          title: Text('Meu Progresso', style: ProgressStyle.title(18)),
          bottom: TabBar(
            labelColor: ProgressStyle.blue,
            unselectedLabelColor: ProgressStyle.muted,
            indicatorColor: ProgressStyle.blue,
            labelStyle: ProgressStyle.strong(13.5),
            unselectedLabelStyle: ProgressStyle.text(13.5),
            tabs: const [
              Tab(text: 'Visão Geral'),
              Tab(text: 'Evolução'),
              Tab(text: 'Problemas'),
            ],
          ),
        ),
        body: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => _conteudo(),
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
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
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
