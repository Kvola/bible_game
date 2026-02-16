import 'package:uuid/uuid.dart';

/// Question stockée pour le mode hors ligne
class OfflineQuestion {
  final dynamic id;
  final String verseText;
  final int bookId;
  final String bookName;
  final int chapter;
  final int verse;
  final String difficulty;
  final String difficultyName;
  final int basePoints;
  final int timeLimit;
  final bool answered;

  static const Map<String, String> _difficultyLabels = {
    'easy': 'Facile',
    'medium': 'Moyen',
    'hard': 'Difficile',
  };

  OfflineQuestion({
    required this.id,
    required this.verseText,
    required this.bookId,
    required this.bookName,
    required this.chapter,
    required this.verse,
    required this.difficulty,
    required this.difficultyName,
    required this.basePoints,
    required this.timeLimit,
    this.answered = false,
  });

  factory OfflineQuestion.fromJson(Map<String, dynamic> json) {
    final diffCode = json['difficulty'] ?? 'easy';
    return OfflineQuestion(
      id: json['id'] ?? 0,
      verseText: json['verse_text'] ?? json['verseText'] ?? '',
      bookId: json['book_id'] ?? json['bookId'] ?? 0,
      bookName: json['book_name'] ?? json['bookName'] ?? '',
      chapter: json['chapter'] ?? 0,
      verse: json['verse_number'] ?? json['verse'] ?? 0,
      difficulty: diffCode,
      difficultyName: json['difficulty_name'] ?? json['difficultyName'] ?? _difficultyLabels[diffCode] ?? 'Facile',
      basePoints: json['points_correct'] ?? json['base_points'] ?? json['basePoints'] ?? 10,
      timeLimit: json['time_limit'] ?? json['timeLimit'] ?? 60,
      answered: json['answered'] ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'verseText': verseText,
    'bookId': bookId,
    'bookName': bookName,
    'chapter': chapter,
    'verse': verse,
    'difficulty': difficulty,
    'difficultyName': difficultyName,
    'basePoints': basePoints,
    'timeLimit': timeLimit,
    'answered': answered,
  };

  OfflineQuestion copyWith({
    dynamic id,
    String? verseText,
    int? bookId,
    String? bookName,
    int? chapter,
    int? verse,
    String? difficulty,
    String? difficultyName,
    int? basePoints,
    int? timeLimit,
    bool? answered,
  }) {
    return OfflineQuestion(
      id: id ?? this.id,
      verseText: verseText ?? this.verseText,
      bookId: bookId ?? this.bookId,
      bookName: bookName ?? this.bookName,
      chapter: chapter ?? this.chapter,
      verse: verse ?? this.verse,
      difficulty: difficulty ?? this.difficulty,
      difficultyName: difficultyName ?? this.difficultyName,
      basePoints: basePoints ?? this.basePoints,
      timeLimit: timeLimit ?? this.timeLimit,
      answered: answered ?? this.answered,
    );
  }

  /// Vérifie la réponse et calcule les points
  AnswerEvaluation evaluateAnswer({
    required int? answeredBookId,
    required int? answeredChapter,
    required int? answeredVerse,
    required int timeRemaining,
  }) {
    final bookCorrect = answeredBookId == bookId;
    final chapterCorrect = bookCorrect && answeredChapter == chapter;
    final verseCorrect = chapterCorrect && answeredVerse == verse;

    int points = 0;
    if (bookCorrect) {
      points += basePoints;
      if (chapterCorrect) {
        points += (basePoints * 0.5).round();
        if (verseCorrect) {
          points += (basePoints * 0.3).round();
        }
      }
      // Bonus temps
      if (timeRemaining > 0) {
        points += (timeRemaining * 0.1).round();
      }
    }

    return AnswerEvaluation(
      isCorrect: verseCorrect,
      isPartial: bookCorrect && !verseCorrect,
      bookCorrect: bookCorrect,
      chapterCorrect: chapterCorrect,
      verseCorrect: verseCorrect,
      pointsEarned: points,
      correctAnswer: '$bookName $chapter:$verse',
    );
  }
}

/// Résultat de l'évaluation d'une réponse
class AnswerEvaluation {
  final bool isCorrect;
  final bool isPartial;
  final bool bookCorrect;
  final bool chapterCorrect;
  final bool verseCorrect;
  final int pointsEarned;
  final String correctAnswer;

  AnswerEvaluation({
    required this.isCorrect,
    required this.isPartial,
    required this.bookCorrect,
    required this.chapterCorrect,
    required this.verseCorrect,
    required this.pointsEarned,
    required this.correctAnswer,
  });
}

/// Score en attente de synchronisation
class PendingScore {
  final String id;
  final int questionId;
  final int? bookId;
  final int? chapter;
  final int? verse;
  final int pointsEarned;
  final bool isCorrect;
  final bool isPartial;
  final int timeRemaining;
  final DateTime answeredAt;
  final String difficulty;

