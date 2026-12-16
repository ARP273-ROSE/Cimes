## Équivalence du dessin des skieurs des pistes entre deux versions, DANS LE MÊME JEU : le jeu à image fixe ne se rejoue
## pas à l'identique d'un lancement à l'autre (tâches sur les autres cœurs), alors chaque appel au dessin est fait deux
## fois sur le même état. Le nœud SkieursPistes reçoit, à son entrée dans l'arbre, une sous-classe de son script dont
## _dessiner et _dessiner_pied appellent la version en place, notent ce qu'elle a écrit (places des tampons des
## MultiMesh entre les compteurs d'avant et d'après, compteurs, dictionnaire rendu, agent, pieds relevés), remettent
## l'état d'avant, puis appellent la version de référence (corps de _dessiner et _dessiner_pied lus dans --ref) et
## comparent, valeur à valeur. Référence : par exemple la version d'avant un changement
## (git show <commit>:moteur/scripts/skieurs_pistes.gd > ref.gd).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_skieurs_poses.gd -- --mode=normal --depart=domaine \
##       --heure-jeu=2026-02-15T11:00 --station=X.cimes --ref=/chemin/ref.gd [--images=600]
## Sortie : « CIMES_SKIEURS_POSES {…} » (appels comparés, écarts, flottants comparés) ; code 1 si un écart, ou rien
## de comparé.
extends SceneTree
var _main: Node
var _f: int = 0
var _e: int = 0
var _n: int = 600
var _sous: GDScript = null
var _sp: Node = null


func _initialize() -> void:
	var ref: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			_n = maxi(1, int(a.trim_prefix("--images=")))
		if a.begins_with("--ref="):
			ref = a.trim_prefix("--ref=")
	var src: String = FileAccess.get_file_as_string(ref) if ref != "" else ""
	if src.is_empty():
		print("CIMES_SKIEURS_POSES {\"ok\": false, \"raison\": \"--ref illisible\"}")
		quit(1)
		return
	_sous = GDScript.new()
	_sous.source_code = _source_sous_classe(src)
	if _sous.reload() != OK:
		print("CIMES_SKIEURS_POSES {\"ok\": false, \"raison\": \"sous-classe non compilée\"}")
		quit(1)
		return
	node_added.connect(_sur_ajout)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


## Corps d'une fonction de premier niveau (jusqu'à la suivante, commentaires de tête de la suivante exclus).
static func _corps(src: String, nom: String) -> String:
	var a: int = src.find("\nfunc " + nom + "(")
	assert(a >= 0)
	var b: int = src.find("\nfunc ", a + 1)
	var t: String = src.substr(a + 1, (b if b >= 0 else src.length()) - a - 1)
	var lignes: PackedStringArray = t.split("\n")
	while lignes.size() > 1 and (lignes[-1].strip_edges() == "" or lignes[-1].begins_with("#")):
		lignes.remove_at(lignes.size() - 1)
	return "\n".join(lignes) + "\n"


static func _source_sous_classe(src: String) -> String:
	var d: String = _corps(src, "_dessiner").replace("func _dessiner(", "func _dessiner_ref(")
	var dp: String = _corps(src, "_dessiner_pied").replace("func _dessiner_pied(", "func _dessiner_pied_ref(")
	d = d.replace("_dessiner_pied(", "_dessiner_pied_ref(")
	return """extends "res://scripts/skieurs_pistes.gd"
var banc_appels: int = 0
var banc_ecarts: int = 0
var banc_flottants: int = 0
var banc_premier: String = ""


func _rangs(k: int, nc: Array) -> int:
	return int(nc[k]) if k < MM_SKIS else (2 * int(nc[5]) if k == MM_POSES else (2 * int(nc[6]) if k == MM_BOTTES else 2 * int(nc[4])))


func _ecrit(av: Array, ap: Array) -> Array:
	var out: Array = []
	for k in range(_tampons.size()):
		out.append((_tampons[k] as PackedFloat32Array).slice(_rangs(k, av) * 16, _rangs(k, ap) * 16))
	return out


func _comparer(quoi: String, nouv: Array, av: Array, n_c: Array, np: int, apres_n: Array, ref_x: Variant, nouv_x: Variant) -> void:
	banc_appels += 1
	var ref_ecrit: Array = _ecrit(av, n_c)
	var ok: bool = n_c == apres_n and ref_ecrit == nouv and str(ref_x) == str(nouv_x) and positions.size() == np
	for t in nouv:
		banc_flottants += (t as PackedFloat32Array).size()
	if not ok:
		banc_ecarts += 1
		if banc_premier == "":
			banc_premier = quoi + " n_c " + str(apres_n) + " / " + str(n_c)


func _dessiner(ag2: Dictionary, p2: Vector2, cap: float, roll: float, n_c: Array) -> Dictionary:
	var av: Array = n_c.duplicate()
	var ag_av: Dictionary = ag2.duplicate(true)
	var np0: int = positions.size()
	var r: Dictionary = super(ag2, p2, cap, roll, n_c)
	var ap: Array = n_c.duplicate()
	var nouv: Array = _ecrit(av, ap)
	var np: int = positions.size()
	var x_nouv: Array = [r, ag2.duplicate(true), positions.slice(np0)]
	n_c.assign(av)
	positions.resize(np0)
	ag2.clear()
	ag2.merge(ag_av.duplicate(true))
	var rr: Dictionary = _dessiner_ref(ag2, p2, cap, roll, n_c)
	_comparer("_dessiner", nouv, av, n_c, np, ap, [rr, ag2, positions.slice(np0)], x_nouv)
	return rr


func _dessiner_pied(ag: Dictionary, pos: Vector3, cap: float, phase: float, allure: float, n_c: Array) -> void:
	var av: Array = n_c.duplicate()
	var ag_av: Dictionary = ag.duplicate(true)
	var np0: int = positions.size()
	super(ag, pos, cap, phase, allure, n_c)
	var ap: Array = n_c.duplicate()
	var nouv: Array = _ecrit(av, ap)
	var np: int = positions.size()
	var x_nouv: Array = [ag.duplicate(true), positions.slice(np0)]
	n_c.assign(av)
	positions.resize(np0)
	ag.clear()
	ag.merge(ag_av.duplicate(true))
	_dessiner_pied_ref(ag, pos, cap, phase, allure, n_c)
	_comparer("_dessiner_pied", nouv, av, n_c, np, ap, [ag, positions.slice(np0)], x_nouv)


""" + d + "\n\n" + dp


## Le nœud des skieurs entre dans l'arbre (déjà préparé) : même état, script remplacé par la sous-classe.
func _sur_ajout(n: Node) -> void:
	if _sp != null or not (n is SkieursPistes) or n.get_script() == _sous:
		return
	var vals: Dictionary = {}
	for p in n.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			vals[p["name"]] = n.get(p["name"])
	n.set_script(_sous)
	for k in vals:
		n.set(k, vals[k])
	_sp = n


func _tick() -> void:
	_f += 1
	if _e == 0:
		if _main.mode_skieur and _main.skieur != null and _main.skieur.actif:
			_e = _f
		return
	if _f < _e + _n:
		return
	var ok: bool = _sp != null and int(_sp.banc_appels) > 0 and int(_sp.banc_ecarts) == 0
	print("CIMES_SKIEURS_POSES ", JSON.stringify({"ok": ok, "appels": _sp.banc_appels if _sp else 0,
		"ecarts": _sp.banc_ecarts if _sp else -1, "flottants": _sp.banc_flottants if _sp else 0,
		"premier_ecart": _sp.banc_premier if _sp else "", "images": _n}))
	quit(0 if ok else 1)
