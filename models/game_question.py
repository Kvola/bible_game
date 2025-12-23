# -*- coding: utf-8 -*-

from odoo import models, fields, api, _
from odoo.exceptions import UserError, ValidationError
import random
import logging

_logger = logging.getLogger(__name__)


class GameQuestion(models.Model):
    _name = 'bible.game.question'
    _description = 'Question de jeu'
    _order = 'session_id, sequence'

    session_id = fields.Many2one('bible.game.session', string='Session', required=True, ondelete='cascade', index=True)
    verse_id = fields.Many2one('bible.verse', string='Verset', required=True, ondelete='cascade')
    sequence = fields.Integer(string='Numéro de question', default=1, index=True)
    
    # Réponses attendues (pour vérification)
    correct_book_id = fields.Many2one('bible.book', related='verse_id.book_id', store=True)
    correct_chapter = fields.Integer(related='verse_id.chapter', store=True)
    correct_verse = fields.Integer(related='verse_id.verse', store=True)
    correct_reference = fields.Char(related='verse_id.reference', store=True)
    
    # Difficulté de la session
    difficulty_code = fields.Selection(related='session_id.difficulty_id.code', store=True)
    
    # État
    is_answered = fields.Boolean(string='Répondu', default=False, index=True)
    
    # Réponses des joueurs
    answer_ids = fields.One2many('bible.game.answer', 'question_id', string='Réponses')
    answer_count = fields.Integer(string='Nombre de réponses', compute='_compute_answer_count', store=True)
    correct_answer_count = fields.Integer(string='Bonnes réponses', compute='_compute_answer_count', store=True)
    
    # Timestamps
    shown_at = fields.Datetime(string='Affichée à')
    answered_at = fields.Datetime(string='Répondue à')
    time_taken = fields.Integer(string='Temps pris (sec)', compute='_compute_time_taken', store=True)

    _sql_constraints = [
        ('sequence_positive', 'CHECK(sequence > 0)', 'Le numéro de question doit être positif!'),
    ]

    @api.constrains('sequence')
    def _check_sequence(self):
        for question in self:
            if question.sequence < 1:
                raise ValidationError(_("Le numéro de question doit être positif."))

    @api.depends('answer_ids', 'answer_ids.is_correct')
    def _compute_answer_count(self):
        for question in self:
            question.answer_count = len(question.answer_ids)
            question.correct_answer_count = len(question.answer_ids.filtered('is_correct'))

    @api.depends('shown_at', 'answered_at')
    def _compute_time_taken(self):
        for question in self:
            if question.shown_at and question.answered_at:
                question.time_taken = int((question.answered_at - question.shown_at).total_seconds())
            else:
                question.time_taken = 0

    def get_question_data(self):
        """Obtenir les données de la question pour le frontend"""
        self.ensure_one()
        
        # Marquer comme affichée
        if not self.shown_at:
            self.shown_at = fields.Datetime.now()
        
        difficulty = self.session_id.difficulty_id.code if self.session_id.difficulty_id else 'easy'
        
        # Construire les choix selon la difficulté
        choices = self._generate_choices(difficulty)
        
        return {
            'id': self.id,
            'sequence': self.sequence,
            'total': len(self.session_id.question_ids),
            'verse_text': self.verse_id.get_display_text(),
            'difficulty': difficulty,
            'is_answered': self.is_answered,
            'time_limit': self.session_id.time_per_question,
            'points_correct': self.session_id.points_correct,
            'points_partial': self.session_id.points_partial,
            'choices': choices,
            # Ne pas envoyer les réponses correctes au frontend
        }

    def _generate_choices(self, difficulty):
        """Générer les choix de réponse selon la difficulté.
        
        IMPORTANT: Les choix sont limités aux livres/chapitres configurés
        dans la session pour garantir la cohérence du jeu.
        """
        session = self.session_id
        
        try:
            # Obtenir les livres disponibles selon la configuration de la session
            available_books = session._get_available_books()
            
            if difficulty == 'easy':
                # 4 choix de livres parmi ceux configurés dans la session
                correct_book = self.correct_book_id
                if not correct_book:
                    _logger.warning("Question %s n'a pas de livre correct défini", self.id)
                    return {'type': 'error', 'message': 'Livre non défini'}
                
                # Filtrer pour exclure le livre correct
                other_books = available_books.filtered(lambda b: b.id != correct_book.id)
                
                # S'assurer d'avoir assez de choix
                num_wrong = min(3, len(other_books))
                if num_wrong == 0:
                    # Pas assez de livres alternatifs dans la session
                    _logger.warning("Session %s: pas assez de livres pour les choix multiples", session.code)
                    return {'type': 'book', 'options': [{'id': correct_book.id, 'name': correct_book.name}]}
                
                wrong_choices = random.sample(list(other_books), num_wrong)
                
                choices = [{'id': correct_book.id, 'name': correct_book.name}]
                choices.extend([{'id': b.id, 'name': b.name} for b in wrong_choices])
                random.shuffle(choices)
                
                return {'type': 'book', 'options': choices}
            
            elif difficulty == 'medium':
                # Choix livre + chapitre (limités à la session)
                max_chapter = session._get_max_chapter_for_session()
                return {
                    'type': 'book_chapter',
                    'books': [{'id': b.id, 'name': b.name} for b in available_books],
                    'max_chapter': max_chapter,
                }
            
            else:  # hard
                # Choix livre + chapitre + verset (limités à la session)
                max_chapter = session._get_max_chapter_for_session()
                max_verse = session._get_max_verse_for_session()
                return {
                    'type': 'book_chapter_verse',
                    'books': [{'id': b.id, 'name': b.name} for b in available_books],
                    'max_chapter': max_chapter,
                    'max_verse': max_verse,
                }
        except Exception as e:
            _logger.error("Erreur lors de la génération des choix: %s", str(e))
            return {'type': 'error', 'message': str(e)}

    def check_answer(self, player_id, answer_data, team_id=None):
        """Vérifier la réponse d'un joueur"""
        self.ensure_one()
        
        if not player_id:
            raise UserError(_("ID du joueur requis."))
        
        difficulty = self.session_id.difficulty_id.code if self.session_id.difficulty_id else 'easy'
        
        is_correct = False
        is_partial = False
        points = 0
        
        # Validation des données de réponse
        book_id = answer_data.get('book_id')
        chapter = int(answer_data.get('chapter', 0)) if answer_data.get('chapter') else 0
        verse = int(answer_data.get('verse', 0)) if answer_data.get('verse') else 0
        
        book_correct = book_id == self.correct_book_id.id
        chapter_correct = chapter == self.correct_chapter
        verse_correct = verse == self.correct_verse
        
        if difficulty == 'easy':
            is_correct = book_correct
        elif difficulty == 'medium':
            is_correct = book_correct and chapter_correct
            is_partial = book_correct and not chapter_correct
        else:  # hard
            is_correct = book_correct and chapter_correct and verse_correct
            is_partial = book_correct and (not chapter_correct or not verse_correct)
        
        # Calculer les points
        if is_correct:
            points = self.session_id.points_correct
        elif is_partial:
            points = self.session_id.points_partial
        
        # Vérifier si le joueur a déjà répondu
        existing_answer = self.env['bible.game.answer'].search([
            ('question_id', '=', self.id),
            ('player_id', '=', player_id)
        ], limit=1)
        
        if existing_answer:
            _logger.warning("Le joueur %s a déjà répondu à la question %s", player_id, self.id)
            return {
                'error': True,
                'message': _("Vous avez déjà répondu à cette question."),
                'previous_answer': existing_answer.get_answer_summary()
            }
        
        # Créer l'enregistrement de réponse
        answer = self.env['bible.game.answer'].create({
            'question_id': self.id,
            'player_id': player_id,
            'team_session_id': team_id,
            'book_id': book_id,
            'chapter': chapter,
            'verse': verse,
            'is_correct': is_correct,
            'is_partial': is_partial,
            'points_earned': points,
        })
        
        # Mettre à jour les statistiques du verset
        self.verse_id.increment_stats(is_correct)
        
        # Mettre à jour le score de l'équipe si en mode équipe
        if team_id:
            session_team = self.env['bible.game.session.team'].browse(team_id)
            if session_team.exists():
                session_team.add_points(points)
        
        # Mettre à jour la série du joueur
        player = self.env['bible.game.player'].browse(player_id)
        if player.exists():
            player.update_streak(is_correct)
        
        self.is_answered = True
        self.answered_at = fields.Datetime.now()
        
        return {
            'is_correct': is_correct,
            'is_partial': is_partial,
            'points_earned': points,
            'answer_id': answer.id,
            'correct_answer': {
                'book': self.correct_book_id.name,
                'book_id': self.correct_book_id.id,
                'chapter': self.correct_chapter,
                'verse': self.correct_verse,
                'reference': self.verse_id.reference,
            }
        }

    def reveal_answer(self):
        """Révéler la réponse correcte"""
        self.ensure_one()
        return {
            'book': self.correct_book_id.name,
            'book_id': self.correct_book_id.id,
            'chapter': self.correct_chapter,
            'verse': self.correct_verse,
            'reference': self.verse_id.reference,
            'full_text': self.verse_id.text,
        }

    def skip_question(self):
        """Passer une question sans répondre"""
        self.ensure_one()
        self.is_answered = True
        self.answered_at = fields.Datetime.now()
        return self.reveal_answer()
