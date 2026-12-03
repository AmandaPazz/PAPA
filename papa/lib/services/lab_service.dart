import 'package:supabase_flutter/supabase_flutter.dart';

/// Problem representation used by the Logic Lab: full statement and solution steps.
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

  factory LabProblem.fromMap(Map<String, dynamic> map) => LabProblem(
    id: (map['id'] as num).toInt(),
    title: map['title']?.toString() ?? 'Sem título',
    summary: map['summary']?.toString() ?? '',
    logic: map['logic']?.toString() ?? '',
    difficulty: map['difficulty']?.toString() ?? '',
    topic: map['topic']?.toString() ?? '',
  );
}

/// Loader signature used by the Logic Lab (replaceable in tests).
typedef LabProblemsLoader = Future<List<LabProblem>> Function();

/// Fetches all problems from the `problems` table ordered by ID.
Future<List<LabProblem>> fetchLabProblems() async {
  final rows = await Supabase.instance.client
      .from('problems')
      .select('id, title, summary, logic, difficulty, topic')
      .order('id', ascending: true)
      .timeout(const Duration(seconds: 10));
  return [for (final row in rows) LabProblem.fromMap(row)];
}

/// Fetches a single problem with summary and solution logic.
Future<LabProblem> fetchLabProblem(int id) async {
  final row = await Supabase.instance.client
      .from('problems')
      .select('id, title, summary, logic, difficulty, topic')
      .eq('id', id)
      .single()
      .timeout(const Duration(seconds: 10));
  return LabProblem.fromMap(row);
}
