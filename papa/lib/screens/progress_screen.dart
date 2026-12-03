import 'package:flutter/material.dart';

import '../components/progress_evolution_tab.dart';
import '../components/progress_overview_tab.dart';
import '../components/progress_problems_tab.dart';
import '../components/progress_style.dart';
import '../components/progress_widgets.dart';
import '../controllers/progress_controller.dart';
import 'quiz_screen.dart';

/// "Meu Progresso" screen with Overview, Evolution, and Problems tabs.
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

  void _openQuiz(int problemId, String title) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => QuizScreen(problemId: problemId, problemTitle: title),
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
              // Custom header matching Figma design
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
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

                      // Pill-style tab selector (#EAF0FF + #0047F7)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 42),
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: ProgressStyle.softBlue,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: TabBar(
                            dividerColor: Colors.transparent,
                            indicatorSize: TabBarIndicatorSize.tab,
                            labelPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                            ),
                            indicator: BoxDecoration(
                              color: ProgressStyle.blue,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            labelColor: Colors.white,
                            unselectedLabelColor: ProgressStyle.muted,
                            labelStyle: ProgressStyle.strong(
                              12.5,
                              Colors.white,
                            ),
                            unselectedLabelStyle: ProgressStyle.text(12.5),
                            tabs: const [
                              Tab(
                                height: 34,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('Visão Geral', maxLines: 1),
                                ),
                              ),
                              Tab(
                                height: 34,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('Evolução', maxLines: 1),
                                ),
                              ),
                              Tab(
                                height: 34,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('Problemas', maxLines: 1),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Tab views
              Expanded(
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) => _buildBody(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    final summary = _controller.summary;
    if (summary == null) {
      if (_controller.isLoading) return const ProgressSkeleton();
      return ProgressMessage(
        icon: Icons.cloud_off_rounded,
        title: _controller.errorMessage ?? 'Sem dados de progresso.',
        buttonLabel: 'Tentar novamente',
        onPressed: _controller.refresh,
      );
    }

    final error = _controller.errorMessage;
    return Column(
      children: [
        if (error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: ProgressErrorBanner(text: error),
          ),
        Expanded(
          child: TabBarView(
            children: [
              ProgressOverviewTab(
                summary: summary,
                onRefresh: _controller.refresh,
                onOpenQuiz: _openQuiz,
              ),
              ProgressEvolutionTab(
                summary: summary,
                onRefresh: _controller.refresh,
              ),
              ProgressProblemsTab(
                summary: summary,
                onRefresh: _controller.refresh,
                loadDetail: _controller.loadDetail,
                onOpenQuiz: _openQuiz,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
