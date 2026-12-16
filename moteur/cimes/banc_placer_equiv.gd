## Équivalence de la pose des véhicules (LigneRemontee._placer, VehiculeRemontee.balancer et inclinaison) entre deux
## versions, DANS LE MÊME JEU (deux lancements ne se rejouent pas à l'identique) : chaque appel à _placer est fait par
## la version en place, l'état du véhicule noté (variables, transformées locales et visibilité de toutes ses pièces,
## corps de collision), remis comme avant, puis refait par la version de référence et comparé octet à octet.
## Référence : --ref-ligne=ligne_remontee.gd et --ref-vehicule=vehicule_remontee.gd d'une autre version (git show) ;
## les lignes (classe LigneRemontee elle-même) et les véhicules reçoivent, à leur entrée dans l'arbre, une sous-classe
## de leur script portant les corps de référence. Pendant le relevé, arrêt d'urgence de toutes ces lignes puis
## redémarrage : câble élastique (s_pose = s + écart) et pendules sollicités. --sans-noyau : toutes les lignes en
## GDScript (chemin de la page web), sinon seules celles que le module C++ ne prend pas (TKD, 3S…).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_placer_equiv.gd -- --mode=normal --depart=domaine \
##       --heure-jeu=2026-02-15T11:00 --station=X.cimes --ref-ligne=… --ref-vehicule=… [--images=240] [--sans-noyau]
## Sortie : « CIMES_PLACER_EQUIV {…} » ; code 1 si un écart ou rien de comparé.
extends SceneTree
var _main: Node
var _f: int = 0
var _e: int = 0
var _n: int = 240
var _k: int = 0
var _sous_l: GDScript = null
var _sous_v: GDScript = null
var _base_l: Script = preload("res://scripts/ligne_remontee.gd")
var _base_v: Script = preload("res://scripts/vehicule_remontee.gd")
var res: Dictionary = {"appels": 0, "ecarts": 0, "familles": {}, "premier_ecart": "", "ecart_elastique_max": 0.0,
	"lignes_sous_classe": 0, "vehicules_sous_classe": 0}


func _initialize() -> void:
	var rl: String = ""
	var rv: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			_n = maxi(1, int(a.trim_prefix("--images=")))
		elif a.begins_with("--ref-ligne="):
			rl = FileAccess.get_file_as_string(a.trim_prefix("--ref-ligne="))
		elif a.begins_with("--ref-vehicule="):
			rv = FileAccess.get_file_as_string(a.trim_prefix("--ref-vehicule="))
		elif a == "--sans-noyau":
			LigneRemontee.noyau_desactive = true
	if rl.is_empty() or rv.is_empty():
		_sortir("références illisibles")
		return
	var pl: String = _corps(rl, "_placer").replace("func _placer(", "func _placer_ref(") \
		.replace("v.balancer(", "_balancer_ref(v, ").replace("v.inclinaison(", "_inclinaison_ref(v, ")
	_sous_l = GDScript.new()
	_sous_l.source_code = """extends "res://scripts/ligne_remontee.gd"
var banc: Object = null


func _balancer_ref(v: Node, dt: float, en_gare: bool, libre: bool = false) -> void:
	if v.has_method("balancer_ref"):
		v.balancer_ref(dt, en_gare, libre)
	else:
		banc.sans_ref(v)
		v.balancer(dt, en_gare, libre)


func _inclinaison_ref(v: Node, a: float) -> void:
	if v.has_method("inclinaison_ref"):
		v.inclinaison_ref(a)
	else:
		banc.sans_ref(v)
		v.inclinaison(a)


func _placer(i: int) -> void:
	if banc == null:
		super(i)
		return
	var av: Array = banc.etat(self, i)
	super(i)
	var nv: Array = banc.etat(self, i)
	banc.remettre(self, i, av)
	_placer_ref(i)
	banc.comparer(self, i, nv, banc.etat(self, i))


""" + pl
	_sous_v = GDScript.new()
	_sous_v.source_code = 'extends "res://scripts/vehicule_remontee.gd"\n\n\n' \
		+ _corps(rv, "balancer").replace("func balancer(", "func balancer_ref(") + "\n\n" \
		+ _corps(rv, "inclinaison").replace("func inclinaison(", "func inclinaison_ref(")
	if _sous_l.reload() != OK or _sous_v.reload() != OK:
		_sortir("sous-classes non compilées")
		return
	node_added.connect(_sur_ajout)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _sortir(raison: String) -> void:
	print("CIMES_PLACER_EQUIV ", JSON.stringify({"ok": false, "raison": raison}))
	quit(1)


