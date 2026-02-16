import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/game_provider.dart';
import '../providers/offline_game_provider.dart';
import '../services/connectivity_service.dart';
import '../services/sync_service.dart';
import '../models/offline_data.dart';
import '../config/theme.dart';
import 'join_game_screen.dart';
import 'leaderboard_screen.dart';
import 'profile_screen.dart';
import 'offline_game_screen.dart';
import 'offline_setup_screen.dart';
import 'create_session_screen.dart';
import 'login_screen.dart';

/// Écran d'accueil du jeu
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const _HomeContent(),
    const JoinGameScreen(),
    const LeaderboardScreen(),
    const ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Accueil',
          ),
          NavigationDestination(
            icon: Icon(Icons.play_circle_outline),
            selectedIcon: Icon(Icons.play_circle),
            label: 'Jouer',
          ),
          NavigationDestination(
            icon: Icon(Icons.leaderboard_outlined),
            selectedIcon: Icon(Icons.leaderboard),
            label: 'Classement',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

/// Contenu de l'écran d'accueil
class _HomeContent extends StatelessWidget {
  const _HomeContent();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final player = provider.player;

    return CustomScrollView(
      slivers: [
        // AppBar avec titre
        SliverAppBar(
          expandedHeight: 200,
          floating: false,
          pinned: true,
          flexibleSpace: FlexibleSpaceBar(
            title: const Text('Jeu Biblique'),
            background: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppTheme.primaryColor,
                    AppTheme.primaryColor.withOpacity(0.8),
                  ],
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset(
                        'assets/images/logo.png',
                        width: 72,
                        height: 72,
                      ),
                    ).animate().scale(
                      duration: 600.ms,
                      curve: Curves.elasticOut,
                    ),
                    const SizedBox(height: 8),
                    if (player != null)
                      Text(
                        'Bienvenue, ${player.name}!',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                        ),
                      ).animate().fadeIn(delay: 300.ms),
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
              // Indicateur de connectivité et sync
              _buildConnectivityBanner(context),
              
              // Message de bienvenue
              if (player != null) ...[
                _buildWelcomeCard(context, player),
                const SizedBox(height: 16),
              ],

              // Actions rapides
              _buildQuickActions(context),
              const SizedBox(height: 24),

              // Comment jouer
              _buildHowToPlay(context),
              const SizedBox(height: 24),

              // Statistiques rapides
              if (player?.stats != null) ...[
                _buildQuickStats(context, player!),
                const SizedBox(height: 24),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildConnectivityBanner(BuildContext context) {
    final connectivity = context.watch<ConnectivityService>();
    final syncService = context.watch<SyncService>();
    
    // Si en ligne et pas de scores en attente, ne rien afficher
    if (connectivity.isOnline && !syncService.hasPendingData) {
      return const SizedBox.shrink();
    }

    return Column(
      children: [
        // Bannière hors ligne
        if (connectivity.isOffline)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.wifi_off, color: Colors.orange),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Mode hors ligne',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.orange,
                        ),
                      ),
                      Text(
                        'Jouez en Solo, vos scores seront synchronisés au retour de la connexion',
                        style: TextStyle(fontSize: 12, color: AppTheme.subtitleColor(context)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ).animate().fadeIn().slideY(begin: -0.3),

        // Bannière de scores en attente
        if (syncService.hasPendingData)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.infoColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.infoColor.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                if (syncService.status == SyncStatus.syncing)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  const Icon(Icons.cloud_upload, color: AppTheme.infoColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        syncService.status == SyncStatus.syncing
                            ? 'Synchronisation en cours...'
                            : '${syncService.pendingCount} scores en attente',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.infoColor,
                        ),
                      ),
                      if (connectivity.isOnline && syncService.status != SyncStatus.syncing)
                        Text(
                          'Appuyez pour synchroniser maintenant',
                          style: TextStyle(fontSize: 12, color: AppTheme.subtitleColor(context)),
                        ),
                    ],
                  ),
                ),
                if (connectivity.isOnline && syncService.status != SyncStatus.syncing)
                  IconButton(
                    icon: const Icon(Icons.sync, color: AppTheme.infoColor),
                    onPressed: () => syncService.syncAll(),
                  ),
              ],
            ),
          ).animate().fadeIn(),
      ],
    );
  }

  Widget _buildWelcomeCard(BuildContext context, player) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: AppTheme.primaryColor,
              child: Text(
                player.name[0].toUpperCase(),
                style: const TextStyle(
                  fontSize: 24,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    player.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.getRankColor(player.rank),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          player.rankLabel,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Niveau ${player.level}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              children: [
                Text(
                  '${player.stats?.totalPoints ?? 0}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: AppTheme.primaryColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Text('points', style: TextStyle(fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn().slideX(begin: -0.1);
  }

  Widget _buildQuickActions(BuildContext context) {
    final connectivity = context.watch<ConnectivityService>();
    final gameProvider = context.watch<GameProvider>();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '🎮 Jouer maintenant',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        
        // Mode Solo Hors Ligne - Toujours disponible si connecté
        if (gameProvider.isAuthenticated)
          _ActionCard(
            icon: Icons.offline_bolt,
            title: 'Solo Hors Ligne',
            subtitle: connectivity.isOffline 
                ? 'Disponible maintenant' 
                : 'Jouez même sans connexion',
            color: Colors.orange,
            badge: connectivity.isOffline ? '🔥' : null,
            onTap: () => _startOfflineGame(context),
          ).animate().fadeIn(delay: 100.ms),
        
        if (gameProvider.isAuthenticated)
          const SizedBox(height: 12),
        
        Row(
          children: [
            Expanded(
              child: _ActionCard(
                icon: Icons.person,
                title: 'Mode Solo',
                subtitle: 'Session en ligne',
                color: AppTheme.infoColor,
                enabled: connectivity.isOnline,
                onTap: () => _navigateToJoin(context),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ActionCard(
                icon: Icons.groups,
                title: 'Mode Équipe',
                subtitle: 'Jouez en équipe',
                color: AppTheme.successColor,
                enabled: connectivity.isOnline,
                onTap: () => _navigateToJoin(context),
              ),
            ),
          ],
        ),

        if (connectivity.isOnline && gameProvider.isAuthenticated) ...[
          const SizedBox(height: 12),
          _ActionCard(
            icon: Icons.add_circle,
            title: 'Créer une partie',
            subtitle: 'Organisez votre propre session de jeu biblique',
            color: AppTheme.primaryColor,
            onTap: () => _createSession(context),
          ),
        ],
      ],
    ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1);
  }

  Future<void> _startOfflineGame(BuildContext context) async {
    final gameProvider = context.read<GameProvider>();
    
    // Vérifier si connecté
    if (!gameProvider.isAuthenticated) {
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      if (result != true) return;
    }
    
    // Naviguer vers l'écran de configuration hors ligne
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OfflineSetupScreen()),
    );
  }

  void _createSession(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreateSessionScreen()),
    );
  }

  Widget _buildHowToPlay(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.help_outline, color: AppTheme.primaryColor),
                const SizedBox(width: 8),
                Text(
                  'Comment jouer ?',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 12),
            const _HowToPlayStep(
              number: '1',
              text: 'Entrez le code de session fourni par l\'organisateur',
            ),
            const _HowToPlayStep(
              number: '2',
              text: 'Lisez le verset biblique affiché',
            ),
            const _HowToPlayStep(
              number: '3',
              text: 'Devinez le livre, chapitre et verset',
            ),
            const _HowToPlayStep(
              number: '4',
              text: 'Gagnez des points et montez dans le classement !',
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 400.ms);
  }

  Widget _buildQuickStats(BuildContext context, player) {
    final stats = player.stats!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '📊 Vos statistiques',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.games,
                value: '${stats.totalGames}',
                label: 'Parties',
              ),
            ),
            Expanded(
              child: _StatCard(
                icon: Icons.check_circle,
                value: '${stats.accuracyRate.toStringAsFixed(0)}%',
                label: 'Réussite',
              ),
            ),
            Expanded(
              child: _StatCard(
                icon: Icons.local_fire_department,
                value: '${stats.bestStreak}',
                label: 'Meilleure série',
              ),
            ),
          ],
        ),
      ],
    ).animate().fadeIn(delay: 600.ms);
  }

  void _navigateToJoin(BuildContext context) {
    // Navigate to join tab (index 1)
    final homeState = context.findAncestorStateOfType<_HomeScreenState>();
    homeState?.setState(() => homeState._currentIndex = 1);
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final bool enabled;
  final String? badge;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.enabled = true,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = enabled ? color : Colors.grey;
    
    return Card(
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Opacity(
          opacity: enabled ? 1.0 : 0.5,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Stack(
              children: [
                Column(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: effectiveColor.withOpacity(0.1),
                      child: Icon(icon, color: effectiveColor),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall,
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
                if (badge != null)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Text(badge!, style: const TextStyle(fontSize: 18)),
                  ),
                if (!enabled)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Icon(Icons.wifi_off, size: 16, color: AppTheme.subtitleColor(context)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HowToPlayStep extends StatelessWidget {
  final String number;
  final String text;

  const _HowToPlayStep({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: AppTheme.primaryColor,
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Icon(icon, color: AppTheme.primaryColor, size: 24),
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
            ),
          ],
        ),
      ),
    );
  }
}
