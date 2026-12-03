import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../components/lab_entry.dart';
import '../components/problem_card_widget.dart';
import '../components/progress_style.dart';
import '../components/progress_widgets.dart';
import '../components/trail_problems_view.dart';
import '../services/progress_calculator.dart';
import 'problem_detail_screen.dart';

/// Problems tab: displays learning trails, search/filters, and all database
/// problems. Tapping a card opens the problem detail screen.
class ProblemsScreen extends StatefulWidget {
  /// Optional loader override for tests; defaults to querying `problems`.
  final Future<List<Map<String, dynamic>>> Function()? loadProblems;

  /// Incremented when navigating from Home's "Ver todos" shortcut to scroll
  /// straight to the full problems catalog section.
  final ValueListenable<int>? scrollToCatalogSignal;

  const ProblemsScreen({
    super.key,
    this.loadProblems,
    this.scrollToCatalogSignal,
  });

  @override
  State<ProblemsScreen> createState() => _ProblemsScreenState();
}

class _ProblemsScreenState extends State<ProblemsScreen> {
  late Future<List<Map<String, dynamic>>> _problemsFuture = _fetchProblems();

  Future<List<Map<String, dynamic>>> _fetchProblems() async {
    final loader = widget.loadProblems;
    if (loader != null) return loader();
    return Supabase.instance.client
        .from('problems')
        .select('id, title, topic, difficulty, description')
        .order('id', ascending: true)
        .timeout(const Duration(seconds: 10));
  }

  Future<void> _reload() async {
    final nextFetch = _fetchProblems();
    setState(() {
      _problemsFuture = nextFetch;
    });
    try {
      await nextFetch;
    } catch (_) {
      // FutureBuilder handles displaying the error state
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Text('Problemas', style: ProgressStyle.title(22)),
                ),
                Expanded(
                  child: FutureBuilder(
                    future: _problemsFuture,
                    builder: (context, snapshot) {
                      final problems = snapshot.data;
                      if (snapshot.hasError) {
                        return ProgressMessage(
                          icon: Icons.cloud_off_rounded,
                          title: 'Não foi possível carregar os problemas.',
                          buttonLabel: 'Tentar novamente',
                          onPressed: _reload,
                        );
                      }
                      if (problems == null) return const ProgressSkeleton();
                      if (problems.isEmpty) {
                        return const ProgressMessage(
                          icon: Icons.inbox_outlined,
                          title: 'Nenhum problema encontrado no momento.',
                        );
                      }
                      // Trails, search, and filters (trail_problems_view.dart)
                      return TrailProblemsView(
                        problems: problems,
                        onRefresh: _reload,
                        scrollToCatalogSignal: widget.scrollToCatalogSignal,
                        // Logic Lab: entry card below trails and flask badge on challenges
                        belowTrails: const LabEntryCard(),
                        cardBuilder: (p) =>
                            LabProblemBadge(problem: p, child: _buildCard(p)),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard(Map<String, dynamic> problem) {
    final id = (problem['id'] as num).toInt();
    final difficulty = problem['difficulty']?.toString() ?? '';
    final description = problem['description']?.toString() ?? '';

    return ProblemCardWidget(
      status: ProgressCalculator.difficultyLabel(difficulty),
      statusColor: ProgressStyle.difficulty(difficulty),
      statusBgColor: Colors.white,
      title: '$id. ${problem['title'] ?? 'Sem título'}',
      description: description.isNotEmpty
          ? description
          : ProgressCalculator.topicLabel(problem['topic']?.toString() ?? ''),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProblemDetailScreen(problemId: id)),
      ),
    );
  }
}
