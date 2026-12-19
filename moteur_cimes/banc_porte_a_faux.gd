## Banc des téléphériques à gare en porte-à-faux (réglage « arrivee_pente ») d'une station quelconque : la cabine 0
## monte de quai à quai ; on mesure à l'approche de la gare en porte-à-faux et à quai
##   - l'inclinaison du chariot (pince) contre la pente du câble, et sa variation par mètre (pas d'arrondi) ;
##   - la caisse contre le décor solide (rocher fin, quais, bâtiments : couche décor) — chevauchement ou garde sous elle ;
##   - le plancher à quai contre le niveau du quai ;
##   - le tracteur libre (tel que le nuanceur le dessine) : à-coups (variation d'une image à l'autre de sa hauteur en des
##     points fixes, à plus de 15 m des chariots), écart entre lui et le chariot, tube de bout en bout et boîte de
##     visibilité qui le contient, garde sous lui (relief affiché et décor solide), coût du calcul de ses appuis ;
##   - le tracteur libre vu de la cabine 0, à chaque image et relevé au départ, au quart, au croisement, aux trois
##     quarts et à l'arrivée : chaque brin affiché (nœud visible, cabine dans sa portée de visibilité, comptée comme le
##     moteur de rendu depuis le centre de sa boîte) et sa longueur. Le rendu lui-même n'est pas regardé (banc sans écran).
## Aucun nom de ligne ici.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_porte_a_faux.gd -- --mode=normal --station=X.cimes [--lignes=clé,clé] [--bout=aval]
##   (--bout=aval : gares en porte-à-faux aux deux bouts, mesure à la gare aval au lieu de l'amont)
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _phase: int = 0
var _t: float = 0.0
var _a_faire: Array = []
var _lg: Telepherique = null
var _debut: int = 0
var _partie: bool = false
var _seules: PackedStringArray = PackedStringArray()
var _aval_paf: bool = false
var _bout_aval: bool = false
# mesures
var _d_prec: float = NAN
var _p_prec: float = NAN
var _courbure_max: float = 0.0
var _courbure_d: float = 0.0
var _ecart_pente_max: float = 0.0
var _chevauche: int = 0
var _chevauche_d: float = NAN
var _garde_min: float = INF
var _garde_d: float = 0.0
var _mesures: int = 0
const N_FIXES: int = 24
var _y_fixes: Array = [PackedFloat32Array(), PackedFloat32Array()]
var _dy_fixes: Array = [PackedFloat32Array(), PackedFloat32Array()]
var _saut_max: float = 0.0
var _acoup_max: float = 0.0
var _acoup_ou: String = ""
var _bout_max: float = 0.0
var _trou_max: float = 0.0
var _garde_tr_min: float = INF
var _garde_tr_d: float = 0.0
var _hors_boite: int = 0
var _us0: int = 0
var _cache: Array = [0, 0]
var _etape: int = 0
const ETAPES: Array = [0.0, 0.25, 0.5, 0.75, 0.995]
var _n0: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a == "--bout=aval":
			_bout_aval = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _suivante() -> void:
	_phase = 1
	_t = 0.0
	if _a_faire.is_empty():
		print("BANC_PORTE_A_FAUX " + ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		_phase = 9
		return
	_lg = _a_faire.pop_front()
	_debut = Time.get_ticks_msec()
	_partie = false
	_d_prec = NAN
	_p_prec = NAN
	_courbure_max = 0.0
	_ecart_pente_max = 0.0
	_chevauche = 0
	_chevauche_d = NAN
	_garde_min = INF
	_mesures = 0
	_y_fixes = [PackedFloat32Array(), PackedFloat32Array()]
	_dy_fixes = [PackedFloat32Array(), PackedFloat32Array()]
	_saut_max = 0.0
	_acoup_max = 0.0
	_acoup_ou = ""
	_bout_max = 0.0
	_trou_max = 0.0
	_garde_tr_min = INF
	_hors_boite = 0
	_cache = [0, 0]
	_etape = 0
	_main.aller_a_remontee(_lg)


## Points du tracteur libre d'une voie tel que le nuanceur le dessine (repère de la ligne), tous les 4 m.
func _tracteur(montee: bool) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var L: float = _lg.longueur_h()
	var x: float = _lg._x_brin(montee)
	var dd: float = 0.0
	while dd <= L:
		out.append(Vector3(x, _lg.y_tracteur_libre(dd, montee), -dd))
		dd += 4.0
	return out


func _y_en(pts: PackedVector3Array, d: float) -> float:
	for k in range(pts.size() - 1):
		var a: float = -pts[k].z
		var b: float = -pts[k + 1].z
		if d >= a and d <= b and b > a:
			return lerpf(pts[k].y, pts[k + 1].y, (d - a) / (b - a))
	return NAN


## Dessus du décor solide (rocher fin, bâtiments, quais) ou du relief affiché en (x, z) monde.
func _dessus(x: float, z: float) -> float:
	var h: float = float(_main.relief.hauteur_sol(x, z))
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 6000.0, z), Vector3(x, -100.0, z), CollisionsJeu.COUCHE_DECOR)
	var r: Dictionary = _main.get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		h = maxf(h, (r["position"] as Vector3).y)
	return h


