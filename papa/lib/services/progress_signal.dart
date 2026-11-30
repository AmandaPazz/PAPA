import 'package:flutter/foundation.dart';

/// Aviso global de que o progresso mudou no banco. Quem salva uma tentativa
/// faz `progressSignal.value++`; quem mostra o progresso escuta e recarrega.
final ValueNotifier<int> progressSignal = ValueNotifier<int>(0);
