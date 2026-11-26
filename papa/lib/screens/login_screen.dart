import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../components/container_dot.dart';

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

    if (widget.onLoginSubmit == null) {
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final error = await widget.onLoginSubmit!(
        _emailController.text.trim(),
        _passwordController.text,
      );
      if (!mounted) return;
      if (error != null && error.isNotEmpty) {
        setState(() => _errorMessage = error);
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

  Future<void> _handleGoogleSignIn() async {
    if (_isSubmitting || widget.onGoogleSignInTap == null) return;
    FocusScope.of(context).unfocus();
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
                                      : widget.onForgotPasswordTap,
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
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: _softBlueBg,
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: Alignment.center,
      child: const _LoginRobotMascot(width: 44, height: 48),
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
          onTap: _isSubmitting ? null : widget.onSignUpTap,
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

  double _computeEyeOpenFactor(double t) {
    if (t >= 0.06 && t <= 0.12) {
      final local = (t - 0.06) / 0.06;
      final closeAmount = 1.0 - (2.0 * local - 1.0).abs();
      return 1.0 - 0.88 * closeAmount;
    }
    if (t >= 0.16 && t <= 0.22) {
      final local = (t - 0.16) / 0.06;
      final closeAmount = 1.0 - (2.0 * local - 1.0).abs();
      return 1.0 - 0.88 * closeAmount;
    }
    return 1.0;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final floatOffsetY = math.sin(t * math.pi * 2) * 1.2;
        final armWave = math.sin(t * math.pi * 4);

        return Transform.translate(
          offset: Offset(0, floatOffsetY),
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: CustomPaint(
              painter: _LoginRobotPainter(
                eyeOpenFactor: _computeEyeOpenFactor(t),
                armWave: armWave,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LoginRobotPainter extends CustomPainter {
  final double eyeOpenFactor;
  final double armWave;

  const _LoginRobotPainter({
    required this.eyeOpenFactor,
    required this.armWave,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const Color robotBlue = Color(0xFF0052FF);
    const Color darkNavy = Color(0xFF131B2E);
    const Color accentOrange = Color(0xFFFF4D00);
    const Color eyeWhite = Color(0xFFEEF3FF);

    final Paint bluePaint = Paint()..color = robotBlue;
    final Paint darkPaint = Paint()..color = darkNavy;
    final Paint orangePaint = Paint()..color = accentOrange;
    final Paint whitePaint = Paint()..color = eyeWhite;

    final double w = size.width;
    final double h = size.height;
    final double cx = w * 0.46;

    // 1. Antenna stem and orange tip
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.15),
          width: w * 0.045,
          height: h * 0.10,
        ),
        const Radius.circular(2),
      ),
      darkPaint,
    );
    canvas.drawCircle(Offset(cx, h * 0.09), w * 0.055, orangePaint);

    // 2. Side ears
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx - w * 0.27, h * 0.32),
          width: w * 0.06,
          height: h * 0.13,
        ),
        Radius.circular(w * 0.03),
      ),
      darkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + w * 0.27, h * 0.32),
          width: w * 0.06,
          height: h * 0.13,
        ),
        Radius.circular(w * 0.03),
      ),
      darkPaint,
    );

    // 3. Rounded blue head and dark visor
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.32),
          width: w * 0.50,
          height: h * 0.27,
        ),
        Radius.circular(w * 0.12),
      ),
      bluePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.31),
          width: w * 0.38,
          height: h * 0.16,
        ),
        Radius.circular(w * 0.075),
      ),
      darkPaint,
    );

    // 4. Blinking eyes and orange smile
    final double eyeDiameter = w * 0.072;
    final double eyeHeight = (eyeDiameter * eyeOpenFactor).clamp(
      h * 0.015,
      eyeDiameter,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx - w * 0.095, h * 0.295),
          width: eyeDiameter,
          height: eyeHeight,
        ),
        Radius.circular(eyeDiameter * 0.5),
      ),
      whitePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + w * 0.095, h * 0.295),
          width: eyeDiameter,
          height: eyeHeight,
        ),
        Radius.circular(eyeDiameter * 0.5),
      ),
      whitePaint,
    );

    final Path smilePath = Path()
      ..moveTo(cx - w * 0.06, h * 0.335)
      ..quadraticBezierTo(cx, h * 0.37, cx + w * 0.06, h * 0.335);
    canvas.drawPath(
      smilePath,
      Paint()
        ..color = accentOrange
        ..strokeWidth = w * 0.03
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // 5. Left arm resting and right arm waving
    final Paint armPaint = Paint()
      ..color = robotBlue
      ..strokeWidth = w * 0.085
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final Path leftArm = Path()
      ..moveTo(cx - w * 0.18, h * 0.57)
      ..cubicTo(
        cx - w * 0.33,
        h * 0.59,
        cx - w * 0.31,
        h * 0.70,
        cx - w * 0.28,
        h * 0.77,
      );
    canvas.drawPath(leftArm, armPaint);

    final Offset handPos = Offset(
      cx + w * 0.37 + w * 0.035 * armWave,
      h * 0.38 + h * 0.025 * armWave,
    );
    final Path rightArm = Path()
      ..moveTo(cx + w * 0.18, h * 0.57)
      ..quadraticBezierTo(
        cx + w * 0.36,
        h * 0.56 + h * 0.015 * armWave,
        handPos.dx,
        handPos.dy,
      );
    canvas.drawPath(rightArm, armPaint);
    canvas.drawCircle(handPos, w * 0.055, bluePaint);

    // 6. Legs
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx - w * 0.11, h * 0.87),
          width: w * 0.105,
          height: h * 0.13,
        ),
        Radius.circular(w * 0.05),
      ),
      bluePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + w * 0.11, h * 0.87),
          width: w * 0.105,
          height: h * 0.13,
        ),
        Radius.circular(w * 0.05),
      ),
      bluePaint,
    );

    // 7. Dark torso with orange core circle
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.68),
          width: w * 0.49,
          height: h * 0.34,
        ),
        Radius.circular(w * 0.13),
      ),
      darkPaint,
    );
    canvas.drawCircle(Offset(cx, h * 0.68), w * 0.10, orangePaint);
  }

  @override
  bool shouldRepaint(covariant _LoginRobotPainter oldDelegate) {
    return oldDelegate.eyeOpenFactor != eyeOpenFactor ||
        oldDelegate.armWave != armWave;
  }
}
