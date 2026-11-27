import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../components/container_dot.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';
import 'signup_screen.dart';

/// Authentication screen allowing students to sign in with email and password
/// or via Google account, following the PAPA visual design system.
class LoginScreen extends StatefulWidget {
  /// Optional callback invoked when the form is valid and submitted.
  /// Returns an error message to display inline, or `null` on success.
  final Future<String?> Function(String email, String password)? onLoginSubmit;

  /// Optional callback invoked when the user taps "Entrar com conta google".
  final Future<void> Function()? onGoogleSignInTap;

  /// Optional callback invoked when the user taps "Esqueci minha senha".
  final VoidCallback? onForgotPasswordTap;

  /// Optional callback invoked when the user taps "Cadastre-se".
  final VoidCallback? onSignUpTap;

  const LoginScreen({
    super.key,
    this.onLoginSubmit,
    this.onGoogleSignInTap,
    this.onForgotPasswordTap,
    this.onSignUpTap,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  // Design tokens aligned with the existing PAPA screens
  static const Color _primaryBlue = Color(0xFF0047FF);
  static const Color _softBlueBg = Color(0xFFEEF3FF);
  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textSubtle = Color(0xFF64748B);
  static const Color _hintText = Color(0xFF94A3B8);
  static const Color _borderLight = Color(0xFFE2E8F0);
  static const Color _accentOrange = Color(0xFFFF4D00);
  static const Color _errorRed = Color(0xFFDC2626);
  static const Color _errorRedBg = Color(0xFFFEE2E2);

  static const int _minPasswordLength = 8;
  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();
  final AuthService _authService = AuthService();

  late final AnimationController _entranceController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  bool _hasSubmittedOnce = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(_fadeAnimation);

    _entranceController.forward();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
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
      return 'Informe sua senha para continuar.';
    }
    if (password.length < _minPasswordLength) {
      return 'A senha deve ter pelo menos $_minPasswordLength caracteres.';
    }
    return null;
  }

