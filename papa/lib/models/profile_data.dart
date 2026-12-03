import 'progress_summary.dart';

/// Profile screen data: student identity and progress summary.
class ProfileData {
  /// Display name; `'Visitante'` if neither name nor email is available.
  final String displayName;

  /// Username without `@`; empty if unavailable.
  final String username;

  /// Account email; empty for anonymous sessions.
  final String email;

  /// Local account creation date; null if unknown.
  final DateTime? memberSince;

  /// One or two uppercase letters for the avatar, e.g., `'AP'`.
  final String initials;

  /// Daily study goal in minutes (15 if never configured).
  final int dailyGoalMinutes;

  /// Aggregated progress summary.
  final ProgressSummary summary;

  const ProfileData({
    required this.displayName,
    required this.username,
    required this.email,
    required this.memberSince,
    required this.initials,
    required this.dailyGoalMinutes,
    required this.summary,
  });
}
