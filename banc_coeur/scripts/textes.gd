extends Node
## Textes de l'interface, en français et en anglais.
##
## Une seule table : une clé sans l'une des deux langues fait échouer les tests
## (tests/test_textes.py), comme un texte affiché sans passer par `tr()`.

const LANGUES: PackedStringArray = ["fr", "en"]

const TABLE: Dictionary = {
	"TITRE": {"fr": "Cimes", "en": "Cimes"},
	"AUCUNE_STATION": {"fr": "Aucune station à charger. Lancez Cimes depuis son lanceur.", "en": "No resort to load. Start Cimes from its launcher."},
	"CHARGEMENT": {"fr": "Chargement de la station…", "en": "Loading the resort…"},
	"STATION": {"fr": "Station", "en": "Resort"},
	"DONNEES": {"fr": "Données", "en": "Data"},
	"LIGNES": {"fr": "Remontées", "en": "Lifts"},
	"VEHICULES": {"fr": "Véhicules", "en": "Carriers"},
	"RELIEF": {"fr": "Relief", "en": "Terrain"},
	"TUILES": {"fr": "tuiles", "en": "tiles"},
	"IMAGES": {"fr": "Images par seconde", "en": "Frames per second"},
	"MACHINE": {"fr": "Machine", "en": "Machine"},
	"FILS": {"fr": "fils de calcul", "en": "worker threads"},
	"SIGNE": {"fr": "paquet signé", "en": "signed package"},
	"NON_SIGNE": {"fr": "paquet NON signé (développement)", "en": "UNSIGNED package (development)"},
	"LIGNES_REFUSEES": {"fr": "Remontées refusées", "en": "Rejected lifts"},
	"AIDE": {
		"fr": "Z Q S D : avancer, gauche, reculer, droite   ·   A E : descendre, monter   ·   Maj : plus vite\nClic droit maintenu : regarder   ·   L : langue   ·   F1 : aide   ·   Échap : quitter",
		"en": "W A S D: forward, left, back, right   ·   Q E: down, up   ·   Shift: faster\nHold right click: look around   ·   L: language   ·   F1: help   ·   Esc: quit",
	},
	"ERREUR_TITRE": {"fr": "La station n'a pas pu être chargée", "en": "The resort could not be loaded"},
	"ERREUR_ES": {"fr": "Fichier de station introuvable ou illisible.", "en": "Resort file missing or unreadable."},
	"ERREUR_FORMAT": {"fr": "Ce fichier n'est pas un paquet de station Cimes de cette version.", "en": "This file is not a Cimes resort package of this version."},
	"ERREUR_TRONQUE": {"fr": "Le fichier de station est incomplet. Téléchargez-le de nouveau.", "en": "The resort file is incomplete. Download it again."},
	"ERREUR_LIMITE": {"fr": "Le fichier de station dépasse les tailles admises.", "en": "The resort file exceeds the allowed sizes."},
	"ERREUR_EMPREINTE": {"fr": "Le fichier de station est abîmé (empreinte fausse). Téléchargez-le de nouveau.", "en": "The resort file is damaged (wrong checksum). Download it again."},
	"ERREUR_NON_SIGNE": {"fr": "Ce paquet de station n'est pas signé : il est refusé.", "en": "This resort package is not signed: it is rejected."},
	"ERREUR_SIGNATURE": {"fr": "La signature de ce paquet de station est fausse : il est refusé.", "en": "The signature of this resort package is wrong: it is rejected."},
	"ERREUR_VALEUR": {"fr": "Le fichier de station contient une valeur hors limites.", "en": "The resort file contains an out-of-range value."},
	"ERREUR_JSON": {"fr": "La description de la station est illisible.", "en": "The resort description cannot be read."},
	"ERREUR_EXTENSION": {"fr": "Le cœur de calcul de Cimes est absent de cette installation.", "en": "The Cimes computing core is missing from this installation."},
}

var langue: String = "fr"


func _enter_tree() -> void:
	for code in LANGUES:
		var traduction := Translation.new()
		traduction.locale = code
		for cle: String in TABLE:
			traduction.add_message(cle, TABLE[cle][code])
		TranslationServer.add_translation(traduction)
	choisir("")


## Choisit la langue : « fr », « en », ou vide pour suivre le système (français si le système
## est en français, anglais sinon).
func choisir(demande: String) -> void:
	if demande in LANGUES:
		langue = demande
	else:
		langue = "fr" if OS.get_locale_language() == "fr" else "en"
	TranslationServer.set_locale(langue)


## Passe à l'autre langue.
func basculer() -> void:
	choisir("en" if langue == "fr" else "fr")
