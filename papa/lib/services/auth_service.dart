import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Standardized outcome for sign-in, sign-up, and profile update operations.
class AuthResult {
  final bool success;
  final String? errorMessage;
  final bool requiresEmailConfirmation;

  const AuthResult({
    required this.success,
    this.errorMessage,
    this.requiresEmailConfirmation = false,
  });

  const AuthResult.ok({this.requiresEmailConfirmation = false})
    : success = true,
      errorMessage = null;

  const AuthResult.error(this.errorMessage)
    : success = false,
      requiresEmailConfirmation = false;
}

/// Basic student profile data stored in `public.users`.
class UserProfile {
  final String id;
  final String name;
  final String username;
  final String email;

  const UserProfile({
    required this.id,
    required this.name,
    required this.username,
    required this.email,
  });

  /// Returns only the first name for a more natural Home greeting.
  String get firstName {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Estudante';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  /// Prioritizes the chosen username (falling back to the first name).
  String get displayUsername {
    final trimmedUsername = username.trim();
    if (trimmedUsername.isNotEmpty) return trimmedUsername;
    return firstName;
  }
}

/// Central authentication service backed by Supabase Auth.
class AuthService {
  static const String resetPasswordRedirectUrl =
      'io.supabase.papa://reset-password';

  AuthService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Session? get currentSession => _client.auth.currentSession;
  User? get currentUser => _client.auth.currentUser;
  bool get isLoggedIn {
    final session = currentSession;
    final user = currentUser;
    return session != null && user != null && !user.isAnonymous;
  }

  /// Checks via RPC whether the given username is available.
  Future<bool> isUsernameAvailable(String username) async {
    final normalized = username.trim().toLowerCase();
    final response = await _client.rpc(
      'is_username_available',
      params: {'p_username': normalized},
    );
    return response == true;
  }

