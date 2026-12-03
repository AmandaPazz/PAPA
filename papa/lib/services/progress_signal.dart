import 'package:flutter/foundation.dart';

/// Global signal indicating that progress changed in the database.
/// Callers increment `progressSignal.value++` after saving an attempt, and
/// progress listeners automatically refresh.
final ValueNotifier<int> progressSignal = ValueNotifier<int>(0);
