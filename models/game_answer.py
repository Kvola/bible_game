# -*- coding: utf-8 -*-

from odoo import models, fields, api, _
from odoo.exceptions import ValidationError


class GameAnswer(models.Model):
    _name = 'bible.game.answer'
    _description = 'Réponse du joueur'
    _order = 'create_date desc'

    question_id = fields.Many2one('bible.game.question', string='Question', ondelete='cascade', index=True)
    player_id = fields.Many2one('bible.game.player', string='Joueur', required=True, ondelete='cascade', index=True)
    team_session_id = fields.Many2one('bible.game.session.team', string='Équipe (session)', ondelete='set null')
    is_offline = fields.Boolean(string='Réponse hors ligne', default=False, index=True)
    offline_id = fields.Char(string='ID hors ligne', index=True)
    
    # Réponse donnée
    book_id = fields.Many2one('bible.book', string='Livre répondu')
    chapter = fields.Integer(string='Chapitre répondu', default=0)
    verse = fields.Integer(string='Verset répondu', default=0)
    answer_reference = fields.Char(string='Réponse donnée', compute='_compute_answer_reference', store=True)
    
    # Résultat
    is_correct = fields.Boolean(string='Correct', default=False, index=True)
    is_partial = fields.Boolean(string='Partiellement correct', default=False)
    points_earned = fields.Integer(string='Points gagnés', default=0)
    
    # Timing
    response_time = fields.Float(string='Temps de réponse (sec)', default=0)
    
    # Référence à la session
    session_id = fields.Many2one('bible.game.session', related='question_id.session_id', store=True, index=True)
    
    # Infos additionnelles pour analytics
    difficulty_code = fields.Selection(related='session_id.difficulty_id.code', store=True)
    correct_book_id = fields.Many2one(related='question_id.correct_book_id', store=True)
    correct_reference = fields.Char(related='question_id.correct_reference', store=True)
    
    # Champ pour stocker le code de difficulté hors ligne quand question_id est vide
    offline_difficulty = fields.Char(string='Difficulté hors ligne')

    _sql_constraints = [
        ('player_question_unique', 'UNIQUE(player_id, question_id)', 
         'Un joueur ne peut répondre qu\'une seule fois à chaque question!'),
        ('offline_unique', 'UNIQUE(player_id, offline_id)',
         'Ce score hors ligne a déjà été synchronisé!'),
    ]

    @api.constrains('response_time')
    def _check_response_time(self):
        for answer in self:
            if answer.response_time < 0:
                raise ValidationError(_("Le temps de réponse ne peut pas être négatif."))

    @api.depends('book_id', 'chapter', 'verse')
    def _compute_answer_reference(self):
        for answer in self:
            if answer.book_id:
                if answer.chapter and answer.verse:
                    answer.answer_reference = f"{answer.book_id.name} {answer.chapter}:{answer.verse}"
                elif answer.chapter:
                    answer.answer_reference = f"{answer.book_id.name} {answer.chapter}"
                else:
                    answer.answer_reference = answer.book_id.name
            else:
                answer.answer_reference = _("Pas de réponse")

    def get_answer_summary(self):
        """Obtenir un résumé de la réponse"""
        self.ensure_one()
        return {
            'id': self.id,
            'player': self.player_id.name,
            'player_id': self.player_id.id,
            'answer': self.answer_reference,
            'correct_answer': self.correct_reference,
            'is_correct': self.is_correct,
            'is_partial': self.is_partial,
            'points': self.points_earned,
            'time': self.response_time,
            'team': self.team_session_id.team_id.name if self.team_session_id else None,
        }

    @api.model
    def get_session_stats(self, session_id):
        """Obtenir les statistiques pour une session"""
        answers = self.search([('session_id', '=', session_id)])
        
        if not answers:
            return {
                'total_answers': 0,
                'correct': 0,
                'partial': 0,
                'wrong': 0,
                'accuracy': 0,
                'avg_time': 0,
            }
        
        total = len(answers)
        correct = len(answers.filtered('is_correct'))
        partial = len(answers.filtered(lambda a: a.is_partial and not a.is_correct))
        wrong = total - correct - partial
        
        response_times = answers.filtered(lambda a: a.response_time > 0).mapped('response_time')
        avg_time = sum(response_times) / len(response_times) if response_times else 0
        
        return {
            'total_answers': total,
            'correct': correct,
            'partial': partial,
            'wrong': wrong,
            'accuracy': (correct / total * 100) if total > 0 else 0,
            'avg_time': round(avg_time, 2),
        }

    @api.model
    def get_player_ranking(self, session_id):
        """Obtenir le classement des joueurs pour une session"""
        answers = self.search([('session_id', '=', session_id)])
        
        player_stats = {}
        for answer in answers:
            pid = answer.player_id.id
            if pid not in player_stats:
                player_stats[pid] = {
                    'player_id': pid,
                    'player_name': answer.player_id.name,
                    'score': 0,
                    'correct': 0,
                    'partial': 0,
                    'wrong': 0,
                    'total': 0,
                    'avg_time': 0,
                    'times': [],
                }
            
            player_stats[pid]['score'] += answer.points_earned
            player_stats[pid]['total'] += 1
            
            if answer.is_correct:
                player_stats[pid]['correct'] += 1
            elif answer.is_partial:
                player_stats[pid]['partial'] += 1
            else:
                player_stats[pid]['wrong'] += 1
            
            if answer.response_time > 0:
                player_stats[pid]['times'].append(answer.response_time)
        
        # Calculer les moyennes
        for pid, stats in player_stats.items():
            if stats['times']:
                stats['avg_time'] = round(sum(stats['times']) / len(stats['times']), 2)
            del stats['times']
        
        # Trier par score
        return sorted(player_stats.values(), key=lambda x: (-x['score'], x['avg_time']))
