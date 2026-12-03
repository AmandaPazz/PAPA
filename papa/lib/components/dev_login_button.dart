import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Development shortcut: signs in using compile-time `--dart-define`
/// credentials (`TEST_EMAIL` and `TEST_PASSWORD`), e.g. passed via
/// `--dart-define-from-file=dev.json` during local debug runs.
///
/// Only rendered inside `if (kDebugMode)` on the login screen, so it is omitted
/// from release builds and hidden whenever either credential is empty. Test
/// overrides ([testEmail] / [testPassword]) allow widget tests to supply mock
/// credentials without bundling anything into app assets.
///
/// Outlined in gray with a "DEV" badge so it is never confused with the
/// primary blue "Entrar" button.
class DevLoginButton extends StatelessWidget {
  static const String _envEmail = String.fromEnvironment('TEST_EMAIL');
  static const String _envPassword = String.fromEnvironment('TEST_PASSWORD');

  /// Invoked with the configured test email and password.
  final void Function(String email, String password) onLogin;

  /// Disables the button while a sign-in request is in progress.
  final bool enabled;

  /// Optional test overrides used in widget tests instead of `--dart-define`.
  final String? testEmail;
  final String? testPassword;

  const DevLoginButton({
    super.key,
    required this.onLogin,
    this.enabled = true,
    this.testEmail,
    this.testPassword,
  });

  static const _mutedGray = Color(0xFF64748B);

  @override
  Widget build(BuildContext context) {
    final email = testEmail ?? _envEmail;
    final password = testPassword ?? _envPassword;
    if (email.isEmpty || password.isEmpty) {
      return const SizedBox.shrink();
    }

    return OutlinedButton(
      onPressed: enabled ? () => onLogin(email, password) : null,
      style: OutlinedButton.styleFrom(
        foregroundColor: _mutedGray,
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
                color: _mutedGray,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
