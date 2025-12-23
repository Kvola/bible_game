# -*- coding: utf-8 -*-

from odoo import models, fields, api, _
from odoo.exceptions import ValidationError
import re
import logging

_logger = logging.getLogger(__name__)


class BibleVerse(models.Model):
    _name = 'bible.verse'
    _description = 'Verset Biblique'
    _order = 'book_id, chapter, verse'
    _rec_name = 'reference'

    book_id = fields.Many2one('bible.book', string='Livre', required=True, ondelete='cascade', index=True)
    book_name = fields.Char(related='book_id.name', string='Nom du livre', store=True)
    testament = fields.Selection(related='book_id.testament', string='Testament', store=True)
    chapter = fields.Integer(string='Chapitre', required=True, index=True)
    verse = fields.Integer(string='Verset', required=True, index=True)
    text = fields.Text(string='Texte du verset', required=True)
    text_clean = fields.Text(string='Texte nettoyé', compute='_compute_text_clean', store=True)
    reference = fields.Char(string='Référence', compute='_compute_reference', store=True, index=True)
    word_count = fields.Integer(string='Nombre de mots', compute='_compute_word_count', store=True)
    active = fields.Boolean(default=True)

    # Pour les sessions de jeu
    session_ids = fields.Many2many(
        'bible.game.session',
        'bible_game_session_verse_rel',
        'verse_id',
        'session_id',
        string='Sessions de jeu'
    )
    
    # Statistiques de jeu
    times_shown = fields.Integer(string='Fois affiché', default=0, readonly=True)
    times_correct = fields.Integer(string='Fois deviné correctement', default=0, readonly=True)
    difficulty_rating = fields.Float(string='Taux de difficulté', compute='_compute_difficulty_rating', store=True)

    _sql_constraints = [
        ('verse_unique', 'UNIQUE(book_id, chapter, verse)', 
         'Ce verset existe déjà pour ce livre et chapitre!'),
        ('chapter_positive', 'CHECK(chapter > 0)', 'Le chapitre doit être positif!'),
        ('verse_positive', 'CHECK(verse > 0)', 'Le verset doit être positif!'),
    ]

    @api.constrains('chapter')
    def _check_chapter(self):
        for rec in self:
            if rec.chapter < 1 or rec.chapter > 150:  # Psaumes a 150 chapitres
                raise ValidationError(_("Le numéro de chapitre doit être compris entre 1 et 150."))

    @api.constrains('verse')
    def _check_verse(self):
        for rec in self:
            if rec.verse < 1 or rec.verse > 176:  # Psaume 119 a 176 versets
                raise ValidationError(_("Le numéro de verset doit être compris entre 1 et 176."))

    @api.constrains('text')
    def _check_text(self):
        for rec in self:
            if rec.text and len(rec.text.strip()) < 5:
                raise ValidationError(_("Le texte du verset semble trop court."))

    @api.depends('book_id', 'book_id.name', 'chapter', 'verse')
    def _compute_reference(self):
        for rec in self:
            if rec.book_id and rec.chapter and rec.verse:
                rec.reference = f"{rec.book_id.name} {rec.chapter}:{rec.verse}"
            else:
                rec.reference = ""

    @api.depends('text')
    def _compute_text_clean(self):
        for rec in self:
            if rec.text:
                # Nettoyer les caractères spéciaux
                text = rec.text
                text = text.replace('¶', '').strip()
                text = re.sub(r'\s+', ' ', text)  # Normaliser les espaces
                rec.text_clean = text
            else:
                rec.text_clean = ""

    @api.depends('text')
    def _compute_word_count(self):
        for rec in self:
            if rec.text:
                words = rec.text.split()
                rec.word_count = len(words)
            else:
                rec.word_count = 0

    @api.depends('times_shown', 'times_correct')
    def _compute_difficulty_rating(self):
        for rec in self:
            if rec.times_shown > 0:
                rec.difficulty_rating = (1 - (rec.times_correct / rec.times_shown)) * 100
            else:
                rec.difficulty_rating = 50  # Difficulté moyenne par défaut

    def get_display_text(self):
        """Retourne le texte nettoyé pour l'affichage"""
        self.ensure_one()
        return self.text_clean or self.text or ''

    def increment_stats(self, is_correct=False):
        """Incrémenter les statistiques du verset"""
        self.ensure_one()
        vals = {'times_shown': self.times_shown + 1}
        if is_correct:
            vals['times_correct'] = self.times_correct + 1
        self.sudo().write(vals)

    @api.model
    def get_random_verse(self, book_ids=None, chapter_range=None, testament=None, limit=1):
        """Retourne un ou plusieurs versets aléatoires selon les filtres"""
        domain = [('active', '=', True)]
        
        if book_ids:
            domain.append(('book_id', 'in', book_ids))
        
        if chapter_range and len(chapter_range) == 2:
            domain.append(('chapter', '>=', chapter_range[0]))
            domain.append(('chapter', '<=', chapter_range[1]))
        
        if testament in ('old', 'new'):
            domain.append(('testament', '=', testament))
        
        # Récupérer les IDs et en choisir aléatoirement
        verse_ids = self.search(domain).ids
        if verse_ids:
            import random
            selected_ids = random.sample(verse_ids, min(limit, len(verse_ids)))
            return self.browse(selected_ids)
        return self.browse()

    @api.model
    def search_by_reference(self, reference):
        """Rechercher un verset par sa référence (ex: 'Jean 3:16')"""
        if not reference:
            return self.browse()
        
        # Parser la référence
        pattern = r'^(.+?)\s+(\d+):(\d+)$'
        match = re.match(pattern, reference.strip())
        
        if match:
            book_name = match.group(1)
            chapter = int(match.group(2))
            verse = int(match.group(3))
            
            return self.search([
                ('book_id.name', 'ilike', book_name),
                ('chapter', '=', chapter),
                ('verse', '=', verse),
            ], limit=1)
        
        return self.browse()
