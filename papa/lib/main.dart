import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
// Importa o pacote que lê o arquivo .env
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Carrega o arquivo .env para a memória do aplicativo
  await dotenv.load(fileName: ".env");

  // 2. Inicializa o Supabase lendo as variáveis de ambiente sem hardcode
  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  // 3. Autenticação Anônima (Critério de Aceite: Método de autenticação definido)
  // Verifica se o usuário já está logado. Se não estiver, cria uma sessão anônima.
  // Isso permite salvar o progresso do usuário no banco futuramente, como pedido no print.
  final session = Supabase.instance.client.auth.currentSession;
  if (session == null) {
    await Supabase.instance.client.auth.signInAnonymously();
  }

  runApp(const MeuApp());
} // <- Chave que estava faltando para fechar o main()

/// PROVISÓRIO: em modo debug, entra com o usuário de teste do .env
/// (TEST_EMAIL e TEST_PASSWORD). Se as variáveis não existirem, não faz nada.
Future<void> _loginDeTeste() async {
  if (!kDebugMode) return;

  final auth = Supabase.instance.client.auth;
  // Já existe sessão salva: não precisa logar de novo
  if (auth.currentSession != null) return;

  final email = dotenv.env['TEST_EMAIL'];
  final senha = dotenv.env['TEST_PASSWORD'];
  if (email == null || email.isEmpty || senha == null || senha.isEmpty) {
    return;
  }

  try {
    await auth.signInWithPassword(email: email, password: senha);
  } catch (erro) {
    // Falha no login de teste não deve impedir o app de abrir
    debugPrint('Login de teste falhou: $erro');
  }
}

class MeuApp extends StatelessWidget {
  const MeuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Projeto Papa',
      home: HomeScreen(),
    );
  }
}
