# -*- coding: utf-8 -*-
"""
Modèle pour les tokens d'authentification des joueurs
"""

from odoo import models, fields, api
from datetime import datetime, timedelta


class PlayerToken(models.Model):
    _name = 'bible.game.player.token'
    _description = 'Token d\'authentification joueur'
    _order = 'create_date desc'

    player_id = fields.Many2one(
        'bible.game.player',
        string='Joueur',
        required=True,
        ondelete='cascade',
        index=True
    )
    token_hash = fields.Char(
        string='Hash du token',
        required=True,
        index=True
    )
    device_id = fields.Char(
        string='ID de l\'appareil',
        index=True
    )
    device_name = fields.Char(string='Nom de l\'appareil')
    ip_address = fields.Char(string='Adresse IP')
    
    expires_at = fields.Datetime(
        string='Expire le',
        required=True,
        index=True
    )
    is_active = fields.Boolean(
        string='Actif',
        default=True,
        index=True
    )
    last_used = fields.Datetime(
        string='Dernière utilisation',
        default=fields.Datetime.now
    )
    
    @api.model
    def cleanup_expired_tokens(self):
        """Nettoyer les tokens expirés (à appeler via cron)"""
        expired = self.search([
            '|',
            ('expires_at', '<', fields.Datetime.now()),
            ('is_active', '=', False)
        ])
        count = len(expired)
        expired.unlink()
        return count
    
    def revoke(self):
        """Révoquer le token"""
        self.write({'is_active': False})
