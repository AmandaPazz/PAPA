import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../components/quiz_problem_text.dart';
import '../models/question.dart';
import '../services/device_feedback_service.dart';
import '../services/quiz_service.dart';
import 'problem_detail_screen.dart';
import 'trail_screen.dart' show voltarParaTrilhaOuInicio;

/// Tela do quiz de um problema: uma pergunta por vez e, no fim, o resultado,
/// seguindo fielmente o protótipo do Figma com gamificação de vidas e robô animado.
class QuizScreen extends StatefulWidget {
  final int problemId;
  final String problemTitle;

  const QuizScreen({
    super.key,
    required this.problemId,
    required this.problemTitle,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  final QuizService _service = QuizService();
  late Future<List<Question>> _perguntasFuture;

  // Texto completo do problema, buscado uma vez (null = buscar de novo)
  Future<String>? _resumoFuture;

  // Ordem embaralhada das alternativas de cada pergunta:
  // _ordens[pergunta][posição exibida] = índice original da alternativa
  List<List<int>> _ordens = [];

  // Estado da pergunta atual
  int _indiceAtual = 0;

  /// Índice ORIGINAL da alternativa escolhida (não a posição na tela).
  int? _selecionada;
  bool _confirmada = false;
  bool _mostrarDica = false;

  // Gamificação: sistema de vidas e limite de 1 "Tentar novamente" por questão
  static const int _maxVidas = 3;
  int _vidas = _maxVidas;
  bool _usouSegundaChance = false;
  bool _respostaRevelada = false;
  bool _morreuSemVidas = false;
  final Set<int> _opcoesErradasNaPergunta = {};

  // Rolagem da pergunta, usada para mostrar a dica inteira e voltar depois
  final ScrollController _rolagem = ScrollController();
  final GlobalKey _chaveDica = GlobalKey();
  double? _posicaoAntesDaDica;

  // Respostas dadas (1 por pergunta; se acertar no "Tentar novamente", computa como acerto)
  final List<RespostaPergunta> _respostas = [];
  final Stopwatch _cronometro = Stopwatch();

  // Estado da tela de resultado
  bool _terminou = false;
  bool _salvando = false;
  bool _salvouComSucesso = false;
  bool _buscandoProximo = false;
  String? _mensagemSalvamento;

  static const _letras = ['A', 'B', 'C', 'D'];

  // Paleta de cores do Figma
  static const Color _primaryBlue = Color(0xFF0047FF);
  static const Color _softBlueBg = Color(0xFFEEF3FF);
  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textBody = Color(0xFF334155);
  static const Color _textMuted = Color(0xFF64748B);
  static const Color _borderLight = Color(0xFFE2E8F0);
  static const Color _successGreen = Color(0xFF16A34A);
  static const Color _successGreenBg = Color(0xFFDCFCE7);
  static const Color _errorRed = Color(0xFFDC2626);
  static const Color _errorRedBg = Color(0xFFFEE2E2);
  static const Color _accentOrange = Color(0xFFFF4D00);
  static const Color _softOrangeBg = Color(0xFFFFEDD5);

  @override
  void initState() {
    super.initState();
    _perguntasFuture = _carregarPerguntas();
  }

  @override
  void dispose() {
    _rolagem.dispose();
    super.dispose();
  }

  // 1. Busca as perguntas e começa a contar o tempo
  Future<List<Question>> _carregarPerguntas() async {
    final perguntas = await _service.buscarPerguntas(widget.problemId);
    _ordens = [for (final p in perguntas) _embaralhada(p.alternatives.length)];
    _cronometro
      ..reset()
      ..start();
    return perguntas;
  }

  List<int> _embaralhada(int tamanho) =>
      List.generate(tamanho, (i) => i)..shuffle();

  // Busca o resumo só quando precisa; se der erro, tenta de novo na próxima
  Future<String> _resumo() {
    return _resumoFuture ??= _service.buscarResumo(widget.problemId).catchError(
      (Object erro, StackTrace pilha) {
        _resumoFuture = null;
        Error.throwWithStackTrace(erro, pilha);
      },
    );
  }

  void _abrirProblema() {
    mostrarProblema(context, titulo: widget.problemTitle, resumo: _resumo());
  }

  // Abre/fecha a dica. Ao abrir, rola até o balão inteiro aparecer;
  // ao fechar, volta para onde a tela estava antes.
  void _alternarDica() {
    DeviceFeedbackService.instance.light();
    final abrindo = !_mostrarDica;
    if (abrindo && _rolagem.hasClients) _posicaoAntesDaDica = _rolagem.offset;
    setState(() => _mostrarDica = abrindo);

    const duracao = Duration(milliseconds: 300);
    if (abrindo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final contexto = _chaveDica.currentContext;
        if (contexto == null || !contexto.mounted) return;
        final caixa = contexto.findRenderObject() as RenderBox?;
        final cabe =
            caixa == null ||
            !_rolagem.hasClients ||
            caixa.size.height <= _rolagem.position.viewportDimension;
        Scrollable.ensureVisible(
          contexto,
          duration: duracao,
          curve: Curves.easeOut,
          alignment: 0,
          alignmentPolicy: cabe
              ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
              : ScrollPositionAlignmentPolicy.explicit,
        );
      });
    } else if (_posicaoAntesDaDica != null && _rolagem.hasClients) {
      _rolagem.animateTo(
        _posicaoAntesDaDica!,
        duration: duracao,
        curve: Curves.easeOut,
      );
      _posicaoAntesDaDica = null;
    }
  }

  void _tentarSair() {
    if (_respostas.isEmpty || _terminou) {
      Navigator.of(context).pop();
    } else {
      _confirmarSaida();
    }
  }

