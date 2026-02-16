/// Modèle représentant une session de jeu
import 'package:flutter/material.dart';

class GameSession {
  final int id;
  final String name;
  final String code;
  final String state;
  final String gameMode;
  final Difficulty? difficulty;
  final int questionCount;
  final int currentQuestion;
  final int timePerQuestion;
  final int playerCount;
  final double? progressPercent;
  final int? questionsGenerated;
  final List<SessionTeam>? teams;
  final List<SessionPlayer>? players;

  GameSession({
    required this.id,
    required this.name,
    required this.code,
    required this.state,
    required this.gameMode,
    this.difficulty,
    this.questionCount = 10,
    this.currentQuestion = 1,
    this.timePerQuestion = 60,
    this.playerCount = 0,
    this.progressPercent,
    this.questionsGenerated,
    this.teams,
    this.players,
  });

  factory GameSession.fromJson(Map<String, dynamic> json) {
    return GameSession(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      code: json['code'] ?? '',
      state: json['state'] ?? 'draft',
      gameMode: json['game_mode'] ?? 'solo',
      difficulty: json['difficulty'] != null 
          ? Difficulty.fromJson(json['difficulty']) 
          : null,
      questionCount: json['question_count'] ?? 10,
      currentQuestion: json['current_question'] ?? 1,
      timePerQuestion: json['time_per_question'] ?? 60,
      playerCount: json['player_count'] ?? 0,
      progressPercent: json['progress_percent']?.toDouble(),
      questionsGenerated: json['questions_generated'],
      teams: json['teams'] != null
          ? (json['teams'] as List).map((t) => SessionTeam.fromJson(t)).toList()
          : null,
      players: json['players'] != null
          ? (json['players'] as List).map((p) => SessionPlayer.fromJson(p)).toList()
          : null,
    );
  }

  bool get isTeamMode => gameMode == 'team';
  bool get isSoloMode => gameMode == 'solo';
  bool get isRunning => state == 'running';
  bool get isReady => state == 'ready';
  bool get isFinished => state == 'finished';
  bool get canJoin => state == 'draft' || state == 'ready' || state == 'running';

  String get stateLabel {
    switch (state) {
      case 'draft': return 'Brouillon';
      case 'ready': return 'Prête';
      case 'running': return 'En cours';
      case 'paused': return 'En pause';
      case 'finished': return 'Terminée';
      case 'cancelled': return 'Annulée';
      default: return state;
    }
  }

  String get gameModeLabel => isTeamMode ? 'Équipe' : 'Solo';
}

/// Équipe dans une session
class SessionTeam {
  final int id;
  final int teamId;
  final String name;
  final String? color;
  final int score;
  final int playerCount;
  final bool isWinner;
  final List<String>? playerNames;

  SessionTeam({
    required this.id,
    required this.teamId,
    required this.name,
    this.color,
    this.score = 0,
    this.playerCount = 0,
    this.isWinner = false,
    this.playerNames,
  });

  factory SessionTeam.fromJson(Map<String, dynamic> json) {
    // team_id peut être un int simple ou une liste [id, name] (format Odoo)
    int teamId = 0;
    final rawTeamId = json['team_id'];
    if (rawTeamId is int) {
      teamId = rawTeamId;
    } else if (rawTeamId is List && rawTeamId.isNotEmpty) {
      teamId = rawTeamId[0] is int ? rawTeamId[0] : 0;
    }

    return SessionTeam(
      id: json['id'] ?? 0,
      teamId: teamId,
      name: json['name'] ?? '',
      color: json['color'],
      score: json['score'] ?? 0,
      playerCount: json['player_count'] ?? 0,
      isWinner: json['is_winner'] ?? false,
      playerNames: json['player_names'] != null
          ? List<String>.from(json['player_names'])
          : null,
    );
  }

  /// Parse la couleur hex en Color
  Color toColor() {
    if (color == null) return const Color(0xFF3498DB);
    try {
      final hex = color!.replaceFirst('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return const Color(0xFF3498DB);
    }
  }
}

/// Joueur dans une session (simplifié)
class SessionPlayer {
  final int id;
  final String name;

  SessionPlayer({
    required this.id,
    required this.name,
  });

  factory SessionPlayer.fromJson(Map<String, dynamic> json) {
    return SessionPlayer(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
    );
  }
}

/// Niveau de difficulté
class Difficulty {
  final int id;
  final String name;
  final String code;
  final String? description;
  final int timePerQuestion;
  final int pointsCorrect;
  final int pointsPartial;
  final double pointsMultiplier;

  Difficulty({
    required this.id,
    required this.name,
    required this.code,
    this.description,
    this.timePerQuestion = 60,
    this.pointsCorrect = 10,
    this.pointsPartial = 5,
    this.pointsMultiplier = 1.0,
  });

  factory Difficulty.fromJson(Map<String, dynamic> json) {
    return Difficulty(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      code: json['code'] ?? 'easy',
      description: json['description'],
      timePerQuestion: json['time_per_question'] ?? 60,
      pointsCorrect: json['points_correct'] ?? 10,
      pointsPartial: json['points_partial'] ?? 5,
      pointsMultiplier: (json['points_multiplier'] ?? 1.0).toDouble(),
    );
  }

