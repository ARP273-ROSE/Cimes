extends SceneTree
## Essai des courses d'une station : `courses.json` contrôlé à la lecture (tests/test_courses_moteur.py).
##   godot --headless --path moteur -s res://cimes/essai_courses.gd -- [--dossier=DOSSIER]
## Sans --dossier : dossier du moteur. Avec : une station ouverte dont les fichiers posés sont ceux du dossier.
## Écrit « CIMES_ESSAI_COURSES {…} ».


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dossier="):
			var d: String = a.trim_prefix("--dossier=")
			DonneesStation.dossier_pose = d
			DonneesStation.noms_poses = DirAccess.get_files_at(d)
			DonneesStation.fichiers = {}
	var courses: Array = []
	var jours: Array = [0, 2, 4, 7]
	for c in TracesCourse.liste():
		var editions: Dictionary = {}
		var partants: int = 0
		for j in jours:
			var ed: Array = TracesCourse._edition(c, j)
			if not ed.is_empty():
				editions[String(ed[0])] = true
				partants = maxi(partants, (ed[2] as Array).size())
		var zz: Vector2 = TracesCourse._altitudes(c, TracesCourse._edition(c, 0))
		courses.append({"nom": c["nom"], "disc": c["disc"], "jour": c["jour"], "pistes": c["pistes"], "editions": editions.size(),
			"partants": partants, "z0": zz.x, "z1": zz.y, "axe": (c["axe"] as PackedVector2Array).size() if c.has("axe") else 0})
	print("CIMES_ESSAI_COURSES " + JSON.stringify(courses))
	quit(0)
