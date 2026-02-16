# Bible Game - Application Mobile Flutter

Application mobile du jeu Bible Game pour tester vos connaissances bibliques.

## 📱 Fonctionnalités

- **Authentification** : Inscription et connexion des joueurs
- **Rejoindre une session** : Entrez le code fourni par l'organisateur
- **Jeu interactif** : Devinez le livre, chapitre et verset d'un texte biblique
- **Timer** : Répondez avant la fin du temps imparti
- **Classement** : Global et par session
- **Profil** : Statistiques, niveau et trophées
- **Mode sombre** : Support du thème système

## 🚀 Installation

### Prérequis

- Flutter SDK >= 3.10.7
- Dart SDK >= 3.0.0
- Android Studio / Xcode (pour les émulateurs)

### Configuration

1. **Installer les dépendances**
```bash
cd mobile_app
flutter pub get
```

2. **Configurer l'URL de l'API**

Modifier `lib/config/app_config.dart` :
```dart
// Pour l'émulateur Android
static const String baseUrl = 'http://10.0.2.2:8069';

// Pour l'émulateur iOS
static const String baseUrl = 'http://localhost:8069';

// Pour un appareil physique (remplacer par l'IP du serveur)
static const String baseUrl = 'http://192.168.x.x:8069';
```

### Lancement

```bash
# Mode debug
flutter run

# Mode release
flutter run --release

# Build APK
flutter build apk --release

# Build iOS
flutter build ios --release
```

## 📁 Structure du projet

```
lib/
├── main.dart                 # Point d'entrée
├── config/
│   ├── app_config.dart       # Configuration API
│   └── theme.dart            # Thèmes clair/sombre
├── models/
│   ├── player.dart           # Modèle joueur
│   ├── game.dart             # Modèle session/question
│   └── bible.dart            # Modèle livres/trophées
├── providers/
│   └── game_provider.dart    # State management
├── services/
│   └── api_service.dart      # Client HTTP
├── screens/
│   ├── home_screen.dart      # Accueil
│   ├── login_screen.dart     # Connexion/Inscription
│   ├── join_game_screen.dart # Rejoindre session
│   ├── game_screen.dart      # Écran de jeu
│   ├── leaderboard_screen.dart # Classement
│   └── profile_screen.dart   # Profil joueur
└── widgets/
    └── book_selector.dart    # Sélecteur de livre
```

## 🎮 Comment jouer

1. **Créez un compte** ou connectez-vous
2. **Entrez le code** de session fourni par l'organisateur
3. **Lisez le verset** affiché à l'écran
4. **Sélectionnez le livre** de la Bible
5. **Entrez le chapitre** et le verset (optionnel)
6. **Soumettez** avant la fin du timer
7. **Gagnez des points** et montez dans le classement !

## 🏆 Système de points

- **Livre correct** : Points de base (selon difficulté)
- **Chapitre correct** : Bonus
- **Verset exact** : Bonus supplémentaire
- **Temps restant** : Bonus de rapidité

### Difficultés

| Difficulté | Points | Temps |
|------------|--------|-------|
| Facile | 10 | 60s |
| Moyen | 20 | 45s |
| Difficile | 30 | 30s |
| Expert | 50 | 20s |

## 🔧 API Backend

L'application communique avec l'API REST du module Odoo `bible_game`.

Endpoints principaux :
- `POST /api/v1/bible-game/auth/register` - Inscription
- `POST /api/v1/bible-game/auth/login` - Connexion
- `POST /api/v1/bible-game/sessions/join` - Rejoindre session
- `GET /api/v1/bible-game/questions/next` - Question suivante
- `POST /api/v1/bible-game/answers/submit` - Soumettre réponse
- `GET /api/v1/bible-game/leaderboard/global` - Classement

## 📦 Dépendances

- `provider` : State management
- `http` : Client HTTP
- `shared_preferences` : Stockage local
- `google_fonts` : Police Nunito
- `flutter_animate` : Animations
- `shimmer` : Effet de chargement
- `audioplayers` : Sons (à implémenter)

## 🎨 Design

- **Material 3** avec thème personnalisé
- **Couleurs principales** : Bleu (#1a237e), Or (#FFD700)
- **Police** : Nunito (Google Fonts)
- **Animations** : Transitions fluides avec flutter_animate

## 📱 Compatibilité

- Android 5.0+ (API 21+)
- iOS 12.0+

## 🐛 Dépannage

### Erreur de connexion API

1. Vérifiez que le serveur Odoo est lancé
2. Vérifiez l'URL dans `app_config.dart`
3. Pour l'émulateur Android, utilisez `10.0.2.2` (pas `localhost`)

### Build iOS

```bash
cd ios
pod install
cd ..
flutter build ios
```

## 📄 Licence

Ce projet fait partie du module bible_game pour Odoo 17.
