import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/game_provider.dart';
import '../config/theme.dart';
import '../models/game.dart';
import 'session_lobby_screen.dart';
import 'login_screen.dart';

/// Écran pour rejoindre une session de jeu
class JoinGameScreen extends StatefulWidget {
  const JoinGameScreen({super.key});

  @override
  State<JoinGameScreen> createState() => _JoinGameScreenState();
}

class _JoinGameScreenState extends State<JoinGameScreen> {
  final _codeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  GameSession? _previewSession;
  int? _selectedTeamId;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  /// Pré-visualiser la session avant de rejoindre
  Future<void> _previewSession2() async {
    if (_codeController.text.trim().length < 4) return;

    final provider = context.read<GameProvider>();
    final code = _codeController.text.trim().toUpperCase();
    final session = await provider.loadSession(code);

    if (mounted) {
      setState(() {
        _previewSession = session;
        _selectedTeamId = null;
      });
    }
  }

  Future<void> _joinSession() async {
    if (!_formKey.currentState!.validate()) return;

    final provider = context.read<GameProvider>();

    // Vérifier si l'utilisateur est connecté
    if (!provider.isAuthenticated) {
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      if (result != true) return;
    }

    // Si session en mode équipe, vérifier qu'une équipe est sélectionnée
    if (_previewSession?.isTeamMode == true && _selectedTeamId == null) {
      _showError('Veuillez sélectionner une équipe');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final code = _codeController.text.trim().toUpperCase();
      final success = await provider.joinSession(code, teamId: _selectedTeamId);

      if (!mounted) return;

      if (success) {
        // Naviguer vers le lobby au lieu du jeu directement
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SessionLobbyScreen(sessionCode: code),
          ),
        );
      } else {
        _showError(provider.error ?? 'Impossible de rejoindre la session');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.errorColor,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rejoindre une partie'),
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Illustration
              Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  children: [
                    const Text(
                      '🎮',
                      style: TextStyle(fontSize: 64),
                    ).animate().scale(
                      duration: 600.ms,
                      curve: Curves.elasticOut,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Prêt à jouer ?',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Entrez le code de session fourni par l\'organisateur',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.subtitleColor(context),
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn().slideY(begin: -0.1),

              const SizedBox(height: 32),

              // Champ de code
              Text(
                'Code de session',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _codeController,
                decoration: InputDecoration(
                  hintText: 'Ex: ABC123',
                  prefixIcon: const Icon(Icons.vpn_key),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.paste),
                    onPressed: () async {
                      final data = await Clipboard.getData(Clipboard.kTextPlain);
                      if (data?.text != null) {
                        _codeController.text = data!.text!.trim();
                      }
                    },
                    tooltip: 'Coller',
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                  UpperCaseTextFormatter(),
                  LengthLimitingTextInputFormatter(10),
                ],
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Veuillez entrer un code de session';
                  }
                  if (value.length < 4) {
                    return 'Le code doit contenir au moins 4 caractères';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _previewSession2(),
                onChanged: (_) {
                  // Réinitialiser la preview si le code change
                  if (_previewSession != null) {
                    setState(() {
                      _previewSession = null;
                      _selectedTeamId = null;
                    });
                  }
                },
              ).animate().fadeIn(delay: 200.ms),

              const SizedBox(height: 16),

              // Bouton aperçu
              OutlinedButton.icon(
                onPressed: _isLoading ? null : _previewSession2,
                icon: const Icon(Icons.preview),
                label: const Text('Voir la session'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                ),
              ),

              // Aperçu de la session
              if (_previewSession != null) ...[
                const SizedBox(height: 16),
                _buildSessionPreview(context),
              ],

              const SizedBox(height: 24),

              // Bouton rejoindre
              FilledButton.icon(
                onPressed: _isLoading ? null : _joinSession,
                icon: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.play_arrow),
                label: Text(_isLoading ? 'Connexion...' : 'Rejoindre la partie'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 56),
                ),
              ).animate().fadeIn(delay: 400.ms),

              const SizedBox(height: 32),

              // Informations sur le mode de jeu
              _buildGameModeInfo(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSessionPreview(BuildContext context) {
    final session = _previewSession!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.info, color: AppTheme.primaryColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    session.name,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                Chip(
                  label: Text(session.stateLabel),
                  backgroundColor: session.isRunning
                      ? AppTheme.successColor.withOpacity(0.2)
                      : AppTheme.infoColor.withOpacity(0.2),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              children: [
                Chip(
                  avatar: Icon(
                    session.isTeamMode ? Icons.groups : Icons.person,
                    size: 16,
                  ),
                  label: Text(session.gameModeLabel),
                ),
                Chip(
                  avatar: const Icon(Icons.speed, size: 16),
                  label: Text(session.difficulty?.name ?? 'Standard'),
                ),
                Chip(
                  avatar: const Icon(Icons.quiz, size: 16),
                  label: Text('${session.questionCount} questions'),
                ),
                Chip(
                  avatar: const Icon(Icons.people, size: 16),
                  label: Text('${session.playerCount} joueur(s)'),
                ),
              ],
            ),
            // Sélection d'équipe si mode équipe
            if (session.isTeamMode &&
                session.teams != null &&
                session.teams!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Choisissez votre équipe :',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              ...session.teams!.map((team) => RadioListTile<int>(
                    value: team.id,
                    groupValue: _selectedTeamId,
                    onChanged: (val) => setState(() => _selectedTeamId = val),
                    title: Text(team.name),
                    subtitle: Text('${team.playerCount} joueur(s)'),
                    secondary: CircleAvatar(
                      backgroundColor: _parseTeamColor(team.color),
                      child: Text(
                        team.name[0],
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  )),
            ],
          ],
        ),
      ),
    ).animate().fadeIn();
  }

  Color _parseTeamColor(String? colorStr) {
    if (colorStr == null) return AppTheme.primaryColor;
    try {
      final hex = colorStr.replaceFirst('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return AppTheme.primaryColor;
    }
  }

  Widget _buildGameModeInfo(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.info_outline, color: AppTheme.infoColor),
                const SizedBox(width: 8),
                Text(
                  'Modes de jeu disponibles',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildModeItem(
              context,
              icon: Icons.person,
              title: 'Mode Solo',
              description: 'Chaque joueur joue individuellement',
              color: AppTheme.infoColor,
            ),
            const Divider(height: 24),
            _buildModeItem(
              context,
              icon: Icons.groups,
              title: 'Mode Équipe',
              description: 'Jouez en équipe et cumulez vos points',
              color: AppTheme.successColor,
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 600.ms);
  }

  Widget _buildModeItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String description,
    required Color color,
  }) {
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: color.withOpacity(0.1),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                description,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Formatter pour convertir le texte en majuscules
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}
