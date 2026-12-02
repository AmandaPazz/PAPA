import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Outcome of enabling or disabling daily study reminder notifications.
enum NotificationToggleResult {
  enabled,
  disabled,
  permissionDenied,
  unsupportedPlatform,
}

/// Central device preferences service for PAPA:
/// manages haptic feedback (vibration) and local daily study reminders (Android).
class DeviceFeedbackService extends ChangeNotifier {
  DeviceFeedbackService._();

  static final DeviceFeedbackService instance = DeviceFeedbackService._();

  static const MethodChannel _channel = MethodChannel(
    'br.uesb.papa/device_feedback',
  );

  static const String _prefStudyRemindersKey = 'pref_study_reminders';
  static const String _prefHapticFeedbackKey = 'pref_haptic_feedback';
  static const String _prefReminderHourKey = 'pref_reminder_hour';
  static const String _prefReminderMinuteKey = 'pref_reminder_minute';

  bool _initialized = false;
  bool _hapticEnabled = true;
  bool _remindersEnabled = false;
  int _reminderHour = 19;
  int _reminderMinute = 0;

  bool get isHapticEnabled => _hapticEnabled;
  bool get isRemindersEnabled => _remindersEnabled;
  int get reminderHour => _reminderHour;
  int get reminderMinute => _reminderMinute;

  String get formattedReminderTime =>
      '${_reminderHour.toString().padLeft(2, '0')}:'
      '${_reminderMinute.toString().padLeft(2, '0')}';

  bool get _isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Loads persisted preferences and synchronizes scheduled reminders.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      _hapticEnabled = prefs.getBool(_prefHapticFeedbackKey) ?? true;
      _remindersEnabled = prefs.getBool(_prefStudyRemindersKey) ?? false;
      _reminderHour = prefs.getInt(_prefReminderHourKey) ?? 19;
      _reminderMinute = prefs.getInt(_prefReminderMinuteKey) ?? 0;

      if (_isAndroidNative && _remindersEnabled) {
        final hasPermission = await _hasNotificationPermission();
        if (hasPermission) {
          await _scheduleNativeReminder(_reminderHour, _reminderMinute);
        } else {
          // User revoked notification permission in system settings
          _remindersEnabled = false;
          await prefs.setBool(_prefStudyRemindersKey, false);
        }
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Erro ao carregar preferências do dispositivo: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Haptic feedback (vibration)
  // ---------------------------------------------------------------------------

  /// Globally enables or disables haptic feedback across the app.
  Future<void> setHapticEnabled(bool enabled) async {
    _hapticEnabled = enabled;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefHapticFeedbackKey, enabled);
    } catch (e) {
      debugPrint('Erro ao salvar preferência de vibração: $e');
    }

    if (enabled) {
      await light();
    }
  }

  /// Subtle tap for tabs, quiz options, sliders, and switches.
  Future<void> selection() => _triggerHaptic('selection');

  /// Light tap for buttons, hints, and simple confirmations.
  Future<void> light() => _triggerHaptic('light');

  /// Positive double pulse for correct answers or achievements.
  Future<void> success() => _triggerHaptic('success');

  /// Stronger double pulse for wrong answers or losing a life.
  Future<void> error() => _triggerHaptic('error');

  Future<void> _triggerHaptic(String type) async {
    if (!_hapticEnabled) return;

    if (_isAndroidNative) {
      try {
        await _channel.invokeMethod<bool>('vibrate', {'type': type});
        return;
      } on MissingPluginException {
        // Test environment or platform without native channel: use Flutter fallback
      } catch (e) {
        debugPrint('Aviso ao acionar vibração nativa: $e');
      }
    }

    try {
      switch (type) {
        case 'selection':
          await HapticFeedback.selectionClick();
        case 'light':
          await HapticFeedback.lightImpact();
        case 'success':
          await HapticFeedback.mediumImpact();
        case 'error':
          await HapticFeedback.heavyImpact();
      }
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Notifications (study reminders)
  // ---------------------------------------------------------------------------

  /// Enables (requesting permission on Android 13+) or disables daily reminders.
  Future<NotificationToggleResult> setRemindersEnabled(bool enabled) async {
    if (!enabled) {
      _remindersEnabled = false;
      notifyListeners();
      await _saveRemindersPref(false);
      if (_isAndroidNative) {
        await _cancelNativeReminder();
      }
      return NotificationToggleResult.disabled;
    }

    if (!_isAndroidNative) {
      _remindersEnabled = true;
      notifyListeners();
      await _saveRemindersPref(true);
      return NotificationToggleResult.unsupportedPlatform;
    }

    final granted = await _requestNotificationPermission();
    if (!granted) {
      _remindersEnabled = false;
      notifyListeners();
      await _saveRemindersPref(false);
      return NotificationToggleResult.permissionDenied;
    }

    await _scheduleNativeReminder(_reminderHour, _reminderMinute);
    _remindersEnabled = true;
    notifyListeners();
    await _saveRemindersPref(true);
    return NotificationToggleResult.enabled;
  }

  /// Updates the daily reminder time and reschedules if currently enabled.
  Future<void> setReminderTime(int hour, int minute) async {
    _reminderHour = hour.clamp(0, 23);
    _reminderMinute = minute.clamp(0, 59);
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefReminderHourKey, _reminderHour);
      await prefs.setInt(_prefReminderMinuteKey, _reminderMinute);
    } catch (e) {
      debugPrint('Erro ao salvar horário do lembrete: $e');
    }

    if (_isAndroidNative && _remindersEnabled) {
      await _scheduleNativeReminder(_reminderHour, _reminderMinute);
    }
  }

  /// Sends an immediate test notification so the student can verify it on device.
  Future<bool> sendTestNotification() async {
    if (!_isAndroidNative) return false;

    final granted = await _requestNotificationPermission();
    if (!granted) return false;

    try {
      final ok = await _channel.invokeMethod<bool>('showTestNotification', {
        'title': 'Hora de praticar no PAPA! 🤖',
        'body':
            'Seus lembretes diários estão ativos para as $formattedReminderTime. '
            'Mantenha sua ofensiva crescendo!',
      });
      return ok == true;
    } catch (e) {
      debugPrint('Erro ao enviar notificação de teste: $e');
      return false;
    }
  }

  Future<void> _saveRemindersPref(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefStudyRemindersKey, value);
    } catch (e) {
      debugPrint('Erro ao salvar preferência de lembretes: $e');
    }
  }

  Future<bool> _hasNotificationPermission() async {
    try {
      final ok = await _channel.invokeMethod<bool>('hasNotificationPermission');
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _requestNotificationPermission() async {
    try {
      final ok = await _channel.invokeMethod<bool>(
        'requestNotificationPermission',
      );
      return ok == true;
    } catch (e) {
      debugPrint('Erro ao solicitar permissão de notificação: $e');
      return false;
    }
  }

  Future<void> _scheduleNativeReminder(int hour, int minute) async {
    try {
      await _channel.invokeMethod<bool>('scheduleDailyReminder', {
        'hour': hour,
        'minute': minute,
      });
    } catch (e) {
      debugPrint('Erro ao agendar lembrete diário: $e');
    }
  }

  Future<void> _cancelNativeReminder() async {
    try {
      await _channel.invokeMethod<bool>('cancelDailyReminder');
    } catch (e) {
      debugPrint('Erro ao cancelar lembrete diário: $e');
    }
  }
}
