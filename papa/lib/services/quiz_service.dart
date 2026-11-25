import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/question.dart';
import 'progress_signal.dart';

/// Resposta do aluno a uma pergunta, guardada durante o quiz.
class RespostaPergunta {
  final int questionId;
  final int selectedOption;
  final bool isCorrect;

  const RespostaPergunta({
    required this.questionId,
    required this.selectedOption,
    required this.isCorrect,
  });
}

/// Lançada quando não há aluno logado para salvar a tentativa.
class SemUsuarioException implements Exception {
  const SemUsuarioException();
}

/// Resumo do que foi gravado no banco ao final do quiz.
class ResultadoSalvo {
  final int attemptNumber;
  final double bestScore;

  const ResultadoSalvo({required this.attemptNumber, required this.bestScore});
}

/// Concentra o acesso ao banco usado pelo fluxo do quiz.
class QuizService {
  final SupabaseClient _client;

  QuizService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  /// Busca as perguntas de um problema, na ordem definida em question_order.
  Future<List<Question>> buscarPerguntas(int problemId) async {
    final resposta = await _client
        .from('questions')
        .select()
        .eq('problem_id', problemId)
        .order('question_order', ascending: true);

    return resposta.map(Question.fromMap).toList();
  }

  /// Busca o texto completo (summary) do problema.
  Future<String> buscarResumo(int problemId) async {
    final linha = await _client
        .from('problems')
        .select('summary')
        .eq('id', problemId)
        .single();
    return linha['summary'] as String;
  }

  /// Busca o ID do próximo problema disponível na trilha após [problemIdAtual].
  Future<int?> buscarProximoProblemaId(int problemIdAtual) async {
    final resposta = await _client
        .from('problems')
        .select('id')
        .gt('id', problemIdAtual)
        .order('id', ascending: true)
        .limit(1);

    if (resposta.isNotEmpty) {
      return (resposta.first['id'] as num).toInt();
    }
    return null;
  }

  /// Salva a tentativa completa: problem_attempts, question_attempts e
  /// o progresso consolidado em problem_progression.
  Future<ResultadoSalvo> salvarTentativa({
    required int problemId,
    required List<RespostaPergunta> respostas,
    required int tempoSegundos,
    int? totalPerguntas,
    bool concluido = true,
  }) async {
    final usuario = _client.auth.currentUser;
    if (usuario == null) throw const SemUsuarioException();

    final total = totalPerguntas ?? respostas.length;
    final acertos = respostas.where((r) => r.isCorrect).length;
    // Mesma conta do banco (score_percentage), com 2 casas decimais
    final pontuacao = total == 0
        ? 0.0
        : double.parse((acertos / total * 100).toStringAsFixed(2));

    // 1. Número da tentativa = tentativas anteriores do aluno nesse problema + 1
    final anteriores = await _client
        .from('problem_attempts')
        .count(CountOption.exact)
        .eq('user_id', usuario.id)
        .eq('problem_id', problemId);
    final numeroTentativa = anteriores + 1;

    // 2. Grava a tentativa (score_percentage é calculada pelo banco)
    final agora = DateTime.now().toUtc().toIso8601String();
    final tentativa = await _client
        .from('problem_attempts')
        .insert({
          'user_id': usuario.id,
          'problem_id': problemId,
          'attempt_number': numeroTentativa,
          'correct_count': acertos,
          'total_questions': total,
          'time_seconds': tempoSegundos,
          'completed_at': agora,
        })
        .select('id')
        .single();
    final attemptId = (tentativa['id'] as num).toInt();

    // 3. Grava uma linha por pergunta respondida
    if (respostas.isNotEmpty) {
      await _client
          .from('question_attempts')
          .insert(
            respostas
                .map(
                  (r) => {
                    'attempt_id': attemptId,
                    'question_id': r.questionId,
                    'selected_option': r.selectedOption,
                    'is_correct': r.isCorrect,
                  },
                )
                .toList(),
          );
    }

    // 4. Atualiza o progresso: guarda a melhor nota e soma uma tentativa
    final progressoAnterior = await _client
        .from('problem_progression')
        .select('status, best_score, total_attempts')
        .eq('user_id', usuario.id)
        .eq('problem_id', problemId)
        .maybeSingle();

    final statusAnterior = progressoAnterior?['status'] as String?;
    final melhorAnterior = _paraDouble(progressoAnterior?['best_score']);
    final totalAnterior =
        (progressoAnterior?['total_attempts'] as num?)?.toInt() ?? 0;
    final melhorNota = max(melhorAnterior, pontuacao);
    final novoStatus = (concluido || statusAnterior == 'completed')
        ? 'completed'
        : 'in_progress';

    await _client.from('problem_progression').upsert({
      'user_id': usuario.id,
      'problem_id': problemId,
      'status': novoStatus,
      'best_score': melhorNota,
      'total_attempts': totalAnterior + 1,
      'updated_at': agora,
    }, onConflict: 'user_id,problem_id');

    // 5. Avisa as telas de progresso que há dados novos
    progressSignal.value++;

    return ResultadoSalvo(
      attemptNumber: numeroTentativa,
      bestScore: melhorNota,
    );
  }

  /// O tipo numeric pode chegar como número ou texto, dependendo do driver.
  double _paraDouble(dynamic valor) {
    if (valor is num) return valor.toDouble();
    if (valor is String) return double.tryParse(valor) ?? 0;
    return 0;
  }
}
