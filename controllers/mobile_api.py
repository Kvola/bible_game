# -*- coding: utf-8 -*-
"""
API REST Mobile pour Bible Game
Module: bible_game
Version: 1.0.0

API REST pour l'application mobile Flutter du jeu biblique.

Endpoints Authentification:
- POST /api/v1/bible-game/auth/register    - Inscription joueur
- POST /api/v1/bible-game/auth/login       - Connexion joueur
- POST /api/v1/bible-game/auth/logout      - Déconnexion
- GET  /api/v1/bible-game/auth/me          - Profil joueur connecté

Endpoints Jeu:
- GET  /api/v1/bible-game/sessions                    - Liste sessions actives
- GET  /api/v1/bible-game/sessions/<code>             - Détails session par code
- POST /api/v1/bible-game/sessions/<code>/join        - Rejoindre session
- GET  /api/v1/bible-game/sessions/<code>/question    - Question actuelle
- POST /api/v1/bible-game/sessions/<code>/answer      - Soumettre réponse
- GET  /api/v1/bible-game/sessions/<code>/leaderboard - Classement session

Endpoints Données:
- GET  /api/v1/bible-game/books            - Liste livres bibliques
- GET  /api/v1/bible-game/difficulties     - Niveaux de difficulté
- GET  /api/v1/bible-game/teams            - Liste équipes
- POST /api/v1/bible-game/teams/<id>/join  - Rejoindre équipe
- POST /api/v1/bible-game/teams/leave      - Quitter équipe
- GET  /api/v1/bible-game/leaderboard      - Classement global
- GET  /api/v1/bible-game/trophies         - Liste trophées

Endpoint Santé:
- GET  /api/v1/bible-game/health           - Vérification santé API
"""

import logging
from datetime import datetime, timedelta

from odoo import http, _, fields
from odoo.http import request

from .api_utils import (
    API_VERSION,
    APIErrorCodes,
    InputValidator,
    api_response, api_error, api_validation_error,
    rate_limit,
    require_player_auth, optional_player_auth,
    api_exception_handler,
    get_json_body, get_client_ip, log_api_call,
    _generate_token, _hash_token,
    TOKEN_EXPIRY_HOURS,
)

_logger = logging.getLogger(__name__)

# Préfixe de l'API
API_PREFIX = '/api/v1/bible-game'


