import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../components/lab_entry.dart';
import '../components/problem_card_widget.dart';
import '../components/progress_style.dart';
import '../components/progress_widgets.dart';
import '../components/trail_problems_view.dart';
import '../services/progress_calculator.dart';
import 'problem_detail_screen.dart';

/// Aba Problemas: lista simples com todos os problemas do banco. Tocar abre a
/// tela de detalhes, como na tela inicial.
class ProblemsScreen extends StatefulWidget {
  /// Busca usada em testes; por padrão lê a tabela problems.
  final Future<List<Map<String, dynamic>>> Function()? loadProblems;

  const ProblemsScreen({super.key, this.loadProblems});

  @override
  State<ProblemsScreen> createState() => _ProblemsScreenState();
}

class _ProblemsScreenState extends State<ProblemsScreen> {
  late Future<List<Map<String, dynamic>>> _problemas = _buscar();

  Future<List<Map<String, dynamic>>> _buscar() async {
    final busca = widget.loadProblems;
    if (busca != null) return busca();
    return Supabase.instance.client
        .from('problems')
        .select('id, title, topic, difficulty, description')
        .order('id', ascending: true)
        .timeout(const Duration(seconds: 10));
  }

  Future<void> _recarregar() async {
    final busca = _buscar();
    setState(() {
      _problemas = busca;
    });
    try {
      await busca;
    } catch (_) {
      // O FutureBuilder mostra o erro
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text('Problemas', style: ProgressStyle.title(22)),
            ),
            Expanded(
              child: FutureBuilder(
                future: _problemas,
                builder: (context, snapshot) {
                  final problemas = snapshot.data;
                  if (snapshot.hasError) {
                    return ProgressMessage(
                      icon: Icons.cloud_off_rounded,
                      title: 'Não foi possível carregar os problemas.',
                      buttonLabel: 'Tentar novamente',
                      onPressed: _recarregar,
                    );
                  }
                  if (problemas == null) return const ProgressSkeleton();
                  if (problemas.isEmpty) {
                    return const ProgressMessage(
                      icon: Icons.inbox_outlined,
                      title: 'Nenhum problema encontrado no momento.',
                    );
                  }
                  // Trilhas, busca e filtros (trail_problems_view.dart)
                  return TrailProblemsView(
                    problems: problemas,
                    onRefresh: _recarregar,
                    // Laboratório: cartão abaixo das trilhas e frasco nos
                    // desafios (lib/components/lab_entry.dart)
                    belowTrails: const LabEntryCard(),
                    cardBuilder: (p) =>
                        LabProblemBadge(problem: p, child: _cartao(p)),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cartao(Map<String, dynamic> problema) {
    final id = (problema['id'] as num).toInt();
    final dificuldade = problema['difficulty']?.toString() ?? '';
    final descricao = problema['description']?.toString() ?? '';

    return ProblemCardWidget(
      status: ProgressCalculator.rotuloDificuldade(dificuldade),
      statusColor: ProgressStyle.difficulty(dificuldade),
      statusBgColor: Colors.white,
      title: '$id. ${problema['title'] ?? 'Sem título'}',
      description: descricao.isNotEmpty
          ? descricao
          : ProgressCalculator.rotuloTopico(
              problema['topic']?.toString() ?? '',
            ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProblemDetailScreen(problemId: id)),
      ),
    );
  }
}
