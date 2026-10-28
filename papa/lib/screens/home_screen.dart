import 'package:flutter/material.dart';

// Criamos a nossa tela inicial.
// Usamos StatelessWidget porque esta tela é estática, ou seja,
// ela apenas mostra algo e não muda seu estado interno no momento.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // backgroundColor altera a cor do fundo da tela inteira.
      backgroundColor: Colors.black,

      // O widget Center garante que tudo o que for colocado
      // dentro dele fique exatamente no meio da tela.
      body: Center(
        // O widget Text é responsável por desenhar palavras na tela.
        child: Text(
          'papa',
          style: TextStyle(
            // Aqui estilizamos o texto: cor branca, tamanho 48 e negrito.
            color: Colors.white,
            fontSize: 48,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
