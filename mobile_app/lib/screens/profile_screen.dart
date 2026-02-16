import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/game_provider.dart';
import '../providers/theme_provider.dart';
import '../config/theme.dart';
import 'login_screen.dart';

/// Écran de profil du joueur
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<GameProvider>(
      builder: (context, provider, _) {
        final player = provider.player;

        if (!provider.isAuthenticated || player == null) {
          return _buildNotAuthenticated(context);
        }

        return _buildProfile(context, provider, player);
      },
    );
  }

  Widget _buildNotAuthenticated(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        automaticallyImplyLeading: false,
        actions: [
          Consumer<ThemeProvider>(
            builder: (context, themeProvider, _) {
              return IconButton(
                icon: Icon(
                  themeProvider.themeMode == ThemeMode.dark
                      ? Icons.dark_mode
                      : themeProvider.themeMode == ThemeMode.light
                          ? Icons.light_mode
                          : Icons.brightness_auto,
                ),
                tooltip: 'Changer le thème',
                onPressed: () => themeProvider.toggleTheme(),
              );
            },
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                '👤',
                style: TextStyle(fontSize: 64),
              ).animate().scale(duration: 600.ms, curve: Curves.elasticOut),
              const SizedBox(height: 24),
              Text(
                'Connectez-vous pour voir votre profil',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Suivez vos statistiques, gagnez des trophées et montez dans le classement !',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTheme.subtitleColor(context),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              FilledButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
                icon: const Icon(Icons.login),
                label: const Text('Se connecter'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(200, 48),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfile(BuildContext context, GameProvider provider, player) {
    final stats = player.stats;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => provider.refreshProfile(),
        child: CustomScrollView(
          slivers: [
            // Header avec avatar
            SliverAppBar(
              expandedHeight: 200,
              floating: false,
              pinned: true,
              automaticallyImplyLeading: false,
              actions: [
                // Bouton thème
                Consumer<ThemeProvider>(
                  builder: (context, themeProvider, _) {
                    return PopupMenuButton<ThemeMode>(
                      icon: Icon(
                        themeProvider.themeMode == ThemeMode.dark
                            ? Icons.dark_mode
                            : themeProvider.themeMode == ThemeMode.light
                                ? Icons.light_mode
                                : Icons.brightness_auto,
                      ),
                      tooltip: 'Thème',
                      onSelected: (mode) => themeProvider.setThemeMode(mode),
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: ThemeMode.system,
                          child: Row(
                            children: [
                              Icon(Icons.brightness_auto,
                                  color: themeProvider.themeMode == ThemeMode.system
                                      ? Theme.of(context).colorScheme.primary
                                      : null),
                              const SizedBox(width: 12),
                              const Text('Système'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: ThemeMode.light,
                          child: Row(
                            children: [
                              Icon(Icons.light_mode,
                                  color: themeProvider.themeMode == ThemeMode.light
                                      ? Theme.of(context).colorScheme.primary
                                      : null),
                              const SizedBox(width: 12),
                              const Text('Clair'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: ThemeMode.dark,
                          child: Row(
                            children: [
                              Icon(Icons.dark_mode,
                                  color: themeProvider.themeMode == ThemeMode.dark
                                      ? Theme.of(context).colorScheme.primary
                                      : null),
                              const SizedBox(width: 12),
                              const Text('Sombre'),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.logout),
                  onPressed: () => _showLogoutDialog(context, provider),
                  tooltip: 'Déconnexion',
                ),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppTheme.primaryColor,
                        AppTheme.primaryColor.withOpacity(0.7),
                      ],
                    ),
                  ),
                  child: SafeArea(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Avatar
                        CircleAvatar(
                          radius: 40,
                          backgroundColor: AppTheme.avatarBg(context),
                          child: Text(
                            player.name[0].toUpperCase(),
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.adaptivePrimary(context),
                            ),
                          ),
                        ).animate().scale(duration: 400.ms),
                        const SizedBox(height: 12),
                        // Nom
                        Text(
                          player.name,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        // Rang et niveau
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.getRankColor(player.rank),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                player.rankLabel,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Niveau ${player.level}',
                              style: const TextStyle(
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Contenu
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Points totaux
                  _buildPointsCard(context, stats),
                  const SizedBox(height: 16),

                  // Statistiques
                  _buildStatsCard(context, stats),
                  const SizedBox(height: 16),

                  // Trophées
                  _buildTrophiesSection(context, player.trophies ?? []),
                  const SizedBox(height: 16),

                  // Progression
                  _buildProgressCard(context, player),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPointsCard(BuildContext context, stats) {
    return Card(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.warningColor.withOpacity(0.1),
              AppTheme.accentColor.withOpacity(0.1),
            ],
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.stars,
              size: 48,
              color: AppTheme.warningColor,
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${stats?.totalPoints ?? 0}',
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.warningColor,
                  ),
                ),
                const Text('Points totaux'),
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn().slideX(begin: -0.1);
  }

  Widget _buildStatsCard(BuildContext context, stats) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '📊 Statistiques',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _StatItem(
                    icon: Icons.games,
                    value: '${stats?.totalGames ?? 0}',
                    label: 'Parties',
                    color: AppTheme.infoColor,
                  ),
                ),
                Expanded(
                  child: _StatItem(
                    icon: Icons.check_circle,
                    value: '${stats?.totalCorrect ?? 0}',
                    label: 'Bonnes réponses',
                    color: AppTheme.successColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _StatItem(
                    icon: Icons.percent,
                    value: '${stats?.accuracyRate.toStringAsFixed(1) ?? 0}%',
                    label: 'Taux de réussite',
                    color: AppTheme.primaryColor,
                  ),
                ),
                Expanded(
                  child: _StatItem(
                    icon: Icons.local_fire_department,
                    value: '${stats?.bestStreak ?? 0}',
                    label: 'Meilleure série',
                    color: AppTheme.errorColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 100.ms).slideX(begin: 0.1);
  }

  Widget _buildTrophiesSection(BuildContext context, List trophies) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '🏆 Trophées',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '${trophies.length}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: AppTheme.warningColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (trophies.isEmpty)
              Center(
                child: Column(
                  children: [
                    const Text(
                      '🎯',
                      style: TextStyle(fontSize: 48),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Jouez pour gagner des trophées !',
                      style: TextStyle(color: AppTheme.subtitleColor(context)),
                    ),
                  ],
                ),
              )
            else
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: trophies.map((trophy) {
                  return _TrophyChip(
                    name: trophy.name,
                    icon: trophy.icon ?? '🏆',
                    date: trophy.dateEarned ?? DateTime.now(),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 200.ms);
  }

  Widget _buildProgressCard(BuildContext context, player) {
    // Calculer la progression vers le niveau suivant
    final currentPoints = player.stats?.totalPoints ?? 0;
    final pointsForNextLevel = _getPointsForLevel(player.level + 1);
    final pointsForCurrentLevel = _getPointsForLevel(player.level);
    final progress = (currentPoints - pointsForCurrentLevel) /
        (pointsForNextLevel - pointsForCurrentLevel);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '📈 Progression',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Niveau ${player.level}'),
                Text('Niveau ${player.level + 1}'),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              backgroundColor: AppTheme.progressTrackColor(context),
              valueColor: AlwaysStoppedAnimation(AppTheme.adaptivePrimary(context)),
            ),
            const SizedBox(height: 8),
            Text(
              '${pointsForNextLevel - currentPoints} points pour le niveau suivant',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.subtitleColor(context),
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 300.ms);
  }

  int _getPointsForLevel(int level) {
    // Formule simple: niveau^2 * 100
    return level * level * 100;
  }

  void _showLogoutDialog(BuildContext context, GameProvider provider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Êtes-vous sûr de vouloir vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              provider.logout();
              Navigator.pop(context);
            },
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  const _StatItem({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _TrophyChip extends StatelessWidget {
  final String name;
  final String icon;
  final DateTime date;

  const _TrophyChip({
    required this.name,
    required this.icon,
    required this.date,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Obtenu le ${_formatDate(date)}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.warningColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppTheme.warningColor.withOpacity(0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(icon, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 6),
            Text(
              name,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}
