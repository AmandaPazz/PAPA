import 'package:flutter/material.dart';

import '../components/quiz_problem_text.dart';
import '../models/question.dart';
import '../services/quiz_service.dart';

/// Tela do quiz de um problema: uma pergunta por vez e, no fim, o resultado.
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

  // Rolagem da pergunta, usada para mostrar a dica inteira e voltar depois
  final ScrollController _rolagem = ScrollController();
  final GlobalKey _chaveDica = GlobalKey();
  double? _posicaoAntesDaDica;

  // Respostas dadas e tempo gasto na tentativa
  final List<RespostaPergunta> _respostas = [];
  final Stopwatch _cronometro = Stopwatch();

  // Estado da tela de resultado
  bool _terminou = false;
  bool _salvando = false;
  bool _salvouComSucesso = false;
  String? _mensagemSalvamento;

  static const _letras = ['A', 'B', 'C', 'D'];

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
    final abrindo = !_mostrarDica;
    if (abrindo && _rolagem.hasClients) _posicaoAntesDaDica = _rolagem.offset;
    setState(() => _mostrarDica = abrindo);

    const duracao = Duration(milliseconds: 300);
    if (abrindo) {
      // Espera o balão entrar no layout para saber onde ele termina
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final contexto = _chaveDica.currentContext;
        if (contexto == null || !contexto.mounted) return;
        // Se a dica não cabe na tela, mostra o começo dela (botão no topo)
        // em vez do fim, para o aluno ler de cima e rolar o resto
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

  // Sair no meio da tentativa perde o progresso: pede confirmação
  Future<void> _confirmarSaida() async {
    final sair = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        content: const Text(
          'Sair do quiz? Seu progresso nessa tentativa vai ser perdido.',
          style: TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );
    if (sair == true && mounted) Navigator.of(context).pop();
  }

  // 2. Registra a resposta escolhida e mostra o feedback
  void _confirmar(Question pergunta) {
    final escolha = _selecionada;
    if (escolha == null) return;

    setState(() {
      _confirmada = true;
      _respostas.add(
        RespostaPergunta(
          questionId: pergunta.id,
          selectedOption: escolha,
          isCorrect: escolha == pergunta.correct,
        ),
      );
    });
  }

  // 3. Avança para a próxima pergunta ou encerra o quiz
  void _proxima(List<Question> perguntas) {
    if (_indiceAtual >= perguntas.length - 1) {
      _finalizar();
      return;
    }
    setState(() {
      _indiceAtual++;
      _selecionada = null;
      _confirmada = false;
      _mostrarDica = false;
      _posicaoAntesDaDica = null;
    });
  }

  // 4. Mostra o resultado e tenta salvar a tentativa no banco
  Future<void> _finalizar() async {
    _cronometro.stop();
    setState(() {
      _terminou = true;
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
      );
      sucesso = true;
      mensagem =
          'Tentativa ${resultado.attemptNumber} salva. '
          'Melhor nota: ${resultado.bestScore.toStringAsFixed(0)}%';
    } on SemUsuarioException {
      mensagem = 'Você não está logado: o resultado não foi salvo.';
    } catch (erro) {
      mensagem = 'Não foi possível salvar o resultado:\n$erro';
    }

    // A tela pode ter sido fechada enquanto salvava
    if (!mounted) return;
    setState(() {
      _salvando = false;
      _salvouComSucesso = sucesso;
      _mensagemSalvamento = mensagem;
    });
  }

  // 5. Recomeça o quiz do zero, reaproveitando as perguntas já carregadas
  void _refazer() {
    setState(() {
      _indiceAtual = 0;
      _selecionada = null;
      _confirmada = false;
      _mostrarDica = false;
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

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Livre para voltar antes da 1ª resposta confirmada e no resultado
      canPop: _respostas.isEmpty || _terminou,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) _confirmarSaida();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: Text(widget.problemTitle),
          backgroundColor: Colors.grey[900],
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              icon: const Icon(Icons.article_outlined),
              tooltip: 'Ver problema',
              onPressed: _abrirProblema,
            ),
          ],
        ),
        body: SafeArea(
          child: FutureBuilder<List<Question>>(
            future: _perguntasFuture,
            builder: (context, snapshot) {
              // Estado A: Carregando
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                );
              }

              // Estado B: Erro ao buscar as perguntas
              if (snapshot.hasError) {
                return _mensagemCentral(
                  'Erro ao carregar as perguntas:\n${snapshot.error}',
                  cor: Colors.redAccent,
                  acao: TextButton(
                    onPressed: () => setState(() {
                      _perguntasFuture = _carregarPerguntas();
                    }),
                    child: const Text('Tentar novamente'),
                  ),
                );
              }

              final perguntas = snapshot.data ?? [];

              // Estado C: Problema sem perguntas cadastradas
              if (perguntas.isEmpty) {
                return _mensagemCentral(
                  'Este problema ainda não tem perguntas.',
                );
              }

              // Estado D: Quiz em andamento ou resultado
              return _terminou
                  ? _buildResultado(perguntas.length)
                  : _buildPergunta(perguntas);
            },
          ),
        ),
      ),
    );
  }

  Widget _mensagemCentral(String texto, {Color? cor, Widget? acao}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(color: cor ?? Colors.white, fontSize: 16),
            ),
            if (acao != null) ...[const SizedBox(height: 12), acao],
          ],
        ),
      ),
    );
  }

  // ---------- Pergunta ----------

  Widget _buildPergunta(List<Question> perguntas) {
    final pergunta = perguntas[_indiceAtual];
    final total = perguntas.length;
    final ehUltima = _indiceAtual == total - 1;

    return Column(
      children: [
        // Barra de progresso
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pergunta ${_indiceAtual + 1} de $total',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  // Mostra a pergunta atual: pergunta 1 de 3 = 1/3 preenchido
                  value: (_indiceAtual + 1) / total,
                  minHeight: 8,
                  backgroundColor: Colors.grey[800],
                  color: Colors.greenAccent,
                ),
              ),
            ],
          ),
        ),

        // Enunciado, alternativas, dica e feedback
        Expanded(
          child: SingleChildScrollView(
            controller: _rolagem,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  pergunta.statement,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < pergunta.alternatives.length; i++)
                  _buildAlternativa(pergunta, i, _ordens[_indiceAtual][i]),
                if (!_confirmada && pergunta.temDica) _buildDica(pergunta),
                if (_confirmada) _buildFeedback(pergunta),
              ],
            ),
          ),
        ),

        // Botão principal: Confirmar, depois Próxima / Ver resultado
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.greenAccent,
                foregroundColor: Colors.black,
                disabledBackgroundColor: Colors.grey[800],
                disabledForegroundColor: Colors.white38,
              ),
              onPressed: !_confirmada
                  ? (_selecionada == null ? null : () => _confirmar(pergunta))
                  : () => _proxima(perguntas),
              child: Text(
                !_confirmada
                    ? 'Confirmar'
                    : (ehUltima ? 'Ver resultado' : 'Próxima'),
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// [posicao] é a ordem na tela (define a letra); [indice] é o índice
  /// original da alternativa (usado para correção e para salvar).
  Widget _buildAlternativa(Question pergunta, int posicao, int indice) {
    final selecionada = _selecionada == indice;
    final correta = pergunta.correct == indice;

    // Cores: antes de confirmar destaca a escolha; depois, certo e errado
    Color fundo = Colors.grey[850]!;
    Color borda = Colors.transparent;
    IconData? icone;
    Color corIcone = Colors.white;

    if (!_confirmada) {
      if (selecionada) borda = Colors.lightBlueAccent;
    } else if (correta) {
      fundo = Colors.green.withValues(alpha: 0.25);
      borda = Colors.greenAccent;
      icone = Icons.check_circle;
      corIcone = Colors.greenAccent;
    } else if (selecionada) {
      fundo = Colors.red.withValues(alpha: 0.25);
      borda = Colors.redAccent;
      icone = Icons.cancel;
      corIcone = Colors.redAccent;
    }

    final letra = posicao < _letras.length
        ? _letras[posicao]
        : '${posicao + 1}';

    final formato = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: borda, width: 2),
    );

    return Card(
      color: fundo,
      margin: const EdgeInsets.only(bottom: 10),
      shape: formato,
      // Recorta o efeito de hover/clique no mesmo arredondamento do card
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        shape: formato,
        // Hover suave; o foco não deixa destaque preso (só a borda da
        // alternativa selecionada indica a escolha)
        hoverColor: Colors.white.withValues(alpha: 0.06),
        focusColor: Colors.transparent,
        splashColor: Colors.white.withValues(alpha: 0.08),
        onTap: _confirmada ? null : () => setState(() => _selecionada = indice),
        leading: CircleAvatar(
          radius: 14,
          backgroundColor: selecionada && !_confirmada
              ? Colors.lightBlueAccent
              : Colors.grey[700],
          foregroundColor: Colors.black,
          child: Text(letra, style: const TextStyle(fontSize: 13)),
        ),
        title: Text(
          pergunta.alternatives[indice],
          style: const TextStyle(color: Colors.white),
        ),
        trailing: icone == null ? null : Icon(icone, color: corIcone),
      ),
    );
  }

  Widget _buildDica(Question pergunta) {
    final amareloSuave = Colors.amber[200]!;
    final corBalao = Colors.amber.withValues(alpha: 0.08);

    return Padding(
      // A chave fica fora da animação do balão, então o fim desta área é o
      // fim real do balão, sem o deslize da entrada atrapalhar a rolagem
      key: _chaveDica,
      padding: const EdgeInsets.only(top: 4),
      // Alinha à esquerda para o botão e o balão não esticarem
      child: Align(
        alignment: Alignment.topLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Botão compacto em formato de pílula
            Material(
              color: Colors.amber.withValues(alpha: 0.10),
              shape: const StadiumBorder(),
              // Recorta o hover e o toque no formato da pílula
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _alternarDica,
                customBorder: const StadiumBorder(),
                hoverColor: Colors.amber.withValues(alpha: 0.08),
                splashColor: Colors.amber.withValues(alpha: 0.14),
                highlightColor: Colors.transparent,
                focusColor: Colors.transparent,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Lâmpada com brilho animado quando a dica está aberta
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeInOut,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.amber.withValues(
                                alpha: _mostrarDica ? 0.45 : 0,
                              ),
                              blurRadius: 12,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: Icon(
                          _mostrarDica
                              ? Icons.lightbulb
                              : Icons.lightbulb_outline,
                          color: amareloSuave,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _mostrarDica ? 'Esconder dica' : 'Dica',
                        style: TextStyle(
                          color: amareloSuave,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Balão da dica: entra com fade e leve deslize para baixo
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              layoutBuilder: (atual, anteriores) => Stack(
                alignment: Alignment.topLeft,
                children: [...anteriores, ?atual],
              ),
              transitionBuilder: (child, animacao) => FadeTransition(
                opacity: animacao,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, -0.08),
                    end: Offset.zero,
                  ).animate(animacao),
                  child: child,
                ),
              ),
              child: _mostrarDica
                  ? Padding(
                      key: ValueKey('dica-${pergunta.id}'),
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Pontinha do balão, apontando para o botão
                          Padding(
                            padding: const EdgeInsets.only(left: 18),
                            child: CustomPaint(
                              size: const Size(16, 8),
                              painter: _PontaBalaoPainter(corBalao),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: corBalao,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              pergunta.hint!,
                              style: const TextStyle(
                                color: Colors.white70,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(key: ValueKey('sem-dica')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedback(Question pergunta) {
    final acertou = _selecionada == pergunta.correct;
    final cor = acertou ? Colors.greenAccent : Colors.redAccent;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(acertou ? Icons.check_circle : Icons.cancel, color: cor),
              const SizedBox(width: 8),
              Text(
                acertou ? 'Você acertou!' : 'Resposta incorreta',
                style: TextStyle(
                  color: cor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            pergunta.explanation,
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  // ---------- Resultado ----------

  Widget _buildResultado(int total) {
    final acertos = _respostas.where((r) => r.isCorrect).length;
    final porcentagem = total == 0 ? 0 : (acertos / total * 100).round();

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events, color: Colors.amber, size: 64),
            const SizedBox(height: 16),
            const Text(
              'Resultado',
              style: TextStyle(color: Colors.white70, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              '$porcentagem%',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 48,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '$acertos de $total acertos',
              style: const TextStyle(color: Colors.white, fontSize: 18),
            ),
            const SizedBox(height: 24),

            // Situação do salvamento no banco
            if (_salvando)
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(width: 10),
                  Text('Salvando...', style: TextStyle(color: Colors.white70)),
                ],
              )
            else if (_mensagemSalvamento != null)
              Text(
                _mensagemSalvamento!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _salvouComSucesso
                      ? Colors.greenAccent
                      : Colors.orangeAccent,
                ),
              ),
            const SizedBox(height: 32),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Voltar'),
                ),
                const SizedBox(width: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.greenAccent,
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: Colors.grey[800],
                    disabledForegroundColor: Colors.white38,
                    textStyle: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  // Evita começar outra tentativa enquanto esta é salva
                  onPressed: _salvando ? null : _refazer,
                  // Cor fixa no texto para garantir contraste no fundo verde
                  child: Text(
                    'Refazer',
                    style: TextStyle(
                      color: _salvando ? Colors.white38 : Colors.black,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Desenha a pontinha do balão da dica: um triângulo pequeno apontando
/// para cima, na mesma cor do balão.
class _PontaBalaoPainter extends CustomPainter {
  final Color cor;

  const _PontaBalaoPainter(this.cor);

  @override
  void paint(Canvas canvas, Size size) {
    final caminho = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(caminho, Paint()..color = cor);
  }

  @override
  bool shouldRepaint(_PontaBalaoPainter antigo) => antigo.cor != cor;
}