  /// Signs in with email and password.
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      return const AuthResult.ok();
    } on AuthException catch (e) {
      return AuthResult.error(_translateAuthError(e));
    } catch (e) {
      debugPrint('Erro inesperado no login: $e');
      return const AuthResult.error(
        'Não foi possível conectar ao servidor. Verifique sua internet e tente novamente.',
      );
    }
  }

  /// Creates a new account in `auth.users` passing `name` and `username` in
  /// metadata so the database trigger inserts the matching `public.users` row.
  Future<AuthResult> signUp({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async {
    final normalizedName = name.trim();
    final normalizedUsername = username.trim().toLowerCase();
    final normalizedEmail = email.trim().toLowerCase();

    try {
      // 1. Check username availability upfront for a clear error message
      final available = await isUsernameAvailable(normalizedUsername);
      if (!available) {
        return const AuthResult.error(
          'Este nome de usuário já está em uso. Escolha outro.',
        );
      }

      // 2. Create user in Supabase Auth carrying name and username in metadata
      final response = await _client.auth.signUp(
        email: normalizedEmail,
        password: password,
        data: {'name': normalizedName, 'username': normalizedUsername},
      );

      // Guard for when email confirmation is enabled with an existing email:
      // Supabase returns a user with an empty identities list instead of throwing.
      final identities = response.user?.identities;
      if (response.user != null && identities != null && identities.isEmpty) {
        return const AuthResult.error(
          'Este e-mail já está cadastrado. Tente entrar na sua conta.',
        );
      }

      // Session is null when email confirmation is required by project settings
      if (response.session == null) {
        return const AuthResult.ok(requiresEmailConfirmation: true);
      }

      return const AuthResult.ok();
    } on AuthException catch (e) {
      return AuthResult.error(_translateAuthError(e));
    } catch (e) {
      debugPrint('Erro inesperado no cadastro: $e');
      return const AuthResult.error(
        'Não foi possível criar sua conta agora. Verifique sua conexão e tente novamente.',
      );
    }
  }

  /// Sends a password recovery email containing the app deep-link.
  Future<AuthResult> sendPasswordResetEmail(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim().toLowerCase(),
        redirectTo: kIsWeb ? null : resetPasswordRedirectUrl,
      );
      return const AuthResult.ok();
    } on AuthException catch (e) {
      return AuthResult.error(_translateAuthError(e));
    } catch (e) {
      debugPrint('Erro ao enviar e-mail de recuperação: $e');
      return const AuthResult.error(
        'Não foi possível enviar o e-mail de recuperação. Tente novamente.',
      );
    }
  }

  /// Saves the new password after the student returns via the recovery link.
  Future<AuthResult> updatePassword(String newPassword) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
      return const AuthResult.ok();
    } on AuthException catch (e) {
      return AuthResult.error(_translateAuthError(e));
    } catch (e) {
      debugPrint('Erro ao atualizar senha: $e');
      return const AuthResult.error(
        'Não foi possível salvar a nova senha agora. Tente novamente.',
      );
    }
  }

  /// Fetches the student profile from `public.users`, falling back to auth
  /// session metadata when offline.
  Future<UserProfile?> getCurrentUserProfile() async {
    final user = currentUser;
    if (user == null) return null;

    final fallbackName = (user.userMetadata?['name'] ?? '').toString().trim();
    final fallbackUsername = (user.userMetadata?['username'] ?? '')
        .toString()
        .trim();

    try {
      final data = await _client
          .from('users')
          .select('id, name, username')
          .eq('id', user.id)
          .maybeSingle();

      if (data != null) {
        return UserProfile(
          id: data['id'].toString(),
          name: (data['name'] ?? fallbackName).toString(),
          username: (data['username'] ?? fallbackUsername).toString(),
          email: user.email ?? '',
        );
      }
    } catch (e) {
      debugPrint('Erro ao buscar perfil em public.users: $e');
    }

    return UserProfile(
      id: user.id,
      name: fallbackName.isNotEmpty
          ? fallbackName
          : (user.email?.split('@').first ?? 'Estudante'),
      username: fallbackUsername,
      email: user.email ?? '',
    );
  }

  /// Updates `username` and/or display `name` in `public.users` and Auth metadata.
  Future<AuthResult> updateProfile({String? username, String? name}) async {
    final user = currentUser;
    if (user == null) {
      return const AuthResult.error(
        'Você precisa estar conectado para atualizar seus dados.',
      );
    }

    final normalizedUsername = username?.trim().toLowerCase();
    final normalizedName = name?.trim();
    final updates = <String, dynamic>{};

    try {
      if (normalizedUsername != null && normalizedUsername.isNotEmpty) {
        final currentProfile = await getCurrentUserProfile();
        final currentUsername = (currentProfile?.username ?? '')
            .trim()
            .toLowerCase();

        if (normalizedUsername != currentUsername) {
          final available = await isUsernameAvailable(normalizedUsername);
          if (!available) {
            return const AuthResult.error(
              'Este nome de usuário já está em uso. Escolha outro.',
            );
          }
        }
        updates['username'] = normalizedUsername;
      }

      if (normalizedName != null && normalizedName.isNotEmpty) {
        updates['name'] = normalizedName;
      }

      if (updates.isEmpty) {
        return const AuthResult.ok();
      }

      try {
        await _client.from('users').update(updates).eq('id', user.id);
      } on PostgrestException catch (e) {
        if (e.code == '23505') {
          return const AuthResult.error(
            'Este nome de usuário já está em uso. Escolha outro.',
          );
        }
        debugPrint('Aviso ao atualizar public.users: ${e.message}');
      }

      await _client.auth.updateUser(UserAttributes(data: updates));
      return const AuthResult.ok();
    } on AuthException catch (e) {
      return AuthResult.error(_translateAuthError(e));
    } catch (e) {
      debugPrint('Erro ao atualizar perfil: $e');
      return const AuthResult.error(
        'Não foi possível salvar as alterações agora. Verifique sua conexão e tente novamente.',
      );
    }
  }

  /// Signs out the student locally and on Supabase.
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  /// Translates technical Supabase Auth errors into user-facing Portuguese.
  String _translateAuthError(AuthException e) {
    final msg = e.message.toLowerCase();

    if (msg.contains('invalid login credentials')) {
      return 'E-mail ou senha incorretos. Confira seus dados e tente novamente.';
    }
    if (msg.contains('email not confirmed')) {
      return 'Seu e-mail ainda não foi confirmado. Verifique sua caixa de entrada.';
    }
    if (msg.contains('user already registered') ||
        msg.contains('already been registered')) {
      return 'Este e-mail já está cadastrado. Tente entrar na sua conta.';
    }
    if (msg.contains('password should be at least')) {
      return 'A senha precisa ter pelo menos 8 caracteres.';
    }
    if (msg.contains('new password should be different')) {
      return 'A nova senha precisa ser diferente da senha anterior.';
    }
    if (msg.contains('invalid format') ||
        msg.contains('unable to validate email')) {
      return 'Digite um endereço de e-mail válido.';
    }
    if (msg.contains('rate limit') ||
        msg.contains('too many requests') ||
        msg.contains('for security purposes')) {
      return 'Muitas tentativas em pouco tempo. Aguarde alguns instantes e tente de novo.';
    }
    if (msg.contains('database error saving new user')) {
      return 'Não foi possível salvar seu perfil. Tente outro nome de usuário.';
    }

    return 'Não foi possível concluir a autenticação. Tente novamente.';
  }
}
