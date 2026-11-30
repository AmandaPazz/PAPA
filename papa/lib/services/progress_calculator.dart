import 'dart:math';

import '../models/problem_progress.dart';
import '../models/problem_progress_detail.dart';
import '../models/profile_data.dart';
import '../models/progress_summary.dart';
import 'progress_rows.dart';

/// Monta os modelos de progresso a partir das linhas cruas do banco.
/// Só faz conta: não acessa o Supabase nem o relógio (recebe `agora`).
///
/// Cada linha de problema traz aninhadas as linhas do próprio aluno:
/// `problem_progression` e `problem_attempts`, e cada tentativa traz
/// `question_attempts` com `questions(question_order)`.
abstract final class ProgressCalculator {
  static const _dificuldades = {
    'easy': 'Fácil',
    'medium': 'Médio',
    'hard': 'Difícil',
  };

  // A ordem daqui é a ordem dos eixos do radar
  static const _topicos = {
    'simulation': 'Simulação',
    'sorting': 'Ordenação',
    'complete_search': 'Busca completa',
    'two_pointers': 'Dois ponteiros',
    'prefix_sum': 'Soma de prefixos',
    'ad_hoc': 'Ad hoc',
    'greedy': 'Guloso',
    'recursion': 'Recursão',
    'other': 'Outros',
  };

  // Áreas fixas do mapa de habilidades: chave, rótulo e tópicos de cada uma.
  // Nenhuma área pode ter o mesmo rótulo de um tópico.
  static const _areas = [
    ('implementation', 'Implementação', ['simulation']),
    ('brute_force', 'Força bruta', ['complete_search', 'recursion']),
    ('techniques', 'Técnicas', ['sorting', 'two_pointers', 'prefix_sum']),
    ('strategy', 'Estratégia', ['greedy']),
    ('reasoning', 'Raciocínio', ['ad_hoc', 'other']),
  ];

  /// Meta diária usada enquanto o aluno não escolhe uma.
  static const metaDiariaPadrao = 15;

  /// Rótulo da dificuldade para a tela; a própria chave se for desconhecida.
  static String rotuloDificuldade(String chave) =>
      _dificuldades[chave] ?? chave;

  /// Rótulo do tópico para a tela; a própria chave se for desconhecida.
  static String rotuloTopico(String chave) => _topicos[chave] ?? chave;

  /// Monta o perfil. A linha de `users` pode faltar (RLS); nesse caso usa os
  /// dados da autenticação.
  static ProfileData perfil({
    required List<Map<String, dynamic>> problemas,
    required DateTime agora,
    Map<String, dynamic>? linhaUsuario,
    Map<String, dynamic>? metadados,
    String? email,
    String? contaCriadaEm,
  }) {
    final emailLimpo = email?.trim() ?? '';
    final username = _primeiroTexto([
      linhaUsuario?['username'],
      metadados?['username'],
      metadados?['user_name'],
      emailLimpo.split('@').first,
    ]);
    final nome = _primeiroTexto([
      linhaUsuario?['name'],
      metadados?['name'],
      metadados?['full_name'],
      username,
      'Visitante',
    ]);

    return ProfileData(
      displayName: nome,
      username: username,
      email: emailLimpo,
      memberSince:
          lerData(linhaUsuario?['created_at']) ?? lerData(contaCriadaEm),
      initials: _iniciais(nome),
      dailyGoalMinutes: _metaDiaria(metadados),
      summary: resumo(problemas: problemas, agora: agora),
    );
  }

