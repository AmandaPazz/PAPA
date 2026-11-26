import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
// Importa o pacote que lê o arquivo .env
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'screens/login_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // 1. Carrega o arquivo .env para a memória do aplicativo
    await dotenv.load(fileName: ".env");

    // 2. Inicializa o Supabase lendo as variáveis de ambiente sem hardcode
    await Supabase.initialize(
      url: dotenv.env['SUPABASE_URL']!,
      anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
    ).timeout(const Duration(seconds: 5));

    // 3. Autenticação inicial (tenta login de teste do .env ou sessão anônima)
    await _loginDeTeste();
  } catch (erro) {
    debugPrint('Erro na inicialização do app: $erro');
  }

  runApp(const MeuApp());
}

/// PROVISÓRIO: em modo debug, entra com o usuário de teste do .env
/// (TEST_EMAIL e TEST_PASSWORD) ou tenta criar uma sessão anônima sem travar o app.
Future<void> _loginDeTeste() async {
  final auth = Supabase.instance.client.auth;
  // Já existe sessão salva: não precisa logar de novo
  if (auth.currentSession != null) return;

  final email = dotenv.env['TEST_EMAIL'];
  final senha = dotenv.env['TEST_PASSWORD'];

  try {
    if (kDebugMode &&
        email != null &&
        email.isNotEmpty &&
        senha != null &&
        senha.isNotEmpty) {
      await auth
          .signInWithPassword(email: email, password: senha)
          .timeout(const Duration(seconds: 4));
      return;
    }

    await auth.signInAnonymously().timeout(const Duration(seconds: 4));
  } catch (erro) {
    // Falha no login de teste/anônimo não deve impedir o app de abrir
    debugPrint('Autenticação inicial falhou: $erro');
  }
}

class MeuApp extends StatelessWidget {
  const MeuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Projeto Papa',
      // Opens directly on the login screen during authentication flow development
      home: LoginScreen(),
    );
  }
}