func _mesurer_cabine() -> void:
	var L: float = _lg.longueur_h()
	var v: VehiculeRemontee = _lg._vehicules[0][0]
	var d: float = float(_lg._vehicules[0][1])
	var bout: float = 0.0 if _aval_paf else L
	if absf(d - bout) > 80.0 or v._pince == null:
		return
	_mesures += 1
	var p: float = v._pince.rotation.x
	# pente du câble (porteur sous la charge) sous le chariot
	var pc: float = atan2(_lg._y_chariot(d + 0.5, true) - _lg._y_chariot(d - 0.5, true), 1.0)
	_ecart_pente_max = maxf(_ecart_pente_max, absf(rad_to_deg(p - pc)))
	if not is_nan(_d_prec) and absf(d - _d_prec) > 0.02:
		var c: float = absf(rad_to_deg(p - _p_prec)) / absf(d - _d_prec)
		if c > _courbure_max:
			_courbure_max = c
			_courbure_d = d - bout
	_d_prec = d
	_p_prec = p
	# caisse (repère monde, sans le balancement) contre le décor solide
	var xf: Transform3D = _lg.global_transform * v.transform
	var y_pl: float = _lg._y_chariot(d, true) - _lg.H_CABLE_GARE
	var centre: Vector3 = _lg.global_transform * Vector3(_lg._x_brin(true), y_pl + 1.35, -d)
	var dc: Vector2 = _lg._demi_caisse()
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(2.0 * dc.x - 0.1, 2.5, 2.0 * dc.y - 0.1)
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = bx
	q.transform = Transform3D(xf.basis.orthonormalized(), centre)
	q.collision_mask = CollisionsJeu.COUCHE_DECOR
	var hits: Array = _main.get_world_3d().direct_space_state.intersect_shape(q, 4)
	if not hits.is_empty():
		_chevauche += 1
		if is_nan(_chevauche_d):
			_chevauche_d = d - bout
			var qui: String = str((hits[0]["collider"] as Node).get_path())
			var ed: Node = get_root().find_child("Edifices", true, false)
			if ed != null:
				for x in ed.edifices:
					if (hits[0]["collider"] as Node).get_parent() == x["noeud"]:
						qui = "édifice " + String(x["cle"])
			print("  caisse dans le décor à %.1f m du nez (%s), plancher %.1f m" % [d - bout, qui, (_lg.global_transform * Vector3(0, y_pl, 0)).y])
	# garde sous la caisse (hors baie à quai) : sous les coins du plancher, premier décor solide ou relief affiché
	if absf(d - bout) > dc.y + 1.0:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var c2: Vector3 = _lg.global_transform * Vector3(_lg._x_brin(true) + sx * dc.x, y_pl, -d + sz * dc.y)
				var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(c2 - Vector3(0, 0.05, 0), c2 - Vector3(0, 400, 0), CollisionsJeu.COUCHE_DECOR)
				var rh: Dictionary = _main.get_world_3d().direct_space_state.intersect_ray(rq)
				var sous: float = float(_main.relief.hauteur_sol(c2.x, c2.z))
				if not rh.is_empty():
					sous = maxf(sous, (rh["position"] as Vector3).y)
				var g: float = c2.y - sous
				if g < _garde_min:
					_garde_min = g
					_garde_d = d - bout


