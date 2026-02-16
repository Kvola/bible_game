import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../models/offline_data.dart';

/// Service de gestion du mode hors ligne
class OfflineService {
  static const String _keyOfflineQuestions = 'offline_questions';
  static const String _keyOfflineBooks = 'offline_books';
  static const String _keyPendingScores = 'pending_scores';
  static const String _keyLastSync = 'last_sync';
  static const String _keyOfflineStats = 'offline_stats';
  static const String _keyPlayerCache = 'player_cache';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get prefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  // ==================== QUESTIONS HORS LIGNE ====================

  /// Sauvegarde les questions pour le mode hors ligne
  Future<void> saveOfflineQuestions(List<OfflineQuestion> questions) async {
    final p = await prefs;
    final jsonList = questions.map((q) => q.toJson()).toList();
    await p.setString(_keyOfflineQuestions, jsonEncode(jsonList));
  }

  /// Récupère les questions disponibles hors ligne
  Future<List<OfflineQuestion>> getOfflineQuestions() async {
    final p = await prefs;
    final jsonString = p.getString(_keyOfflineQuestions);
    if (jsonString == null) return [];

    final jsonList = jsonDecode(jsonString) as List;
    return jsonList.map((j) => OfflineQuestion.fromJson(j)).toList();
  }

  /// Récupère une question aléatoire non encore répondue
  Future<OfflineQuestion?> getRandomQuestion({String? difficulty}) async {
    final questions = await getOfflineQuestions();
    if (questions.isEmpty) return null;

    // Filtrer par difficulté si spécifié
    var available = difficulty != null
        ? questions.where((q) => q.difficulty == difficulty && !q.answered).toList()
        : questions.where((q) => !q.answered).toList();

    if (available.isEmpty) {
      // Réinitialiser les questions si toutes répondues
      await _resetAnsweredQuestions();
      available = difficulty != null
          ? questions.where((q) => q.difficulty == difficulty).toList()
          : questions;
    }

    if (available.isEmpty) return null;

    // Mélanger et prendre une question
    available.shuffle();
    return available.first;
  }

  /// Marque une question comme répondue
  Future<void> markQuestionAnswered(int questionId) async {
    final questions = await getOfflineQuestions();
    final index = questions.indexWhere((q) => q.id == questionId);
    if (index != -1) {
      questions[index] = questions[index].copyWith(answered: true);
      await saveOfflineQuestions(questions);
    }
  }

  Future<void> _resetAnsweredQuestions() async {
    final questions = await getOfflineQuestions();
    final reset = questions.map((q) => q.copyWith(answered: false)).toList();
    await saveOfflineQuestions(reset);
  }

  /// Nombre de questions disponibles
  Future<int> getOfflineQuestionsCount() async {
    final questions = await getOfflineQuestions();
    return questions.length;
  }

  // ==================== LIVRES DE LA BIBLE ====================

  /// Sauvegarde les livres de la Bible
  Future<void> saveBibleBooks(List<BibleBook> books) async {
    final p = await prefs;
    final jsonList = books.map((b) => b.toJson()).toList();
    await p.setString(_keyOfflineBooks, jsonEncode(jsonList));
  }

  /// Récupère les livres de la Bible
  Future<List<BibleBook>> getBibleBooks() async {
    final p = await prefs;
    final jsonString = p.getString(_keyOfflineBooks);
    if (jsonString == null) return [];

    final jsonList = jsonDecode(jsonString) as List;
    return jsonList.map((j) => BibleBook.fromJson(j)).toList();
  }

  // ==================== SCORES EN ATTENTE ====================

  /// Ajoute un score en attente de synchronisation
  Future<void> addPendingScore(PendingScore score) async {
    final scores = await getPendingScores();
    scores.add(score);
    await _savePendingScores(scores);
  }

  /// Récupère tous les scores en attente
  Future<List<PendingScore>> getPendingScores() async {
    final p = await prefs;
    final jsonString = p.getString(_keyPendingScores);
    if (jsonString == null) return [];

    final jsonList = jsonDecode(jsonString) as List;
    return jsonList.map((j) => PendingScore.fromJson(j)).toList();
  }

