/** @odoo-module **/

import { Component, useState, useRef, onMounted, onWillUnmount } from "@odoo/owl";
import { registry } from "@web/core/registry";
import { useService } from "@web/core/utils/hooks";
import { standardActionServiceProps } from "@web/webclient/actions/action_service";
import { session } from "@web/session";

/**
 * Composant principal du jeu biblique (Backend OWL)
 */
export class BibleGameBackend extends Component {
    static template = "bible_game.BibleGameBackend";
    static props = { ...standardActionServiceProps };

    setup() {
        this.rpc = useService("rpc");
        this.orm = useService("orm");
        this.notification = useService("notification");
        this.action = useService("action");
        this.user = useService("user");
        
        // Créer les éléments audio programmatiquement pour plus de fiabilité
        this.audioElements = {
            correct: null,
            wrong: null,
            end: null,
        };
        
        this.state = useState({
            // Session
            sessionId: null,
            sessionData: null,
            isLoading: true,
            
            // Jeu
            currentQuestion: null,
            timeRemaining: 0,
            isPaused: false,
            isFullscreen: false,
            showResult: false,
            lastResult: null,
            
            // Réponse
            selectedBook: null,
            selectedChapter: null,
            selectedVerse: null,
            
            // Données
            books: [],
            
            // État du jeu: select, waiting, playing, result, finished
            gameState: 'waiting',
        });
        
        this.timerInterval = null;
        this.audioUnlocked = false;
        
        onMounted(async () => {
            // Initialiser les éléments audio
            this.initAudioElements();
            
            await this.loadBooks();
            await this.loadSessionFromContext();
            this.setupAudioUnlock();
        });
        
        onWillUnmount(() => {
            this.stopTimer();
        });
    }
    
    /**
     * Charger la liste des livres bibliques
     */
    async loadBooks() {
        try {
            const books = await this.orm.searchRead(
                "bible.book",
                [["active", "=", true]],
                ["id", "name", "sequence"],
                { order: "sequence" }
            );
            this.state.books = books;
        } catch (error) {
            console.error("Erreur chargement livres:", error);
        }
    }
    
    /**
     * Charger la session depuis le contexte de l'action
     */
    async loadSessionFromContext() {
        const context = this.props.action?.context || {};
        // Supporter plusieurs façons de passer l'ID de session
        const sessionId = context.default_session_id || context.active_id || context.session_id;
        
        if (sessionId) {
            await this.loadSession(sessionId);
        } else {
            // Afficher le sélecteur de session
            this.state.isLoading = false;
            this.state.gameState = 'select';
        }
    }
    
    /**
     * Charger une session
     */
    async loadSession(sessionId) {
        this.state.isLoading = true;
        try {
            const response = await this.rpc("/bible-game/api/session/" + sessionId, {});
            
            // Gérer la structure de réponse standardisée
            const data = response.success !== undefined ? response : { success: true, ...response };
            
            if (!data.success || data.error) {
                this.notification.add(data.error || "Erreur de chargement", { type: "danger" });
                this.state.isLoading = false;
                this.state.gameState = 'select';
                return;
            }
            
            this.state.sessionId = sessionId;
            this.state.sessionData = data;
            
            // Déterminer l'état du jeu
            this.updateGameState(data);
            
        } catch (error) {
            console.error("Erreur chargement session:", error);
            this.notification.add("Erreur de chargement de la session. Vérifiez que le module est correctement installé.", { type: "danger" });
            this.state.gameState = 'select';
        }
        this.state.isLoading = false;
    }
    
    /**
     * Mettre à jour l'état du jeu selon les données de session
     */
    updateGameState(data) {
        const state = data.state;
        
        if (state === 'finished') {
            this.state.gameState = 'finished';
            this.state.currentQuestion = null;
        } else if (state === 'running') {
            if (data.current_question) {
                this.state.currentQuestion = data.current_question;
                this.state.timeRemaining = data.time_per_question || 60;
                this.state.gameState = 'playing';
                this.startTimer();
            } else {
                this.state.gameState = 'waiting';
            }
        } else if (state === 'paused') {
            this.state.isPaused = true;
            this.state.gameState = 'playing';
            if (data.current_question) {
                this.state.currentQuestion = data.current_question;
            }
        } else {
            // draft, ready, cancelled
            this.state.gameState = 'waiting';
        }
    }
    
