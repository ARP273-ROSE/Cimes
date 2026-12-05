## Banc des données de station (DonneesStation) : le fichier livré passe son schéma en entier, les types rendus sont
## ceux que le moteur attend, et une table mal formée est refusée en bloc sans toucher aux autres.
##   godot --headless --path moteur -s cimes/banc_donnees.gd
extends SceneTree

var _ok: bool = true


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _essai(tables: Dictionary) -> bool:
	var chemin: String = OS.get_temp_dir().path_join("cimes_banc_donnees.json")
	var f: FileAccess = FileAccess.open(chemin, FileAccess.WRITE)
	f.store_string(JSON.stringify({"tables": tables}))
	f.close()
	var r: bool = DonneesStation.charger(chemin)
	DirAccess.remove_absolute(chemin)
	return r


func _initialize() -> void:
	_verif("fichier de la station accepté en entier", DonneesStation.charger(DonneesStation.FICHIER), str(DonneesStation.refus))
	var n_pleines: int = 0
	for n in DonneesStation.SCHEMAS:
		if not DonneesStation.table(n).is_empty():
			n_pleines += 1
	_verif("tables lues", n_pleines >= 20, "%d non vides sur %d" % [n_pleines, DonneesStation.SCHEMAS.size()])
	var tetes: Dictionary = DonneesStation.table("TETES_IMPOSEES")
	var ok_types: bool = not tetes.is_empty()
	for cle in tetes:
		for k in tetes[cle]:
			ok_types = ok_types and k is int and tetes[cle][k] is float
	_verif("têtes imposées : rang entier, hauteur décimale", ok_types)
	var compos: Dictionary = DonneesStation.table("COMPOS_IMPOSEES")
	var ok_galets: bool = not compos.is_empty()
	for cle in compos:
		for k in compos[cle]:
			var c: Variant = compos[cle][k]
			for paire in (c if c is Array else (c as Dictionary).values()[0]):
				ok_galets = ok_galets and paire[0] is int and paire[1] is String
	_verif("compositions de balanciers : nombres de galets entiers", ok_galets)
	# refus : chaque écart de forme rejette la table, et elle seule
	_verif("refus : texte à la place d'un nombre", not _essai({"AVANCES_AVAL": {"x": "42"}}) and DonneesStation.table("AVANCES_AVAL").is_empty())
	_verif("refus : rang de pylône non entier", not _essai({"TETES_IMPOSEES": {"x": {"1.5": 3.0}}}))
	_verif("refus : suite trop courte", not _essai({"ARASEMENTS": [["x", 1.0, 2.0]]}))
	_verif("refus : champ en trop", not _essai({"PYLONES_AJOUTES": {"x": [{"f": 0.5, "retour": true, "script": "y"}]}}))
	_verif("refus : nombre non fini", not _essai({"RECULS_AMONT": {"x": 1e999}}))
	_verif("refus : liste à la place d'un dictionnaire", not _essai({"TEINTES_CABINES": ["gris"]}))
	_verif("une table refusée n'emporte pas les autres", not _essai({"DEUX_SENS": ["a"], "JUMELAGES": "non"}) and DonneesStation.table("DEUX_SENS") == ["a"] and DonneesStation.refus.has("JUMELAGES"))
	_verif("table inconnue ignorée", _essai({"INCONNUE": [1, 2], "DEUX_SENS": []}))
	_verif("fichier absent : tables vides, pas d'arrêt", not DonneesStation.charger("res://data/station/absent.json") and DonneesStation.table("PALIERS").is_empty())
	DonneesStation.charger(DonneesStation.FICHIER)
	print("BANC_DONNEES " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)
