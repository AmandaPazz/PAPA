import '../models/problem_progress_detail.dart';
import '../models/profile_data.dart';
import '../models/progress_summary.dart';
import '../models/trail.dart';
import '../services/progress_calculator.dart';

/// Situações de exemplo, para ver as trilhas em cada estado sem login.
enum CenarioMock {
  /// O aluno de exemplo de sempre (Primeiros Passos em 5 de 6).
  padrao,

  /// Nenhuma tentativa ainda.
  alunoNovo,

  /// Primeiros Passos pela metade: 3 concluídos e 1 em andamento.
  meioPrimeirosPassos,

  /// Só Primeiros Passos concluída: as outras trilhas acabaram de abrir.
  primeirosPassosConcluida,

  /// Todos os problemas concluídos.
  tudoConcluido,
}

/// Dados de exemplo para montar e animar as telas sem login nem internet.
///
/// São linhas cruas passadas pelo [ProgressCalculator], então os números são
/// coerentes entre si. Sempre os mesmos, com datas relativas a hoje.
abstract final class ProgressMock {
  /// Perfil completo de um aluno de exemplo.
  static ProfileData perfil({
    DateTime? agora,
    CenarioMock cenario = CenarioMock.padrao,
  }) {
    final hoje = agora ?? DateTime.now();
    return ProgressCalculator.perfil(
      problemas: _linhas(hoje, cenario),
      agora: hoje,
      linhaUsuario: {
        'name': 'Ana Exemplo',
        'username': 'ana.exemplo',
        'created_at': _texto(DateTime(hoje.year, hoje.month, hoje.day - 120)),
      },
      email: 'ana@exemplo.com',
      metadados: {'daily_goal_minutes': 20},
    );
  }

  /// Só o resumo do progresso.
  static ProgressSummary resumo({
    DateTime? agora,
    CenarioMock cenario = CenarioMock.padrao,
  }) => perfil(agora: agora, cenario: cenario).summary;

  /// Detalhe de um dos problemas de exemplo (ids 1 a 18).
  static ProblemProgressDetail detalhe(
    int problemId, {
    DateTime? agora,
    CenarioMock cenario = CenarioMock.padrao,
  }) {
    final linhas = _linhas(agora ?? DateTime.now(), cenario);
    return ProgressCalculator.detalhe(
      linhas.firstWhere((linha) => linha['id'] == problemId),
    );
  }

  // Título, tópico, dificuldade e erros na melhor tentativa
  // (null = não iniciado, 0 = dominado, 1 = bom, 2 = praticar mais)
  static const _problemas = [
    ('Pintura de Cerca', 'ad_hoc', 'easy', 0),
    ('Misturando Leite', 'simulation', 'easy', 0),
    ('Jogo das Conchas', 'simulation', 'easy', 1),
    ('Onde eu estou?', 'complete_search', 'easy', 1),
    ('Controle de Cestos', 'simulation', 'medium', 1),
    ('Treino de Atletismo', 'complete_search', 'easy', 2),
    ('Fila para a Foto', 'complete_search', 'medium', 2),
    ('Medindo o Tráfego', 'simulation', 'hard', null),
    ('Fábrica de Cacau', 'ad_hoc', 'easy', 1),
    ('Adivinhe o Animal', 'complete_search', 'medium', null),
    ('Ordem de Atendimento', 'greedy', 'hard', 1),
    ('Jokenpô Misterioso', 'complete_search', 'easy', 2),
    ('Multa de Velocidade', 'simulation', 'easy', 0),
    ('Jogo da Velha em Equipe', 'ad_hoc', 'easy', null),
    ('Processador de Palavras', 'simulation', 'easy', null),
    ('Líderes', 'ad_hoc', 'hard', null),
    ('Salva-Vidas', 'complete_search', 'medium', null),
    ('Fogos de São João', 'simulation', 'medium', null),
  ];

  // Tentativas por dia, do mais antigo até hoje: uma linha por semana.
  // Termina com 6 dias seguidos; a melhor sequência tem 9.
  static const _tentativasPorDia =
      '0010010'
      '1002000'
      '0100310'
      '0020010'
      '1100020'
      '0013000'
      '2010052'
      '1321421'
      '0001000'
      '2001001'
      '0120030'
      '0100200'
      '1030001'
      '0200110'
      '1005020'
      '0121352';

