# -*- coding: utf-8 -*-

from odoo import models, fields


class GameDifficulty(models.Model):
    _name = 'bible.game.difficulty'
    _description = 'Niveau de difficulté'
    _order = 'sequence'

    name = fields.Char(string='Nom', required=True, translate=True)
    code = fields.Selection([
        ('easy', 'Facile - Deviner le livre'),
        ('medium', 'Moyen - Deviner le livre et chapitre'),
        ('hard', 'Difficile - Deviner le livre, chapitre et verset'),
    ], string='Code', required=True)
    sequence = fields.Integer(string='Séquence', default=10)
    description = fields.Text(string='Description', translate=True)
    points_multiplier = fields.Float(string='Multiplicateur de points', default=1.0)
    time_per_question = fields.Integer(string='Temps par question (secondes)', default=60)
    active = fields.Boolean(default=True)

    # Points attribués selon la difficulté
    points_correct = fields.Integer(string='Points bonne réponse', default=10)
    points_partial = fields.Integer(string='Points réponse partielle', default=5)
    points_wrong = fields.Integer(string='Points mauvaise réponse', default=0)

    _sql_constraints = [
        ('code_unique', 'UNIQUE(code)', 'Le code de difficulté doit être unique!'),
    ]
