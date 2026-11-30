import 'package:flutter/foundation.dart';

import '../models/problem_progress_detail.dart';
import '../models/profile_data.dart';
import '../models/progress_summary.dart';
import '../services/progress_calculator.dart';
import '../services/progress_service.dart';
import '../services/progress_signal.dart';
import '../services/quiz_service.dart' show SemUsuarioException;

/// Estado das telas de perfil e progresso. Recarrega sozinho quando o quiz
/// salva uma tentativa ([progressSignal]). Chame dispose() ao fechar a tela.
class ProgressController extends ChangeNotifier {
  final ProgressService _service;

  ProfileData? _profile;
  bool _isLoading = false;
  String? _errorMessage;
  int _pedidoAtual = 0;
  bool _descartado = false;
  bool _isSignedOut = false;
  int? _metaDaSessao;

  ProgressController({ProgressService? service})
    : _service = service ?? ProgressService() {
    progressSignal.addListener(refresh);
  }

  /// Dados da tela; nulo até a primeira carga terminar. Numa atualização, os
  /// dados antigos continuam aqui até os novos chegarem (bom para animar).
  ProfileData? get profile => _profile;

  /// Atalho para o resumo do progresso.
  ProgressSummary? get summary => _profile?.summary;

  /// Há uma busca em andamento. Com profile nulo, é a primeira carga.
  bool get isLoading => _isLoading;

  /// Mensagem de erro pronta para a tela; nula se deu certo.
  String? get errorMessage => _errorMessage;

  /// Não há aluno logado.
  bool get isSignedOut => _isSignedOut;

  /// Meta diária em minutos. A escolha feita agora vale na hora, mesmo que o
  /// salvamento ainda não tenha terminado ou tenha falhado.
  int get dailyGoalMinutes =>
      _metaDaSessao ??
      _profile?.dailyGoalMinutes ??
      ProgressCalculator.metaDiariaPadrao;

  /// Muda a meta diária. Devolve false se não deu para salvar na conta; nesse
  /// caso a escolha vale só até fechar o app.
  Future<bool> setDailyGoal(int minutes) async {
    _metaDaSessao = minutes;
    notifyListeners();
    try {
      await _service.salvarMetaDiaria(minutes);
      return true;
    } catch (e) {
      debugPrint('Erro ao salvar meta diária: $e');
      return false;
    }
  }

  /// Sai da conta e atualiza o estado ([isSignedOut]).
  Future<void> signOut() async {
    try {
      await _service.sair();
    } catch (e) {
      // Sem internet a sessão local é removida mesmo assim; o refresh confirma
      debugPrint('Erro ao sair da conta: $e');
    }
    if (!_descartado) await refresh();
  }

  /// Carrega só se ainda não houver dados (para o initState).
  Future<void> load() async {
    if (_profile != null || _isLoading) return;
    await refresh();
  }

  /// Busca tudo de novo (puxar para atualizar, "tentar novamente").
  Future<void> refresh() async {
    final pedido = ++_pedidoAtual;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    ProfileData? perfil;
    String? erro;
    var saiu = false;
    try {
      perfil = await _service.buscarPerfil();
    } on SemUsuarioException {
      // Sem aluno logado não pode sobrar o perfil de quem saiu
      saiu = true;
      erro = 'Entre na sua conta para ver seu progresso.';
    } catch (e) {
      debugPrint('Erro ao carregar progresso: $e');
      erro = 'Não foi possível carregar seu progresso.';
      perfil = _profile;
    }

    // Tela fechada ou resposta de um pedido antigo: ignora
    if (_descartado || pedido != _pedidoAtual) return;
    _profile = perfil;
    _isSignedOut = saiu;
    if (saiu) _metaDaSessao = null;
    _errorMessage = erro;
    _isLoading = false;
    notifyListeners();
  }

  /// Busca o detalhe de um problema (para um FutureBuilder). Lança erro se
  /// falhar.
  Future<ProblemProgressDetail> loadDetail(int problemId) =>
      _service.buscarDetalhe(problemId);

  @override
  void dispose() {
    _descartado = true;
    progressSignal.removeListener(refresh);
    super.dispose();
  }
}