class BibleGameMobileAPIController(http.Controller):
    """Contrôleur API REST pour l'application mobile Flutter"""

    # ==================== SANTÉ ====================

    @http.route(f'{API_PREFIX}/health', type='http', auth='none', methods=['GET'], csrf=False, cors='*')
    @api_exception_handler
    def health_check(self, **kwargs):
        """Vérification de santé de l'API"""
        try:
            # Vérifier la connexion DB
            request.env.cr.execute("SELECT 1")
            db_status = 'ok'
        except:
            db_status = 'error'
        
        # Stats
        player_count = request.env['bible.game.player'].sudo().search_count([])
        active_sessions = request.env['bible.game.session'].sudo().search_count([
            ('state', 'in', ['ready', 'running'])
        ])
        
        return api_response({
            'status': 'healthy' if db_status == 'ok' else 'degraded',
            'api_version': API_VERSION,
            'database': db_status,
            'stats': {
                'total_players': player_count,
                'active_sessions': active_sessions,
            }
        })

    # ==================== AUTHENTIFICATION ====================

    @http.route(f'{API_PREFIX}/auth/register', type='http', auth='none', methods=['POST'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=10, window_seconds=60)
    def register_player(self, **kwargs):
        """
        Inscription d'un nouveau joueur
        
        Body JSON:
        {
            "name": "Nom du joueur",
            "email": "email@exemple.com" (optionnel),
            "device_id": "identifiant_appareil" (optionnel)
        }
        """
        log_api_call('auth/register')
        
        data = get_json_body()
        
        # Validation du nom
        name = data.get('name', '').strip()
        valid, result = InputValidator.validate_player_name(name)
        if not valid:
            return api_validation_error('name', result)
        name = result
        
        # Validation de l'email (optionnel)
        email = InputValidator.sanitize_string(data.get('email', ''), 150)
        if email and not InputValidator.validate_email(email):
            return api_error(APIErrorCodes.VALIDATION_INVALID_EMAIL)
        
        device_id = InputValidator.sanitize_string(data.get('device_id', ''), 100)
        
        Player = request.env['bible.game.player'].sudo()
        PlayerToken = request.env['bible.game.player.token'].sudo()
        
        # Vérifier si le joueur existe déjà
        existing = Player.search([('name', '=ilike', name)], limit=1)
        if existing:
            # Joueur existant - créer un nouveau token
            player = existing
            message = "Bon retour parmi nous !"
        else:
            # Créer le nouveau joueur
            vals = {'name': name}
            if email:
                vals['email'] = email
            
            player = Player.with_context(
                mail_create_nosubscribe=True,
                mail_create_nolog=True,
                tracking_disable=True,
            ).create(vals)
            message = "Bienvenue dans Bible Game !"
        
        # Générer le token
        token = _generate_token()
        token_hash = _hash_token(token)
        expires_at = datetime.now() + timedelta(hours=TOKEN_EXPIRY_HOURS)
        
        # Révoquer les anciens tokens du même appareil
        if device_id:
            PlayerToken.search([
                ('player_id', '=', player.id),
                ('device_id', '=', device_id)
            ]).write({'is_active': False})
        
        # Créer le token
        PlayerToken.create({
            'player_id': player.id,
            'token_hash': token_hash,
            'device_id': device_id,
            'expires_at': expires_at,
            'ip_address': get_client_ip(),
        })
        
        _logger.info(f"Joueur enregistré/connecté: {player.name} (ID: {player.id})")
        
        return api_response({
            'token': token,
            'expires_at': expires_at.isoformat() + 'Z',
            'player': self._format_player(player, include_stats=True),
        }, message=message)

    @http.route(f'{API_PREFIX}/auth/login', type='http', auth='none', methods=['POST'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=10, window_seconds=60)
    def login_player(self, **kwargs):
        """
        Connexion d'un joueur existant (même logique que register)
        
        Body JSON:
        {
            "name": "Nom du joueur",
            "device_id": "identifiant_appareil" (optionnel)
        }
        """
        # Utiliser la même logique que register
        return self.register_player(**kwargs)

    @http.route(f'{API_PREFIX}/auth/logout', type='http', auth='none', methods=['POST'], csrf=False, cors='*')
    @api_exception_handler
    @require_player_auth
    def logout_player(self, current_player=None, token_record=None, **kwargs):
        """Déconnexion - révoque le token actuel"""
        log_api_call('auth/logout', current_player.id)
        
        if token_record:
            token_record.write({'is_active': False})
        
        return api_response(message="Déconnexion réussie")

    @http.route(f'{API_PREFIX}/auth/me', type='http', auth='none', methods=['GET'], csrf=False, cors='*')
    @api_exception_handler
    @require_player_auth
    def get_current_player(self, current_player=None, **kwargs):
        """Obtenir le profil du joueur connecté"""
        log_api_call('auth/me', current_player.id)
        
        return api_response({
            'player': self._format_player(current_player, include_stats=True, include_trophies=True)
        })

    # ==================== SESSIONS ====================

    @http.route(f'{API_PREFIX}/sessions', type='http', auth='none', methods=['GET'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=30, window_seconds=60)
    @optional_player_auth
    def get_sessions(self, current_player=None, **kwargs):
        """Liste des sessions actives/disponibles"""
        log_api_call('sessions', current_player.id if current_player else None)
        
        Session = request.env['bible.game.session'].sudo()
        
        # Sessions prêtes ou en cours
        sessions = Session.search([
            ('state', 'in', ['ready', 'running'])
        ], order='create_date desc', limit=20)
        
        return api_response({
            'sessions': [self._format_session(s) for s in sessions]
        })

    @http.route(f'{API_PREFIX}/sessions/<string:code>', type='http', auth='none', methods=['GET'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=30, window_seconds=60)
    @optional_player_auth
    def get_session_by_code(self, code, current_player=None, **kwargs):
        """Obtenir les détails d'une session par son code"""
        log_api_call(f'sessions/{code}', current_player.id if current_player else None)
        
        code = code.strip().upper() if code else ''
        
        if not InputValidator.validate_session_code(code):
            return api_error(APIErrorCodes.VALIDATION_INVALID_CODE)
        
        Session = request.env['bible.game.session'].sudo()
        session = Session.search([('code', '=', code)], limit=1)
        
        if not session:
            return api_error(APIErrorCodes.SESSION_NOT_FOUND, http_status=404)
        
        return api_response({
            'session': self._format_session(session, include_details=True)
        })

    @http.route(f'{API_PREFIX}/sessions/create', type='http', auth='none', methods=['POST'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=5, window_seconds=60)
    @require_player_auth
    def create_session(self, current_player=None, **kwargs):
        """
        Créer une nouvelle session de jeu depuis l'application mobile
        
        Body JSON:
        {
            "name": "Ma partie",
            "game_mode": "solo" | "team",
            "difficulty_code": "easy" | "medium" | "hard",
            "question_count": 10,
            "team_ids": [1, 2, 3]  (optionnel, mode équipe uniquement)
        }
        """
        log_api_call('sessions/create', current_player.id)
        
        data = get_json_body()
        
        # Validation du nom
        name = InputValidator.sanitize_string(data.get('name', ''), 200)
        if not name:
            return api_validation_error('name', "Le nom de la session est requis")
        
        # Mode de jeu
        game_mode = data.get('game_mode', 'solo')
        if game_mode not in ('solo', 'team'):
            return api_validation_error('game_mode', "Mode de jeu invalide (solo ou team)")
        
        # Difficulté
        difficulty_code = data.get('difficulty_code', 'easy')
        Difficulty = request.env['bible.game.difficulty'].sudo()
        difficulty = Difficulty.search([('code', '=', difficulty_code), ('active', '=', True)], limit=1)
        if not difficulty:
            difficulty = Difficulty.search([('active', '=', True)], order='sequence', limit=1)
        
        # Nombre de questions
        question_count = data.get('question_count', 10)
        try:
            question_count = int(question_count)
            question_count = max(5, min(question_count, 50))
        except (ValueError, TypeError):
            question_count = 10
        
        # Créer la session
        Session = request.env['bible.game.session'].sudo()
        session_vals = {
            'name': name,
            'game_mode': game_mode,
            'difficulty_id': difficulty.id if difficulty else False,
            'question_count': question_count,
            'time_per_question': difficulty.time_per_question if difficulty else 30,
            'points_correct': difficulty.points_correct if difficulty else 10,
            'points_partial': difficulty.points_partial if difficulty else 3,
            'player_ids': [(4, current_player.id)],
        }
        
        session = Session.with_context(
            mail_create_nosubscribe=True,
            mail_create_nolog=True,
            tracking_disable=True,
        ).create(session_vals)
        
        # Mode équipe : créer les associations d'équipes
        team_ids = data.get('team_ids', [])
        if game_mode == 'team' and team_ids:
            SessionTeam = request.env['bible.game.session.team'].sudo()
            Team = request.env['bible.game.team'].sudo()
            for team_id in team_ids:
                try:
                    team_id = int(team_id)
                    team = Team.browse(team_id)
                    if team.exists():
                        SessionTeam.create({
                            'session_id': session.id,
                            'team_id': team_id,
                        })
                except (ValueError, TypeError):
                    continue
        
        # Préparer la session (générer les questions)
        try:
            session.action_prepare()
        except Exception as e:
            _logger.warning(f"Préparation auto échouée: {e}")
            # La session reste en draft, l'admin pourra la préparer
        
        _logger.info(f"Session créée par {current_player.name}: {session.name} (code: {session.code})")
        
        return api_response({
            'session': self._format_session(session, include_details=True)
        }, message=f"Session créée ! Code: {session.code}")

    @http.route(f'{API_PREFIX}/sessions/<string:code>/join', type='http', auth='none', methods=['POST'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=10, window_seconds=60)
    @require_player_auth
    def join_session(self, code, current_player=None, **kwargs):
        """
        Rejoindre une session
        
        Body JSON (mode équipe uniquement):
        {
            "team_id": 123
        }
        """
        log_api_call(f'sessions/{code}/join', current_player.id)
        
        code = code.strip().upper() if code else ''
        
        if not InputValidator.validate_session_code(code):
            return api_error(APIErrorCodes.VALIDATION_INVALID_CODE)
        
        data = get_json_body()
        
        Session = request.env['bible.game.session'].sudo()
        session = Session.search([('code', '=', code)], limit=1)
        
        if not session:
            return api_error(APIErrorCodes.SESSION_NOT_FOUND, http_status=404)
        
        if session.state not in ('draft', 'ready', 'running'):
            return api_error(APIErrorCodes.SESSION_CLOSED)
        
        # Mode solo
        if session.game_mode == 'solo':
            if current_player.id not in session.player_ids.ids:
                session.write({'player_ids': [(4, current_player.id)]})
        
        # Mode équipe
        else:
            team_id = data.get('team_id')
            if not team_id:
                return api_error(APIErrorCodes.TEAM_REQUIRED)
            
            try:
                team_id = int(team_id)
            except (ValueError, TypeError):
                return api_validation_error('team_id', "ID d'équipe invalide")
            
            SessionTeam = request.env['bible.game.session.team'].sudo()
            session_team = SessionTeam.browse(team_id)
            
            if not session_team.exists() or session_team.session_id.id != session.id:
                return api_error(APIErrorCodes.TEAM_NOT_FOUND, http_status=404)
            
            if current_player.id not in session_team.player_ids.ids:
                session_team.write({'player_ids': [(4, current_player.id)]})
        
        _logger.info(f"Joueur {current_player.name} a rejoint la session {code}")
        
        return api_response({
            'session': self._format_session(session, include_details=True)
        }, message="Vous avez rejoint la session !")

    @http.route(f'{API_PREFIX}/sessions/<string:code>/question', type='http', auth='none', methods=['GET'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=60, window_seconds=60)
    @optional_player_auth
    def get_current_question(self, code, current_player=None, **kwargs):
        """Obtenir la question actuelle de la session"""
        log_api_call(f'sessions/{code}/question', current_player.id if current_player else None)
        
        code = code.strip().upper() if code else ''
        
        if not InputValidator.validate_session_code(code):
            return api_error(APIErrorCodes.VALIDATION_INVALID_CODE)
        
        Session = request.env['bible.game.session'].sudo()
        session = Session.search([('code', '=', code)], limit=1)
        
        if not session:
            return api_error(APIErrorCodes.SESSION_NOT_FOUND, http_status=404)
        
        if session.state != 'running':
            return api_error(APIErrorCodes.SESSION_NOT_RUNNING)
        
        # Obtenir la question actuelle
        current_index = session.current_question_index
        questions = session.question_ids.sorted(key=lambda q: q.sequence)
        
        if current_index >= len(questions):
            return api_response({
                'finished': True,
                'leaderboard': session.get_leaderboard()
            })
        
        question = questions[current_index]
        
        # Vérifier si le joueur a déjà répondu
        already_answered = False
        if current_player:
            Answer = request.env['bible.game.answer'].sudo()
            existing = Answer.search([
                ('question_id', '=', question.id),
                ('player_id', '=', current_player.id)
            ], limit=1)
            already_answered = bool(existing)
        
        return api_response({
            'finished': False,
            'question': self._format_question(question),
            'question_number': current_index + 1,
            'total_questions': len(questions),
            'already_answered': already_answered,
        })

    @http.route(f'{API_PREFIX}/sessions/<string:code>/answer', type='http', auth='none', methods=['POST'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=30, window_seconds=60)
    @require_player_auth
    def submit_answer(self, code, current_player=None, **kwargs):
        """
        Soumettre une réponse
        
        Body JSON:
        {
            "question_id": 123,
            "answer": {
                "book_id": 1,
                "chapter": 3,
                "verse": 16
            },
            "response_time": 12.5
        }
        """
        log_api_call(f'sessions/{code}/answer', current_player.id)
        
        code = code.strip().upper() if code else ''
        
        if not InputValidator.validate_session_code(code):
            return api_error(APIErrorCodes.VALIDATION_INVALID_CODE)
        
        data = get_json_body()
        
        Session = request.env['bible.game.session'].sudo()
        session = Session.search([('code', '=', code)], limit=1)
        
        if not session:
            return api_error(APIErrorCodes.SESSION_NOT_FOUND, http_status=404)
        
        if session.state != 'running':
            return api_error(APIErrorCodes.SESSION_NOT_RUNNING)
        
        # Valider les données
        question_id = data.get('question_id')
        if not question_id:
            return api_validation_error('question_id', "ID de question requis")
        
        answer_data = data.get('answer', {})
        response_time = data.get('response_time', 0)
        
        try:
            response_time = float(response_time)
            if response_time < 0:
                response_time = 0
            elif response_time > 3600:
                response_time = 3600
        except (ValueError, TypeError):
            response_time = 0
        
        # Vérifier la question
        Question = request.env['bible.game.question'].sudo()
        question = Question.browse(int(question_id))
        
        if not question.exists() or question.session_id.id != session.id:
            return api_error(APIErrorCodes.QUESTION_NOT_FOUND, http_status=404)
        
        # Vérifier si déjà répondu
        Answer = request.env['bible.game.answer'].sudo()
        existing = Answer.search([
            ('question_id', '=', question.id),
            ('player_id', '=', current_player.id)
        ], limit=1)
        
        if existing:
            return api_error(APIErrorCodes.QUESTION_ALREADY_ANSWERED)
        
        # Soumettre la réponse
        team_id = None
        if session.game_mode == 'team':
            # Trouver l'équipe du joueur dans cette session
            for st in session.session_team_ids:
                if current_player.id in st.player_ids.ids:
                    team_id = st.id
                    break
        
        result = question.check_answer(current_player.id, answer_data, team_id)
        
        # Gérer le cas d'erreur (joueur a déjà répondu)
        if result.get('error'):
            return api_error(APIErrorCodes.QUESTION_ALREADY_ANSWERED)
        
        # Mettre à jour le temps de réponse
        answer = Answer.search([
            ('question_id', '=', question.id),
            ('player_id', '=', current_player.id)
        ], limit=1, order='create_date desc')
        
        if answer:
            answer.write({'response_time': response_time})
        
        # Préparer les données d'équipe si en mode équipe
        team_data = None
        if session.game_mode == 'team' and team_id:
            SessionTeam = request.env['bible.game.session.team'].sudo()
            st = SessionTeam.browse(team_id)
            if st.exists():
                team_data = {
                    'team_id': st.id,
                    'team_name': st.team_id.name if st.team_id else '',
                    'team_score': st.score,
                    'team_color': st.team_id.color if st.team_id and hasattr(st.team_id, 'color') else '#3498db',
                }
        
        # Construire les scores de toutes les équipes pour le temps réel
        all_teams_scores = None
        if session.game_mode == 'team':
            all_teams_scores = [{
                'id': st.id,
                'name': st.team_id.name if st.team_id else f'Équipe',
                'score': st.score,
                'color': st.team_id.color if st.team_id and hasattr(st.team_id, 'color') else '#3498db',
            } for st in session.session_team_ids.sorted('score', reverse=True)]
        
        return api_response({
            'correct': result.get('is_correct', False),
            'partial': result.get('is_partial', False),
            'points_earned': result.get('points_earned', 0),
            'book_correct': answer.book_id.id == question.correct_book_id.id if answer and answer.book_id else False,
            'chapter_correct': answer.chapter == question.correct_chapter if answer else False,
            'verse_correct': answer.verse == question.correct_verse if answer else False,
            'correct_answer': result.get('correct_answer', {}),
            'player_stats': {
                'total_points': current_player.total_points,
                'current_streak': current_player.current_streak,
            },
            'team': team_data,
            'all_teams': all_teams_scores,
        })

    @http.route(f'{API_PREFIX}/sessions/<string:code>/leaderboard', type='http', auth='none', methods=['GET'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=30, window_seconds=60)
    def get_session_leaderboard(self, code, **kwargs):
        """Classement de la session"""
        log_api_call(f'sessions/{code}/leaderboard')
        
        code = code.strip().upper() if code else ''
        
        if not InputValidator.validate_session_code(code):
            return api_error(APIErrorCodes.VALIDATION_INVALID_CODE)
        
        Session = request.env['bible.game.session'].sudo()
        session = Session.search([('code', '=', code)], limit=1)
        
        if not session:
            return api_error(APIErrorCodes.SESSION_NOT_FOUND, http_status=404)
        
        return api_response({
            'leaderboard': session.get_leaderboard(),
            'session_state': session.state,
            'game_mode': session.game_mode,
        })

    # ==================== DONNÉES ====================

    @http.route(f'{API_PREFIX}/books', type='http', auth='none', methods=['GET'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=30, window_seconds=60)
    def get_books(self, **kwargs):
        """Liste des livres bibliques"""
        log_api_call('books')
        
        Book = request.env['bible.book'].sudo()
        books = Book.search([('active', '=', True)], order='sequence')
        
        return api_response({
            'books': [{
                'id': b.id,
                'name': b.name,
                'testament': b.testament,
                'testament_label': 'Ancien Testament' if b.testament == 'old' else 'Nouveau Testament',
                'sequence': b.sequence,
                'chapter_count': b.chapter_count,
                'verse_count': b.verse_count,
            } for b in books]
        })

    @http.route(f'{API_PREFIX}/difficulties', type='http', auth='none', methods=['GET'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=30, window_seconds=60)
    def get_difficulties(self, **kwargs):
        """Niveaux de difficulté"""
        log_api_call('difficulties')
        
        Difficulty = request.env['bible.game.difficulty'].sudo()
        difficulties = Difficulty.search([('active', '=', True)], order='sequence')
        
        return api_response({
            'difficulties': [{
                'id': d.id,
                'name': d.name,
                'code': d.code,
                'description': d.description or '',
                'time_per_question': d.time_per_question,
                'points_correct': d.points_correct,
                'points_partial': d.points_partial,
                'points_multiplier': d.points_multiplier,
            } for d in difficulties]
        })

    @http.route(f'{API_PREFIX}/teams', type='http', auth='none', methods=['GET'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=30, window_seconds=60)
    def get_teams(self, **kwargs):
        """Liste des équipes"""
        log_api_call('teams')
        
        Team = request.env['bible.game.team'].sudo()
        teams = Team.search([('active', '=', True)], order='total_points desc', limit=50)
        
        return api_response({
            'teams': [{
                'id': t.id,
                'name': t.name,
                'color': t.color,
                'icon': t.icon or '',
                'motto': t.motto or '',
                'description': t.description or '',
                'is_default': t.is_default,
                'player_count': t.player_count,
                'max_members': t.max_members,
                'is_full': t.is_full,
                'total_points': t.total_points,
                'total_games': t.total_games,
                'win_rate': round(t.win_rate, 1),
            } for t in teams]
        })

    @http.route(f'{API_PREFIX}/teams/<int:team_id>/join', type='http', auth='none', methods=['POST'], csrf=False, cors='*')
    @api_exception_handler
    @require_player_auth
    @rate_limit(max_requests=10, window_seconds=60)
    def join_team(self, team_id, current_player=None, **kwargs):
        """
        Rejoindre une équipe
        
        Le joueur quitte automatiquement son ancienne équipe s'il en avait une.
        """
        log_api_call(f'teams/{team_id}/join', current_player.id)
        
        Team = request.env['bible.game.team'].sudo()
        team = Team.browse(team_id)
        
        if not team.exists() or not team.active:
            return api_error(APIErrorCodes.NOT_FOUND, details="Équipe non trouvée", http_status=404)
        
        if current_player.team_id.id == team.id:
            return api_response({
                'player': self._format_player(current_player, include_stats=True),
            }, message="Vous êtes déjà membre de cette équipe.")
        
        if team.is_full:
            return api_error(
                APIErrorCodes.VALIDATION_INVALID_VALUE,
                details=f"Cette équipe est complète ({team.player_count}/{team.max_members} membres).",
                http_status=422
            )
        
        old_team_name = current_player.team_id.name if current_player.team_id else None
        team.action_join_team(current_player)
        
        message = f"Vous avez rejoint l'équipe {team.name} !"
        if old_team_name:
            message = f"Vous avez quitté {old_team_name} et rejoint {team.name} !"
        
        _logger.info(f"Joueur {current_player.name} a rejoint l'équipe {team.name}")
        
        return api_response({
            'player': self._format_player(current_player, include_stats=True),
        }, message=message)

    @http.route(f'{API_PREFIX}/teams/leave', type='http', auth='none', methods=['POST'], csrf=False, cors='*')
    @api_exception_handler
    @require_player_auth
    @rate_limit(max_requests=10, window_seconds=60)
    def leave_team(self, current_player=None, **kwargs):
        """Quitter son équipe actuelle"""
        log_api_call('teams/leave', current_player.id)
        
        if not current_player.team_id:
            return api_error(
                APIErrorCodes.VALIDATION_INVALID_VALUE,
                details="Vous n'appartenez à aucune équipe.",
                http_status=422
            )
        
        team_name = current_player.team_id.name
        current_player.team_id.action_leave_team(current_player)
        
        _logger.info(f"Joueur {current_player.name} a quitté l'équipe {team_name}")
        
        return api_response({
            'player': self._format_player(current_player, include_stats=True),
        }, message=f"Vous avez quitté l'équipe {team_name}.")

    @http.route(f'{API_PREFIX}/leaderboard', type='http', auth='none', methods=['GET'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=30, window_seconds=60)
    def get_global_leaderboard(self, **kwargs):
        """Classement global des joueurs"""
        log_api_call('leaderboard')
        
        limit = min(int(kwargs.get('limit', 50)), 100)
        
        Player = request.env['bible.game.player'].sudo()
        players = Player.search(
            [('total_points', '>', 0)],
            order='total_points desc',
            limit=limit
        )
        
        return api_response({
            'players': [{
                'rank': idx + 1,
                'id': p.id,
                'name': p.name,
                'level': p.level,
                'player_rank': p.rank,
                'total_points': p.total_points,
                'accuracy_rate': round(p.accuracy_rate, 1),
                'trophy_count': p.trophy_count,
                'best_streak': p.best_streak,
            } for idx, p in enumerate(players)]
        })

    @http.route(f'{API_PREFIX}/trophies', type='http', auth='none', methods=['GET'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=30, window_seconds=60)
    def get_trophies(self, **kwargs):
        """Liste des trophées disponibles"""
        log_api_call('trophies')
        
        Trophy = request.env['bible.game.trophy'].sudo()
        trophies = Trophy.search([('active', '=', True)], order='min_points')
        
        return api_response({
            'trophies': [{
                'id': t.id,
                'name': t.name,
                'code': t.code,
                'description': t.description or '',
                'min_points': t.min_points,
                'icon': t.icon,
                'color': t.color,
            } for t in trophies]
        })

    # ==================== MODE HORS LIGNE ====================

    @http.route(f'{API_PREFIX}/offline/questions', type='http', auth='none', methods=['GET'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=10, window_seconds=60)
    @require_player_auth
    def get_offline_questions(self, current_player=None, **kwargs):
        """
        Télécharger des questions pour le mode hors ligne
        
        Query params:
        - count: Nombre de questions (défaut: 50, max: 200)
        - difficulty: Code difficulté (optionnel)
        """
        log_api_call('offline/questions', current_player.id)
        
        # Paramètres
        try:
            count = min(int(kwargs.get('count', 50)), 200)
        except (ValueError, TypeError):
            count = 50
        
        difficulty_code = kwargs.get('difficulty')
        
        Verse = request.env['bible.verse'].sudo()
        Book = request.env['bible.book'].sudo()
        Difficulty = request.env['bible.game.difficulty'].sudo()
        
        # Déterminer la difficulté
        difficulty = None
        if difficulty_code:
            difficulty = Difficulty.search([('code', '=', difficulty_code), ('active', '=', True)], limit=1)
        if not difficulty:
            difficulty = Difficulty.search([('active', '=', True)], order='sequence', limit=1)
        
        # Sélectionner des versets aléatoires
        # Utiliser une requête SQL pour la performance
        request.env.cr.execute("""
            SELECT id FROM bible_verse 
            WHERE active = True 
            ORDER BY RANDOM() 
            LIMIT %s
        """, (count,))
        verse_ids = [r[0] for r in request.env.cr.fetchall()]
        
        verses = Verse.browse(verse_ids)
        
        # Formater les questions
        questions = []
        for idx, verse in enumerate(verses, 1):
            questions.append({
                'id': f'offline_{current_player.id}_{verse.id}_{idx}',
                'verse_text': verse.text or verse.reference,
                'book_id': verse.book_id.id,
                'book_name': verse.book_id.name,
                'chapter': verse.chapter,
                'verse_number': verse.verse,
                'difficulty': difficulty.code if difficulty else 'easy',
                'difficulty_name': difficulty.name if difficulty else 'Facile',
                'points_correct': difficulty.points_correct if difficulty else 10,
                'points_partial': difficulty.points_partial if difficulty else 3,
                'time_limit': difficulty.time_per_question if difficulty else 30,
            })
        
        # Récupérer tous les livres pour la sélection
        books = Book.search([('active', '=', True)], order='sequence')
        
        return api_response({
            'questions': questions,
            'books': [{
                'id': b.id,
                'name': b.name,
                'testament': b.testament,
                'chapter_count': b.chapter_count,
            } for b in books],
            'difficulty': {
                'code': difficulty.code if difficulty else 'easy',
                'name': difficulty.name if difficulty else 'Facile',
                'points_correct': difficulty.points_correct if difficulty else 10,
                'points_partial': difficulty.points_partial if difficulty else 3,
                'time_limit': difficulty.time_per_question if difficulty else 30,
            } if difficulty else None,
            'downloaded_at': fields.Datetime.now().isoformat() + 'Z',
        })

    @http.route(f'{API_PREFIX}/offline/sync-score', type='http', auth='none', methods=['POST'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=30, window_seconds=60)
    @require_player_auth
    def sync_offline_score(self, current_player=None, **kwargs):
        """
        Synchroniser un score hors ligne
        
        Body JSON:
        {
            "offline_id": "offline_123_456_1",
            "points": 10,
            "is_correct": true,
            "is_partial": false,
            "book_id": 1,
            "chapter": 3,
            "verse_number": 16,
            "answered_book_id": 1,
            "answered_chapter": 3,
            "answered_verse": 16,
            "response_time": 12.5,
            "played_at": "2024-01-15T10:30:00Z"
        }
        """
        log_api_call('offline/sync-score', current_player.id)
        
        data = get_json_body()
        
        # Valider les données
        offline_id = data.get('offline_id')
        if not offline_id:
            return api_validation_error('offline_id', "ID hors ligne requis")
        
        points = data.get('points', 0)
        is_correct = data.get('is_correct', False)
        is_partial = data.get('is_partial', False)
        response_time = data.get('response_time', 0)
        book_id = data.get('book_id')
        chapter = data.get('chapter', 0)
        verse = data.get('verse', 0)
        
        try:
            points = int(points)
            response_time = float(response_time)
        except (ValueError, TypeError):
            points = 0
            response_time = 0
        
        # Vérifier si déjà synchronisé
        Answer = request.env['bible.game.answer'].sudo()
        existing = Answer.search([
            ('player_id', '=', current_player.id),
            ('offline_id', '=', str(offline_id)),
        ], limit=1)
        
        if existing:
            return api_response({
                'synced': True,
                'offline_id': offline_id,
                'points_added': 0,
                'already_synced': True,
            }, message="Ce score a déjà été synchronisé.")
        
        # Créer un enregistrement de réponse (sans question_id pour les réponses hors ligne)
        answer = Answer.create({
            'player_id': current_player.id,
            'book_id': book_id if book_id else False,
            'chapter': int(chapter) if chapter else 0,
            'verse': int(verse) if verse else 0,
            'is_correct': is_correct,
            'is_partial': is_partial,
            'points_earned': points,
            'response_time': response_time,
            'is_offline': True,
            'offline_id': str(offline_id),
            'offline_difficulty': data.get('difficulty', 'easy'),
        })
        
        # Mettre à jour la série du joueur
        current_player.update_streak(is_correct)
        
        _logger.info(f"Score hors ligne synchronisé pour {current_player.name}: {points} pts (correct={is_correct})")
        
        return api_response({
            'synced': True,
            'offline_id': offline_id,
            'points_added': points,
            'player_stats': {
                'total_points': current_player.total_points,
                'total_answered': current_player.total_answered,
                'total_correct': current_player.total_correct,
                'current_streak': current_player.current_streak,
                'best_streak': current_player.best_streak,
                'accuracy_rate': round(current_player.accuracy_rate, 1),
            }
        }, message="Score synchronisé !")

    @http.route(f'{API_PREFIX}/offline/sync-scores', type='http', auth='none', methods=['POST'], csrf=False, cors='*')
    @api_exception_handler
    @rate_limit(max_requests=10, window_seconds=60)
    @require_player_auth
    def sync_offline_scores(self, current_player=None, **kwargs):
        """
        Synchroniser plusieurs scores hors ligne en une fois
        
        Body JSON:
        {
            "scores": [
                {
                    "offline_id": "offline_123_456_1",
                    "points": 10,
                    "is_correct": true,
                    "is_partial": false,
                    "response_time": 12.5,
                    "played_at": "2024-01-15T10:30:00Z"
                },
                ...
            ]
        }
        """
        log_api_call('offline/sync-scores', current_player.id)
        
        data = get_json_body()
        scores = data.get('scores', [])
        
        if not scores:
            return api_validation_error('scores', "Liste de scores vide")
        
        if len(scores) > 100:
            return api_validation_error('scores', "Maximum 100 scores par synchronisation")
        
        Answer = request.env['bible.game.answer'].sudo()
        synced_ids = []
        total_points = 0
        skipped = 0
        
        for score in scores:
            offline_id = score.get('offline_id')
            if not offline_id:
                continue
            
            # Vérifier si déjà synchronisé
            existing = Answer.search([
                ('player_id', '=', current_player.id),
                ('offline_id', '=', str(offline_id)),
            ], limit=1)
            
            if existing:
                skipped += 1
                continue
            
            points = int(score.get('points', 0))
            is_correct = score.get('is_correct', False)
            is_partial = score.get('is_partial', False)
            response_time = float(score.get('response_time', 0))
            
            Answer.create({
                'player_id': current_player.id,
                'book_id': score.get('book_id') or False,
                'chapter': int(score.get('chapter', 0)) if score.get('chapter') else 0,
                'verse': int(score.get('verse', 0)) if score.get('verse') else 0,
                'is_correct': is_correct,
                'is_partial': is_partial,
                'points_earned': points,
                'response_time': response_time,
                'is_offline': True,
                'offline_id': str(offline_id),
                'offline_difficulty': score.get('difficulty', 'easy'),
            })
            
            total_points += points
            synced_ids.append(offline_id)
            
            # Mettre à jour la série
            current_player.update_streak(is_correct)
        
        _logger.info(f"Scores hors ligne synchronisés pour {current_player.name}: {len(synced_ids)} scores, {total_points} pts")
        
        return api_response({
            'synced_count': len(synced_ids),
            'synced_ids': synced_ids,
            'total_points_added': total_points,
            'skipped': skipped,
            'player_stats': {
                'total_points': current_player.total_points,
                'total_answered': current_player.total_answered,
                'total_correct': current_player.total_correct,
                'current_streak': current_player.current_streak,
                'best_streak': current_player.best_streak,
                'accuracy_rate': round(current_player.accuracy_rate, 1),
            }
        }, message=f"{len(synced_ids)} scores synchronisés !")

    # ==================== HELPERS ====================

    def _format_player(self, player, include_stats=False, include_trophies=False):
        """Formater un joueur pour l'API"""
        data = {
            'id': player.id,
            'name': player.name,
            'email': player.email or '',
            'level': player.level,
            'rank': player.rank,
            'team': {
                'id': player.team_id.id,
                'name': player.team_id.name,
                'color': player.team_id.color,
                'icon': player.team_id.icon or '',
            } if player.team_id else None,
        }
        
        if include_stats:
            data['stats'] = {
                'total_points': player.total_points,
                'total_games': player.total_games,
                'total_answered': player.total_answered,
                'total_correct': player.total_correct,
                'total_wrong': player.total_wrong,
                'accuracy_rate': round(player.accuracy_rate, 1),
                'current_streak': player.current_streak,
                'best_streak': player.best_streak,
                'avg_response_time': round(player.avg_response_time, 2),
            }
        
        if include_trophies:
            data['trophies'] = [{
                'id': pt.trophy_id.id,
                'name': pt.trophy_id.name,
                'code': pt.trophy_id.code,
                'icon': pt.trophy_id.icon,
                'color': pt.trophy_id.color,
                'date_earned': pt.date_earned.isoformat() if pt.date_earned else None,
            } for pt in player.trophy_ids]
        
        return data

    def _format_session(self, session, include_details=False):
        """Formater une session pour l'API"""
        data = {
            'id': session.id,
            'name': session.name,
            'code': session.code,
            'state': session.state,
            'game_mode': session.game_mode,
            'difficulty': {
                'id': session.difficulty_id.id,
                'name': session.difficulty_id.name,
                'code': session.difficulty_id.code,
            } if session.difficulty_id else None,
            'question_count': session.question_count,
            'current_question': session.current_question_index + 1,
            'time_per_question': session.time_per_question,
            'player_count': len(session.player_ids) if session.game_mode == 'solo' else sum(
                len(st.player_ids) for st in session.session_team_ids
            ),
        }
        
        if include_details:
            data['progress_percent'] = round(session.progress_percent, 1) if hasattr(session, 'progress_percent') else 0
            data['questions_generated'] = session.questions_generated
            
            if session.game_mode == 'team':
                data['teams'] = [{
                    'id': st.id,
                    'team_id': st.team_id.id,
                    'name': st.team_id.name,
                    'color': st.team_id.color if hasattr(st.team_id, 'color') else '#3498db',
                    'score': st.score,
                    'is_winner': st.is_winner,
                    'player_count': len(st.player_ids),
                    'player_names': st.player_ids.mapped('name'),
                } for st in session.session_team_ids]
                # Also include all players from all teams
                data['players'] = []
                for st in session.session_team_ids:
                    for p in st.player_ids[:20]:
                        data['players'].append({
                            'id': p.id,
                            'name': p.name,
                        })
            else:
                data['players'] = [{
                    'id': p.id,
                    'name': p.name,
                } for p in session.player_ids[:20]]  # Limiter à 20
        
        return data

    def _format_question(self, question):
        """Formater une question pour l'API (sans révéler la réponse)"""
        return {
            'id': question.id,
            'sequence': question.sequence,
            'verse_text': question.verse_id.text if question.verse_id else '',
            'time_limit': question.session_id.time_per_question,
            'difficulty': question.session_id.difficulty_id.code if question.session_id.difficulty_id else 'easy',
            'points_possible': question.session_id.points_correct,
        }
