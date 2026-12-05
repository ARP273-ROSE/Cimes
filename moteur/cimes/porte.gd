extends Node
## Porte d'entrée de Cimes dans le moteur 3D : avant toute scène, la station demandée
## (--station=fichier.cimes) est vérifiée par le cœur Rust — signature, empreintes, décodage.
## Refusée, le moteur s'arrête (code 3) sans rien charger. Sans --station, le moteur ne démarre
## que depuis les sources (bancs, essais) ; un moteur exporté l'exige.
##
## La station vérifiée reste disponible ici (CimesPorte.station) pour les scripts du moteur.

const CLES_PUBLIQUES: PackedStringArray = [
	"7f6231ad1b135a0273e3acb33de94e4ce88f0cdeb074fef600ec2b52b7d587a2",
]

var station: Object = null
var profil: Dictionary = {}
var code_refus: String = ""


func _enter_tree() -> void:
	# données de la station : lues une fois, ici, avant toute scène et tout fil de construction. Sans station
	# demandée (bancs, essais depuis les sources) : celles du dossier du moteur ; avec : celles du paquet vérifié.
	DonneesStation.charger(DonneesStation.FICHIER)
	var chemin: String = ""
	var developpement: bool = false
	for mot in OS.get_cmdline_user_args():
		if mot.begins_with("--station="):
			chemin = mot.trim_prefix("--station=")
		elif mot == "--dev":
			developpement = true
	var exporte: bool = OS.has_feature("template")
	if not ClassDB.class_exists(&"CimesStation"):
		if exporte or not chemin.is_empty():
			_refuser("extension")
		return
	var memoire: int = int(OS.get_memory_info().get("physical", 0)) / 1048576
	profil = ClassDB.class_call_static(&"CimesHote", &"profil", memoire)
	profil["fils_en_vigueur"] = ClassDB.class_call_static(&"CimesHote", &"configurer_fils", int(profil["fils_calcul"]))
	if chemin.is_empty():
		if exporte:
			_refuser("aucune_station")
		return
	var ouverte: Object = ClassDB.instantiate(&"CimesStation")
	var code: String = ouverte.ouvrir(chemin, CLES_PUBLIQUES, developpement)
	if not code.is_empty():
		_refuser(code)
		return
	station = ouverte
	var domaine: PackedByteArray = station.donnees_moteur("domaine.json")
	if domaine.is_empty():
		DonneesStation.vider()       # (station sans exception : les données d'un autre lieu ne lui servent pas)
	elif not DonneesStation.charger_texte(domaine.get_string_from_utf8(), "moteur/domaine.json du paquet"):
		# (données refusées par leur schéma : la station est refusée, on ne lance pas un lieu à moitié décrit)
		_refuser("donnees_moteur")
		return
	print("CIMES_PORTE ", JSON.stringify({"ok": true, "station": station.descripteur().get("id", ""),
			"signe": station.est_signe(), "lignes": station.nombre_lignes(), "fils": profil["fils_en_vigueur"]}))


func _refuser(code: String) -> void:
	code_refus = code
	print("CIMES_PORTE ", JSON.stringify({"ok": false, "code": code}))
	push_error("Cimes : station refusée (%s)" % code)
	get_tree().quit(3)
