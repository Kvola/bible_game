import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Thème de l'application Bible Game
class AppTheme {
  // Couleurs principales
  static const Color primaryColor = Color(0xFF1a237e); // Bleu profond
  static const Color secondaryColor = Color(0xFFc5a47e); // Or/Bronze biblique
  static const Color accentColor = Color(0xFF4fc3f7); // Bleu clair
  
  // Couleurs de fond
  static const Color backgroundColor = Color(0xFFF5F5F5);
  static const Color surfaceColor = Colors.white;
  static const Color darkBackground = Color(0xFF121212);
  static const Color darkSurface = Color(0xFF1E1E1E);
  static const Color darkCard = Color(0xFF2D2D2D);
  
  // Couleurs sémantiques
  static const Color successColor = Color(0xFF4CAF50);
  static const Color errorColor = Color(0xFFE53935);
  static const Color warningColor = Color(0xFFFF9800);
  static const Color offlineColor = Color(0xFFFF9800); // Orange pour mode hors ligne
  static const Color infoColor = Color(0xFF2196F3);
  
  // Couleurs de rangs
  static const Color bronzeColor = Color(0xFFCD7F32);
  static const Color silverColor = Color(0xFFC0C0C0);
  static const Color goldColor = Color(0xFFFFD700);
  static const Color platinumColor = Color(0xFFE5E4E2);
  
  // Couleurs des équipes par défaut
  static const List<Color> teamColors = [
    Color(0xFF1976D2), // Bleu
    Color(0xFFD32F2F), // Rouge
    Color(0xFF388E3C), // Vert
    Color(0xFFF57C00), // Orange
    Color(0xFF7B1FA2), // Violet
    Color(0xFF00796B), // Teal
  ];

