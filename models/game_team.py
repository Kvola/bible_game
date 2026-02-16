# -*- coding: utf-8 -*-

from odoo import models, fields, api, _
from odoo.exceptions import ValidationError


class GameTeam(models.Model):
    _name = 'bible.game.team'
    _description = 'Équipe de jeu'
    _order = 'total_points desc, name'

    name = fields.Char(string='Nom de l\'équipe', required=True, index=True)
    color = fields.Char(string='Couleur', default='#3498db')
    color_index = fields.Integer(string='Index couleur', default=0)
    icon = fields.Char(string='Icône', default='⚔️',
                       help='Emoji ou icône représentant l\'équipe')
    image = fields.Binary(string='Logo de l\'équipe', attachment=True)
    description = fields.Text(string='Description')
    motto = fields.Char(string='Devise')
    active = fields.Boolean(default=True)
    is_default = fields.Boolean(string='Équipe par défaut', default=False,
                                help='Équipe créée par le système, visible par défaut pour les joueurs')
    max_members = fields.Integer(string='Nombre max de membres', default=0,
                                 help='0 = illimité')
    is_full = fields.Boolean(string='Équipe complète', compute='_compute_is_full', store=True)
    
    # Membres
    player_ids = fields.One2many('bible.game.player', 'team_id', string='Joueurs')
    player_count = fields.Integer(string='Nombre de joueurs', compute='_compute_player_count', store=True)
    captain_id = fields.Many2one('bible.game.player', string='Capitaine', 
                                  domain="[('team_id', '=', id)]", ondelete='set null')
    
    # Statistiques
    total_points = fields.Integer(string='Points totaux', compute='_compute_stats', store=True)
    total_games = fields.Integer(string='Parties jouées', compute='_compute_stats', store=True)
    total_wins = fields.Integer(string='Victoires', compute='_compute_stats', store=True)
    win_rate = fields.Float(string='Taux de victoire (%)', compute='_compute_stats', store=True)
    avg_score_per_game = fields.Float(string='Score moyen', compute='_compute_stats', store=True)

    _sql_constraints = [
        ('name_unique', 'UNIQUE(name)', 'Le nom de l\'équipe doit être unique!'),
    ]

    @api.constrains('name')
    def _check_name(self):
        for team in self:
            if team.name and len(team.name.strip()) < 2:
                raise ValidationError(_("Le nom de l'équipe doit contenir au moins 2 caractères."))

    @api.constrains('color')
    def _check_color(self):
        import re
        for team in self:
            if team.color and not re.match(r'^#[0-9A-Fa-f]{6}$', team.color):
                raise ValidationError(_("La couleur doit être au format hexadécimal (ex: #3498db)."))

    @api.depends('player_ids')
    def _compute_player_count(self):
        for team in self:
            team.player_count = len(team.player_ids)

    @api.depends('player_count', 'max_members')
    def _compute_is_full(self):
        for team in self:
            if team.max_members > 0:
                team.is_full = team.player_count >= team.max_members
            else:
                team.is_full = False

    @api.depends('player_ids', 'player_ids.total_points')
    def _compute_stats(self):
        for team in self:
            team.total_points = sum(team.player_ids.mapped('total_points'))
            
            # Compter les sessions où l'équipe a participé
            session_teams = self.env['bible.game.session.team'].search([
                ('team_id', '=', team.id)
            ])
            team.total_games = len(session_teams)
            team.total_wins = len(session_teams.filtered('is_winner'))
            team.win_rate = (team.total_wins / team.total_games * 100) if team.total_games > 0 else 0
            
            # Score moyen par partie
            total_scores = sum(session_teams.mapped('score'))
            team.avg_score_per_game = total_scores / team.total_games if team.total_games > 0 else 0

    def action_view_members(self):
        """Voir les membres de l'équipe"""
        self.ensure_one()
        return {
            'type': 'ir.actions.act_window',
            'name': _('Membres de %s') % self.name,
            'res_model': 'bible.game.player',
            'view_mode': 'kanban,tree,form',
            'domain': [('team_id', '=', self.id)],
            'context': {'default_team_id': self.id},
        }

    def action_view_history(self):
        """Voir l'historique des parties"""
        self.ensure_one()
        session_team_ids = self.env['bible.game.session.team'].search([
            ('team_id', '=', self.id)
        ]).mapped('session_id').ids
        
        return {
            'type': 'ir.actions.act_window',
            'name': _('Parties de %s') % self.name,
            'res_model': 'bible.game.session',
            'view_mode': 'tree,form',
            'domain': [('id', 'in', session_team_ids)],
        }

    def action_join_team(self, player):
        """Un joueur rejoint cette équipe"""
        self.ensure_one()
        if not player:
            raise ValidationError(_("Joueur non trouvé."))
        if player.team_id == self:
            raise ValidationError(_("Vous êtes déjà membre de cette équipe."))
        if self.is_full:
            raise ValidationError(_("Cette équipe est complète (%d/%d membres).") % (
                self.player_count, self.max_members))
        # Quitter l'ancienne équipe si nécessaire
        player.write({'team_id': self.id})
        return True

    def action_leave_team(self, player):
        """Un joueur quitte cette équipe"""
        self.ensure_one()
        if not player:
            raise ValidationError(_("Joueur non trouvé."))
        if player.team_id != self:
            raise ValidationError(_("Ce joueur n'est pas membre de cette équipe."))
        # Si le joueur est capitaine, retirer le capitaine
        if self.captain_id == player:
            self.write({'captain_id': False})
        player.write({'team_id': False})
        return True


