/// Configuration de l'application Bible Game
class AppConfig {
  // API Configuration
  static const String apiBaseUrl = 'https://ebng.kavola.site'; // Production
  // static const String apiBaseUrl = 'http://192.168.5.159:8069'; // Pour émulateur Android
  // static const String apiBaseUrl = 'http://localhost:8069'; // Pour iOS simulator
  
  static const String apiVersion = 'v1';
  static const String apiPrefix = '/api/$apiVersion/bible-game';
  
  // Alias pour ConnectivityService
  static String get baseUrl => apiBaseUrl;
  static String get apiBasePath => apiPrefix;
  
  // Timeouts
  static const Duration connectionTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);
  
  // App Info
  static const String appName = 'Jeu Biblique';
  static const String appVersion = '1.0.0';
  
  // Game Settings
  static const int defaultQuestionCount = 10;
  static const int minPlayerNameLength = 2;
  static const int maxPlayerNameLength = 100;
  
  // Storage Keys
  static const String tokenKey = 'auth_token';
  static const String playerKey = 'current_player';
  static const String settingsKey = 'app_settings';
  
  // Full API URL
  static String get fullApiUrl => '$apiBaseUrl$apiPrefix';
}
