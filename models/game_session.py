# -*- coding: utf-8 -*-

from odoo import models, fields, api, _
from odoo.exceptions import UserError, ValidationError
import random
import logging

_logger = logging.getLogger(__name__)


class GameSession(models.Model):
    _name = 'bible.game.session'
    _description = 'Session de jeu'
    _inherit = ['mail.thread', 'mail.activity.mixin']
    _order = 'create_date desc'

    name = fields.Char(string='Nom de la session', required=True, tracking=True)
    code = fields.Char(string='Code d\'accès', readonly=True, copy=False, index=True)
    state = fields.Selection([
        ('draft', 'Brouillon'),
        ('ready', 'Prête'),
        ('running', 'En cours'),
        ('paused', 'En pause'),
        ('finished', 'Terminée'),
        ('cancelled', 'Annulée'),
    ], string='État', default='draft', tracking=True, index=True)
    
    # Configuration
    difficulty_id = fields.Many2one('bible.game.difficulty', string='Difficulté', required=True,
                                     domain=[('active', '=', True)])
    game_mode = fields.Selection([
        ('solo', 'Solo'),
        ('team', 'Équipe'),
    ], string='Mode de jeu', default='solo', required=True)
    
    # Temps
    time_per_question = fields.Integer(
        string='Temps par question (sec)',
        related='difficulty_id.time_per_question',
        readonly=False,
        store=True
    )
    total_time_limit = fields.Integer(string='Durée totale (min)', default=0, 
                                       help="0 = illimité")
    
    # Questions
    question_count = fields.Integer(string='Nombre de questions', default=10)
    question_ids = fields.One2many('bible.game.question', 'session_id', string='Questions')
    current_question_index = fields.Integer(string='Question actuelle', default=0)
    questions_generated = fields.Integer(string='Questions générées', compute='_compute_questions_generated', store=True)
    
    # Versets sélectionnés (filtrage)
    verse_ids = fields.Many2many(
        'bible.verse',
        'bible_game_session_verse_rel',
        'session_id',
        'verse_id',
        string='Versets disponibles'
    )
    book_ids = fields.Many2many(
        'bible.book',
        'bible_game_session_book_rel',
        'session_id',
        'book_id',
        string='Livres à inclure'
    )
    testament_filter = fields.Selection([
        ('all', 'Toute la Bible'),
        ('old', 'Ancien Testament'),
        ('new', 'Nouveau Testament'),
    ], string='Testament', default='all')
    chapter_from = fields.Integer(string='Chapitre de', default=1)
    chapter_to = fields.Integer(string='Chapitre à', default=150)
    
    # Points
    points_to_win = fields.Integer(string='Points pour gagner', default=100)
    points_correct = fields.Integer(string='Points par bonne réponse', 
                                     related='difficulty_id.points_correct', readonly=False, store=True)
    points_partial = fields.Integer(string='Points par réponse partielle',
                                     related='difficulty_id.points_partial', readonly=False, store=True)
    
    # Équipes (mode équipe)
    session_team_ids = fields.One2many('bible.game.session.team', 'session_id', string='Équipes')
    
    # Joueurs (mode solo)
    player_ids = fields.Many2many(
        'bible.game.player',
        'bible_game_session_player_rel',
        'session_id',
        'player_id',
        string='Joueurs'
    )
    
    # Timing
    start_time = fields.Datetime(string='Heure de début')
    end_time = fields.Datetime(string='Heure de fin')
    pause_time = fields.Datetime(string='Mis en pause à')
    total_pause_duration = fields.Integer(string='Durée totale des pauses (sec)', default=0)
    duration_display = fields.Char(string='Durée', compute='_compute_duration_display')
    
    # Créateur
    created_by_id = fields.Many2one('res.users', string='Créé par', 
                                     default=lambda self: self.env.user, readonly=True)
    
    # Statistiques
    total_answers = fields.Integer(string='Réponses totales', compute='_compute_stats', store=True)
    correct_answers = fields.Integer(string='Bonnes réponses', compute='_compute_stats', store=True)
    accuracy_rate = fields.Float(string='Taux de réussite (%)', compute='_compute_stats', store=True)
    progress_percent = fields.Float(string='Progression (%)', compute='_compute_progress')
    
    # Configuration sonore
    sound_enabled = fields.Boolean(string='Sons activés', default=True)
    
    # Versets disponibles (computed)
    available_verse_count = fields.Integer(string='Versets disponibles', compute='_compute_available_verse_count')

    _sql_constraints = [
        ('code_unique', 'UNIQUE(code)', 'Le code de session doit être unique!'),
        ('question_count_positive', 'CHECK(question_count > 0)', 'Le nombre de questions doit être positif!'),
        ('chapter_range_valid', 'CHECK(chapter_from <= chapter_to)', 'La plage de chapitres est invalide!'),
    ]

    # ==================== Contraintes ====================
    
    @api.constrains('question_count')
    def _check_question_count(self):
        for session in self:
            if session.question_count < 1:
                raise ValidationError(_("Le nombre de questions doit être au moins 1."))
            if session.question_count > 500:
                raise ValidationError(_("Le nombre de questions ne peut pas dépasser 500."))
    
    @api.constrains('chapter_from', 'chapter_to')
    def _check_chapter_range(self):
        for session in self:
            if session.chapter_from < 1:
                raise ValidationError(_("Le chapitre de départ doit être au moins 1."))
            if session.chapter_to < session.chapter_from:
                raise ValidationError(_("Le chapitre de fin doit être supérieur ou égal au chapitre de début."))
    
    @api.constrains('time_per_question')
    def _check_time_per_question(self):
        for session in self:
            if session.time_per_question < 5:
                raise ValidationError(_("Le temps par question doit être d'au moins 5 secondes."))
            if session.time_per_question > 600:
                raise ValidationError(_("Le temps par question ne peut pas dépasser 10 minutes."))

    @api.constrains('game_mode', 'session_team_ids')
    def _check_team_mode(self):
        for session in self:
            if session.game_mode == 'team' and session.state == 'ready':
                if len(session.session_team_ids) < 2:
                    raise ValidationError(_("Le mode équipe nécessite au moins 2 équipes."))

    # ==================== Onchange ====================
    
    @api.onchange('difficulty_id')
    def _onchange_difficulty_id(self):
        if self.difficulty_id:
            self.time_per_question = self.difficulty_id.time_per_question
            self.points_correct = self.difficulty_id.points_correct
            self.points_partial = self.difficulty_id.points_partial

    @api.onchange('game_mode')
    def _onchange_game_mode(self):
        """Réinitialiser équipes/joueurs au changement de mode"""
        if self.game_mode == 'solo':
            self.session_team_ids = [(5, 0, 0)]  # Supprimer toutes les équipes
        else:
            self.player_ids = [(5, 0, 0)]  # Supprimer tous les joueurs solo

    @api.onchange('testament_filter', 'book_ids', 'chapter_from', 'chapter_to')
    def _onchange_filters(self):
        """Mettre à jour le compteur de versets disponibles"""
        self._compute_available_verse_count()

    # ==================== Computed ====================

    @api.depends('question_ids')
    def _compute_questions_generated(self):
        for session in self:
            session.questions_generated = len(session.question_ids)

    @api.depends('question_ids', 'question_ids.answer_ids', 'question_ids.answer_ids.is_correct')
    def _compute_stats(self):
        for session in self:
            answers = session.question_ids.mapped('answer_ids')
            session.total_answers = len(answers)
            session.correct_answers = len(answers.filtered('is_correct'))
            session.accuracy_rate = (session.correct_answers / session.total_answers * 100) if session.total_answers > 0 else 0

    @api.depends('current_question_index', 'question_ids')
    def _compute_progress(self):
        for session in self:
            total = len(session.question_ids)
            if total > 0:
                session.progress_percent = (session.current_question_index / total) * 100
            else:
                session.progress_percent = 0

    @api.depends('start_time', 'end_time', 'total_pause_duration')
    def _compute_duration_display(self):
        for session in self:
            if session.start_time and session.end_time:
                duration = (session.end_time - session.start_time).total_seconds()
                duration -= session.total_pause_duration
                minutes = int(duration // 60)
                seconds = int(duration % 60)
                session.duration_display = f"{minutes}m {seconds}s"
            else:
                session.duration_display = "-"

    def _compute_available_verse_count(self):
        for session in self:
            verses = session._get_available_verses()
            session.available_verse_count = len(verses)

    # ==================== CRUD ====================

    @api.model_create_multi
    def create(self, vals_list):
        for vals in vals_list:
            if not vals.get('code'):
                vals['code'] = self._generate_code()
        records = super().create(vals_list)
        return records

    def write(self, vals):
        # Empêcher modification si session en cours
        for session in self:
            if session.state == 'running' and 'state' not in vals:
                protected_fields = {'difficulty_id', 'game_mode', 'question_count', 'time_per_question'}
                if any(f in vals for f in protected_fields):
                    raise UserError(_("Impossible de modifier la configuration pendant qu'une session est en cours."))
        return super().write(vals)

    def unlink(self):
        for session in self:
            if session.state in ('running', 'paused'):
                raise UserError(_("Impossible de supprimer une session en cours. Veuillez d'abord l'annuler."))
        return super().unlink()

    def _generate_code(self):
        """Générer un code unique de 6 caractères"""
        import string
        max_attempts = 100
        for _ in range(max_attempts):
            code = ''.join(random.choices(string.ascii_uppercase + string.digits, k=6))
            if not self.search([('code', '=', code)], limit=1):
                return code
        raise UserError(_("Impossible de générer un code unique. Veuillez réessayer."))

    # ==================== Actions ====================

    def action_prepare(self):
        """Préparer la session (générer les questions)"""
        self.ensure_one()
        if self.state != 'draft':
            raise UserError(_("La session doit être en brouillon pour être préparée."))
        
        # Validation mode équipe
        if self.game_mode == 'team' and len(self.session_team_ids) < 2:
            raise UserError(_("Veuillez ajouter au moins 2 équipes pour le mode équipe."))
        
        # Supprimer les anciennes questions
        self.question_ids.unlink()
        
        # Obtenir les versets disponibles
        verses = self._get_available_verses()
        
        if len(verses) < self.question_count:
            raise UserError(_(
                "Pas assez de versets disponibles (%d) pour %d questions.\n"
                "Suggestions:\n"
                "• Augmentez la plage de chapitres\n"
                "• Sélectionnez plus de livres\n"
                "• Réduisez le nombre de questions\n"
                "• Importez plus de versets bibliques"
            ) % (len(verses), self.question_count))
        
        # Sélectionner aléatoirement les versets
        try:
            selected_verses = random.sample(list(verses), self.question_count)
        except ValueError as e:
            raise UserError(_("Erreur lors de la sélection des versets: %s") % str(e))
        
        # Créer les questions
        Question = self.env['bible.game.question']
        question_vals = []
        for i, verse in enumerate(selected_verses, 1):
            question_vals.append({
                'session_id': self.id,
                'verse_id': verse.id,
                'sequence': i,
            })
        
        Question.create(question_vals)
        
        self.state = 'ready'
        self.message_post(body=_("Session préparée avec %d questions.") % self.question_count)
        
        _logger.info("Session %s préparée avec %d questions", self.code, self.question_count)
        return True

    def _get_available_verses(self):
        """Obtenir les versets disponibles selon les filtres"""
        domain = [('active', '=', True)]
        
        # Filtre par testament
        if self.testament_filter == 'old':
            domain.append(('book_id.testament', '=', 'old'))
        elif self.testament_filter == 'new':
            domain.append(('book_id.testament', '=', 'new'))
        
        # Filtre par livres spécifiques
        if self.book_ids:
            domain.append(('book_id', 'in', self.book_ids.ids))
        
        # Filtre par chapitres
        if self.chapter_from > 1:
            domain.append(('chapter', '>=', self.chapter_from))
        if self.chapter_to < 150:
            domain.append(('chapter', '<=', self.chapter_to))
        
        # Filtre par versets spécifiques
        if self.verse_ids:
            domain.append(('id', 'in', self.verse_ids.ids))
        
        return self.env['bible.verse'].search(domain)

    def _get_available_books(self):
        """Obtenir les livres disponibles selon les filtres de la session"""
        self.ensure_one()
        Book = self.env['bible.book']
        
        # Si des livres spécifiques sont sélectionnés, les utiliser
        if self.book_ids:
            return self.book_ids.sorted('sequence')
        
        # Sinon, filtrer par testament
        domain = [('active', '=', True)]
        if self.testament_filter == 'old':
            domain.append(('testament', '=', 'old'))
        elif self.testament_filter == 'new':
            domain.append(('testament', '=', 'new'))
        
        return Book.search(domain, order='sequence')

    def _get_max_chapter_for_session(self):
        """Obtenir le chapitre maximum basé sur les filtres de la session"""
        self.ensure_one()
        if self.chapter_to and self.chapter_to < 150:
            return self.chapter_to
        # Calculer le max des chapitres des livres disponibles
        books = self._get_available_books()
        if books:
            max_chapter = max(books.mapped('chapter_count') or [150])
            return max_chapter
        return 150

    def _get_max_verse_for_session(self):
        """Obtenir le verset maximum basé sur les versets de la session"""
        self.ensure_one()
        verses = self._get_available_verses()
        if verses:
            max_verse = max(verses.mapped('verse') or [176])
            return max_verse
        return 176

    def action_start(self):
        """Démarrer la session"""
        self.ensure_one()
        if self.state not in ('ready', 'paused'):
            raise UserError(_("La session doit être prête ou en pause pour démarrer."))
        
        # Vérifier qu'il y a des questions
        if not self.question_ids:
            raise UserError(_("Aucune question n'a été générée. Veuillez préparer la session d'abord."))
        
        if self.state == 'paused':
            # Reprendre après pause
            if self.pause_time:
                pause_duration = (fields.Datetime.now() - self.pause_time).total_seconds()
                self.total_pause_duration += int(pause_duration)
            self.pause_time = False
            self.message_post(body=_("Session reprise."))
        else:
            # Premier démarrage
            self.start_time = fields.Datetime.now()
            self.current_question_index = 0
            self.message_post(body=_("Session démarrée."))
        
        self.state = 'running'
        _logger.info("Session %s démarrée", self.code)
        return True

    def action_pause(self):
        """Mettre en pause la session"""
        self.ensure_one()
        if self.state != 'running':
            raise UserError(_("La session doit être en cours pour être mise en pause."))
        
        self.pause_time = fields.Datetime.now()
        self.state = 'paused'
        self.message_post(body=_("Session mise en pause."))
        return True

    def action_resume(self):
        """Reprendre la session"""
        return self.action_start()

    def action_finish(self):
        """Terminer la session"""
        self.ensure_one()
        if self.state not in ('running', 'paused'):
            raise UserError(_("La session doit être en cours ou en pause pour être terminée."))
        
        self.end_time = fields.Datetime.now()
        self.state = 'finished'
        
        # Déterminer le gagnant en mode équipe
        if self.game_mode == 'team' and self.session_team_ids:
            max_score = max(self.session_team_ids.mapped('score'), default=0)
            for team in self.session_team_ids:
                team.is_winner = (team.score == max_score and max_score > 0)
        
        # Attribuer les trophées
        self._award_trophies()
        
        self.message_post(body=_("Session terminée. Taux de réussite: %.1f%%") % self.accuracy_rate)
        _logger.info("Session %s terminée", self.code)
        
        return True

    def action_cancel(self):
        """Annuler la session"""
        self.ensure_one()
        if self.state == 'finished':
            raise UserError(_("Impossible d'annuler une session déjà terminée."))
        
        self.state = 'cancelled'
        self.message_post(body=_("Session annulée."))
        return True

    def action_reset(self):
        """Réinitialiser la session"""
        self.ensure_one()
        if self.state not in ('finished', 'cancelled'):
            raise UserError(_("Seules les sessions terminées ou annulées peuvent être réinitialisées."))
        
        # Supprimer les réponses
        self.question_ids.mapped('answer_ids').unlink()
        
        # Réinitialiser les questions
        for question in self.question_ids:
            question.write({
                'is_answered': False,
                'shown_at': False,
                'answered_at': False,
            })
        
        self.write({
            'current_question_index': 0,
            'start_time': False,
            'end_time': False,
            'pause_time': False,
            'total_pause_duration': 0,
        })
        
        # Réinitialiser scores équipes
        if self.session_team_ids:
            self.session_team_ids.write({'score': 0, 'is_winner': False})
        
        self.state = 'ready'
        self.message_post(body=_("Session réinitialisée."))
        return True

    def action_duplicate_session(self):
        """Dupliquer la session avec une nouvelle configuration"""
        self.ensure_one()
        new_session = self.copy({
            'name': _("%s (copie)") % self.name,
            'state': 'draft',
            'start_time': False,
            'end_time': False,
            'current_question_index': 0,
        })
        return {
            'type': 'ir.actions.act_window',
            'res_model': 'bible.game.session',
            'res_id': new_session.id,
            'view_mode': 'form',
            'target': 'current',
        }

    def action_view_questions(self):
        """Voir les questions de la session"""
        self.ensure_one()
        return {
            'name': _("Questions de %s") % self.name,
            'type': 'ir.actions.act_window',
            'res_model': 'bible.game.question',
            'view_mode': 'list,form',
            'domain': [('session_id', '=', self.id)],
            'context': {'default_session_id': self.id},
        }

    def action_view_answers(self):
        """Voir les réponses de la session"""
        self.ensure_one()
        return {
            'name': _("Réponses de %s") % self.name,
            'type': 'ir.actions.act_window',
            'res_model': 'bible.game.answer',
            'view_mode': 'list,form',
            'domain': [('session_id', '=', self.id)],
            'context': {'default_session_id': self.id},
        }

    def _award_trophies(self):
        """Attribuer les trophées aux joueurs méritants"""
        try:
            if self.game_mode == 'solo':
                for player in self.player_ids:
                    player.check_and_award_trophies(self)
            else:
                for session_team in self.session_team_ids:
                    for player in session_team.player_ids:
                        player.check_and_award_trophies(self)
        except Exception as e:
            _logger.error("Erreur lors de l'attribution des trophées: %s", str(e))

    def get_current_question(self):
        """Obtenir la question actuelle"""
        self.ensure_one()
        questions = self.question_ids.sorted('sequence')
        if questions and self.current_question_index < len(questions):
            return questions[self.current_question_index]
        return False

    def next_question(self):
        """Passer à la question suivante"""
        self.ensure_one()
        
        if self.state != 'running':
            return False
            
        questions = self.question_ids.sorted('sequence')
        if not questions:
            self.action_finish()
            return False
            
        if self.current_question_index < len(questions) - 1:
            self.current_question_index += 1
            return self.get_current_question()
        else:
            self.action_finish()
            return False

    def get_leaderboard(self):
        """Obtenir le classement (format normalisé pour l'API)"""
        self.ensure_one()
        if self.game_mode == 'team':
            entries = []
            for rank, st in enumerate(self.session_team_ids.sorted('score', reverse=True), 1):
                entries.append({
                    'rank': rank,
                    'id': st.id,
                    'team_id': st.team_id.id if st.team_id else 0,
                    'name': st.team_id.name if st.team_id else f'Équipe {rank}',
                    'score': st.score,
                    'total_points': st.score,
                    'is_winner': st.is_winner,
                    'color': st.team_id.color if st.team_id and hasattr(st.team_id, 'color') else '#3498db',
                    'player_count': st.player_count,
                    'player_names': st.player_ids.mapped('name'),
                    'is_team': True,
                })
            return entries
        else:
            # Calculer les scores par joueur
            scores = {}
            for question in self.question_ids:
                for answer in question.answer_ids:
                    player_id = answer.player_id.id
                    if player_id not in scores:
                        scores[player_id] = {
                            'player_id': player_id,
                            'player_name': answer.player_id.name,
                            'score': 0,
                            'correct': 0,
                            'total': 0,
                        }
                    scores[player_id]['score'] += answer.points_earned
                    scores[player_id]['total'] += 1
                    if answer.is_correct:
                        scores[player_id]['correct'] += 1
            
            sorted_scores = sorted(scores.values(), key=lambda x: x['score'], reverse=True)
            # Ajouter rank et normaliser
            for rank, entry in enumerate(sorted_scores, 1):
                entry['rank'] = rank
                entry['id'] = entry['player_id']
                entry['name'] = entry['player_name']
                entry['total_points'] = entry['score']
                entry['is_team'] = False
            return sorted_scores

    # ==================== API pour le frontend ====================
    
    def get_session_data(self):
        """Obtenir les données de session pour le frontend"""
        self.ensure_one()
        current_question = self.get_current_question()
        
        # Préparer les données des équipes avec plus de détails
        teams_data = []
        if self.game_mode == 'team':
            for idx, st in enumerate(self.session_team_ids.sorted('id')):
                teams_data.append({
                    'id': st.id,  # ID de session_team (pour rejoindre)
                    'team_id': [st.team_id.id, st.team_id.name] if st.team_id else None,
                    'name': st.team_id.name if st.team_id else f'Équipe {idx + 1}',
                    'score': st.score,
                    'is_winner': st.is_winner,
                    'player_count': st.player_count,
                    'player_names': st.player_ids.mapped('name'),
                    'color': st.team_id.color if st.team_id and hasattr(st.team_id, 'color') else ('#3498db' if idx == 0 else '#9b59b6'),
                })
        
        return {
            'id': self.id,
            'name': self.name,
            'code': self.code,
            'state': self.state,
            'game_mode': self.game_mode,
            'difficulty': self.difficulty_id.code if self.difficulty_id else 'easy',
            'difficulty_name': self.difficulty_id.name if self.difficulty_id else '',
            'time_per_question': self.time_per_question,
            'total_questions': len(self.question_ids),
            'current_index': self.current_question_index,
            'points_to_win': self.points_to_win,
            'points_correct': self.points_correct,
            'points_partial': self.points_partial,
            'sound_enabled': self.sound_enabled,
            'progress_percent': self.progress_percent,
            'accuracy_rate': self.accuracy_rate,
            'current_question': current_question.get_question_data() if current_question else None,
            'leaderboard': self.get_leaderboard(),
            'teams': teams_data,
        }