class GameSessionTeam(models.Model):
    _name = 'bible.game.session.team'
    _description = 'Équipe dans une session'
    _order = 'score desc'

    session_id = fields.Many2one('bible.game.session', string='Session', required=True, ondelete='cascade', index=True)
    team_id = fields.Many2one('bible.game.team', string='Équipe', required=True, ondelete='cascade', index=True)
    score = fields.Integer(string='Score', default=0)
    is_winner = fields.Boolean(string='Gagnant', default=False)
    
    # Joueurs de l'équipe pour cette session
    player_ids = fields.Many2many(
        'bible.game.player',
        'game_session_team_player_rel',
        'session_team_id',
        'player_id',
        string='Joueurs'
    )
    player_count = fields.Integer(string='Joueurs', compute='_compute_player_count')
    
    # Statistiques de la session
    answer_count = fields.Integer(string='Réponses', compute='_compute_session_stats')
    correct_count = fields.Integer(string='Correctes', compute='_compute_session_stats')
    accuracy = fields.Float(string='Précision (%)', compute='_compute_session_stats')

    _sql_constraints = [
        ('session_team_unique', 'UNIQUE(session_id, team_id)',
         'Cette équipe est déjà dans cette session!'),
        ('score_positive', 'CHECK(score >= 0)', 'Le score ne peut pas être négatif!'),
    ]

    def _compute_player_count(self):
        for rec in self:
            rec.player_count = len(rec.player_ids)

    def _compute_session_stats(self):
        for rec in self:
            answers = self.env['bible.game.answer'].search([
                ('team_session_id', '=', rec.id)
            ])
            rec.answer_count = len(answers)
            rec.correct_count = len(answers.filtered('is_correct'))
            rec.accuracy = (rec.correct_count / rec.answer_count * 100) if rec.answer_count > 0 else 0

    def add_points(self, points):
        """Ajouter des points à l'équipe"""
        self.ensure_one()
        if points < 0:
            raise ValidationError(_("Les points à ajouter doivent être positifs."))
        self.score += points
        return self.score

    def reset_score(self):
        """Réinitialiser le score"""
        self.ensure_one()
        self.write({
            'score': 0,
            'is_winner': False,
        })
