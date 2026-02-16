# -*- coding: utf-8 -*-

from odoo import models, fields, api, _
from odoo.exceptions import ValidationError
import re
import logging

_logger = logging.getLogger(__name__)


class GamePlayer(models.Model):
    _name = 'bible.game.player'
    _description = 'Joueur'
    _inherit = ['mail.thread', 'mail.activity.mixin']
    _order = 'total_points desc'

    name = fields.Char(string='Nom du joueur', required=True, tracking=True, index=True)
    user_id = fields.Many2one('res.users', string='Utilisateur Odoo', ondelete='set null', index=True)
    email = fields.Char(string='Email')
    image = fields.Binary(string='Photo', attachment=True)
    image_small = fields.Binary(string='Photo (petite)', attachment=True, compute='_compute_image_small', store=True)
    active = fields.Boolean(default=True)
    color = fields.Integer(string='Couleur', default=0)
    
    # Équipe
    team_id = fields.Many2one('bible.game.team', string='Équipe', ondelete='set null', tracking=True)
    
    # Niveau et rang
    level = fields.Integer(string='Niveau', compute='_compute_level', store=True)
    rank = fields.Selection([
        ('beginner', 'Débutant'),
        ('intermediate', 'Intermédiaire'),
        ('advanced', 'Avancé'),
        ('expert', 'Expert'),
        ('master', 'Maître'),
    ], string='Rang', compute='_compute_rank', store=True)
    
    # Statistiques
    total_points = fields.Integer(string='Points totaux', compute='_compute_stats', store=True, tracking=True)
    total_games = fields.Integer(string='Parties jouées', compute='_compute_stats', store=True)
    total_correct = fields.Integer(string='Bonnes réponses', compute='_compute_stats', store=True)
    total_wrong = fields.Integer(string='Mauvaises réponses', compute='_compute_stats', store=True)
    total_partial = fields.Integer(string='Réponses partielles', compute='_compute_stats', store=True)
    total_answered = fields.Integer(string='Total réponses', compute='_compute_stats', store=True)
    accuracy_rate = fields.Float(string='Taux de réussite (%)', compute='_compute_stats', store=True)
    avg_response_time = fields.Float(string='Temps moyen de réponse (sec)', compute='_compute_stats', store=True)
    best_streak = fields.Integer(string='Meilleure série', default=0)
    current_streak = fields.Integer(string='Série actuelle', default=0)
    
    # Trophées
    trophy_ids = fields.One2many('bible.game.player.trophy', 'player_id', string='Trophées')
    trophy_count = fields.Integer(string='Nombre de trophées', compute='_compute_trophy_count', store=True)
    
    # Réponses
    answer_ids = fields.One2many('bible.game.answer', 'player_id', string='Réponses')
    
    # Sessions
    session_ids = fields.Many2many(
        'bible.game.session',
        'bible_game_session_player_rel',
        'player_id',
        'session_id',
        string='Sessions'
    )
    session_count = fields.Integer(string='Nombre de sessions', compute='_compute_session_count')
    
    # Dates
    last_played = fields.Datetime(string='Dernière partie', compute='_compute_last_played', store=True)
    member_since = fields.Date(string='Membre depuis', default=fields.Date.today, readonly=True)

    _sql_constraints = [
        ('user_unique', 'UNIQUE(user_id)', 'Cet utilisateur a déjà un profil joueur!'),
    ]

    @api.constrains('name')
    def _check_name(self):
        for player in self:
            if player.name and len(player.name.strip()) < 2:
                raise ValidationError(_("Le nom du joueur doit contenir au moins 2 caractères."))

    @api.constrains('email')
    def _check_email(self):
        for player in self:
            if player.email:
                email_pattern = r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$'
                if not re.match(email_pattern, player.email):
                    raise ValidationError(_("L'adresse email n'est pas valide."))

    @api.depends('image')
    def _compute_image_small(self):
        for player in self:
            player.image_small = player.image  # Odoo gère le redimensionnement

    @api.depends('answer_ids', 'answer_ids.points_earned', 'answer_ids.is_correct', 
                 'answer_ids.is_partial', 'answer_ids.response_time')
    def _compute_stats(self):
        for player in self:
            answers = player.answer_ids
            player.total_points = sum(answers.mapped('points_earned')) if answers else 0
            player.total_games = len(answers.mapped('question_id.session_id')) if answers else 0
            player.total_correct = len(answers.filtered('is_correct')) if answers else 0
            player.total_partial = len(answers.filtered(lambda a: a.is_partial and not a.is_correct)) if answers else 0
            player.total_wrong = len(answers.filtered(lambda a: not a.is_correct and not a.is_partial)) if answers else 0
            
            total_answers = len(answers)
            player.total_answered = total_answers
            player.accuracy_rate = (player.total_correct / total_answers * 100) if total_answers > 0 else 0
            
            # Temps moyen de réponse
            response_times = answers.filtered(lambda a: a.response_time > 0).mapped('response_time')
            player.avg_response_time = sum(response_times) / len(response_times) if response_times else 0

    @api.depends('total_points')
    def _compute_level(self):
        for player in self:
            # Niveau basé sur les points (100 points par niveau)
            player.level = (player.total_points // 100) + 1

    @api.depends('total_points', 'accuracy_rate')
    def _compute_rank(self):
        for player in self:
            if player.total_points >= 1000 and player.accuracy_rate >= 80:
                player.rank = 'master'
            elif player.total_points >= 500 and player.accuracy_rate >= 70:
                player.rank = 'expert'
            elif player.total_points >= 200 and player.accuracy_rate >= 60:
                player.rank = 'advanced'
            elif player.total_points >= 50:
                player.rank = 'intermediate'
            else:
                player.rank = 'beginner'

    @api.depends('trophy_ids')
    def _compute_trophy_count(self):
        for player in self:
            player.trophy_count = len(player.trophy_ids)

    def _compute_session_count(self):
        for player in self:
            player.session_count = len(player.session_ids)

    @api.depends('answer_ids', 'answer_ids.create_date')
    def _compute_last_played(self):
        for player in self:
            if player.answer_ids:
                player.last_played = max(player.answer_ids.mapped('create_date'))
            else:
                player.last_played = False

    @api.model
    def get_or_create_from_user(self, user=None):
        """Obtenir ou créer un joueur depuis un utilisateur"""
        if not user:
            user = self.env.user
        
        player = self.search([('user_id', '=', user.id)], limit=1)
        if not player:
            player = self.create({
                'name': user.name,
                'user_id': user.id,
                'email': user.email or user.login,
            })
            _logger.info("Nouveau joueur créé pour l'utilisateur %s", user.name)
        return player

    def update_streak(self, is_correct):
        """Mettre à jour la série de bonnes réponses"""
        self.ensure_one()
        if is_correct:
            self.current_streak += 1
            if self.current_streak > self.best_streak:
                self.best_streak = self.current_streak
        else:
            self.current_streak = 0

    def check_and_award_trophies(self, session):
        """Vérifier et attribuer les trophées mérités"""
        self.ensure_one()
        Trophy = self.env['bible.game.trophy']
        PlayerTrophy = self.env['bible.game.player.trophy']
        
        try:
            # Obtenir le score de la session pour ce joueur
            answers = self.answer_ids.filtered(lambda a: a.question_id.session_id.id == session.id)
            session_points = sum(answers.mapped('points_earned'))
            session_correct = len(answers.filtered('is_correct'))
            session_total = len(answers)
            
            # Vérifier chaque trophée
            trophies = Trophy.search([('active', '=', True)], order='min_points desc')
            for trophy in trophies:
                if session_points >= trophy.min_points:
                    # Vérifier si pas déjà attribué pour cette session
                    existing = PlayerTrophy.search([
                        ('player_id', '=', self.id),
                        ('trophy_id', '=', trophy.id),
                        ('session_id', '=', session.id),
                    ], limit=1)
                    
                    if not existing:
                        PlayerTrophy.create({
                            'player_id': self.id,
                            'trophy_id': trophy.id,
                            'session_id': session.id,
                            'points_earned': session_points,
                        })
                        _logger.info("Trophée %s attribué au joueur %s", trophy.name, self.name)
                    break  # Un seul trophée par session
            
            return True
        except Exception as e:
            _logger.error("Erreur lors de l'attribution des trophées: %s", str(e))
            return False

    def action_view_stats(self):
        """Ouvrir les statistiques détaillées du joueur"""
        self.ensure_one()
        return {
            'type': 'ir.actions.act_window',
            'name': _('Statistiques de %s') % self.name,
            'res_model': 'bible.game.answer',
            'view_mode': 'tree,graph,pivot',
            'domain': [('player_id', '=', self.id)],
            'context': {'search_default_group_by_session': 1},
        }

    def action_view_sessions(self):
        """Voir les sessions auxquelles le joueur a participé"""
        self.ensure_one()
        session_ids = self.session_ids.ids
        return {
            'type': 'ir.actions.act_window',
            'name': _('Parties de %s') % self.name,
            'res_model': 'bible.game.session',
            'view_mode': 'tree,form',
            'domain': [('id', 'in', session_ids)],
        }

    def action_view_trophies(self):
        """Voir les trophées du joueur"""
        self.ensure_one()
        return {
            'type': 'ir.actions.act_window',
            'name': _('Trophées de %s') % self.name,
            'res_model': 'bible.game.player.trophy',
            'view_mode': 'tree,form',
            'domain': [('player_id', '=', self.id)],
            'context': {'default_player_id': self.id},
        }
