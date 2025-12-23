# Jeu Biblique - Module Odoo 17

Module de jeu interactif de quiz biblique pour Odoo 17.

## Fonctionnalités

### 🎮 Modes de jeu
- **Mode Solo** : Jouez seul et battez vos records
- **Mode Équipe** : Deux équipes s'affrontent

### 📊 Niveaux de difficulté
- **Facile** : Devinez uniquement le livre biblique
- **Moyen** : Devinez le livre et le chapitre
- **Difficile** : Devinez le livre, le chapitre et le verset

### 🏆 Système de récompenses
- Trophées Bronze, Argent, Or et Platine
- Classement des joueurs et équipes
- Statistiques détaillées

### 🖥️ Interfaces
- **Backend Odoo** : Interface OWL pour les administrateurs
- **Frontend Web** : Page publique pour les visiteurs

### ⏱️ Fonctionnalités de jeu
- Chronomètre par question
- Mode plein écran
- Contrôles pause/reprise
- Effets sonores

## Installation

1. Copiez le dossier `bible_game` dans le répertoire `addons` de votre Odoo
2. Redémarrez le serveur Odoo
3. Activez le mode développeur
4. Mettez à jour la liste des applications
5. Installez le module "Jeu Biblique"

## Import de la Bible

1. Allez dans **Jeu Biblique > Bible > Importer la Bible**
2. Sélectionnez le fichier `bible_louis_segond.json` fourni
3. Cliquez sur "Importer"

Le fichier JSON contient la Bible Louis Segond 1910 complète avec 31 102 versets.

## Création d'une session de jeu

1. Allez dans **Jeu Biblique > Sessions > Sessions de jeu**
2. Créez une nouvelle session
3. Configurez :
   - Nom de la session
   - Difficulté
   - Mode de jeu (solo/équipe)
   - Nombre de questions
   - Filtres sur les livres/chapitres
4. Cliquez sur "Préparer" pour générer les questions
5. Cliquez sur "Démarrer" pour lancer la partie

## Accès web public

Les visiteurs peuvent accéder au jeu via :
- `/bible-game` : Page d'accueil
- `/bible-game/join` : Rejoindre avec un code
- `/bible-game/play/<CODE>` : Jouer à une session
- `/bible-game/leaderboard` : Classement

## Structure des données

### Livres bibliques
- 66 livres (39 AT + 27 NT)
- Numérotation standard

### Versets
- Référence complète (Livre Chapitre:Verset)
- Texte intégral Louis Segond 1910

## Configuration

Les paramètres peuvent être ajustés dans :
- **Configuration > Niveaux de difficulté** : Points et temps
- **Configuration > Trophées** : Seuils de points

## Sons

Remplacez les fichiers dans `static/src/sounds/` :
- `correct.mp3` : Bonne réponse
- `wrong.mp3` : Mauvaise réponse
- `end.mp3` : Fin de partie

## Licence

LGPL-3

## Auteur

Développé pour Odoo 17

---

*"Ta parole est une lampe à mes pieds, Et une lumière sur mon sentier."* - Psaume 119:105