  /// Monta o resumo do progresso. [agora] define "hoje" no horário local.
  static ProgressSummary resumo({
    required List<Map<String, dynamic>> problemas,
    required DateTime agora,
  }) {
    final hoje = agora.toLocal();
    final lista = <ProblemProgress>[];
    final linhaDoTempo = <(LinhaTentativa, ScorePoint)>[];
    var respondidas = 0;
    var certas = 0;
    var tempoTotal = 0;
    var tempoHoje = 0;
    final porTopico = <String, ({int respondidas, int certas})>{};

    for (final linha in problemas) {
      final tentativas = _tentativas(linha);
      final problema = _problema(linha, tentativas);
      lista.add(problema);

      for (final t in tentativas) {
        final dadas = t.respostas.length;
        final boas = t.respostas.where((r) => r.certa).length;
        respondidas += dadas;
        certas += boas;
        porTopico.update(
          problema.topic,
          (n) => (respondidas: n.respondidas + dadas, certas: n.certas + boas),
          ifAbsent: () => (respondidas: dadas, certas: boas),
        );
        tempoTotal += t.tempoSegundos;
        if (_dia(t.data) == _dia(hoje)) tempoHoje += t.tempoSegundos;
        linhaDoTempo.add((
          t,
          ScorePoint(
            date: t.data,
            problemId: problema.problemId,
            title: problema.title,
            score: t.nota,
            timeSeconds: t.tempoSegundos,
            correctCount: t.acertos,
            totalQuestions: t.total,
          ),
        ));
      }
    }

    lista.sort(_porStatusEDificuldade);
    linhaDoTempo.sort((a, b) => LinhaTentativa.porData(a.$1, b.$1));

    final porDia = <DateTime, int>{};
    for (final (t, _) in linhaDoTempo) {
      porDia.update(_dia(t.data), (n) => n + 1, ifAbsent: () => 1);
    }

    final concluidos = _concluidos(lista);
    final topicos = _porTopico(lista, porTopico);
    final areas = _porArea(lista, topicos, porTopico);

    return ProgressSummary(
      totalProblems: lista.length,
      completedProblems: concluidos,
      completionRate: _fracao(concluidos, lista.length),
      averageBestScore: _mediaNotas(lista),
      accuracy: _fracao(certas, respondidas),
      answeredQuestions: respondidas,
      correctAnswers: certas,
      totalAttempts: linhaDoTempo.length,
      totalTimeSeconds: tempoTotal,
      todayTimeSeconds: tempoHoje,
      currentStreakDays: _sequenciaAtual(porDia, hoje),
      bestStreakDays: _melhorSequencia(porDia),
      byDifficulty: List.unmodifiable(_porDificuldade(lista)),
      byTopic: List.unmodifiable(topicos),
      byArea: List.unmodifiable(areas),
      scoreTimeline: List.unmodifiable(linhaDoTempo.map((item) => item.$2)),
      problems: List.unmodifiable(lista),
      highlights: _destaques(lista, topicos, areas),
    );
  }

  /// Monta o detalhe de um problema. A linha traz também `questions`.
  static ProblemProgressDetail detalhe(Map<String, dynamic> problema) {
    final tentativas = _tentativas(problema);
    final perguntas = lerLinhas(problema['questions']);
    perguntas.sort(
      (a, b) =>
          lerInt(a['question_order']).compareTo(lerInt(b['question_order'])),
    );

    final estatisticas = [
      for (final p in perguntas)
        _estatistica(p, [
          for (final t in tentativas)
            ...t.respostas.where((r) => r.questionId == lerInt(p['id'])),
        ]),
    ];

    QuestionStats? maisErrada;
    for (final e in estatisticas.where((e) => e.timesWrong > 0)) {
      if (maisErrada == null ||
          e.timesWrong > maisErrada.timesWrong ||
          (e.timesWrong == maisErrada.timesWrong &&
              e.accuracy < maisErrada.accuracy)) {
        maisErrada = e;
      }
    }

    return ProblemProgressDetail(
      attempts: List.unmodifiable([
        for (final t in tentativas)
          AttemptRecord(
            attemptNumber: t.numero,
            score: t.nota,
            correctCount: t.acertos,
            totalQuestions: t.total,
            timeSeconds: t.tempoSegundos,
            completedAt: t.data,
          ),
      ]),
      perQuestion: List.unmodifiable(estatisticas),
      mostMissedQuestion: maisErrada,
    );
  }

  // --- Problemas ---

  static List<LinhaTentativa> _tentativas(Map<String, dynamic> problema) =>
      lerLinhas(problema['problem_attempts'])
          .map(LinhaTentativa.fromMap)
          .toList()
        ..sort(LinhaTentativa.porData);

  static ProblemProgress _problema(
    Map<String, dynamic> linha,
    List<LinhaTentativa> tentativas,
  ) {
    final progresso = lerLinhas(linha['problem_progression']).firstOrNull;
    final ultima = tentativas.lastOrNull;
    final iniciado = progresso != null || tentativas.isNotEmpty;

    // A nota consolidada pode faltar se o salvamento parou no meio
    final melhorNota = iniciado
        ? tentativas
              .map((t) => t.nota)
              .fold(lerDouble(progresso?['best_score']), max)
        : null;

    final ProgressStatus status;
    if (!iniciado) {
      status = ProgressStatus.notStarted;
    } else if (progresso?['status'] == 'completed') {
      status = ProgressStatus.completed;
    } else {
      status = ProgressStatus.inProgress;
    }

    final dificuldade = _chave(linha['difficulty']);
    final topico = _chave(linha['topic']);

    return ProblemProgress(
      problemId: lerInt(linha['id']),
      title: linha['title']?.toString() ?? '',
      description: linha['description']?.toString() ?? '',
      difficulty: dificuldade,
      difficultyLabel: rotuloDificuldade(dificuldade),
      topic: topico,
      topicLabel: rotuloTopico(topico),
      status: status,
      bestScore: melhorNota,
      attempts: tentativas.length,
      lastAttemptAt: ultima?.data,
      lastAttemptResults: List.unmodifiable([
        if (ultima != null)
          for (final r in ultima.respostas) r.certa,
      ]),
      level: _nivel(melhorNota),
    );
  }

