import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/onboarding_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // 1. Carrega o arquivo .env para a memória do aplicativo
    await dotenv.load(fileName: ".env");

    // 2. Inicializa o Supabase lendo as variáveis de ambiente sem hardcode
    await Supabase.initialize(
      url: dotenv.env['SUPABASE_URL']!,
      anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
    ).timeout(const Duration(seconds: 5));

    // 3. Faxina de migração: se sobrou alguma sessão anônima antiga no aparelho
    // (da época do _loginDeTeste), encerra para exigir login real do aluno
    final auth = Supabase.instance.client.auth;
    if (auth.currentUser?.isAnonymous == true) {
      await auth.signOut();
    }
  } catch (erro) {
    debugPrint('Erro na inicialização do app: $erro');
  }

  runApp(const MeuApp());
}

class MeuApp extends StatelessWidget {
  const MeuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Projeto Papa',
      home: OnboardingScreen(),
    );
  }
}
