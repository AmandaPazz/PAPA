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

    // 1. Load .env environment variables into memory
    await dotenv.load(fileName: '.env');

    // 2. Initialize Supabase from environment variables (no hardcoded keys)
    await Supabase.initialize(
      url: dotenv.env['SUPABASE_URL']!,
      anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
    ).timeout(const Duration(seconds: 5));

    // 3. Migration cleanup: sign out any leftover anonymous session so real
    // student authentication is required.
    final auth = Supabase.instance.client.auth;
    if (auth.currentUser?.isAnonymous == true) {
      await auth.signOut();
    }

    isLoggedIn = AuthService().isLoggedIn;
  } catch (error) {
    debugPrint('App initialization error: $error');
  }

  final Widget initialScreen = isLoggedIn
      ? const MainScreen()
      : (hasSeenOnboarding ? const LoginScreen() : const OnboardingScreen());

  runApp(PapaApp(initialScreen: initialScreen));
}

class PapaApp extends StatefulWidget {
  final Widget initialScreen;

  const PapaApp({super.key, this.initialScreen = const OnboardingScreen()});

  @override
  State<PapaApp> createState() => _PapaAppState();
}

class _PapaAppState extends State<PapaApp> {
  // Remote navigation key used to push screens from auth event listeners
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    _listenToPasswordRecovery();
  }

  void _listenToPasswordRecovery() {
    try {
      _authSubscription = Supabase.instance.client.auth.onAuthStateChange
          .listen((data) {
            if (data.event == AuthChangeEvent.passwordRecovery) {
              _openResetPasswordScreen();
            }
          });
    } catch (error) {
      debugPrint('Supabase not initialized yet to listen for auth events: $error');
    }
  }

  void _openResetPasswordScreen() {
    // Wait until MaterialApp finishes mounting before navigating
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