  static ProgressLevel _nivel(double? melhorNota) {
    if (melhorNota == null) return ProgressLevel.none;
    if (melhorNota >= 100) return ProgressLevel.mastered;
    if (melhorNota >= 70) return ProgressLevel.good;
    return ProgressLevel.practice;
  }

  static int _porStatusEDificuldade(ProblemProgress a, ProblemProgress b) {
    final status = a.status.index.compareTo(b.status.index);
    return status != 0 ? status : _porDificuldadeEId(a, b);
  }

  static int _porDificuldadeEId(ProblemProgress a, ProblemProgress b) {
    final dificuldade = _posicao(
      _dificuldades,
      a.difficulty,
    ).compareTo(_posicao(_dificuldades, b.difficulty));
    return dificuldade != 0 ? dificuldade : a.problemId.compareTo(b.problemId);
  }

  // --- Agrupamentos ---

  static List<DifficultyProgress> _porDificuldade(List<ProblemProgress> lista) {
    return _dificuldades.entries.map((d) {
      final grupo = lista.where((p) => p.difficulty == d.key).toList();
      final concluidos = _concluidos(grupo);
      return DifficultyProgress(
        key: d.key,
        label: d.value,
        total: grupo.length,
        completed: concluidos,
        completionRate: _fracao(concluidos, grupo.length),
        averageScore: _mediaNotas(grupo),
      );
    }).toList();
  }

  static List<TopicProgress> _porTopico(
    List<ProblemProgress> lista,
    Map<String, ({int respondidas, int certas})> porTopico,
  ) {
    final chaves = lista.map((p) => p.topic).toSet().toList()
      ..sort((a, b) {
        final posicao = _posicao(_topicos, a).compareTo(_posicao(_topicos, b));
        return posicao != 0 ? posicao : a.compareTo(b);
      });

    return chaves.map((chave) {
      final grupo = lista.where((p) => p.topic == chave).toList();
      final media = _mediaNotas(grupo);
      return TopicProgress(
        key: chave,
        label: rotuloTopico(chave),
        total: grupo.length,
        attempted: grupo.where((p) => p.bestScore != null).length,
        completed: _concluidos(grupo),
        averageScore: media,
        normalized: media / 100,
        accuracy: _fracao(
          porTopico[chave]?.certas ?? 0,
          porTopico[chave]?.respondidas ?? 0,
        ),
      );
    }).toList();
  }

  static List<SkillArea> _porArea(
    List<ProblemProgress> lista,
    List<TopicProgress> topicos,
    Map<String, ({int respondidas, int certas})> porTopico,
  ) {
    return _areas.map((area) {
      final (chave, rotulo, _) = area;
      final grupo = lista.where((p) => _areaDe(p.topic) == chave).toList();
      final respostas = porTopico.entries.where((e) => _areaDe(e.key) == chave);
      final dadas = respostas.fold(0, (n, e) => n + e.value.respondidas);
      final boas = respostas.fold(0, (n, e) => n + e.value.certas);
      return SkillArea(
        key: chave,
        label: rotulo,
        total: grupo.length,
        attempted: grupo.where((p) => p.bestScore != null).length,
        accuracy: _fracao(boas, dadas),
        answered: dadas,
        correct: boas,
        topics: List.unmodifiable(
          topicos.where((t) => _areaDe(t.key) == chave),
        ),
      );
    }).toList();
  }

  /// Área do tópico; um tópico desconhecido conta como raciocínio ("outros").
  static String _areaDe(String topico) => _areas
      .firstWhere((a) => a.$3.contains(topico), orElse: () => _areas.last)
      .$1;

