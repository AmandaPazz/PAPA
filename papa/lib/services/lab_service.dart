import 'package:supabase_flutter/supabase_flutter.dart';

/// Problema como o Laboratório usa: texto completo e passos da solução.
class LabProblem {
  final int id;
  final String title;
  final String summary;
  final String logic;
  final String difficulty;
  final String topic;

  const LabProblem({
    required this.id,
    required this.title,
    this.summary = '',
    this.logic = '',
    this.difficulty = '',
    this.topic = '',
  });

  factory LabProblem.fromMap(Map<String, dynamic> m) => LabProblem(
    id: (m['id'] as num).toInt(),
    title: m['title']?.toString() ?? 'Sem título',
    summary: m['summary']?.toString() ?? '',
    logic: m['logic']?.toString() ?? '',
    difficulty: m['difficulty']?.toString() ?? '',
    topic: m['topic']?.toString() ?? '',
  );
}

/// Busca de problemas usada pelo Laboratório (troque nos testes).
typedef LabProblemsLoader = Future<List<LabProblem>> Function();

/// Lê os problemas na tabela problems, com resumo e lógica, em ordem de id.
Future<List<LabProblem>> buscarProblemasDoLab() async {
  final linhas = await Supabase.instance.client
      .from('problems')
      .select('id, title, summary, logic, difficulty, topic')
      .order('id', ascending: true)
      .timeout(const Duration(seconds: 10));
  return [for (final l in linhas) LabProblem.fromMap(l)];
}

/// Lê um problema com resumo e lógica.
Future<LabProblem> buscarProblemaDoLab(int id) async {
  final linha = await Supabase.instance.client
      .from('problems')
      .select('id, title, summary, logic, difficulty, topic')
      .eq('id', id)
      .single()
      .timeout(const Duration(seconds: 10));
  return LabProblem.fromMap(linha);
}
