import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../components/daily_goal_card.dart';
import '../components/progress_style.dart';
import '../controllers/progress_controller.dart';
import '../models/profile_data.dart';
import '../services/auth_service.dart';
import '../services/device_feedback_service.dart';
import '../services/progress_signal.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';

/// Account management and app settings screen, opened by tapping the student
/// profile card on the Profile tab.
class AccountSettingsScreen extends StatefulWidget {
  final ProgressController controller;
  final AuthService? authService;

  const AccountSettingsScreen({
    super.key,
    required this.controller,
    this.authService,
  });

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  static const int _minUsernameLength = 3;
  static final RegExp _usernameRegex = RegExp(r'^[a-zA-Z0-9_]+$');

  AuthService get _authService => widget.authService ?? AuthService();
  DeviceFeedbackService get _feedback => DeviceFeedbackService.instance;

  bool _isUpdatingReminders = false;
  bool _isSendingReset = false;
  bool _isSigningOut = false;

  ProgressController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _feedback.init();
  }

  Future<void> _toggleReminders(bool enabled) async {
    if (_isUpdatingReminders) return;
    _feedback.selection();
    setState(() => _isUpdatingReminders = true);

    final result = await _feedback.setRemindersEnabled(enabled);
    if (!mounted) return;
    setState(() => _isUpdatingReminders = false);

    switch (result) {
      case NotificationToggleResult.enabled:
        _showToast(
          'Lembrete diário ativado para as ${_feedback.formattedReminderTime}!',
        );
      case NotificationToggleResult.disabled:
        _showToast('Lembretes de estudo desativados.');
      case NotificationToggleResult.permissionDenied:
        _showToast(
          'Permissão de notificações negada. Ative nas configurações do celular.',
          isError: true,
        );
      case NotificationToggleResult.unsupportedPlatform:
        _showToast(
          'Preferência salva! Alertas locais funcionam no app Android.',
        );
    }
  }

  Future<void> _pickReminderTime() async {
    _feedback.selection();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _feedback.reminderHour,
        minute: _feedback.reminderMinute,
      ),
      helpText: 'Horário do lembrete diário',
      cancelText: 'Cancelar',
      confirmText: 'Salvar',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: ProgressStyle.blue,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: ProgressStyle.dark,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null || !mounted) return;
    await _feedback.setReminderTime(picked.hour, picked.minute);
    _feedback.success();
    _showToast(
      'Horário do lembrete atualizado para ${_feedback.formattedReminderTime}!',
    );
  }

  Future<void> _sendTestNotification() async {
    _feedback.light();
    final sent = await _feedback.sendTestNotification();
    if (!mounted) return;
    if (sent) {
      _showToast('Notificação de teste enviada! Confira a barra do celular.');
    } else {
      _showToast(
        'Não foi possível exibir a notificação. Verifique a permissão no Android.',
        isError: true,
      );
    }
  }

  Future<void> _toggleHaptics(bool enabled) async {
    await _feedback.setHapticEnabled(enabled);
  }

  void _showToast(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? ProgressStyle.red : ProgressStyle.dark,
        content: Text(
          message,
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Future<void> _openEditUsernameSheet(ProfileData profile) async {
    final formKey = GlobalKey<FormState>();
    final usernameController = TextEditingController(text: profile.username);
    bool useAsDisplayName = true;
    bool isSaving = false;
    String? inlineError;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> submit() async {
              if (isSaving) return;
              if (!(formKey.currentState?.validate() ?? false)) return;

              final nextUsername = usernameController.text.trim().toLowerCase();
              setModalState(() {
                isSaving = true;
                inlineError = null;
              });

              final result = await _authService.updateProfile(
                username: nextUsername,
                name: useAsDisplayName ? nextUsername : null,
              );

              if (!context.mounted) return;

              if (!result.success) {
                setModalState(() {
                  isSaving = false;
                  inlineError =
                      result.errorMessage ??
                      'Não foi possível atualizar o nome de usuário.';
                });
                return;
              }

              Navigator.of(context).pop(true);
            }

            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  24 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Alterar nome de usuário',
                      style: ProgressStyle.title(18),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Use apenas letras, números e underline (_), sem espaços.',
                      style: ProgressStyle.text(13),
                    ),
                    const SizedBox(height: 16),
                    if (inlineError != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          inlineError!,
                          style: GoogleFonts.inter(
                            color: ProgressStyle.red,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: usernameController,
                      enabled: !isSaving,
                      autofocus: true,
                      autocorrect: false,
                      textInputAction: TextInputAction.done,
                      style: GoogleFonts.inter(
                        color: ProgressStyle.dark,
                        fontSize: 14.5,
                      ),
                      decoration: _inputDecoration(
                        hintText: 'seu_usuario',
                        prefixText: '@',
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.isEmpty) {
                          return 'Digite um nome de usuário.';
                        }
                        if (trimmed.length < _minUsernameLength) {
                          return 'O usuário deve ter pelo menos $_minUsernameLength caracteres.';
                        }
                        if (!_usernameRegex.hasMatch(trimmed)) {
                          return 'Use apenas letras, números e underline (_).';
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) => submit(),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: isSaving
                          ? null
                          : () => setModalState(
                              () => useAsDisplayName = !useAsDisplayName,
                            ),
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 22,
                              height: 22,
                              child: Checkbox(
                                value: useAsDisplayName,
                                activeColor: ProgressStyle.blue,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                onChanged: isSaving
                                    ? null
                                    : (v) => setModalState(
                                        () => useAsDisplayName = v ?? true,
                                      ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Usar também como nome de exibição',
                                style: ProgressStyle.strong(
                                  13,
                                  ProgressStyle.body,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isSaving ? null : submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: ProgressStyle.blue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(50),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                'Salvar nome de usuário',
                                textAlign: TextAlign.center,
                                style: ProgressStyle.strong(14, Colors.white),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              ),
            );
          },
        );
      },
    );

    usernameController.dispose();

    if (saved == true) {
      progressSignal.value++;
      await _controller.refresh();
      _showToast('Nome de usuário atualizado com sucesso!');
    }
  }

  Future<void> _openEditDisplayNameSheet(ProfileData profile) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: profile.displayName);
    bool isSaving = false;
    String? inlineError;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> submit() async {
              if (isSaving) return;
              if (!(formKey.currentState?.validate() ?? false)) return;

              final nextName = nameController.text.trim();
              setModalState(() {
                isSaving = true;
                inlineError = null;
              });

              final result = await _authService.updateProfile(name: nextName);

              if (!context.mounted) return;

              if (!result.success) {
                setModalState(() {
                  isSaving = false;
                  inlineError =
                      result.errorMessage ??
                      'Não foi possível atualizar o nome.';
                });
                return;
              }

              Navigator.of(context).pop(true);
            }

            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  24 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Alterar nome de exibição',
                      style: ProgressStyle.title(18),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Esse nome aparece no seu cartão de perfil.',
                      style: ProgressStyle.text(13),
                    ),
                    const SizedBox(height: 16),
                    if (inlineError != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          inlineError!,
                          style: GoogleFonts.inter(
                            color: ProgressStyle.red,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: nameController,
                      enabled: !isSaving,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      style: GoogleFonts.inter(
                        color: ProgressStyle.dark,
                        fontSize: 14.5,
                      ),
                      decoration: _inputDecoration(hintText: 'Como quer aparecer'),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.isEmpty) {
                          return 'Informe um nome para exibição.';
                        }
                        if (trimmed.length < 2) {
                          return 'Digite pelo menos 2 caracteres.';
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) => submit(),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isSaving ? null : submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: ProgressStyle.blue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(50),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                'Salvar nome',
                                textAlign: TextAlign.center,
                                style: ProgressStyle.strong(14, Colors.white),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              ),
            );
          },
        );
      },
    );

    nameController.dispose();

    if (saved == true) {
      progressSignal.value++;
      await _controller.refresh();
      _showToast('Nome de exibição atualizado!');
    }
  }

  Future<void> _requestPasswordReset(String email) async {
    if (_isSendingReset) return;
    if (email.trim().isEmpty) {
      _showToast('Nenhum e-mail vinculado a esta conta.', isError: true);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Redefinir senha?', style: ProgressStyle.title(17)),
        content: Text(
          'Enviaremos um link de redefinição de senha para $email.',
          style: ProgressStyle.text(13.5, ProgressStyle.body),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ProgressStyle.blue,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Enviar link'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isSendingReset = true);
    final result = await _authService.sendPasswordResetEmail(email);
    if (!mounted) return;
    setState(() => _isSendingReset = false);

    if (result.success) {
      _showToast('Link de redefinição enviado para $email.');
    } else {
      _showToast(
        result.errorMessage ?? 'Não foi possível enviar o link agora.',
        isError: true,
      );
    }
  }

  Future<void> _openDailyGoalSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) =>
                      DailyGoalCard(controller: _controller),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ProgressStyle.blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Concluir',
                    style: ProgressStyle.strong(14, Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _replayOnboarding() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => OnboardingScreen(
          onCompleted: () => Navigator.of(routeContext).pop(),
        ),
      ),
    );
  }

  void _showAboutDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/images/app_icon.png',
                width: 36,
                height: 36,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text('Sobre o PAPA', style: ProgressStyle.title(17))),
          ],
        ),
        content: Text(
          'O PAPA ajuda estudantes a desenvolverem raciocínio lógico e '
          'algorítmico passo a passo com desafios progressivos.\n\n'
          'Versão 1.0.0',
          style: ProgressStyle.text(13.5, ProgressStyle.body),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ProgressStyle.blue,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    if (_isSigningOut) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Sair da conta?', style: ProgressStyle.title(17)),
        content: Text(
          'Seu progresso continua salvo na sua conta. Você precisará entrar novamente com seu e-mail e senha.',
          style: ProgressStyle.text(13.5, ProgressStyle.body),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ProgressStyle.red,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isSigningOut = true);
    await _controller.signOut();
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    String? prefixText,
  }) {
    const borderRadius = BorderRadius.all(Radius.circular(14));
    return InputDecoration(
      hintText: hintText,
      prefixText: prefixText,
      prefixStyle: GoogleFonts.inter(
        color: ProgressStyle.blue,
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: GoogleFonts.inter(color: ProgressStyle.muted, fontSize: 14),
      filled: true,
      fillColor: ProgressStyle.softBlue,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide.none,
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide.none,
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: ProgressStyle.blue, width: 1.5),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: ProgressStyle.red, width: 1.2),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: ProgressStyle.red, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                // Header matching the ProgressScreen visual style
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => Navigator.maybePop(context),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: ProgressStyle.softBlue,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.chevron_left_rounded,
                            color: ProgressStyle.dark,
                            size: 24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Minha Conta',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ProgressStyle.title(20),
                        ),
                      ),
                    ],
                  ),
                ),

            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([_controller, _feedback]),
                builder: (context, _) {
                  final profile = _controller.profile;
                  if (profile == null) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: ProgressStyle.blue,
                      ),
                    );
                  }

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: [
                      _buildAccountSummary(profile),
                      const SizedBox(height: 24),

                      Text('Dados da conta', style: ProgressStyle.title(15)),
                      const SizedBox(height: 10),
                      _buildSettingsGroup([
                        _buildActionRow(
                          icon: Icons.alternate_email_rounded,
                          title: 'Nome de usuário',
                          subtitle: profile.username.isNotEmpty
                              ? '@${profile.username}'
                              : 'Definir nome de usuário',
                          onTap: () => _openEditUsernameSheet(profile),
                        ),
                        _buildActionRow(
                          icon: Icons.badge_outlined,
                          title: 'Nome de exibição',
                          subtitle: profile.displayName,
                          onTap: () => _openEditDisplayNameSheet(profile),
                        ),
                        _buildActionRow(
                          icon: Icons.mail_outline_rounded,
                          title: 'E-mail',
                          subtitle: profile.email.isNotEmpty
                              ? profile.email
                              : 'Não informado',
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: ProgressStyle.softGreen,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Ativo',
                              style: ProgressStyle.strong(
                                11,
                                ProgressStyle.green,
                              ),
                            ),
                          ),
                        ),
                        _buildActionRow(
                          icon: Icons.lock_outline_rounded,
                          title: 'Redefinir senha',
                          subtitle: _isSendingReset
                              ? 'Enviando link...'
                              : 'Enviar link de recuperação por e-mail',
                          onTap: () => _requestPasswordReset(profile.email),
                        ),
                      ]),
                      const SizedBox(height: 24),

                      Text('Preferências', style: ProgressStyle.title(15)),
                      const SizedBox(height: 10),
                      _buildSettingsGroup([
                        _buildActionRow(
                          icon: Icons.flag_outlined,
                          title: 'Meta diária de estudo',
                          subtitle:
                              '${_controller.dailyGoalMinutes} min por dia',
                          onTap: _openDailyGoalSheet,
                        ),
                        _buildSwitchRow(
                          icon: Icons.notifications_none_rounded,
                          title: 'Lembretes de estudo',
                          subtitle: _feedback.isRemindersEnabled
                              ? 'Ativo diariamente às ${_feedback.formattedReminderTime}'
                              : 'Avisos para manter sua ofensiva ativa',
                          value: _feedback.isRemindersEnabled,
                          onChanged: _toggleReminders,
                        ),
                        if (_feedback.isRemindersEnabled) ...[
                          _buildActionRow(
                            icon: Icons.schedule_rounded,
                            title: 'Horário do lembrete',
                            subtitle:
                                'Todos os dias às ${_feedback.formattedReminderTime}',
                            onTap: _pickReminderTime,
                          ),
                          _buildActionRow(
                            icon: Icons.notifications_active_outlined,
                            title: 'Testar notificação agora',
                            subtitle:
                                'Enviar um alerta de teste para este aparelho',
                            onTap: _sendTestNotification,
                          ),
                        ],
                        _buildSwitchRow(
                          icon: Icons.vibration_rounded,
                          title: 'Feedback tátil',
                          subtitle: _feedback.isHapticEnabled
                              ? 'Vibração ativa em quizzes, abas e sliders'
                              : 'Vibração do aplicativo desativada',
                          value: _feedback.isHapticEnabled,
                          onChanged: _toggleHaptics,
                        ),
                      ]),
                      const SizedBox(height: 24),

                      Text('Sobre o PAPA', style: ProgressStyle.title(15)),
                      const SizedBox(height: 10),
                      _buildSettingsGroup([
                        _buildActionRow(
                          icon: Icons.smart_toy_outlined,
                          title: 'Rever introdução',
                          subtitle: 'Ver novamente a apresentação do app',
                          onTap: _replayOnboarding,
                        ),
                        _buildActionRow(
                          icon: Icons.info_outline_rounded,
                          title: 'Sobre o aplicativo',
                          subtitle: 'Versão 1.0.0 • Trilha Lógica Bronze',
                          onTap: _showAboutDialog,
                        ),
                      ]),
                      const SizedBox(height: 28),

                      OutlinedButton.icon(
                        onPressed: _isSigningOut ? null : _confirmSignOut,
                        icon: _isSigningOut
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: ProgressStyle.red,
                                ),
                              )
                            : const Icon(Icons.logout_rounded, size: 20),
                        label: Text(
                          _isSigningOut ? 'Saindo...' : 'Sair da conta',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ProgressStyle.red,
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          side: const BorderSide(
                            color: Color(0xFFFECACA),
                            width: 1.6,
                          ),
                          backgroundColor: const Color(0xFFFEF2F2),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccountSummary(ProfileData profile) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ProgressStyle.softBlue,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: ProgressStyle.blue,
            child: Text(
              profile.initials,
              textScaler: TextScaler.noScaling,
              style: ProgressStyle.title(20, Colors.white),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(profile.displayName, style: ProgressStyle.title(17)),
                if (profile.username.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    '@${profile.username}',
                    style: ProgressStyle.strong(12.5, ProgressStyle.blue),
                  ),
                ],
                if (profile.email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    profile.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ProgressStyle.text(12.5),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: ProgressStyle.blue,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'PAPA Bronze',
                        style: ProgressStyle.strong(11, Colors.white),
                      ),
                    ),
                    if (profile.memberSince != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Desde ${formatDate(profile.memberSince!)}',
                          style: ProgressStyle.strong(11, ProgressStyle.body),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsGroup(List<Widget> items) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ProgressStyle.border, width: 1.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            items[i],
            if (i < items.length - 1)
              const Divider(
                height: 1,
                thickness: 1.2,
                indent: 68,
                color: ProgressStyle.border,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionRow({
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: ProgressStyle.softBlue,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: ProgressStyle.blue, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: ProgressStyle.strong(14)),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ProgressStyle.text(12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ??
                  (onTap != null
                      ? const Icon(
                          Icons.chevron_right_rounded,
                          color: ProgressStyle.muted,
                          size: 22,
                        )
                      : const SizedBox.shrink()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSwitchRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: ProgressStyle.softBlue,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: ProgressStyle.blue, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ProgressStyle.strong(14)),
                const SizedBox(height: 2),
                Text(subtitle, style: ProgressStyle.text(12.5)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            trackColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? ProgressStyle.blue
                  : ProgressStyle.softBlue,
            ),
            thumbColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? Colors.white
                  : ProgressStyle.muted,
            ),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