    /**
     * Démarrer le chronomètre
     */
    startTimer() {
        this.stopTimer();
        this.timerInterval = setInterval(() => {
            if (!this.state.isPaused && this.state.timeRemaining > 0) {
                this.state.timeRemaining--;
                
                if (this.state.timeRemaining === 0) {
                    this.onTimeUp();
                }
            }
        }, 1000);
    }
    
    /**
     * Arrêter le chronomètre
     */
    stopTimer() {
        if (this.timerInterval) {
            clearInterval(this.timerInterval);
            this.timerInterval = null;
        }
    }
    
    /**
     * Temps écoulé
     */
    onTimeUp() {
        this.stopTimer();
        this.playSound('wrong');
        this.showAnswerResult({
            is_correct: false,
            is_partial: false,
            points_earned: 0,
            correct_answer: this.state.currentQuestion ? {
                reference: "Temps écoulé",
            } : null,
        });
    }
    
    /**
     * Obtenir la classe CSS du chronomètre
     */
    getTimerClass() {
        const total = this.state.sessionData?.time_per_question || 60;
        const percent = this.state.timeRemaining / total;
        if (percent <= 0.2) return 'danger';
        if (percent <= 0.4) return 'warning';
        return '';
    }
    
    /**
     * Obtenir le stroke-dashoffset pour le cercle SVG
     * Le cercle se remplit de 100% vers 0%
     */
    getTimerOffset() {
        const total = this.state.sessionData?.time_per_question || 60;
        const percent = this.state.timeRemaining / total;
        // 283 est la circonférence (2 * PI * 45)
        return 283 * (1 - percent);
    }
    
    /**
     * Obtenir les options de choix pour le mode facile
     */
    getChoiceOptions() {
        return this.state.currentQuestion?.choices?.options || [];
    }
    
    /**
     * Vérifier si on peut soumettre en mode moyen
     */
    canSubmitMedium() {
        return this.state.selectedBook && this.state.selectedChapter;
    }
    
    /**
     * Vérifier si on peut soumettre en mode difficile
     */
    canSubmitHard() {
        return this.state.selectedBook && this.state.selectedChapter && this.state.selectedVerse;
    }
    
    /**
     * Obtenir le nom d'un élément du classement
     */
    getLeaderboardItemName(item) {
        if (item.player_name) return item.player_name;
        if (item.team_id && Array.isArray(item.team_id)) return item.team_id[1];
        return 'Joueur';
    }
    
    /**
     * Handler de clic sur une option (mode facile)
     */
    onOptionClick(ev) {
        const bookId = parseInt(ev.currentTarget.dataset.bookId);
        if (bookId) {
            this.selectBook(bookId);
        }
    }
    
    /**
     * Handler de changement de livre
     */
    onBookChange(ev) {
        const value = ev.target.value;
        this.state.selectedBook = value ? parseInt(value) : null;
    }
    
    /**
     * Handler de changement de chapitre
     */
    onChapterChange(ev) {
        const value = ev.target.value;
        this.state.selectedChapter = value ? parseInt(value) : null;
    }
    
    /**
     * Handler de changement de verset
     */
    onVerseChange(ev) {
        const value = ev.target.value;
        this.state.selectedVerse = value ? parseInt(value) : null;
    }
    
    /**
     * Sélectionner un livre (mode facile)
     */
    selectBook(bookId) {
        this.state.selectedBook = bookId;
        
        if (this.state.sessionData?.difficulty === 'easy') {
            this.submitAnswer();
        }
    }
    