  PendingScore({
    String? id,
    required this.questionId,
    this.bookId,
    this.chapter,
    this.verse,
    required this.pointsEarned,
    required this.isCorrect,
    required this.isPartial,
    required this.timeRemaining,
    required this.difficulty,
    DateTime? answeredAt,
  }) : id = id ?? const Uuid().v4(),
       answeredAt = answeredAt ?? DateTime.now();

  factory PendingScore.fromJson(Map<String, dynamic> json) {
    return PendingScore(
      id: json['id'],
      questionId: json['questionId'] ?? json['question_id'] ?? 0,
      bookId: json['bookId'] ?? json['book_id'],
      chapter: json['chapter'],
      verse: json['verse'],
      pointsEarned: json['pointsEarned'] ?? json['points_earned'] ?? 0,
      isCorrect: json['isCorrect'] ?? json['is_correct'] ?? false,
      isPartial: json['isPartial'] ?? json['is_partial'] ?? false,
      timeRemaining: json['timeRemaining'] ?? json['time_remaining'] ?? 0,
      difficulty: json['difficulty'] ?? 'easy',
      answeredAt: json['answeredAt'] != null
          ? DateTime.parse(json['answeredAt'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'questionId': questionId,
    'bookId': bookId,
    'chapter': chapter,
    'verse': verse,
    'pointsEarned': pointsEarned,
    'isCorrect': isCorrect,
    'isPartial': isPartial,
    'timeRemaining': timeRemaining,
    'difficulty': difficulty,
    'answeredAt': answeredAt.toIso8601String(),
  };

  /// Convertit en format API pour la synchronisation
  Map<String, dynamic> toApiFormat() => {
    'offline_id': id,
    'book_id': bookId,
    'chapter': chapter,
    'verse': verse,
    'points': pointsEarned,
    'is_correct': isCorrect,
    'is_partial': isPartial,
    'response_time': timeRemaining,
    'difficulty': difficulty,
    'played_at': answeredAt.toIso8601String(),
  };
}

/// Statistiques du mode hors ligne
class OfflineStats {
  final int totalPoints;
  final int questionsAnswered;
  final int correctAnswers;
  final int currentStreak;
  final int bestStreak;

  OfflineStats({
    required this.totalPoints,
    required this.questionsAnswered,
    required this.correctAnswers,
    required this.currentStreak,
    required this.bestStreak,
  });

  factory OfflineStats.empty() => OfflineStats(
    totalPoints: 0,
    questionsAnswered: 0,
    correctAnswers: 0,
    currentStreak: 0,
    bestStreak: 0,
  );

  factory OfflineStats.fromJson(Map<String, dynamic> json) {
    return OfflineStats(
      totalPoints: json['totalPoints'] ?? 0,
      questionsAnswered: json['questionsAnswered'] ?? 0,
      correctAnswers: json['correctAnswers'] ?? 0,
      currentStreak: json['currentStreak'] ?? 0,
      bestStreak: json['bestStreak'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'totalPoints': totalPoints,
    'questionsAnswered': questionsAnswered,
    'correctAnswers': correctAnswers,
    'currentStreak': currentStreak,
    'bestStreak': bestStreak,
  };

  OfflineStats copyWith({
    int? totalPoints,
    int? questionsAnswered,
    int? correctAnswers,
    int? currentStreak,
    int? bestStreak,
  }) {
    return OfflineStats(
      totalPoints: totalPoints ?? this.totalPoints,
      questionsAnswered: questionsAnswered ?? this.questionsAnswered,
      correctAnswers: correctAnswers ?? this.correctAnswers,
      currentStreak: currentStreak ?? this.currentStreak,
      bestStreak: bestStreak ?? this.bestStreak,
    );
  }

  double get accuracyRate =>
      questionsAnswered > 0 ? (correctAnswers / questionsAnswered) * 100 : 0;
}

/// État de la synchronisation
enum SyncStatus {
  idle,
  syncing,
  success,
  error,
}

/// Résultat de la synchronisation
class SyncResult {
  final bool success;
  final int scoresSynced;
  final int scoresFailed;
  final String? errorMessage;

  SyncResult({
    required this.success,
    this.scoresSynced = 0,
    this.scoresFailed = 0,
    this.errorMessage,
  });

  factory SyncResult.success(int synced) => SyncResult(
    success: true,
    scoresSynced: synced,
  );

  factory SyncResult.error(String message) => SyncResult(
    success: false,
    errorMessage: message,
  );

  factory SyncResult.partial(int synced, int failed) => SyncResult(
    success: false,
    scoresSynced: synced,
    scoresFailed: failed,
  );
}
