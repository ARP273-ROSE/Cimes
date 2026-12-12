## Banc des rochers d'édifices (pièce « relief ») d'une station quelconque : la forme de collision doit être là où le
## rocher est dessiné. Pour des points tirés sur chaque grille, un rayon vertical sur la couche décor doit toucher à la
## hauteur dessinée (interpolée sur la grille) ; écart médian, écart le plus grand, rayons sans contact.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_relief_edifices.gd -- --mode=normal --station=X.cimes
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 0 or relief == null or not relief.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	var ed: Node = get_root().find_child("Edifices", true, false)
	if ed == null or not ed.get("pret"):
		if _f > 60000:
			_verif("édifices posés", false)
			FinBanc.quitter(self, _main, 1)
			_f = -1000000
		return
	if _t0 == 0:
		_t0 = _f
		return
	if _f < _t0 + 10:
		return
	var lu: Variant = JSON.parse_string(DonneesStation.octets(ed.FICHIER, "").get_string_from_utf8())
	var n_rel: int = 0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	var etat: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
	for e in (lu as Dictionary)["edifices"]:
		var noeud: Node3D = null
		for x in ed.edifices:
			if String(x["cle"]) == String(e["cle"]):
				noeud = x["noeud"]
		if noeud == null:
			continue
		for p in e["pieces"]:
			if String(p["f"]) != "relief" or p.get("solide", true) == false:
				continue
			n_rel += 1
			var nx: int = int(p["n"][0])
			var nz: int = int(p["n"][1])
			var pas: float = float(p["pas"])
			var c: Vector3 = Vector3(float(p["c"][0]), float(p["c"][1]), float(p["c"][2]))
			var o: Vector3 = c - Vector3((nx - 1) * pas * 0.5, 0.0, (nz - 1) * pas * 0.5)
			var hh: Array = p["h"]
			var ecarts: PackedFloat32Array = PackedFloat32Array()
			var rates: int = 0
			var pire: float = 0.0
			var pire_q: Vector3 = Vector3.ZERO
			for k in range(400):
				var i: int = rng.randi_range(0, nx - 2)
				var j: int = rng.randi_range(0, nz - 2)
				var h4: Array = [float(hh[j * nx + i]), float(hh[j * nx + i + 1]), float(hh[(j + 1) * nx + i]), float(hh[(j + 1) * nx + i + 1])]
				if h4.min() < 0.0:
					continue
				# (au milieu de la maille : la diagonale découpe autrement d'un moteur à l'autre ; on vise un coin plus près)
				var u: float = 0.25
				var v: float = 0.25
				var hl: float = lerpf(lerpf(h4[0], h4[1], u), lerpf(h4[2], h4[3], u), v)
				var loc: Vector3 = o + Vector3((i + u) * pas, hl, (j + v) * pas)
				var w: Vector3 = noeud.global_transform * loc
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(w + Vector3(0, 400, 0), w - Vector3(0, 400, 0), CollisionsJeu.COUCHE_DECOR)
				var r: Dictionary = etat.intersect_ray(q)
				if r.is_empty():
					rates += 1
					continue
				var ec: float = (r["position"] as Vector3).y - w.y
				ecarts.append(absf(ec))
				if absf(ec) > absf(pire):
					pire = ec
					pire_q = w
			ecarts.sort()
			var med: float = ecarts[ecarts.size() / 2] if not ecarts.is_empty() else INF
			_verif("%s : rocher touché où il est dessiné" % e["cle"], rates == 0 and med < 0.5,
				"%d rayons, %d sans contact, écart médian %.2f m, le plus grand %+.1f m en %s" % [ecarts.size() + rates, rates, med, pire, str(pire_q.round())])
	_verif("la station porte des rochers d'édifices", n_rel > 0, "%d" % n_rel)
	print("BANC_RELIEF_EDIFICES " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)
	_f = -1000000
