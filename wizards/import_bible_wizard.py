# -*- coding: utf-8 -*-

from odoo import models, fields, api, _
from odoo.exceptions import UserError, ValidationError
import json
import base64
import logging

_logger = logging.getLogger(__name__)


class ImportBibleWizard(models.TransientModel):
    _name = 'bible.import.wizard'
    _description = 'Assistant d\'importation de la Bible'

    file = fields.Binary(string='Fichier JSON', required=True, 
                         help="Fichier JSON contenant les versets de la Bible")
    filename = fields.Char(string='Nom du fichier')
    replace_existing = fields.Boolean(
        string='Remplacer les données existantes',
        default=False,
        help="Si coché, tous les versets existants seront supprimés avant l'import. "
             "Attention: cette action est irréversible!"
    )
    skip_duplicates = fields.Boolean(
        string='Ignorer les doublons',
        default=True,
        help="Si coché, les versets déjà existants seront ignorés au lieu de générer une erreur."
    )
    
    # Statistiques après import
    books_created = fields.Integer(string='Livres créés', readonly=True)
    books_updated = fields.Integer(string='Livres mis à jour', readonly=True)
    verses_created = fields.Integer(string='Versets créés', readonly=True)
    verses_skipped = fields.Integer(string='Versets ignorés', readonly=True)
    import_status = fields.Text(string='Statut', readonly=True)
    import_errors = fields.Text(string='Erreurs', readonly=True)
    
    # État
    state = fields.Selection([
        ('draft', 'Sélection du fichier'),
        ('confirm', 'Confirmation'),
        ('done', 'Terminé'),
        ('error', 'Erreur'),
    ], string='État', default='draft')
    
    # Prévisualisation
    preview_count = fields.Integer(string='Nombre de versets détectés', readonly=True)
    preview_books = fields.Text(string='Livres détectés', readonly=True)

    @api.constrains('file')
    def _check_file(self):
        for wizard in self:
            if wizard.file and wizard.filename:
                if not wizard.filename.lower().endswith('.json'):
                    raise ValidationError(_("Le fichier doit être au format JSON (.json)"))

    @api.onchange('file', 'filename')
    def _onchange_file(self):
        """Prévisualiser le contenu du fichier"""
        if self.file:
            try:
                file_content = base64.b64decode(self.file)
                data = json.loads(file_content.decode('utf-8'))
                
                if 'verses' not in data:
                    self.preview_count = 0
                    self.preview_books = _("Format invalide: clé 'verses' non trouvée")
                    return
                
                verses_data = data['verses']
                self.preview_count = len(verses_data)
                
                # Extraire les noms de livres uniques
                book_names = set()
                for verse in verses_data[:1000]:  # Limiter pour les gros fichiers
                    book_name = verse.get('book_name', '')
                    if book_name:
                        book_names.add(book_name)
                
                if len(verses_data) > 1000:
                    book_names_list = sorted(book_names)[:10]
                    self.preview_books = ", ".join(book_names_list) + f"... (et plus)"
                else:
                    self.preview_books = ", ".join(sorted(book_names))
                    
            except json.JSONDecodeError:
                self.preview_count = 0
                self.preview_books = _("Erreur: fichier JSON invalide")
            except Exception as e:
                self.preview_count = 0
                self.preview_books = _("Erreur: %s") % str(e)

    def action_preview(self):
        """Prévisualiser l'import"""
        self.ensure_one()
        self._onchange_file()
        self.state = 'confirm'
        return self._return_wizard_action()

    def action_import(self):
        """Importer la Bible depuis le fichier JSON"""
        self.ensure_one()
        
        if not self.file:
            raise UserError(_("Veuillez sélectionner un fichier JSON"))
        
        errors = []
        
        try:
            # Décoder le fichier
            file_content = base64.b64decode(self.file)
            data = json.loads(file_content.decode('utf-8'))
        except json.JSONDecodeError as e:
            self.state = 'error'
            self.import_errors = _("Erreur de parsing JSON: %s") % str(e)
            return self._return_wizard_action()
        except Exception as e:
            self.state = 'error'
            self.import_errors = _("Erreur lors de la lecture du fichier: %s") % str(e)
            return self._return_wizard_action()
        
        # Valider la structure
        if 'verses' not in data:
            self.state = 'error'
            self.import_errors = _("Le fichier JSON doit contenir une clé 'verses' avec la liste des versets.")
            return self._return_wizard_action()
        
        verses_data = data['verses']
        if not isinstance(verses_data, list):
            self.state = 'error'
            self.import_errors = _("La clé 'verses' doit être une liste de versets.")
            return self._return_wizard_action()
        
        if not verses_data:
            self.state = 'error'
            self.import_errors = _("La liste des versets est vide.")
            return self._return_wizard_action()
        
        # Valider le premier élément (avec plusieurs variations de format)
        first_verse = verses_data[0]
        # Supporter les deux formats: book/book_name ou book_number/name
        required_keys_option1 = {'book', 'book_name', 'chapter', 'verse', 'text'}
        required_keys_option2 = {'book_number', 'name', 'chapter', 'verse', 'text'}
        
        has_option1 = all(k in first_verse for k in required_keys_option1)
        has_option2 = all(k in first_verse for k in required_keys_option2)
        
        if not has_option1 and not has_option2:
            missing_keys = required_keys_option1 - set(first_verse.keys())
            self.state = 'error'
            self.import_errors = _("Clés manquantes dans les versets: %s\nFormat attendu: book, book_name, chapter, verse, text") % ', '.join(missing_keys)
            return self._return_wizard_action()
        
        # Supprimer les données existantes si demandé
        if self.replace_existing:
            _logger.warning("Suppression de toutes les données bibliques existantes")
            self.env['bible.verse'].search([]).unlink()
            self.env['bible.book'].search([]).unlink()
        
        # Importer les données
        Book = self.env['bible.book']
        Verse = self.env['bible.verse']
        
        books_cache = {}
        books_created = 0
        books_updated = 0
        verses_created = 0
        verses_skipped = 0
        batch_size = 500
        verse_vals_list = []
        
        _logger.info("Début de l'import de %d versets", len(verses_data))
        
        for i, verse_data in enumerate(verses_data):
            try:
                # Supporter les deux formats de données
                book_num = verse_data.get('book') or verse_data.get('book_number')
                book_name = (verse_data.get('book_name') or verse_data.get('name', '')).strip()
                
                if not book_num or not book_name:
                    errors.append(_("Ligne %d: livre manquant") % (i + 1))
                    continue
                
                # Convertir en int si nécessaire
                try:
                    book_num = int(book_num)
                except (ValueError, TypeError):
                    errors.append(_("Ligne %d: numéro de livre invalide") % (i + 1))
                    continue
                
                chapter = verse_data.get('chapter')
                verse = verse_data.get('verse')
                text = verse_data.get('text', '').strip()
                
                if not chapter or not verse:
                    errors.append(_("Ligne %d: chapitre ou verset manquant") % (i + 1))
                    continue
                
                if not text:
                    errors.append(_("Ligne %d: texte vide") % (i + 1))
                    continue
                
                # Créer ou obtenir le livre
                if book_num not in books_cache:
                    book = Book.search([('sequence', '=', book_num)], limit=1)
                    if not book:
                        book = Book.create({
                            'name': book_name,
                            'sequence': book_num,
                        })
                        books_created += 1
                    else:
                        # Mettre à jour le nom si différent
                        if book.name != book_name:
                            book.name = book_name
                            books_updated += 1
                    books_cache[book_num] = book.id
                
                # Vérifier si le verset existe déjà
                if self.skip_duplicates:
                    existing = Verse.search([
                        ('book_id', '=', books_cache[book_num]),
                        ('chapter', '=', chapter),
                        ('verse', '=', verse),
                    ], limit=1)
                    if existing:
                        verses_skipped += 1
                        continue
                
                # Préparer les données du verset
                verse_vals = {
                    'book_id': books_cache[book_num],
                    'chapter': chapter,
                    'verse': verse,
                    'text': text,
                }
                verse_vals_list.append(verse_vals)
                
                # Import par batch
                if len(verse_vals_list) >= batch_size:
                    try:
                        Verse.create(verse_vals_list)
                        verses_created += len(verse_vals_list)
                        _logger.info("Importé %d versets...", verses_created)
                    except Exception as e:
                        errors.append(_("Erreur batch à partir de la ligne %d: %s") % (i + 1, str(e)))
                    verse_vals_list = []
                    
            except Exception as e:
                errors.append(_("Ligne %d: %s") % (i + 1, str(e)))
        
        # Importer les versets restants
        if verse_vals_list:
            try:
                Verse.create(verse_vals_list)
                verses_created += len(verse_vals_list)
            except Exception as e:
                errors.append(_("Erreur batch final: %s") % str(e))
        
        self.books_created = books_created
        self.books_updated = books_updated
        self.verses_created = verses_created
        self.verses_skipped = verses_skipped
        
        if errors:
            self.import_errors = "\n".join(errors[:50])  # Limiter à 50 erreurs
            if len(errors) > 50:
                self.import_errors += _("\n... et %d autres erreurs") % (len(errors) - 50)
        
        self.import_status = _(
            "Import terminé!\n\n"
            "📚 Livres créés: %d\n"
            "📖 Livres mis à jour: %d\n"
            "📝 Versets importés: %d\n"
            "⏭️ Versets ignorés (doublons): %d\n"
            "⚠️ Erreurs: %d"
        ) % (books_created, books_updated, verses_created, verses_skipped, len(errors))
        
        self.state = 'done'
        
        _logger.info("Import terminé: %d livres créés, %d versets, %d erreurs", 
                     books_created, verses_created, len(errors))
        
        return self._return_wizard_action()

    def _return_wizard_action(self):
        """Retourner l'action pour réafficher le wizard"""
        return {
            'type': 'ir.actions.act_window',
            'name': _('Import de la Bible'),
            'res_model': 'bible.import.wizard',
            'res_id': self.id,
            'view_mode': 'form',
            'target': 'new',
        }

    def action_close(self):
        """Fermer l'assistant"""
        return {'type': 'ir.actions.act_window_close'}

    def action_view_books(self):
        """Voir les livres importés"""
        return {
            'type': 'ir.actions.act_window',
            'name': _('Livres bibliques'),
            'res_model': 'bible.book',
            'view_mode': 'tree,form',
        }

    def action_view_verses(self):
        """Voir les versets importés"""
        return {
            'type': 'ir.actions.act_window',
            'name': _('Versets'),
            'res_model': 'bible.verse',
            'view_mode': 'tree,form',
        }

    def action_restart(self):
        """Recommencer l'import"""
        self.write({
            'state': 'draft',
            'file': False,
            'filename': False,
            'books_created': 0,
            'books_updated': 0,
            'verses_created': 0,
            'verses_skipped': 0,
            'import_status': False,
            'import_errors': False,
            'preview_count': 0,
            'preview_books': False,
        })
        return self._return_wizard_action()
