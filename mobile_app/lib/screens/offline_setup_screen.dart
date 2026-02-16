import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/offline_game_provider.dart';
import '../services/connectivity_service.dart';
import '../services/sync_service.dart';
import '../config/theme.dart';
import 'offline_game_screen.dart';

/// Écran de configuration avant de lancer le jeu hors ligne
class OfflineSetupScreen extends StatefulWidget {
  const OfflineSetupScreen({super.key});

  @override
  State<OfflineSetupScreen> createState() => _OfflineSetupScreenState();
}

class _OfflineSetupScreenState extends State<OfflineSetupScreen> {
  String? _selectedDifficulty;
  int _questionCount = 10;
  bool _isDownloading = false;
  double _downloadProgress = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndInitialize();
    });
  }

  Future<void> _checkAndInitialize() async {
    final offlineProvider = context.read<OfflineGameProvider>();
    await offlineProvider.initialize();
    
    if (!mounted) return;
    
    // Si pas de données hors ligne et en ligne, proposer de télécharger
    if (offlineProvider.questionsCount == 0) {
      final connectivity = context.read<ConnectivityService>();
      if (connectivity.isOnline) {
        _downloadOfflineData();
      }
    }
  }

  Future<void> _downloadOfflineData() async {
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0;
    });

    final syncService = context.read<SyncService>();
    
    // Simuler la progression
    setState(() => _downloadProgress = 0.2);
    await Future.delayed(const Duration(milliseconds: 300));
    
    setState(() => _downloadProgress = 0.5);
    final success = await syncService.downloadOfflineData();
    
    setState(() => _downloadProgress = 0.8);
    await Future.delayed(const Duration(milliseconds: 200));
    
    if (success && mounted) {
      final offlineProvider = context.read<OfflineGameProvider>();
      await offlineProvider.initialize();
      setState(() {
        _downloadProgress = 1.0;
        _isDownloading = false;
      });
    } else if (mounted) {
      setState(() => _isDownloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impossible de télécharger les données'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  void _startGame() {
    final offlineProvider = context.read<OfflineGameProvider>();
    offlineProvider.setDifficulty(_selectedDifficulty);
    offlineProvider.setQuestionTarget(_questionCount);
    offlineProvider.resetSessionStats();
    
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const OfflineGameScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<OfflineGameProvider>(
      builder: (context, provider, _) {
        final hasData = provider.questionsCount > 0;
        
        return Scaffold(
          appBar: AppBar(
            title: const Text('Mode Solo'),
            actions: [
              if (hasData)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Chip(
                    avatar: const Icon(Icons.quiz, size: 16),
                    label: Text('${provider.questionsCount} questions'),
                    backgroundColor: AppTheme.infoColor.withOpacity(0.1),
                  ),
                ),
            ],
          ),
          body: _isDownloading
              ? _buildDownloadingState()
              : !hasData
                  ? _buildNoDataState()
                  : _buildSetupForm(provider),
        );
      },
    );
  }

  Widget _buildDownloadingState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('📥', style: TextStyle(fontSize: 64))
                .animate()
                .scale(duration: 600.ms, curve: Curves.elasticOut),
            const SizedBox(height: 24),
            Text(
              'Téléchargement des données...',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Questions bibliques et livres de la Bible',
              style: TextStyle(color: AppTheme.subtitleColor(context)),
            ),
            const SizedBox(height: 32),
            LinearProgressIndicator(
              value: _downloadProgress,
              backgroundColor: AppTheme.progressTrackColor(context),
              valueColor: const AlwaysStoppedAnimation(AppTheme.primaryColor),
            ),
            const SizedBox(height: 8),
            Text('${(_downloadProgress * 100).toInt()}%'),
          ],
        ),
      ),
    );
  }

  Widget _buildNoDataState() {
    final connectivity = context.watch<ConnectivityService>();
    
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('📭', style: TextStyle(fontSize: 64))
                .animate()
                .scale(duration: 600.ms, curve: Curves.elasticOut),
            const SizedBox(height: 24),
            Text(
              'Aucune donnée disponible',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              connectivity.isOnline
                  ? 'Téléchargez les questions pour jouer hors ligne'
                  : 'Connectez-vous à internet pour télécharger les questions',
              style: TextStyle(color: AppTheme.subtitleColor(context)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (connectivity.isOnline)
              FilledButton.icon(
                onPressed: _downloadOfflineData,
                icon: const Icon(Icons.download),
                label: const Text('Télécharger maintenant'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSetupForm(OfflineGameProvider provider) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // En-tête
          Card(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.orange.withOpacity(0.1),
                    AppTheme.primaryColor.withOpacity(0.05),
                  ],
                ),
              ),
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.offline_bolt, color: Colors.orange, size: 32),
                      SizedBox(width: 8),
                      Text('⚡', style: TextStyle(fontSize: 32)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Jeu Solo Hors Ligne',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Jouez à votre rythme, même sans connexion',
                    style: TextStyle(color: AppTheme.subtitleColor(context)),
                  ),
                ],
              ),
            ),
          ).animate().fadeIn().slideY(begin: -0.1),

          const SizedBox(height: 24),

          // Sélection de la difficulté
          Text(
            '🎯 Niveau de difficulté',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 12),
          ...['easy', 'medium', 'hard'].map((diff) => _buildDifficultyOption(diff)),
          _buildDifficultyOption(null, label: 'Toutes les difficultés', icon: '🔀'),

          const SizedBox(height: 24),

          // Nombre de questions
          Text(
            '📝 Nombre de questions',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$_questionCount questions',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                      ),
                      Text(
                        _questionCount == 0 ? '∞ Illimité' : '',
                        style: TextStyle(color: AppTheme.subtitleColor(context)),
                      ),
                    ],
                  ),
                  Slider(
                    value: _questionCount.toDouble(),
                    min: 0,
                    max: 50,
                    divisions: 10,
                    label: _questionCount == 0 ? 'Illimité' : '$_questionCount',
                    onChanged: (value) {
                      setState(() => _questionCount = value.toInt());
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Illimité', style: TextStyle(fontSize: 12, color: AppTheme.subtitleColor(context))),
                      Text('50', style: TextStyle(fontSize: 12, color: AppTheme.subtitleColor(context))),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Stats actuelles
          if (provider.offlineStats.questionsAnswered > 0) ...[
            Text(
              '📊 Vos stats hors ligne',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem(
                      Icons.stars,
                      '${provider.offlineStats.totalPoints}',
                      'Points',
                      AppTheme.warningColor,
                    ),
                    _buildStatItem(
                      Icons.check_circle,
                      '${provider.offlineStats.correctAnswers}/${provider.offlineStats.questionsAnswered}',
                      'Réussite',
                      AppTheme.successColor,
                    ),
                    _buildStatItem(
                      Icons.local_fire_department,
                      '${provider.offlineStats.bestStreak}',
                      'Série max',
                      AppTheme.errorColor,
                    ),
                  ],
                ),
              ),
            ).animate().fadeIn(delay: 200.ms),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Réinitialiser les stats ?'),
                    content: const Text('Cette action supprimera vos statistiques hors ligne. Les scores synchronisés seront conservés.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Annuler'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Réinitialiser'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  await provider.resetSessionStats();
                }
              },
              icon: const Icon(Icons.restart_alt, size: 16),
              label: const Text('Réinitialiser les stats'),
            ),
            const SizedBox(height: 16),
          ],

          // Scores en attente
          Consumer<SyncService>(
            builder: (context, syncService, _) {
              if (!syncService.hasPendingData) return const SizedBox.shrink();
              return Card(
                color: AppTheme.infoColor.withOpacity(0.1),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_upload, color: AppTheme.infoColor),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${syncService.pendingCount} scores en attente de synchronisation',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      Consumer<ConnectivityService>(
                        builder: (context, conn, _) {
                          if (!conn.isOnline) return const SizedBox.shrink();
                          return TextButton(
                            onPressed: () => syncService.syncAll(),
                            child: const Text('Sync'),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ).animate().fadeIn();
            },
          ),

          const SizedBox(height: 24),

          // Rafraîchir les questions
          Consumer<ConnectivityService>(
            builder: (context, conn, _) {
              if (!conn.isOnline) return const SizedBox.shrink();
              return OutlinedButton.icon(
                onPressed: _downloadOfflineData,
                icon: const Icon(Icons.refresh),
                label: const Text('Rafraîchir les questions'),
              );
            },
          ),

          const SizedBox(height: 16),

          // Bouton Jouer
          FilledButton.icon(
            onPressed: provider.questionsCount > 0 ? _startGame : null,
            icon: const Icon(Icons.play_arrow, size: 28),
            label: const Text('Commencer le jeu', style: TextStyle(fontSize: 18)),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 60),
              backgroundColor: AppTheme.successColor,
            ),
          ).animate().fadeIn(delay: 300.ms).scale(begin: const Offset(0.95, 0.95)),
        ],
      ),
    );
  }

  Widget _buildDifficultyOption(String? difficulty,
      {String? label, String? icon}) {
    final isSelected = _selectedDifficulty == difficulty;
    final config = _getDifficultyConfig(difficulty);

    return Card(
      color: isSelected ? config['color'].withOpacity(0.15) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected ? config['color'] : Colors.transparent,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: () => setState(() => _selectedDifficulty = difficulty),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Text(icon ?? config['icon'], style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label ?? config['label'],
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isSelected ? config['color'] : null,
                      ),
                    ),
                    if (config['subtitle'] != null)
                      Text(
                        config['subtitle'],
                        style: TextStyle(fontSize: 12, color: AppTheme.subtitleColor(context)),
                      ),
                  ],
                ),
              ),
              if (isSelected)
                Icon(Icons.check_circle, color: config['color'])
              else
                Icon(Icons.radio_button_off, color: AppTheme.radioOffColor(context)),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(delay: 100.ms);
  }

  Map<String, dynamic> _getDifficultyConfig(String? difficulty) {
    switch (difficulty) {
      case 'easy':
        return {
          'icon': '🌱',
          'label': 'Facile',
          'subtitle': '90s par question • 10 points',
          'color': AppTheme.successColor,
        };
      case 'medium':
        return {
          'icon': '⚡',
          'label': 'Moyen',
          'subtitle': '60s par question • 15 points',
          'color': AppTheme.warningColor,
        };
      case 'hard':
        return {
          'icon': '🔥',
          'label': 'Difficile',
          'subtitle': '45s par question • 25 points',
          'color': AppTheme.errorColor,
        };
      default:
        return {
          'icon': '🔀',
          'label': 'Toutes les difficultés',
          'subtitle': 'Mélange aléatoire',
          'color': AppTheme.primaryColor,
        };
    }
  }

  Widget _buildStatItem(IconData icon, String value, String label, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: color,
          ),
        ),
        Text(label, style: TextStyle(fontSize: 12, color: AppTheme.subtitleColor(context)));
      ],
    );
  }
}
