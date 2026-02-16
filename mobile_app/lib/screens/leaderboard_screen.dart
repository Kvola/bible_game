import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shimmer/shimmer.dart';
import '../providers/game_provider.dart';
import '../models/game.dart';
import '../config/theme.dart';

/// Écran du classement
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadLeaderboard();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadLeaderboard() async {
    setState(() => _isLoading = true);
    final provider = context.read<GameProvider>();
    await provider.loadLeaderboard();
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Classement'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isLoading ? null : _loadLeaderboard,
            tooltip: 'Actualiser',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Global'),
            Tab(text: 'Cette session'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildGlobalLeaderboard(),
          _buildSessionLeaderboard(),
        ],
      ),
    );
  }

  Widget _buildGlobalLeaderboard() {
    return Consumer<GameProvider>(
      builder: (context, provider, _) {
        if (_isLoading) {
          return _buildLoadingState();
        }

        final leaderboard = provider.globalLeaderboard;
        if (leaderboard.isEmpty) {
          return _buildEmptyState('Aucun joueur dans le classement');
        }

        return RefreshIndicator(
          onRefresh: _loadLeaderboard,
          child: CustomScrollView(
            slivers: [
              // Top 3
              if (leaderboard.length >= 3)
                SliverToBoxAdapter(
                  child: _buildTopThree(leaderboard.take(3).toList()),
                ),

              // Liste restante
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final entry = leaderboard[index + (leaderboard.length >= 3 ? 3 : 0)];
                      return _LeaderboardTile(
                        entry: entry,
                        isCurrentPlayer: entry.playerId == provider.player?.id,
                      ).animate().fadeIn(delay: (50 * index).ms);
                    },
                    childCount: leaderboard.length >= 3 
                        ? leaderboard.length - 3 
                        : leaderboard.length,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSessionLeaderboard() {
    return Consumer<GameProvider>(
      builder: (context, provider, _) {
        final session = provider.currentSession;
        if (session == null) {
          return _buildEmptyState('Rejoignez une session pour voir le classement');
        }

        final leaderboard = provider.sessionLeaderboard;
        if (leaderboard.isEmpty) {
          return _buildEmptyState('Aucun joueur dans cette session');
        }

        return RefreshIndicator(
          onRefresh: () async {
            await provider.loadSessionLeaderboard();
          },
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: leaderboard.length,
            itemBuilder: (context, index) {
              final entry = leaderboard[index];
              return _LeaderboardTile(
                entry: entry,
                isCurrentPlayer: entry.playerId == provider.player?.id,
                showSessionPoints: true,
              ).animate().fadeIn(delay: (50 * index).ms);
            },
          ),
        );
      },
    );
  }

  Widget _buildTopThree(List<LeaderboardEntry> top3) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppTheme.primaryColor.withOpacity(0.1),
            Colors.transparent,
          ],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 2ème place
          if (top3.length > 1)
            _buildPodiumItem(top3[1], 2, 80)
                .animate()
                .fadeIn(delay: 200.ms)
                .slideY(begin: 0.3),
          // 1ère place
          _buildPodiumItem(top3[0], 1, 100)
              .animate()
              .fadeIn(delay: 100.ms)
              .slideY(begin: 0.3),
          // 3ème place
          if (top3.length > 2)
            _buildPodiumItem(top3[2], 3, 60)
                .animate()
                .fadeIn(delay: 300.ms)
                .slideY(begin: 0.3),
        ],
      ),
    );
  }

  Widget _buildPodiumItem(LeaderboardEntry entry, int position, double height) {
    final colors = [
      AppTheme.goldColor,
      AppTheme.silverColor,
      AppTheme.bronzeColor,
    ];
    final color = colors[position - 1];
    final medals = ['🥇', '🥈', '🥉'];

    return Column(
      children: [
        // Médaille
        Text(
          medals[position - 1],
          style: const TextStyle(fontSize: 32),
        ),
        const SizedBox(height: 8),
        // Avatar
        CircleAvatar(
          radius: position == 1 ? 36 : 28,
          backgroundColor: color,
          child: CircleAvatar(
            radius: position == 1 ? 32 : 24,
            backgroundColor: AppTheme.avatarBg(context),
            child: Text(
              entry.playerName[0].toUpperCase(),
              style: TextStyle(
                fontSize: position == 1 ? 24 : 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Nom
        SizedBox(
          width: 80,
          child: Text(
            entry.playerName,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: position == 1 ? 14 : 12,
            ),
          ),
        ),
        // Points
        Text(
          '${entry.totalPoints} pts',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: position == 1 ? 16 : 14,
          ),
        ),
        const SizedBox(height: 8),
        // Podium
        Container(
          width: 70,
          height: height,
          decoration: BoxDecoration(
            color: color.withOpacity(0.3),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(8),
            ),
          ),
          child: Center(
            child: Text(
              '$position',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingState() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 10,
      itemBuilder: (context, index) {
        return Shimmer.fromColors(
          baseColor: AppTheme.shimmerBaseColor(context),
          highlightColor: AppTheme.shimmerHighlightColor(context),
          child: Card(
            child: ListTile(
              leading: const CircleAvatar(),
              title: Container(
                height: 16,
                color: AppTheme.shimmerContentColor(context),
              ),
              subtitle: Container(
                height: 12,
                width: 100,
                color: AppTheme.shimmerContentColor(context),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            '🏆',
            style: TextStyle(fontSize: 64),
          ).animate().scale(duration: 600.ms, curve: Curves.elasticOut),
          const SizedBox(height: 16),
          Text(
            message,
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _LeaderboardTile extends StatelessWidget {
  final LeaderboardEntry entry;
  final bool isCurrentPlayer;
  final bool showSessionPoints;

  const _LeaderboardTile({
    required this.entry,
    this.isCurrentPlayer = false,
    this.showSessionPoints = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: isCurrentPlayer ? AppTheme.primaryColor.withOpacity(0.1) : null,
      child: ListTile(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Position
            SizedBox(
              width: 32,
              child: Text(
                '#${entry.rank}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _getRankColor(entry.rank),
                ),
              ),
            ),
            // Avatar
            CircleAvatar(
              backgroundColor: AppTheme.getRankColor(entry.rank.toString()),
              child: Text(
                entry.playerName[0].toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                entry.playerName,
                style: TextStyle(
                  fontWeight: isCurrentPlayer ? FontWeight.bold : null,
                ),
              ),
            ),
            if (isCurrentPlayer)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Vous',
                  style: TextStyle(color: Colors.white, fontSize: 10),
                ),
              ),
          ],
        ),
        subtitle: Row(
          children: [
            Text('Niveau ${entry.level}'),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: AppTheme.getRankColor(entry.rank.toString()).withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                entry.rankLabel,
                style: TextStyle(
                  fontSize: 10,
                  color: AppTheme.getRankColor(entry.rank.toString()),
                ),
              ),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.stars, color: AppTheme.warningColor, size: 16),
                const SizedBox(width: 4),
                Text(
                  '${entry.totalPoints}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            Text(
              '${entry.gamesPlayed} parties',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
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
        return Colors.grey;
    }
  }
}
