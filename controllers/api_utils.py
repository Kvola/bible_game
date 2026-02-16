# -*- coding: utf-8 -*-
"""
Utilitaires pour l'API REST Mobile - Bible Game
Module: bible_game

Ce module fournit:
- Codes d'erreur standardisés
- Validation des entrées
- Rate limiting
- Helpers de réponse API
- Décorateurs d'authentification
"""

import re
import logging
import hashlib
import secrets
import uuid
import time
from datetime import datetime, timedelta
from functools import wraps
from collections import defaultdict
import threading
import json

from odoo import _, fields
from odoo.http import request, Response
from odoo.exceptions import AccessDenied, AccessError, ValidationError, UserError

_logger = logging.getLogger(__name__)

# Version de l'API
API_VERSION = "1.0.0"

# Constantes
MAX_STRING_LENGTH = 1000
TOKEN_EXPIRY_HOURS = 24 * 30  # 30 jours pour les joueurs


# ==================== CORRELATION ID ====================

class RequestContext:
    """Contexte de requête thread-safe"""
    _local = threading.local()
    
    @classmethod
    def get_correlation_id(cls):
        if not hasattr(cls._local, 'correlation_id') or not cls._local.correlation_id:
            if hasattr(request, 'httprequest'):
                cls._local.correlation_id = request.httprequest.headers.get(
                    'X-Correlation-ID',
                    str(uuid.uuid4())[:12]
                )
            else:
                cls._local.correlation_id = str(uuid.uuid4())[:12]
        return cls._local.correlation_id
    
    @classmethod
    def clear(cls):
        cls._local.correlation_id = None


# ==================== CODES D'ERREUR ====================

class APIErrorCodes:
    """Codes d'erreur standardisés"""
    
    # Authentification (1xxx)
    AUTH_TOKEN_MISSING = ("AUTH_001", "Token d'authentification manquant")
    AUTH_TOKEN_INVALID = ("AUTH_002", "Token invalide ou expiré")
    AUTH_PLAYER_NOT_FOUND = ("AUTH_003", "Joueur non trouvé")
    AUTH_RATE_LIMITED = ("AUTH_004", "Trop de requêtes, veuillez patienter")
    
    # Validation (2xxx)
    VALIDATION_REQUIRED_FIELD = ("VAL_001", "Champ requis manquant")
    VALIDATION_INVALID_FORMAT = ("VAL_002", "Format invalide")
    VALIDATION_INVALID_VALUE = ("VAL_003", "Valeur invalide")
    VALIDATION_NAME_TOO_SHORT = ("VAL_004", "Le nom doit contenir au moins 2 caractères")
    VALIDATION_INVALID_EMAIL = ("VAL_005", "Format d'email invalide")
    VALIDATION_INVALID_CODE = ("VAL_006", "Code de session invalide (6 caractères alphanumériques)")
    
    # Session (3xxx)
    SESSION_NOT_FOUND = ("SES_001", "Session non trouvée")
    SESSION_NOT_RUNNING = ("SES_002", "La session n'est pas en cours")
    SESSION_CLOSED = ("SES_003", "Cette session n'accepte plus de joueurs")
    SESSION_ALREADY_JOINED = ("SES_004", "Vous avez déjà rejoint cette session")
    
    # Question (4xxx)
    QUESTION_NOT_FOUND = ("QST_001", "Question non trouvée")
    QUESTION_ALREADY_ANSWERED = ("QST_002", "Vous avez déjà répondu à cette question")
    QUESTION_TIME_EXPIRED = ("QST_003", "Le temps est écoulé pour cette question")
    
    # Équipe (5xxx)
    TEAM_NOT_FOUND = ("TEA_001", "Équipe non trouvée")
    TEAM_REQUIRED = ("TEA_002", "Veuillez sélectionner une équipe")
    TEAM_FULL = ("TEA_003", "Cette équipe est complète")
    
    # Serveur (9xxx)
    SERVER_ERROR = ("SRV_001", "Erreur interne du serveur")
    SERVICE_UNAVAILABLE = ("SRV_002", "Service temporairement indisponible")


# ==================== RATE LIMITING ====================

class RateLimiter:
    """Rate limiter simple en mémoire (sliding window)"""
    
    def __init__(self):
        self._requests = defaultdict(list)
        self._lock = threading.Lock()
    
    def is_allowed(self, key, max_requests=60, window_seconds=60):
        """Vérifier si une requête est autorisée"""
        now = time.time()
        
        with self._lock:
            # Nettoyer les anciennes requêtes
            self._requests[key] = [
                t for t in self._requests[key]
                if now - t < window_seconds
            ]
            
            # Vérifier la limite
            if len(self._requests[key]) >= max_requests:
                return False
            
            # Enregistrer la requête
            self._requests[key].append(now)
            return True
    
    def cleanup(self, max_age=3600):
        """Nettoyer les entrées anciennes"""
        now = time.time()
        with self._lock:
            keys_to_delete = [
                k for k, v in self._requests.items()
                if not v or now - max(v) > max_age
            ]
            for k in keys_to_delete:
                del self._requests[k]


