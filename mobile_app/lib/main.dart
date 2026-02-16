import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'config/theme.dart';
import 'providers/game_provider.dart';
import 'providers/offline_game_provider.dart';
import 'providers/theme_provider.dart';
import 'services/api_service.dart';
import 'services/offline_service.dart';
import 'services/connectivity_service.dart';
import 'services/sync_service.dart';
import 'screens/screens.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Orientation portrait uniquement
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(const BibleGameApp());
}

class BibleGameApp extends StatelessWidget {
  const BibleGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Services de base
    final apiService = ApiService();
    final offlineService = OfflineService();
    final connectivityService = ConnectivityService();
    
    return MultiProvider(
      providers: [
        // Theme Provider
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        
        // Connectivity Service
        ChangeNotifierProvider.value(value: connectivityService),
        
        // Game Provider (online)
        ChangeNotifierProvider(create: (_) => GameProvider()..init()),
        
        // Offline Game Provider
        ChangeNotifierProvider(
          create: (_) => OfflineGameProvider(offlineService: offlineService),
        ),
        
        // Sync Service
        ChangeNotifierProvider(
          create: (_) => SyncService(
            offlineService: offlineService,
            apiService: apiService,
            connectivityService: connectivityService,
          ),
        ),
      ],
      child: Consumer2<GameProvider, ThemeProvider>(
        builder: (context, gameProvider, themeProvider, _) {
          return MaterialApp(
            title: 'Jeu Biblique',
            debugShowCheckedModeBanner: false,
            
            // Thème clair
            theme: AppTheme.lightTheme.copyWith(
              textTheme: GoogleFonts.nunitoTextTheme(
                AppTheme.lightTheme.textTheme,
              ),
            ),
            
            // Thème sombre
            darkTheme: AppTheme.darkTheme.copyWith(
              textTheme: GoogleFonts.nunitoTextTheme(
                AppTheme.darkTheme.textTheme,
              ),
            ),
            
            // Mode thème contrôlé par le provider
            themeMode: themeProvider.themeMode,
            
            // Écran initial
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}

/// Écran de démarrage avec animation
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.6, curve: Curves.elasticOut),
      ),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.3, 0.6, curve: Curves.easeIn),
      ),
    );

    _controller.forward();

    // Navigation après l'initialisation
    _navigateAfterInit();
  }

  Future<void> _navigateAfterInit() async {
    // Attendre l'initialisation du provider
    await Future.delayed(const Duration(milliseconds: 2000));
    
    if (!mounted) return;

    // Naviguer vers l'écran principal
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) {
          return const HomeScreen();
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppTheme.primaryColor,
              AppTheme.primaryColor.withOpacity(0.8),
              AppTheme.accentColor,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo animé
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _scaleAnimation.value,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.asset(
                          'assets/images/logo.png',
                          width: 120,
                          height: 120,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
                
                // Titre animé
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: Column(
                    children: [
                      Text(
                        'Jeu Biblique',
                        style: GoogleFonts.nunito(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Testez vos connaissances bibliques',
                        style: GoogleFonts.nunito(
                          fontSize: 16,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 48),
                
                // Indicateur de chargement
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: const SizedBox(
                    width: 40,
                    height: 40,
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation(Colors.white),
                      strokeWidth: 3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
