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

/// Tela de gerenciamento da conta e configurações do aplicativo, acessível
/// ao tocar no card do aluno na aba Perfil.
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

  Future<void> _alternarLembretes(bool valor) async {
    if (_isUpdatingReminders) return;
    _feedback.selection();
    setState(() => _isUpdatingReminders = true);

    final resultado = await _feedback.setRemindersEnabled(valor);
    if (!mounted) return;
    setState(() => _isUpdatingReminders = false);

    switch (resultado) {
      case NotificationToggleResult.enabled:
        _mostrarAviso(
          'Lembrete diário ativado para as ${_feedback.formattedReminderTime}!',
        );
      case NotificationToggleResult.disabled:
        _mostrarAviso('Lembretes de estudo desativados.');
      case NotificationToggleResult.permissionDenied:
        _mostrarAviso(
          'Permissão de notificações negada. Ative nas configurações do celular.',
          erro: true,
        );
      case NotificationToggleResult.unsupportedPlatform:
        _mostrarAviso(
          'Preferência salva! Alertas locais funcionam no app Android.',
        );
    }
  }

  Future<void> _escolherHorarioLembrete() async {
    _feedback.selection();
    final escolhido = await showTimePicker(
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

    if (escolhido == null || !mounted) return;
    await _feedback.setReminderTime(escolhido.hour, escolhido.minute);
    _feedback.success();
    _mostrarAviso(
      'Horário do lembrete atualizado para ${_feedback.formattedReminderTime}!',
    );
  }

  Future<void> _testarNotificacao() async {
    _feedback.light();
    final enviou = await _feedback.sendTestNotification();
    if (!mounted) return;
    if (enviou) {
      _mostrarAviso('Notificação de teste enviada! Confira a barra do celular.');
    } else {
      _mostrarAviso(
        'Não foi possível exibir a notificação. Verifique a permissão no Android.',
        erro: true,
      );
    }
  }

  Future<void> _alternarFeedbackTatil(bool valor) async {
    await _feedback.setHapticEnabled(valor);
  }

  void _mostrarAviso(String mensagem, {bool erro = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: erro ? ProgressStyle.red : ProgressStyle.dark,
        content: Text(
          mensagem,
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Future<void> _abrirModalEditarUsername(ProfileData perfil) async {
    final formKey = GlobalKey<FormState>();
    final usernameController = TextEditingController(text: perfil.username);
    bool usarComoNomeExibicao = true;
    bool salvando = false;
    String? erroInline;

    final salvou = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> salvar() async {
              if (salvando) return;
              if (!(formKey.currentState?.validate() ?? false)) return;

              final novoUsername = usernameController.text.trim().toLowerCase();
              setModalState(() {
                salvando = true;
                erroInline = null;
              });

              final resultado = await _authService.updateProfile(
                username: novoUsername,
                name: usarComoNomeExibicao ? novoUsername : null,
              );

              if (!context.mounted) return;

              if (!resultado.success) {
                setModalState(() {
                  salvando = false;
                  erroInline =
                      resultado.errorMessage ??
                      'Não foi possível atualizar o nome de usuário.';
                });
                return;
              }

              Navigator.of(context).pop(true);
            }

            return Padding(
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
                    if (erroInline != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          erroInline!,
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
                      enabled: !salvando,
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
                      onFieldSubmitted: (_) => salvar(),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: salvando
                          ? null
                          : () => setModalState(
                              () =>
                                  usarComoNomeExibicao = !usarComoNomeExibicao,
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
                                value: usarComoNomeExibicao,
                                activeColor: ProgressStyle.blue,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                onChanged: salvando
                                    ? null
                                    : (v) => setModalState(
                                        () => usarComoNomeExibicao = v ?? true,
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
                      height: 50,
                      child: ElevatedButton(
                        onPressed: salvando ? null : salvar,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: ProgressStyle.blue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: salvando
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
                                style: ProgressStyle.strong(14, Colors.white),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    usernameController.dispose();

    if (salvou == true) {
      progressSignal.value++;
      await _controller.refresh();
      _mostrarAviso('Nome de usuário atualizado com sucesso!');
    }
  }

  Future<void> _abrirModalEditarNome(ProfileData perfil) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: perfil.displayName);
    bool salvando = false;
    String? erroInline;

    final salvou = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> salvar() async {
              if (salvando) return;
              if (!(formKey.currentState?.validate() ?? false)) return;

              final novoNome = nameController.text.trim();
              setModalState(() {
                salvando = true;
                erroInline = null;
              });

              final resultado = await _authService.updateProfile(
                name: novoNome,
              );

              if (!context.mounted) return;

              if (!resultado.success) {
                setModalState(() {
                  salvando = false;
                  erroInline =
                      resultado.errorMessage ??
                      'Não foi possível atualizar o nome.';
                });
                return;
              }

              Navigator.of(context).pop(true);
            }

            return Padding(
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
                    if (erroInline != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          erroInline!,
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
                      enabled: !salvando,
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
                      onFieldSubmitted: (_) => salvar(),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: salvando ? null : salvar,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: ProgressStyle.blue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: salvando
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
                                style: ProgressStyle.strong(14, Colors.white),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    nameController.dispose();

    if (salvou == true) {
      progressSignal.value++;
      await _controller.refresh();
      _mostrarAviso('Nome de exibição atualizado!');
    }
  }

  Future<void> _solicitarRedefinicaoSenha(String email) async {
    if (_isSendingReset) return;
    if (email.trim().isEmpty) {
      _mostrarAviso('Nenhum e-mail vinculado a esta conta.', erro: true);
      return;
    }

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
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

    if (confirmar != true) return;

    setState(() => _isSendingReset = true);
    final result = await _authService.sendPasswordResetEmail(email);
    if (!mounted) return;
    setState(() => _isSendingReset = false);

    if (result.success) {
      _mostrarAviso('Link de redefinição enviado para $email.');
    } else {
      _mostrarAviso(
        result.errorMessage ?? 'Não foi possível enviar o link agora.',
        erro: true,
      );
    }
  }

  Future<void> _abrirModalMetaDiaria() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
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
                builder: (context, _) => DailyGoalCard(controller: _controller),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ProgressStyle.blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Concluir',
                    style: ProgressStyle.strong(14, Colors.white),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _reverOnboarding() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => OnboardingScreen(
          onCompleted: () => Navigator.of(routeContext).pop(),
        ),
      ),
    );
  }

  void _mostrarSobreApp() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: ProgressStyle.softBlue,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.smart_toy_rounded,
                color: ProgressStyle.blue,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Text('Sobre o PAPA', style: ProgressStyle.title(17)),
          ],
        ),
        content: Text(
          'O PAPA ajuda estudantes a desenvolverem raciocínio lógico e '
          'algorítmico passo a passo com desafios inspirados na trilha USACO Bronze.\n\n'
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

  Future<void> _confirmarLogout() async {
    if (_isSigningOut) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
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

    if (confirmar != true) return;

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
      hintStyle: GoogleFonts.inter(
        color: ProgressStyle.muted,
        fontSize: 14,
      ),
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
        child: Column(
          children: [
            // Cabeçalho no mesmo padrão visual da tela Meu Progresso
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
                  Text('Minha Conta', style: ProgressStyle.title(20)),
                ],
              ),
            ),

            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([_controller, _feedback]),
                builder: (context, _) {
                  final perfil = _controller.profile;
                  if (perfil == null) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: ProgressStyle.blue,
                      ),
                    );
                  }

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: [
                      _resumoConta(perfil),
                      const SizedBox(height: 24),

                      Text('Dados da conta', style: ProgressStyle.title(15)),
                      const SizedBox(height: 10),
                      _grupoConfiguracoes([
                        _itemAcao(
                          icon: Icons.alternate_email_rounded,
                          titulo: 'Nome de usuário',
                          subtitulo: perfil.username.isNotEmpty
                              ? '@${perfil.username}'
                              : 'Definir nome de usuário',
                          onTap: () => _abrirModalEditarUsername(perfil),
                        ),
                        _itemAcao(
                          icon: Icons.badge_outlined,
                          titulo: 'Nome de exibição',
                          subtitulo: perfil.displayName,
                          onTap: () => _abrirModalEditarNome(perfil),
                        ),
                        _itemAcao(
                          icon: Icons.mail_outline_rounded,
                          titulo: 'E-mail',
                          subtitulo: perfil.email.isNotEmpty
                              ? perfil.email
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
                        _itemAcao(
                          icon: Icons.lock_outline_rounded,
                          titulo: 'Redefinir senha',
                          subtitulo: _isSendingReset
                              ? 'Enviando link...'
                              : 'Enviar link de recuperação por e-mail',
                          onTap: () => _solicitarRedefinicaoSenha(perfil.email),
                        ),
                      ]),
                      const SizedBox(height: 24),

                      Text('Preferências', style: ProgressStyle.title(15)),
                      const SizedBox(height: 10),
                      _grupoConfiguracoes([
                        _itemAcao(
                          icon: Icons.flag_outlined,
                          titulo: 'Meta diária de estudo',
                          subtitulo:
                              '${_controller.dailyGoalMinutes} min por dia',
                          onTap: _abrirModalMetaDiaria,
                        ),
                        _itemSwitch(
                          icon: Icons.notifications_none_rounded,
                          titulo: 'Lembretes de estudo',
                          subtitulo: _feedback.isRemindersEnabled
                              ? 'Ativo diariamente às ${_feedback.formattedReminderTime}'
                              : 'Avisos para manter sua ofensiva ativa',
                          value: _feedback.isRemindersEnabled,
                          onChanged: _alternarLembretes,
                        ),
                        if (_feedback.isRemindersEnabled) ...[
                          _itemAcao(
                            icon: Icons.schedule_rounded,
                            titulo: 'Horário do lembrete',
                            subtitulo:
                                'Todos os dias às ${_feedback.formattedReminderTime}',
                            onTap: _escolherHorarioLembrete,
                          ),
                          _itemAcao(
                            icon: Icons.notifications_active_outlined,
                            titulo: 'Testar notificação agora',
                            subtitulo:
                                'Enviar um alerta de teste para este aparelho',
                            onTap: _testarNotificacao,
                          ),
                        ],
                        _itemSwitch(
                          icon: Icons.vibration_rounded,
                          titulo: 'Feedback tátil',
                          subtitulo: _feedback.isHapticEnabled
                              ? 'Vibração ativa em quizzes, abas e sliders'
                              : 'Vibração do aplicativo desativada',
                          value: _feedback.isHapticEnabled,
                          onChanged: _alternarFeedbackTatil,
                        ),
                      ]),
                      const SizedBox(height: 24),

                      Text('Sobre o PAPA', style: ProgressStyle.title(15)),
                      const SizedBox(height: 10),
                      _grupoConfiguracoes([
                        _itemAcao(
                          icon: Icons.smart_toy_outlined,
                          titulo: 'Rever introdução',
                          subtitulo: 'Ver novamente a apresentação do app',
                          onTap: _reverOnboarding,
                        ),
                        _itemAcao(
                          icon: Icons.info_outline_rounded,
                          titulo: 'Sobre o aplicativo',
                          subtitulo: 'Versão 1.0.0 • Trilha Lógica Bronze',
                          onTap: _mostrarSobreApp,
                        ),
                      ]),
                      const SizedBox(height: 28),

                      OutlinedButton.icon(
                        onPressed: _isSigningOut ? null : _confirmarLogout,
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
    );
  }

  Widget _resumoConta(ProfileData perfil) {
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
              perfil.initials,
              textScaler: TextScaler.noScaling,
              style: ProgressStyle.title(20, Colors.white),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(perfil.displayName, style: ProgressStyle.title(17)),
                if (perfil.username.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    '@${perfil.username}',
                    style: ProgressStyle.strong(12.5, ProgressStyle.blue),
                  ),
                ],
                if (perfil.email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    perfil.email,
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
                    if (perfil.memberSince != null)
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
                          'Desde ${formatarData(perfil.memberSince!)}',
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

  Widget _grupoConfiguracoes(List<Widget> itens) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ProgressStyle.border, width: 1.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (int i = 0; i < itens.length; i++) ...[
            itens[i],
            if (i < itens.length - 1)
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

  Widget _itemAcao({
    required IconData icon,
    required String titulo,
    required String subtitulo,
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
                    Text(titulo, style: ProgressStyle.strong(14)),
                    const SizedBox(height: 2),
                    Text(
                      subtitulo,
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

  Widget _itemSwitch({
    required IconData icon,
    required String titulo,
    required String subtitulo,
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
                Text(titulo, style: ProgressStyle.strong(14)),
                const SizedBox(height: 2),
                Text(subtitulo, style: ProgressStyle.text(12.5)),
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
