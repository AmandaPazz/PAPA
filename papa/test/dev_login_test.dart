import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:papa/screens/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  // LoginScreen constructs AuthService, which reads Supabase.instance.
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://teste.invalid',
      publishableKey: 'teste',
    );
  });

  Future<(String, String)?> openAndSubmit(
    WidgetTester tester, {
    String? email,
    String? password,
  }) async {
    // Wide viewport because the test font is wider than the app font.
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    (String, String)? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          debugTestEmail: email,
          debugTestPassword: password,
          onLoginSubmit: (submittedEmail, submittedPassword) async {
            submitted = (submittedEmail, submittedPassword);
            return 'stopped here'; // prevents navigation
          },
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1)); // mascot animates continuously
    final button = find.text('Entrar com conta de teste');
    if (button.evaluate().isEmpty) return null;
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump(const Duration(seconds: 1)); // mascot animates continuously
    return submitted;
  }

  testWidgets('test account: fills and submits debug credentials', (
    tester,
  ) async {
    // Dummy credentials for test only.
    final submitted = await openAndSubmit(
      tester,
      email: 'aluno@exemplo.com',
      password: 'senha-de-teste',
    );
    expect(submitted, ('aluno@exemplo.com', 'senha-de-teste'));
    expect(find.text('aluno@exemplo.com'), findsOneWidget);
  });

  testWidgets('test account: hidden when password is empty', (
    tester,
  ) async {
    expect(
      await openAndSubmit(tester, email: 'aluno@exemplo.com', password: ''),
      isNull,
    );
    expect(find.text('Entrar com conta de teste'), findsNothing);
  });
}
