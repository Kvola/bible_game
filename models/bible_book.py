# -*- coding: utf-8 -*-

from odoo import models, fields, api, _
from odoo.exceptions import ValidationError


class BibleBook(models.Model):
    _name = 'bible.book'
    _description = 'Livre Biblique'
    _order = 'sequence, id'

    name = fields.Char(string='Nom du livre', required=True, index=True, translate=True)
    sequence = fields.Integer(string='Numéro du livre', required=True, index=True)
    testament = fields.Selection([
        ('old', 'Ancien Testament'),
        ('new', 'Nouveau Testament'),
    ], string='Testament', compute='_compute_testament', store=True, index=True)
    abbreviation = fields.Char(string='Abréviation', size=10, help="Ex: Gen, Ex, Lev...")
    verse_ids = fields.One2many('bible.verse', 'book_id', string='Versets')
    verse_count = fields.Integer(string='Nombre de versets', compute='_compute_verse_count', store=True)
    chapter_count = fields.Integer(string='Nombre de chapitres', compute='_compute_chapter_count', store=True)
    active = fields.Boolean(default=True)
    color = fields.Integer(string='Couleur', default=0)

    _sql_constraints = [
        ('sequence_unique', 'UNIQUE(sequence)', 'Le numéro du livre doit être unique!'),
        ('name_unique', 'UNIQUE(name)', 'Le nom du livre doit être unique!'),
        ('sequence_positive', 'CHECK(sequence > 0)', 'Le numéro du livre doit être positif!'),
    ]

    @api.constrains('sequence')
    def _check_sequence(self):
        for book in self:
            if book.sequence < 1 or book.sequence > 66:
                raise ValidationError(_("Le numéro du livre doit être compris entre 1 et 66."))

    @api.constrains('name')
    def _check_name(self):
        for book in self:
            if book.name and len(book.name.strip()) < 2:
                raise ValidationError(_("Le nom du livre doit contenir au moins 2 caractères."))

    @api.depends('sequence')
    def _compute_testament(self):
        for book in self:
            # Les 39 premiers livres sont l'Ancien Testament
            book.testament = 'old' if book.sequence <= 39 else 'new'

    @api.depends('verse_ids')
    def _compute_verse_count(self):
        for book in self:
            book.verse_count = len(book.verse_ids)

    @api.depends('verse_ids', 'verse_ids.chapter')
    def _compute_chapter_count(self):
        for book in self:
            if book.verse_ids:
                book.chapter_count = len(set(book.verse_ids.mapped('chapter')))
            else:
                book.chapter_count = 0

    @api.model
    def name_search(self, name='', args=None, operator='ilike', limit=100):
        """Recherche améliorée par nom ou numéro"""
        args = args or []
        domain = []
        if name:
            if name.isdigit():
                domain = [('sequence', '=', int(name))]
            else:
                domain = ['|', ('name', operator, name), ('abbreviation', operator, name)]
        return self.search(domain + args, limit=limit).name_get()

    def name_get(self):
        result = []
        for book in self:
            if self.env.context.get('show_sequence', True):
                result.append((book.id, f"{book.sequence}. {book.name}"))
            else:
                result.append((book.id, book.name))
        return result

    def action_view_verses(self):
        """Ouvrir la liste des versets de ce livre"""
        self.ensure_one()
        return {
            'type': 'ir.actions.act_window',
            'name': _('Versets de %s') % self.name,
            'res_model': 'bible.verse',
            'view_mode': 'tree,form',
            'domain': [('book_id', '=', self.id)],
            'context': {'default_book_id': self.id},
        }
