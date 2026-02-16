# -*- coding: utf-8 -*-
{
    'name': 'Jeu Biblique',
    'version': '17.0.1.0.0',
    'category': 'Website/Games',
    'summary': 'Jeu interactif de devinettes bibliques avec versets',
    'description': """
        Module de jeu biblique pour Odoo 17
        ====================================
        
        Fonctionnalités:
        - Affichage de versets bibliques à deviner
        - Mode solo et mode équipe (2 équipes)
        - Niveaux de difficulté (Livre, Chapitre, Verset)
        - Système de points et trophées (Bronze, Argent, Or)
        - Interface web publique pour les visiteurs
        - Interface OWL backend pour les utilisateurs connectés
        - Mode plein écran avec chronomètre
        - Contrôles de pause et sons
        - Import de la Bible Louis Segond depuis JSON
        
        Basé sur la Bible Louis Segond 1910
    """,
    'author': 'Augustin',
    'website': '',
    'license': 'LGPL-3',
    'depends': [
        'base',
        'web',
        'website',
        'mail',
        'web_responsive',
    ],
    'data': [
        # Security
        'security/security.xml',
        'security/ir.model.access.csv',
        
        # Data
        'data/bible_books_data.xml',
        'data/trophy_data.xml',
        'data/difficulty_data.xml',
        'data/default_teams_data.xml',
        
        # Wizards
        'wizards/import_bible_wizard_views.xml',
        
        # Views
        'views/bible_book_views.xml',
        'views/bible_verse_views.xml',
        'views/game_config_views.xml',
        'views/game_session_views.xml',
        'views/game_team_views.xml',
        'views/game_player_views.xml',
        'views/game_trophy_views.xml',
        'views/menu_views.xml',
        
        # Website Templates
        'views/website_templates.xml',
    ],
    'assets': {
        'web.assets_backend': [
            'bible_game/static/src/css/bible_game.css',
            'bible_game/static/src/js/bible_game_service.js',
            'bible_game/static/src/js/bible_game_backend.js',
            'bible_game/static/src/xml/bible_game_backend.xml',
        ],
        'web.assets_frontend': [
            'bible_game/static/src/css/bible_game_frontend.css',
            # JS chargé manuellement dans le template pour éviter les conflits de scope
        ],
    },
    'demo': [],
    'installable': True,
    'application': True,
    'auto_install': False,
    'images': ['static/description/icon.png'],
}
