/**
 * Jeu Biblique - Frontend JavaScript
 * Pour la page web publique
 */

(function() {
    'use strict';
    
    // Configuration
    const CONFIG = {
        apiBase: '/bible-game/api',
        pollingInterval: 3000,
        sounds: {
            correct: '/bible_game/static/src/sounds/correct.mp3',
            wrong: '/bible_game/static/src/sounds/wrong.mp3',
            timeout: '/bible_game/static/src/sounds/wrong.mp3', // Utilise le même son que wrong
            end: '/bible_game/static/src/sounds/end.mp3',
        }
    };
    
    // Sons (chargement différé)
    let sounds = null;
    
    function initSounds() {
        if (sounds) return;
        
        try {
            sounds = {};
            
            Object.keys(CONFIG.sounds).forEach(key => {
                const audio = new Audio();
                audio.preload = 'auto';
                audio.volume = 0.5;
                
                // Gestionnaire d'erreur
                audio.onerror = () => {
                    console.warn(`Son ${key} non disponible:`, CONFIG.sounds[key]);
                };
                
                audio.src = CONFIG.sounds[key];
                sounds[key] = audio;
            });
            
            console.log('Sons initialisés:', Object.keys(sounds));
        } catch (e) {
            console.warn('Erreur initialisation sons:', e);
            sounds = {};
        }
    }
    
    // État du jeu
    let gameState = {
        sessionId: null,
        sessionData: null,
        currentQuestion: null,
        playerName: null,
        playerId: null,
        teamId: null,
        timeRemaining: 0,
        timerInterval: null,
        pollingInterval: null,
        selectedBook: null,
        selectedChapter: null,
        selectedVerse: null,
        soundEnabled: true,
        isSubmitting: false,
    };
    
    /**
     * Initialiser l'application
     */
    function init() {
        console.log('BibleGame: Initialisation...');
        
        const container = document.getElementById('bible-game-app');
        if (!container) {
            console.warn('BibleGame: Conteneur #bible-game-app non trouvé');
            return;
        }
        
        // Récupérer les données de session depuis les attributs data
        const rawSessionId = container.dataset.sessionId;
        console.log('BibleGame: Raw session ID from dataset:', rawSessionId, typeof rawSessionId);
        
        gameState.sessionId = rawSessionId ? parseInt(rawSessionId, 10) : null;
        gameState.soundEnabled = container.dataset.soundEnabled !== 'false';
        
        console.log('BibleGame: Parsed Session ID:', gameState.sessionId);
        console.log('BibleGame: Sons activés:', gameState.soundEnabled);
        
        if (!gameState.sessionId || isNaN(gameState.sessionId) || gameState.sessionId <= 0) {
            console.error('BibleGame: ID de session invalide. Raw value:', rawSessionId);
            showError('ID de session invalide. Veuillez retourner à la page d\'accueil et réessayer.');
            return;
        }
        
        // Initialiser les sons
        initSounds();
        
        // Activer les sons après la première interaction (politique autoplay)
        enableSoundsOnInteraction();
        
        // Charger la session
        loadSession();
    }
    
    /**
     * Activer les sons après une interaction utilisateur
     * (Les navigateurs modernes bloquent l'autoplay sans interaction)
     */
    function enableSoundsOnInteraction() {
        const unlockAudio = () => {
            if (sounds) {
                // Jouer un son silencieux pour débloquer
                Object.values(sounds).forEach(audio => {
                    if (audio) {
                        audio.muted = true;
                        audio.play().then(() => {
                            audio.pause();
                            audio.muted = false;
                            audio.currentTime = 0;
                        }).catch(() => {});
                    }
                });
                console.log('Audio débloqué après interaction utilisateur');
            }
            // Retirer les listeners après la première interaction
            document.removeEventListener('click', unlockAudio);
            document.removeEventListener('touchstart', unlockAudio);
            document.removeEventListener('keydown', unlockAudio);
        };
        
        document.addEventListener('click', unlockAudio, { once: true });
        document.addEventListener('touchstart', unlockAudio, { once: true });
        document.addEventListener('keydown', unlockAudio, { once: true });
    }
    
    /**
     * Échapper le HTML pour éviter les XSS
     */
    function escapeHtml(text) {
        if (!text) return '';
        const div = document.createElement('div');
        div.textContent = String(text);
        return div.innerHTML;
    }
    
    /**
     * Appel API JSON avec gestion d'erreurs (format Odoo JSON-RPC)
     */
    async function apiCall(endpoint, method = 'POST', data = {}) {
        try {
            const url = CONFIG.apiBase + endpoint;
            console.log(`API Call: ${method} ${url}`, data);
            
            const options = {
                method: method,
                headers: {
                    'Content-Type': 'application/json',
                },
            };
            
            // Odoo JSON-RPC nécessite toujours un body avec params
            options.body = JSON.stringify({
                jsonrpc: '2.0',
                method: 'call',
                params: data,
                id: Math.floor(Math.random() * 1000000)
            });
            
            const response = await fetch(url, options);
            
            if (!response.ok) {
                throw new Error(`HTTP ${response.status}`);
            }
            
            const json = await response.json();
            console.log('API Response:', json);
            
            // Gérer les erreurs JSON-RPC
            if (json.error) {
                const errorMsg = json.error.data?.message || json.error.message || 'Erreur API';
                console.error('JSON-RPC Error:', json.error);
                return { error: errorMsg, success: false };
            }
            
            const result = json.result || {};
            
            // Gérer les erreurs applicatives
            if (result.error && !result.success) {
                console.error('API Error:', result.error);
                return { error: result.error, success: false };
            }
            
            return result;
        } catch (error) {
            console.error('API Call failed:', error);
            return { error: error.message, success: false };
        }
    }
    
    /**
     * Charger la session
     */
    async function loadSession() {
        console.log('BibleGame: Chargement session', gameState.sessionId);
        
        try {
            const data = await apiCall('/session/' + gameState.sessionId);
            
            console.log('BibleGame: Données session reçues:', data);
            
            if (data.error) {
                console.error('BibleGame: Erreur API:', data.error);
                showError(data.error);
                return;
            }
            
            gameState.sessionData = data;
            gameState.currentQuestion = data.current_question;
            gameState.timeRemaining = data.time_per_question || 60;
            
            console.log('BibleGame: État session:', data.state);
            console.log('BibleGame: Question courante:', gameState.currentQuestion);
            
            // Demander le nom du joueur si pas encore fait
            if (!gameState.playerName) {
                console.log('BibleGame: Affichage inscription joueur');
                showPlayerRegistration();
            } else {
                console.log('BibleGame: Affichage jeu');
                renderGame();
            }
            
        } catch (error) {
            console.error('BibleGame: Erreur chargement:', error);
            showError('Impossible de charger la session');
        }
    }
    
    /**
     * Démarrer le polling pour les mises à jour
     */
    function startPolling() {
        stopPolling();
        gameState.pollingInterval = setInterval(async () => {
            if (gameState.sessionData?.state === 'finished') {
                stopPolling();
                return;
            }
            
            const data = await apiCall('/session/' + gameState.sessionId);
            if (!data.error) {
                const previousState = gameState.sessionData?.state;
                gameState.sessionData = data;
                
                // Détecter le changement d'état
                if (previousState !== data.state) {
                    if (data.state === 'running' && data.current_question) {
                        gameState.currentQuestion = data.current_question;
                        gameState.timeRemaining = data.time_per_question || 60;
                        stopPolling();
                        renderGame();
                    } else if (data.state === 'finished') {
                        stopPolling();
                        renderFinished();
                    }
                }
            }
        }, CONFIG.pollingInterval);
    }
    
    /**
     * Arrêter le polling
     */
    function stopPolling() {
        if (gameState.pollingInterval) {
            clearInterval(gameState.pollingInterval);
            gameState.pollingInterval = null;
        }
    }
    
    /**
     * Afficher le formulaire d'inscription
     */
    function showPlayerRegistration() {
        const container = document.getElementById('game-container');
        if (!container) return;
        
        const sessionName = gameState.sessionData?.name || 'Jeu Biblique';
        
        container.innerHTML = `
            <div class="bible-game-register">
                <h2>🎮 Rejoindre la partie</h2>
                <p>Session: <strong>${escapeHtml(sessionName)}</strong></p>
                
                <div class="form-group">
                    <label for="playerName">Votre nom</label>
                    <input type="text" id="playerName" placeholder="Entrez votre nom" required 
                           maxlength="50" autocomplete="name">
                </div>
                
                ${gameState.sessionData?.game_mode === 'team' ? renderTeamSelection() : ''}
                
                <button class="bible-game-btn bible-game-btn-primary" onclick="BibleGame.registerPlayer()" id="registerBtn">
                    Rejoindre
                </button>
            </div>
        `;
        
        // Focus sur l'input et gestion Enter
        const input = document.getElementById('playerName');
        if (input) {
            input.focus();
            input.addEventListener('keypress', (e) => {
                if (e.key === 'Enter') registerPlayer();
            });
        }
    }
    
    /**
     * Rendu de la sélection d'équipe
     */
    function renderTeamSelection() {
        const teams = gameState.sessionData?.teams;
        if (!teams || teams.length === 0) {
            return '<p class="text-warning">Aucune équipe configurée pour cette session.</p>';
        }
        
        return `
            <div class="form-group">
                <label class="mb-2"><strong>🎯 Choisissez votre équipe</strong></label>
                <div class="bible-game-team-select">
                    ${teams.map((team, index) => {
                        const teamName = team.name || (team.team_id ? team.team_id[1] : 'Équipe ' + (index + 1));
                        const teamColor = team.color || (index === 0 ? '#3498db' : '#9b59b6');
                        const playerNames = team.player_names || [];
                        const playerCount = team.player_count || 0;
                        return `
                            <div class="bible-game-team-card team-${index === 0 ? 'a' : 'b'}" 
                                 onclick="BibleGame.selectTeam(${team.id})" 
                                 data-team-id="${team.id}"
                                 style="--team-color: ${teamColor}; border-color: ${teamColor}">
                                <div class="bible-game-team-card-icon" style="color: ${teamColor}">${index === 0 ? '🔵' : '🟣'}</div>
                                <div class="bible-game-team-card-name">${escapeHtml(teamName)}</div>
                                <div class="bible-game-team-card-players">
                                    ${playerCount > 0 ? `👥 ${playerCount} joueur${playerCount > 1 ? 's' : ''}` : '👥 Aucun joueur'}
                                </div>
                                ${playerNames.length > 0 ? `<div class="bible-game-team-card-members">${playerNames.slice(0, 3).map(n => escapeHtml(n)).join(', ')}${playerNames.length > 3 ? '...' : ''}</div>` : ''}
                                <div class="bible-game-team-card-score">${team.score || 0} pts</div>
                            </div>
                        `;
                    }).join('')}
                </div>
            </div>
        `;
    }
    
    /**
     * Sélectionner une équipe
     */
    function selectTeam(teamId) {
        gameState.teamId = teamId;
        
        // Mettre à jour l'UI
        document.querySelectorAll('.bible-game-team-card').forEach(card => {
            card.classList.toggle('selected', parseInt(card.dataset.teamId) === teamId);
        });
    }
    
    /**
     * Enregistrer le joueur
     */
    async function registerPlayer() {
        const nameInput = document.getElementById('playerName');
        const registerBtn = document.getElementById('registerBtn');
        const name = nameInput?.value?.trim();
        
        if (!name) {
            showNotification('Veuillez entrer votre nom', 'warning');
            nameInput?.focus();
            return;
        }
        
        if (name.length < 2) {
            showNotification('Le nom doit contenir au moins 2 caractères', 'warning');
            nameInput?.focus();
            return;
        }
        
        // Vérifier que la session est valide
        if (!gameState.sessionId || isNaN(gameState.sessionId) || gameState.sessionId <= 0) {
            showNotification('Session invalide. Veuillez recharger la page.', 'error');
            console.error('Session ID invalide:', gameState.sessionId);
            return;
        }
        
        // Mode équipe: vérifier la sélection
        if (gameState.sessionData?.game_mode === 'team' && !gameState.teamId) {
            showNotification('Veuillez sélectionner une équipe', 'warning');
            return;
        }
        
        // Désactiver le bouton
        if (registerBtn) {
            registerBtn.disabled = true;
            registerBtn.textContent = 'Inscription...';
        }
        
        try {
            // Enregistrer le joueur
            const playerResult = await apiCall('/register-player', 'POST', {
                name: name,
                team_id: gameState.teamId,
            });
            
            if (playerResult.error) {
                showNotification(playerResult.error, 'error');
                return;
            }
            
            if (!playerResult.player_id) {
                showNotification('Erreur: ID joueur non reçu', 'error');
                console.error('player_id manquant dans la réponse:', playerResult);
                return;
            }
            
            gameState.playerName = name;
            gameState.playerId = playerResult.player_id;
            
            // Rejoindre la session
            const joinResult = await apiCall('/session/' + gameState.sessionId + '/join', 'POST', {
                player_id: gameState.playerId,
                team_id: gameState.teamId,
            });
            
            if (joinResult.error) {
                showNotification(joinResult.error, 'error');
                return;
            }
            
            // Recharger et afficher le jeu
            await loadSession();
            
        } catch (error) {
            console.error('Erreur:', error);
            showNotification('Erreur lors de l\'inscription', 'error');
        } finally {
            if (registerBtn) {
                registerBtn.disabled = false;
                registerBtn.textContent = 'Rejoindre';
            }
        }
    }
    
    /**
     * Rendu du jeu
     */
    function renderGame() {
        const container = document.getElementById('game-container');
        if (!container) return;
        
        const data = gameState.sessionData;
        const question = gameState.currentQuestion;
        
        if (!data) {
            showError('Données de session manquantes');
            return;
        }
        
        if (data.state === 'finished') {
            renderFinished();
            return;
        }
        
        if (!question || data.state !== 'running') {
            // Afficher l'écran d'attente avec les équipes
            const isTeamMode = data.game_mode === 'team';
            const teams = data.teams || [];
            const myTeam = teams.find(t => t.id === gameState.teamId);
            
            container.innerHTML = `
                <div class="text-center py-4">
                    <h3>⏳ En attente du démarrage</h3>
                    <p>La partie va bientôt commencer...</p>
                    <div class="bible-game-waiting">
                        <div class="bible-game-waiting-dots">
                            <div class="bible-game-waiting-dot"></div>
                            <div class="bible-game-waiting-dot"></div>
                            <div class="bible-game-waiting-dot"></div>
                        </div>
                    </div>
                    <p class="text-muted mt-3">Session: <strong>${escapeHtml(data.name || '')}</strong></p>
                    ${isTeamMode && myTeam ? `<p class="text-info">Vous êtes dans l'équipe <strong>${escapeHtml(myTeam.name)}</strong></p>` : ''}
                    
                    ${isTeamMode && teams.length > 0 ? `
                        <div class="bible-game-lobby-teams mt-4">
                            <h5>Équipes inscrites</h5>
                            ${renderTeamScores()}
                        </div>
                    ` : ''}
                </div>
            `;
            
            // Polling pour attendre le démarrage
            startPolling();
            return;
        }
        
        stopPolling();
        
        // Afficher la question
        container.innerHTML = `
            <!-- Scores équipes -->
            ${data.game_mode === 'team' ? renderTeamScores() : ''}
            
            <!-- Chronomètre -->
            <div class="bible-game-timer">
                <svg viewBox="0 0 100 100">
                    <circle class="bible-game-timer-circle" cx="50" cy="50" r="45"/>
                    <circle class="bible-game-timer-progress" cx="50" cy="50" r="45"
                            stroke-dasharray="283"
                            stroke-dashoffset="0"
                            id="timerProgress"/>
                </svg>
                <div class="bible-game-timer-text" id="timerText">${formatTime(gameState.timeRemaining)}</div>
            </div>
            
            <!-- Question -->
            <div class="bible-game-question">
                <div class="bible-game-question-number">
                    Question ${question.sequence || 1} / ${data.total_questions || '?'}
                </div>
                <div class="bible-game-verse-text">
                    "${escapeHtml(question.verse_text || '')}"
                </div>
            </div>
            
            <!-- Options de réponse -->
            ${renderAnswerOptions()}
        `;
        
        // Démarrer le chronomètre
        startTimer();
    }
    
    /**
     * Rendu des scores d'équipe (pendant le jeu)
     */
    function renderTeamScores() {
        const teams = gameState.sessionData?.teams || [];
        
        if (teams.length === 0) return '';
        
        return `
            <div class="bible-game-teams-scores">
                ${teams.map((team, index) => {
                    const teamName = team.name || (team.team_id ? team.team_id[1] : 'Équipe ' + (index + 1));
                    const teamColor = team.color || (index === 0 ? '#3498db' : '#9b59b6');
                    const isMyTeam = gameState.teamId === team.id;
                    return `
                        <div class="bible-game-team-score-card team-${index === 0 ? 'a' : 'b'} ${isMyTeam ? 'my-team' : ''}"
                             style="--team-color: ${teamColor}; border-color: ${teamColor}">
                            <div class="team-indicator">${index === 0 ? '🔵' : '🟣'}</div>
                            <div class="team-info">
                                <div class="team-name">${escapeHtml(teamName)}${isMyTeam ? ' (Vous)' : ''}</div>
                                <div class="team-players">👥 ${team.player_count || 0}</div>
                            </div>
                            <div class="team-score" style="background-color: ${teamColor}">${team.score || 0}</div>
                        </div>
                    `;
                }).join('')}
            </div>
        `;
    }
    
    /**
     * Rendu des options de réponse selon la difficulté
     */
    function renderAnswerOptions() {
        const difficulty = gameState.sessionData?.difficulty || 'easy';
        const choices = gameState.currentQuestion?.choices;
        
        if (difficulty === 'easy' && choices?.options) {
            // Mode facile: boutons de choix
            return `
                <div class="bible-game-options">
                    ${choices.options.map(opt => `
                        <div class="bible-game-option" onclick="BibleGame.selectBook(${opt.id})" data-book-id="${opt.id}">
                            ${escapeHtml(opt.name)}
                        </div>
                    `).join('')}
                </div>
            `;
        } else if (difficulty === 'medium') {
            // Mode moyen: livre + chapitre
            return `
                <div class="bible-game-input-group">
                    <select class="bible-game-input" id="bookSelect" onchange="BibleGame.updateSelection()">
                        <option value="">Sélectionner un livre</option>
                        ${(choices?.books || []).map(b => `<option value="${b.id}">${escapeHtml(b.name)}</option>`).join('')}
                    </select>
                    <input type="number" class="bible-game-input" id="chapterInput" 
                           placeholder="Chapitre" min="1" max="150" oninput="BibleGame.updateSelection()">
                </div>
                <div class="bible-game-actions">
                    <button class="bible-game-btn bible-game-btn-primary" onclick="BibleGame.submitAnswer()" id="submitBtn" disabled>
                        Valider
                    </button>
                </div>
            `;
        } else {
            // Mode difficile: livre + chapitre + verset
            return `
                <div class="bible-game-input-group">
                    <select class="bible-game-input" id="bookSelect" onchange="BibleGame.updateSelection()">
                        <option value="">Livre</option>
                        ${(choices?.books || []).map(b => `<option value="${b.id}">${escapeHtml(b.name)}</option>`).join('')}
                    </select>
                    <input type="number" class="bible-game-input" id="chapterInput" 
                           placeholder="Chapitre" min="1" max="150" style="width: 100px;" oninput="BibleGame.updateSelection()">
                    <input type="number" class="bible-game-input" id="verseInput" 
                           placeholder="Verset" min="1" max="176" style="width: 100px;" oninput="BibleGame.updateSelection()">
                </div>
                <div class="bible-game-actions">
                    <button class="bible-game-btn bible-game-btn-primary" onclick="BibleGame.submitAnswer()" id="submitBtn" disabled>
                        Valider
                    </button>
                </div>
            `;
        }
    }
    
    /**
     * Sélectionner un livre (mode facile)
     */
    function selectBook(bookId) {
        if (gameState.isSubmitting) return;
        
        gameState.selectedBook = bookId;
        
        // Mettre à jour l'UI
        document.querySelectorAll('.bible-game-option').forEach(opt => {
            opt.classList.toggle('selected', parseInt(opt.dataset.bookId) === bookId);
        });
        
        // Soumettre automatiquement en mode facile
        submitAnswer();
    }
    
    /**
     * Mettre à jour la sélection
     */
    function updateSelection() {
        const bookSelect = document.getElementById('bookSelect');
        const chapterInput = document.getElementById('chapterInput');
        const verseInput = document.getElementById('verseInput');
        const submitBtn = document.getElementById('submitBtn');
        
        gameState.selectedBook = bookSelect?.value ? parseInt(bookSelect.value) : null;
        gameState.selectedChapter = chapterInput?.value ? parseInt(chapterInput.value) : null;
        gameState.selectedVerse = verseInput?.value ? parseInt(verseInput.value) : null;
        
        // Activer/désactiver le bouton
        const difficulty = gameState.sessionData?.difficulty || 'easy';
        let canSubmit = false;
        
        if (difficulty === 'medium') {
            canSubmit = gameState.selectedBook && gameState.selectedChapter > 0;
        } else if (difficulty === 'hard') {
            canSubmit = gameState.selectedBook && gameState.selectedChapter > 0 && gameState.selectedVerse > 0;
        }
        
        if (submitBtn) {
            submitBtn.disabled = !canSubmit || gameState.isSubmitting;
        }
    }
    
    /**
     * Soumettre la réponse
     */
    async function submitAnswer() {
        if (!gameState.currentQuestion || gameState.isSubmitting) return;
        
        gameState.isSubmitting = true;
        stopTimer();
        
        const timePerQuestion = gameState.sessionData?.time_per_question || 60;
        const responseTime = timePerQuestion - gameState.timeRemaining;
        
        const answer = {
            book_id: gameState.selectedBook,
            chapter: gameState.selectedChapter || 0,
            verse: gameState.selectedVerse || 0,
        };
        
        try {
            const result = await apiCall('/answer', 'POST', {
                question_id: gameState.currentQuestion.id,
                player_name: gameState.playerName,
                answer: answer,
                team_id: gameState.teamId,
                response_time: responseTime,
            });
            
            if (result.error && !result.is_correct) {
                // C'est une vraie erreur, pas juste une mauvaise réponse
                if (result.message) {
                    showNotification(result.message, 'warning');
                }
            }
            
            // Jouer le son
            if (result.is_correct) {
                playSound('correct');
            } else {
                playSound('wrong');
            }
            
            // Afficher le résultat
            showResult(result);
            
        } catch (error) {
            console.error('Erreur:', error);
            showNotification('Erreur lors de la validation', 'error');
            // Reprendre le timer en cas d'erreur
            startTimer();
        } finally {
            gameState.isSubmitting = false;
        }
    }
    
    /**
     * Afficher le résultat
     */
    function showResult(result) {
        const container = document.getElementById('game-container');
        if (!container) return;
        
        const isCorrect = result.is_correct;
        const isPartial = result.is_partial;
        const statusClass = isCorrect ? 'correct' : (isPartial ? 'partial' : 'wrong');
        const statusIcon = isCorrect ? '✅' : (isPartial ? '⚠️' : '❌');
        const statusText = isCorrect ? 'Bonne réponse !' : (isPartial ? 'Partiellement correct' : 'Mauvaise réponse');
        
        const correctAnswer = result.correct_answer;
        const reference = correctAnswer?.reference || '';
        
        container.innerHTML = `
            <div class="bible-game-result ${statusClass}">
                <div class="bible-game-result-icon">${statusIcon}</div>
                <div class="bible-game-result-text">${statusText}</div>
                <div class="bible-game-result-points">+${result.points_earned || 0} points</div>
                ${reference ? `
                    <div class="bible-game-result-answer">
                        La bonne réponse était: <strong>${escapeHtml(reference)}</strong>
                    </div>
                ` : ''}
            </div>
            
            <div class="bible-game-actions mt-4">
                <button class="bible-game-btn bible-game-btn-primary" onclick="BibleGame.nextQuestion()" id="nextBtn">
                    Question suivante →
                </button>
            </div>
        `;
    }
    
    /**
     * Passer à la question suivante
     */
    async function nextQuestion() {
        if (gameState.isSubmitting) return;
        
        try {
            // D'abord, recharger les données de session pour avoir les scores à jour
            await loadSession();
            
            const result = await apiCall('/session/' + gameState.sessionId + '/next', 'POST', {
                player_name: gameState.playerName,
            });
            
            if (result.finished) {
                playSound('end');
                gameState.sessionData.state = 'finished';
                gameState.sessionData.leaderboard = result.leaderboard || [];
                stopPolling();
                renderFinished();
            } else if (result.question) {
                gameState.currentQuestion = result.question;
                gameState.timeRemaining = gameState.sessionData?.time_per_question || 60;
                gameState.selectedBook = null;
                gameState.selectedChapter = null;
                gameState.selectedVerse = null;
                renderGame();
            } else {
                // Pas de question disponible, attendre
                showNotification('En attente de la prochaine question...', 'info');
                startPolling();
            }
            
        } catch (error) {
            console.error('Erreur:', error);
            showNotification('Erreur lors du chargement de la question suivante', 'error');
        }
    }
    
    /**
     * Afficher l'écran de fin
     */
    function renderFinished() {
        const container = document.getElementById('game-container');
        if (!container) return;
        
        // Arrêter les timers et polling
        stopTimer();
        stopPolling();
        
        const leaderboard = gameState.sessionData?.leaderboard || [];
        const isTeamMode = gameState.sessionData?.game_mode === 'team';
        const teams = gameState.sessionData?.teams || [];
        
        // En mode équipe, utiliser les données d'équipes si leaderboard vide
        const displayData = isTeamMode && leaderboard.length === 0 && teams.length > 0 
            ? teams.sort((a, b) => (b.score || 0) - (a.score || 0)) 
            : leaderboard;
        
        container.innerHTML = `
            <div class="bible-game-end">
                <h2 class="bible-game-end-title">🎉 Partie terminée !</h2>
                
                <div class="bible-game-leaderboard">
                    <h4>Classement ${isTeamMode ? 'des équipes' : 'des joueurs'}</h4>
                    ${displayData.length > 0 ? displayData.map((item, index) => {
                        // Pour les équipes : item.name ou item.team_id[1] ; pour les joueurs : item.player_name
                        const name = item.name || item.player_name || (item.team_id && item.team_id[1]) || 'Joueur';
                        const isMyTeam = isTeamMode && gameState.teamId === item.id;
                        return `
                            <div class="bible-game-leaderboard-item ${isMyTeam ? 'my-team' : ''}">
                                <span class="bible-game-leaderboard-rank ${index === 0 ? 'gold' : (index === 1 ? 'silver' : (index === 2 ? 'bronze' : ''))}">
                                    ${index === 0 ? '🥇' : (index === 1 ? '🥈' : (index === 2 ? '🥉' : (index + 1)))}
                                </span>
                                <span class="bible-game-leaderboard-name">
                                    ${escapeHtml(name)}${isMyTeam ? ' (Votre équipe)' : ''}
                                </span>
                                <span class="bible-game-leaderboard-score">
                                    ${item.score || 0} pts
                                </span>
                            </div>
                        `;
                    }).join('') : '<p class="text-muted">Aucun score enregistré</p>'}
                </div>
                
                <div class="bible-game-actions mt-4">
                    <a href="/bible-game" class="bible-game-btn bible-game-btn-primary">
                        Retour à l'accueil
                    </a>
                </div>
            </div>
        `;
        
        // Afficher les confettis
        showConfetti();
    }
    
    /**
     * Démarrer le chronomètre
     */
    function startTimer() {
        stopTimer();
        
        gameState.timerInterval = setInterval(() => {
            gameState.timeRemaining--;
            updateTimerDisplay();
            
            if (gameState.timeRemaining <= 0) {
                stopTimer();
                onTimeUp();
            }
        }, 1000);
    }
    
    /**
     * Arrêter le chronomètre
     */
    function stopTimer() {
        if (gameState.timerInterval) {
            clearInterval(gameState.timerInterval);
            gameState.timerInterval = null;
        }
    }
    
    /**
     * Mettre à jour l'affichage du chronomètre
     */
    function updateTimerDisplay() {
        const timerText = document.getElementById('timerText');
        const timerProgress = document.getElementById('timerProgress');
        const timerContainer = document.querySelector('.bible-game-timer');
        
        if (timerText) {
            timerText.textContent = formatTime(Math.max(0, gameState.timeRemaining));
        }
        
        if (timerProgress) {
            const total = gameState.sessionData?.time_per_question || 60;
            const percent = Math.max(0, Math.min(1, gameState.timeRemaining / total));
            // offset = 283 * (1 - percent) pour que le cercle se vide progressivement
            const offset = 283 * (1 - percent);
            timerProgress.style.strokeDashoffset = offset;
            
            // Changer la couleur selon le temps restant
            timerProgress.classList.toggle('danger', percent <= 0.2);
            timerProgress.classList.toggle('warning', percent > 0.2 && percent <= 0.4);
        }
        
        if (timerContainer) {
            const total = gameState.sessionData?.time_per_question || 60;
            const threshold = Math.min(10, total * 0.15);
            timerContainer.classList.toggle('pulse', gameState.timeRemaining <= threshold && gameState.timeRemaining > 0);
        }
    }
    
    /**
     * Temps écoulé
     */
    function onTimeUp() {
        if (gameState.isSubmitting) return;
        
        playSound('timeout');
        showNotification('Temps écoulé !', 'warning');
        
        // Soumettre une réponse vide
        submitAnswer();
    }
    
    /**
     * Formater le temps
     */
    function formatTime(seconds) {
        if (typeof seconds !== 'number' || isNaN(seconds) || seconds < 0) {
            seconds = 0;
        }
        const mins = Math.floor(seconds / 60);
        const secs = Math.floor(seconds % 60);
        return `${mins}:${secs.toString().padStart(2, '0')}`;
    }
    
    /**
     * Jouer un son
     */
    function playSound(type) {
        if (!gameState.soundEnabled) {
            console.log('Sons désactivés');
            return;
        }
        
        if (!sounds || !sounds[type]) {
            console.warn(`Son '${type}' non trouvé`);
            return;
        }
        
        const sound = sounds[type];
        try {
            // Cloner pour permettre plusieurs lectures simultanées
            const clone = sound.cloneNode();
            clone.volume = 0.5;
            clone.play().then(() => {
                console.log(`Son '${type}' joué`);
            }).catch(err => {
                console.warn(`Impossible de jouer le son '${type}':`, err.message);
            });
        } catch (e) {
            console.warn('Erreur lecture son:', e);
        }
    }
    
    /**
     * Afficher les confettis
     */
    function showConfetti() {
        const container = document.createElement('div');
        container.style.cssText = 'position:fixed;top:0;left:0;width:100%;height:100%;pointer-events:none;overflow:hidden;z-index:9999;';
        document.body.appendChild(container);
        
        const colors = ['#ffd700', '#ff6b6b', '#4ecdc4', '#45b7d1', '#96ceb4', '#ff9f43', '#a55eea'];
        
        for (let i = 0; i < 80; i++) {
            const confetti = document.createElement('div');
            const color = colors[Math.floor(Math.random() * colors.length)];
            const left = Math.random() * 100;
            const delay = Math.random() * 2;
            const duration = Math.random() * 2 + 3;
            const size = Math.random() * 8 + 5;
            
            confetti.style.cssText = `
                position:absolute;
                left:${left}%;
                top:-20px;
                width:${size}px;
                height:${size}px;
                background:${color};
                border-radius:${Math.random() > 0.5 ? '50%' : '2px'};
                animation:confettiFall ${duration}s ease-out ${delay}s forwards;
            `;
            container.appendChild(confetti);
        }
        
        // Ajouter l'animation CSS si elle n'existe pas
        if (!document.getElementById('confetti-style')) {
            const style = document.createElement('style');
            style.id = 'confetti-style';
            style.textContent = `
                @keyframes confettiFall {
                    0% { transform: translateY(0) rotate(0deg); opacity: 1; }
                    100% { transform: translateY(100vh) rotate(720deg); opacity: 0; }
                }
            `;
            document.head.appendChild(style);
        }
        
        setTimeout(() => container.remove(), 6000);
    }
    
    /**
     * Afficher une erreur
     */
    function showError(message) {
        const container = document.getElementById('game-container');
        if (!container) return;
        
        container.innerHTML = `
            <div class="text-center text-danger">
                <h3>❌ Erreur</h3>
                <p>${escapeHtml(message)}</p>
                <a href="/bible-game" class="bible-game-btn bible-game-btn-secondary">Retour</a>
            </div>
        `;
    }
    
    /**
     * Afficher une notification
     */
    function showNotification(message, type = 'info') {
        // Supprimer les notifications existantes
        document.querySelectorAll('.bible-game-notification').forEach(n => n.remove());
        
        const notification = document.createElement('div');
        notification.className = `bible-game-notification bible-game-notification-${type}`;
        
        const icons = {
            success: '✅',
            error: '❌',
            warning: '⚠️',
            info: 'ℹ️'
        };
        
        const colors = {
            success: '#10b981',
            error: '#ef4444',
            warning: '#f59e0b',
            info: '#3b82f6'
        };
        
        notification.style.cssText = `
            position: fixed;
            top: 20px;
            right: 20px;
            padding: 12px 20px;
            background: ${colors[type] || colors.info};
            color: white;
            border-radius: 8px;
            box-shadow: 0 4px 12px rgba(0,0,0,0.15);
            z-index: 10000;
            display: flex;
            align-items: center;
            gap: 10px;
            animation: slideIn 0.3s ease-out;
            max-width: 300px;
        `;
        
        notification.innerHTML = `
            <span>${icons[type] || icons.info}</span>
            <span>${escapeHtml(message)}</span>
        `;
        
        // Ajouter l'animation si elle n'existe pas
        if (!document.getElementById('notification-style')) {
            const style = document.createElement('style');
            style.id = 'notification-style';
            style.textContent = `
                @keyframes slideIn {
                    from { transform: translateX(100%); opacity: 0; }
                    to { transform: translateX(0); opacity: 1; }
                }
                @keyframes slideOut {
                    from { transform: translateX(0); opacity: 1; }
                    to { transform: translateX(100%); opacity: 0; }
                }
            `;
            document.head.appendChild(style);
        }
        
        document.body.appendChild(notification);
        
        // Supprimer après 4 secondes
        setTimeout(() => {
            notification.style.animation = 'slideOut 0.3s ease-out forwards';
            setTimeout(() => notification.remove(), 300);
        }, 4000);
    }
    
    // API publique
    window.BibleGame = {
        init,
        selectBook,
        selectTeam,
        registerPlayer,
        updateSelection,
        submitAnswer,
        nextQuestion,
    };
    
    // Initialiser au chargement
    document.addEventListener('DOMContentLoaded', init);
    
})();
