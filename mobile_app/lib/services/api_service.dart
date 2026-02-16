import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../models/offline_data.dart';

/// Service API pour communiquer avec le backend Odoo
class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  String? _token;
  Player? _currentPlayer;

  String? get token => _token;
  Player? get currentPlayer => _currentPlayer;
  bool get isAuthenticated => _token != null && _currentPlayer != null;

  /// Initialiser le service (charger le token sauvegardé)
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(AppConfig.tokenKey);
    
    final playerJson = prefs.getString(AppConfig.playerKey);
    if (playerJson != null) {
      try {
        _currentPlayer = Player.fromJson(jsonDecode(playerJson));
      } catch (e) {
        _currentPlayer = null;
      }
    }
  }

  /// Sauvegarder les credentials
  Future<void> _saveCredentials(String token, Player player) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConfig.tokenKey, token);
    await prefs.setString(AppConfig.playerKey, jsonEncode(player.toJson()));
    _token = token;
    _currentPlayer = player;
  }

  /// Effacer les credentials
  Future<void> _clearCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConfig.tokenKey);
    await prefs.remove(AppConfig.playerKey);
    _token = null;
    _currentPlayer = null;
  }

  /// Headers par défaut
  Map<String, String> get _headers {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (_token != null) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  /// Effectuer une requête GET
  Future<ApiResponse> _get(String endpoint) async {
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.fullApiUrl}$endpoint'),
        headers: _headers,
      ).timeout(AppConfig.connectionTimeout);
      
      return _parseResponse(response);
    } on SocketException {
      return ApiResponse.error('Pas de connexion internet');
    } on http.ClientException {
      return ApiResponse.error('Erreur de connexion au serveur');
    } catch (e) {
      return ApiResponse.error('Erreur: $e');
    }
  }

  /// Effectuer une requête POST
  Future<ApiResponse> _post(String endpoint, [Map<String, dynamic>? body]) async {
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.fullApiUrl}$endpoint'),
        headers: _headers,
        body: body != null ? jsonEncode(body) : null,
      ).timeout(AppConfig.connectionTimeout);
      
      return _parseResponse(response);
    } on SocketException {
      return ApiResponse.error('Pas de connexion internet');
    } on http.ClientException {
      return ApiResponse.error('Erreur de connexion au serveur');
    } catch (e) {
      return ApiResponse.error('Erreur: $e');
    }
  }

  /// Parser la réponse
  ApiResponse _parseResponse(http.Response response) {
    try {
      final data = jsonDecode(response.body);
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (data['success'] == true) {
          return ApiResponse.success(data['data'], data['message']);
        }
      }
      
      // Erreur
      final error = data['error'];
      if (error is Map) {
        return ApiResponse.error(
          error['message'] ?? 'Erreur inconnue',
          error['code'],
        );
      }
      return ApiResponse.error(data['message'] ?? 'Erreur inconnue');
    } catch (e) {
      return ApiResponse.error('Erreur de parsing: $e');
    }
  }

  // ==================== AUTHENTIFICATION ====================

  /// Inscription / Connexion d'un joueur
  Future<ApiResponse<AuthResult>> register(String name, {String? email, String? deviceId}) async {
    final response = await _post('/auth/register', {
      'name': name,
      if (email != null) 'email': email,
      if (deviceId != null) 'device_id': deviceId,
    });

    if (response.success && response.data != null) {
      final token = response.data['token'];
      final player = Player.fromJson(response.data['player']);
      await _saveCredentials(token, player);
      
      return ApiResponse.success(
        AuthResult(token: token, player: player),
        response.message,
      );
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Erreur d\'inscription');
  }

  /// Déconnexion
  Future<ApiResponse> logout() async {
    final response = await _post('/auth/logout');
    await _clearCredentials();
    return response;
  }

  /// Récupérer le profil actuel
  Future<ApiResponse<Player>> getCurrentPlayer() async {
    final response = await _get('/auth/me');
    
    if (response.success && response.data != null) {
      final player = Player.fromJson(response.data['player']);
      _currentPlayer = player;
      return ApiResponse.success(player);
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Erreur de récupération du profil');
  }

  // ==================== SESSIONS ====================

  /// Créer une session depuis l'app mobile
  Future<ApiResponse<GameSession>> createSession({
    required String name,
    required String gameMode,
    required String difficultyCode,
    required int questionCount,
    List<int> teamIds = const [],
  }) async {
    final response = await _post('/sessions/create', {
      'name': name,
      'game_mode': gameMode,
      'difficulty_code': difficultyCode,
      'question_count': questionCount,
      if (teamIds.isNotEmpty) 'team_ids': teamIds,
    });

    if (response.success && response.data != null) {
      return ApiResponse.success(GameSession.fromJson(response.data['session']));
    }

    return ApiResponse.error(response.errorMessage ?? 'Erreur de création');
  }

  /// Liste des sessions actives
  Future<ApiResponse<List<GameSession>>> getSessions() async {
    final response = await _get('/sessions');
    
    if (response.success && response.data != null) {
      final sessions = (response.data['sessions'] as List)
          .map((s) => GameSession.fromJson(s))
          .toList();
      return ApiResponse.success(sessions);
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Erreur');
  }

  /// Détails d'une session par code
  Future<ApiResponse<GameSession>> getSessionByCode(String code) async {
    final response = await _get('/sessions/$code');
    
    if (response.success && response.data != null) {
      return ApiResponse.success(GameSession.fromJson(response.data['session']));
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Session non trouvée');
  }

  /// Rejoindre une session
  Future<ApiResponse<GameSession>> joinSession(String code, {int? teamId}) async {
    final response = await _post('/sessions/$code/join', {
      if (teamId != null) 'team_id': teamId,
    });
    
    if (response.success && response.data != null) {
      return ApiResponse.success(GameSession.fromJson(response.data['session']));
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Impossible de rejoindre');
  }

  /// Obtenir la question actuelle
  Future<ApiResponse<QuestionResponse>> getCurrentQuestion(String code) async {
    final response = await _get('/sessions/$code/question');
    
    if (response.success && response.data != null) {
      final finished = response.data['finished'] ?? false;
      
      if (finished) {
        return ApiResponse.success(QuestionResponse(
          finished: true,
          leaderboard: response.data['leaderboard'],
        ));
      }
      
      return ApiResponse.success(QuestionResponse(
        finished: false,
        question: GameQuestion.fromJson(response.data['question']),
        questionNumber: response.data['question_number'] ?? 1,
        totalQuestions: response.data['total_questions'] ?? 10,
        alreadyAnswered: response.data['already_answered'] ?? false,
      ));
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Erreur');
  }

  /// Soumettre une réponse
  Future<ApiResponse<AnswerResult>> submitAnswer({
    required String sessionCode,
    required int questionId,
    required int bookId,
    int? chapter,
    int? verse,
    double responseTime = 0,
  }) async {
    final response = await _post('/sessions/$sessionCode/answer', {
      'question_id': questionId,
      'answer': {
        'book_id': bookId,
        if (chapter != null) 'chapter': chapter,
        if (verse != null) 'verse': verse,
      },
      'response_time': responseTime,
    });
    
    if (response.success && response.data != null) {
      return ApiResponse.success(AnswerResult.fromJson(response.data));
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Erreur');
  }

  /// Classement d'une session
  Future<ApiResponse<Map<String, dynamic>>> getSessionLeaderboard(String code) async {
    final response = await _get('/sessions/$code/leaderboard');
    
    if (response.success && response.data != null) {
      return ApiResponse.success(response.data);
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Erreur');
  }

  // ==================== DONNÉES ====================

  /// Liste des livres bibliques
  Future<ApiResponse<List<BibleBook>>> getBooks() async {
    final response = await _get('/books');
    
    if (response.success && response.data != null) {
      final books = (response.data['books'] as List)
          .map((b) => BibleBook.fromJson(b))
          .toList();
      return ApiResponse.success(books);
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Erreur');
  }

  /// Liste des difficultés
  Future<ApiResponse<List<Difficulty>>> getDifficulties() async {
    final response = await _get('/difficulties');
    
    if (response.success && response.data != null) {
      final difficulties = (response.data['difficulties'] as List)
          .map((d) => Difficulty.fromJson(d))
          .toList();
      return ApiResponse.success(difficulties);
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Erreur');
  }

  /// Liste des équipes
  Future<ApiResponse<List<Team>>> getTeams() async {
    final response = await _get('/teams');
    
    if (response.success && response.data != null) {
      final teams = (response.data['teams'] as List)
          .map((t) => Team.fromJson(t))
          .toList();
      return ApiResponse.success(teams);
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Erreur');
  }

  /// Rejoindre une équipe (global, pas dans une session)
  Future<ApiResponse<Player>> joinTeam(int teamId) async {
    final response = await _post('/teams/$teamId/join');
    
    if (response.success && response.data != null) {
      final player = Player.fromJson(response.data['player']);
      _currentPlayer = player;
      return ApiResponse.success(player, response.message);
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Impossible de rejoindre l\'équipe');
  }

  /// Quitter une équipe (global)
  Future<ApiResponse<Player>> leaveTeam() async {
    final response = await _post('/teams/leave');
    
    if (response.success && response.data != null) {
      final player = Player.fromJson(response.data['player']);
      _currentPlayer = player;
      return ApiResponse.success(player, response.message);
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Impossible de quitter l\'équipe');
  }

  /// Classement global
  Future<ApiResponse<List<LeaderboardEntry>>> getLeaderboard({int limit = 50}) async {
    final response = await _get('/leaderboard?limit=$limit');
    
    if (response.success && response.data != null) {
      final entries = (response.data['players'] as List)
          .map((e) => LeaderboardEntry.fromJson(e))
          .toList();
      return ApiResponse.success(entries);
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Erreur');
  }

  /// Liste des trophées
  Future<ApiResponse<List<Trophy>>> getTrophies() async {
    final response = await _get('/trophies');
    
    if (response.success && response.data != null) {
      final trophies = (response.data['trophies'] as List)
          .map((t) => Trophy.fromJson(t))
          .toList();
      return ApiResponse.success(trophies);
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Erreur');
  }

  /// Vérification de santé
  Future<bool> checkHealth() async {
    final response = await _get('/health');
    return response.success;
  }

  // ==================== MODE HORS LIGNE ====================

  /// Récupère les livres de la Bible (wrapper pour getBibleBooks)
  Future<List<BibleBook>> getBibleBooks() async {
    final response = await getBooks();
    return response.data ?? [];
  }

  /// Récupère des questions pour le mode hors ligne
  Future<List<OfflineQuestion>> getOfflineQuestions({int count = 50}) async {
    final response = await _get('/offline/questions?count=$count');
    
    if (response.success && response.data != null) {
      final questions = (response.data['questions'] as List)
          .map((q) => OfflineQuestion.fromJson(q))
          .toList();
      return questions;
    }
    
    return [];
  }

  /// Synchronise un score hors ligne
  Future<bool> syncOfflineScore(PendingScore score) async {
    final response = await _post('/offline/sync-score', score.toApiFormat());
    return response.success;
  }

  /// Synchronise plusieurs scores hors ligne
  Future<ApiResponse<SyncResultData>> syncOfflineScores(List<PendingScore> scores) async {
    final response = await _post('/offline/sync-scores', {
      'scores': scores.map((s) => s.toApiFormat()).toList(),
    });
    
    if (response.success && response.data != null) {
      return ApiResponse.success(SyncResultData.fromJson(response.data));
    }
    
    return ApiResponse.error(response.errorMessage ?? 'Erreur de synchronisation');
  }
}

/// Réponse API générique
class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? message;
  final String? errorMessage;
  final String? errorCode;

  ApiResponse._({
    required this.success,
    this.data,
    this.message,
    this.errorMessage,
    this.errorCode,
  });

  factory ApiResponse.success(T data, [String? message]) {
    return ApiResponse._(success: true, data: data, message: message);
  }

  factory ApiResponse.error(String message, [String? code]) {
    return ApiResponse._(success: false, errorMessage: message, errorCode: code);
  }
}

/// Résultat d'authentification
class AuthResult {
  final String token;
  final Player player;

  AuthResult({required this.token, required this.player});
}

/// Réponse de question
class QuestionResponse {
  final bool finished;
  final GameQuestion? question;
  final int? questionNumber;
  final int? totalQuestions;
  final bool? alreadyAnswered;
  final dynamic leaderboard;

  QuestionResponse({
    required this.finished,
    this.question,
    this.questionNumber,
    this.totalQuestions,
    this.alreadyAnswered,
    this.leaderboard,
  });
}

/// Résultat de synchronisation depuis l'API
class SyncResultData {
  final int synced;
  final int failed;
  final int totalPoints;
  final List<String> errors;

  SyncResultData({
    required this.synced,
    required this.failed,
    required this.totalPoints,
    required this.errors,
  });

  factory SyncResultData.fromJson(Map<String, dynamic> json) {
    return SyncResultData(
      synced: json['synced_count'] ?? json['synced'] ?? 0,
      failed: json['failed'] ?? 0,
      totalPoints: json['total_points_added'] ?? json['total_points'] ?? 0,
      errors: (json['errors'] as List?)?.cast<String>() ?? [],
    );
  }
}
