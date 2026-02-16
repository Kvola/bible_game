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

    // Charger le classement de la SESSION (pas global)
    await provider.loadSessionLeaderboard();
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final session = provider.currentSession;
    final score = provider.sessionScore;
    final isTeamMode = provider.isTeamMode;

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
                                color: AppTheme.subtitleColor(context),
                              ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isTeamMode 
                                ? AppTheme.successColor.withOpacity(0.1) 
                                : AppTheme.infoColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            isTeamMode ? '⚔️ Mode Équipe' : '🎯 Mode Solo',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isTeamMode ? AppTheme.successColor : AppTheme.infoColor,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ).animate().fadeIn(),

                  const SizedBox(height: 24),

                  // En mode équipe, afficher le résultat de l'équipe gagnante
                  if (isTeamMode) ...[
                    _buildTeamWinnerCard(provider),
                    const SizedBox(height: 16),
                  ],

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
                          Text(
                            isTeamMode ? 'Votre contribution' : 'Votre score',
                            style: const TextStyle(fontSize: 16),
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
                                style: TextStyle(fontSize: 18),
                              ),
                            ],
                          ),
                          if (isTeamMode && provider.currentTeamName != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              decoration: BoxDecoration(
                                color: _parseColor(provider.currentTeamColor).withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Équipe ${provider.currentTeamName}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _parseColor(provider.currentTeamColor),
                                ),
                              ),
                            ),
                          ],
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
                  if (provider.sessionLeaderboard.isNotEmpty) ...[
                    Text(
                      isTeamMode ? '🏆 Classement des équipes' : '🏆 Classement de la session',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 12),
                    if (isTeamMode)
                      ..._buildTeamLeaderboard(provider)
                    else
                      ..._buildPlayerLeaderboard(provider),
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

  /// Carte du gagnant en mode équipe
  Widget _buildTeamWinnerCard(GameProvider provider) {
    final winner = provider.sessionLeaderboard.isNotEmpty
        ? provider.sessionLeaderboard.first
        : null;
    
    if (winner == null) return const SizedBox.shrink();
    
    final isMyTeam = winner.id == provider.currentSessionTeamId;
    
    return Card(
      elevation: 4,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.goldColor.withOpacity(0.2),
              AppTheme.goldColor.withOpacity(0.05),
            ],
          ),
        ),
        child: Column(
          children: [
            const Text('👑', style: TextStyle(fontSize: 48))
                .animate()
                .scale(duration: 800.ms, curve: Curves.elasticOut),
            const SizedBox(height: 8),
            Text(
              isMyTeam ? 'Votre équipe a gagné !' : 'Équipe gagnante',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.goldColor,
                  ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: winner.toColor().withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: winner.toColor(), width: 2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    backgroundColor: winner.toColor(),
                    radius: 16,
                    child: Text(
                      winner.name.isNotEmpty ? winner.name[0] : '?',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    winner.name,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: winner.toColor(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${winner.totalPoints} pts',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.1);
  }

  /// Classement des équipes
  List<Widget> _buildTeamLeaderboard(GameProvider provider) {
    return provider.sessionLeaderboard.take(10).map((entry) {
      final isMyTeam = entry.id == provider.currentSessionTeamId;
      final teamColor = entry.toColor();
      
      return Card(
        color: isMyTeam ? teamColor.withOpacity(0.1) : null,
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: entry.rank <= 3 ? _getRankColor(entry.rank) : teamColor,
            child: entry.rank <= 3
                ? Text(
                    _getRankEmoji(entry.rank),
                    style: const TextStyle(fontSize: 16),
                  )
                : Text(
                    '${entry.rank}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
          ),
          title: Row(
            children: [
              // Indicateur couleur d'équipe
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: teamColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(entry.name, style: const TextStyle(fontWeight: FontWeight.w600))),
              if (isMyTeam)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: teamColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Mon équipe',
                    style: TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
            ],
          ),
          subtitle: entry.playerNames != null && entry.playerNames!.isNotEmpty
              ? Text(
                  entry.playerNames!.join(', '),
                  style: TextStyle(fontSize: 11, color: AppTheme.subtitleColor(context)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              : Text('${entry.playerCount ?? 0} joueurs', style: const TextStyle(fontSize: 11)),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${entry.totalPoints} pts',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              if (entry.isWinner == true)
                const Text('🏆 Gagnant', style: TextStyle(fontSize: 10, color: AppTheme.goldColor)),
            ],
          ),
        ),
      );
    }).toList();
  }

  /// Classement des joueurs (mode solo)
  List<Widget> _buildPlayerLeaderboard(GameProvider provider) {
    return provider.sessionLeaderboard.take(10).map((entry) {
      final isMe = entry.id == provider.player?.id;
      return Card(
        color: isMe ? AppTheme.primaryColor.withOpacity(0.1) : null,
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: _getRankColor(entry.rank),
            child: Text(
              '${entry.rank}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          title: Row(
            children: [
              Expanded(child: Text(entry.name)),
              if (isMe)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Vous',
                    style: TextStyle(color: Colors.white, fontSize: 10),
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
    }).toList();
  }

  String _getRankEmoji(int rank) {
    switch (rank) {
      case 1: return '🥇';
      case 2: return '🥈';
      case 3: return '🥉';
      default: return '$rank';
    }
  }

  Color _getRankColor(int rank) {
    switch (rank) {
      case 1:
        return AppTheme.goldColor;
      case 2:
        return AppTheme.silverColor;
      case 3:
        return AppTheme.bronzeColor;
      default:
        return AppTheme.primaryColor;
    }
  }

  Color _parseColor(String? colorStr) {
    if (colorStr == null) return AppTheme.primaryColor;
    try {
      final hex = colorStr.replaceFirst('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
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
                          style: TextStyle(fontSize: 18),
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
                          backgroundColor: AppTheme.progressTrackColor(context),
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
                          style: TextStyle(color: AppTheme.subtitleColor(context)),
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
