import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_fonts/google_fonts.dart';

/// Atalho de desenvolvimento: entra com a conta de teste do `.env`
/// (TEST_EMAIL e TEST_PASSWORD). A tela de login só o usa dentro de
/// `if (kDebugMode)`, então ele não existe no app de release. Sem as duas
/// chaves no `.env`, não aparece.
///
/// Contornado em cinza e com a etiqueta "DEV", para não ser confundido com o
/// botão azul "Entrar".
class DevLoginButton extends StatelessWidget {
  /// Recebe o e-mail e a senha lidos do `.env`.
  final void Function(String email, String password) onLogin;

  /// Desliga o botão enquanto um login está em andamento.
  final bool enabled;

  const DevLoginButton({super.key, required this.onLogin, this.enabled = true});

  static const _cinza = Color(0xFF64748B);

  @override
  Widget build(BuildContext context) {
    final email = dotenv.isInitialized ? dotenv.maybeGet('TEST_EMAIL') : null;
    final senha = dotenv.isInitialized
        ? dotenv.maybeGet('TEST_PASSWORD')
        : null;
    if (email == null || email.isEmpty || senha == null || senha.isEmpty) {
      return const SizedBox.shrink();
    }

    return OutlinedButton(
      onPressed: enabled ? () => onLogin(email, senha) : null,
      style: OutlinedButton.styleFrom(
        foregroundColor: _cinza,
        minimumSize: const Size.fromHeight(52),
        side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'DEV',
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'Entrar com conta de teste',
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _cinza,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
