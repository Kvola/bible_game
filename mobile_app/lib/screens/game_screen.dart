import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'dart:async';
import '../providers/game_provider.dart';
import '../models/game.dart';
import '../config/theme.dart';
import '../widgets/book_selector.dart';
import 'game_results_screen.dart';

/// Écran principal du jeu
class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  int? _selectedBookId;
  int? _selectedChapter;
  int? _selectedVerse;
  bool _isSubmitting = false;
  Timer? _timer;
  Timer? _pollingTimer;
  int _remainingSeconds = 0;
  late AnimationController _timerAnimationController;

  @override
  void initState() {
    super.initState();
    _timerAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
    _loadQuestion();
    _startPolling();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pollingTimer?.cancel();
    _timerAnimationController.dispose();
    super.dispose();
  }

  /// Polling pour rafraîchir l'état de la session en multijoueur
  void _startPolling() {
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _pollSessionState();
    });
  }

  Future<void> _pollSessionState() async {
    final provider = context.read<GameProvider>();
    final session = provider.currentSession;
    if (session == null) return;

    final updatedSession = await provider.loadSession(session.code);
    if (!mounted || updatedSession == null) return;

    // Si la session est terminée, aller aux résultats
    if (updatedSession.isFinished) {
      _pollingTimer?.cancel();
      _timer?.cancel();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const GameResultsScreen(isOnline: true),
        ),
      );
    }
  }

  Future<void> _loadQuestion() async {
    final provider = context.read<GameProvider>();
    await provider.loadCurrentQuestion();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    final question = context.read<GameProvider>().currentQuestion;
    if (question == null) return;

    setState(() {
      _remainingSeconds = question.timeLimit;
      _selectedBookId = null;
      _selectedChapter = null;
      _selectedVerse = null;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_remainingSeconds > 0) {
          _remainingSeconds--;
          if (_remainingSeconds <= 10) {
            _timerAnimationController.forward(from: 0);
          }
        } else {
          timer.cancel();
          _submitAnswer(timeout: true);
        }
      });
    });
  }

  Future<void> _submitAnswer({bool timeout = false}) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    _timer?.cancel();

    final provider = context.read<GameProvider>();
    final question = provider.currentQuestion;
    if (question == null) return;

    try {
      await provider.submitAnswer(
        bookId: _selectedBookId ?? 0,
        chapter: _selectedChapter,
        verse: _selectedVerse,
        responseTime: question.timeLimit.toDouble() - _remainingSeconds,
      );

      if (!mounted) return;

      // Afficher le résultat
      await _showResultDialog();

      // Charger la question suivante
      await _loadQuestion();
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _showResultDialog() async {
    final provider = context.read<GameProvider>();
    final result = provider.lastAnswerResult;
    if (result == null) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _ResultDialog(result: result),
    );
  }

  void _exitGame() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quitter la partie ?'),
        content: const Text(
          'Êtes-vous sûr de vouloir quitter ? Vos points seront conservés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              Navigator.pop(context); // Exit game
            },
            child: const Text('Quitter'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final session = provider.currentSession;
    final question = provider.currentQuestion;

    if (session == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Jeu Biblique')),
        body: const Center(
          child: Text('Session non disponible'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(session.name),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _exitGame,
        ),
        actions: [
          // Indicateur d'équipe en mode équipe
          if (provider.isTeamMode && provider.currentTeamName != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _parseColor(provider.currentTeamColor).withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _parseColor(provider.currentTeamColor), width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _parseColor(provider.currentTeamColor),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    provider.currentTeamName!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _parseColor(provider.currentTeamColor),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(width: 4),
          // Points du joueur
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.stars, color: AppTheme.warningColor, size: 20),
                const SizedBox(width: 4),
                Text(
                  '${provider.sessionScore}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : question == null
              ? _buildNoQuestionState()
              : _buildQuestionUI(question),
    );
  }

  Widget _buildNoQuestionState() {
    final provider = context.read<GameProvider>();
    final session = provider.currentSession;
    final isFinished = session?.isFinished ?? false;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            isFinished ? '🏆' : '🎉',
            style: const TextStyle(fontSize: 64),
          ).animate().scale(duration: 600.ms, curve: Curves.elasticOut),
          const SizedBox(height: 16),
          Text(
            isFinished ? 'Partie terminée !' : 'En attente...',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(isFinished
              ? 'Consultez vos résultats'
              : 'En attente de nouvelles questions...'),
          const SizedBox(height: 24),
          if (isFinished)
            FilledButton.icon(
              onPressed: () {
                _pollingTimer?.cancel();
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const GameResultsScreen(isOnline: true),
                  ),
                );
              },
              icon: const Icon(Icons.emoji_events),
              label: const Text('Voir les résultats'),
            )
          else
            FilledButton.icon(
              onPressed: _loadQuestion,
              icon: const Icon(Icons.refresh),
              label: const Text('Actualiser'),
            ),
        ],
      ),
    );
  }

  Widget _buildQuestionUI(GameQuestion question) {
    final provider = context.watch<GameProvider>();
    return Column(
      children: [
        // Timer et progression
        _buildHeader(question),

        // Barre des scores d'équipe (mode équipe)
        if (provider.isTeamMode && provider.allTeamsScores.isNotEmpty)
          _buildTeamScoresBar(provider),

        // Contenu scrollable
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Verset à deviner
                _buildVerseCard(question),
                const SizedBox(height: 24),

                // Sélection du livre
                _buildBookSelector(),
                const SizedBox(height: 16),

                // Sélection chapitre/verset
                if (_selectedBookId != null) ...[
                  _buildChapterVerseSelector(),
                  const SizedBox(height: 24),
                ],

                // Bouton soumettre
                _buildSubmitButton(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(GameQuestion question) {
    final progress = _remainingSeconds / question.timeLimit;
    final isLow = _remainingSeconds <= 10;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isLow ? AppTheme.errorColor.withOpacity(0.1) : null,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Difficulté
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: _getDifficultyColor(question.difficulty),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  question.difficultyName,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),

              // Timer
              Row(
                children: [
                  Icon(
                    Icons.timer,
                    color: isLow ? AppTheme.errorColor : null,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formatTime(_remainingSeconds),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: isLow ? AppTheme.errorColor : null,
                    ),
                  ),
                ],
              ).animate(
                target: isLow ? 1 : 0,
                effects: [
                  ShakeEffect(duration: 500.ms, hz: 4),
                ],
              ),

              // Points possibles
              Row(
                children: [
                  const Icon(Icons.stars, color: AppTheme.warningColor, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    '+${question.basePoints}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: progress,
            backgroundColor: AppTheme.progressTrackColor(context),
            valueColor: AlwaysStoppedAnimation(
              isLow ? AppTheme.errorColor : AppTheme.primaryColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerseCard(GameQuestion question) {
    return Card(
      elevation: 4,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.primaryColor.withOpacity(0.05),
              AppTheme.accentColor.withOpacity(0.05),
            ],
          ),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.format_quote,
              color: AppTheme.primaryColor,
              size: 32,
            ),
            const SizedBox(height: 16),
            Text(
              question.verseText,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontStyle: FontStyle.italic,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '📖 D\'où vient ce verset ?',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn().scale(begin: const Offset(0.95, 0.95));
  }

  Widget _buildBookSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '1. Sélectionnez le livre',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        BookSelector(
          selectedBookId: _selectedBookId,
          onBookSelected: (bookId) {
            setState(() {
              _selectedBookId = bookId;
              _selectedChapter = null;
              _selectedVerse = null;
            });
          },
        ),
      ],
    );
  }

  Widget _buildChapterVerseSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '2. Chapitre et verset',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Chapitre',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.bookmark),
                ),
                keyboardType: TextInputType.number,
                onChanged: (value) {
                  setState(() {
                    _selectedChapter = int.tryParse(value);
                  });
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Verset',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.format_list_numbered),
                ),
                keyboardType: TextInputType.number,
                onChanged: (value) {
                  setState(() {
                    _selectedVerse = int.tryParse(value);
                  });
                },
              ),
            ),
          ],
        ),
      ],
    ).animate().fadeIn(delay: 200.ms);
  }

  Widget _buildSubmitButton() {
    final canSubmit = _selectedBookId != null;

    return FilledButton.icon(
      onPressed: canSubmit && !_isSubmitting ? () => _submitAnswer() : null,
      icon: _isSubmitting
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.send),
      label: Text(_isSubmitting ? 'Envoi...' : 'Soumettre ma réponse'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(double.infinity, 56),
      ),
    );
  }

  Color _getDifficultyColor(String difficulty) {
    switch (difficulty) {
      case 'easy':
        return AppTheme.successColor;
      case 'medium':
        return AppTheme.warningColor;
      case 'hard':
        return Colors.orange;
      case 'expert':
        return AppTheme.errorColor;
      default:
        return AppTheme.primaryColor;
    }
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  /// Barre des scores d'équipe compacte
  Widget _buildTeamScoresBar(GameProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withOpacity(0.8),
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.groups, size: 16, color: Colors.grey),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: provider.allTeamsScores.map((team) {
                final isMyTeam = team['id'] == provider.currentSessionTeamId;
                final teamColor = _parseColor(team['color'] as String?);
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isMyTeam ? teamColor.withOpacity(0.15) : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: isMyTeam ? Border.all(color: teamColor, width: 1) : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: teamColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${team['name']}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isMyTeam ? FontWeight.bold : FontWeight.normal,
                          color: isMyTeam ? teamColor : null,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${team['score']}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: teamColor,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Color _parseColor(String? colorStr) {
    if (colorStr == null) return AppTheme.primaryColor;
    try {
      final hex = colorStr.replaceFirst('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return AppTheme.primaryColor;
    }
  }
}

/// Dialog affichant le résultat de la réponse
class _ResultDialog extends StatelessWidget {
  final AnswerResult result;

  const _ResultDialog({required this.result});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Emoji résultat
          Text(
            result.isCorrect ? '🎉' : (result.isPartial ? '👍' : '😔'),
            style: const TextStyle(fontSize: 64),
          ).animate().scale(duration: 600.ms, curve: Curves.elasticOut),
          const SizedBox(height: 16),

          // Message
          Text(
            result.isCorrect
                ? 'Excellente réponse !'
                : (result.isPartial ? 'Presque !' : 'Pas tout à fait...'),
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: result.isCorrect
                  ? AppTheme.successColor
                  : (result.isPartial ? AppTheme.warningColor : AppTheme.errorColor),
            ),
          ),
          const SizedBox(height: 8),

          // Points gagnés
          if (result.pointsEarned > 0) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.successColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.stars, color: AppTheme.warningColor),
                  const SizedBox(width: 8),
                  Text(
                    '+${result.pointsEarned} points',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.successColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Bonne réponse
          Card(
            color: AppTheme.primaryColor.withOpacity(0.1),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  const Text(
                    'Réponse correcte :',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    result.correctAnswerString,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),

          // Détails du scoring
          if (result.bookCorrect || result.chapterCorrect || result.verseCorrect) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                if (result.bookCorrect)
                  Chip(
                    label: const Text('Livre ✓'),
                    backgroundColor: AppTheme.successColor,
                    labelStyle: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                if (result.chapterCorrect)
                  Chip(
                    label: const Text('Chapitre ✓'),
                    backgroundColor: AppTheme.successColor,
                    labelStyle: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                if (result.verseCorrect)
                  Chip(
                    label: const Text('Verset ✓'),
                    backgroundColor: AppTheme.successColor,
                    labelStyle: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
              ],
            ),
          ],
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Question suivante'),
        ),
      ],
    );
  }
}
