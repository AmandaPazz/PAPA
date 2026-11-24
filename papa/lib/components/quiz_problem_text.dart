import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Abre o enunciado completo do problema num painel arrastável alinhado ao design do Figma.
Future<void> mostrarProblema(
  BuildContext context, {
  required String titulo,
  required Future<String> resumo,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.62,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      builder: (context, rolagem) => FutureBuilder<String>(
        future: resumo,
        builder: (context, snapshot) {
          final Widget conteudo;
          if (snapshot.connectionState == ConnectionState.waiting) {
            conteudo = const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFF0047FF)),
              ),
            );
          } else if (snapshot.hasError) {
            conteudo = Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'Não foi possível carregar o problema:\n${snapshot.error}',
                style: GoogleFonts.inter(
                  color: const Color(0xFFDC2626),
                  fontSize: 13.5,
                ),
              ),
            );
          } else {
            conteudo = Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF3FF),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                snapshot.data!,
                style: GoogleFonts.inter(
                  color: const Color(0xFF334155),
                  fontSize: 14,
                  height: 1.55,
                ),
              ),
            );
          }

          return ListView(
            controller: rolagem,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              // Alça para arrastar
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF3FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.article_outlined,
                      color: Color(0xFF0047FF),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Enunciado do problema',
                          style: GoogleFonts.inter(
                            color: const Color(0xFF64748B),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          titulo,
                          style: GoogleFonts.poppins(
                            color: const Color(0xFF0F172A),
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              conteudo,
            ],
          );
        },
      ),
    ),
  );
}
