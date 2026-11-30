import 'progress_summary.dart';

/// Dados da tela de perfil: quem é o aluno e o resumo do progresso.
class ProfileData {
  /// Nome para exibir; 'Visitante' se não houver nome nem e-mail.
  final String displayName;

  /// Nome de usuário, sem '@'; vazio se não houver.
  final String username;

  /// E-mail da conta; vazio para sessão anônima.
  final String email;

  /// Data local de criação da conta; nula se desconhecida.
  final DateTime? memberSince;

  /// Uma ou duas letras maiúsculas para o avatar, ex.: 'AP'.
  final String initials;

  /// Meta diária de estudo, em minutos (15 se o aluno nunca escolheu).
  final int dailyGoalMinutes;

  /// Resumo do progresso.
  final ProgressSummary summary;

  const ProfileData({
    required this.displayName,
    required this.username,
    required this.email,
    required this.memberSince,
    required this.initials,
    required this.dailyGoalMinutes,
    required this.summary,
  });
}
