import 'package:supabase_flutter/supabase_flutter.dart';

import 'progress_controller.dart';

ProgressController? _compartilhado;

/// Progresso usado pelas trilhas (início, problemas e tela da trilha). É um só
/// para o app inteiro: recarrega com o sinal do quiz e ao entrar ou sair da
/// conta.
// ponytail: busca separada da aba Perfil (2 consultas iguais ao visitar as
// duas); unificar quando a MainScreen puder repassar o próprio controller.
ProgressController get trailProgress => _compartilhado ??= _criar();

/// Troca o progresso das trilhas, por exemplo pelos dados de exemplo (sem
/// login). Use antes do runApp.
set trailProgress(ProgressController controller) => _compartilhado = controller;

ProgressController _criar() {
  final controller = ProgressController();
  try {
    Supabase.instance.client.auth.onAuthStateChange.listen((estado) {
      if (estado.event == AuthChangeEvent.signedIn ||
          estado.event == AuthChangeEvent.signedOut) {
        controller.refresh();
      }
    });
  } catch (_) {
    // Supabase não inicializou (sem internet ou em testes): a tela mostra o erro
  }
  return controller;
}
