/// Modèle représentant un joueur
class Player {
  final int id;
  final String name;
  final String? email;
  final int level;
  final String rank;
  final Team? team;
  final PlayerStats? stats;
  final List<PlayerTrophy>? trophies;

  Player({
    required this.id,
    required this.name,
    this.email,
    this.level = 1,
    this.rank = 'beginner',
    this.team,
    this.stats,
    this.trophies,
  });

  factory Player.fromJson(Map<String, dynamic> json) {
    return Player(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      email: json['email'],
      level: json['level'] ?? 1,
      rank: json['rank'] ?? 'beginner',
      team: json['team'] != null ? Team.fromJson(json['team']) : null,
      stats: json['stats'] != null ? PlayerStats.fromJson(json['stats']) : null,
      trophies: json['trophies'] != null
          ? (json['trophies'] as List).map((t) => PlayerTrophy.fromJson(t)).toList()
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'level': level,
    'rank': rank,
    'team': team?.toJson(),
    'stats': stats?.toJson(),
  };

  String get rankLabel {
    switch (rank) {
      case 'master': return '🏆 Maître';
      case 'expert': return '⭐ Expert';
      case 'advanced': return '🎯 Avancé';
      case 'intermediate': return '📚 Intermédiaire';
      default: return '🌱 Débutant';
    }
  }
}

/// Statistiques d'un joueur
class PlayerStats {
  final int totalPoints;
  final int totalGames;
  final int totalAnswered;
  final int totalCorrect;
  final int totalWrong;
  final double accuracyRate;
  final int currentStreak;
  final int bestStreak;
  final double avgResponseTime;

  PlayerStats({
    this.totalPoints = 0,
    this.totalGames = 0,
    this.totalAnswered = 0,
    this.totalCorrect = 0,
    this.totalWrong = 0,
    this.accuracyRate = 0.0,
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.avgResponseTime = 0.0,
  });

  factory PlayerStats.fromJson(Map<String, dynamic> json) {
    return PlayerStats(
      totalPoints: json['total_points'] ?? 0,
      totalGames: json['total_games'] ?? 0,
      totalAnswered: json['total_answered'] ?? 0,
      totalCorrect: json['total_correct'] ?? 0,
      totalWrong: json['total_wrong'] ?? 0,
      accuracyRate: (json['accuracy_rate'] ?? 0.0).toDouble(),
      currentStreak: json['current_streak'] ?? 0,
      bestStreak: json['best_streak'] ?? 0,
      avgResponseTime: (json['avg_response_time'] ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
    'total_points': totalPoints,
    'total_games': totalGames,
    'total_answered': totalAnswered,
    'total_correct': totalCorrect,
    'total_wrong': totalWrong,
    'accuracy_rate': accuracyRate,
    'current_streak': currentStreak,
    'best_streak': bestStreak,
    'avg_response_time': avgResponseTime,
  };
}

/// Trophée obtenu par un joueur
class PlayerTrophy {
  final int id;
  final String name;
  final String code;
  final String? icon;
  final String? color;
  final DateTime? dateEarned;

  PlayerTrophy({
    required this.id,
    required this.name,
    required this.code,
    this.icon,
    this.color,
    this.dateEarned,
  });

  factory PlayerTrophy.fromJson(Map<String, dynamic> json) {
    return PlayerTrophy(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      code: json['code'] ?? '',
      icon: json['icon'],
      color: json['color'],
      dateEarned: json['date_earned'] != null 
          ? DateTime.tryParse(json['date_earned']) 
          : null,
    );
  }
}

/// Équipe
class Team {
  final int id;
  final String name;
  final String? color;
  final String? motto;
  final String? icon;
  final String? description;
  final bool isDefault;
  final int playerCount;
  final int maxMembers;
  final bool isFull;
  final int totalPoints;
  final int totalGames;
  final double winRate;

  Team({
    required this.id,
    required this.name,
    this.color,
    this.motto,
    this.icon,
    this.description,
    this.isDefault = false,
    this.playerCount = 0,
    this.maxMembers = 0,
    this.isFull = false,
    this.totalPoints = 0,
    this.totalGames = 0,
    this.winRate = 0.0,
  });

  factory Team.fromJson(Map<String, dynamic> json) {
    return Team(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      color: json['color'],
      motto: json['motto'],
      icon: json['icon'],
      description: json['description'],
      isDefault: json['is_default'] ?? false,
      playerCount: json['player_count'] ?? 0,
      maxMembers: json['max_members'] ?? 0,
      isFull: json['is_full'] ?? false,
      totalPoints: json['total_points'] ?? 0,
      totalGames: json['total_games'] ?? 0,
      winRate: (json['win_rate'] ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'color': color,
    'motto': motto,
    'icon': icon,
    'description': description,
    'is_default': isDefault,
    'player_count': playerCount,
    'max_members': maxMembers,
    'total_points': totalPoints,
  };
}
