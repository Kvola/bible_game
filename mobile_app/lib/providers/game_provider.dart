import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';

/// Provider pour gérer l'état du jeu
class GameProvider extends ChangeNotifier {
  final ApiService _api = ApiService();

  // État
  bool _isLoading = false;
  String? _error;
  
  // Données
  Player? _player;
  GameSession? _currentSession;
  GameQuestion? _currentQuestion;
  List<BibleBook> _books = [];
  List<Difficulty> _difficulties = [];
  List<Team> _teams = [];
  List<LeaderboardEntry> _leaderboard = [];
  List<LeaderboardEntry> _sessionLeaderboard = [];
  
  // État d'équipe dans la session
  int? _currentSessionTeamId;  // ID du session_team du joueur
  String? _currentTeamName;
  String? _currentTeamColor;
  int _currentTeamScore = 0;
  List<Map<String, dynamic>> _allTeamsScores = [];
  String? _sessionGameMode;  // 'solo' ou 'team'
  
  // Getters
  bool get isLoading => _isLoading;
  String? get error => _error;
  Player? get player => _player;
  bool get isAuthenticated => _api.isAuthenticated;
  GameSession? get currentSession => _currentSession;
  GameQuestion? get currentQuestion => _currentQuestion;
  List<BibleBook> get books => _books;
  List<Difficulty> get difficulties => _difficulties;
  List<Team> get teams => _teams;
  List<LeaderboardEntry> get leaderboard => _leaderboard;

  // État du jeu
  int _questionNumber = 0;
  int _totalQuestions = 0;
  int _sessionScore = 0;
  bool _gameFinished = false;
  AnswerResult? _lastAnswer;

  int get questionNumber => _questionNumber;
  int get totalQuestions => _totalQuestions;
  int get sessionScore => _sessionScore;
  bool get gameFinished => _gameFinished;
  AnswerResult? get lastAnswer => _lastAnswer;
  AnswerResult? get lastAnswerResult => _lastAnswer;
  List<LeaderboardEntry> get globalLeaderboard => _leaderboard;
  List<LeaderboardEntry> get sessionLeaderboard => _sessionLeaderboard;
  List<BibleBook> get bibleBooks => _books;
  
  // Getters d'équipe
  int? get currentSessionTeamId => _currentSessionTeamId;
  String? get currentTeamName => _currentTeamName;
  String? get currentTeamColor => _currentTeamColor;
  int get currentTeamScore => _currentTeamScore;
  List<Map<String, dynamic>> get allTeamsScores => _allTeamsScores;
  bool get isTeamMode => _sessionGameMode == 'team';
  String? get sessionGameMode => _sessionGameMode;

  /// Initialiser le provider
  Future<void> init() async {
    await _api.init();
    _player = _api.currentPlayer;
    notifyListeners();
  }

  /// Définir l'état de chargement
  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  /// Définir une erreur
  void _setError(String? message) {
    _error = message;
    notifyListeners();
  }

  /// Effacer l'erreur
  void clearError() {
    _error = null;
    notifyListeners();
  }

  // ==================== AUTHENTIFICATION ====================

  /// Connexion
  Future<bool> login(String username, String password) async {
    _setLoading(true);
    _setError(null);

    // Pour l'instant, utiliser register comme fallback
    final response = await _api.register(username, email: null);
    
    _setLoading(false);
    
    if (response.success && response.data != null) {
      _player = response.data!.player;
      notifyListeners();
      return true;
    }
    
    _setError(response.errorMessage);
    return false;
  }

  /// Inscription / Connexion
  Future<bool> register(String name, {String? email, String? username, String? password}) async {
    _setLoading(true);
    _setError(null);

    final response = await _api.register(name, email: email);
    
    _setLoading(false);
    
    if (response.success && response.data != null) {
      _player = response.data!.player;
      notifyListeners();
      return true;
    }
    
    _setError(response.errorMessage);
    return false;
  }

  /// Déconnexion
  Future<void> logout() async {
    await _api.logout();
    _player = null;
    _currentSession = null;
    _currentQuestion = null;
    _resetGameState();
    notifyListeners();
  }

  /// Rafraîchir le profil
  Future<void> refreshProfile() async {
    if (!isAuthenticated) return;
    
    final response = await _api.getCurrentPlayer();
    if (response.success && response.data != null) {
      _player = response.data;
      notifyListeners();
    }
  }

  // ==================== SESSIONS ====================

