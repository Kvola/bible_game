import 'package:flutter/foundation.dart';
import '../models/offline_data.dart';
import '../models/bible.dart';
import '../services/offline_service.dart';

/// Provider pour le mode de jeu hors ligne Solo
class OfflineGameProvider extends ChangeNotifier {
  final OfflineService _offlineService;

  bool _isLoading = false;
  String? _error;
  OfflineQuestion? _currentQuestion;
  AnswerEvaluation? _lastResult;
  OfflineStats _offlineStats = OfflineStats.empty();
  List<BibleBook> _bibleBooks = [];
  int _questionsCount = 0;
  int _pendingScoresCount = 0;
  String? _selectedDifficulty;
  int _questionTarget = 0; // 0 = illimité

  // Getters
  bool get isLoading => _isLoading;
  String? get error => _error;
  OfflineQuestion? get currentQuestion => _currentQuestion;
  AnswerEvaluation? get lastResult => _lastResult;
  OfflineStats get offlineStats => _offlineStats;
  List<BibleBook> get bibleBooks => _bibleBooks;
  int get questionsCount => _questionsCount;
  int get pendingScoresCount => _pendingScoresCount;
  String? get selectedDifficulty => _selectedDifficulty;
  int get questionTarget => _questionTarget;

  OfflineGameProvider({required OfflineService offlineService})
      : _offlineService = offlineService;

  /// Initialise le provider et charge les données
  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    try {
      // Charger les stats hors ligne
      _offlineStats = await _offlineService.getOfflineStats();

      // Charger les livres de la Bible
      _bibleBooks = await _offlineService.getBibleBooks();

      // Compter les questions disponibles
      _questionsCount = await _offlineService.getOfflineQuestionsCount();

      // Compter les scores en attente
      _pendingScoresCount = await _offlineService.getPendingScoresCount();

      _error = null;
    } catch (e) {
      _error = 'Erreur d\'initialisation: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Définit la difficulté pour les questions
  void setDifficulty(String? difficulty) {
    _selectedDifficulty = difficulty;
    notifyListeners();
  }

  /// Définit le nombre de questions cible (0 = illimité)
  void setQuestionTarget(int target) {
    _questionTarget = target;
    notifyListeners();
  }

  /// Vérifie si la session a atteint le nombre de questions cible
  bool get hasReachedTarget =>
      _questionTarget > 0 && _offlineStats.questionsAnswered >= _questionTarget;

  /// Charge la prochaine question
  Future<void> loadNextQuestion() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _currentQuestion = await _offlineService.getRandomQuestion(
        difficulty: _selectedDifficulty,
      );

      if (_currentQuestion == null) {
        _error = 'Aucune question disponible. Connectez-vous pour en télécharger.';
      }
    } catch (e) {
      _error = 'Erreur: $e';
      _currentQuestion = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Soumet une réponse
  Future<void> submitAnswer({
    int? bookId,
    int? chapter,
    int? verse,
    required int timeRemaining,
  }) async {
    if (_currentQuestion == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      // Évaluer la réponse localement
      _lastResult = _currentQuestion!.evaluateAnswer(
        answeredBookId: bookId,
        answeredChapter: chapter,
        answeredVerse: verse,
        timeRemaining: timeRemaining,
      );

      // Marquer la question comme répondue
      await _offlineService.markQuestionAnswered(_currentQuestion!.id);

      // Mettre à jour les stats locales
      await _offlineService.updateOfflineStats(
        pointsEarned: _lastResult!.pointsEarned,
        isCorrect: _lastResult!.isCorrect,
      );

      // Sauvegarder le score en attente de synchronisation
      final pendingScore = PendingScore(
        questionId: _currentQuestion!.id,
        bookId: bookId,
        chapter: chapter,
        verse: verse,
        pointsEarned: _lastResult!.pointsEarned,
        isCorrect: _lastResult!.isCorrect,
        isPartial: _lastResult!.isPartial,
        timeRemaining: timeRemaining,
        difficulty: _currentQuestion!.difficulty,
      );
      await _offlineService.addPendingScore(pendingScore);

      // Recharger les stats
      _offlineStats = await _offlineService.getOfflineStats();
      _pendingScoresCount = await _offlineService.getPendingScoresCount();

      _error = null;
    } catch (e) {
      _error = 'Erreur: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Réinitialise les stats de la session hors ligne
  Future<void> resetSessionStats() async {
    _offlineStats = OfflineStats.empty();
    await _offlineService.saveOfflineStats(_offlineStats);
    notifyListeners();
  }

  /// Vérifie si le mode hors ligne est disponible
  Future<bool> isOfflineModeAvailable() async {
    final questions = await _offlineService.getOfflineQuestionsCount();
    final books = await _offlineService.getBibleBooks();
    return questions > 0 && books.isNotEmpty;
  }

  /// Rafraîchit les données
  Future<void> refresh() async {
    await initialize();
  }
}