static func _corps(src: String, nom: String) -> String:
	var a: int = src.find("\nfunc " + nom + "(")
	var b: int = src.find("\nfunc ", a + 1)
	var lignes: PackedStringArray = src.substr(a + 1, (b if b >= 0 else src.length()) - a - 1).split("\n")
	while lignes.size() > 1 and (lignes[-1].strip_edges() == "" or lignes[-1].begins_with("#")
			or lignes[-1].begins_with("var ") or lignes[-1].begins_with("const ")):
		lignes.remove_at(lignes.size() - 1)
	return "\n".join(lignes) + "\n"


## Le script remplacé par sa sous-classe (à l'entrée dans l'arbre : variables recopiées, rien n'est encore relié).
func _sur_ajout(n: Node) -> void:
	var sc: Script = n.get_script()
	var cible: GDScript = _sous_l if sc == _base_l else (_sous_v if sc == _base_v else null)
	if cible == null:
		return
	var vals: Dictionary = {}
	for p in n.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			vals[p["name"]] = n.get(p["name"])
	n.set_script(cible)
	for k in vals:
		n.set(k, vals[k])
	if cible == _sous_l:
		res["lignes_sous_classe"] += 1
	else:
		res["vehicules_sous_classe"] += 1


## Véhicule sans la sous-classe : la version en place sert de référence pour lui — compté à part (« sans_ref »).
func sans_ref(v: Node) -> Node:
	res["sans_ref"] = int(res.get("sans_ref", 0)) + 1
	return v


static func _plat(x: Variant) -> Variant:
	if x is Object:
		return (x as Object).get_instance_id() if is_instance_valid(x) else 0
	if x is Array:
		var o: Array = []
		for y in x:
			o.append(_plat(y))
		return o
	if x is Dictionary:
		var d: Dictionary = {}
		for k in x:
			d[_plat(k)] = _plat(x[k])
		return d
	return x


## Copie indépendante (les tableaux typés « Packed » sont partagés, comme Array et Dictionary).
static func _copie(x: Variant) -> Variant:
	if x is Array or x is Dictionary:
		return x.duplicate(true)
	if typeof(x) >= TYPE_PACKED_BYTE_ARRAY and typeof(x) <= TYPE_PACKED_VECTOR4_ARRAY:
		return x.duplicate()
	return x


## [variables du véhicule (sans les nœuds), [nœud, transformée, rotation, échelle, visible] de chaque pièce, corps].
func etat(lg: Node, i: int) -> Array:
	var v: Node3D = lg._vehicules[i][0]
	var vars: Dictionary = {}
	for p in v.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			vars[p["name"]] = _copie(v.get(p["name"]))
	var pieces: Array = [[v, v.transform, v.rotation, v.scale, v.visible]]
	for c in v.find_children("*", "Node3D", true, false):
		var c3: Node3D = c
		pieces.append([c3, c3.transform, c3.rotation, c3.scale, c3.visible])
	var corps: Array = []
	if i < lg._corps.size() and lg._corps[i] != null:
		var cn: Node3D = lg._corps[i][0]
		corps = [cn.transform, cn.visible, cn.process_mode]
		for cs in lg._corps[i][1]:
			corps.append((cs as CollisionShape3D).disabled)
	return [vars, pieces, corps, float(lg._vehicules[i][1])]