    /**
     * Soumettre la réponse
     */
    async submitAnswer() {
        if (!this.state.currentQuestion) return;
        
        const timePerQuestion = this.state.sessionData?.time_per_question || 60;
        const responseTime = timePerQuestion - this.state.timeRemaining;
        
        const answer = {
            book_id: this.state.selectedBook,
            chapter: parseInt(this.state.selectedChapter) || 0,
            verse: parseInt(this.state.selectedVerse) || 0,
        };
        
        this.stopTimer();
        
        try {
            const response = await this.rpc("/bible-game/api/answer", {
                question_id: this.state.currentQuestion.id,
                player_name: this.user.name || session.name || "Animateur",
                answer: answer,
                response_time: responseTime,
            });
            
            // Gérer la réponse
            const result = response.success !== undefined ? response : { success: true, ...response };
            
            if (result.error && !result.is_correct) {
                // Vraie erreur vs réponse incorrecte
                if (result.message) {
                    this.notification.add(result.message, { type: "warning" });
                }
            }
            
            if (result.is_correct) {
                this.playSound('correct');
            } else {
                this.playSound('wrong');
            }
            
            this.showAnswerResult(result);
            
        } catch (error) {
            console.error("Erreur soumission réponse:", error);
            this.notification.add("Erreur lors de la validation", { type: "danger" });
            // Reprendre le timer en cas d'erreur
            this.startTimer();
        }
    }
    
    /**
     * Afficher le résultat de la réponse
     */
    showAnswerResult(result) {
        this.state.lastResult = result;
        this.state.showResult = true;
        this.state.gameState = 'result';
    }
    
    /**
     * Passer à la question suivante
     */
    async nextQuestion() {
        this.state.showResult = false;
        this.state.lastResult = null;
        this.resetSelection();
        
        try {
            const response = await this.rpc("/bible-game/api/session/" + this.state.sessionId + "/next", {});
            
            // Gérer la structure de réponse
            const result = response.success !== undefined ? response : { success: true, ...response };
            
            if (result.finished) {
                this.state.gameState = 'finished';
                this.playSound('end');
                // Recharger pour obtenir le classement final
                await this.loadSession(this.state.sessionId);
            } else if (result.question) {
                this.state.currentQuestion = result.question;
                this.state.timeRemaining = this.state.sessionData?.time_per_question || 60;
                this.state.gameState = 'playing';
                this.startTimer();
            } else {
                // Fallback: recharger la session
                await this.loadSession(this.state.sessionId);
            }
            
        } catch (error) {
            console.error("Erreur question suivante:", error);
            this.notification.add("Erreur lors du passage à la question suivante", { type: "danger" });
        }
    }
    
    /**
     * Réinitialiser la sélection
     */
    resetSelection() {
        this.state.selectedBook = null;
        this.state.selectedChapter = null;
        this.state.selectedVerse = null;
    }
    
    /**
     * Réinitialiser la session pour rejouer
     */
    async resetSession() {
        try {
            await this.orm.call('bible.game.session', 'action_reset', [[this.state.sessionId]]);
            this.notification.add("Session réinitialisée", { type: "success" });
            await this.loadSession(this.state.sessionId);
        } catch (error) {
            console.error("Erreur réinitialisation:", error);
            this.notification.add("Erreur lors de la réinitialisation", { type: "danger" });
        }
    }
    
    /**
     * Mettre en pause / reprendre
     */
    async togglePause() {
        try {
            if (this.state.isPaused) {
                await this.rpc("/bible-game/api/session/" + this.state.sessionId + "/resume", {});
                this.state.isPaused = false;
                this.startTimer();
                this.notification.add("Session reprise", { type: "info" });
            } else {
                await this.rpc("/bible-game/api/session/" + this.state.sessionId + "/pause", {});
                this.state.isPaused = true;
                this.stopTimer();
                this.notification.add("Session en pause", { type: "info" });
            }
        } catch (error) {
            console.error("Erreur pause/resume:", error);
            this.notification.add("Erreur lors de la mise en pause", { type: "danger" });
        }
    }
    