  /// Créer une nouvelle session depuis l'app mobile
  Future<GameSession?> createSession({
    required String name,
    required String gameMode,
    required String difficultyCode,
    int questionCount = 10,
    List<int>? teamIds,
  }) async {
    _setLoading(true);
    _setError(null);

    final response = await _api.createSession(
      name: name,
      gameMode: gameMode,
      difficultyCode: difficultyCode,
      questionCount: questionCount,
      teamIds: teamIds ?? [],
    );

    _setLoading(false);

    if (response.success && response.data != null) {
      _currentSession = response.data;
      _resetGameState();
      _sessionGameMode = response.data!.gameMode;
      
      // Détecter l'équipe du joueur si mode équipe
      _detectPlayerTeam(response.data!);
      
      notifyListeners();
      return response.data;
    }

    _setError(response.errorMessage);
    return null;
  }

  /// Charger les sessions actives
  Future<List<GameSession>> loadSessions() async {
    _setLoading(true);
    
    final response = await _api.getSessions();
    
    _setLoading(false);
    
    if (response.success && response.data != null) {
      return response.data!;
    }
    
    _setError(response.errorMessage);
    return [];
  }

  /// Rejoindre une session par code
  Future<bool> joinSession(String code, {int? teamId}) async {
    _setLoading(true);
    _setError(null);

    final response = await _api.joinSession(code, teamId: teamId);
    
    _setLoading(false);
    
    if (response.success && response.data != null) {
      _currentSession = response.data;
      _resetGameState();
      _sessionGameMode = response.data!.gameMode;
      
      // Identifier l'équipe du joueur dans la session
      _detectPlayerTeam(response.data!);
      
      notifyListeners();
      return true;
    }
    
    _setError(response.errorMessage);
    return false;
  }

  /// Détecter l'équipe du joueur dans la session courante
  void _detectPlayerTeam(GameSession session) {
    if (session.isTeamMode && session.teams != null && _player != null) {
      for (final team in session.teams!) {
        if (team.playerNames != null && team.playerNames!.contains(_player!.name)) {
          _currentSessionTeamId = team.id;
          _currentTeamName = team.name;
          _currentTeamColor = team.color;
          _currentTeamScore = team.score;
          return;
        }
      }
    }
  }

  /// Charger les détails d'une session
  Future<GameSession?> loadSession(String code) async {
    final response = await _api.getSessionByCode(code);
    
    if (response.success && response.data != null) {
      _currentSession = response.data;
      _sessionGameMode = response.data!.gameMode;
      
      // Mettre à jour les scores d'équipe depuis les données de session
      if (response.data!.isTeamMode && response.data!.teams != null) {
        _allTeamsScores = response.data!.teams!.map((t) => {
          'id': t.id,
          'name': t.name,
          'score': t.score,
          'color': t.color ?? '#3498db',
        }).toList();
        _allTeamsScores.sort((a, b) => (b['score'] as int).compareTo(a['score'] as int));
        
        // Mettre à jour le score de l'équipe du joueur
        _detectPlayerTeam(response.data!);
      }
      
      notifyListeners();
      return response.data;
    }
    
    return null;
  }

  /// Réinitialiser l'état du jeu
  void _resetGameState() {
    _questionNumber = 0;
    _totalQuestions = 0;
    _sessionScore = 0;
    _gameFinished = false;
    _currentQuestion = null;
    _lastAnswer = null;
    _currentSessionTeamId = null;
    _currentTeamName = null;
    _currentTeamColor = null;
    _currentTeamScore = 0;
    _allTeamsScores = [];
    _sessionGameMode = null;
    _sessionLeaderboard = [];
  }

  // ==================== JEU ====================

  /// Charger la question actuelle
  Future<bool> loadCurrentQuestion() async {
    if (_currentSession == null) return false;
    
    _setLoading(true);
    
    final response = await _api.getCurrentQuestion(_currentSession!.code);
    
    _setLoading(false);
    
    if (response.success && response.data != null) {
      if (response.data!.finished) {
        _gameFinished = true;
        _currentQuestion = null;
        notifyListeners();
        return false;
      }
      
      _currentQuestion = response.data!.question;
      _questionNumber = response.data!.questionNumber ?? 0;
      _totalQuestions = response.data!.totalQuestions ?? 0;
      _lastAnswer = null;
      notifyListeners();
      return true;
    }
    
    _setError(response.errorMessage);
    return false;
  }

  /// Soumettre une réponse
  Future<AnswerResult?> submitAnswer({
    required int bookId,
    int? chapter,
    int? verse,
    required double responseTime,
  }) async {
    if (_currentSession == null || _currentQuestion == null) return null;
    
    _setLoading(true);
    
    final response = await _api.submitAnswer(
      sessionCode: _currentSession!.code,
      questionId: _currentQuestion!.id,
      bookId: bookId,
      chapter: chapter,
      verse: verse,
      responseTime: responseTime,
    );
    
    _setLoading(false);
    
    if (response.success && response.data != null) {
      _lastAnswer = response.data;
      _sessionScore += response.data!.pointsEarned;
      
      // Mettre à jour les scores d'équipe en temps réel
      if (response.data!.teamData != null) {
        _currentTeamScore = response.data!.teamData!['team_score'] ?? _currentTeamScore;
        _currentTeamName = response.data!.teamData!['team_name'] ?? _currentTeamName;
      }
      if (response.data!.allTeamsScores != null) {
        _allTeamsScores = response.data!.allTeamsScores!;
      }
      
      notifyListeners();
      return response.data;
    }
    
    _setError(response.errorMessage);
    return null;
  }