  void _clearInlineError() {
    if (_errorMessage != null) {
      setState(() => _errorMessage = null);
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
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
      final String? error;

      if (widget.onLoginSubmit != null) {
        error = await widget.onLoginSubmit!(
          _emailController.text.trim(),
          _passwordController.text,
        );
      } else {
        final result = await _authService.signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
        error = result.errorMessage;
      }

      if (!mounted) return;
      if (error != null && error.isNotEmpty) {
        setState(() => _errorMessage = error);
      } else {
        _navigateToHome();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Não foi possível entrar agora. Tente novamente.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _navigateToHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  Future<void> _handleForgotPassword() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();

    final sentEmail = await showDialog<String>(
      context: context,
      builder: (_) => _ForgotPasswordDialog(
        initialEmail: _emailController.text.trim(),
        authService: _authService,
        emailValidator: _validateEmail,
        inputDecoration: _buildInputDecoration(hintText: 'email@gmail.com'),
      ),
    );

    if (!mounted || sentEmail == null || sentEmail.isEmpty) return;

    _showSnackBar(
      'Link enviado para $sentEmail. Verifique sua caixa de entrada e o spam.',
    );
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();

    if (widget.onGoogleSignInTap == null) {
      _showSnackBar('Login com Google estará disponível em breve.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await widget.onGoogleSignInTap!();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Não foi possível conectar com o Google no momento.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  InputDecoration _buildInputDecoration({
    required String hintText,
    Widget? suffixIcon,
  }) {
    const borderRadius = BorderRadius.all(Radius.circular(14));

    return InputDecoration(
      hintText: hintText,
      hintStyle: GoogleFonts.inter(
        color: _hintText,
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
      ),
      filled: true,
      fillColor: _softBlueBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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
                  horizontal: 24,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(0.0, constraints.maxHeight - 48),
                  ),
                  child: IntrinsicHeight(
                    child: FadeTransition(
                      opacity: _fadeAnimation,
                      child: SlideTransition(
                        position: _slideAnimation,
                        child: Form(
                          key: _formKey,
                          autovalidateMode: _hasSubmittedOnce
                              ? AutovalidateMode.onUserInteraction
                              : AutovalidateMode.disabled,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 8),
                              _buildMascotBadge(),
                              const SizedBox(height: 22),
                              _buildHeader(),
                              const SizedBox(height: 28),
                              _buildInlineErrorBanner(),
                              _buildFieldLabel('E-mail'),
                              const SizedBox(height: 8),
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
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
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
                              _buildFieldLabel('Senha'),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _passwordController,
                                focusNode: _passwordFocusNode,
                                enabled: !_isSubmitting,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                style: GoogleFonts.inter(
                                  color: _textDark,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: _buildInputDecoration(
                                  hintText: '••••••••',
                                  suffixIcon: IconButton(
                                    onPressed: () => setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    ),
                                    tooltip: _obscurePassword
                                        ? 'Mostrar senha'
                                        : 'Ocultar senha',
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      color: _textSubtle,
                                      size: 21,
                                    ),
                                  ),
                                ),
                                validator: _validatePassword,
                                onChanged: (_) => _clearInlineError(),
                                onFieldSubmitted: (_) => _handleSubmit(),
                              ),
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _isSubmitting
                                      ? null
                                      : (widget.onForgotPasswordTap ??
                                            _handleForgotPassword),
                                  style: TextButton.styleFrom(
                                    foregroundColor: _primaryBlue,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 6,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    'Esqueci minha senha',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: _primaryBlue,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              _buildPrimaryButton(),
                              const SizedBox(height: 22),
                              _buildDivider(),
                              const SizedBox(height: 22),
                              _buildGoogleButton(),
                              const Spacer(),
                              const SizedBox(height: 28),
                              _buildSignUpFooter(),
                              const SizedBox(height: 8),
                            ],
                          ),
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

  Widget _buildMascotBadge() {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: _softBlueBg,
        borderRadius: BorderRadius.circular(20),
      ),
      alignment: Alignment.center,
      child: const _LoginRobotMascot(width: 64, height: 64),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Que bom ver você!',
          style: GoogleFonts.poppins(
            color: _textDark,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            height: 1.2,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Entre na sua conta para continuar\nsua trilha no PAPA.',
          style: GoogleFonts.inter(
            color: _textSubtle,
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
      style: GoogleFonts.poppins(
        color: _textDark,
        fontSize: 13,
        fontWeight: FontWeight.w600,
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

  Widget _buildPrimaryButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _isSubmitting ? null : _handleSubmit,
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryBlue,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _primaryBlue.withValues(alpha: 0.6),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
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
                'Entrar',
                style: GoogleFonts.poppins(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }

  Widget _buildDivider() {
    return Row(
      children: [
        const Expanded(child: Divider(color: _borderLight, thickness: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'ou',
            style: GoogleFonts.inter(
              color: _hintText,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const Expanded(child: Divider(color: _borderLight, thickness: 1)),
      ],
    );
  }

  Widget _buildGoogleButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton(
        onPressed: _isSubmitting ? null : _handleGoogleSignIn,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: _textDark,
          side: const BorderSide(color: _borderLight, width: 1.4),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const ContainerDot(color: _accentOrange, size: 12),
            const SizedBox(width: 10),
            Text(
              'Entrar com conta google',
              style: GoogleFonts.poppins(
                color: _textDark,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignUpFooter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Ainda não tem conta? ',
          style: GoogleFonts.inter(
            color: _textSubtle,
            fontSize: 13,
            fontWeight: FontWeight.w400,
          ),
        ),
        InkWell(
          onTap: _isSubmitting
              ? null
              : (widget.onSignUpTap ??
                    () {
                      Navigator.of(context).push(
                        PageRouteBuilder<void>(
                          transitionDuration: Duration.zero,
                          reverseTransitionDuration: Duration.zero,
                          pageBuilder: (
                            context,
                            animation,
                            secondaryAnimation,
                          ) => const SignUpScreen(),
                        ),
                      );
                    }),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            child: Text(
              'Cadastre-se',
              style: GoogleFonts.poppins(
                color: _primaryBlue,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Diálogo isolado para "Esqueci minha senha".
/// Ficar num widget próprio evita erros ao descartar o TextEditingController
/// enquanto a animação de fechar o diálogo ainda está rodando.
class _ForgotPasswordDialog extends StatefulWidget {
  final String initialEmail;
  final AuthService authService;
  final FormFieldValidator<String> emailValidator;
  final InputDecoration inputDecoration;

  const _ForgotPasswordDialog({
    required this.initialEmail,
    required this.authService,
    required this.emailValidator,
    required this.inputDecoration,
  });

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  static const Color _primaryBlue = Color(0xFF0047FF);
  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textSubtle = Color(0xFF64748B);
  static const Color _errorRed = Color(0xFFDC2626);

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  bool _isSending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSending) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSending = true;
      _error = null;
    });

    final email = _emailController.text.trim();
    final result = await widget.authService.sendPasswordResetEmail(email);

    if (!mounted) return;

    if (!result.success) {
      setState(() {
        _isSending = false;
        _error = result.errorMessage;
      });
      return;
    }

    Navigator.of(context).pop(email);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Recuperar senha',
        style: GoogleFonts.poppins(
          color: _textDark,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Informe o e-mail da sua conta. Enviaremos um link para você criar uma nova senha.',
              style: GoogleFonts.inter(
                color: _textSubtle,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _emailController,
              enabled: !_isSending,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              style: GoogleFonts.inter(
                color: _textDark,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
              decoration: widget.inputDecoration,
              validator: widget.emailValidator,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onFieldSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: GoogleFonts.inter(
                  color: _errorRed,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSending ? null : () => Navigator.of(context).pop(),
          child: Text(
            'Cancelar',
            style: GoogleFonts.poppins(
              color: _textSubtle,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _primaryBlue,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: _isSending ? null : _submit,
          child: _isSending
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  'Enviar link',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
        ),
      ],
    );
  }
}

/// Animated vector illustration of the PAPA robot mascot used inside the
/// top-left badge on the login screen, matching the rest of the app.
class _LoginRobotMascot extends StatefulWidget {
  final double width;
  final double height;

  const _LoginRobotMascot({required this.width, required this.height});

  @override
  State<_LoginRobotMascot> createState() => _LoginRobotMascotState();
}

class _LoginRobotMascotState extends State<_LoginRobotMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final armWave = math.sin(t * math.pi * 4);

        return SizedBox(
          width: widget.width,
          height: widget.height,
          child: CustomPaint(painter: _LoginRobotPainter(armWave: armWave)),
        );
      },
    );
  }
}

class _LoginRobotPainter extends CustomPainter {
  final double armWave;

  const _LoginRobotPainter({required this.armWave});

  @override
  void paint(Canvas canvas, Size size) {
    const Color robotBlue = Color(0xFF0052FF);
    const Color darkNavy = Color(0xFF131B2E);
    const Color accentOrange = Color(0xFFFF4D00);
    const Color eyeWhite = Color(0xFFEEF3FF);

    final Paint bluePaint = Paint()..color = robotBlue;
    final Paint darkPaint = Paint()..color = darkNavy;
    final Paint orangePaint = Paint()..color = accentOrange;

    final double w = size.width;
    final double h = size.height;
    final double cx = w * 0.484;

    // 1. Antenna stem and orange tip
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.184),
          width: w * 0.020,
          height: h * 0.054,
        ),
        const Radius.circular(1.5),
      ),
      darkPaint,
    );
    canvas.drawCircle(Offset(cx, h * 0.131), w * 0.032, orangePaint);

    // 2. Taller rounded-rectangle blue head and upper dark visor
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.343),
          width: w * 0.348,
          height: h * 0.270,
        ),
        Radius.circular(w * 0.088),
      ),
      bluePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.323),
          width: w * 0.272,
          height: h * 0.142,
        ),
        Radius.circular(w * 0.045),
      ),
      darkPaint,
    );

    // 3. Static happy curved eyes (^ ^) and orange smile
    final double eyeY = h * 0.320;
    final double eyeHalfWidth = w * 0.026;
    final double eyeArcLift = h * 0.036;

    final Paint eyeStrokePaint = Paint()
      ..color = eyeWhite
      ..strokeWidth = w * 0.017
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final double leftEyeX = cx - w * 0.068;
    final Path leftEyePath = Path()
      ..moveTo(leftEyeX - eyeHalfWidth, eyeY)
      ..quadraticBezierTo(
        leftEyeX,
        eyeY - eyeArcLift,
        leftEyeX + eyeHalfWidth,
        eyeY,
      );
    canvas.drawPath(leftEyePath, eyeStrokePaint);

    final double rightEyeX = cx + w * 0.068;
    final Path rightEyePath = Path()
      ..moveTo(rightEyeX - eyeHalfWidth, eyeY)
      ..quadraticBezierTo(
        rightEyeX,
        eyeY - eyeArcLift,
        rightEyeX + eyeHalfWidth,
        eyeY,
      );
    canvas.drawPath(rightEyePath, eyeStrokePaint);

    final Path smilePath = Path()
      ..moveTo(cx - w * 0.040, h * 0.344)
      ..quadraticBezierTo(cx, h * 0.372, cx + w * 0.040, h * 0.344);
    canvas.drawPath(
      smilePath,
      Paint()
        ..color = accentOrange
        ..strokeWidth = w * 0.017
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // 4. Arms drawn behind the torso so shoulders connect cleanly
    final Paint armPaint = Paint()
      ..color = robotBlue
      ..strokeWidth = w * 0.050
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final Path leftArm = Path()
      ..moveTo(cx - w * 0.145, h * 0.578)
      ..cubicTo(
        cx - w * 0.228,
        h * 0.610,
        cx - w * 0.230,
        h * 0.705,
        cx - w * 0.214,
        h * 0.770,
      );
    canvas.drawPath(leftArm, armPaint);

    final Offset handPos = Offset(
      cx + w * 0.248 + w * 0.022 * armWave,
      h * 0.374 + h * 0.012 * armWave,
    );
    final Path rightArm = Path()
      ..moveTo(cx + w * 0.145, h * 0.585)
      ..quadraticBezierTo(
        cx + w * 0.258,
        h * 0.545 + h * 0.010 * armWave,
        handPos.dx,
        handPos.dy,
      );
    canvas.drawPath(rightArm, armPaint);
    canvas.drawCircle(handPos, w * 0.038, bluePaint);

    // 5. Legs drawn behind the torso
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx - w * 0.078, h * 0.855),
          width: w * 0.068,
          height: h * 0.104,
        ),
        Radius.circular(w * 0.034),
      ),
      bluePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + w * 0.078, h * 0.855),
          width: w * 0.068,
          height: h * 0.104,
        ),
        Radius.circular(w * 0.034),
      ),
      bluePaint,
    );

    // 6. Slightly shorter squarish rounded dark torso with orange core
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.678),
          width: w * 0.348,
          height: h * 0.295,
        ),
        Radius.circular(w * 0.095),
      ),
      darkPaint,
    );
    canvas.drawCircle(Offset(cx, h * 0.678), w * 0.069, orangePaint);
  }

  @override
  bool shouldRepaint(covariant _LoginRobotPainter oldDelegate) {
    return oldDelegate.armWave != armWave;
  }
}
