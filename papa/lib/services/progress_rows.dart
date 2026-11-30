// Leitura das linhas cruas do banco, usada pelo ProgressCalculator.

/// Tentativa lida do banco, já com tipos e horário local.
class LinhaTentativa {
  final int id;
  final int numero;
  final int acertos;
  final int total;
  final double nota;
  final int tempoSegundos;
  final DateTime data;

  /// Respostas na ordem das perguntas.
  final List<LinhaResposta> respostas;

  const LinhaTentativa({
    required this.id,
    required this.numero,
    required this.acertos,
    required this.total,
    required this.nota,
    required this.tempoSegundos,
    required this.data,
    required this.respostas,
  });

  factory LinhaTentativa.fromMap(Map<String, dynamic> map) {
    final respostas = lerLinhas(map['question_attempts'])
        .map(LinhaResposta.fromMap)
        .toList();
    respostas.sort((a, b) {
      final ordem = a.ordem.compareTo(b.ordem);
      return ordem != 0 ? ordem : a.questionId.compareTo(b.questionId);
    });

    return LinhaTentativa(
      id: lerInt(map['id']),
      numero: lerInt(map['attempt_number']),
      acertos: lerInt(map['correct_count']),
      total: lerInt(map['total_questions']),
      // Nula no banco quando a tentativa tem 0 perguntas
      nota: lerDouble(map['score_percentage']),
      tempoSegundos: lerInt(map['time_seconds']),
      data:
          lerData(map['completed_at']) ??
          lerData(map['created_at']) ??
          (throw FormatException('Tentativa ${map['id']} sem data')),
      respostas: respostas,
    );
  }

  /// Ordena da mais antiga para a mais recente.
  static int porData(LinhaTentativa a, LinhaTentativa b) {
    final data = a.data.compareTo(b.data);
    return data != 0 ? data : a.id.compareTo(b.id);
  }
}

/// Resposta a uma pergunta dentro de uma tentativa.
class LinhaResposta {
  final int questionId;
  final int ordem;
  final bool certa;

  const LinhaResposta({
    required this.questionId,
    required this.ordem,
    required this.certa,
  });

  factory LinhaResposta.fromMap(Map<String, dynamic> map) {
    final pergunta = map['questions'] as Map<String, dynamic>?;
    return LinhaResposta(
      questionId: lerInt(map['question_id']),
      ordem: lerInt(pergunta?['question_order']),
      certa: map['is_correct'] == true,
    );
  }
}

/// Lista aninhada devolvida pelo Supabase; vazia se vier nula.
List<Map<String, dynamic>> lerLinhas(dynamic valor) =>
    (valor as List? ?? const []).cast<Map<String, dynamic>>().toList();

int lerInt(dynamic valor) => lerDouble(valor).toInt();

/// O tipo numeric pode chegar como número ou texto, dependendo do driver.
double lerDouble(dynamic valor) {
  if (valor is num) return valor.toDouble();
  if (valor is String) return double.tryParse(valor) ?? 0;
  return 0;
}

/// As colunas `timestamp` guardam UTC, mas chegam sem fuso. Sem acrescentar
/// o 'Z', o Dart leria como horário local e trocaria o dia perto da meia-noite.
DateTime? lerData(dynamic valor) {
  if (valor == null) return null;
  final texto = valor.toString();
  final data = DateTime.tryParse(texto);
  if (data == null || data.isUtc) return data?.toLocal();
  return DateTime.tryParse('${texto}Z')?.toLocal();
}
