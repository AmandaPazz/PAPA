import 'package:supabase_flutter/supabase_flutter.dart';

import 'progress_controller.dart';

ProgressController? _sharedTrailProgress;

/// Shared progress controller used across trails (Home, Problems, and Trail
/// screens). Reloads automatically on quiz completion and auth state changes.
ProgressController get trailProgress => _sharedTrailProgress ??= _create();

/// Overrides the shared trail progress controller (e.g., with mock data for
/// offline/test runs). Call before `runApp`.
set trailProgress(ProgressController controller) =>
    _sharedTrailProgress = controller;

ProgressController _create() {
  final controller = ProgressController();
  try {
    Supabase.instance.client.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.signedIn ||
          state.event == AuthChangeEvent.signedOut) {
        controller.refresh();
      }
    });
  } catch (_) {
    // Supabase not initialized (offline or tests): screens handle the error state
  }
  return controller;
}
