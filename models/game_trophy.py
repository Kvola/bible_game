# -*- coding: utf-8 -*-

from odoo import models, fields, _


class GameTrophy(models.Model):
    _name = 'bible.game.trophy'
    _description = 'Trophée'
    _order = 'min_points'

    name = fields.Char(string='Nom du trophée', required=True, translate=True)
    code = fields.Selection([
        ('bronze', 'Bronze'),
        ('silver', 'Argent'),
        ('gold', 'Or'),
        ('platinum', 'Platine'),
    ], string='Type', required=True)
    description = fields.Text(string='Description', translate=True)
    min_points = fields.Integer(string='Points minimum requis', required=True)
    image = fields.Binary(string='Image du trophée')
    icon = fields.Char(string='Icône (classe CSS)', default='fa-trophy')
    color = fields.Char(string='Couleur CSS', default='#CD7F32')
    active = fields.Boolean(default=True)

    # Statistiques
    player_ids = fields.One2many('bible.game.player.trophy', 'trophy_id', string='Joueurs')
    player_count = fields.Integer(string='Nombre de gagnants', compute='_compute_player_count')

    def _compute_player_count(self):
        for trophy in self:
            trophy.player_count = len(trophy.player_ids)

    def action_view_players(self):
        """Voir les joueurs qui ont obtenu ce trophée"""
        self.ensure_one()
        player_ids = self.player_ids.mapped('player_id').ids
        return {
            'type': 'ir.actions.act_window',
            'name': _('Détenteurs de %s') % self.name,
            'res_model': 'bible.game.player',
            'view_mode': 'kanban,tree,form',
            'domain': [('id', 'in', player_ids)],
        }

    _sql_constraints = [
        ('code_unique', 'UNIQUE(code)', 'Le type de trophée doit être unique!'),
    ]


class GamePlayerTrophy(models.Model):
    _name = 'bible.game.player.trophy'
    _description = 'Trophée du joueur'
    _order = 'date_earned desc'

    player_id = fields.Many2one('bible.game.player', string='Joueur', required=True, ondelete='cascade')
    trophy_id = fields.Many2one('bible.game.trophy', string='Trophée', required=True, ondelete='cascade')
    session_id = fields.Many2one('bible.game.session', string='Session', ondelete='set null')
    date_earned = fields.Datetime(string='Date d\'obtention', default=fields.Datetime.now)
    points_earned = fields.Integer(string='Points obtenus')

    _sql_constraints = [
        ('player_trophy_session_unique', 'UNIQUE(player_id, trophy_id, session_id)',
         'Ce joueur a déjà obtenu ce trophée pour cette session!'),
    ]
