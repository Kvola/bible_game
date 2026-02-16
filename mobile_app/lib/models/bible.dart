/// Livre biblique
class BibleBook {
  final int id;
  final String name;
  final String testament;
  final String testamentLabel;
  final int sequence;
  final int chapterCount;
  final int verseCount;

  BibleBook({
    required this.id,
    required this.name,
    required this.testament,
    required this.testamentLabel,
    required this.sequence,
    this.chapterCount = 0,
    this.verseCount = 0,
  });

  factory BibleBook.fromJson(Map<String, dynamic> json) {
    return BibleBook(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      testament: json['testament'] ?? 'old',
      testamentLabel: json['testament_label'] ?? '',
      sequence: json['sequence'] ?? 0,
      chapterCount: json['chapter_count'] ?? 0,
      verseCount: json['verse_count'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'testament': testament,
      'testament_label': testamentLabel,
      'sequence': sequence,
      'chapter_count': chapterCount,
      'verse_count': verseCount,
    };
  }

  // Alias pour compatibilité
  String get abbreviation => name.length >= 3 ? name.substring(0, 3) : name;
  int get chaptersCount => chapterCount;
  int get order => sequence;

  bool get isOldTestament => testament == 'old';
  bool get isNewTestament => testament == 'new';
  
  String get emoji => isOldTestament ? '📜' : '✝️';
}

/// Trophée
class Trophy {
  final int id;
  final String name;
  final String code;
  final String? description;
  final int minPoints;
  final String? icon;
  final String? color;

  Trophy({
    required this.id,
    required this.name,
    required this.code,
    this.description,
    required this.minPoints,
    this.icon,
    this.color,
  });

  factory Trophy.fromJson(Map<String, dynamic> json) {
    return Trophy(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      code: json['code'] ?? '',
      description: json['description'],
      minPoints: json['min_points'] ?? 0,
      icon: json['icon'],
      color: json['color'],
    );
  }

  String get emoji {
    switch (code) {
      case 'platinum': return '👑';
      case 'gold': return '🥇';
      case 'silver': return '🥈';
      case 'bronze': return '🥉';
      default: return '🏆';
    }
  }
}
