import 'dart:math' as math;

import '../services/auth_service.dart';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'main_screen.dart';

/// Student registration screen ("Crie sua conta") following the PAPA design tokens.
class SignUpScreen extends StatefulWidget {
  /// Optional callback invoked when the registration form is valid and submitted.
  /// Returns an error message to display inline, or `null` on success.
  final Future<String?> Function({
    required String name,
    required String username,
    required String email,
    required String password,
  })?
  onSignUpSubmit;

  /// Optional callback invoked when the user taps the back button or "Entrar".
  final VoidCallback? onNavigateToLogin;

  const SignUpScreen({super.key, this.onSignUpSubmit, this.onNavigateToLogin});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  // Exact colors from the 360x800 registration SVG
  static const Color _primaryBlue = Color(0xFF0047F7);
  static const Color _softBlueBg = Color(0xFFEAF0FF);
  static const Color _textDark = Color(0xFF14213D);
  static const Color _errorRed = Color(0xFFDC2626);
  static const Color _errorRedBg = Color(0xFFFEE2E2);

  static const int _minPasswordLength = 8;
  static const int _minUsernameLength = 3;
  static final RegExp _usernameRegex = RegExp(r'^[a-zA-Z0-9_]+$');
  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  final AuthService _authService = AuthService();
  final FocusNode _nameFocusNode = FocusNode();
  final FocusNode _usernameFocusNode = FocusNode();
  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();
  final FocusNode _confirmPasswordFocusNode = FocusNode();

