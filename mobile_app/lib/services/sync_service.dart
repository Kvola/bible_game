import 'package:flutter/foundation.dart';
import 'offline_service.dart';
import 'api_service.dart';
import 'connectivity_service.dart';
import '../models/offline_data.dart';
import '../models/models.dart';

/// Service de synchronisation des données hors ligne
class SyncService extends ChangeNotifier {
  final OfflineService _offlineService;
  final ApiService _apiService;
  final ConnectivityService _connectivityService;

  SyncStatus _status = SyncStatus.idle;
  String? _lastError;
  int _pendingCount = 0;

  SyncStatus get status => _status;
  String? get lastError => _lastError;
  int get pendingCount => _pendingCount;
  bool get hasPendingData => _pendingCount > 0;

  SyncService({
    required OfflineService offlineService,
    required ApiService apiService,
    required ConnectivityService connectivityService,
  })  : _offlineService = offlineService,
        _apiService = apiService,
        _connectivityService = connectivityService {
    // Écouter les changements de connectivité
    _connectivityService.addListener(_onConnectivityChanged);
    // Mettre à jour le compteur au démarrage
    _updatePendingCount();
  }

  void _onConnectivityChanged() {
    if (_connectivityService.isOnline) {
      // La connexion est revenue, tenter une sync
      syncAll();
    }
  }

  Future<void> _updatePendingCount() async {
    _pendingCount = await _offlineService.getPendingScoresCount();
    notifyListeners();
  }

  /// Synchronise toutes les données en attente
  Future<SyncResult> syncAll() async {
    if (_status == SyncStatus.syncing) {
      return SyncResult.error('Synchronisation déjà en cours');
    }

    if (!_connectivityService.isOnline) {
      return SyncResult.error('Pas de connexion internet');
    }

    _status = SyncStatus.syncing;
    _lastError = null;
    notifyListeners();

    try {
      // 1. Synchroniser les scores en attente
      final scoreResult = await _syncPendingScores();
      
      // 2. Télécharger de nouvelles questions si nécessaire
      await _refreshOfflineQuestions();
      
      // 3. Mettre à jour la date de dernière sync
      await _offlineService.updateLastSyncDate();

      _status = scoreResult.success ? SyncStatus.success : SyncStatus.error;
      await _updatePendingCount();
      notifyListeners();

      return scoreResult;
    } catch (e) {
      _status = SyncStatus.error;
      _lastError = e.toString();
      notifyListeners();
      return SyncResult.error(e.toString());
    }
  }

  /// Synchronise les scores en attente
  Future<SyncResult> _syncPendingScores() async {
    final pendingScores = await _offlineService.getPendingScores();
    if (pendingScores.isEmpty) {
      return SyncResult.success(0);
    }

    int synced = 0;
    int failed = 0;

    for (final score in pendingScores) {
      try {
        final success = await _apiService.syncOfflineScore(score);
        if (success) {
          await _offlineService.removePendingScore(score.id);
          synced++;
        } else {
          failed++;
        }
      } catch (e) {
        failed++;
        debugPrint('Erreur sync score ${score.id}: $e');
      }
    }

    if (failed == 0) {
      return SyncResult.success(synced);
    } else if (synced > 0) {
      return SyncResult.partial(synced, failed);
    } else {
      return SyncResult.error('Échec de la synchronisation');
    }
  }

  /// Télécharge de nouvelles questions pour le mode hors ligne
  Future<void> _refreshOfflineQuestions() async {
    try {
      // Vérifier si on a besoin de nouvelles questions
      final currentCount = await _offlineService.getOfflineQuestionsCount();
      if (currentCount >= 50) return; // Assez de questions

      // Télécharger des questions pour le mode hors ligne
      final questions = await _apiService.getOfflineQuestions(count: 100);
      if (questions.isNotEmpty) {
        await _offlineService.saveOfflineQuestions(questions);
      }
    } catch (e) {
      debugPrint('Erreur refresh questions: $e');
    }
  }

  /// Télécharge les données initiales pour le mode hors ligne
  Future<bool> downloadOfflineData() async {
    if (!_connectivityService.isOnline) {
      return false;
    }

    _status = SyncStatus.syncing;
    notifyListeners();

    try {
      // 1. Télécharger les livres de la Bible
      final books = await _apiService.getBibleBooks();
      await _offlineService.saveBibleBooks(books);

      // 2. Télécharger les questions
      final questions = await _apiService.getOfflineQuestions(count: 100);
      await _offlineService.saveOfflineQuestions(questions);

      // 3. Mettre à jour la date de sync
      await _offlineService.updateLastSyncDate();

      _status = SyncStatus.success;
      notifyListeners();
      return true;
    } catch (e) {
      _status = SyncStatus.error;
      _lastError = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Vérifie si le mode hors ligne est disponible
  Future<bool> isOfflineModeAvailable() async {
    final questionsCount = await _offlineService.getOfflineQuestionsCount();
    final books = await _offlineService.getBibleBooks();
    return questionsCount > 0 && books.isNotEmpty;
  }

  @override
  void dispose() {
    _connectivityService.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}