  Future<void> _savePendingScores(List<PendingScore> scores) async {
    final p = await prefs;
    final jsonList = scores.map((s) => s.toJson()).toList();
    await p.setString(_keyPendingScores, jsonEncode(jsonList));
  }

  /// Supprime un score après synchronisation réussie
  Future<void> removePendingScore(String scoreId) async {
    final scores = await getPendingScores();
    scores.removeWhere((s) => s.id == scoreId);
    await _savePendingScores(scores);
  }

  /// Supprime tous les scores synchronisés
  Future<void> clearPendingScores() async {
    final p = await prefs;
    await p.remove(_keyPendingScores);
  }

  /// Nombre de scores en attente
  Future<int> getPendingScoresCount() async {
    final scores = await getPendingScores();
    return scores.length;
  }

  // ==================== STATISTIQUES HORS LIGNE ====================

  /// Sauvegarde les stats hors ligne
  Future<void> saveOfflineStats(OfflineStats stats) async {
    final p = await prefs;
    await p.setString(_keyOfflineStats, jsonEncode(stats.toJson()));
  }

  /// Récupère les stats hors ligne
  Future<OfflineStats> getOfflineStats() async {
    final p = await prefs;
    final jsonString = p.getString(_keyOfflineStats);
    if (jsonString == null) return OfflineStats.empty();

    return OfflineStats.fromJson(jsonDecode(jsonString));
  }

  /// Met à jour les stats après une réponse
  Future<void> updateOfflineStats({
    required int pointsEarned,
    required bool isCorrect,
  }) async {
    final stats = await getOfflineStats();
    final updated = stats.copyWith(
      totalPoints: stats.totalPoints + pointsEarned,
      questionsAnswered: stats.questionsAnswered + 1,
      correctAnswers: stats.correctAnswers + (isCorrect ? 1 : 0),
      currentStreak: isCorrect ? stats.currentStreak + 1 : 0,
      bestStreak: isCorrect && (stats.currentStreak + 1) > stats.bestStreak
          ? stats.currentStreak + 1
          : stats.bestStreak,
    );
    await saveOfflineStats(updated);
  }

  // ==================== CACHE JOUEUR ====================

  /// Sauvegarde le profil joueur en cache
  Future<void> cachePlayer(Player player) async {
    final p = await prefs;
    await p.setString(_keyPlayerCache, jsonEncode(player.toJson()));
  }

  /// Récupère le profil joueur en cache
  Future<Player?> getCachedPlayer() async {
    final p = await prefs;
    final jsonString = p.getString(_keyPlayerCache);
    if (jsonString == null) return null;

    return Player.fromJson(jsonDecode(jsonString));
  }

  // ==================== SYNCHRONISATION ====================

  /// Date de dernière synchronisation
  Future<DateTime?> getLastSyncDate() async {
    final p = await prefs;
    final timestamp = p.getInt(_keyLastSync);
    if (timestamp == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(timestamp);
  }

  /// Met à jour la date de dernière sync
  Future<void> updateLastSyncDate() async {
    final p = await prefs;
    await p.setInt(_keyLastSync, DateTime.now().millisecondsSinceEpoch);
  }

  /// Vérifie si une sync est nécessaire (plus de 24h)
  Future<bool> needsSync() async {
    final lastSync = await getLastSyncDate();
    if (lastSync == null) return true;

    final difference = DateTime.now().difference(lastSync);
    return difference.inHours >= 24;
  }

  // ==================== NETTOYAGE ====================

  /// Efface toutes les données hors ligne
  Future<void> clearAllOfflineData() async {
    final p = await prefs;
    await p.remove(_keyOfflineQuestions);
    await p.remove(_keyOfflineBooks);
    await p.remove(_keyPendingScores);
    await p.remove(_keyOfflineStats);
    await p.remove(_keyLastSync);
    // Note: on garde le cache joueur
  }
}
