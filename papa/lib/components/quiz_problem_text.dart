import 'package:flutter/material.dart';

/// Abre o enunciado completo do problema num painel arrastável.
Future<void> mostrarProblema(
  BuildContext context, {
  required String titulo,
  required Future<String> resumo,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.grey[900],
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      minChildSize: 0.3,
      maxChildSize: 0.95,
      builder: (context, rolagem) => FutureBuilder<String>(
        future: resumo,
        builder: (context, snapshot) {
          final Widget conteudo;
          if (snapshot.connectionState == ConnectionState.waiting) {
            conteudo = const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            );
          } else if (snapshot.hasError) {
            conteudo = Text(
              'Não foi possível carregar o problema:\n${snapshot.error}',
              style: const TextStyle(color: Colors.redAccent),
            );
          } else {
            conteudo = Text(
              snapshot.data!,
              style: const TextStyle(color: Colors.white70, height: 1.5),
            );
          }

          return ListView(
            controller: rolagem,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              // Alça para arrastar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                titulo,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              conteudo,
            ],
          );
        },
      ),
    ),
  );
}
