extends SceneTree
## Essai des trains seuls (tests), sans la scène du jeu : l'annexe donnée est lue, contrôlée, et l'horaire de chaque
## ligne gardée est vérifié sur un cycle.
##   godot --headless --path moteur -s res://cimes/essai_trains.gd -- --trains=FICHIER.json
## Sortie : « CIMES_ESSAI_TRAINS {json} ».
const TrainsDomaine: GDScript = preload("res://cimes/trains_domaine.gd")
var _trains: Node = null


func _initialize() -> void:
	var chemin: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--trains="):
			chemin = a.trim_prefix("--trains=")
	DonneesStation.fichiers = {"trains.json": FileAccess.get_file_as_bytes(chemin)}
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
		bilan.append({"cle": l["cle"], "longueur": l["L"], "arrets": (l["stops"] as Array).size(), "rames": l["n_rames"],
			"evitements": (l["boucles"] as Array).size(), "hors": c["hors"], "v_max": c["v_max"], "conflit": c["conflit"],
			"cremaillere": l["cremaillere"], "maillages": maillages, "voitures": _trains.rames.size() * 2})
	print("CIMES_ESSAI_TRAINS ", JSON.stringify(bilan))
	quit(0)
	return true
