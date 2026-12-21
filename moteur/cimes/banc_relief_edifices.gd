## Banc des rochers d'édifices (pièce « relief ») d'une station quelconque : la forme de collision doit être là où le
## rocher est dessiné. Pour des points tirés sur chaque grille, un rayon vertical sur la couche décor doit toucher à la
## hauteur dessinée (interpolée sur la grille) ; écart médian, écart le plus grand, rayons sans contact.
## `--trous` : liste des points de l'emprise percée sans aucun sol affiché dessous.
## Rocher à `percer` : dans l'emprise percée, le relief de la station (non dessiné) ne doit plus porter (`_percee`).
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


## Pièce `relief` à `percer` [x0, x1, z0, z1] : le relief de la station n'y est pas dessiné (ReliefBuilder.percer_volume),
## il ne doit pas y porter non plus. Un rayon vertical par mètre dans l'emprise percée (à 1 m des bords), de 30 m
## au-dessus du rocher à 30 m sous sa base : contacts du relief de la station (formes « relief » du décor, sol au
## mètre), et hauteur du plus haut au-dessus du sol affiché juste dessous (contact du décor qui n'est pas ce relief).
func _percee(e: Dictionary, p: Dictionary, noeud: Node3D, c: Vector3, etat: PhysicsDirectSpaceState3D) -> void:
	var pc: Variant = p.get("percer")
	if not (pc is Array) or (pc as Array).size() != 4:
		return
	var h_max: float = 0.0
	var h_min: float = 0.0
	for h in p.get("h", []):
		h_max = maxf(h_max, float(h))
	if String(p["f"]) == "rocher":
		h_max = float(p["hi"][1])
		h_min = float(p["lo"][1])
	var points: int = 0
	var caches: int = 0
	var sans_sol: int = 0
	var pire: float = -INF
	var pire_q: Vector3 = Vector3.ZERO
	var x: float = float(pc[0]) + 1.0
	while x <= float(pc[1]) - 1.0:
		var z: float = float(pc[2]) + 1.0
		while z <= float(pc[3]) - 1.0:
			var haut: Vector3 = noeud.global_transform * Vector3(x, c.y + h_max + 29.0, z)
			var bas: Vector3 = noeud.global_transform * Vector3(x, c.y + h_min - 29.0, z)
			var y_relief: float = -INF          # plus haut contact du relief de la station
			var y_dessous: float = -INF         # sol affiché le plus proche sous ce contact
			var affiche: bool = false
			var de: Vector3 = haut
			for k in range(16):
				var r: Dictionary = etat.intersect_ray(PhysicsRayQueryParameters3D.create(de, bas, CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_RELIEF))
				if r.is_empty():
					break
				var corps: CollisionObject3D = r["collider"]
				var forme: Object = corps.shape_owner_get_owner(corps.shape_find_owner(int(r["shape"])))
				var y: float = (r["position"] as Vector3).y
				if (corps.collision_layer & CollisionsJeu.COUCHE_RELIEF) != 0 or (forme != null and forme.has_meta("relief")):
					y_relief = maxf(y_relief, y)
				elif (r["normal"] as Vector3).y > 0.0:       # (paroi presque verticale comprise : elle arrête la chute ; le dessous d'un surplomb, non)
					affiche = true
					if y_relief > -INF and y_dessous == -INF:
						y_dessous = y
				de = (r["position"] as Vector3) - Vector3(0.0, 0.05, 0.0)
				if de.y <= bas.y:
					break
			points += 1
			if not affiche:
				sans_sol += 1
				if "--trous" in OS.get_cmdline_user_args():
					print("  sans sol affiché : x %.0f z %.0f (repère de l'édifice)" % [x, z])
			if y_relief > -INF:
				caches += 1
				if y_dessous > -INF and y_relief - y_dessous > pire:
					pire = y_relief - y_dessous
					pire_q = Vector3(haut.x, y_relief, haut.z)
			z += 1.0
		x += 1.0
	_verif("%s : relief percé non praticable" % e["cle"], caches == 0 and sans_sol == 0,
		"%d points, %d sur le relief non dessiné%s, %d sans sol affiché dessous" % [points, caches,
		(" (jusqu'à %+.1f m au-dessus du sol affiché, en %s)" % [pire, str(pire_q.round())]) if pire > -INF else "", sans_sol])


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
		# (collisions du relief autour de chaque édifice, comme pour un joueur à pied qui s'y trouve)
		if _main.collisions != null:
			for x in ed.edifices:
				_main.collisions.assurer_autour((x["noeud"] as Node3D).global_position)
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
			if String(p["f"]) == "rocher" and p.get("solide", true) != false:
				# (maillage dessiné = maillage de collision : reste à vérifier qu'il couvre toute l'emprise percée)
				n_rel += 1
				_percee(e, p, noeud, Vector3(float(p["c"][0]), float(p["c"][1]), float(p["c"][2])), etat)
				continue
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
				# (rocher à « galeries » : la collision est le maillage dessiné lui-même, pas une carte de hauteurs — sur la
				# diagonale de la maille, il passe à h00 + (h11 − h00) / 4 et non à la hauteur interpolée)
				if p.has("galeries"):
					var ec2: float = (r["position"] as Vector3).y - (noeud.global_transform * (o + Vector3((i + u) * pas, lerpf(h4[0], h4[3], u), (j + v) * pas))).y
					if absf(ec2) < absf(ec):
						ec = ec2
				ecarts.append(absf(ec))
				if absf(ec) > absf(pire):
					pire = ec
					pire_q = w
			ecarts.sort()
			var med: float = ecarts[ecarts.size() / 2] if not ecarts.is_empty() else INF
			_verif("%s : rocher touché où il est dessiné" % e["cle"], rates == 0 and med < 0.5,
				"%d rayons, %d sans contact, écart médian %.2f m, le plus grand %+.1f m en %s" % [ecarts.size() + rates, rates, med, pire, str(pire_q.round())])
			_percee(e, p, noeud, c, etat)
	_verif("la station porte des rochers d'édifices", n_rel > 0, "%d" % n_rel)
	print("BANC_RELIEF_EDIFICES " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)
	_f = -1000000
