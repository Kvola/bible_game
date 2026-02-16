import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/game_provider.dart';
import '../config/theme.dart';

/// Écran de connexion/inscription
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _loginFormKey = GlobalKey<FormState>();
  final _registerFormKey = GlobalKey<FormState>();

  // Login fields
  final _loginUsernameController = TextEditingController();
  final _loginPasswordController = TextEditingController();

  // Register fields
  final _registerNameController = TextEditingController();
  final _registerUsernameController = TextEditingController();
  final _registerPasswordController = TextEditingController();
  final _registerEmailController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginUsernameController.dispose();
    _loginPasswordController.dispose();
    _registerNameController.dispose();
    _registerUsernameController.dispose();
    _registerPasswordController.dispose();
    _registerEmailController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_loginFormKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final provider = context.read<GameProvider>();
      final success = await provider.login(
        _loginUsernameController.text.trim(),
        _loginPasswordController.text,
      );

      if (!mounted) return;

      if (success) {
        Navigator.pop(context, true);
      } else {
        _showError(provider.error ?? 'Échec de la connexion');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _register() async {
    if (!_registerFormKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final provider = context.read<GameProvider>();
      final success = await provider.register(
        _registerNameController.text.trim(),
        username: _registerUsernameController.text.trim(),
        password: _registerPasswordController.text,
        email: _registerEmailController.text.trim().isEmpty
            ? null
            : _registerEmailController.text.trim(),
      );

      if (!mounted) return;

      if (success) {
        Navigator.pop(context, true);
      } else {
        _showError(provider.error ?? 'Échec de l\'inscription');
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
        title: const Text('Compte joueur'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Connexion'),
            Tab(text: 'Inscription'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildLoginTab(),
          _buildRegisterTab(),
        ],
      ),
    );
  }

  Widget _buildLoginTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _loginFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            const _AuthHeader(
              emoji: '👋',
              title: 'Bon retour !',
              subtitle: 'Connectez-vous pour continuer',
            ),

            const SizedBox(height: 32),

            // Username
            TextFormField(
              controller: _loginUsernameController,
              decoration: const InputDecoration(
                labelText: 'Nom d\'utilisateur',
                prefixIcon: Icon(Icons.person),
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Veuillez entrer votre nom d\'utilisateur';
                }
                return null;
              },
            ).animate().fadeIn(delay: 200.ms),

            const SizedBox(height: 16),

            // Password
            TextFormField(
              controller: _loginPasswordController,
              decoration: InputDecoration(
                labelText: 'Mot de passe',
                prefixIcon: const Icon(Icons.lock),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () {
                    setState(() => _obscurePassword = !_obscurePassword);
                  },
                ),
              ),
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _login(),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Veuillez entrer votre mot de passe';
                }
                return null;
              },
            ).animate().fadeIn(delay: 300.ms),

            const SizedBox(height: 24),

            // Login button
            FilledButton(
              onPressed: _isLoading ? null : _login,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 56),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Se connecter'),
            ).animate().fadeIn(delay: 400.ms),

            const SizedBox(height: 16),

            // Switch to register
            TextButton(
              onPressed: () => _tabController.animateTo(1),
              child: const Text('Pas encore de compte ? S\'inscrire'),
            ).animate().fadeIn(delay: 500.ms),
          ],
        ),
      ),
    );
  }

  Widget _buildRegisterTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _registerFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            const _AuthHeader(
              emoji: '🎉',
              title: 'Bienvenue !',
              subtitle: 'Créez votre compte pour jouer',
            ),

            const SizedBox(height: 32),

            // Name
            TextFormField(
              controller: _registerNameController,
              decoration: const InputDecoration(
                labelText: 'Nom affiché *',
                prefixIcon: Icon(Icons.badge),
                border: OutlineInputBorder(),
                helperText: 'Comment voulez-vous être appelé ?',
              ),
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Veuillez entrer votre nom';
                }
                if (value.length < 2) {
                  return 'Le nom doit contenir au moins 2 caractères';
                }
                return null;
              },
            ).animate().fadeIn(delay: 200.ms),

            const SizedBox(height: 16),

            // Username
            TextFormField(
              controller: _registerUsernameController,
              decoration: const InputDecoration(
                labelText: 'Nom d\'utilisateur *',
                prefixIcon: Icon(Icons.person),
                border: OutlineInputBorder(),
                helperText: 'Utilisé pour la connexion',
              ),
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Veuillez entrer un nom d\'utilisateur';
                }
                if (value.length < 3) {
                  return 'Le nom d\'utilisateur doit contenir au moins 3 caractères';
                }
                if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(value)) {
                  return 'Utilisez uniquement lettres, chiffres et underscore';
                }
                return null;
              },
            ).animate().fadeIn(delay: 300.ms),

            const SizedBox(height: 16),

            // Email (optional)
            TextFormField(
              controller: _registerEmailController,
              decoration: const InputDecoration(
                labelText: 'Email (optionnel)',
                prefixIcon: Icon(Icons.email),
                border: OutlineInputBorder(),
                helperText: 'Pour la récupération du compte',
              ),
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value != null && value.isNotEmpty) {
                  if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                      .hasMatch(value)) {
                    return 'Veuillez entrer un email valide';
                  }
                }
                return null;
              },
            ).animate().fadeIn(delay: 400.ms),

            const SizedBox(height: 16),

            // Password
            TextFormField(
              controller: _registerPasswordController,
              decoration: InputDecoration(
                labelText: 'Mot de passe *',
                prefixIcon: const Icon(Icons.lock),
                border: const OutlineInputBorder(),
                helperText: 'Au moins 4 caractères',
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () {
                    setState(() => _obscurePassword = !_obscurePassword);
                  },
                ),
              ),
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _register(),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Veuillez entrer un mot de passe';
                }
                if (value.length < 4) {
                  return 'Le mot de passe doit contenir au moins 4 caractères';
                }
                return null;
              },
            ).animate().fadeIn(delay: 500.ms),

            const SizedBox(height: 24),

            // Register button
            FilledButton(
              onPressed: _isLoading ? null : _register,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 56),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Créer mon compte'),
            ).animate().fadeIn(delay: 600.ms),

            const SizedBox(height: 16),

            // Switch to login
            TextButton(
              onPressed: () => _tabController.animateTo(0),
              child: const Text('Déjà un compte ? Se connecter'),
            ).animate().fadeIn(delay: 700.ms),
          ],
        ),
      ),
    );
  }
}

class _AuthHeader extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;

  const _AuthHeader({
    required this.emoji,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          emoji,
          style: const TextStyle(fontSize: 64),
        ).animate().scale(
          duration: 600.ms,
          curve: Curves.elasticOut,
        ),
        const SizedBox(height: 16),
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: AppTheme.subtitleColor(context),
          ),
        ),
      ],
    );
  }
}
