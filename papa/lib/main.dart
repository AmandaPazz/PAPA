import 'package:flutter/material.dart';

// Importamos o arquivo da tela que acabamos de criar na pasta screens.
import 'screens/home_screen.dart';

// A função main() é a porta de entrada do aplicativo.
// O Flutter sempre procura essa função para começar a rodar o app.
void main() {
  runApp(const MeuApp());
}

class MeuApp extends StatelessWidget {
  const MeuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // O title define o nome do aplicativo (aparece quando minimizamos o app no celular).
      title: 'Projeto Papa',

      // Remove aquela faixa vermelha com a palavra "DEBUG" que fica no canto superior direito.
      debugShowCheckedModeBanner: false,

      // A propriedade "home" define qual é a primeira tela que o aplicativo vai mostrar.
      // Aqui nós conectamos com a HomeScreen que criamos no Passo A.
      home: const HomeScreen(),
    );
  }
}