  /// Passer à la question suivante
  Future<bool> nextQuestion() async {
    return await loadCurrentQuestion();
  }

  /// Quitter la session
  void leaveSession() {
    _currentSession = null;
    _resetGameState();
    notifyListeners();
  }

  // ==================== DONNÉES ====================

  /// Charger les livres bibliques
  Future<void> loadBooks() async {
    if (_books.isNotEmpty) return;
    
    final response = await _api.getBooks();
    if (response.success && response.data != null) {
      _books = response.data!;
      notifyListeners();
    }
  }

  /// Charger les difficultés
  Future<void> loadDifficulties() async {
    if (_difficulties.isNotEmpty) return;
    
    final response = await _api.getDifficulties();
    if (response.success && response.data != null) {
      _difficulties = response.data!;
      notifyListeners();
    }
  }

  /// Charger les équipes
  Future<void> loadTeams() async {
    final response = await _api.getTeams();
    if (response.success && response.data != null) {
      _teams = response.data!;
      notifyListeners();
    }
  }

  /// Charger le classement global
  Future<void> loadLeaderboard() async {
    final response = await _api.getLeaderboard();
    if (response.success && response.data != null) {
      _leaderboard = response.data!;
      notifyListeners();
    }
  }

  /// Rechercher un livre par nom
  BibleBook? findBookByName(String name) {
    try {
      return _books.firstWhere(
        (b) => b.name.toLowerCase() == name.toLowerCase(),
      );
    } catch (e) {
      return null;
    }
  }

  /// Filtrer les livres par testament
  List<BibleBook> getBooksByTestament(String testament) {
    return _books.where((b) => b.testament == testament).toList();
  }

  /// Charger la question suivante (alias)
  Future<void> getNextQuestion() async {
    await loadCurrentQuestion();
  }

  /// Charger les livres bibliques (alias)
  Future<void> loadBibleBooks() async {
    await loadBooks();
  }

  /// Soumettre une réponse avec questionId
  Future<AnswerResult?> submitAnswerWithQuestion({
    required int questionId,
    int? bookId,
    int? chapter,
    int? verse,
  }) async {
    return await submitAnswer(
      bookId: bookId ?? 0,
      chapter: chapter,
      verse: verse,
      responseTime: 0,
    );
  }

  /// Charger le classement de session
  Future<void> loadSessionLeaderboard() async {
    if (_currentSession == null) {
      await loadLeaderboard();
      return;
    }
    final response = await _api.getSessionLeaderboard(_currentSession!.code);
    if (response.success && response.data != null) {
      final gameMode = response.data!['game_mode'] ?? 'solo';
      _sessionGameMode = gameMode;
      
      final leaderboardData = response.data!['leaderboard'];
      if (leaderboardData is List) {
        _sessionLeaderboard = leaderboardData
            .map((e) => LeaderboardEntry.fromJson(e as Map<String, dynamic>))
            .toList();
        
        // Aussi mettre à jour les scores d'équipe en temps réel
        if (gameMode == 'team') {
          _allTeamsScores = leaderboardData
              .map((e) => {
                    'id': e['id'] ?? 0,
                    'name': e['name'] ?? '',
                    'score': e['score'] ?? e['total_points'] ?? 0,
                    'color': e['color'] ?? '#3498db',
                  })
              .toList();
        }
        
        notifyListeners();
      }
    }
  }

  /// Rejoindre une équipe (global, pas dans une session)
  Future<bool> joinTeam(int teamId) async {
    _setLoading(true);
    _setError(null);
    
    final response = await _api.joinTeam(teamId);
    
    _setLoading(false);
    
    if (response.success && response.data != null) {
      _player = response.data;
      notifyListeners();
      return true;
    }
    
    _setError(response.errorMessage);
    return false;
  }

  /// Quitter une équipe (global)
  Future<bool> leaveTeam() async {
    _setLoading(true);
    _setError(null);
    
    final response = await _api.leaveTeam();
    
    _setLoading(false);
    
    if (response.success && response.data != null) {
      _player = response.data;
      notifyListeners();
      return true;
    }
    
    _setError(response.errorMessage);
    return false;
  }
}