  /// Erros na melhor tentativa do problema [id] no [cenario] (null = não
  /// iniciado; 0 ou 1 = concluído; 2 = em andamento).
  static int? _erros(int id, CenarioMock cenario) {
    final padrao = _problemas[id - 1].$4;
    final entrada = trilhas.first.problemIds;
    return switch (cenario) {
      CenarioMock.padrao => padrao,
      CenarioMock.alunoNovo => null,
      // Os 3 primeiros concluídos, o 4º em andamento
      CenarioMock.meioPrimeirosPassos => switch (entrada.indexOf(id)) {
        0 || 1 || 2 => 0,
        3 => 2,
        _ => null,
      },
      CenarioMock.primeirosPassosConcluida =>
        entrada.contains(id) ? (padrao ?? 0).clamp(0, 1) : null,
      CenarioMock.tudoConcluido => (padrao ?? 0).clamp(0, 1),
    };
  }

  static List<Map<String, dynamic>> _linhas(
    DateTime hoje, [
    CenarioMock cenario = CenarioMock.padrao,
  ]) {
    final linhas = [
      for (final (i, p) in _problemas.indexed)
        <String, dynamic>{
          'id': i + 1,
          'title': p.$1,
          'topic': p.$2,
          'difficulty': p.$3,
          'description': 'Frase curta de exemplo sobre "${p.$1}".',
          'questions': _perguntas(i + 1),
          'problem_progression': <Map<String, dynamic>>[],
          'problem_attempts': <Map<String, dynamic>>[],
          'erros': _erros(i + 1, cenario),
        },
    ];
    final iniciados = [
      for (final linha in linhas)
        if (linha['erros'] != null) linha,
    ];
    if (iniciados.isEmpty) return linhas;

    // Distribui as tentativas pelos dias, revezando os problemas iniciados
    var numero = 0;
    for (var d = 0; d < _tentativasPorDia.length; d++) {
      final diasAtras = _tentativasPorDia.length - 1 - d;
      for (var i = 0; i < int.parse(_tentativasPorDia[d]); i++) {
        // Hoje usa o horário atual, para nunca cair no futuro
        final data = diasAtras == 0
            ? hoje
            : DateTime(hoje.year, hoje.month, hoje.day - diasAtras, 19, i * 9);
        _tentar(iniciados[numero % iniciados.length], ++numero, data);
      }
    }
    return linhas;
  }

  static List<Map<String, dynamic>> _perguntas(int problemId) {
    const enunciados = [
      'O que o problema pede como resposta?',
      'Qual informação você precisa guardar a cada passo?',
      'Que caso especial quebra a solução mais simples?',
      'Qual estratégia resolve o problema?',
      'Quantas operações essa solução faz, no pior caso?',
    ];
    // 4 ou 5 perguntas por problema
    return [
      for (var i = 0; i < 4 + problemId % 2; i++)
        {
          'id': problemId * 10 + i,
          'question_order': i + 1,
          'statement': enunciados[i],
        },
    ];
  }

  /// Acrescenta uma tentativa: o aluno melhora até a nota final do problema.
  static void _tentar(Map<String, dynamic> linha, int id, DateTime data) {
    final perguntas = linha['questions'] as List<Map<String, dynamic>>;
    final tentativas = linha['problem_attempts'] as List<Map<String, dynamic>>;
    final erros = linha['erros'] as int;
    final total = perguntas.length;

    final numero = tentativas.length + 1;
    final acertos = numero < total - erros ? numero : total - erros;

    tentativas.add({
      'id': id,
      'attempt_number': numero,
      'correct_count': acertos,
      'total_questions': total,
      'score_percentage': acertos / total * 100,
      'time_seconds': 420 - numero * 25 + (id * 37) % 60,
      'completed_at': _texto(data),
      'question_attempts': [
        for (final (i, p) in perguntas.indexed)
          {
            'question_id': p['id'],
            // Varia quais perguntas são erradas em cada tentativa
            'is_correct': (i + numero) % total < acertos,
            'questions': {'question_order': p['question_order']},
          },
      ],
    });

    linha['problem_progression'] = [
      {
        'status': erros < 2 ? 'completed' : 'in_progress',
        'best_score': (total - erros) / total * 100,
      },
    ];
  }

  static String _texto(DateTime data) => data.toUtc().toIso8601String();
}
