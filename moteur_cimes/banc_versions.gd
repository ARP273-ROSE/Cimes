## Choix de version d'une remontée (VersionsRemontees), de bout en bout sur un PC à écran :
##   --phase=1 : panneaux photographiés, --choix=clé choisi, écrit et relu, puis un second jeu lancé avec les arguments de
##   relance du bouton (VersionsRemontees.arguments_relance) et « --relancee » : il note dans user://banc_versions.txt ce
##   qu'il a posé et se ferme — de force au bout de VIE_MAXI s. Ce banc attend sa fin, remet le choix par défaut et
##   compare. (28/12/2026 : la relance sur place laissait un jeu ouvert, qui bloquait la file du PC. Le bouton du joueur,
##   lui, n'est pas changé.)
##   --phase=2 : ménage seul, après un essai interrompu (notes imprimées, choix par défaut remis).
##   godot --path moteur -s cimes/banc_versions.gd -- --mode=normal --station=X.cimes --phase=1 --groupe=perdrix --choix=tcd6_perdrix --capture=DOSSIER
extends SceneTree

const NOTES: String = "user://banc_versions.txt"
const SAUVEGARDE: String = "user://banc_versions_choix.sauve"   # choix du joueur, remis à la fin
const VIE_MAXI: float = 60.0            # s : vie du jeu relancé
var _pid: int = -1
var _depuis: int = 0
var _relancee: bool = false
var _garde: Thread = null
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
		_remettre_choix()
		quit(0)
		return
	_relancee = "--relancee" in OS.get_cmdline_user_args()
	if _relancee:
		# (sur un fil : tient même si le chargement ou la fermeture ne rend plus la main)
		_garde = Thread.new()
		_garde.start(func() -> void:
			OS.delay_msec(int(VIE_MAXI * 1000.0))
			OS.kill(OS.get_process_id()))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


## Le choix du joueur, tel qu'il était avant l'essai (aucun fichier : aucun choix).
func _remettre_choix() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(VersionsRemontees.FICHIER))
	if FileAccess.file_exists(SAUVEGARDE):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(SAUVEGARDE), ProjectSettings.globalize_path(VersionsRemontees.FICHIER))


func _photo(nom: String) -> void:
	if _a.has("--capture") and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(_a["--capture"])
		get_root().get_texture().get_image().save_png(String(_a["--capture"]).path_join(nom + ".png"))


## Panneau : deux boutons, celui de l'époque en place enfoncé, l'autre non.
func _verifier_panneau() -> void:
	var a: Button = _cl.find_child("Anciennes", true, false) as Button
	var b: Button = _cl.find_child("Actuelles", true, false) as Button
	var bon: bool = a != null and b != null and a.button_pressed == VersionsRemontees.posee_partout(true) \
		and b.button_pressed == VersionsRemontees.posee_partout(false) and a.button_pressed != b.button_pressed
	print("PANNEAU ", "OK" if bon else "ECHEC")


func _lignes() -> Array:
	var out: Array = []
	for l in _main.remontees.lignes:
		if String(l[0].nom_ligne).to_lower().begins_with(String(_a.get("--groupe", "perdrix"))):
			out.append("%s %d m, %s" % [l[0].nom_ligne, roundi(l[0].longueur_boucle * 0.5), l[0].get("famille")])
	return out


## Attente du jeu relancé, puis bilan et ménage.
func _attendre() -> void:
	var age: float = (Time.get_ticks_msec() - _depuis) / 1000.0
	if OS.is_process_running(_pid) and age < VIE_MAXI + 15.0:
		return
	if OS.is_process_running(_pid):
		OS.kill(_pid)
	var notes: String = FileAccess.get_file_as_string(NOTES)
	print("NOTES ", notes)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(NOTES))
	_remettre_choix()
	var ok: bool = false
	for l in notes.split("\n"):
		if l.begins_with("RELANCÉ "):
			var d: Variant = JSON.parse_string(l.trim_prefix("RELANCÉ "))
			ok = d is Dictionary and JSON.stringify(d.get("posees")).contains(String(_a.get("--choix", "?")))
	print("BANC_VERSIONS %s — jeu relancé fermé après %.0f s, choix du joueur remis" % ["OK" if ok else "ECHEC : version choisie non posée", age])
	_pid = -1
	_f = -1000000000
	FinBanc.quitter(self, _main, 0 if ok else 1)


func _tick() -> void:
	_f += 1
	if _pid > 0:
		_attendre()
		return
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
	if _relancee:
		var fn: FileAccess = FileAccess.open(NOTES, FileAccess.READ_WRITE)
		fn.seek_end()
		fn.store_line("RELANCÉ " + etat)
		fn.close()
		_f = -1000000000
		OS.kill(OS.get_process_id())          # (notes écrites : sa fermeture n'est pas l'objet du banc)
		return
	match _e:
		0:
			print("AVANT ", etat)
			_cl = PanneauHeure.ouvrir_versions(_main)
		1:
			_photo("remontees_epoque")
			_verifier_panneau()
		2:
			_photo("remontees_epoque_choisi")
			_cl.queue_free()
			_cl = PanneauHeure.ouvrir(_main)
		3:
			_photo("heure_du_jeu")
			_cl.queue_free()
		4:
			_photo("boutons")
			if FileAccess.file_exists(VersionsRemontees.FICHIER) and not FileAccess.file_exists(SAUVEGARDE):
				DirAccess.copy_absolute(ProjectSettings.globalize_path(VersionsRemontees.FICHIER), ProjectSettings.globalize_path(SAUVEGARDE))
			VersionsRemontees.choisir_epoque(choix != VersionsRemontees._cle_epoque(g, false))
			print("CHOISI ", VersionsRemontees.choisie(g), " à relancer ", VersionsRemontees.a_relancer(), " ", FileAccess.get_file_as_string(VersionsRemontees.FICHIER).replace("\n", " "))
			var fn: FileAccess = FileAccess.open(NOTES, FileAccess.WRITE)
			fn.store_line("AVANT " + etat)
			fn.close()
			var args: PackedStringArray = VersionsRemontees.arguments_relance()
			args.append("--relancee")
			print("RELANCE ", args)
			_depuis = Time.get_ticks_msec()
			_pid = OS.create_process(OS.get_executable_path(), args)
	_e += 1