rate_limiter = RateLimiter()


def get_client_ip():
    """Obtenir l'adresse IP du client"""
    try:
        xff = request.httprequest.headers.get('X-Forwarded-For', '')
        if xff:
            return xff.split(',')[0].strip()
        return request.httprequest.remote_addr or 'unknown'
    except:
        return 'unknown'


def rate_limit(max_requests=60, window_seconds=60):
    """Décorateur de rate limiting"""
    def decorator(func):
        @wraps(func)
        def wrapper(*args, **kwargs):
            ip = get_client_ip()
            key = f"bible_game:{func.__name__}:{ip}"
            
            if not rate_limiter.is_allowed(key, max_requests, window_seconds):
                _logger.warning(f"Rate limit exceeded for {key}")
                return api_error(
                    APIErrorCodes.AUTH_RATE_LIMITED,
                    http_status=429
                )
            
            return func(*args, **kwargs)
        return wrapper
    return decorator


# ==================== VALIDATION ====================

class InputValidator:
    """Validateur d'entrées"""
    
    @staticmethod
    def sanitize_string(value, max_length=MAX_STRING_LENGTH):
        """Nettoyer une chaîne"""
        if not value:
            return ''
        value = str(value).strip()
        # Supprimer les caractères de contrôle
        value = ''.join(c for c in value if c.isprintable() or c in '\n\t')
        # Supprimer les tags HTML
        value = re.sub(r'<[^>]+>', '', value)
        return value[:max_length]
    
    @staticmethod
    def validate_email(email):
        """Valider un email"""
        if not email:
            return True
        pattern = r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$'
        return bool(re.match(pattern, email))
    
    @staticmethod
    def validate_session_code(code):
        """Valider un code de session (6 caractères alphanumériques)"""
        if not code:
            return False
        code = code.strip().upper()
        return bool(re.match(r'^[A-Z0-9]{6}$', code))
    
    @staticmethod
    def validate_player_name(name):
        """Valider un nom de joueur"""
        if not name:
            return False, "Le nom est requis"
        name = InputValidator.sanitize_string(name, 100)
        if len(name) < 2:
            return False, "Le nom doit contenir au moins 2 caractères"
        if len(name) > 100:
            return False, "Le nom ne peut pas dépasser 100 caractères"
        return True, name


# ==================== RÉPONSES API ====================

def api_response(data=None, message=None, http_status=200):
    """Créer une réponse API standardisée"""
    response_data = {
        'success': True,
        'api_version': API_VERSION,
        'timestamp': datetime.utcnow().isoformat() + 'Z',
    }
    
    if message:
        response_data['message'] = message
    
    if data:
        response_data['data'] = data
    
    headers = {
        'Content-Type': 'application/json',
        'X-API-Version': API_VERSION,
        'X-Correlation-ID': RequestContext.get_correlation_id(),
    }
    
    return Response(
        json.dumps(response_data, ensure_ascii=False, default=str),
        status=http_status,
        headers=headers
    )


def api_error(error_code_tuple, details=None, http_status=400):
    """Créer une réponse d'erreur standardisée"""
    code, message = error_code_tuple
    
    response_data = {
        'success': False,
        'api_version': API_VERSION,
        'timestamp': datetime.utcnow().isoformat() + 'Z',
        'error': {
            'code': code,
            'message': message,
        }
    }
    
    if details:
        response_data['error']['details'] = details
    
    headers = {
        'Content-Type': 'application/json',
        'X-API-Version': API_VERSION,
        'X-Correlation-ID': RequestContext.get_correlation_id(),
    }
    
    return Response(
        json.dumps(response_data, ensure_ascii=False),
        status=http_status,
        headers=headers
    )


def api_validation_error(field, message):
    """Créer une erreur de validation"""
    return api_error(
        APIErrorCodes.VALIDATION_INVALID_VALUE,
        details={'field': field, 'message': message},
        http_status=422
    )


# ==================== AUTHENTIFICATION ====================

def _hash_token(token):
    """Hasher un token"""
    return hashlib.sha256(token.encode()).hexdigest()


def _generate_token():
    """Générer un token sécurisé"""
    return secrets.token_urlsafe(48)


