import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../config/app_config.dart';

/// Service de surveillance de la connectivité
class ConnectivityService extends ChangeNotifier {
  bool _isOnline = true;
  bool _isChecking = false;
  Timer? _periodicCheckTimer;
  
  bool get isOnline => _isOnline;
  bool get isOffline => !_isOnline;

  ConnectivityService() {
    // Vérifier immédiatement au démarrage
    checkConnectivity();
    // Puis vérifier périodiquement
    _startPeriodicCheck();
  }

  void _startPeriodicCheck() {
    _periodicCheckTimer?.cancel();
    _periodicCheckTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => checkConnectivity(),
    );
  }

  /// Vérifie la connectivité en testant l'accès au serveur API
  Future<bool> checkConnectivity() async {
    if (_isChecking) return _isOnline;
    _isChecking = true;

    try {
      // Essayer de se connecter au serveur API
      final uri = Uri.parse('${AppConfig.baseUrl}${AppConfig.apiBasePath}/health');
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 5);
      
      final request = await client.getUrl(uri);
      final response = await request.close();
      
      final wasOnline = _isOnline;
      _isOnline = response.statusCode == 200;
      
      if (wasOnline != _isOnline) {
        notifyListeners();
      }
      
      return _isOnline;
    } catch (e) {
      final wasOnline = _isOnline;
      _isOnline = false;
      
      if (wasOnline != _isOnline) {
        notifyListeners();
      }
      
      return false;
    } finally {
      _isChecking = false;
    }
  }

  /// Force une vérification de connectivité
  Future<bool> forceCheck() async {
    return await checkConnectivity();
  }

  /// Appelé quand on détecte un changement de réseau
  void onNetworkChanged() {
    checkConnectivity();
  }

  @override
  void dispose() {
    _periodicCheckTimer?.cancel();
    super.dispose();
  }
}
