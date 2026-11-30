import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/login_screen.dart';
import 'screens/main_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/reset_password_screen.dart';
import 'services/auth_service.dart';
import 'services/device_feedback_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  bool isLoggedIn = false;
  bool hasSeenOnboarding = false;

  try {
    await DeviceFeedbackService.instance.init();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    hasSeenOnboarding =
        prefs.getBool(OnboardingScreen.hasSeenOnboardingKey) ?? false;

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

    isLoggedIn = AuthService().isLoggedIn;
  } catch (erro) {
    debugPrint('Erro na inicialização do app: $erro');
  }

  final Widget initialScreen = isLoggedIn
      ? const MainScreen()
      : (hasSeenOnboarding ? const LoginScreen() : const OnboardingScreen());

  runApp(MeuApp(initialScreen: initialScreen));
}

class MeuApp extends StatefulWidget {
  final Widget initialScreen;

  const MeuApp({
    super.key,
    this.initialScreen = const OnboardingScreen(),
  });

  @override
  State<MeuApp> createState() => _MeuAppState();
}

class _MeuAppState extends State<MeuApp> {
  // Controle remoto da navegação para conseguir trocar de tela de fora das telas
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    _ouvirRecuperacaoDeSenha();
  }

  void _ouvirRecuperacaoDeSenha() {
    try {
      _authSubscription = Supabase.instance.client.auth.onAuthStateChange
          .listen((data) {
            if (data.event == AuthChangeEvent.passwordRecovery) {
              _abrirTelaNovaSenha();
            }
          });
    } catch (erro) {
      debugPrint('Supabase ainda não inicializado para escutar eventos: $erro');
    }
  }

  void _abrirTelaNovaSenha() {
    // Garante que a navegação só aconteça depois que o MaterialApp terminar de montar
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const ResetPasswordScreen()),
        (route) => false,
      );
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Projeto Papa',
      home: widget.initialScreen,
    );
  }
}
