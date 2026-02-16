import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/game_provider.dart';
import '../services/connectivity_service.dart';
import '../models/game.dart';
import '../models/player.dart';
import '../config/theme.dart';
import 'session_lobby_screen.dart';
import 'login_screen.dart';

/// Écran de création de session de jeu
class CreateSessionScreen extends StatefulWidget {
  const CreateSessionScreen({super.key});

  @override
  State<CreateSessionScreen> createState() => _CreateSessionScreenState();
}

class _CreateSessionScreenState extends State<CreateSessionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  
  String _gameMode = 'solo';
  String _difficulty = 'easy';
  int _questionCount = 10;
  bool _isCreating = false;
  List<Difficulty> _difficulties = [];
  List<Team> _teams = [];
  final List<int> _selectedTeamIds = [];

  @override
  void initState() {
    super.initState();
    _nameController.text = 'Partie ${DateTime.now().day}/${DateTime.now().month}';
    _loadData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final provider = context.read<GameProvider>();
    await Future.wait([
      provider.loadDifficulties(),
      provider.loadTeams(),
    ]);
    if (mounted) {
      setState(() {
        _difficulties = provider.difficulties;
        _teams = provider.teams;
      });
    }
  }

  Future<void> _createSession() async {
    if (!_formKey.currentState!.validate()) return;

    final provider = context.read<GameProvider>();

    if (!provider.isAuthenticated) {
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      if (result != true) return;
    }

    setState(() => _isCreating = true);

    try {
      final session = await provider.createSession(
        name: _nameController.text.trim(),
        gameMode: _gameMode,
        difficultyCode: _difficulty,
        questionCount: _questionCount,
        teamIds: _gameMode == 'team' ? _selectedTeamIds : null,
      );

      if (!mounted) return;

      if (session != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => SessionLobbyScreen(sessionCode: session.code),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(provider.error ?? 'Erreur lors de la création'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nouvelle partie'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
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
                        AppTheme.primaryColor.withOpacity(0.1),
                        AppTheme.accentColor.withOpacity(0.05),
                      ],
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text('🎮', style: TextStyle(fontSize: 48))
                          .animate()
                          .scale(duration: 600.ms, curve: Curves.elasticOut),
                      const SizedBox(height: 8),
                      Text(
                        'Créer une partie',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Configurez et lancez une session de jeu',
                        style: TextStyle(color: AppTheme.subtitleColor(context)),
                      ),
                    ],
                  ),
                ),
              ).animate().fadeIn(),

              const SizedBox(height: 24),

              // Nom de la session
              Text(
                '📝 Nom de la partie',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  hintText: 'Ex: Quiz du dimanche',
                  prefixIcon: Icon(Icons.edit),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Veuillez entrer un nom';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 24),

              // Mode de jeu
              Text(
                '🎯 Mode de jeu',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildModeCard(
                      mode: 'solo',
                      icon: Icons.person,
                      title: 'Solo',
                      subtitle: 'Jeu individuel',
                      color: AppTheme.infoColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildModeCard(
                      mode: 'team',
                      icon: Icons.groups,
                      title: 'Équipe',
                      subtitle: 'Jeu en équipe',
                      color: AppTheme.successColor,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Sélection de la difficulté
              Text(
                '⚡ Difficulté',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  _buildDifficultyChip('easy', '🌱 Facile', AppTheme.successColor),
                  _buildDifficultyChip('medium', '⚡ Moyen', AppTheme.warningColor),
                  _buildDifficultyChip('hard', '🔥 Difficile', AppTheme.errorColor),
                ],
              ),

              const SizedBox(height: 24),

              // Nombre de questions
              Text(
                '📖 Nombre de questions',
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
                      Text(
                        '$_questionCount',
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                      ),
                      Slider(
                        value: _questionCount.toDouble(),
                        min: 5,
                        max: 50,
                        divisions: 9,
                        label: '$_questionCount',
                        onChanged: (value) {
                          setState(() => _questionCount = value.toInt());
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('5', style: TextStyle(color: AppTheme.subtitleColor(context))),
                          Text('50', style: TextStyle(color: AppTheme.subtitleColor(context))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Sélection des équipes (mode équipe)
              if (_gameMode == 'team') ...[
                const SizedBox(height: 24),
                Text(
                  '👥 Équipes',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                if (_teams.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          const Icon(Icons.info_outline, color: AppTheme.infoColor),
                          const SizedBox(height: 8),
                          const Text(
                            'Aucune équipe disponible. Les équipes seront créées automatiquement.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...List.generate(_teams.length, (index) {
                    final team = _teams[index];
                    final isSelected = _selectedTeamIds.contains(team.id);
                    return Card(
                      color: isSelected ? AppTheme.primaryColor.withOpacity(0.1) : null,
                      child: CheckboxListTile(
                        value: isSelected,
                        onChanged: (value) {
                          setState(() {
                            if (value == true) {
                              _selectedTeamIds.add(team.id);
                            } else {
                              _selectedTeamIds.remove(team.id);
                            }
                          });
                        },
                        title: Text(team.name),
                        subtitle: team.motto != null ? Text(team.motto!) : null,
                        secondary: CircleAvatar(
                          backgroundColor: _parseColor(team.color),
                          child: Text(
                            team.name[0],
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    );
                  }),
              ],

              const SizedBox(height: 32),

              // Bouton créer
              FilledButton.icon(
                onPressed: _isCreating ? null : _createSession,
                icon: _isCreating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.add_circle, size: 24),
                label: Text(
                  _isCreating ? 'Création...' : 'Créer la partie',
                  style: const TextStyle(fontSize: 18),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 60),
                ),
              ).animate().fadeIn(delay: 200.ms),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeCard({
    required String mode,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    final isSelected = _gameMode == mode;
    return Card(
      color: isSelected ? color.withOpacity(0.15) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected ? color : Colors.transparent,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: () => setState(() => _gameMode = mode),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, size: 32, color: isSelected ? color : AppTheme.subtitleColor(context)),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isSelected ? color : null,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: AppTheme.subtitleColor(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDifficultyChip(String code, String label, Color color) {
    final isSelected = _difficulty == code;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: color.withOpacity(0.2),
      labelStyle: TextStyle(
        color: isSelected ? color : null,
        fontWeight: isSelected ? FontWeight.bold : null,
      ),
      onSelected: (selected) {
        if (selected) setState(() => _difficulty = code);
      },
    );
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
