import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/problem_progress_detail.dart';
import '../models/profile_data.dart';
import 'progress_calculator.dart';
import 'quiz_service.dart' show SemUsuarioException;

/// Busca no banco os dados de perfil e progresso do aluno logado.
/// As contas ficam no [ProgressCalculator].
class ProgressService {
  static const _limite = Duration(seconds: 10);

  static const _tentativas =
      'problem_attempts(id, attempt_number, correct_count, total_questions, '
      'score_percentage, time_seconds, completed_at, created_at, '
      'question_attempts(question_id, is_correct, questions(question_order)))';

  final SupabaseClient? _clienteDado;

  // Só acessa o Supabase na hora da busca: se a inicialização do app falhou,
  // a tela mostra o erro em vez de quebrar ao abrir
  SupabaseClient get _client => _clienteDado ?? Supabase.instance.client;

  ProgressService({SupabaseClient? client}) : _clienteDado = client;

  /// Busca o perfil com o resumo do progresso: uma chamada para os problemas
  /// (com progresso e tentativas aninhados) e outra para a linha do aluno.
  Future<ProfileData> buscarPerfil() async {
    final usuario = _usuario();

    // A linha do aluno nunca lança erro, então pode correr em paralelo
    final buscaUsuario = _buscarLinhaUsuario(usuario.id);
    final problemas = await _client
        .from('problems')
        .select(
          'id, title, topic, difficulty, description, '
          'problem_progression(status, best_score), $_tentativas',
        )
        .eq('problem_progression.user_id', usuario.id)
        .eq('problem_attempts.user_id', usuario.id)
        .timeout(_limite);

    return ProgressCalculator.perfil(
      problemas: problemas,
      agora: DateTime.now(),
      linhaUsuario: await buscaUsuario,
      metadados: usuario.userMetadata,
      email: usuario.email,
      contaCriadaEm: usuario.createdAt,
    );
  }

  /// Busca o histórico e o desempenho por pergunta de um problema.
  Future<ProblemProgressDetail> buscarDetalhe(int problemId) async {
    final usuario = _usuario();

    final problema = await _client
        .from('problems')
        .select('questions(id, question_order, statement), $_tentativas')
        .eq('id', problemId)
        .eq('problem_attempts.user_id', usuario.id)
        .single()
        .timeout(_limite);

    return ProgressCalculator.detalhe(problema);
  }

  /// Guarda a meta diária nos metadados do usuário (auth), sem tabela própria.
  Future<void> salvarMetaDiaria(int minutos) async {
    _usuario();
    await _client.auth
        .updateUser(UserAttributes(data: {'daily_goal_minutes': minutos}))
        .timeout(_limite);
  }

  /// Encerra a sessão do aluno.
  Future<void> sair() => _client.auth.signOut().timeout(_limite);

  /// Hoje a RLS de `users` não libera leitura: volta nulo e o perfil usa os
  /// dados da autenticação. Uma falha aqui não pode derrubar o progresso.
  Future<Map<String, dynamic>?> _buscarLinhaUsuario(String id) async {
    try {
      return await _client
          .from('users')
          .select('name, username, created_at')
          .eq('id', id)
          .maybeSingle()
          .timeout(_limite);
    } catch (erro) {
      debugPrint('Não foi possível ler a tabela users: $erro');
      return null;
    }
  }

  User _usuario() {
    final usuario = _client.auth.currentUser;
    if (usuario == null) throw const SemUsuarioException();
    return usuario;
  }
}
