import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:papa/screens/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  // A tela cria um AuthService, que lê Supabase.instance. Endereço fictício.
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://teste.invalid',
      publishableKey: 'teste',
    );
  });

  Future<(String, String)?> abrir(WidgetTester tester, String env) async {
    dotenv.loadFromString(envString: env, isOptional: true);
    // Larga: a fonte de teste é bem mais larga que a do app
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    (String, String)? enviado;
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onLoginSubmit: (email, senha) async {
            enviado = (email, senha);
            return 'parou aqui'; // não navega
          },
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1)); // o mascote anima sem parar
    final botao = find.text('Entrar com conta de teste');
    if (botao.evaluate().isEmpty) return null;
    await tester.ensureVisible(botao);
    await tester.tap(botao);
    await tester.pump(const Duration(seconds: 1)); // o mascote anima sem parar
    return enviado;
  }

  testWidgets('conta de teste: preenche e envia com os dados do .env', (
    tester,
  ) async {
    // Valores fictícios, só para o teste
    final enviado = await abrir(
      tester,
      'TEST_EMAIL=aluno@exemplo.com\nTEST_PASSWORD=senha-de-teste',
    );
    expect(enviado, ('aluno@exemplo.com', 'senha-de-teste'));
    expect(find.text('aluno@exemplo.com'), findsOneWidget);
  });

  testWidgets('conta de teste: some sem as chaves no .env', (tester) async {
    expect(await abrir(tester, 'TEST_EMAIL=aluno@exemplo.com'), isNull);
    expect(find.text('Entrar com conta de teste'), findsNothing);
  });
}
