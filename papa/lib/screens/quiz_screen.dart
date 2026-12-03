import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../components/quiz_problem_text.dart';
import '../models/question.dart';
import '../services/device_feedback_service.dart';
import '../services/quiz_service.dart';
import 'problem_detail_screen.dart';
import 'trail_screen.dart' show popToTrailOrHome;

/// Problem quiz screen: presents one question at a time followed by a result
/// summary, featuring life-based gamification and an animated robot mascot.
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
  late Future<List<Question>> _questionsFuture;

  // Full problem statement fetched once on demand (null = retry next time)
  Future<String>? _summaryFuture;

  // Shuffled option order per question:
  // _optionOrders[questionIndex][displayPosition] = original option index
  List<List<int>> _optionOrders = [];

  // Current question state
  int _currentIndex = 0;

  /// Original index of the selected alternative (not its shuffled display position).
  int? _selectedOption;
  bool _isConfirmed = false;
  bool _showHint = false;

  // Gamification: 3-lives system and 1 retry allowance per question
  static const int _maxLives = 3;
  int _lives = _maxLives;
  bool _usedSecondChance = false;
  bool _answerRevealed = false;
  bool _outOfLives = false;
  final Set<int> _wrongOptionsForQuestion = {};

  // Question scroll controller used to reveal the full hint and restore position
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _hintKey = GlobalKey();
  double? _scrollOffsetBeforeHint;

  // Recorded answers (1 per question; a successful retry overwrites as correct)
  final List<QuestionAnswer> _answers = [];
  final Stopwatch _stopwatch = Stopwatch();

  // Result screen state
  bool _isFinished = false;
  bool _isSaving = false;
  bool _savedSuccessfully = false;
  bool _isLoadingNext = false;
  String? _saveMessage;

  static const _optionLetters = ['A', 'B', 'C', 'D'];

  // Color palette matching Figma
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
    _questionsFuture = _loadQuestions();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // 1. Fetch questions and start the attempt stopwatch
  Future<List<Question>> _loadQuestions() async {
    final questions = await _service.fetchQuestions(widget.problemId);
    _optionOrders = [
      for (final q in questions) _shuffledIndices(q.alternatives.length),
    ];
    _stopwatch
      ..reset()
      ..start();
    return questions;
  }

  List<int> _shuffledIndices(int length) =>
      List.generate(length, (i) => i)..shuffle();

  // Lazily fetch summary; reset cache on failure so the next tap retries
  Future<String> _getSummary() {
    return _summaryFuture ??= _service.fetchSummary(widget.problemId).catchError(
      (Object error, StackTrace stackTrace) {
        _summaryFuture = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
  }

  void _openProblemStatement() {
    showProblemSheet(
      context,
      title: widget.problemTitle,
      summaryFuture: _getSummary(),
    );
  }

  // Toggles the hint. When opening, scrolls so the full hint is visible;
  // when closing, restores the previous scroll offset.
  void _toggleHint() {
    DeviceFeedbackService.instance.light();
    final opening = !_showHint;
    if (opening && _scrollController.hasClients) {
      _scrollOffsetBeforeHint = _scrollController.offset;
    }
    setState(() => _showHint = opening);

    const duration = Duration(milliseconds: 300);
    if (opening) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final hintContext = _hintKey.currentContext;
        if (hintContext == null || !hintContext.mounted) return;
        final box = hintContext.findRenderObject() as RenderBox?;
        final fitsViewport =
            box == null ||
            !_scrollController.hasClients ||
            box.size.height <= _scrollController.position.viewportDimension;
        Scrollable.ensureVisible(
          hintContext,
          duration: duration,
          curve: Curves.easeOut,
          alignment: 0,
          alignmentPolicy: fitsViewport
              ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
              : ScrollPositionAlignmentPolicy.explicit,
        );
      });
    } else if (_scrollOffsetBeforeHint != null && _scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollOffsetBeforeHint!,
        duration: duration,
        curve: Curves.easeOut,
      );
      _scrollOffsetBeforeHint = null;
    }
  }

  void _tryExit() {
    if (_answers.isEmpty || _isFinished) {
      Navigator.of(context).pop();
    } else {
      _confirmExit();
    }
  }

  // Exiting mid-attempt discards progress: ask for confirmation
  Future<void> _confirmExit() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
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
    if (shouldExit == true && mounted) Navigator.of(context).pop();
  }

  /// Records or updates the answer for the current question in [_answers].
  /// When a retry succeeds, overwrites the entry with `isCorrect: true`.
  void _recordAnswer(Question question, int choice, bool isCorrect) {
    final answer = QuestionAnswer(
      questionId: question.id,
      selectedOption: choice,
      isCorrect: isCorrect,
    );
    final idx = _answers.indexWhere((r) => r.questionId == question.id);
    if (idx == -1) {
      _answers.add(answer);
    } else {
      _answers[idx] = answer;
    }
  }

  // 2. Submits the selected option, applies life rules, and shows feedback
  void _submitAnswer(Question question, int totalQuestions) {
    final choice = _selectedOption;
    if (choice == null) return;

    final isCorrect = choice == question.correct;
    _recordAnswer(question, choice, isCorrect);

    if (isCorrect) {
      DeviceFeedbackService.instance.success();
    } else {
      DeviceFeedbackService.instance.error();
      _wrongOptionsForQuestion.add(choice);
      if (_lives > 0) {
        _lives--;
      }

      // If lives hit zero, terminate the quiz immediately and show results
      if (_lives <= 0) {
        _finishQuiz(totalQuestions: totalQuestions, outOfLives: true);
        return;
      }

      // If the single retry was already used (and lives remain), reveal the
      // correct answer in green so the student can learn and continue.
      if (_usedSecondChance) {
        setState(() {
          _isConfirmed = true;
          _answerRevealed = true;
        });
        return;
      }
    }

    setState(() {
      _isConfirmed = true;
    });
  }

  // Uses the single extra retry chance for the current question
  void _retryCurrentQuestion() {
    if (_usedSecondChance || _lives <= 0) return;
    DeviceFeedbackService.instance.light();
    setState(() {
      _usedSecondChance = true;
      _isConfirmed = false;
      _selectedOption = null;
    });
  }

  // Reveals the correct option on screen (keeping the mistake recorded)
  void _revealCorrectAnswer() {
    DeviceFeedbackService.instance.light();
    setState(() {
      _answerRevealed = true;
    });
  }

  // 3. Advances to the next question or finishes the quiz
  void _nextQuestion(List<Question> questions) {
    if (_currentIndex >= questions.length - 1) {
      _finishQuiz(totalQuestions: questions.length, outOfLives: false);
      return;
    }
    setState(() {
      _currentIndex++;
      _selectedOption = null;
      _isConfirmed = false;
      _showHint = false;
      _usedSecondChance = false;
      _answerRevealed = false;
      _wrongOptionsForQuestion.clear();
      _scrollOffsetBeforeHint = null;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  // 4. Displays the result screen and persists the attempt to the database
  Future<void> _finishQuiz({
    required int totalQuestions,
    required bool outOfLives,
  }) async {
    _stopwatch.stop();
    setState(() {
      _isFinished = true;
      _outOfLives = outOfLives;
      _isSaving = true;
      _savedSuccessfully = false;
      _saveMessage = null;
    });

    String message;
    bool success = false;
    try {
      final result = await _service.saveAttempt(
        problemId: widget.problemId,
        answers: List.of(_answers),
        timeSeconds: _stopwatch.elapsed.inSeconds,
        totalQuestions: totalQuestions,
        completed: !outOfLives,
      );
      success = true;
      message =
          'Tentativa ${result.attemptNumber} salva • '
          'Melhor nota: ${result.bestScore.toStringAsFixed(0)}%';
    } on UnauthenticatedUserException {
      message = 'Sessão visitante: resultado exibido localmente.';
    } catch (error) {
      message = 'Não foi possível sincronizar o resultado no momento.';
      debugPrint('Error saving quiz attempt: $error');
    }

    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _savedSuccessfully = success;
      _saveMessage = message;
    });
  }

  // 5. Restarts the quiz from scratch, restoring all 3 lives
  void _restartQuiz() {
    setState(() {
      _currentIndex = 0;
      _selectedOption = null;
      _isConfirmed = false;
      _showHint = false;
      _lives = _maxLives;
      _usedSecondChance = false;
      _answerRevealed = false;
      _outOfLives = false;
      _wrongOptionsForQuestion.clear();
      _scrollOffsetBeforeHint = null;
      _answers.clear();
      _optionOrders = [
        for (final order in _optionOrders) _shuffledIndices(order.length),
      ];
      _isFinished = false;
      _saveMessage = null;
      _stopwatch
        ..reset()
        ..start();
    });
  }

  // 6. Navigates to the next problem in the track (or pops to root if last)
  Future<void> _goToNextProblem() async {
    if (_isLoadingNext) return;
    setState(() => _isLoadingNext = true);

    try {
      final nextId = await _service.fetchNextProblemId(widget.problemId);
      if (!mounted) return;

      if (nextId != null) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => ProblemDetailScreen(problemId: nextId),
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
        setState(() => _isLoadingNext = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _answers.isEmpty || _isFinished,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: FutureBuilder<List<Question>>(
                future: _questionsFuture,
                builder: (context, snapshot) {
                  // State A: Loading
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(color: _primaryBlue),
                    );
                  }

                  // State B: Error fetching questions
                  if (snapshot.hasError) {
                    return _buildCenteredMessage(
                      'Ops! Não conseguimos carregar as perguntas deste desafio.',
                      detail: '${snapshot.error}',
                      color: _errorRed,
                      action: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => setState(() {
                          _questionsFuture = _loadQuestions();
                        }),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(
                          'Tentar novamente',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                        ),
                      ),
                    );
                  }

                  final questions = snapshot.data ?? [];

                  // State C: Problem has no registered questions
                  if (questions.isEmpty) {
                    return _buildCenteredMessage(
                      'Este problema ainda não possui perguntas cadastradas.',
                      action: OutlinedButton(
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

                  // State D: Active quiz or result screen
                  return _isFinished
                      ? _buildResult(questions.length)
                      : _buildQuestionView(questions);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCenteredMessage(
    String text, {
    String? detail,
    Color? color,
    Widget? action,
  }) {
    return Center(
      child: SingleChildScrollView(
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
                  color: color ?? _primaryBlue,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                text,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  color: _textDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (detail != null) ...[
                const SizedBox(height: 8),
                Text(
                  detail,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(color: _textMuted, fontSize: 12.5),
                ),
              ],
              if (action != null) ...[const SizedBox(height: 18), action],
            ],
          ),
        ),
      ),
    );
  }

  // ---------- Question Flow (Figma Screens 1, 2, and 3) ----------

  Widget _buildQuestionView(List<Question> questions) {
    final question = questions[_currentIndex];
    final total = questions.length;
    final isCorrect = _isConfirmed && _selectedOption == question.correct;

    // Progress bar turns green once a correct answer is confirmed (Screen 2)
    final Color progressBarColor = isCorrect ? _successGreen : _primaryBlue;

    return Column(
      children: [
        // 1. Top bar: Close (X) + Progress Bar + Lives + Counter (1/3) + View Problem
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Row(
            children: [
              // Circular close button (X)
              Material(
                color: _softBlueBg,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _tryExit,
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

              // Rounded progress bar
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    tween: Tween<double>(
                      begin: _currentIndex / total,
                      end: (_currentIndex + 1) / total,
                    ),
                    builder: (context, value, _) => LinearProgressIndicator(
                      value: value,
                      minHeight: 8,
                      backgroundColor: _softBlueBg,
                      color: progressBarColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Gamified lives indicator (3 hearts)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _lives > 0 ? const Color(0xFFFFF1F2) : _errorRedBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (int i = 0; i < _maxLives; i++)
                      Padding(
                        padding: EdgeInsets.only(left: i == 0 ? 0 : 2),
                        child: Icon(
                          i < _lives
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 14,
                          color: i < _lives
                              ? const Color(0xFFEF4444)
                              : const Color(0xFFFCA5A5),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),

              // Question counter "1/3"
              Text(
                '${_currentIndex + 1}/$total',
                style: GoogleFonts.poppins(
                  color: _textDark,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),

              // Compact button to open the full problem statement
              Material(
                color: _softBlueBg,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _openProblemStatement,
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

        // 2. Scrollable area: Question Card (animated robot + hint) + Options List
        Expanded(
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildQuestionCard(question),
                const SizedBox(height: 16),
                for (var i = 0; i < question.alternatives.length; i++)
                  _buildOptionCard(question, i, _optionOrders[_currentIndex][i]),
              ],
            ),
          ),
        ),

        // 3. Footer: "Verificar resposta" button (Screen 1) OR Feedback sheet (Screens 2 & 3)
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: !_isConfirmed
              ? _buildVerifyButton(question, total)
              : _buildFeedbackPanel(question, questions),
        ),
      ],
    );
  }

  /// Current robot mood inside the question card:
  /// - Before confirmation: waiting/blinking (`waiting`)
  /// - After correct confirmation: happy (`happy`)
  /// - After wrong confirmation: sad (`sad`)
  _RobotMood _questionRobotMood(Question question) {
    if (!_isConfirmed) return _RobotMood.waiting;
    return _selectedOption == question.correct
        ? _RobotMood.happy
        : _RobotMood.sad;
  }

  /// Soft-blue question prompt card with animated mascot, step badge, and hint.
  Widget _buildQuestionCard(Question question) {
    final mood = _questionRobotMood(question);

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
              _QuizRobotHeadIcon(mood: mood, size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Passo ${_currentIndex + 1} • Raciocínio',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        color: _primaryBlue,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              if (!_isConfirmed && question.hasHint) ...[
                const SizedBox(width: 8),
                _buildHintButton(),
              ],
            ],
          ),
          const SizedBox(height: 12),

          // Question statement
          Text(
            question.statement,
            style: GoogleFonts.poppins(
              color: _textDark,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              height: 1.38,
            ),
          ),

          // Integrated hint inside the card (toggled via Hint pill button)
          if (!_isConfirmed && question.hasHint)
            Padding(
              key: _hintKey,
              padding: EdgeInsets.only(top: _showHint ? 12 : 0),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: _showHint
                    ? Container(
                        key: ValueKey('hint-open-${question.id}'),
                        width: double.infinity,
                        padding: const EdgeInsets.only(top: 10),
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(color: Color(0xFFD8E3F8), width: 1),
                          ),
                        ),
                        child: Text(
                          question.hint!,
                          style: GoogleFonts.inter(
                            color: _textMuted,
                            fontSize: 12.5,
                            height: 1.45,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(key: ValueKey('hint-closed')),
              ),
            ),
        ],
      ),
    );
  }

  /// Pill-shaped button to toggle the question hint.
  Widget _buildHintButton() {
    return Material(
      color: _showHint ? const Color(0xFFFEF3C7) : Colors.white,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _toggleHint,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _showHint ? Icons.lightbulb : Icons.lightbulb_outline,
                color: const Color(0xFFD97706),
                size: 15,
              ),
              const SizedBox(width: 4),
              Text(
                _showHint ? 'Ocultar' : 'Dica',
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

  /// Option card matching the visual states of Figma Screens 1, 2, and 3.
  Widget _buildOptionCard(Question question, int position, int optionIndex) {
    final isSelected = _selectedOption == optionIndex;
    final isCorrectOption = question.correct == optionIndex;
    final answeredCorrectly =
        _isConfirmed && _selectedOption == question.correct;
    final alreadyFailedOption = _wrongOptionsForQuestion.contains(optionIndex);

    Color backgroundColor = Colors.white;
    Color borderColor = _borderLight;
    double borderWidth = 1.5;

    Color letterBoxColor = _softBlueBg;
    Color letterTextColor = _textDark;
    Widget? boxIcon;

    Color optionTextColor = _textBody;
    FontWeight optionFontWeight = FontWeight.w500;
    double opacity = 1.0;

    if (!_isConfirmed) {
      if (isSelected) {
        backgroundColor = _softBlueBg;
        borderColor = _primaryBlue;
        borderWidth = 2.0;
        letterBoxColor = _primaryBlue;
        letterTextColor = Colors.white;
        optionTextColor = _textDark;
        optionFontWeight = FontWeight.w700;
      } else if (alreadyFailedOption) {
        // When retrying a question, previously missed options stay marked and disabled
        opacity = 0.5;
        backgroundColor = const Color(0xFFFFF5F5);
        borderColor = const Color(0xFFFECACA);
        letterBoxColor = const Color(0xFFFECACA);
        boxIcon = const Icon(Icons.close_rounded, color: _errorRed, size: 18);
        optionTextColor = const Color(0xFF94A3B8);
      }
    } else {
      if ((isSelected && answeredCorrectly) ||
          (_answerRevealed && isCorrectOption)) {
        // Screen 2 state (or revealed correct answer): Green
        backgroundColor = _successGreenBg;
        borderColor = _successGreen;
        borderWidth = 2.0;
        letterBoxColor = _successGreen;
        boxIcon = const Icon(
          Icons.check_rounded,
          color: Colors.white,
          size: 20,
        );
        optionTextColor = _textDark;
        optionFontWeight = FontWeight.w700;
      } else if (isSelected && !answeredCorrectly) {
        // Screen 3 state: selected option is incorrect
        backgroundColor = _errorRedBg;
        borderColor = _errorRed;
        borderWidth = 2.0;
        letterBoxColor = _errorRed;
        boxIcon = const Icon(
          Icons.close_rounded,
          color: Colors.white,
          size: 20,
        );
        optionTextColor = _textDark;
        optionFontWeight = FontWeight.w700;
      } else {
        // Unselected options dim subtly as in Screens 2 and 3
        opacity = 0.55;
        backgroundColor = Colors.white;
        borderColor = const Color(0xFFF1F5F9);
        letterBoxColor = const Color(0xFFF1F5F9);
        letterTextColor = const Color(0xFF94A3B8);
        optionTextColor = const Color(0xFF94A3B8);
      }
    }

    final letter = position < _optionLetters.length
        ? _optionLetters[position]
        : '${position + 1}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Opacity(
        opacity: opacity,
        child: Material(
          color: backgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor, width: borderWidth),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: (_isConfirmed || alreadyFailedOption)
                ? null
                : () {
                    DeviceFeedbackService.instance.selection();
                    setState(() => _selectedOption = optionIndex);
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  // Rounded badge with letter (A, B, C, D) or status icon (✓ / ✕)
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: letterBoxColor,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child:
                        boxIcon ??
                        Text(
                          letter,
                          style: GoogleFonts.poppins(
                            color: letterTextColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      question.alternatives[optionIndex],
                      style: GoogleFonts.inter(
                        color: optionTextColor,
                        fontSize: 13.5,
                        fontWeight: optionFontWeight,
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

  /// Footer for Screen 1: primary blue "Verificar resposta" button.
  Widget _buildVerifyButton(Question question, int totalQuestions) {
    final enabled = _selectedOption != null;

    return Padding(
      key: const ValueKey('verify-button'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _primaryBlue,
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFCBD5E1),
            disabledForegroundColor: Colors.white,
            elevation: 0,
            minimumSize: const Size.fromHeight(52),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: enabled
              ? () => _submitAnswer(question, totalQuestions)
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

  /// Bottom feedback sheet:
  /// - Green on correct answer (Screen 2)
  /// - Red on wrong answer (Screen 3), offering 1 retry chance or revealing
  ///   the correct answer while keeping the mistake recorded.
  Widget _buildFeedbackPanel(Question question, List<Question> questions) {
    final isCorrect = _selectedOption == question.correct;
    final canRetry =
        !isCorrect && !_usedSecondChance && !_answerRevealed && _lives > 0;

    final Color accentColor = isCorrect ? _successGreen : _errorRed;
    final Color backgroundColor = isCorrect ? _successGreenBg : _errorRedBg;
    final Color subtitleColor = isCorrect
        ? const Color(0xFF15803D)
        : const Color(0xFF991B1B);

    final String title;
    final String subtitle;
    final String explanationText;

    if (isCorrect) {
      title = 'Na mosca! Muito bem!';
      subtitle = '+10 XP de raciocínio lógico';
      explanationText = question.explanation;
    } else if (_answerRevealed) {
      title = 'Resposta correta revelada';
      subtitle = 'A alternativa correta foi destacada em verde acima';
      explanationText = question.explanation;
    } else {
      title = 'Quase lá! Vamos pensar';
      subtitle =
          'Não desanime, faz parte! • $_lives ${_lives == 1 ? "vida restante" : "vidas restantes"}';
      explanationText = question.hasHint
          ? question.hint!
          : question.explanation;
    }

    return Container(
      key: ValueKey('feedback-$isCorrect-$_answerRevealed-${question.id}'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(top: BorderSide(color: accentColor, width: 2)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.55,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _QuizRobotHeadIcon(
                    mood: isCorrect ? _RobotMood.happy : _RobotMood.sad,
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.poppins(
                            color: accentColor,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: GoogleFonts.inter(
                            color: subtitleColor,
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
                explanationText,
                style: GoogleFonts.inter(
                  color: const Color(0xFF1E293B),
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),

              // On first wrong attempt with remaining lives: allow 1 retry OR reveal answer
              if (canRetry) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _errorRed,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size.fromHeight(48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _retryCurrentQuestion,
                    child: Text(
                      'Tentar novamente (1 chance)',
                      textAlign: TextAlign.center,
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
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF991B1B),
                      minimumSize: const Size.fromHeight(44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      side: const BorderSide(
                        color: Color(0xFFF87171),
                        width: 1.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _revealCorrectAnswer,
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
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size.fromHeight(50),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => _nextQuestion(questions),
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
        ),
      ),
    );
  }

  // ---------- Screen 4: Result (Victory > 50%, Motivational <= 50%, or Out of Lives) ----------

  Widget _buildResult(int total) {
    final correctCount = _answers.where((r) => r.isCorrect).length;
    final percentage = total == 0 ? 0 : (correctCount / total * 100).round();
    final earnedXp = correctCount * 10;

    // Above 50% (with lives remaining) = victory celebration; otherwise motivational pose
    final bool isVictory = !_outOfLives && percentage > 50;

    final String resultTitle;
    final String resultSubtitle;
    final String motivationalTitle;
    final String motivationalSubtitle;
    final IconData motivationalIcon;
    final Color motivationalIconColor;

    if (_outOfLives) {
      resultTitle = 'Suas vidas acabaram!';
      resultSubtitle = 'Não desanime! Você estava avançando na lógica de';
      motivationalTitle = 'Cada erro fortalece a lógica!';
      motivationalSubtitle =
          'Você acertou $correctCount de $total etapas antes das vidas acabarem. Recarregue suas 3 vidas e tente de novo!';
      motivationalIcon = Icons.favorite_rounded;
      motivationalIconColor = _errorRed;
    } else if (isVictory) {
      resultTitle = 'Desafio concluído!';
      resultSubtitle = 'Você dominou a lógica de';
      motivationalTitle = 'Primeiro Passo Lógico';
      motivationalSubtitle = 'Concluiu seu primeiro desafio Bronze';
      motivationalIcon = Icons.star_rounded;
      motivationalIconColor = _accentOrange;
    } else {
      resultTitle = 'Quase lá! Continue firme';
      resultSubtitle = 'Você deu passos importantes na lógica de';
      motivationalTitle = 'Raciocínio em Construção';
      motivationalSubtitle =
          'Revise as dicas de cada etapa e tente superar sua marca de $percentage%!';
      motivationalIcon = Icons.bolt_rounded;
      motivationalIconColor = _primaryBlue;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
      child: Column(
        children: [
          // Special badge when the attempt was interrupted by running out of lives
          if (_outOfLives) ...[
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
                  Flexible(
                    child: Text(
                      '0/3 VIDAS • TENTATIVA INTERROMPIDA',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        color: _errorRed,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ] else
            const SizedBox(height: 12),

          // 1. Robot hero illustration: Victory (> 50%) OR calm motivational pose
          _ResultRobotHero(isVictory: isVictory),
          const SizedBox(height: 22),

          // 2. Result title and problem name
          Text(
            resultTitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              color: _textDark,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            resultSubtitle,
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

          // 3. Three summary stat cards (XP | ACCURACY | STREAK)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildStatCard(
                    backgroundColor: _softBlueBg,
                    label: 'XP GANHO',
                    labelColor: _textMuted,
                    value: '+$earnedXp',
                    valueColor: _primaryBlue,
                    sublabel: 'pontos',
                    sublabelColor: const Color(0xFF3B82F6),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildStatCard(
                    backgroundColor: isVictory
                        ? _successGreenBg
                        : const Color(0xFFF1F5F9),
                    label: 'ACERTOS',
                    labelColor:
                        isVictory ? const Color(0xFF15803D) : _textMuted,
                    value: '$percentage%',
                    valueColor: isVictory ? _successGreen : _textDark,
                    sublabel: '$correctCount de $total',
                    sublabelColor: isVictory ? _successGreen : _textMuted,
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
          ),
          const SizedBox(height: 16),

          // 4. Achievement / personalized motivational card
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
                    color: motivationalIconColor,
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
                      motivationalIcon,
                      color: motivationalIconColor,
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
                        motivationalTitle,
                        style: GoogleFonts.poppins(
                          color: _textDark,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        motivationalSubtitle,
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

          // Subtle Supabase sync status
          const SizedBox(height: 12),
          if (_isSaving)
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
          else if (_saveMessage != null)
            Text(
              _saveMessage!,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: _savedSuccessfully ? _successGreen : _textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),

          const SizedBox(height: 24),

          // 5. Action buttons:
          // On <= 50% or out of lives, primary button invites retrying with 3 lives;
          // on victory (> 50%), primary button advances to the next problem.
          if (!isVictory) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(52),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _isSaving ? null : _restartQuiz,
                icon: const Icon(Icons.favorite_rounded, size: 18),
                label: Text(
                  'Tentar novamente (3 vidas)',
                  textAlign: TextAlign.center,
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
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _softBlueBg,
                  foregroundColor: _primaryBlue,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(50),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () =>
                    Navigator.of(context).popUntil(popToTrailOrHome),
                child: Text(
                  'Voltar para o início',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _isLoadingNext ? null : _goToNextProblem,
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
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(52),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _isLoadingNext ? null : _goToNextProblem,
                child: _isLoadingNext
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
                        textAlign: TextAlign.center,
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
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _softBlueBg,
                  foregroundColor: _primaryBlue,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(50),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () =>
                    Navigator.of(context).popUntil(popToTrailOrHome),
                child: Text(
                  'Voltar para o início',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _isSaving ? null : _restartQuiz,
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
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: GoogleFonts.poppins(
                color: labelColor,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: GoogleFonts.poppins(
                color: valueColor,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              sublabel,
              maxLines: 1,
              style: GoogleFonts.inter(
                color: sublabelColor,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Animated Vector Robot Mascot Illustrations in Quiz ----------

enum _RobotMood { waiting, happy, sad }

/// Animated vector icon of the PAPA robot head:
/// - `waiting`: subtly hovers, blinks, and looks around while waiting for an answer.
/// - `happy`: cheerful arched eyes (^ ^), open smile, and celebratory sway.
/// - `sad`: empathetic/sad expression with a gentle head shake.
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

  // Computes eye openness factor (natural double blink while waiting)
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

    // 1. Antenna stem and orange tip at the top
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

    // 2. Side ears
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

    // 3. Blue head
    final RRect headRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.60),
        width: w * 0.74,
        height: h * 0.64,
      ),
      Radius.circular(w * 0.20),
    );
    canvas.drawRRect(headRRect, bluePaint);

    // 4. Dark visor
    final RRect visorRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.58),
        width: w * 0.56,
        height: h * 0.36,
      ),
      Radius.circular(w * 0.12),
    );
    canvas.drawRRect(visorRRect, darkPaint);

    // 5. Eyes and mouth according to mood (waiting, happy, or sad)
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

/// Animated illustration of the PAPA robot on the Result screen (Screen 4):
/// - `isVictory == true` (> 50% accuracy): victory celebration with both arms
///   raised, happy arched eyes (^ ^), hops, and colorful confetti.
/// - `isVictory == false` (<= 50% or out of lives): calm motivational pose,
///   blinking gently and waving one hand to encourage the student.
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

    // 1. Soft blue background circle
    canvas.drawCircle(
      Offset(cx, cy),
      w * 0.42,
      Paint()..color = softCircleBg,
    );

    final double floatParticle = math.sin(phase * math.pi * 2) * 2.5;

    if (isVictory) {
      // 2A. Victory confetti (> 50%)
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
      // 2B. Soft motivational sparkles (<= 50% / out of lives)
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

    // 3. Arm positions:
    if (isVictory) {
      // Victory: both arms raised and cheering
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
      // Calm motivational pose: left arm relaxed at side, right arm waving
      // in an encouraging gesture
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

    // 4. Legs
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

    // 5. Rounded dark torso with orange core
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

    // 6. Antenna stem and orange tip at the top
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

    // 7. Side ears and blue head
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

    // 8. Visor and facial expression (Victory vs. Motivational)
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
      // Celebratory arched eyes (^ ^) and open smile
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
      // Calm blinking eyes and gentle encouraging smile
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
