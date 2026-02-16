import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'dart:async';
import '../providers/offline_game_provider.dart';
import '../models/offline_data.dart';
import '../config/theme.dart';
import '../widgets/book_selector.dart';
import 'game_results_screen.dart';

/// Écran de jeu hors ligne Solo
class OfflineGameScreen extends StatefulWidget {
  const OfflineGameScreen({super.key});

  @override
  State<OfflineGameScreen> createState() => _OfflineGameScreenState();
}

class _OfflineGameScreenState extends State<OfflineGameScreen>
    with TickerProviderStateMixin {
  int? _selectedBookId;
  int? _selectedChapter;
  int? _selectedVerse;
  bool _isSubmitting = false;
  Timer? _timer;
  int _remainingSeconds = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadNextQuestion();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadNextQuestion() async {
    final provider = context.read<OfflineGameProvider>();
    await provider.loadNextQuestion();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    final provider = context.read<OfflineGameProvider>();
    final question = provider.currentQuestion;
    if (question == null) return;

    setState(() {
      _remainingSeconds = question.timeLimit;
      _selectedBookId = null;
      _selectedChapter = null;
      _selectedVerse = null;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_remainingSeconds > 0) {
          _remainingSeconds--;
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

    final provider = context.read<OfflineGameProvider>();

    try {
      await provider.submitAnswer(
        bookId: _selectedBookId,
        chapter: _selectedChapter,
        verse: _selectedVerse,
        timeRemaining: _remainingSeconds,
      );

      if (!mounted) return;

      // Afficher le résultat
      await _showResultDialog(provider.lastResult!);

      // Vérifier si on a atteint l'objectif de questions
      if (provider.hasReachedTarget) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => const GameResultsScreen(isOnline: false),
          ),
        );
        return;
      }

      // Charger la question suivante
      await _loadNextQuestion();
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _showResultDialog(AnswerEvaluation result) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _ResultDialog(result: result),
    );
  }

  void _exitGame() {
    final provider = context.read<OfflineGameProvider>();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quitter le mode Solo ?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Vos scores seront sauvegardés localement.'),
            const SizedBox(height: 12),
            if (provider.pendingScoresCount > 0)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.infoColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.cloud_upload, color: AppTheme.infoColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${provider.pendingScoresCount} scores en attente de synchronisation',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Continuer'),
          ),
          OutlinedButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => const GameResultsScreen(isOnline: false),
                ),
              );
            },
            child: const Text('Voir résultats'),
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
    return Consumer<OfflineGameProvider>(
      builder: (context, provider, _) {
        final question = provider.currentQuestion;
        final stats = provider.offlineStats;

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.offline_bolt, size: 16, color: Colors.orange),
                      SizedBox(width: 4),
                      Text(
                        'HORS LIGNE',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Text('Mode Solo'),
              ],
            ),
            leading: IconButton(
              icon: const Icon(Icons.close),
              onPressed: _exitGame,
            ),
            actions: [
              // Points de la session
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.stars, color: AppTheme.warningColor, size: 20),
                    const SizedBox(width: 4),
                    Text(
                      '${stats.totalPoints}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
          body: provider.isLoading
              ? const Center(child: CircularProgressIndicator())
              : question == null
                  ? _buildNoQuestionState(provider)
                  : _buildQuestionUI(question, stats),
        );
      },
    );
  }

  Widget _buildNoQuestionState(OfflineGameProvider provider) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              '📭',
              style: TextStyle(fontSize: 64),
            ).animate().scale(duration: 600.ms, curve: Curves.elasticOut),
            const SizedBox(height: 16),
            Text(
              'Aucune question disponible',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Connectez-vous à internet pour télécharger de nouvelles questions.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (provider.questionsCount > 0) ...[
              Text(
                'Questions disponibles : ${provider.questionsCount}',
                style: TextStyle(color: AppTheme.subtitleColor(context)),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadNextQuestion,
                icon: const Icon(Icons.refresh),
                label: const Text('Réessayer'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQuestionUI(OfflineQuestion question, OfflineStats stats) {
    return Column(
      children: [
        // Header avec timer et infos
        _buildHeader(question, stats),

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

  Widget _buildHeader(OfflineQuestion question, OfflineStats stats) {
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
                effects: [ShakeEffect(duration: 500.ms, hz: 4)],
              ),

              // Série actuelle
              Row(
                children: [
                  const Icon(Icons.local_fire_department,
                      color: Colors.orange, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    '${stats.currentStreak}',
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
          const SizedBox(height: 8),
          // Stats de la session
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildMiniStat(Icons.check_circle, '${stats.correctAnswers}',
                  AppTheme.successColor),
              const SizedBox(width: 16),
              _buildMiniStat(Icons.quiz, '${stats.questionsAnswered}',
                  AppTheme.infoColor),
              const SizedBox(width: 16),
              _buildMiniStat(Icons.trending_up,
                  '${stats.accuracyRate.toStringAsFixed(0)}%', AppTheme.accentColor),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat(IconData icon, String value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Widget _buildVerseCard(OfflineQuestion question) {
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
              Colors.orange.withOpacity(0.05),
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
    final offlineProvider = context.read<OfflineGameProvider>();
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
          books: offlineProvider.bibleBooks,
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
}

/// Dialog affichant le résultat de la réponse
class _ResultDialog extends StatelessWidget {
  final AnswerEvaluation result;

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
                      : (result.isPartial
                          ? AppTheme.warningColor
                          : AppTheme.errorColor),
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
                    result.correctAnswer,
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

          // Badges de scoring
          if (result.bookCorrect ||
              result.chapterCorrect ||
              result.verseCorrect) ...[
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

          // Indicateur hors ligne
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_upload, size: 16, color: Colors.orange),
                SizedBox(width: 6),
                Text(
                  'Score sauvegardé localement',
                  style: TextStyle(fontSize: 12, color: Colors.orange),
                ),
              ],
            ),
          ),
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