func _mesurer_tracteur() -> void:
	if not _lg.tracteur_libre():
		return
	var L: float = _lg.longueur_h()
	for k in range(2):
		var montee: bool = k == 0
		var pts: PackedVector3Array = _tracteur(montee)
		if pts.size() < 2:
			_trou_max = INF
			continue
		# à-coups : hauteur en N_FIXES points fixes, variation d'une image à l'autre et sa variation
		var ys: PackedFloat32Array = PackedFloat32Array()
		var dv: Array = [float(_lg._vehicules[0][1]), float(_lg._vehicules[1][1])]
		for j in range(N_FIXES):
			var dj: float = L * (j + 0.5) / N_FIXES
			# (près d'un chariot, le câble y fait un coude qui passe : pas un à-coup)
			ys.append(NAN if absf(dj - float(dv[0])) < 15.0 or absf(dj - float(dv[1])) < 15.0 else _y_en(pts, dj))
		var prec: PackedFloat32Array = _y_fixes[k]
		var dprec: PackedFloat32Array = _dy_fixes[k]
		var dys: PackedFloat32Array = PackedFloat32Array()
		dys.resize(N_FIXES)
		for j2 in range(N_FIXES):
			dys[j2] = NAN
			if prec.size() == N_FIXES and not is_nan(ys[j2]) and not is_nan(prec[j2]):
				dys[j2] = ys[j2] - prec[j2]
				_saut_max = maxf(_saut_max, absf(dys[j2]))
				if dprec.size() == N_FIXES and not is_nan(dprec[j2]):
					var ac: float = absf(dys[j2] - dprec[j2])
					if ac > _acoup_max:
						_acoup_max = ac
						_acoup_ou = "point à %.0f m, brin %s, cabines à %.1f et %.1f m, phase %s" % [L * (j2 + 0.5) / N_FIXES,
							"montée" if montee else "descente", float(dv[0]), float(dv[1]), _lg._phase]
		_y_fixes[k] = ys
		_dy_fixes[k] = dys
		# bout tenu par le chariot : écart du tracteur dessiné au point d'attache
		var d: float = float(_lg._vehicules[k][1])
		if d > 10.0 and d < L - 10.0:
			var ya: float = _lg._y_chariot(d, montee) - Telepherique.Y_TRACTEUR_TPH
			var yt: float = _y_en(pts, d)
			if not is_nan(yt):
				_bout_max = maxf(_bout_max, absf(yt - ya))
		# tube de bout en bout (d de 0 à L), et boîte de visibilité qui contient le câble courbé
		for e in _lg._tract:
			if bool(e[1]) != montee:
				continue
			var mi: MeshInstance3D = e[0]
			var bb: AABB = mi.mesh.get_aabb()
			_trou_max = maxf(_trou_max, maxf(bb.position.z + bb.size.z, 0.0) + maxf(-L - bb.position.z, 0.0))
			var cb: AABB = mi.custom_aabb
			for q in pts:
				if q.y < cb.position.y or q.y > cb.end.y:
					_hors_boite += 1
		# garde sous le tracteur (un point sur 4), relief affiché et décor solide
		if _f % 30 == 0:
			for j4 in range(0, pts.size(), 4):
				var dd: float = -pts[j4].z
				if dd < 5.0 or dd > L - 5.0:
					continue
				var w: Vector3 = _lg.global_transform * pts[j4]
				var g: float = w.y - _dessus(w.x, w.z)
				if g < _garde_tr_min:
					_garde_tr_min = g
					_garde_tr_d = dd