    /**
     * Basculer en mode plein écran
     */
    toggleFullscreen() {
        this.state.isFullscreen = !this.state.isFullscreen;
        
        try {
            if (this.state.isFullscreen) {
                document.documentElement.requestFullscreen?.();
            } else {
                document.exitFullscreen?.();
            }
        } catch (error) {
            // Ignorer les erreurs de fullscreen (peut être bloqué par le navigateur)
            console.warn("Fullscreen non disponible:", error);
        }
    }
    
    /**
     * Initialiser les éléments audio
     */
    initAudioElements() {
        const soundPaths = {
            correct: '/bible_game/static/src/sounds/correct.mp3',
            wrong: '/bible_game/static/src/sounds/wrong.mp3',
            end: '/bible_game/static/src/sounds/end.mp3',
        };
        
        Object.keys(soundPaths).forEach(key => {
            try {
                const audio = new Audio();
                audio.preload = 'auto';
                audio.volume = 0.5;
                audio.src = soundPaths[key];
                
                // Charger l'audio
                audio.load();
                
                this.audioElements[key] = audio;
                console.log(`Audio '${key}' initialisé:`, soundPaths[key]);
            } catch (e) {
                console.warn(`Erreur initialisation audio '${key}':`, e);
            }
        });
    }
    
    /**
     * Configurer le déblocage audio après interaction utilisateur
     */
    setupAudioUnlock() {
        const unlock = () => {
            if (this.audioUnlocked) return;
            
            // Débloquer chaque élément audio en jouant un son silencieux
            Object.values(this.audioElements).forEach(audio => {
                if (audio) {
                    const originalVolume = audio.volume;
                    audio.volume = 0;
                    audio.play().then(() => {
                        audio.pause();
                        audio.currentTime = 0;
                        audio.volume = originalVolume;
                    }).catch(() => {
                        // Ignorer les erreurs de déblocage
                    });
                }
            });
            
            this.audioUnlocked = true;
            console.log('Audio OWL débloqué');
            
            document.removeEventListener('click', unlock);
            document.removeEventListener('keydown', unlock);
        };
        
        document.addEventListener('click', unlock);
        document.addEventListener('keydown', unlock);
    }
    
    /**
     * Jouer un son
     */
    playSound(type) {
        // Vérifier si les sons sont activés dans la session
        if (this.state.sessionData && this.state.sessionData.sound_enabled === false) {
            console.log('Sons désactivés dans la session');
            return;
        }
        
        // Mapper le type au nom de l'audio
        let audioKey = type;
        if (type === 'timeout') {
            audioKey = 'wrong';
        }
        
        const audio = this.audioElements[audioKey];
        
        if (audio) {
            // Réinitialiser et jouer
            audio.currentTime = 0;
            audio.volume = 0.5;
            
            const playPromise = audio.play();
            
            if (playPromise !== undefined) {
                playPromise.then(() => {
                    console.log(`Son '${type}' joué avec succès`);
                }).catch(err => {
                    console.warn(`Impossible de jouer le son '${type}':`, err.message);
                    // Tenter de débloquer l'audio si nécessaire
                    if (!this.audioUnlocked) {
                        this.notification.add("Cliquez n'importe où pour activer les sons", { type: "info" });
                    }
                });
            }
        } else {
            console.warn(`Élément audio non trouvé pour '${type}'`);
        }
    }
    
    /**
     * Formater le temps
     */
    formatTime(seconds) {
        const mins = Math.floor(seconds / 60);
        const secs = seconds % 60;
        return `${mins}:${secs.toString().padStart(2, '0')}`;
    }
    
    /**
     * Obtenir le nom d'un livre par son ID
     */
    getBookName(bookId) {
        const book = this.state.books.find(b => b.id === bookId);
        return book ? book.name : '';
    }
    
    /**
     * Retourner à la liste des sessions
     */
    goBack() {
        this.stopTimer();
        this.action.doAction({
            type: 'ir.actions.act_window',
            res_model: 'bible.game.session',
            view_mode: 'kanban,tree,form',
            views: [[false, 'kanban'], [false, 'tree'], [false, 'form']],
        });
    }
}

// Enregistrer le composant comme action client
registry.category("actions").add("bible_game_backend", BibleGameBackend);