  // Sair no meio da tentativa perde o progresso: pede confirmação
  Future<void> _confirmarSaida() async {
    final sair = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Sair do desafio?',
          style: GoogleFonts.poppins(
            color: _textDark,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Seu progresso nessa tentativa será perdido se você sair agora.',
          style: GoogleFonts.inter(
            color: _textBody,
            fontSize: 14,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Continuar aqui',
              style: GoogleFonts.poppins(
                color: _primaryBlue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _errorRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Sair',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (sair == true && mounted) Navigator.of(context).pop();
  }

  /// Salva ou atualiza a resposta da pergunta atual em `_respostas`.
  /// Quando o usuário acerta usando o "Tentar novamente", sobrescreve para `isCorrect: true`.
  void _registrarResposta(Question pergunta, int escolha, bool acertou) {
    final nova = RespostaPergunta(
      questionId: pergunta.id,
      selectedOption: escolha,
      isCorrect: acertou,
    );
    final idx = _respostas.indexWhere((r) => r.questionId == pergunta.id);
    if (idx == -1) {
      _respostas.add(nova);
    } else {
      _respostas[idx] = nova;
    }
  }

  // 2. Confirma a alternativa selecionada, aplica a regra de vidas e mostra o feedback
  void _confirmar(Question pergunta, int totalPerguntas) {
    final escolha = _selecionada;
    if (escolha == null) return;

    final acertou = escolha == pergunta.correct;
    _registrarResposta(pergunta, escolha, acertou);

    if (acertou) {
      DeviceFeedbackService.instance.success();
    } else {
      DeviceFeedbackService.instance.error();
      _opcoesErradasNaPergunta.add(escolha);
      if (_vidas > 0) {
        _vidas--;
      }

      // Se as vidas acabaram ("morreu"), encerra o quiz imediatamente e vai para o resultado
      if (_vidas <= 0) {
        _finalizar(totalPerguntas: totalPerguntas, morreuSemVidas: true);
        return;
      }

      // Se já usou a única tentativa extra desta questão (mas ainda tem vida),
      // revela a alternativa correta em verde para o aluno aprender e avançar.
      if (_usouSegundaChance) {
        setState(() {
          _confirmada = true;
          _respostaRevelada = true;
        });
        return;
      }
    }

    setState(() {
      _confirmada = true;
    });
  }

  // Usa a única chance extra ("Tentar novamente") da questão atual
  void _tentarNovamentePergunta() {
    if (_usouSegundaChance || _vidas <= 0) return;
    DeviceFeedbackService.instance.light();
    setState(() {
      _usouSegundaChance = true;
      _confirmada = false;
      _selecionada = null;
    });
  }

  // Revela a resposta correta na tela (mantendo o erro computado) para o aluno ver e avançar
  void _revelarRespostaCorreta() {
    DeviceFeedbackService.instance.light();
    setState(() {
      _respostaRevelada = true;
    });
  }

  // 3. Avança para a próxima pergunta ou encerra o quiz
  void _proxima(List<Question> perguntas) {
    if (_indiceAtual >= perguntas.length - 1) {
      _finalizar(totalPerguntas: perguntas.length, morreuSemVidas: false);
      return;
    }
    setState(() {
      _indiceAtual++;
      _selecionada = null;
      _confirmada = false;
      _mostrarDica = false;
      _usouSegundaChance = false;
      _respostaRevelada = false;
      _opcoesErradasNaPergunta.clear();
      _posicaoAntesDaDica = null;
    });
    if (_rolagem.hasClients) {
      _rolagem.jumpTo(0);
    }
  }

  // 4. Mostra o resultado e tenta salvar a tentativa no banco
  Future<void> _finalizar({
    required int totalPerguntas,
    required bool morreuSemVidas,
  }) async {
    _cronometro.stop();
    setState(() {
      _terminou = true;
      _morreuSemVidas = morreuSemVidas;
      _salvando = true;
      _salvouComSucesso = false;
      _mensagemSalvamento = null;
    });

    String mensagem;
    bool sucesso = false;
    try {
      final resultado = await _service.salvarTentativa(
        problemId: widget.problemId,
        respostas: List.of(_respostas),
        tempoSegundos: _cronometro.elapsed.inSeconds,
        totalPerguntas: totalPerguntas,
        concluido: !morreuSemVidas,
      );
      sucesso = true;
      mensagem =
          'Tentativa ${resultado.attemptNumber} salva • '
          'Melhor nota: ${resultado.bestScore.toStringAsFixed(0)}%';
    } on SemUsuarioException {
      mensagem = 'Sessão visitante: resultado exibido localmente.';
    } catch (erro) {
      mensagem = 'Não foi possível sincronizar o resultado no momento.';
      debugPrint('Erro ao salvar tentativa: $erro');
    }

    if (!mounted) return;
    setState(() {
      _salvando = false;
      _salvouComSucesso = sucesso;
      _mensagemSalvamento = mensagem;
    });
  }

  // 5. Recomeça o quiz do zero, restaurando as 3 vidas
  void _refazer() {
    setState(() {
      _indiceAtual = 0;
      _selecionada = null;
      _confirmada = false;
      _mostrarDica = false;
      _vidas = _maxVidas;
      _usouSegundaChance = false;
      _respostaRevelada = false;
      _morreuSemVidas = false;
      _opcoesErradasNaPergunta.clear();
      _posicaoAntesDaDica = null;
      _respostas.clear();
      _ordens = [for (final o in _ordens) _embaralhada(o.length)];
      _terminou = false;
      _mensagemSalvamento = null;
      _cronometro
        ..reset()
        ..start();
    });
  }

  // 6. Navega para o próximo problema da trilha (ou volta ao início se for o último)
  Future<void> _irParaProximoProblema() async {
    if (_buscandoProximo) return;
    setState(() => _buscandoProximo = true);

    try {
      final proximoId = await _service.buscarProximoProblemaId(
        widget.problemId,
      );
      if (!mounted) return;

      if (proximoId != null) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => ProblemDetailScreen(problemId: proximoId),
          ),
          (route) => route.isFirst,
        );
      } else {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (_) {
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } finally {
      if (mounted) {
        setState(() => _buscandoProximo = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _respostas.isEmpty || _terminou,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) _confirmarSaida();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: FutureBuilder<List<Question>>(
            future: _perguntasFuture,
            builder: (context, snapshot) {
              // Estado A: Carregando
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: _primaryBlue),
                );
              }

              // Estado B: Erro ao buscar as perguntas
              if (snapshot.hasError) {
                return _mensagemCentral(
                  'Ops! Não conseguimos carregar as perguntas deste desafio.',
                  detalhe: '${snapshot.error}',
                  cor: _errorRed,
                  acao: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => setState(() {
                      _perguntasFuture = _carregarPerguntas();
                    }),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(
                      'Tentar novamente',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                  ),
                );
              }

              final perguntas = snapshot.data ?? [];

              // Estado C: Problema sem perguntas cadastradas
              if (perguntas.isEmpty) {
                return _mensagemCentral(
                  'Este problema ainda não possui perguntas cadastradas.',
                  acao: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _primaryBlue,
                      side: const BorderSide(color: _primaryBlue),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Voltar ao problema',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                  ),
                );
              }

              // Estado D: Quiz em andamento ou tela de conclusão
              return _terminou
                  ? _buildResultado(perguntas.length)
                  : _buildPergunta(perguntas);
            },
          ),
        ),
      ),
    );
  }

  Widget _mensagemCentral(
    String texto, {
    String? detalhe,
    Color? cor,
    Widget? acao,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: _softBlueBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.quiz_outlined,
                color: cor ?? _primaryBlue,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                color: _textDark,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (detalhe != null) ...[
              const SizedBox(height: 8),
              Text(
                detalhe,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(color: _textMuted, fontSize: 12.5),
              ),
            ],
            if (acao != null) ...[const SizedBox(height: 18), acao],
          ],
        ),
      ),
    );
  }

  // ---------- Fluxo de Perguntas (Telas 1, 2 e 3 do Figma) ----------

  Widget _buildPergunta(List<Question> perguntas) {
    final pergunta = perguntas[_indiceAtual];
    final total = perguntas.length;
    final acertou = _confirmada && _selecionada == pergunta.correct;

    // A barra de progresso fica verde quando a resposta correta é confirmada (Tela 2)
    final Color corBarraProgresso = acertou ? _successGreen : _primaryBlue;

    return Column(
      children: [
        // 1. Topo: Botão Fechar (X) + Barra de Progresso + Vidas + Contador (1/3) + Ver Problema
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Row(
            children: [
              // Botão circular de fechar (X)
              Material(
                color: _softBlueBg,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _tentarSair,
                  child: const SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      Icons.close_rounded,
                      color: _textDark,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Barra de progresso arredondada
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    tween: Tween<double>(
                      begin: _indiceAtual / total,
                      end: (_indiceAtual + 1) / total,
                    ),
                    builder: (context, valor, _) => LinearProgressIndicator(
                      value: valor,
                      minHeight: 8,
                      backgroundColor: _softBlueBg,
                      color: corBarraProgresso,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Indicador gamificado de Vidas (3 corações)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _vidas > 0 ? const Color(0xFFFFF1F2) : _errorRedBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (int i = 0; i < _maxVidas; i++)
                      Padding(
                        padding: EdgeInsets.only(left: i == 0 ? 0 : 2),
                        child: Icon(
                          i < _vidas
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 14,
                          color: i < _vidas
                              ? const Color(0xFFEF4444)
                              : const Color(0xFFFCA5A5),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),

              // Contador "1/3"
              Text(
                '${_indiceAtual + 1}/$total',
                style: GoogleFonts.poppins(
                  color: _textDark,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),

              // Botão compacto para abrir o enunciado completo do problema
              Material(
                color: _softBlueBg,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _abrirProblema,
                  child: const Tooltip(
                    message: 'Ver enunciado do problema',
                    child: SizedBox(
                      width: 36,
                      height: 36,
                      child: Icon(
                        Icons.article_outlined,
                        color: _primaryBlue,
                        size: 19,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // 2. Área rolável: Card da Pergunta (com robô animado e dica) + Lista de Alternativas
        Expanded(
          child: SingleChildScrollView(
            controller: _rolagem,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCardEnunciado(pergunta),
                const SizedBox(height: 16),
                for (var i = 0; i < pergunta.alternatives.length; i++)
                  _buildAlternativa(pergunta, i, _ordens[_indiceAtual][i]),
              ],
            ),
          ),
        ),

        // 3. Rodapé: Botão "Verificar resposta" (Tela 1) OU Painel de Feedback (Telas 2 e 3)
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: !_confirmada
              ? _buildBotaoVerificar(pergunta, total)
              : _buildPainelFeedback(pergunta, perguntas),
        ),
      ],
    );
  }

  /// Humor atual do robô no card da pergunta:
  /// - Antes de confirmar: esperando/piscando (`waiting`)
  /// - Depois de confirmar acerto: feliz (`happy`)
  /// - Depois de confirmar erro: triste (`sad`)
  _RobotMood _humorRoboPergunta(Question pergunta) {
    if (!_confirmada) return _RobotMood.waiting;
    return _selecionada == pergunta.correct
        ? _RobotMood.happy
        : _RobotMood.sad;
  }

  /// Card azul-claro do enunciado da pergunta, com mascote animado, tag do passo e dica.
  Widget _buildCardEnunciado(Question pergunta) {
    final humor = _humorRoboPergunta(pergunta);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _softBlueBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _QuizRobotHeadIcon(mood: humor, size: 38),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Passo ${_indiceAtual + 1} • Raciocínio',
                  style: GoogleFonts.poppins(
                    color: _primaryBlue,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              if (!_confirmada && pergunta.temDica) _buildBotaoDica(),
            ],
          ),
          const SizedBox(height: 12),

          // Enunciado da pergunta
          Text(
            pergunta.statement,
            style: GoogleFonts.poppins(
              color: _textDark,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              height: 1.38,
            ),
          ),

          // Dica integrada dentro do card (exibida ao tocar no botão Dica)
          if (!_confirmada && pergunta.temDica)
            Padding(
              key: _chaveDica,
              padding: EdgeInsets.only(top: _mostrarDica ? 12 : 0),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: _mostrarDica
                    ? Container(
                        key: ValueKey('dica-aberta-${pergunta.id}'),
                        width: double.infinity,
                        padding: const EdgeInsets.only(top: 10),
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(color: Color(0xFFD8E3F8), width: 1),
                          ),
                        ),
                        child: Text(
                          pergunta.hint!,
                          style: GoogleFonts.inter(
                            color: _textMuted,
                            fontSize: 12.5,
                            height: 1.45,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(key: ValueKey('dica-fechada')),
              ),
            ),
        ],
      ),
    );
  }

  /// Botão em formato de pílula para abrir/esconder a dica da questão.
  Widget _buildBotaoDica() {
    return Material(
      color: _mostrarDica ? const Color(0xFFFEF3C7) : Colors.white,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _alternarDica,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _mostrarDica ? Icons.lightbulb : Icons.lightbulb_outline,
                color: const Color(0xFFD97706),
                size: 15,
              ),
              const SizedBox(width: 4),
              Text(
                _mostrarDica ? 'Ocultar' : 'Dica',
                style: GoogleFonts.poppins(
                  color: const Color(0xFFB45309),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Card de alternativa seguindo os estados visuais das Telas 1, 2 e 3 do Figma.
  Widget _buildAlternativa(Question pergunta, int posicao, int indice) {
    final selecionada = _selecionada == indice;
    final ehCorreta = pergunta.correct == indice;
    final acertouPergunta = _confirmada && _selecionada == pergunta.correct;
    final jaErrouEstaOpcao = _opcoesErradasNaPergunta.contains(indice);

    Color corFundo = Colors.white;
    Color corBorda = _borderLight;
    double larguraBorda = 1.5;

    Color corQuadradoLetra = _softBlueBg;
    Color corTextoLetra = _textDark;
    Widget? iconeQuadrado;

    Color corTextoAlternativa = _textBody;
    FontWeight pesoTextoAlternativa = FontWeight.w500;
    double opacidade = 1.0;

    if (!_confirmada) {
      if (selecionada) {
        corFundo = _softBlueBg;
        corBorda = _primaryBlue;
        larguraBorda = 2.0;
        corQuadradoLetra = _primaryBlue;
        corTextoLetra = Colors.white;
        corTextoAlternativa = _textDark;
        pesoTextoAlternativa = FontWeight.w700;
      } else if (jaErrouEstaOpcao) {
        // Quando o aluno usa "Tentar novamente", a opção que ele já errou fica marcada e desabilitada
        opacidade = 0.5;
        corFundo = const Color(0xFFFFF5F5);
        corBorda = const Color(0xFFFECACA);
        corQuadradoLetra = const Color(0xFFFECACA);
        iconeQuadrado = const Icon(
          Icons.close_rounded,
          color: _errorRed,
          size: 18,
        );
        corTextoAlternativa = const Color(0xFF94A3B8);
      }
    } else {
      if ((selecionada && acertouPergunta) || (_respostaRevelada && ehCorreta)) {
        // Estado Tela 2 (ou quando o aluno pediu para revelar a resposta correta): Verde!
        corFundo = _successGreenBg;
        corBorda = _successGreen;
        larguraBorda = 2.0;
        corQuadradoLetra = _successGreen;
        iconeQuadrado = const Icon(
          Icons.check_rounded,
          color: Colors.white,
          size: 20,
        );
        corTextoAlternativa = _textDark;
        pesoTextoAlternativa = FontWeight.w700;
      } else if (selecionada && !acertouPergunta) {
        // Estado Tela 3: Alternativa selecionada está INCORRETA
        corFundo = _errorRedBg;
        corBorda = _errorRed;
        larguraBorda = 2.0;
        corQuadradoLetra = _errorRed;
        iconeQuadrado = const Icon(
          Icons.close_rounded,
          color: Colors.white,
          size: 20,
        );
        corTextoAlternativa = _textDark;
        pesoTextoAlternativa = FontWeight.w700;
      } else {
        // Demais alternativas não selecionadas ficam suaves como nas Telas 2 e 3
        opacidade = 0.55;
        corFundo = Colors.white;
        corBorda = const Color(0xFFF1F5F9);
        corQuadradoLetra = const Color(0xFFF1F5F9);
        corTextoLetra = const Color(0xFF94A3B8);
        corTextoAlternativa = const Color(0xFF94A3B8);
      }
    }

    final letra = posicao < _letras.length
        ? _letras[posicao]
        : '${posicao + 1}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Opacity(
        opacity: opacidade,
        child: Material(
          color: corFundo,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: corBorda, width: larguraBorda),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: (_confirmada || jaErrouEstaOpcao)
                ? null
                : () {
                    DeviceFeedbackService.instance.selection();
                    setState(() => _selecionada = indice);
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  // Quadrado arredondado com a letra (A, B, C, D) ou ícone (✓ / ✕)
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: corQuadradoLetra,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child:
                        iconeQuadrado ??
                        Text(
                          letra,
                          style: GoogleFonts.poppins(
                            color: corTextoLetra,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      pergunta.alternatives[indice],
                      style: GoogleFonts.inter(
                        color: corTextoAlternativa,
                        fontSize: 13.5,
                        fontWeight: pesoTextoAlternativa,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Rodapé da Tela 1: Botão azul "Verificar resposta".
  Widget _buildBotaoVerificar(Question pergunta, int totalPerguntas) {
    final habilitado = _selecionada != null;

    return Padding(
      key: const ValueKey('botao-verificar'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _primaryBlue,
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFCBD5E1),
            disabledForegroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: habilitado
              ? () => _confirmar(pergunta, totalPerguntas)
              : null,
          child: Text(
            'Verificar resposta',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  /// Painel inferior de feedback:
  /// - Verde quando acerta (Tela 2)
  /// - Vermelho quando erra (Tela 3), com limite de 1 "Tentar novamente", controle de vidas
  ///   e opção de "Mostrar resposta correta" mantendo o erro computado.
  Widget _buildPainelFeedback(Question pergunta, List<Question> perguntas) {
    final acertou = _selecionada == pergunta.correct;
    final podeTentarDeNovo =
        !acertou && !_usouSegundaChance && !_respostaRevelada && _vidas > 0;

    final Color corPrincipal = acertou ? _successGreen : _errorRed;
    final Color corFundo = acertou ? _successGreenBg : _errorRedBg;
    final Color corSubtitulo = acertou
        ? const Color(0xFF15803D)
        : const Color(0xFF991B1B);

    final String titulo;
    final String subtitulo;
    final String textoExplicacao;

    if (acertou) {
      titulo = 'Na mosca! Muito bem!';
      subtitulo = '+10 XP de raciocínio lógico';
      textoExplicacao = pergunta.explanation;
    } else if (_respostaRevelada) {
      titulo = 'Resposta correta revelada';
      subtitulo = 'A alternativa correta foi destacada em verde acima';
      textoExplicacao = pergunta.explanation;
    } else {
      titulo = 'Quase lá! Vamos pensar';
      subtitulo =
          'Não desanime, faz parte! • $_vidas ${_vidas == 1 ? "vida restante" : "vidas restantes"}';
      textoExplicacao = pergunta.temDica
          ? pergunta.hint!
          : pergunta.explanation;
    }

    return Container(
      key: ValueKey('feedback-$acertou-$_respostaRevelada-${pergunta.id}'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: corFundo,
        border: Border(top: BorderSide(color: corPrincipal, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _QuizRobotHeadIcon(
                mood: acertou ? _RobotMood.happy : _RobotMood.sad,
                size: 42,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: GoogleFonts.poppins(
                        color: corPrincipal,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitulo,
                      style: GoogleFonts.inter(
                        color: corSubtitulo,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            textoExplicacao,
            style: GoogleFonts.inter(
              color: const Color(0xFF1E293B),
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),

          // Se errou na 1ª tentativa e ainda tem vidas: pode Tentar novamente (1x) OU Mostrar resposta correta
          if (podeTentarDeNovo) ...[
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _errorRed,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _tentarNovamentePergunta,
                child: Text(
                  'Tentar novamente (1 chance)',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF991B1B),
                  side: const BorderSide(color: Color(0xFFF87171), width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _revelarRespostaCorreta,
                icon: const Icon(Icons.visibility_outlined, size: 17),
                label: Text(
                  'Mostrar resposta correta',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ] else
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: corPrincipal,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => _proxima(perguntas),
                child: Text(
                  'Continuar',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------- Tela 4: Resultado (Vitória > 50%, Motivacional <= 50% ou Fim de Vidas) ----------

  Widget _buildResultado(int total) {
    final acertos = _respostas.where((r) => r.isCorrect).length;
    final porcentagem = total == 0 ? 0 : (acertos / total * 100).round();
    final xpGanho = acertos * 10;

    // Acima de 50% (e sem ter perdido todas as vidas) = Comemoração de Vitória!
    // 50% ou menos (ou quando perde todas as vidas) = Pose Neutra mas Motivacional!
    final bool ehVitoria = !_morreuSemVidas && porcentagem > 50;

    final String tituloResultado;
    final String subtituloResultado;
    final String tituloCardMotivacional;
    final String subtituloCardMotivacional;
    final IconData iconeCardMotivacional;
    final Color corIconeCardMotivacional;

    if (_morreuSemVidas) {
      tituloResultado = 'Suas vidas acabaram!';
      subtituloResultado = 'Não desanime! Você estava avançando na lógica de';
      tituloCardMotivacional = 'Cada erro fortalece a lógica!';
      subtituloCardMotivacional =
          'Você acertou $acertos de $total etapas antes das vidas acabarem. Recarregue suas 3 vidas e tente de novo!';
      iconeCardMotivacional = Icons.favorite_rounded;
      corIconeCardMotivacional = _errorRed;
    } else if (ehVitoria) {
      tituloResultado = 'Desafio concluído!';
      subtituloResultado = 'Você dominou a lógica de';
      tituloCardMotivacional = 'Primeiro Passo Lógico';
      subtituloCardMotivacional = 'Concluiu seu primeiro desafio Bronze';
      iconeCardMotivacional = Icons.star_rounded;
      corIconeCardMotivacional = _accentOrange;
    } else {
      tituloResultado = 'Quase lá! Continue firme';
      subtituloResultado = 'Você deu passos importantes na lógica de';
      tituloCardMotivacional = 'Raciocínio em Construção';
      subtituloCardMotivacional =
          'Revise as dicas de cada etapa e tente superar sua marca de $porcentagem%!';
      iconeCardMotivacional = Icons.bolt_rounded;
      corIconeCardMotivacional = _primaryBlue;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
      child: Column(
        children: [
          // Tag especial quando o quiz encerra por falta de vidas ("morreu")
          if (_morreuSemVidas) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: _errorRedBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.heart_broken_rounded,
                    color: _errorRed,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '0/3 VIDAS • TENTATIVA INTERROMPIDA',
                    style: GoogleFonts.poppins(
                      color: _errorRed,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ] else
            const SizedBox(height: 12),

          // 1. Ilustração do Robô: Vitória (> 50%) OU Pose Neutra Motivacional (<= 50% / Sem Vidas)
          _ResultRobotHero(isVictory: ehVitoria),
          const SizedBox(height: 22),

          // 2. Título e nome do problema
          Text(
            tituloResultado,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              color: _textDark,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtituloResultado,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(color: _textMuted, fontSize: 13.5),
          ),
          const SizedBox(height: 2),
          Text(
            widget.problemTitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              color: _primaryBlue,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 24),

          // 3. Trio de Cards de Estatísticas (XP GANHO | ACERTOS | OFENSIVA)
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  backgroundColor: _softBlueBg,
                  label: 'XP GANHO',
                  labelColor: _textMuted,
                  value: '+$xpGanho',
                  valueColor: _primaryBlue,
                  sublabel: 'pontos',
                  sublabelColor: const Color(0xFF3B82F6),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatCard(
                  backgroundColor: ehVitoria
                      ? _successGreenBg
                      : const Color(0xFFF1F5F9),
                  label: 'ACERTOS',
                  labelColor: ehVitoria ? const Color(0xFF15803D) : _textMuted,
                  value: '$porcentagem%',
                  valueColor: ehVitoria ? _successGreen : _textDark,
                  sublabel: '$acertos de $total',
                  sublabelColor: ehVitoria ? _successGreen : _textMuted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatCard(
                  backgroundColor: _softOrangeBg,
                  label: 'OFENSIVA',
                  labelColor: const Color(0xFF9A3412),
                  value: '6 dias',
                  valueColor: _accentOrange,
                  sublabel: 'seguidos',
                  sublabelColor: const Color(0xFFEA580C),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 4. Card de Conquista / Mensagem Motivacional Personalizada
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderLight, width: 1.5),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: corIconeCardMotivacional,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      iconeCardMotivacional,
                      color: corIconeCardMotivacional,
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tituloCardMotivacional,
                        style: GoogleFonts.poppins(
                          color: _textDark,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtituloCardMotivacional,
                        style: GoogleFonts.inter(
                          color: _textMuted,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Status discreto de sincronização com o Supabase
          const SizedBox(height: 12),
          if (_salvando)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _primaryBlue,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Salvando progresso...',
                  style: GoogleFonts.inter(color: _textMuted, fontSize: 12),
                ),
              ],
            )
          else if (_mensagemSalvamento != null)
            Text(
              _mensagemSalvamento!,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: _salvouComSucesso ? _successGreen : _textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),

          const SizedBox(height: 24),

          // 5. Botões de Ação:
          // Se perdeu por falta de vidas (ou fez <= 50%), o botão principal convida a tentar novamente com 3 vidas;
          // Se foi vitória (> 50%), o botão principal avança para o "Próximo problema".
          if (!ehVitoria) ...[
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _salvando ? null : _refazer,
                icon: const Icon(Icons.favorite_rounded, size: 18),
                label: Text(
                  'Tentar novamente (3 vidas)',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _softBlueBg,
                  foregroundColor: _primaryBlue,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () =>
                    Navigator.of(context).popUntil(voltarParaTrilhaOuInicio),
                child: Text(
                  'Voltar para o início',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _buscandoProximo ? null : _irParaProximoProblema,
              child: Text(
                'Ir para o próximo problema',
                style: GoogleFonts.inter(
                  color: _textMuted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ] else ...[
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _buscandoProximo ? null : _irParaProximoProblema,
                child: _buscandoProximo
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Próximo problema',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _softBlueBg,
                  foregroundColor: _primaryBlue,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () =>
                    Navigator.of(context).popUntil(voltarParaTrilhaOuInicio),
                child: Text(
                  'Voltar para o início',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _salvando ? null : _refazer,
              icon: const Icon(
                Icons.refresh_rounded,
                size: 16,
                color: _textMuted,
              ),
              label: Text(
                'Refazer este desafio',
                style: GoogleFonts.inter(
                  color: _textMuted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required Color backgroundColor,
    required String label,
    required Color labelColor,
    required String value,
    required Color valueColor,
    required String sublabel,
    required Color sublabelColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              color: labelColor,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.poppins(
              color: valueColor,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sublabel,
            style: GoogleFonts.inter(
              color: sublabelColor,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Ilustrações Vetoriais Animadas do Mascote Robô no Quiz ----------

enum _RobotMood { waiting, happy, sad }

/// Ícone vetorial animado da cabeça do robô PAPA:
/// - `waiting`: flutua sutilmente, pisca os olhos, olha para os lados esperando a resposta.
/// - `happy`: olhinhos felizes (^ ^), sorriso aberto e balanço comemorativo.
/// - `sad`: expressão triste/empática com leve balanço de cabeça.
class _QuizRobotHeadIcon extends StatefulWidget {
  final _RobotMood mood;
  final double size;

  const _QuizRobotHeadIcon({
    required this.mood,
    this.size = 40,
  });

  @override
  State<_QuizRobotHeadIcon> createState() => _QuizRobotHeadIconState();
}

class _QuizRobotHeadIconState extends State<_QuizRobotHeadIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Calcula o fator de abertura dos olhos (piscada dupla natural durante a espera)
  double _computeEyeOpenFactor(double t) {
    if (t >= 0.08 && t <= 0.14) {
      final local = (t - 0.08) / 0.06;
      final closeAmount = 1.0 - (2.0 * local - 1.0).abs();
      return 1.0 - 0.90 * closeAmount;
    }
    if (t >= 0.18 && t <= 0.24) {
      final local = (t - 0.18) / 0.06;
      final closeAmount = 1.0 - (2.0 * local - 1.0).abs();
      return 1.0 - 0.90 * closeAmount;
    }
    return 1.0;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;

        final double floatY;
        final double headTilt;
        final double eyeGlanceX;

        switch (widget.mood) {
          case _RobotMood.waiting:
            floatY = math.sin(t * math.pi * 2) * 1.4;
            headTilt = math.sin(t * math.pi * 2) * 0.045;
            eyeGlanceX = math.sin(t * math.pi * 2) * 0.025;
          case _RobotMood.happy:
            floatY = -math.sin(t * math.pi * 4).abs() * 2.0;
            headTilt = math.sin(t * math.pi * 4) * 0.06;
            eyeGlanceX = 0.0;
          case _RobotMood.sad:
            floatY = math.sin(t * math.pi * 2) * 0.8 + 1.0;
            headTilt = math.sin(t * math.pi * 4) * 0.05;
            eyeGlanceX = 0.0;
        }

        return Transform.translate(
          offset: Offset(0, floatY),
          child: Transform.rotate(
            angle: headTilt,
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: CustomPaint(
                painter: _QuizRobotHeadPainter(
                  mood: widget.mood,
                  eyeOpenFactor: _computeEyeOpenFactor(t),
                  eyeGlanceX: eyeGlanceX,
                  antennaPulse: (math.sin(t * math.pi * 4) + 1) / 2,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _QuizRobotHeadPainter extends CustomPainter {
  final _RobotMood mood;
  final double eyeOpenFactor;
  final double eyeGlanceX;
  final double antennaPulse;

  const _QuizRobotHeadPainter({
    required this.mood,
    required this.eyeOpenFactor,
    required this.eyeGlanceX,
    required this.antennaPulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const Color robotBlue = Color(0xFF0052FF);
    const Color darkNavy = Color(0xFF131B2E);
    const Color accentOrange = Color(0xFFFF4D00);
    const Color eyeWhite = Color(0xFFEEF3FF);

    final double w = size.width;
    final double h = size.height;
    final double cx = w * 0.5;

    final Paint bluePaint = Paint()..color = robotBlue;
    final Paint darkPaint = Paint()..color = darkNavy;
    final Paint orangePaint = Paint()..color = accentOrange;

    // 1. Antena e bolinha laranja no topo
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.20),
          width: w * 0.055,
          height: h * 0.16,
        ),
        const Radius.circular(2),
      ),
      darkPaint,
    );
    if (mood != _RobotMood.sad) {
      canvas.drawCircle(
        Offset(cx, h * 0.10),
        w * (0.085 + 0.025 * antennaPulse),
        Paint()..color = accentOrange.withValues(alpha: 0.25 * antennaPulse),
      );
    }
    canvas.drawCircle(Offset(cx, h * 0.10), w * 0.075, orangePaint);

    // 2. Orelhinhas laterais
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.10, h * 0.60),
          width: w * 0.08,
          height: h * 0.24,
        ),
        Radius.circular(w * 0.04),
      ),
      bluePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.90, h * 0.60),
          width: w * 0.08,
          height: h * 0.24,
        ),
        Radius.circular(w * 0.04),
      ),
      bluePaint,
    );

    // 3. Cabeça azul
    final RRect headRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.60),
        width: w * 0.74,
        height: h * 0.64,
      ),
      Radius.circular(w * 0.20),
    );
    canvas.drawRRect(headRRect, bluePaint);

    // 4. Visor escuro
    final RRect visorRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.58),
        width: w * 0.56,
        height: h * 0.36,
      ),
      Radius.circular(w * 0.12),
    );
    canvas.drawRRect(visorRRect, darkPaint);

    // 5. Olhos e boca de acordo com o humor (waiting, happy ou sad)
    final double leftEyeX = cx - w * 0.13 + w * eyeGlanceX;
    final double rightEyeX = cx + w * 0.13 + w * eyeGlanceX;
    final double eyeY = h * 0.56;

    if (mood == _RobotMood.waiting) {
      final double eyeWidth = w * 0.095;
      final double eyeHeight = (h * 0.11 * eyeOpenFactor).clamp(1.6, h * 0.12);

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(leftEyeX, eyeY),
            width: eyeWidth,
            height: eyeHeight,
          ),
          Radius.circular(eyeWidth * 0.5),
        ),
        Paint()..color = eyeWhite,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(rightEyeX, eyeY),
            width: eyeWidth,
            height: eyeHeight,
          ),
          Radius.circular(eyeWidth * 0.5),
        ),
        Paint()..color = eyeWhite,
      );

      final Paint waitingSmilePaint = Paint()
        ..color = accentOrange
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.042
        ..strokeCap = StrokeCap.round;
      final Path waitingSmile = Path()
        ..moveTo(cx - w * 0.07, h * 0.66)
        ..quadraticBezierTo(cx, h * 0.70, cx + w * 0.07, h * 0.66);
      canvas.drawPath(waitingSmile, waitingSmilePaint);
    } else if (mood == _RobotMood.happy) {
      final Paint eyeStroke = Paint()
        ..color = eyeWhite
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.048
        ..strokeCap = StrokeCap.round;

      final Path leftArc = Path()
        ..moveTo(leftEyeX - w * 0.06, eyeY + h * 0.02)
        ..quadraticBezierTo(
          leftEyeX,
          eyeY - h * 0.07,
          leftEyeX + w * 0.06,
          eyeY + h * 0.02,
        );
      final Path rightArc = Path()
        ..moveTo(rightEyeX - w * 0.06, eyeY + h * 0.02)
        ..quadraticBezierTo(
          rightEyeX,
          eyeY - h * 0.07,
          rightEyeX + w * 0.06,
          eyeY + h * 0.02,
        );
      canvas.drawPath(leftArc, eyeStroke);
      canvas.drawPath(rightArc, eyeStroke);

      final Paint smilePaint = Paint()
        ..color = accentOrange
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.046
        ..strokeCap = StrokeCap.round;
      final Path smile = Path()
        ..moveTo(cx - w * 0.095, h * 0.65)
        ..quadraticBezierTo(cx, h * 0.73, cx + w * 0.095, h * 0.65);
      canvas.drawPath(smile, smilePaint);
    } else {
      final double eyeWidth = w * 0.09;
      final double eyeHeight = (h * 0.095 * eyeOpenFactor).clamp(1.6, h * 0.11);

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(leftEyeX, eyeY + h * 0.01),
            width: eyeWidth,
            height: eyeHeight,
          ),
          Radius.circular(eyeWidth * 0.5),
        ),
        Paint()..color = eyeWhite,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(rightEyeX, eyeY + h * 0.01),
            width: eyeWidth,
            height: eyeHeight,
          ),
          Radius.circular(eyeWidth * 0.5),
        ),
        Paint()..color = eyeWhite,
      );

      final Paint sadMouth = Paint()
        ..color = accentOrange
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.042
        ..strokeCap = StrokeCap.round;
      final Path mouth = Path()
        ..moveTo(cx - w * 0.075, h * 0.69)
        ..quadraticBezierTo(cx, h * 0.63, cx + w * 0.075, h * 0.69);
      canvas.drawPath(mouth, sadMouth);
    }
  }

  @override
  bool shouldRepaint(covariant _QuizRobotHeadPainter oldDelegate) =>
      oldDelegate.mood != mood ||
      oldDelegate.eyeOpenFactor != eyeOpenFactor ||
      oldDelegate.eyeGlanceX != eyeGlanceX ||
      oldDelegate.antennaPulse != antennaPulse;
}

/// Ilustração animada do Robô PAPA na tela de Resultado (Tela 4):
/// - `isVictory == true` (acima de 50% de acertos): Comemoração de vitória com os dois braços
///   erguidos, olhinhos felizes (^ ^), pulinhos e confetes coloridos!
/// - `isVictory == false` (50% ou menos, ou quando perde todas as vidas): Pose neutra mas
///   motivacional, piscando os olhos com expressão amigável e acenando com uma mão para incentivar!
class _ResultRobotHero extends StatefulWidget {
  final bool isVictory;

  const _ResultRobotHero({required this.isVictory});

  @override
  State<_ResultRobotHero> createState() => _ResultRobotHeroState();
}

class _ResultRobotHeroState extends State<_ResultRobotHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _computeEyeOpenFactor(double t) {
    if (t >= 0.10 && t <= 0.16) {
      final local = (t - 0.10) / 0.06;
      final closeAmount = 1.0 - (2.0 * local - 1.0).abs();
      return 1.0 - 0.88 * closeAmount;
    }
    if (t >= 0.20 && t <= 0.26) {
      final local = (t - 0.20) / 0.06;
      final closeAmount = 1.0 - (2.0 * local - 1.0).abs();
      return 1.0 - 0.88 * closeAmount;
    }
    return 1.0;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final bounce = widget.isVictory
            ? math.sin(t * math.pi * 2) * 3.5
            : math.sin(t * math.pi * 2) * 1.8;
        final armWave = math.sin(t * math.pi * 4) * 0.12;

        return SizedBox(
          width: 170,
          height: 170,
          child: CustomPaint(
            painter: _ResultRobotPainter(
              isVictory: widget.isVictory,
              bounce: bounce,
              armWave: armWave,
              phase: t,
              eyeOpenFactor: _computeEyeOpenFactor(t),
            ),
          ),
        );
      },
    );
  }
}

class _ResultRobotPainter extends CustomPainter {
  final bool isVictory;
  final double bounce;
  final double armWave;
  final double phase;
  final double eyeOpenFactor;

  const _ResultRobotPainter({
    required this.isVictory,
    required this.bounce,
    required this.armWave,
    required this.phase,
    required this.eyeOpenFactor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const Color softCircleBg = Color(0xFFEEF3FF);
    const Color robotBlue = Color(0xFF0052FF);
    const Color darkNavy = Color(0xFF131B2E);
    const Color accentOrange = Color(0xFFFF4D00);
    const Color eyeWhite = Color(0xFFEEF3FF);
    const Color confettiYellow = Color(0xFFFACC15);

    final double w = size.width;
    final double h = size.height;
    final double cx = w * 0.5;
    final double cy = h * 0.52;

    // 1. Círculo azul-claro de fundo
    canvas.drawCircle(
      Offset(cx, cy),
      w * 0.42,
      Paint()..color = softCircleBg,
    );

    final double floatParticle = math.sin(phase * math.pi * 2) * 2.5;

    if (isVictory) {
      // 2A. Confetes de Vitória ao redor (acima de 50%)
      _drawRotatedSquare(
        canvas,
        center: Offset(w * 0.16, h * 0.24 + floatParticle),
        size: 7.5,
        angle: 0.35,
        color: accentOrange,
      );
      canvas.drawCircle(
        Offset(w * 0.82, h * 0.22 - floatParticle),
        4.0,
        Paint()..color = robotBlue,
      );
      canvas.drawCircle(
        Offset(w * 0.20, h * 0.66 - floatParticle),
        4.5,
        Paint()..color = confettiYellow,
      );
      _drawRotatedSquare(
        canvas,
        center: Offset(w * 0.80, h * 0.68 + floatParticle),
        size: 7.5,
        angle: 0.78,
        color: accentOrange,
      );
      _drawRotatedSquare(
        canvas,
        center: Offset(w * 0.86, h * 0.44 + floatParticle * 0.6),
        size: 6.0,
        angle: 0.25,
        color: robotBlue,
      );
    } else {
      // 2B. Brilhos suaves motivacionais (50% ou menos / sem vidas)
      canvas.drawCircle(
        Offset(w * 0.19, h * 0.30 + floatParticle * 0.7),
        3.5,
        Paint()..color = robotBlue.withValues(alpha: 0.45),
      );
      canvas.drawCircle(
        Offset(w * 0.81, h * 0.26 - floatParticle * 0.7),
        4.0,
        Paint()..color = accentOrange.withValues(alpha: 0.55),
      );
      canvas.drawCircle(
        Offset(w * 0.83, h * 0.62 + floatParticle * 0.5),
        3.0,
        Paint()..color = robotBlue.withValues(alpha: 0.35),
      );
    }

    canvas.save();
    canvas.translate(0, bounce);

    final Paint bluePaint = Paint()..color = robotBlue;
    final Paint darkPaint = Paint()..color = darkNavy;
    final Paint orangePaint = Paint()..color = accentOrange;

    final Paint armStroke = Paint()
      ..color = robotBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.055
      ..strokeCap = StrokeCap.round;

    // 3. Posição dos braços:
    if (isVictory) {
      // Vitória: ambos os braços erguidos vibrando!
      final Path leftArm = Path()
        ..moveTo(cx - w * 0.15, h * 0.56)
        ..quadraticBezierTo(
          cx - w * 0.28,
          h * 0.48,
          cx - w * 0.24,
          h * 0.35 + armWave * 18,
        );
      final Path rightArm = Path()
        ..moveTo(cx + w * 0.15, h * 0.56)
        ..quadraticBezierTo(
          cx + w * 0.28,
          h * 0.48,
          cx + w * 0.24,
          h * 0.35 - armWave * 18,
        );
      canvas.drawPath(leftArm, armStroke);
      canvas.drawPath(rightArm, armStroke);
    } else {
      // Pose neutra mas motivacional: braço esquerdo relaxado ao lado do corpo
      // e braço direito acenando num gesto amigável de incentivo ("vamos lá!")
      final Path leftArmCalm = Path()
        ..moveTo(cx - w * 0.15, h * 0.55)
        ..quadraticBezierTo(
          cx - w * 0.22,
          h * 0.62,
          cx - w * 0.19,
          h * 0.70,
        );
      final Path rightArmEncouraging = Path()
        ..moveTo(cx + w * 0.15, h * 0.56)
        ..quadraticBezierTo(
          cx + w * 0.27,
          h * 0.52,
          cx + w * 0.24 + armWave * 12,
          h * 0.41,
        );
      canvas.drawPath(leftArmCalm, armStroke);
      canvas.drawPath(rightArmEncouraging, armStroke);
    }

    // 4. Perninhas
    final Paint legStroke = Paint()
      ..color = robotBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.052
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(cx - w * 0.08, h * 0.73),
      Offset(cx - w * 0.08, h * 0.82),
      legStroke,
    );
    canvas.drawLine(
      Offset(cx + w * 0.08, h * 0.73),
      Offset(cx + w * 0.08, h * 0.82),
      legStroke,
    );

    // 5. Corpo escuro arredondado com núcleo laranja
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.62),
          width: w * 0.30,
          height: h * 0.25,
        ),
        Radius.circular(w * 0.08),
      ),
      darkPaint,
    );
    canvas.drawCircle(Offset(cx, h * 0.62), w * 0.068, orangePaint);

    // 6. Antena e bolinha laranja no topo
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.20),
          width: w * 0.024,
          height: h * 0.08,
        ),
        const Radius.circular(2),
      ),
      darkPaint,
    );
    canvas.drawCircle(Offset(cx, h * 0.15), w * 0.036, orangePaint);

    // 7. Orelhinhas e cabeça azul
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx - w * 0.19, h * 0.36),
          width: w * 0.04,
          height: h * 0.10,
        ),
        Radius.circular(w * 0.02),
      ),
      bluePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + w * 0.19, h * 0.36),
          width: w * 0.04,
          height: h * 0.10,
        ),
        Radius.circular(w * 0.02),
      ),
      bluePaint,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.36),
          width: w * 0.34,
          height: h * 0.24,
        ),
        Radius.circular(w * 0.09),
      ),
      bluePaint,
    );

    // 8. Visor e expressão facial (Vitória vs Neutra/Motivacional)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.355),
          width: w * 0.26,
          height: h * 0.145,
        ),
        Radius.circular(w * 0.05),
      ),
      darkPaint,
    );

    final double leftX = cx - w * 0.06;
    final double rightX = cx + w * 0.06;
    final double eyeY = h * 0.345;

    if (isVictory) {
      // Olhinhos em arco (^ ^) de comemoração e sorriso aberto
      final Paint eyeStroke = Paint()
        ..color = eyeWhite
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.022
        ..strokeCap = StrokeCap.round;

      final Path leftEye = Path()
        ..moveTo(leftX - w * 0.028, eyeY + h * 0.01)
        ..quadraticBezierTo(
          leftX,
          eyeY - h * 0.03,
          leftX + w * 0.028,
          eyeY + h * 0.01,
        );
      final Path rightEye = Path()
        ..moveTo(rightX - w * 0.028, eyeY + h * 0.01)
        ..quadraticBezierTo(
          rightX,
          eyeY - h * 0.03,
          rightX + w * 0.028,
          eyeY + h * 0.01,
        );
      canvas.drawPath(leftEye, eyeStroke);
      canvas.drawPath(rightEye, eyeStroke);

      final Paint smilePaint = Paint()
        ..color = accentOrange
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.022
        ..strokeCap = StrokeCap.round;
      final Path smile = Path()
        ..moveTo(cx - w * 0.045, h * 0.385)
        ..quadraticBezierTo(cx, h * 0.42, cx + w * 0.045, h * 0.385);
      canvas.drawPath(smile, smilePaint);
    } else {
      // Olhinhos serenos piscando e sorriso leve de encorajamento
      final double eyeW = w * 0.042;
      final double eyeH = (h * 0.048 * eyeOpenFactor).clamp(1.5, h * 0.052);

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(leftX, eyeY),
            width: eyeW,
            height: eyeH,
          ),
          Radius.circular(eyeW * 0.5),
        ),
        Paint()..color = eyeWhite,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(rightX, eyeY),
            width: eyeW,
            height: eyeH,
          ),
          Radius.circular(eyeW * 0.5),
        ),
        Paint()..color = eyeWhite,
      );

      final Paint calmSmilePaint = Paint()
        ..color = accentOrange
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.020
        ..strokeCap = StrokeCap.round;
      final Path calmSmile = Path()
        ..moveTo(cx - w * 0.036, h * 0.39)
        ..quadraticBezierTo(cx, h * 0.408, cx + w * 0.036, h * 0.39);
      canvas.drawPath(calmSmile, calmSmilePaint);
    }

    canvas.restore();
  }

  void _drawRotatedSquare(
    Canvas canvas, {
    required Offset center,
    required double size,
    required double angle,
    required Color color,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: size, height: size),
        const Radius.circular(2),
      ),
      Paint()..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ResultRobotPainter oldDelegate) =>
      oldDelegate.isVictory != isVictory ||
      oldDelegate.bounce != bounce ||
      oldDelegate.armWave != armWave ||
      oldDelegate.phase != phase ||
      oldDelegate.eyeOpenFactor != eyeOpenFactor;
}
