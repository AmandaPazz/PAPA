import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:papa/controllers/progress_controller.dart';
import 'package:papa/mocks/progress_mock.dart';
import 'package:papa/models/problem_progress_detail.dart';
import 'package:papa/models/profile_data.dart';
import 'package:papa/services/progress_service.dart';
import 'package:papa/services/progress_signal.dart';
import 'package:papa/services/quiz_service.dart';

/// Cada busca fica pendente até o teste responder.
class ServicoFalso implements ProgressService {
  final pedidos = <Completer<ProfileData>>[];

  @override
  Future<ProfileData> buscarPerfil() {
    pedidos.add(Completer());
    return pedidos.last.future;
  }

  @override
  Future<ProblemProgressDetail> buscarDetalhe(int problemId) async =>
      ProgressMock.detalhe(problemId);

  bool falharMeta = false;

  @override
  Future<void> salvarMetaDiaria(int minutos) async {
    if (falharMeta) throw Exception('sem internet');
  }

  @override
  Future<void> sair() async {}
}

void main() {
  late ServicoFalso servico;
  late ProgressController controller;

  setUp(() {
    servico = ServicoFalso();
    controller = ProgressController(service: servico);
  });

  test('load mostra carregando e depois os dados, uma vez só', () async {
    final carga = controller.load();
    expect(controller.isLoading, isTrue);
    await controller.load(); // já está carregando: não busca de novo

    servico.pedidos.single.complete(ProgressMock.perfil());
    await carga;
    expect(controller.isLoading, isFalse);
    expect(controller.summary!.totalProblems, 18);

    await controller.load(); // já tem dados: não busca de novo
    expect(servico.pedidos, hasLength(1));
    controller.dispose();
  });

  test('o sinal do quiz recarrega sem apagar os dados antigos', () async {
    final carga = controller.load();
    servico.pedidos.single.complete(ProgressMock.perfil());
    await carga;

    progressSignal.value++;
    expect(servico.pedidos, hasLength(2));
    expect(controller.isLoading, isTrue);
    expect(controller.profile, isNotNull);

    final novo = ProgressMock.perfil();
    servico.pedidos.last.complete(novo);
    await pumpEventQueue();
    expect(controller.profile, same(novo));
    controller.dispose();
  });

  test('resposta de um pedido antigo é ignorada', () async {
    final antigo = ProgressMock.perfil();
    final novo = ProgressMock.perfil();
    controller.load();
    progressSignal.value++;

    servico.pedidos[1].complete(novo);
    await pumpEventQueue();
    servico.pedidos[0].complete(antigo);
    await pumpEventQueue();
    expect(controller.profile, same(novo));
    controller.dispose();
  });

  test('falha mantém os dados; sem aluno logado, limpa', () async {
    final carga = controller.load();
    servico.pedidos.last.complete(ProgressMock.perfil());
    await carga;

    final falha = controller.refresh();
    servico.pedidos.last.completeError(Exception('sem internet'));
    await falha;
    expect(controller.errorMessage, isNotNull);
    expect(controller.profile, isNotNull);

    final saiu = controller.refresh();
    servico.pedidos.last.completeError(const SemUsuarioException());
    await saiu;
    expect(controller.errorMessage, contains('Entre na sua conta'));
    expect(controller.profile, isNull);
    controller.dispose();
  });

  test('meta: usa a da conta, muda na hora e sobrevive à falha', () async {
    expect(controller.dailyGoalMinutes, 15); // padrão antes de carregar
    final carga = controller.load();
    servico.pedidos.last.complete(ProgressMock.perfil());
    await carga;
    expect(controller.dailyGoalMinutes, 20);

    expect(await controller.setDailyGoal(5), isTrue);
    expect(controller.dailyGoalMinutes, 5);

    servico.falharMeta = true;
    expect(await controller.setDailyGoal(30), isFalse);
    expect(controller.dailyGoalMinutes, 30);

    // Recarregar não desfaz a escolha da sessão
    final recarga = controller.refresh();
    servico.pedidos.last.complete(ProgressMock.perfil());
    await recarga;
    expect(controller.dailyGoalMinutes, 30);
    controller.dispose();
  });

  test('sair limpa o perfil e a meta da sessão', () async {
    await controller.setDailyGoal(30);
    final saida = controller.signOut();
    await pumpEventQueue();
    servico.pedidos.last.completeError(const SemUsuarioException());
    await saida;
    expect(controller.isSignedOut, isTrue);
    expect(controller.profile, isNull);
    expect(controller.dailyGoalMinutes, 15);
    controller.dispose();
  });

  test('depois do dispose não escuta nem notifica', () async {
    controller.load();
    controller.dispose();
    progressSignal.value++;
    servico.pedidos.single.complete(ProgressMock.perfil());
    await pumpEventQueue();
    expect(servico.pedidos, hasLength(1));
  });
}