func remettre(lg: Node, i: int, av: Array) -> void:
	var v: Node3D = lg._vehicules[i][0]
	for k in av[0]:
		v.set(k, _copie(av[0][k]))
	for pc in av[1]:
		var n3: Node3D = pc[0]
		n3.transform = pc[1]
		# (rotation reposée telle quelle quand elle redonne la même base : la suite la relit, comme avant)
		n3.rotation = pc[2]
		n3.scale = pc[3]
		if n3.transform != pc[1]:
			n3.transform = pc[1]
		n3.visible = pc[4]
	if not (av[2] as Array).is_empty():
		var cn: Node3D = lg._corps[i][0]
		cn.transform = av[2][0]
		cn.visible = av[2][1]
		cn.process_mode = av[2][2]
		var j: int = 3
		for cs in lg._corps[i][1]:
			(cs as CollisionShape3D).disabled = av[2][j]
			j += 1
	lg._vehicules[i][1] = av[3]


func comparer(lg: Node, i: int, nv: Array, rf: Array) -> void:
	res["appels"] += 1
	var fam: Dictionary = res["familles"]
	fam[lg.famille] = int(fam.get(lg.famille, 0)) + 1
	var pl: Dictionary = res.get("lignes", {})
	pl[String(lg.name)] = int(pl.get(String(lg.name), 0)) + 1
	res["lignes"] = pl
	var bn: PackedByteArray = var_to_bytes(_plat([nv[0], nv[2], nv[3]]))
	var br: PackedByteArray = var_to_bytes(_plat([rf[0], rf[2], rf[3]]))
	var ok: bool = bn == br and (nv[1] as Array).size() == (rf[1] as Array).size()
	if ok:
		for k in range((nv[1] as Array).size()):
			var a: Array = nv[1][k]
			var b: Array = rf[1][k]
			if a[1] != b[1] or a[4] != b[4] or var_to_bytes(a[2]) != var_to_bytes(b[2]):
				ok = false
				var nom_p: String = "%s:%s" % [lg.famille, (lg._vehicules[i][0] as Node).get_path_to(a[0])]
				var pe: Dictionary = res.get("pieces_ecart", {})
				pe[nom_p] = int(pe.get(nom_p, 0)) + 1
				res["pieces_ecart"] = pe
				if res["premier_ecart"] == "":
					res["premier_ecart"] = "%s %d pièce %s" % [lg.name, i, (lg._vehicules[i][0] as Node).get_path_to(a[0])]
				break
	elif res["premier_ecart"] == "":
		for k2 in nv[0]:
			if var_to_bytes(_plat(nv[0][k2])) != var_to_bytes(_plat(rf[0].get(k2))):
				res["premier_ecart"] = "%s %d variable %s" % [lg.name, i, k2]
				break
		if res["premier_ecart"] == "":
			res["premier_ecart"] = "%s %d corps ou abscisse" % [lg.name, i]
	if not ok:
		res["ecarts"] += 1


func _tick() -> void:
	_f += 1
	if _e == 0:
		if _main.mode_skieur and _main.skieur != null and _main.skieur.actif:
			_e = _f
		return
	# (comparaisons après 30 s de jeu : sans elles, les lignes proches se construisent à leur rythme habituel)
	if _f < _e + 1800:
		return
	_k += 1
	var rd: Node = _main.get("remontees")
	for e in rd.lignes:
		var lg: Node = e[0]
		if lg == null or not is_instance_valid(lg) or lg.get_script() != _sous_l or not lg.pret:
			continue
		lg.set("banc", self)
		if _k == 20:
			lg.arret_urgence()
		elif _k == _n / 2:
			lg.demarrer()
		res["ecart_elastique_max"] = maxf(float(res["ecart_elastique_max"]), absf(lg.ecart_elastique_max()))
	if _k >= _n:
		var ok: bool = int(res["appels"]) > 0 and int(res["ecarts"]) == 0
		res["ok"] = ok
		res["images"] = _n
		print("CIMES_PLACER_EQUIV ", JSON.stringify(res))
		quit(0 if ok else 1)