  String get icon {
    switch (code) {
      case 'hard': return '🔥';
      case 'medium': return '⚡';
      default: return '🌱';
    }
  }
}

/// Question de jeu
class GameQuestion {
  final int id;
  final int sequence;
  final String verseText;
  final int timeLimit;
  final String difficulty;
  final int pointsPossible;

  GameQuestion({
    required this.id,
    required this.sequence,
    required this.verseText,
    this.timeLimit = 60,
    this.difficulty = 'easy',
    this.pointsPossible = 10,
  });

  factory GameQuestion.fromJson(Map<String, dynamic> json) {
    return GameQuestion(
      id: json['id'] ?? 0,
      sequence: json['sequence'] ?? 0,
      verseText: json['verse_text'] ?? '',
      timeLimit: json['time_limit'] ?? 60,
      difficulty: json['difficulty'] ?? 'easy',
      pointsPossible: json['points_possible'] ?? 10,
    );
  }

  // Alias pour compatibilité
  String get difficultyName {
    switch (difficulty) {
      case 'easy': return 'Facile';
      case 'medium': return 'Moyen';
      case 'hard': return 'Difficile';
      case 'expert': return 'Expert';
      default: return difficulty;
    }
  }
  int get basePoints => pointsPossible;
}

/// Réponse soumise
class AnswerResult {
  final bool correct;
  final bool partial;
  final int pointsEarned;
  final Map<String, dynamic>? correctAnswer;
  final bool? bookCorrectValue;
  final bool? chapterCorrectValue;
  final bool? verseCorrectValue;
  // Données d'équipe
  final Map<String, dynamic>? teamData;
  final List<Map<String, dynamic>>? allTeamsScores;

  AnswerResult({
    required this.correct,
    this.partial = false,
    this.pointsEarned = 0,
    this.correctAnswer,
    this.bookCorrectValue,
    this.chapterCorrectValue,
    this.verseCorrectValue,
    this.teamData,
    this.allTeamsScores,
  });

  factory AnswerResult.fromJson(Map<String, dynamic> json) {
    return AnswerResult(
      correct: json['correct'] ?? false,
      partial: json['partial'] ?? false,
      pointsEarned: json['points_earned'] ?? 0,
      correctAnswer: json['correct_answer'],
      bookCorrectValue: json['book_correct'],
      chapterCorrectValue: json['chapter_correct'],
      verseCorrectValue: json['verse_correct'],
      teamData: json['team'] != null ? Map<String, dynamic>.from(json['team']) : null,
      allTeamsScores: json['all_teams'] != null
          ? (json['all_teams'] as List).map((t) => Map<String, dynamic>.from(t)).toList()
          : null,
    );
  }

  // Alias pour compatibilité
  bool get isCorrect => correct;
  bool get isPartial => partial;
  bool get bookCorrect => bookCorrectValue ?? false;
  bool get chapterCorrect => chapterCorrectValue ?? false;
  bool get verseCorrect => verseCorrectValue ?? false;
  
  String get correctAnswerString {
    if (correctAnswer == null) return 'Réponse inconnue';
    final book = correctAnswer!['book'] ?? '';
    final chapter = correctAnswer!['chapter'] ?? '';
    final verse = correctAnswer!['verse'] ?? '';
    return '$book $chapter:$verse';
  }
}

/// Entrée du classement (joueur ou équipe)
class LeaderboardEntry {
  final int rank;
  final int id;
  final String name;
  final int? level;
  final String? playerRank;
  final int totalPoints;
  final double? accuracyRate;
  final int? trophyCount;
  final int? bestStreak;
  final int? score; // Pour le classement de session
  final int? gamesPlayedValue;
  // Champs équipe
  final bool isTeam;
  final String? color;
  final int? playerCount;
  final List<String>? playerNames;
  final bool? isWinner;

  LeaderboardEntry({
    required this.rank,
    required this.id,
    required this.name,
    this.level,
    this.playerRank,
    required this.totalPoints,
    this.accuracyRate,
    this.trophyCount,
    this.bestStreak,
    this.score,
    this.gamesPlayedValue,
    this.isTeam = false,
    this.color,
    this.playerCount,
    this.playerNames,
    this.isWinner,
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) {
    return LeaderboardEntry(
      rank: json['rank'] ?? 0,
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      level: json['level'],
      playerRank: json['player_rank'],
      totalPoints: json['total_points'] ?? json['score'] ?? 0,
      accuracyRate: json['accuracy_rate']?.toDouble(),
      trophyCount: json['trophy_count'],
      bestStreak: json['best_streak'],
      score: json['score'],
      gamesPlayedValue: json['games_played'],
      isTeam: json['is_team'] ?? false,
      color: json['color'],
      playerCount: json['player_count'],
      playerNames: json['player_names'] != null
          ? List<String>.from(json['player_names'])
          : null,
      isWinner: json['is_winner'],
    );
  }

  // Alias pour compatibilité
  String get playerName => name;
  int get playerId => id;
  int get gamesPlayed => gamesPlayedValue ?? 0;
  String get rankLabel {
    if (playerRank != null) return playerRank!;
    switch (rank) {
      case 1: return '🥇 Champion';
      case 2: return '🥈 Vice-champion';
      case 3: return '🥉 Troisième';
      default: return '#$rank';
    }
  }

  /// Parse la couleur hex en Color
  Color toColor() {
    if (color == null) return const Color(0xFF3498DB);
    try {
      final hex = color!.replaceFirst('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return const Color(0xFF3498DB);
    }
  }
}