  /// Thème clair
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        brightness: Brightness.light,
        primary: primaryColor,
        secondary: secondaryColor,
        surface: surfaceColor,
      ),
      scaffoldBackgroundColor: backgroundColor,
      appBarTheme: AppBarTheme(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.lora(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      cardTheme: const CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.lora(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryColor,
          side: const BorderSide(color: primaryColor, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryColor,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primaryColor, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      textTheme: GoogleFonts.notoSansTextTheme().copyWith(
        headlineLarge: GoogleFonts.lora(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: primaryColor,
        ),
        headlineMedium: GoogleFonts.lora(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: primaryColor,
        ),
        titleLarge: GoogleFonts.lora(
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: const TextStyle(fontSize: 16),
        bodyMedium: const TextStyle(fontSize: 14),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.white,
        selectedItemColor: primaryColor,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
    );
  }

  /// Thème sombre
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        brightness: Brightness.dark,
        primary: accentColor,
        secondary: secondaryColor,
        surface: darkSurface,
        onSurface: Colors.white,
        onSurfaceVariant: const Color(0xFFB0B0B0),
        surfaceContainerHighest: const Color(0xFF3D3D3D),
        outline: const Color(0xFF555555),
        outlineVariant: const Color(0xFF404040),
      ),
      scaffoldBackgroundColor: darkBackground,
      appBarTheme: AppBarTheme(
        backgroundColor: darkSurface,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.lora(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      cardTheme: const CardThemeData(
        color: darkCard,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentColor,
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.lora(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accentColor,
          side: const BorderSide(color: accentColor, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accentColor,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF555555)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF555555)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: accentColor, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelStyle: const TextStyle(color: Color(0xFFB0B0B0)),
        hintStyle: const TextStyle(color: Color(0xFF888888)),
      ),
      textTheme: GoogleFonts.notoSansTextTheme(ThemeData.dark().textTheme).copyWith(
        headlineLarge: GoogleFonts.lora(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        headlineMedium: GoogleFonts.lora(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        titleLarge: GoogleFonts.lora(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        bodyLarge: const TextStyle(fontSize: 16, color: Colors.white),
        bodyMedium: const TextStyle(fontSize: 14, color: Colors.white),
        bodySmall: const TextStyle(fontSize: 12, color: Color(0xFFB0B0B0)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: darkCard,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      dividerColor: const Color(0xFF404040),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: darkSurface,
        selectedItemColor: accentColor,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: darkCard,
        titleTextStyle: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        contentTextStyle: TextStyle(color: Color(0xFFB0B0B0), fontSize: 14),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darkCard,
        labelStyle: const TextStyle(color: Colors.white),
        side: const BorderSide(color: Color(0xFF555555)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        linearTrackColor: Color(0xFF3D3D3D),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: accentColor,
        inactiveTrackColor: const Color(0xFF3D3D3D),
        thumbColor: accentColor,
        overlayColor: accentColor.withOpacity(0.2),
      ),
    );
  }
  
  /// Obtenir la couleur d'un rang (string ou int)
  static Color getRankColor(dynamic rank) {
    if (rank is int || int.tryParse(rank.toString()) != null) {
      final intRank = rank is int ? rank : int.parse(rank.toString());
      switch (intRank) {
        case 1:
          return goldColor;
        case 2:
          return silverColor;
        case 3:
          return bronzeColor;
        default:
          return Colors.grey;
      }
    }
    switch (rank) {
      case 'master':
        return goldColor;
      case 'expert':
        return platinumColor;
      case 'advanced':
        return silverColor;
      case 'intermediate':
        return bronzeColor;
      default:
        return Colors.grey;
    }
  }
  
  /// Obtenir la couleur d'un trophée
  static Color getTrophyColor(String code) {
    switch (code) {
      case 'platinum':
        return platinumColor;
      case 'gold':
        return goldColor;
      case 'silver':
        return silverColor;
      case 'bronze':
        return bronzeColor;
      default:
        return Colors.grey;
    }
  }

  // ──────────────────────────────────────────────
  // Helpers adaptatifs (clair/sombre)
  // ──────────────────────────────────────────────

  /// Vérifie si le thème sombre est actif
  static bool isDark(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  /// Couleur de sous-titre adaptative (remplace Colors.grey[600/700])
  static Color subtitleColor(BuildContext context) {
    return Theme.of(context).colorScheme.onSurfaceVariant;
  }

  /// Couleur de fond de surface (remplace Colors.white)
  static Color surfaceBg(BuildContext context) {
    return Theme.of(context).colorScheme.surface;
  }

  /// Couleur de fond de carte (remplace Colors.white)
  static Color cardBg(BuildContext context) {
    return isDark(context) ? darkCard : Colors.white;
  }

  /// Couleur de fond de la barre de progression (remplace Colors.grey[300])
  static Color progressTrackColor(BuildContext context) {
    return isDark(context)
        ? const Color(0xFF3D3D3D)
        : Colors.grey[300]!;
  }

  /// Couleur de bordure (remplace Colors.grey[300/400])
  static Color borderColor(BuildContext context) {
    return isDark(context)
        ? const Color(0xFF555555)
        : Colors.grey[300]!;
  }

  /// Couleur de fond de shimmer
  static Color shimmerBaseColor(BuildContext context) {
    return isDark(context) ? const Color(0xFF3D3D3D) : Colors.grey[300]!;
  }

  /// Couleur de highlight de shimmer
  static Color shimmerHighlightColor(BuildContext context) {
    return isDark(context) ? const Color(0xFF555555) : Colors.grey[100]!;
  }

  /// Couleur de fond de placeholder shimmer
  static Color shimmerContentColor(BuildContext context) {
    return isDark(context) ? const Color(0xFF2D2D2D) : Colors.white;
  }

  /// Couleur de fond pour les indicateurs désactivés
  static Color disabledColor(BuildContext context) {
    return isDark(context) ? Colors.grey[700]! : Colors.grey;
  }

  /// Couleur de texte principal adaptative
  static Color textColor(BuildContext context) {
    return isDark(context) ? Colors.white : Colors.black87;
  }

  /// Couleur primaire adaptative (pour textes sur fond neutre)
  static Color adaptivePrimary(BuildContext context) {
    return isDark(context) ? accentColor : primaryColor;
  }

  /// Couleur de fond pour les éléments non sélectionnés
  static Color unselectedBg(BuildContext context) {
    return isDark(context) ? const Color(0xFF2D2D2D) : Colors.grey[200]!;
  }

  /// Couleur de texte pour les éléments non sélectionnés
  static Color unselectedText(BuildContext context) {
    return isDark(context) ? const Color(0xFFB0B0B0) : Colors.grey[700]!;
  }

  /// Couleur de fond pour les avatars (remplace Colors.white)
  static Color avatarBg(BuildContext context) {
    return isDark(context) ? darkCard : Colors.white;
  }

  /// Couleur de fond pour les badges de radio non sélectiné
  static Color radioOffColor(BuildContext context) {
    return isDark(context) ? Colors.grey[600]! : Colors.grey[400]!;
  }
}
