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
  // O símbolo "!" no final garante ao Flutter que a variável não será nula
  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  runApp(const MeuApp());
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