def require_player_auth(func):
    """Décorateur pour authentification joueur par token"""
    @wraps(func)
    def wrapper(*args, **kwargs):
        try:
            # Extraire le token
            auth_header = request.httprequest.headers.get('Authorization', '')
            
            if not auth_header:
                return api_error(APIErrorCodes.AUTH_TOKEN_MISSING, http_status=401)
            
            # Format: "Bearer <token>"
            parts = auth_header.split()
            if len(parts) != 2 or parts[0].lower() != 'bearer':
                return api_error(APIErrorCodes.AUTH_TOKEN_INVALID, http_status=401)
            
            token = parts[1]
            token_hash = _hash_token(token)
            
            # Vérifier le token
            PlayerToken = request.env['bible.game.player.token'].sudo()
            token_record = PlayerToken.search([
                ('token_hash', '=', token_hash),
                ('expires_at', '>', fields.Datetime.now()),
                ('is_active', '=', True)
            ], limit=1)
            
            if not token_record or not token_record.player_id:
                return api_error(APIErrorCodes.AUTH_TOKEN_INVALID, http_status=401)
            
            # Mettre à jour la dernière utilisation
            token_record.write({'last_used': fields.Datetime.now()})
            
            # Ajouter le joueur au contexte
            kwargs['current_player'] = token_record.player_id
            kwargs['token_record'] = token_record
            
            return func(*args, **kwargs)
            
        except Exception as e:
            _logger.error(f"Erreur authentification: {e}")
            return api_error(APIErrorCodes.SERVER_ERROR, http_status=500)
    
    return wrapper


def optional_player_auth(func):
    """Décorateur pour authentification optionnelle"""
    @wraps(func)
    def wrapper(*args, **kwargs):
        try:
            auth_header = request.httprequest.headers.get('Authorization', '')
            
            if auth_header:
                parts = auth_header.split()
                if len(parts) == 2 and parts[0].lower() == 'bearer':
                    token = parts[1]
                    token_hash = _hash_token(token)
                    
                    PlayerToken = request.env['bible.game.player.token'].sudo()
                    token_record = PlayerToken.search([
                        ('token_hash', '=', token_hash),
                        ('expires_at', '>', fields.Datetime.now()),
                        ('is_active', '=', True)
                    ], limit=1)
                    
                    if token_record and token_record.player_id:
                        token_record.write({'last_used': fields.Datetime.now()})
                        kwargs['current_player'] = token_record.player_id
                        kwargs['token_record'] = token_record
                        return func(*args, **kwargs)
            
            kwargs['current_player'] = None
            kwargs['token_record'] = None
            return func(*args, **kwargs)
            
        except Exception as e:
            _logger.error(f"Erreur authentification optionnelle: {e}")
            kwargs['current_player'] = None
            kwargs['token_record'] = None
            return func(*args, **kwargs)
    
    return wrapper


# ==================== EXCEPTION HANDLER ====================

def api_exception_handler(func):
    """Décorateur pour gérer les exceptions globalement"""
    @wraps(func)
    def wrapper(*args, **kwargs):
        correlation_id = RequestContext.get_correlation_id()
        
        try:
            return func(*args, **kwargs)
            
        except ValidationError as e:
            _logger.warning(f"[{correlation_id}] ValidationError: {e}")
            return api_error(
                APIErrorCodes.VALIDATION_INVALID_VALUE,
                details=str(e),
                http_status=422
            )
        except AccessDenied as e:
            _logger.warning(f"[{correlation_id}] AccessDenied: {e}")
            return api_error(APIErrorCodes.AUTH_TOKEN_INVALID, http_status=401)
        except AccessError as e:
            _logger.warning(f"[{correlation_id}] AccessError: {e}")
            return api_error(APIErrorCodes.AUTH_TOKEN_INVALID, http_status=403)
        except Exception as e:
            _logger.error(f"[{correlation_id}] Erreur non gérée: {e}", exc_info=True)
            return api_error(APIErrorCodes.SERVER_ERROR, http_status=500)
        finally:
            RequestContext.clear()
    
    return wrapper


# ==================== HELPERS ====================

def get_json_body():
    """Récupérer le corps JSON de la requête"""
    try:
        if request.httprequest.content_type == 'application/json':
            return request.httprequest.get_json(force=True) or {}
        return {}
    except:
        return {}


def log_api_call(endpoint, player_id=None, extra=None):
    """Logger un appel API"""
    _logger.info(
        f"[{RequestContext.get_correlation_id()}] "
        f"API Call: {endpoint} | "
        f"IP: {get_client_ip()} | "
        f"Player: {player_id or 'anonymous'}"
        f"{' | ' + str(extra) if extra else ''}"
    )
