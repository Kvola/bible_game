# -*- coding: utf-8 -*-

from odoo import http, _
from odoo.http import request
from odoo.exceptions import ValidationError, AccessError
import json
import re
import logging
import time
from functools import wraps

_logger = logging.getLogger(__name__)

# ==================== Rate Limiting ====================

# Simple in-memory rate limiter (per-process)
_rate_limit_cache = {}
RATE_LIMIT_WINDOW = 60  # seconds
RATE_LIMIT_MAX_REQUESTS = 60  # requests per window


def rate_limit(func):
    """Décorateur de rate limiting basique"""
    @wraps(func)
    def wrapper(*args, **kwargs):
        try:
            ip = request.httprequest.remote_addr or 'unknown'
            key = f"{func.__name__}_{ip}"
            current_time = time.time()
            
            # Nettoyer les anciennes entrées
            if key in _rate_limit_cache:
                requests = [t for t in _rate_limit_cache[key] if current_time - t < RATE_LIMIT_WINDOW]
                _rate_limit_cache[key] = requests
            else:
                _rate_limit_cache[key] = []
            
            # Vérifier la limite
            if len(_rate_limit_cache[key]) >= RATE_LIMIT_MAX_REQUESTS:
                _logger.warning("Rate limit exceeded for %s from %s", func.__name__, ip)
                return {'error': _("Trop de requêtes. Veuillez patienter."), 'rate_limited': True}
            
            # Enregistrer la requête
            _rate_limit_cache[key].append(current_time)
        except Exception as e:
            _logger.error("Rate limiting error: %s", str(e))
        
        return func(*args, **kwargs)
    return wrapper


# ==================== Helpers ====================

def sanitize_string(value, max_length=100, allow_html=False):
    """Nettoyer et valider une chaîne"""
    if not value:
        return ''
    
    value = str(value).strip()
    
    # Supprimer les caractères de contrôle
    value = ''.join(c for c in value if c.isprintable() or c in '\n\t')
    
    # Supprimer les tags HTML si nécessaire
    if not allow_html:
        value = re.sub(r'<[^>]+>', '', value)
    
    # Tronquer
    return value[:max_length]


def validate_email(email):
    """Valider le format d'email"""
    if not email:
        return True
    pattern = r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$'
    return bool(re.match(pattern, email))


def validate_session_code(code):
    """Valider le format du code de session"""
    if not code:
        return False
    code = code.strip().upper()
    return bool(re.match(r'^[A-Z0-9]{6}$', code))


def error_response(message, code='error'):
    """Créer une réponse d'erreur standardisée"""
    return {
        'success': False,
        'error': message,
        'error_code': code
    }


def success_response(data=None, message=None):
    """Créer une réponse de succès standardisée"""
    response = {'success': True}
    if data:
        response.update(data)
    if message:
        response['message'] = message
    return response


