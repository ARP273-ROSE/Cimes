## Choix de version d'une remontée (VersionsRemontees), de bout en bout sur un PC à écran :
##   --phase=1 : panneaux photographiés, --choix=clé choisi, écrit et relu, puis VRAIE relance du jeu (celle du bouton) ;
##   le jeu relancé reprend les mêmes arguments, trouve user://banc_versions.txt et y note ce qu'il a posé, puis se ferme ;
##   --phase=2 (autre lancement, ensuite) : imprime ces notes et remet le choix par défaut.
##   godot --path moteur -s cimes/banc_versions.gd -- --mode=normal --station=X.cimes --phase=1 --groupe=perdrix --choix=tcd6_perdrix --capture=DOSSIER
extends SceneTree

const NOTES: String = "user://banc_versions.txt"
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _e: int = 0
var _a: Dictionary = {}
var _cl: CanvasLayer = null


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			_a[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if _a.get("--phase", "1") == "2":
		print("NOTES ", FileAccess.get_file_as_string(NOTES) if FileAccess.file_exists(NOTES) else "aucune : le jeu relancé n'est pas arrivé au bout")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(NOTES))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(VersionsRemontees.FICHIER))
		quit(0)
		return
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _photo(nom: String) -> void:
	if _a.has("--capture") and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(_a["--capture"])
		get_root().get_texture().get_image().save_png(String(_a["--capture"]).path_join(nom + ".png"))


func _lignes() -> Array:
	var out: Array = []
	for l in _main.remontees.lignes:
		if String(l[0].nom_ligne).to_lower().begins_with(String(_a.get("--groupe", "perdrix"))):
			out.append("%s %d m, %s" % [l[0].nom_ligne, roundi(l[0].longueur_boucle * 0.5), l[0].get("famille")])
	return out


func _tick() -> void:
	_f += 1
	if _main.get("relief") == null or not _main.relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 240 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret or _f % 60 != 0:
		return
	var g: String = _a.get("--groupe", "perdrix")
	var choix: String = _a.get("--choix", "")
	var etat: String = JSON.stringify({"station": DonneesStation.id_station, "posees": VersionsRemontees.posees, "lignes_du_groupe": _lignes(),
		"anciennes_pistes": PistesPlus.anciennes.size(), "arguments": OS.get_cmdline_args() + OS.get_cmdline_user_args(), "ecran": DisplayServer.window_get_mode()})
	if FileAccess.file_exists(NOTES):
		var fn: FileAccess = FileAccess.open(NOTES, FileAccess.READ_WRITE)
		fn.seek_end()
		fn.store_line("RELANCÉ " + etat)
		fn.close()
		_f = -1000000000
		quit(0)
		return
	match _e:
		0:
			print("AVANT ", etat)
			_cl = PanneauHeure.ouvrir_versions(_main)
		1:
			_photo("remontees_epoque")
			_cl.queue_free()
			_cl = PanneauHeure.ouvrir(_main)
		2:
			_photo("heure_du_jeu")
			_cl.queue_free()
		3:
			_photo("boutons")
			VersionsRemontees.choisir(g, choix)
			print("CHOISI ", VersionsRemontees.choisie(g), " à relancer ", VersionsRemontees.a_relancer(), " ", FileAccess.get_file_as_string(VersionsRemontees.FICHIER).replace("\n", " "))
			var fn: FileAccess = FileAccess.open(NOTES, FileAccess.WRITE)
			fn.store_line("AVANT " + etat)
			fn.close()
			print("RELANCE ", VersionsRemontees.arguments_relance())
			_f = -1000000000
			VersionsRemontees.relancer(self)
	_e += 1