## Tracteur libre vu de la cabine 0 : pour chaque brin, affiché ou non (nœud visible et œil dans la portée de visibilité,
## mesurée comme le fait le moteur de rendu : du centre de la boîte du maillage), relevé à cinq positions de la cabine.
func _mesurer_vue(pos: float) -> void:
	if not _lg.tracteur_libre():
		return
	var oeil: Vector3 = (_lg._vehicules[0][0] as Node3D).global_position - Vector3(0.0, _lg.H_CABLE_GARE - 1.7, 0.0)
	var releve: bool = _etape < ETAPES.size() and pos >= float(ETAPES[_etape])
	var txt: String = ""
	for k in range(_lg._tract.size()):
		var mi: MeshInstance3D = _lg._tract[k][0]
		var centre: Vector3 = mi.global_transform * mi.custom_aabb.get_center()
		var dist: float = oeil.distance_to(centre)
		var portee: float = mi.visibility_range_end
		var vu: bool = mi.is_visible_in_tree() and (portee <= 0.0 or dist <= portee)
		if not vu:
			_cache[k] += 1
			if _cache[k] == 1 or int(_cache[k]) % 3600 == 0:
				var qui: String = "portée"
				var nd: Node = mi
				while nd != null and nd is Node3D:
					if not (nd as Node3D).visible:
						qui = "nœud caché : %s" % str(nd.get_path())
						break
					nd = nd.get_parent()
				print("  brin %d caché (%d images) à %.1f %% du trajet, phase %s, d cabine %.1f m — %s" % [k, _cache[k], pos * 100.0, _lg._phase,
					float(_lg._vehicules[0][1]), qui])
		txt += " ; brin %s %s (%.0f m de tube, centre à %.0f m, portée %s)" % ["montée" if bool(_lg._tract[k][1]) else "descente",
			"affiché" if vu else "CACHÉ", mi.mesh.get_aabb().size.z, dist, "sans limite" if portee <= 0.0 else "%.0f m" % portee]
	if releve:
		print("  tracteur vu de la cabine à %.0f %% du trajet%s" % [pos * 100.0, txt])
		_etape += 1


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _phase == 9 or relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	_t += 1.0 / 60.0
	match _phase:
		0:
			for e in _main.remontees.lignes:
				if e[0] is Telepherique and (_seules.is_empty() or String(e[0].name) in _seules) \
						and (String((e[0] as Telepherique).reglage("arrivee_pente", "")) != "" or not _seules.is_empty()):
				# (ligne nommée par --lignes : mesurée même sans porte-à-faux, pour comparer à une version d'avant)
					_a_faire.append(e[0])
			_verif("la station porte des téléphériques à gare en porte-à-faux", not _a_faire.is_empty(), "%d" % _a_faire.size())
			# (gares bâties par un édifice : altitude des quais posés par le moteur, à comparer aux édifices)
			for e2 in _main.remontees.lignes:
				var lg2: LigneRemontee = e2[0]
				if String(lg2.reglage("gare_batie", "")) != "":
					print("  %s (gare bâtie %s) : quai aval %.2f m, quai amont %.2f m" % [lg2.name, lg2.reglage("gare_batie", ""),
						(lg2.global_transform * Vector3(0, lg2.terrain(0.0), 0)).y, (lg2.global_transform * Vector3(0, lg2.terrain(lg2.longueur_h()), 0)).y])
			_suivante()
		1:
			if not _lg.pret:
				if Time.get_ticks_msec() - _debut > 300000:
					_verif("%s : construit" % _lg.name, false, "pas prêt après 300 s réelles")
					_suivante()
				return
			_aval_paf = _lg.porte_a_faux(true) and (_bout_aval or not _lg.porte_a_faux(false))
			_phase = 2
			_t = 0.0
			_us0 = Telepherique.tracteur_us
			_n0 = Telepherique.tracteur_n
		2:
			var L: float = _lg.longueur_h()
			var pos: float = float(_lg.etat_va_et_vient()["pos"][0]) if _lg._sens > 0.0 else float(_lg.etat_va_et_vient()["pos"][1])
			if not _partie:
				_partie = pos < 0.02 and _lg._sens > 0.0
				return
			_mesurer_cabine()
			_mesurer_tracteur()
			_mesurer_vue(pos)
			if (_lg._phase == "quai" and _lg._sens < 0.0) or _t > 2400.0:
				# (va-et-vient : la cabine 0 vient d'arriver en haut ; au bout aval, c'est l'autre qui est à quai — la cabine 0
				# était comparée au nez aval, d − nez ≈ longueur de la ligne)
				var ia: int = 0
				if _aval_paf:
					ia = 0 if absf(float(_lg._vehicules[0][1])) < absf(float(_lg._vehicules[1][1])) else 1
				var d: float = float(_lg._vehicules[ia][1])
				var bout: float = 0.0 if _aval_paf else L
				var y_pl: float = _lg._y_chariot(d, ia == 0) - _lg.H_CABLE_GARE
				var n: int = maxi(Telepherique.tracteur_n - _n0, 1)
				print("LIGNE %s L=%.0f m, %d mesures à moins de 80 m du nez en porte-à-faux, montée en %.0f s" % [_lg.name, L, _mesures, _t])
				_verif("%s : cabine à quai au nez" % _lg.name, absf(d - bout) < 0.3, "d − nez = %.2f m" % (d - bout))
				_verif("%s : plancher au niveau du quai" % _lg.name, absf(y_pl - _lg.terrain(bout)) < 0.1,
					"%.2f m" % (y_pl - _lg.terrain(bout)))
				_verif("%s : chariot dans la pente du câble" % _lg.name, _ecart_pente_max < 1.0,
					"écart le plus grand %.2f°, variation la plus forte %.3f°/m à %.1f m du nez, pince à quai %.1f°" % [
					_ecart_pente_max, _courbure_max, _courbure_d, rad_to_deg((_lg._vehicules[ia][0] as VehiculeRemontee)._pince.rotation.x)])
				_verif("%s : pas d'arrondi à l'entrée" % _lg.name, _courbure_max < 0.5, "%.3f°/m" % _courbure_max)
				_verif("%s : caisse hors du décor solide" % _lg.name, _chevauche == 0,
					"%d images, la première à %.1f m du nez" % [_chevauche, _chevauche_d] if _chevauche > 0 else "")
				print("  garde la plus faible sous la caisse (hors quai) : %.1f m à %.1f m du nez" % [_garde_min, _garde_d])
				if _lg.tracteur_libre():
					_verif("%s : tracteur de nez à nez" % _lg.name, _trou_max < 1.0, "manque %.1f m" % _trou_max)
					_verif("%s : tracteur affiché tout le trajet, vu de la cabine" % _lg.name, int(_cache[0]) + int(_cache[1]) == 0 and _etape == ETAPES.size(),
						"images où un brin est caché : montée %d, descente %d ; %d relevés sur %d" % [_cache[0], _cache[1], _etape, ETAPES.size()])
					_verif("%s : tracteur dans sa boîte de visibilité" % _lg.name, _hors_boite == 0, "%d points hors" % _hors_boite)
					_verif("%s : tracteur collé au chariot" % _lg.name, _bout_max < 0.3, "%.2f m" % _bout_max)
					print("  tracteur : variation la plus forte d'une image à l'autre %.3f m, à-coup le plus fort %.3f m (%s)" % [_saut_max, _acoup_max, _acoup_ou])
					_verif("%s : tracteur sans à-coups" % _lg.name, _acoup_max < 0.25, "%.3f m" % _acoup_max)
					_verif("%s : tracteur hors du sol et du rocher" % _lg.name, _garde_tr_min > 0.0,
						"garde la plus faible %.1f m à d = %.0f m" % [_garde_tr_min, _garde_tr_d])
					print("  appuis du tracteur : %d calculs, %.0f µs en moyenne, pire %d µs" % [n, float(Telepherique.tracteur_us - _us0) / n, Telepherique.tracteur_pire_us])
				_suivante()
