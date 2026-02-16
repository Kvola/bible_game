import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/game_provider.dart';
import '../providers/offline_game_provider.dart';
import '../models/offline_data.dart';
import '../config/theme.dart';

/// Écran de résultats de fin de partie
class GameResultsScreen extends StatelessWidget {
  /// Résumé en fin de session en ligne
  final bool isOnline;

  const GameResultsScreen({super.key, this.isOnline = true});

  @override
  Widget build(BuildContext context) {
    if (isOnline) {
      return _OnlineResults();
    }
    return _OfflineResults();
  }
}

class _OnlineResults extends StatefulWidget {
  @override
  State<_OnlineResults> createState() => _OnlineResultsState();
}

class _OnlineResultsState extends State<_OnlineResults> {
  bool _isLoading = true;
  Map<String, dynamic>? _leaderboardData;

  @override
  void initState() {
    super.initState();
    _loadLeaderboard();
  }

  Future<void> _loadLeaderboard() async {
    final provider = context.read<GameProvider>();
    final session = provider.currentSession;
    if (session == null) {
      setState(() => _isLoading = false);
      return;
    }

    // Charger le classement de la session
    await provider.loadLeaderboard();
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final session = provider.currentSession;
    final score = provider.sessionScore;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Résultats'),
        automaticallyImplyLeading: false,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Titre festif
                  Column(
                    children: [
                      const Text('🎉', style: TextStyle(fontSize: 72))
                          .animate()
                          .scale(duration: 800.ms, curve: Curves.elasticOut),
                      const SizedBox(height: 12),
                      Text(
                        'Partie terminée !',
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                        textAlign: TextAlign.center,
                      ),
                      if (session != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          session.name,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                color: Colors.grey[600],
                              ),
                        ),
                      ],
                    ],
                  ).animate().fadeIn(),

                  const SizedBox(height: 24),

                  // Score personnel
                  Card(
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(
                          colors: [
                            AppTheme.primaryColor.withOpacity(0.1),
                            AppTheme.accentColor.withOpacity(0.05),
                          ],
                        ),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'Votre score',
                            style: TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.stars, color: AppTheme.warningColor, size: 36),
                              const SizedBox(width: 8),
                              Text(
                                '$score',
                                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryColor,
                                    ),
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                'pts',
                                style: TextStyle(fontSize: 18, color: Colors.grey),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _StatItem(
                                icon: Icons.quiz,
                                value: '${provider.totalQuestions}',
                                label: 'Questions',
                              ),
                              _StatItem(
                                icon: Icons.check_circle,
                                value: '${provider.questionNumber}',
                                label: 'Répondues',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),

                  const SizedBox(height: 16),

                  // Classement de la session
                  if (provider.leaderboard.isNotEmpty) ...[
                    Text(
                      '🏆 Classement de la session',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 12),
                    ...provider.leaderboard.take(10).map((entry) {
                      final isMe = entry.id == provider.player?.id;
                      return Card(
                        color: isMe ? AppTheme.primaryColor.withOpacity(0.1) : null,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: _getRankColor(entry.rank),
                            child: Text(
                              '${entry.rank}',
                              style: const TextStyle(
                                  color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(child: Text(entry.name)),
                              if (isMe)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryColor,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'Vous',
                                    style: TextStyle(
                                        color: Colors.white, fontSize: 10),
                                  ),
                                ),
                            ],
                          ),
                          trailing: Text(
                            '${entry.totalPoints} pts',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      );
                    }),
                  ],

                  const SizedBox(height: 32),

                  // Bouton retour
                  FilledButton.icon(
                    onPressed: () {
                      provider.leaveSession();
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                    icon: const Icon(Icons.home),
                    label: const Text('Retour à l\'accueil'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 56),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Color _getRankColor(int rank) {
    switch (rank) {
      case 1:
        return const Color(0xFFFFD700);
      case 2:
        return const Color(0xFFC0C0C0);
      case 3:
        return const Color(0xFFCD7F32);
      default:
        return AppTheme.primaryColor;
    }
  }
}

class _OfflineResults extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OfflineGameProvider>();
    final stats = provider.offlineStats;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Résultats Solo'),
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Titre
            Column(
              children: [
                Text(
                  _getEmoji(stats),
                  style: const TextStyle(fontSize: 72),
                ).animate().scale(duration: 800.ms, curve: Curves.elasticOut),
                const SizedBox(height: 12),
                Text(
                  _getMessage(stats),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                  textAlign: TextAlign.center,
                ),
              ],
            ).animate().fadeIn(),

            const SizedBox(height: 24),

            // Statistiques de la session
            Card(
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: [
                      AppTheme.primaryColor.withOpacity(0.1),
                      AppTheme.accentColor.withOpacity(0.05),
                    ],
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.stars, color: AppTheme.warningColor, size: 36),
                        const SizedBox(width: 8),
                        Text(
                          '${stats.totalPoints}',
                          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryColor,
                              ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'pts',
                          style: TextStyle(fontSize: 18, color: Colors.grey),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _StatItem(
                          icon: Icons.quiz,
                          value: '${stats.questionsAnswered}',
                          label: 'Questions',
                        ),
                        _StatItem(
                          icon: Icons.check_circle,
                          value: '${stats.correctAnswers}',
                          label: 'Correctes',
                          color: AppTheme.successColor,
                        ),
                        _StatItem(
                          icon: Icons.cancel,
                          value: '${stats.questionsAnswered - stats.correctAnswers}',
                          label: 'Incorrectes',
                          color: AppTheme.errorColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Taux de réussite
                    Column(
                      children: [
                        Text(
                          '${stats.accuracyRate.toStringAsFixed(0)}%',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: _getAccuracyColor(stats.accuracyRate),
                              ),
                        ),
                        const Text('Taux de réussite', style: TextStyle(fontSize: 12)),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: stats.accuracyRate / 100,
                          backgroundColor: Colors.grey[300],
                          valueColor: AlwaysStoppedAnimation(
                            _getAccuracyColor(stats.accuracyRate),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Meilleure série
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.local_fire_department,
                            color: Colors.orange, size: 20),
                        const SizedBox(width: 4),
                        Text(
                          'Meilleure série : ${stats.bestStreak}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ).animate().fadeIn(delay: 200.ms),

            const SizedBox(height: 16),

            // Info sync
            if (provider.pendingScoresCount > 0)
              Card(
                color: AppTheme.infoColor.withOpacity(0.1),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_upload, color: AppTheme.infoColor),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${provider.pendingScoresCount} score(s) en attente de synchronisation',
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 32),

            // Boutons
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              icon: const Icon(Icons.home),
              label: const Text('Retour à l\'accueil'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 56),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getEmoji(OfflineStats stats) {
    if (stats.questionsAnswered == 0) return '🤔';
    if (stats.accuracyRate >= 80) return '🏆';
    if (stats.accuracyRate >= 60) return '🎉';
    if (stats.accuracyRate >= 40) return '👍';
    return '💪';
  }

  String _getMessage(OfflineStats stats) {
    if (stats.questionsAnswered == 0) return 'Pas de questions';
    if (stats.accuracyRate >= 80) return 'Excellent !';
    if (stats.accuracyRate >= 60) return 'Très bien !';
    if (stats.accuracyRate >= 40) return 'Pas mal !';
    return 'Continuez à apprendre !';
  }

  Color _getAccuracyColor(double rate) {
    if (rate >= 80) return AppTheme.successColor;
    if (rate >= 50) return AppTheme.warningColor;
    return AppTheme.errorColor;
  }
}

/// Petit widget pour afficher une statistique
class _StatItem extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color? color;

  const _StatItem({
    required this.icon,
    required this.value,
    required this.label,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppTheme.primaryColor;
    return Column(
      children: [
        Icon(icon, color: c, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: c,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }
}