  bool _useUsernameAsDisplayName = true;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isSubmitting = false;
  bool _hasSubmittedOnce = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameFocusNode.dispose();
    _usernameFocusNode.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    if (_useUsernameAsDisplayName) return null;
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Informe como quer ser chamado(a).';
    }
    if (trimmed.length < 2) {
      return 'Digite pelo menos 2 caracteres.';
    }
    return null;
  }

  String? _validateUsername(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Escolha um nome de usuário.';
    }
    if (trimmed.length < _minUsernameLength) {
      return 'O usuário deve ter pelo menos $_minUsernameLength caracteres.';
    }
    if (!_usernameRegex.hasMatch(trimmed)) {
      return 'Use apenas letras, números e underline (_), sem espaços.';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Informe seu e-mail para continuar.';
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Digite um e-mail válido.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'Crie uma senha para continuar.';
    }
    if (password.length < _minPasswordLength) {
      return 'A senha deve ter pelo menos $_minPasswordLength caracteres.';
    }
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    final confirmPassword = value ?? '';
    if (confirmPassword.isEmpty) {
      return 'Confirme sua senha para continuar.';
    }
    if (confirmPassword != _passwordController.text) {
      return 'As senhas não coincidem.';
    }
    return null;
  }

  void _clearInlineError() {
    if (_errorMessage != null) {
      setState(() => _errorMessage = null);
    }
  }

  void _handleBackToLogin() {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    if (widget.onNavigateToLogin != null) {
      widget.onNavigateToLogin!();
      return;
    }
    Navigator.of(context).maybePop();
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _hasSubmittedOnce = true;
      _errorMessage = null;
    });

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final chosenUsername = _usernameController.text.trim();
      final chosenName = _useUsernameAsDisplayName
          ? chosenUsername
          : _nameController.text.trim();

      if (widget.onSignUpSubmit != null) {
        final error = await widget.onSignUpSubmit!(
          name: chosenName,
          username: chosenUsername,
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
        if (!mounted) return;
        if (error != null && error.isNotEmpty) {
          setState(() => _errorMessage = error);
        } else {
          _navigateToHome();
        }
        return;
      }

      final result = await _authService.signUp(
        name: chosenName,
        username: chosenUsername,
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;

      if (!result.success) {
        setState(() => _errorMessage = result.errorMessage);
        return;
      }

      if (result.requiresEmailConfirmation) {
        await _showEmailConfirmationDialog();
        if (mounted) _handleBackToLogin();
        return;
      }

      _navigateToHome();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Não foi possível criar sua conta agora. Tente novamente.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _showEmailConfirmationDialog() {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Confirme seu e-mail'),
        content: Text(
          'Enviamos um link de confirmação para ${_emailController.text.trim()}. '
          'Abra seu e-mail para ativar a conta e depois faça login.',
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Ir para o login'),
          ),
        ],
      ),
    );
  }

  void _navigateToHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const MainScreen()),
      (route) => false,
    );
  }

  InputDecoration _buildInputDecoration({
    required String hintText,
    Widget? suffixIcon,
  }) {
    const borderRadius = BorderRadius.all(Radius.circular(14));

    return InputDecoration(
      hintText: hintText,
      hintStyle: GoogleFonts.inter(
        color: _textDark.withValues(alpha: 0.5),
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
      filled: true,
      fillColor: _softBlueBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      suffixIcon: suffixIcon,
      border: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide.none,
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: Colors.transparent, width: 1.5),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: _primaryBlue, width: 1.6),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: _errorRed, width: 1.5),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: _errorRed, width: 1.8),
      ),
      errorStyle: GoogleFonts.inter(
        color: _errorRed,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.translucent,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: math.max(0.0, constraints.maxHeight - 48),
                      maxWidth: 480,
                    ),
                    child: IntrinsicHeight(
                    child: Form(
                      key: _formKey,
                      autovalidateMode: _hasSubmittedOnce
                          ? AutovalidateMode.onUserInteraction
                          : AutovalidateMode.disabled,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildBackButton(),
                          const SizedBox(height: 24),
                          _buildHeader(),
                          const SizedBox(height: 28),
                          _buildInlineErrorBanner(),
                          _buildFieldLabel('Nome de usuário'),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _usernameController,
                            focusNode: _usernameFocusNode,
                            enabled: !_isSubmitting,
                            keyboardType: TextInputType.text,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.newUsername],
                            autocorrect: false,
                            style: GoogleFonts.inter(
                              color: _textDark,
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                            decoration: _buildInputDecoration(
                              hintText: 'seu_usuario',
                            ),
                            validator: _validateUsername,
                            onChanged: (_) => _clearInlineError(),
                            onFieldSubmitted: (_) => _useUsernameAsDisplayName
                                ? _emailFocusNode.requestFocus()
                                : _nameFocusNode.requestFocus(),
                          ),
                          const SizedBox(height: 12),
                          InkWell(
                            onTap: _isSubmitting
                                ? null
                                : () => setState(() {
                                    _useUsernameAsDisplayName =
                                        !_useUsernameAsDisplayName;
                                  }),
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: Checkbox(
                                      value: _useUsernameAsDisplayName,
                                      activeColor: _primaryBlue,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      onChanged: _isSubmitting
                                          ? null
                                          : (value) => setState(() {
                                              _useUsernameAsDisplayName =
                                                  value ?? true;
                                            }),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Usar meu nome de usuário como nome no app',
                                      style: GoogleFonts.inter(
                                        color: _textDark.withValues(alpha: 0.8),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (!_useUsernameAsDisplayName) ...[
                            const SizedBox(height: 14),
                            _buildFieldLabel('Como quer ser chamado(a)?'),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _nameController,
                              focusNode: _nameFocusNode,
                              enabled: !_isSubmitting,
                              keyboardType: TextInputType.name,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.name],
                              style: GoogleFonts.inter(
                                color: _textDark,
                                fontSize: 14,
                                fontWeight: FontWeight.w400,
                              ),
                              decoration: _buildInputDecoration(
                                hintText: 'Seu nome',
                              ),
                              validator: _validateName,
                              onChanged: (_) => _clearInlineError(),
                              onFieldSubmitted: (_) =>
                                  _emailFocusNode.requestFocus(),
                            ),
                          ],
                          const SizedBox(height: 18),
                          _buildFieldLabel('E-mail'),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _emailController,
                            focusNode: _emailFocusNode,
                            enabled: !_isSubmitting,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            autocorrect: false,
                            style: GoogleFonts.inter(
                              color: _textDark,
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                            decoration: _buildInputDecoration(
                              hintText: 'email@gmail.com',
                            ),
                            validator: _validateEmail,
                            onChanged: (_) => _clearInlineError(),
                            onFieldSubmitted: (_) =>
                                _passwordFocusNode.requestFocus(),
                          ),
                          const SizedBox(height: 18),
                          _buildFieldLabel('Crie uma senha'),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _passwordController,
                            focusNode: _passwordFocusNode,
                            enabled: !_isSubmitting,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.newPassword],
                            style: GoogleFonts.inter(
                              color: _textDark,
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                            decoration: _buildInputDecoration(
                              hintText: 'Mínimo de 8 caracteres',
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                tooltip: _obscurePassword
                                    ? 'Mostrar senha'
                                    : 'Ocultar senha',
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: _textDark.withValues(alpha: 0.55),
                                  size: 21,
                                ),
                              ),
                            ),
                            validator: _validatePassword,
                            onChanged: (_) => _clearInlineError(),
                            onFieldSubmitted: (_) =>
                                _confirmPasswordFocusNode.requestFocus(),
                          ),
                          const SizedBox(height: 18),
                          _buildFieldLabel('Confirmar senha'),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _confirmPasswordController,
                            focusNode: _confirmPasswordFocusNode,
                            enabled: !_isSubmitting,
                            obscureText: _obscureConfirmPassword,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.newPassword],
                            style: GoogleFonts.inter(
                              color: _textDark,
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                            decoration: _buildInputDecoration(
                              hintText: 'Confirme sua senha',
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscureConfirmPassword =
                                      !_obscureConfirmPassword,
                                ),
                                tooltip: _obscureConfirmPassword
                                    ? 'Mostrar senha'
                                    : 'Ocultar senha',
                                icon: Icon(
                                  _obscureConfirmPassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: _textDark.withValues(alpha: 0.55),
                                  size: 21,
                                ),
                              ),
                            ),
                            validator: _validateConfirmPassword,
                            onChanged: (_) => _clearInlineError(),
                            onFieldSubmitted: (_) => _handleSubmit(),
                          ),
                          const SizedBox(height: 32),
                          _buildSubmitButton(),
                          const Spacer(),
                          const SizedBox(height: 28),
                          _buildLoginFooter(),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBackButton() {
    return Material(
      color: _softBlueBg,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _handleBackToLogin,
        borderRadius: BorderRadius.circular(12),
        child: const SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: Icon(Icons.chevron_left_rounded, color: _textDark, size: 24),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Crie sua conta',
          style: GoogleFonts.poppins(
            color: _textDark,
            fontSize: 24,
            fontWeight: FontWeight.w700,
            height: 1.2,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Comece a treinar lógica e algoritmos\nno seu ritmo com o Papa.',
          style: GoogleFonts.inter(
            color: _textDark.withValues(alpha: 0.7),
            fontSize: 14,
            fontWeight: FontWeight.w400,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _buildFieldLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.inter(
        color: _textDark,
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _buildInlineErrorBanner() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: _errorMessage == null
          ? const SizedBox.shrink(key: ValueKey('no-error'))
          : Padding(
              key: ValueKey(_errorMessage),
              padding: const EdgeInsets.only(bottom: 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: _errorRedBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _errorRed.withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.error_outline_rounded,
                        color: _errorRed,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: GoogleFonts.inter(
                          color: _errorRed,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: _isSubmitting ? null : _handleSubmit,
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryBlue,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _primaryBlue.withValues(alpha: 0.6),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: _isSubmitting
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            : Text(
                'Criar conta',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }

  Widget _buildLoginFooter() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Já possui uma conta? ',
          style: GoogleFonts.inter(
            color: _textDark.withValues(alpha: 0.6),
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
          ),
        ),
        InkWell(
          onTap: _isSubmitting ? null : _handleBackToLogin,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            child: Text(
              'Entrar',
              style: GoogleFonts.poppins(
                color: _primaryBlue,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
