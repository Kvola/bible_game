# -*- coding: utf-8 -*-

from odoo import models, fields, api


class GameConfig(models.TransientModel):
    _name = 'bible.game.config'
    _description = 'Configuration du jeu'

    name = fields.Char(string='Nom de la configuration')
    
    # Points par défaut
    default_points_correct = fields.Integer(string='Points par défaut (bonne réponse)', default=10)
    default_points_partial = fields.Integer(string='Points par défaut (partiel)', default=5)
    default_time_per_question = fields.Integer(string='Temps par défaut (sec)', default=60)
    
    # Trophées
    bronze_threshold = fields.Integer(string='Seuil Bronze', default=50)
    silver_threshold = fields.Integer(string='Seuil Argent', default=100)
    gold_threshold = fields.Integer(string='Seuil Or', default=200)
    platinum_threshold = fields.Integer(string='Seuil Platine', default=500)

    @api.model
    def get_default_config(self):
        """Obtenir la configuration par défaut depuis les paramètres système"""
        ICP = self.env['ir.config_parameter'].sudo()
        return {
            'default_points_correct': int(ICP.get_param('bible_game.default_points_correct', 10)),
            'default_points_partial': int(ICP.get_param('bible_game.default_points_partial', 5)),
            'default_time_per_question': int(ICP.get_param('bible_game.default_time_per_question', 60)),
            'bronze_threshold': int(ICP.get_param('bible_game.bronze_threshold', 50)),
            'silver_threshold': int(ICP.get_param('bible_game.silver_threshold', 100)),
            'gold_threshold': int(ICP.get_param('bible_game.gold_threshold', 200)),
            'platinum_threshold': int(ICP.get_param('bible_game.platinum_threshold', 500)),
        }

    def action_save_config(self):
        """Sauvegarder la configuration"""
        self.ensure_one()
        ICP = self.env['ir.config_parameter'].sudo()
        ICP.set_param('bible_game.default_points_correct', self.default_points_correct)
        ICP.set_param('bible_game.default_points_partial', self.default_points_partial)
        ICP.set_param('bible_game.default_time_per_question', self.default_time_per_question)
        ICP.set_param('bible_game.bronze_threshold', self.bronze_threshold)
        ICP.set_param('bible_game.silver_threshold', self.silver_threshold)
        ICP.set_param('bible_game.gold_threshold', self.gold_threshold)
        ICP.set_param('bible_game.platinum_threshold', self.platinum_threshold)
        
        # Mettre à jour les trophées existants
        Trophy = self.env['bible.game.trophy'].sudo()
        Trophy.search([('code', '=', 'bronze')]).write({'min_points': self.bronze_threshold})
        Trophy.search([('code', '=', 'silver')]).write({'min_points': self.silver_threshold})
        Trophy.search([('code', '=', 'gold')]).write({'min_points': self.gold_threshold})
        Trophy.search([('code', '=', 'platinum')]).write({'min_points': self.platinum_threshold})
        
        return {'type': 'ir.actions.act_window_close'}


class ResConfigSettings(models.TransientModel):
    _inherit = 'res.config.settings'

    bible_game_default_points = fields.Integer(
        string='Points par défaut',
        config_parameter='bible_game.default_points_correct',
        default=10
    )
    bible_game_default_time = fields.Integer(
        string='Temps par question (sec)',
        config_parameter='bible_game.default_time_per_question',
        default=60
    )
