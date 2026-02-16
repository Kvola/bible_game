import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/game_provider.dart';
import '../models/game.dart';
import '../config/theme.dart';
import 'game_screen.dart';

/// Écran de lobby / salle d'attente avant le début d'une partie
class SessionLobbyScreen extends StatefulWidget {
  final String sessionCode;

  const SessionLobbyScreen({super.key, required this.sessionCode});

  @override
  State<SessionLobbyScreen> createState() => _SessionLobbyScreenState();
}

class _SessionLobbyScreenState extends State<SessionLobbyScreen> {
  Timer? _pollingTimer;
  GameSession? _session;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSession();
    _startPolling();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _refreshSession();
    });
  }

  Future<void> _loadSession() async {
    setState(() => _isLoading = true);
    final provider = context.read<GameProvider>();
    final session = await provider.loadSession(widget.sessionCode);
    if (mounted) {
      setState(() {
        _session = session;
        _isLoading = false;
      });
      
      // Si la session est en cours, passer directement au jeu
      if (session?.isRunning == true) {
        _goToGame();
      }
    }
  }

  Future<void> _refreshSession() async {
    final provider = context.read<GameProvider>();
    final session = await provider.loadSession(widget.sessionCode);
    if (mounted && session != null) {
      setState(() => _session = session);
      
      // Si la session vient de démarrer, naviguer vers le jeu
      if (session.isRunning) {
        _pollingTimer?.cancel();
        _goToGame();
      }
    }
  }

  void _goToGame() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const GameScreen()),
    );
  }

  void _copyCode() {
    Clipboard.setData(ClipboardData(text: widget.sessionCode));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Code copié dans le presse-papiers'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _leaveSession() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quitter la session ?'),
        content: const Text('Êtes-vous sûr de vouloir quitter cette session ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context); // close dialog
              Navigator.pop(context); // leave lobby
              context.read<GameProvider>().leaveSession();
            },
            child: const Text('Quitter'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Salle d\'attente'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _leaveSession,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadSession,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _session == null
              ? _buildErrorState()
              : _buildLobby(),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('😕', style: TextStyle(fontSize: 64)),
          const SizedBox(height: 16),
          const Text('Session introuvable'),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Retour'),
          ),
        ],
      ),
    );
  }

  Widget _buildLobby() {
    final session = _session!;
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Code de session (grand, copiable)
          Card(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.primaryColor.withOpacity(0.1),
                    AppTheme.accentColor.withOpacity(0.05),
                  ],
                ),
              ),
              child: Column(
                children: [
                  Text(
                    'Code de la partie',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: AppTheme.subtitleColor(context),
                        ),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _copyCode,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          session.code,
                          style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                                letterSpacing: 8,
                                color: AppTheme.primaryColor,
                              ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.copy, color: AppTheme.primaryColor),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Partagez ce code aux autres joueurs',
                    style: TextStyle(fontSize: 12, color: AppTheme.subtitleColor(context)),
                  ),
                ],
              ),
            ),
          ).animate().fadeIn().scale(begin: const Offset(0.95, 0.95)),

          const SizedBox(height: 16),

          // Infos de la session
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    session.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildInfoChip(
                        Icons.gamepad,
                        session.gameModeLabel,
                        session.isTeamMode ? AppTheme.successColor : AppTheme.infoColor,
                      ),
                      _buildInfoChip(
                        Icons.speed,
                        session.difficulty?.name ?? 'Standard',
                        AppTheme.warningColor,
                      ),
                      _buildInfoChip(
                        Icons.quiz,
                        '${session.questionCount} Q',
                        AppTheme.primaryColor,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ).animate().fadeIn(delay: 100.ms),

          const SizedBox(height: 16),

          // État de la session
          Card(
            color: _getStateColor(session.state).withOpacity(0.1),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    _getStateIcon(session.state),
                    color: _getStateColor(session.state),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'État: ${session.stateLabel}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _getStateColor(session.state),
                          ),
                        ),
                        Text(
                          _getStateDescription(session.state),
                          style: TextStyle(fontSize: 12, color: AppTheme.subtitleColor(context)),
                        ),
                      ],
                    ),
                  ),
                  if (session.state == 'draft' || session.state == 'ready')
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            ),
          ).animate().fadeIn(delay: 200.ms),

          const SizedBox(height: 16),

          // Liste des joueurs
          Text(
            '👥 Joueurs (${session.playerCount})',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          if (session.players != null && session.players!.isNotEmpty)
            ...session.players!.asMap().entries.map((entry) {
              final index = entry.key;
              final player = entry.value;
              final provider = context.read<GameProvider>();
              final isMe = player.id == provider.player?.id;
              
              // En mode équipe, trouver l'équipe du joueur
              String? playerTeamName;
              String? playerTeamColor;
              if (session.isTeamMode && session.teams != null) {
                for (final team in session.teams!) {
                  if (team.playerNames != null && team.playerNames!.contains(player.name)) {
                    playerTeamName = team.name;
                    playerTeamColor = team.color;
                    break;
                  }
                }
              }
              
              return Card(
                color: isMe ? AppTheme.primaryColor.withOpacity(0.1) : null,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: playerTeamColor != null
                        ? _parseColor(playerTeamColor)
                        : AppTheme.teamColors[index % AppTheme.teamColors.length],
                    child: Text(
                      player.name[0].toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                  title: Row(
                    children: [
                      Text(player.name),
                      if (isMe) ...[
                        const SizedBox(width: 8),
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
                    ],
                  ),
                  subtitle: playerTeamName != null
                      ? Text(
                          'Équipe $playerTeamName',
                          style: TextStyle(
                            fontSize: 11,
                            color: _parseColor(playerTeamColor),
                            fontWeight: FontWeight.w500,
                          ),
                        )
                      : null,
                  trailing: const Icon(Icons.check_circle, color: AppTheme.successColor),
                ),
              ).animate().fadeIn(delay: (100 * index).ms);
            })
          else if (session.isTeamMode && session.teams != null && session.teams!.isNotEmpty)
            // En mode équipe, si la liste players est vide, on affiche les joueurs depuis les équipes
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...session.teams!.expand((team) {
                      if (team.playerNames == null || team.playerNames!.isEmpty) {
                        return <Widget>[];
                      }
                      return team.playerNames!.asMap().entries.map((entry) {
                        final playerName = entry.value;
                        final provider = context.read<GameProvider>();
                        final isMe = playerName == provider.player?.name;
                        return ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 14,
                            backgroundColor: _parseColor(team.color),
                            child: Text(
                              playerName[0].toUpperCase(),
                              style: const TextStyle(color: Colors.white, fontSize: 12),
                            ),
                          ),
                          title: Row(
                            children: [
                              Text(playerName, style: const TextStyle(fontSize: 13)),
                              if (isMe) ...[
                                const SizedBox(width: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryColor,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text('Vous', style: TextStyle(color: Colors.white, fontSize: 9)),
                                ),
                              ],
                            ],
                          ),
                          trailing: Text(
                            team.name,
                            style: TextStyle(fontSize: 11, color: _parseColor(team.color), fontWeight: FontWeight.w500),
                          ),
                        );
                      });
                    }),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Text('⏳', style: TextStyle(fontSize: 32)),
                    const SizedBox(height: 8),
                    Text(
                      'En attente d\'autres joueurs...',
                      style: TextStyle(color: AppTheme.subtitleColor(context)),
                    ),
                  ],
                ),
              ),
            ),

          // Équipes (si mode équipe)
          if (session.isTeamMode && session.teams != null && session.teams!.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              '🏆 Équipes',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            ...session.teams!.map((team) {
              final provider = context.read<GameProvider>();
              final isMyTeam = provider.currentSessionTeamId == team.id;
              final teamColor = _parseColor(team.color);
              
              return Card(
                color: isMyTeam ? teamColor.withOpacity(0.08) : null,
                shape: isMyTeam
                    ? RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: teamColor, width: 2),
                      )
                    : null,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: teamColor,
                            child: Text(
                              team.name.isNotEmpty ? team.name[0] : '?',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      team.name,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                    ),
                                    if (isMyTeam) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: teamColor,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Text(
                                          'Mon équipe',
                                          style: TextStyle(color: Colors.white, fontSize: 9),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (team.playerNames != null && team.playerNames!.isNotEmpty)
                                  Text(
                                    team.playerNames!.join(', '),
                                    style: TextStyle(fontSize: 11, color: AppTheme.subtitleColor(context)),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                          Chip(
                            label: Text('${team.playerCount} joueurs'),
                            backgroundColor: teamColor.withOpacity(0.1),
                            labelStyle: TextStyle(fontSize: 11, color: teamColor),
                          ),
                        ],
                      ),
                      if (team.score > 0) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(Icons.stars, size: 14, color: AppTheme.warningColor),
                            const SizedBox(width: 4),
                            Text(
                              '${team.score} pts',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: teamColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],

          const SizedBox(height: 24),

          // Message d'aide
          Card(
            color: AppTheme.infoColor.withOpacity(0.1),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: AppTheme.infoColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'La partie démarre automatiquement quand l\'organisateur la lance depuis le tableau de bord.',
                      style: TextStyle(fontSize: 13, color: AppTheme.subtitleColor(context)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Color _getStateColor(String state) {
    switch (state) {
      case 'running':
        return AppTheme.successColor;
      case 'ready':
        return AppTheme.infoColor;
      case 'paused':
        return AppTheme.warningColor;
      case 'finished':
        return Colors.grey;
      case 'cancelled':
        return AppTheme.errorColor;
      default:
        return AppTheme.infoColor;
    }
  }

  IconData _getStateIcon(String state) {
    switch (state) {
      case 'running':
        return Icons.play_arrow;
      case 'ready':
        return Icons.check_circle;
      case 'paused':
        return Icons.pause;
      case 'finished':
        return Icons.flag;
      case 'cancelled':
        return Icons.cancel;
      default:
        return Icons.hourglass_empty;
    }
  }

  String _getStateDescription(String state) {
    switch (state) {
      case 'draft':
        return 'La session est en cours de préparation...';
      case 'ready':
        return 'La session est prête, en attente du lancement...';
      case 'running':
        return 'La partie est en cours !';
      case 'paused':
        return 'La partie est en pause.';
      case 'finished':
        return 'La partie est terminée.';
      default:
        return '';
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
