/** @odoo-module **/

import { registry } from "@web/core/registry";
import { useService } from "@web/core/utils/hooks";

/**
 * Service pour gérer les appels API du jeu biblique
 */
export const bibleGameService = {
    dependencies: ["rpc", "notification"],
    
    start(env, { rpc, notification }) {
        return {
            /**
             * Récupérer les données d'une session
             */
            async getSession(sessionId) {
                try {
                    return await rpc("/bible-game/api/session/" + sessionId, {});
                } catch (error) {
                    notification.add("Erreur lors du chargement de la session", { type: "danger" });
                    throw error;
                }
            },

            /**
             * Récupérer une session par son code
             */
            async getSessionByCode(code) {
                try {
                    return await rpc("/bible-game/api/session/by-code/" + code, {});
                } catch (error) {
                    notification.add("Session non trouvée", { type: "danger" });
                    throw error;
                }
            },

            /**
             * Récupérer les données d'une question
             */
            async getQuestion(questionId) {
                try {
                    return await rpc("/bible-game/api/question/" + questionId, {});
                } catch (error) {
                    notification.add("Erreur lors du chargement de la question", { type: "danger" });
                    throw error;
                }
            },

            /**
             * Soumettre une réponse
             */
            async submitAnswer(questionId, playerName, answer, teamId = null, responseTime = 0) {
                try {
                    return await rpc("/bible-game/api/answer", {
                        question_id: questionId,
                        player_name: playerName,
                        answer: answer,
                        team_id: teamId,
                        response_time: responseTime,
                    });
                } catch (error) {
                    notification.add("Erreur lors de l'envoi de la réponse", { type: "danger" });
                    throw error;
                }
            },

            /**
             * Passer à la question suivante
             */
            async nextQuestion(sessionId) {
                try {
                    return await rpc("/bible-game/api/session/" + sessionId + "/next", {});
                } catch (error) {
                    notification.add("Erreur lors du passage à la question suivante", { type: "danger" });
                    throw error;
                }
            },

            /**
             * Mettre en pause la session
             */
            async pauseSession(sessionId) {
                try {
                    return await rpc("/bible-game/api/session/" + sessionId + "/pause", {});
                } catch (error) {
                    notification.add("Erreur lors de la mise en pause", { type: "danger" });
                    throw error;
                }
            },

            /**
             * Reprendre la session
             */
            async resumeSession(sessionId) {
                try {
                    return await rpc("/bible-game/api/session/" + sessionId + "/resume", {});
                } catch (error) {
                    notification.add("Erreur lors de la reprise", { type: "danger" });
                    throw error;
                }
            },

            /**
             * Récupérer la liste des livres bibliques
             */
            async getBooks() {
                try {
                    return await rpc("/bible-game/api/books", {});
                } catch (error) {
                    notification.add("Erreur lors du chargement des livres", { type: "danger" });
                    throw error;
                }
            },

            /**
             * Récupérer le classement
             */
            async getLeaderboard(limit = 20) {
                try {
                    return await rpc("/bible-game/api/leaderboard", { limit });
                } catch (error) {
                    notification.add("Erreur lors du chargement du classement", { type: "danger" });
                    throw error;
                }
            },

            /**
             * Enregistrer un joueur
             */
            async registerPlayer(name, email = null, teamId = null) {
                try {
                    return await rpc("/bible-game/api/register-player", {
                        name: name,
                        email: email,
                        team_id: teamId,
                    });
                } catch (error) {
                    notification.add("Erreur lors de l'enregistrement", { type: "danger" });
                    throw error;
                }
            },

            /**
             * Rejoindre une session
             */
            async joinSession(sessionId, playerId, teamId = null) {
                try {
                    return await rpc("/bible-game/api/session/" + sessionId + "/join", {
                        player_id: playerId,
                        team_id: teamId,
                    });
                } catch (error) {
                    notification.add("Erreur lors de la connexion à la session", { type: "danger" });
                    throw error;
                }
            },
        };
    },
};

registry.category("services").add("bibleGame", bibleGameService);
