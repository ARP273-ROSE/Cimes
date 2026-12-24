extends SceneTree
## Essai des trains seuls (tests), sans la scène du jeu : l'annexe donnée est lue, contrôlée, et l'horaire de chaque
## ligne gardée est vérifié sur un cycle.
##   godot --headless --path moteur -s res://cimes/essai_trains.gd -- --trains=FICHIER.json [--edifices=FICHIER.json]
## Sortie : « CIMES_ESSAI_TRAINS {json} », et « CIMES_EDIFICES {json} » (edifices_domaine.gd) si une annexe d'édifices est donnée.
const TrainsDomaine: GDScript = preload("res://cimes/trains_domaine.gd")
const EdificesDomaine: GDScript = preload("res://cimes/edifices_domaine.gd")
var _trains: Node = null


func _initialize() -> void:
	var chemin: String = ""
	var edifices: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--trains="):
			chemin = a.trim_prefix("--trains=")
		elif a.begins_with("--edifices="):
			edifices = a.trim_prefix("--edifices=")
	DonneesStation.fichiers = {"trains.json": FileAccess.get_file_as_bytes(chemin)}
	if edifices != "":
		DonneesStation.fichiers["edifices.json"] = FileAccess.get_file_as_bytes(edifices)
		var e: Node3D = EdificesDomaine.new()
		get_root().add_child(e)
		e.preparer(null)
	_trains = TrainsDomaine.new()
	get_root().add_child(_trains)
	_trains.preparer(Node.new())


func _process(_duree: float) -> bool:
	if not _trains.pret:
		return false
	var bilan: Array = []
	for l in _trains.lignes:
		var c: Dictionary = _trains.controler(l)
		var maillages: int = 0
		for n in _trains.get_children():
			if n is MeshInstance3D:
				maillages += 1
		var cavernes: Array = []
		for q in _trains.quais_corriges:
			if String(q).begins_with(String(l["cle"]) + " ") and String(q).contains(" : caverne de "):
				cavernes.append(String(q))
		bilan.append({"fermes": (l["fermes"] as Array).size(), "cavernes": cavernes, "cle": l["cle"], "longueur": l["L"], "arrets": (l["stops"] as Array).size(), "rames": l["n_rames"],
			"evitements": (l["boucles"] as Array).size(), "hors": c["hors"], "v_max": c["v_max"], "conflit": c["conflit"],
			"cremaillere": l["cremaillere"], "maillages": maillages, "plancher": l["plancher"], "demi_rame": l["demi_rame"],
			"fils": int((l["catenaire"] as Dictionary).get("fils", 0)), "girouette": String(l["desc"].get("girouette", "")), "voitures": _trains.rames.size() * 2})
	print("CIMES_ESSAI_TRAINS ", JSON.stringify(bilan))
	quit(0)
	return true