class BibleGameController(http.Controller):
    
    # ==================== Pages Web ====================
    
    @http.route('/bible-game', type='http', auth='public', website=True, sitemap=True)
    def game_home(self, **kwargs):
        """Page d'accueil du jeu"""
        try:
            sessions = request.env['bible.game.session'].sudo().search([
                ('state', 'in', ['ready', 'running'])
            ], limit=10, order='create_date desc')
            
            # Stats globales pour la page d'accueil
            total_players = request.env['bible.game.player'].sudo().search_count([])
            total_games = request.env['bible.game.session'].sudo().search_count([('state', '=', 'finished')])
            
            return request.render('bible_game.game_home', {
                'sessions': sessions,
                'total_players': total_players,
                'total_games': total_games,
            })
        except Exception as e:
            _logger.error("Error in game_home: %s", str(e))
            return request.render('bible_game.error_page', {
                'error_message': _("Une erreur est survenue. Veuillez réessayer.")
            })

    @http.route('/bible-game/play/<string:code>', type='http', auth='public', website=True, sitemap=False)
    def game_play(self, code, **kwargs):
        """Page de jeu avec un code de session"""
        try:
            code = sanitize_string(code, max_length=10).upper()
            
            if not validate_session_code(code):
                return request.render('bible_game.game_not_found', {
                    'error_message': _("Code de session invalide")
                })
            
            session = request.env['bible.game.session'].sudo().search([
                ('code', '=', code)
            ], limit=1)
            
            if not session:
                return request.render('bible_game.game_not_found', {
                    'error_message': _("Session non trouvée")
                })
            
            if session.state == 'cancelled':
                return request.render('bible_game.game_not_found', {
                    'error_message': _("Cette session a été annulée")
                })
            
            if session.state == 'finished':
                return request.render('bible_game.game_finished', {
                    'session': session,
                    'leaderboard': session.get_leaderboard()
                })
            
            _logger.info("Rendering game_play for session %s (id=%s)", session.code, session.id)
            return request.render('bible_game.game_play', {
                'session': session,
            })
        except Exception as e:
            _logger.error("Error in game_play: %s", str(e))
            return request.render('bible_game.game_not_found', {
                'error_message': _("Une erreur est survenue")
            })

    @http.route('/bible-game/join', type='http', auth='public', website=True, sitemap=True, methods=['GET', 'POST'])
    def game_join(self, **kwargs):
        """Page pour rejoindre une partie avec un code"""
        _logger.info("game_join called with method: %s", request.httprequest.method)
        error = None
        try:
            if request.httprequest.method == 'POST':
                code = sanitize_string(kwargs.get('code', ''), max_length=10).upper()
                _logger.info("POST request with code: %s", code)
                
                if not code:
                    error = _("Veuillez entrer un code de session")
                elif not validate_session_code(code):
                    error = _("Format de code invalide. Le code doit contenir 6 caractères.")
                else:
                    session = request.env['bible.game.session'].sudo().search([
                        ('code', '=', code)
                    ], limit=1)
                    
                    if session:
                        if session.state in ('cancelled', 'finished'):
                            error = _("Cette session n'est plus disponible")
                        else:
                            return request.redirect(f'/bible-game/play/{code}')
                    else:
                        error = _("Code de session invalide")
            
            return request.render('bible_game.game_join', {
                'error': error,
            })
        except Exception as e:
            _logger.error("Error in game_join: %s", str(e))
            return request.render('bible_game.error_page', {
                'error_message': _("Une erreur est survenue. Veuillez réessayer.")
            })

    @http.route('/bible-game/leaderboard', type='http', auth='public', website=True, sitemap=True)
    def leaderboard(self, **kwargs):
        """Page du classement général"""
        try:
            players = request.env['bible.game.player'].sudo().search(
                [('total_correct', '>', 0)],
                order='total_points desc',
                limit=50
            )
            teams = request.env['bible.game.team'].sudo().search(
                [('total_points', '>', 0)],
                order='total_points desc',
                limit=20
            )
            
            return request.render('bible_game.leaderboard', {
                'players': players,
                'teams': teams,
            })
        except Exception as e:
            _logger.error("Error in leaderboard: %s", str(e))
            return request.render('bible_game.leaderboard', {
                'players': [],
                'teams': [],
                'error': _("Impossible de charger le classement")
            })

    # ==================== API JSON ====================

    @http.route('/bible-game/api/session/<int:session_id>', type='json', auth='public')
    @rate_limit
    def api_get_session(self, session_id, **kwargs):
        """Obtenir les données d'une session"""
        try:
            if not session_id or session_id <= 0:
                return error_response(_("ID de session invalide"), 'invalid_id')
            
            session = request.env['bible.game.session'].sudo().browse(session_id)
            if not session.exists():
                return error_response(_("Session non trouvée"), 'not_found')
            
            # Retourner directement les données avec le wrapper success
            data = session.get_session_data()
            data['success'] = True
            return data
        except Exception as e:
            _logger.error("Error in api_get_session: %s", str(e))
            return error_response(_("Erreur lors de la récupération de la session"))

    @http.route('/bible-game/api/session/by-code/<string:code>', type='json', auth='public')
    @rate_limit
    def api_get_session_by_code(self, code, **kwargs):
        """Obtenir une session par son code"""
        try:
            code = sanitize_string(code, max_length=10).upper()
            
            if not validate_session_code(code):
                return error_response(_("Format de code invalide"), 'invalid_code')
            
            session = request.env['bible.game.session'].sudo().search([
                ('code', '=', code)
            ], limit=1)
            
            if not session:
                return error_response(_("Session non trouvée"), 'not_found')
            
            return success_response(session.get_session_data())
        except Exception as e:
            _logger.error("Error in api_get_session_by_code: %s", str(e))
            return error_response(_("Erreur lors de la récupération de la session"))

    @http.route('/bible-game/api/question/<int:question_id>', type='json', auth='public')
    @rate_limit
    def api_get_question(self, question_id, **kwargs):
        """Obtenir les données d'une question"""
        try:
            if not question_id or question_id <= 0:
                return error_response(_("ID de question invalide"), 'invalid_id')
            
            question = request.env['bible.game.question'].sudo().browse(question_id)
            if not question.exists():
                return error_response(_("Question non trouvée"), 'not_found')
            
            return success_response(question.get_question_data())
        except Exception as e:
            _logger.error("Error in api_get_question: %s", str(e))
            return error_response(_("Erreur lors de la récupération de la question"))

    @http.route('/bible-game/api/answer', type='json', auth='public', methods=['POST'])
    @rate_limit
    def api_submit_answer(self, **kwargs):
        """Soumettre une réponse"""
        try:
            question_id = kwargs.get('question_id')
            player_name = sanitize_string(kwargs.get('player_name', 'Anonyme'), max_length=100)
            team_id = kwargs.get('team_id')
            answer_data = kwargs.get('answer', {})
            response_time = kwargs.get('response_time', 0)
            
            # Validation
            if not question_id or not isinstance(question_id, int) or question_id <= 0:
                return error_response(_("ID de question invalide"), 'invalid_question')
            
            if not player_name:
                player_name = _("Anonyme")
            
            # Valider le temps de réponse
            try:
                response_time = float(response_time)
                if response_time < 0:
                    response_time = 0
                elif response_time > 3600:  # Max 1 heure
                    response_time = 3600
            except (ValueError, TypeError):
                response_time = 0
            
            # Trouver ou créer le joueur
            Player = request.env['bible.game.player'].sudo()
            player = Player.search([('name', '=', player_name)], limit=1)
            if not player:
                try:
                    player = Player.create({'name': player_name})
                except ValidationError as ve:
                    return error_response(str(ve), 'player_creation_error')
            
            # Vérifier la question
            question = request.env['bible.game.question'].sudo().browse(question_id)
            if not question.exists():
                return error_response(_("Question non trouvée"), 'not_found')
            
            # Vérifier que la session est en cours
            if question.session_id.state != 'running':
                return error_response(_("La session n'est pas en cours"), 'session_not_running')
            
            # Soumettre la réponse
            try:
                result = question.check_answer(player.id, answer_data, team_id)
            except ValidationError as ve:
                return error_response(str(ve), 'answer_error')
            
            # Ajouter le temps de réponse
            answer = request.env['bible.game.answer'].sudo().search([
                ('question_id', '=', question_id),
                ('player_id', '=', player.id)
            ], limit=1, order='create_date desc')
            
            if answer:
                answer.write({'response_time': response_time})
            
            result['success'] = True
            return result
        except Exception as e:
            _logger.error("Error in api_submit_answer: %s", str(e))
            return error_response(_("Erreur lors de la soumission de la réponse"))

    @http.route('/bible-game/api/session/<int:session_id>/next', type='json', auth='public')
    @rate_limit
    def api_next_question(self, session_id, **kwargs):
        """Passer à la question suivante"""
        try:
            if not session_id or session_id <= 0:
                return error_response(_("ID de session invalide"), 'invalid_id')
            
            session = request.env['bible.game.session'].sudo().browse(session_id)
            if not session.exists():
                return error_response(_("Session non trouvée"), 'not_found')
            
            if session.state != 'running':
                return error_response(_("La session n'est pas en cours"), 'not_running')
            
            next_question = session.next_question()
            if next_question:
                return {
                    'success': True,
                    'question': next_question.get_question_data(),
                    'finished': False
                }
            else:
                return {
                    'success': True,
                    'finished': True,
                    'leaderboard': session.get_leaderboard()
                }
        except Exception as e:
            _logger.error("Error in api_next_question: %s", str(e))
            return error_response(_("Erreur lors du passage à la question suivante"))

    @http.route('/bible-game/api/session/<int:session_id>/pause', type='json', auth='user')
    def api_pause_session(self, session_id, **kwargs):
        """Mettre en pause une session"""
        try:
            session = request.env['bible.game.session'].sudo().browse(session_id)
            if not session.exists():
                return error_response(_("Session non trouvée"), 'not_found')
            
            # Vérifier les droits
            if not request.env.user.has_group('base.group_user'):
                return error_response(_("Accès refusé"), 'access_denied')
            
            session.action_pause()
            return success_response({'state': session.state}, _("Session mise en pause"))
        except Exception as e:
            _logger.error("Error in api_pause_session: %s", str(e))
            return error_response(_("Erreur lors de la mise en pause"))

    @http.route('/bible-game/api/session/<int:session_id>/resume', type='json', auth='user')
    def api_resume_session(self, session_id, **kwargs):
        """Reprendre une session"""
        try:
            session = request.env['bible.game.session'].sudo().browse(session_id)
            if not session.exists():
                return error_response(_("Session non trouvée"), 'not_found')
            
            # Vérifier les droits
            if not request.env.user.has_group('base.group_user'):
                return error_response(_("Accès refusé"), 'access_denied')
            
            session.action_resume()
            return success_response({'state': session.state}, _("Session reprise"))
        except Exception as e:
            _logger.error("Error in api_resume_session: %s", str(e))
            return error_response(_("Erreur lors de la reprise de la session"))

    @http.route('/bible-game/api/books', type='json', auth='public')
    @rate_limit
    def api_get_books(self, **kwargs):
        """Obtenir la liste des livres bibliques"""
        try:
            books = request.env['bible.book'].sudo().search([
                ('active', '=', True)
            ], order='sequence')
            
            return success_response({
                'books': books.read(['id', 'name', 'abbreviation', 'sequence', 'testament', 'verse_count'])
            })
        except Exception as e:
            _logger.error("Error in api_get_books: %s", str(e))
            return error_response(_("Erreur lors de la récupération des livres"))

    @http.route('/bible-game/api/register-player', type='json', auth='public', methods=['POST'])
    @rate_limit
    def api_register_player(self, **kwargs):
        """Enregistrer un nouveau joueur"""
        try:
            name = sanitize_string(kwargs.get('name', ''), max_length=100)
            email = sanitize_string(kwargs.get('email', ''), max_length=150)
            team_id = kwargs.get('team_id')
            
            # Validation
            if not name or len(name) < 2:
                return error_response(_("Le nom est requis (minimum 2 caractères)"), 'name_required')
            
            if email and not validate_email(email):
                return error_response(_("Format d'email invalide"), 'invalid_email')
            
            if team_id:
                try:
                    team_id = int(team_id)
                    team = request.env['bible.game.team'].sudo().browse(team_id)
                    if not team.exists():
                        team_id = None
                except (ValueError, TypeError):
                    team_id = None
            
            Player = request.env['bible.game.player'].sudo()
            
            # Vérifier si le joueur existe (recherche insensible à la casse)
            existing = Player.search([('name', '=ilike', name)], limit=1)
            if existing:
                return success_response({
                    'player_id': existing.id,
                    'name': existing.name,
                    'existing': True,
                    'stats': {
                        'total_points': existing.total_points,
                        'accuracy_rate': existing.accuracy_rate,
                        'rank': existing.rank,
                    }
                })
            
            # Créer le joueur avec le contexte approprié pour éviter les erreurs mail.thread
            vals = {'name': name}
            if email:
                vals['email'] = email
            if team_id:
                vals['team_id'] = team_id
            
            try:
                # Désactiver le tracking mail pour la création publique
                player = Player.with_context(
                    mail_create_nosubscribe=True,
                    mail_create_nolog=True,
                    tracking_disable=True,
                ).create(vals)
            except ValidationError as ve:
                return error_response(str(ve), 'creation_error')
            
            _logger.info("Nouveau joueur créé: %s", player.name)
            return success_response({
                'player_id': player.id,
                'name': player.name,
                'existing': False
            }, _("Joueur créé avec succès"))
        except Exception as e:
            _logger.error("Error in api_register_player: %s", str(e))
            return error_response(_("Erreur lors de l'enregistrement du joueur"))

    @http.route('/bible-game/api/session/<int:session_id>/join', type='json', auth='public', methods=['POST'])
    @rate_limit
    def api_join_session(self, session_id, **kwargs):
        """Rejoindre une session"""
        try:
            player_id = kwargs.get('player_id')
            team_id = kwargs.get('team_id')
            
            # Validation
            if not session_id or session_id <= 0:
                return error_response(_("ID de session invalide"), 'invalid_session')
            
            if not player_id or not isinstance(player_id, int) or player_id <= 0:
                return error_response(_("ID de joueur invalide"), 'invalid_player')
            
            session = request.env['bible.game.session'].sudo().browse(session_id)
            if not session.exists():
                return error_response(_("Session non trouvée"), 'session_not_found')
            
            if session.state not in ('draft', 'ready', 'running'):
                return error_response(_("Cette session n'accepte plus de joueurs"), 'session_closed')
            
            player = request.env['bible.game.player'].sudo().browse(player_id)
            if not player.exists():
                return error_response(_("Joueur non trouvé"), 'player_not_found')
            
            # Ajouter le joueur à la session selon le mode de jeu
            if session.game_mode == 'solo':
                # Mode solo : ajouter directement le joueur à la session
                if player.id not in session.player_ids.ids:
                    session.write({'player_ids': [(4, player_id)]})
            else:
                # Mode équipe : le joueur doit rejoindre une équipe
                if not team_id:
                    return error_response(_("Veuillez sélectionner une équipe"), 'team_required')
                
                try:
                    team_id = int(team_id)
                except (ValueError, TypeError):
                    return error_response(_("ID d'équipe invalide"), 'invalid_team')
                
                # team_id est l'ID de session_team (pas de game_team)
                session_team = request.env['bible.game.session.team'].sudo().browse(team_id)
                
                if not session_team.exists() or session_team.session_id.id != session_id:
                    return error_response(_("Cette équipe n'appartient pas à cette session"), 'team_not_in_session')
                
                if player.id not in session_team.player_ids.ids:
                    session_team.write({'player_ids': [(4, player_id)]})
            
            _logger.info("Joueur %s a rejoint la session %s", player.name, session.code)
            return success_response({
                'session': session.get_session_data()
            }, _("Vous avez rejoint la session"))
        except Exception as e:
            _logger.error("Error in api_join_session: %s", str(e))
            return error_response(_("Erreur lors de la connexion à la session"))

    @http.route('/bible-game/api/leaderboard', type='json', auth='public')
    @rate_limit
    def api_get_leaderboard(self, limit=20, **kwargs):
        """Obtenir le classement général"""
        try:
            # Valider la limite
            try:
                limit = int(limit)
                if limit <= 0:
                    limit = 20
                elif limit > 100:
                    limit = 100
            except (ValueError, TypeError):
                limit = 20
            
            players = request.env['bible.game.player'].sudo().search(
                [('total_correct', '>', 0)],
                order='total_points desc',
                limit=limit
            )
            
            return success_response({
                'players': players.read([
                    'id', 'name', 'total_points', 'accuracy_rate',
                    'trophy_count', 'rank', 'level', 'best_streak'
                ])
            })
        except Exception as e:
            _logger.error("Error in api_get_leaderboard: %s", str(e))
            return error_response(_("Erreur lors de la récupération du classement"))

    # ==================== API supplémentaires ====================
    
    @http.route('/bible-game/api/player/<int:player_id>/stats', type='json', auth='public')
    @rate_limit
    def api_get_player_stats(self, player_id, **kwargs):
        """Obtenir les statistiques d'un joueur"""
        try:
            if not player_id or player_id <= 0:
                return error_response(_("ID de joueur invalide"), 'invalid_id')
            
            player = request.env['bible.game.player'].sudo().browse(player_id)
            if not player.exists():
                return error_response(_("Joueur non trouvé"), 'not_found')
            
            return success_response({
                'player': {
                    'id': player.id,
                    'name': player.name,
                    'level': player.level,
                    'rank': player.rank,
                    'total_points': player.total_points,
                    'total_answered': player.total_answered,
                    'total_correct': player.total_correct,
                    'accuracy_rate': player.accuracy_rate,
                    'current_streak': player.current_streak,
                    'best_streak': player.best_streak,
                    'avg_response_time': player.avg_response_time,
                    'trophy_count': player.trophy_count,
                    'team': player.team_id.name if player.team_id else None,
                }
            })
        except Exception as e:
            _logger.error("Error in api_get_player_stats: %s", str(e))
            return error_response(_("Erreur lors de la récupération des statistiques"))

    @http.route('/bible-game/api/teams', type='json', auth='public')
    @rate_limit
    def api_get_teams(self, **kwargs):
        """Obtenir la liste des équipes"""
        try:
            teams = request.env['bible.game.team'].sudo().search([
                ('active', '=', True)
            ], order='total_points desc', limit=50)
            
            return success_response({
                'teams': teams.read([
                    'id', 'name', 'color', 'motto', 'total_points',
                    'total_games', 'win_rate', 'player_count'
                ])
            })
        except Exception as e:
            _logger.error("Error in api_get_teams: %s", str(e))
            return error_response(_("Erreur lors de la récupération des équipes"))
