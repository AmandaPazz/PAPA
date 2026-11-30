import '../models/problem_progress_detail.dart';
import '../models/profile_data.dart';
import '../services/progress_service.dart';
import '../services/quiz_service.dart' show SemUsuarioException;
import 'progress_mock.dart';

/// Serviço de exemplo para abrir as telas sem login nem internet:
/// `ProgressController(service: ProgressServiceMock())`.
class ProgressServiceMock implements ProgressService {
  bool _saiu = false;

  @override
  Future<ProfileData> buscarPerfil() async {
    if (_saiu) throw const SemUsuarioException();
    return ProgressMock.perfil();
  }

  @override
  Future<ProblemProgressDetail> buscarDetalhe(int problemId) async =>
      ProgressMock.detalhe(problemId);

  @override
  Future<void> salvarMetaDiaria(int minutos) async {}

  @override
  Future<void> sair() async => _saiu = true;
}