  static ProgressHighlights _destaques(
    List<ProblemProgress> lista,
    List<TopicProgress> topicos,
    List<SkillArea> areas,
  ) {
    SkillArea? areaForte;
    SkillArea? areaFraca;
    final tentadas = areas.where((a) => a.attempted > 0).toList();
    for (final a in tentadas) {
      if (areaForte == null || a.accuracy > areaForte.accuracy) areaForte = a;
    }
    // A pior é sempre outra área: ponto forte e fraco nunca se repetem
    for (final a in tentadas.where((a) => a != areaForte)) {
      if (areaFraca == null || a.accuracy < areaFraca.accuracy) areaFraca = a;
    }

    TopicProgress? forte;
    TopicProgress? fraco;
    for (final t in topicos.where((t) => t.attempted > 0)) {
      if (forte == null || t.averageScore > forte.averageScore) forte = t;
      if (fraco == null || t.averageScore < fraco.averageScore) fraco = t;
    }

    final novos = lista
        .where((p) => p.bestScore == null && p.topic == fraco?.key)
        .toList();
    novos.sort(_porDificuldadeEId);

    final tentados = lista.where((p) => p.bestScore != null).toList();
    tentados.sort((a, b) {
      final nota = a.bestScore!.compareTo(b.bestScore!);
      return nota != 0 ? nota : _porDificuldadeEId(a, b);
    });

    return ProgressHighlights(
      strongestTopic: forte,
      weakestTopic: fraco,
      strongestArea: areaForte,
      weakestArea: areaFraca,
      suggestedNextProblem: novos.firstOrNull ?? tentados.firstOrNull,
    );
  }

  static int _concluidos(List<ProblemProgress> lista) =>
      lista.where((p) => p.status == ProgressStatus.completed).length;

  static double _mediaNotas(List<ProblemProgress> lista) {
    final notas = lista.map((p) => p.bestScore).nonNulls.toList();
    if (notas.isEmpty) return 0;
    return notas.reduce((a, b) => a + b) / notas.length;
  }

  // --- Dias e sequência ---
  // Os dias são contados pelo calendário (dia + 1), nunca somando 24 horas,
  // para não errar em mudança de horário de verão.

  static DateTime _dia(DateTime d, [int deslocamento = 0]) =>
      DateTime(d.year, d.month, d.day + deslocamento);

  static int _sequenciaAtual(Map<DateTime, int> porDia, DateTime hoje) {
    // A sequência continua valendo se a última tentativa foi ontem
    var dia = _dia(hoje);
    if (!porDia.containsKey(dia)) dia = _dia(dia, -1);

    var sequencia = 0;
    while (porDia.containsKey(dia)) {
      sequencia++;
      dia = _dia(dia, -1);
    }
    return sequencia;
  }

  static int _melhorSequencia(Map<DateTime, int> porDia) {
    var melhor = 0;
    for (final inicio in porDia.keys) {
      // Só conta a partir do primeiro dia de cada sequência
      if (porDia.containsKey(_dia(inicio, -1))) continue;
      var tamanho = 1;
      while (porDia.containsKey(_dia(inicio, tamanho))) {
        tamanho++;
      }
      melhor = max(melhor, tamanho);
    }
    return melhor;
  }

  // --- Perguntas e textos ---

  static QuestionStats _estatistica(
    Map<String, dynamic> pergunta,
    List<LinhaResposta> respostas,
  ) {
    final certas = respostas.where((r) => r.certa).length;
    return QuestionStats(
      questionOrder: lerInt(pergunta['question_order']),
      statement: pergunta['statement']?.toString() ?? '',
      timesAnswered: respostas.length,
      timesCorrect: certas,
      accuracy: _fracao(certas, respostas.length),
    );
  }

  static String _chave(dynamic valor) =>
      valor?.toString().trim().toLowerCase() ?? '';

  /// Posição da chave no mapa; desconhecidas vão para o fim.
  static int _posicao(Map<String, String> mapa, String chave) {
    final indice = mapa.keys.toList().indexOf(chave);
    return indice == -1 ? mapa.length : indice;
  }

  static double _fracao(int parte, int total) => total == 0 ? 0 : parte / total;

  static int _metaDiaria(Map<String, dynamic>? metadados) {
    final meta = lerInt(metadados?['daily_goal_minutes']);
    return meta > 0 ? meta : metaDiariaPadrao;
  }

  static String _primeiroTexto(List<dynamic> opcoes) => opcoes
      .map((o) => o?.toString().trim() ?? '')
      .firstWhere((texto) => texto.isNotEmpty, orElse: () => '');

  /// Primeira letra do primeiro e do último nome.
  static String _iniciais(String nome) {
    final partes = nome.split(RegExp(r'\s+'));
    return [
      partes.first,
      if (partes.length > 1) partes.last,
    ].map((p) => String.fromCharCode(p.runes.first)).join().toUpperCase();
  }
}
