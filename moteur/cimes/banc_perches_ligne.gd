## Banc des perches le long de lignes entières (retour d'essai du 21/12/2026 : « la perche trop courte passe parfois
## devant le skieur »). Pour chaque téléski d'une station, un skieur est tiré du départ à l'arrivée par le calcul du jeu
## (TractionTeleski) sur le vrai profil (câble avec sa flèche, neige sous l'axe) ; à chaque pas : appui derrière le bassin,
## longueur sous la course de l'agrès, perche hors du corps, traction. Même parcours avec l'ancienne règle (recul imposé,
## appui visé au milieu du bassin, corde de 6 m) pour comparer. Montée refaite à 30 et 120 images/s : même mouvement.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_perches_ligne.gd -- --mode=normal --station=X.cimes
##       [--lignes=a,b] [--capture=dossier]   (capture : un skieur tiré au pire endroit de la première ligne citée)
extends SceneTree

const CORDE_AVANT: float = 6.0

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _a_faire: Array = []
var _lg: LigneRemontee = null
var _lance: bool = false
var _debut: int = 0
var _capture: String = ""
var _pire_d: float = -1.0
var _a: float = -1.0                  # --a=618 : capture à cet endroit de la ligne, plus une vue d'ensemble
var _en_capture: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
		elif a.begins_with("--a="):
			_a = float(a.trim_prefix("--a="))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _suivante() -> void:
	_lg = null
	if _a_faire.is_empty():
		if "--profils" in OS.get_cmdline_user_args():
			print("BANC_PERCHES_LIGNE relevé seulement, rien n'est jugé")
		else:
			print("BANC_PERCHES_LIGNE " + ("OK" if _ok else "ECHEC"))
		_f = -1000000
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		return
	_lg = _a_faire.pop_front()
	_debut = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret or _en_capture:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if not _lance:
		_lance = true
		for e in _main.remontees.lignes:
			if (e[0] as LigneRemontee).teleski() and (_seules.is_empty() or String(e[0].name) in _seules):
				_a_faire.append(e[0])
		print("%d téléskis" % _a_faire.size())
		if _a_faire.is_empty():
			_ok = false
		_suivante()
		return
	if _lg == null:
		return
	if not _lg.pret:
		if Time.get_ticks_msec() - _debut > 120000:
			print("[ECHEC] %s : pas prête" % _lg.name)
			_ok = false
			_suivante()
		return
	if "--profils" in OS.get_cmdline_user_args():
		_profil()
		_suivante()
		return
	_ligne()
	if _capture != "" and _a >= 0.0:
		_pire_d = _a
		_coupe()
	if _capture != "" and _pire_d >= 0.0:
		_en_capture = true
		_prendre()
		return
	_suivante()


## Coupe en travers autour de --a : relief d'origine, sol du jeu, pièce de terrain (P) ou non, tous les 4 m.
func _coupe() -> void:
	var relief: ReliefBuilder = _main.get("relief")
	for k in range(-5, 6):
		var d: float = _a + 8.0 * k
		if d < 0.0 or d > _lg.longueur_h() + 30.0:
			continue
		var l: String = "   coupe à %4.0f m :" % d
		for m in range(-5, 6):
			var q: Vector3 = _lg.global_transform * Vector3(4.0 * m + _lg.decalage_montee(d), 0.0, -d)
			l += " %.1f/%.1f%s" % [relief._h_reel(q.x, q.z) if relief.has_method("_h_reel") else relief._hauteur_tri(q.x, q.z),
				relief.hauteur_sol(q.x, q.z), "P" if not is_nan(float(relief.terrain_piece(q.x, q.z)[0])) else ""]
		print(l)


## Câble au-dessus de l'axe à d m du départ, et neige.
func _cable(d: float) -> float:
	return _lg.y_cable(d, true) - _lg._fleche(d, true)


func _neige(d: float) -> float:
	return _lg._sol(_lg._x_brin(true) + _lg.decalage_montee(d), -d)


## Montée entière : [pires valeurs]. `img` : images par seconde.
func _montee(img: float) -> Dictionary:
	var tkd: bool = _lg.famille == "perche_debrayable"
	var n: int = 2 if _lg.famille == "perche_tbar" else 1
	var L: float = _lg.longueur_h()
	var tr: TractionTeleski = TractionTeleski.new()
	tr.partir(0.3)
	var dt: float = 1.0 / img
	var d: float = 0.0
	var v: float = _lg.vitesse
	var r: Dictionary = {"l": 0.0, "dl": 0.0, "t": 0.0, "t_moy": 0.0, "n": 0, "x_min": INF, "x_max": 0.0, "dv": 0.0, "corps": 0, "dcorps": 0.0,
		"el": 0.0, "del": 0.0, "devant": 0, "trace": PackedFloat32Array(), "dep": INF, "dt": 0.0}
	var t: float = 0.0
	while d < L - 1.0:
		var yc: float = _cable(d)
		var yc2: float = _cable(minf(d + 1.0, L))
		var pc: float = yc2 - yc
		var vh: float = v / sqrt(1.0 + pc * pc)
		var ds: float = d - tr.x
		var sol: float = _neige(maxf(ds, 0.0))
		var pente: float = clampf((_neige(maxf(ds + 0.8, 0.0)) - _neige(maxf(ds - 0.8, 0.0))) / 1.6, -0.6, 1.2)
		var dy: float = yc - sol - TractionTeleski.HAUTEUR - 0.02
		tr.pas(dt, vh, vh * pc, dy, pente, tkd, n)
		d += vh * dt
		t += dt
		if d > 12.0:
			var xa: float = tr.x + TractionTeleski.RETRAIT
			var dist: float = sqrt(xa * xa + dy * dy)
			var l: float = TractionTeleski.longueur_de(dist, tkd)
			var el: float = rad_to_deg(atan2(dy, xa))
			if l > float(r["l"]):
				r["l"] = l
				r["dl"] = d
			if tr.tension > float(r["t"]):
				r["t"] = tr.tension
				r["dt"] = d
			r["t_moy"] += tr.tension
			r["n"] += 1
			r["x_min"] = minf(r["x_min"], tr.x)
			r["x_max"] = maxf(r["x_max"], tr.x)
			r["dv"] = maxf(r["dv"], absf(tr.vs - vh))
			if el > float(r["el"]):
				r["el"] = el
				r["del"] = d
			# perche rigide (débrayable) plus droite que l'avant du corps ne le permet (l'enrouleur : perche inclinée à part)
			if tkd and el > rad_to_deg(atan(1.0 / TractionTeleski.COT_CONTACT)) + 1.0:
				r["corps"] += 1
				r["dcorps"] = d
			# appui atteint par l'agrès ? (au-delà de sa course il resterait en avant)
			if l > TractionTeleski.longueur_max(tkd) + 0.02:
				r["devant"] += 1
		elif d > 8.0 and float(r["dep"]) == INF:
			r["dep"] = tr.vs / vh
		if int(t * 2.0) != int((t - dt) * 2.0):
			(r["trace"] as PackedFloat32Array).append(tr.x)
	r["t_moy"] /= maxf(r["n"], 1)
	return r


## Même ligne avec l'ancienne règle : [mètres de ligne où l'appui passait devant le milieu du corps, pire avance, d].
func _avant() -> Array:
	var tkd: bool = _lg.famille == "perche_debrayable"
	var h: float = 0.64 if _lg.famille == "perche_tbar" else 0.74
	var portee: float = (TractionTeleski.longueur_max(true) + VehiculeRemontee.TKD_ATTACHE) if tkd else CORDE_AVANT + VehiculeRemontee.TKE_PERCHE
	var nb: int = 0
	var pire: float = 0.0
	var dp: float = 0.0
	var d: float = 12.0
	while d < _lg.longueur_h() - 1.0:
		var yc: float = _cable(d)
		var rec: float = _lg.recul_perche(yc, _neige(d - RemonteesDomaine.RECUL_PERCHE))
		var dy: float = yc - _neige(d - rec) - h
		var dist: float = sqrt(rec * rec + dy * dy)
		if dist > portee:
			nb += 1
			var av: float = rec * (1.0 - portee / dist)
			if av > pire:
				pire = av
				dp = d
		d += 1.0
	return [nb, pire, dp]


func _ligne() -> void:
	var r: Dictionary = _montee(60.0)
	var a: Array = _avant()
	var tkd: bool = _lg.famille == "perche_debrayable"
	var r30: Dictionary = _montee(30.0)
	var r120: Dictionary = _montee(120.0)
	var ec: float = 0.0
	var t30: PackedFloat32Array = r30["trace"]
	var t120: PackedFloat32Array = r120["trace"]
	for k in range(6, mini(t30.size(), t120.size())):
		ec = maxf(ec, absf(t30[k] - t120[k]))
	# pylône le plus proche du pire endroit
	var pyl: int = -1
	var bd: float = INF
	for k2 in range(_lg._pyl.size()):
		var e: float = absf(float(_lg._pyl[k2][1]) - float(r["dl"]))
		if e < bd:
			bd = e
			pyl = k2
	var lm: float = TractionTeleski.longueur_max(tkd)
	print("PERCHE %s (%s, %.0f m, %.1f m/s) : %s max %.2f / %.2f m à %.0f m (pylône %d à %.0f m) ; recul %.2f à %.2f m ; traction moy %.0f N, max %.0f N à %.0f m ; droite pince-appui %.0f° au plus à %.0f m ; Δv %.2f m/s ; lancé à %.0f %% en 8 m ; 30/120 i/s : écart %.2f m" % [
		_lg.name, _lg.famille.trim_prefix("perche_"), _lg.longueur_h(), _lg.vitesse, "canne" if tkd else "corde", r["l"], lm, r["dl"], pyl, bd,
		r["x_min"], r["x_max"], r["t_moy"], r["t"], r["dt"], r["el"], r["del"], r["dv"], 100.0 * float(r["dep"]), ec])
	print("   avant : appui devant le bassin sur %d m, au pire de %.2f m à %.0f m ; après : %d pas hors de portée" % [a[0], a[1], a[2], r["devant"]])
	# d'où vient la hauteur : câble au-dessus de la neige du jeu, du profil de la ligne ; flèche ; écart neige du skieur
	var hm: Array = [0.0, 0.0, 0.0, 0]
	var txt: String = ""
	var relief: ReliefBuilder = _main.get("relief")
	var q: float = 10.0
	while q < _lg.longueur_h() - 5.0:
		var vx: Vector3 = _lg.global_transform * Vector3(_lg._x_brin(true) + _lg.decalage_montee(q), 0.0, -q)
		var hs: float = relief.hauteur_sol(vx.x, vx.z) - _lg.global_position.y
		hm[0] += _cable(q) - _neige(q)
		hm[1] += _cable(q) - _lg.terrain(q)
		hm[2] += _cable(q) - hs
		hm[3] += 1
		if int(hm[3]) % 6 == 0:
			txt += " %.0f:%.1f/%.1f/%.1f/%.2f" % [q, _cable(q) - _neige(q), _cable(q) - _lg.terrain(q), _cable(q) - hs, _lg._fleche(q, true)]
		q += 5.0
	print("   câble au-dessus de : neige de la ligne %.2f m, profil %.2f m, sol du skieur %.2f m (moyennes) ; d:neige/profil/skieur/flèche%s" % [
		hm[0] / hm[3], hm[1] / hm[3], hm[2] / hm[3], txt.left(700)])
	var tx: String = ""
	for i in range(_lg.pylones.size()):
		var p: Dictionary = _lg.pylones[i]
		var dp: float = float(p["d"])
		if tkd:
			var bas_r: float = VehiculeRemontee.TKD_ATTACHE + VehiculeRemontee.TKD_REPOS + 0.1 - LigneRemontee.DY_RETOUR_TKD + _lg._sol_retour_tkd(dp) - _lg.sol_montee_tkd(dp)
			var bas_h: float = maxf(LigneRemontee.GARDE_TKD, bas_r)
			var haut_h: float = _lg._plafond_tk(dp)
			tx += " | %.0f m : plage %.2f à %.2f m%s, câble %.2f m" % [dp, bas_h, haut_h, " VIDE" if bas_h > haut_h else "", _lg.y_cable(dp, true) - _neige(dp)]
			continue
		tx += " | %.0f m : tête %.2f, sol de calcul %.2f (au calcul %s), affiché %.2f, profil %.2f, câble %.2f%s" % [dp, _lg._tetes[i], _lg._sol_ligne(_lg._x_brin(true) + _lg.decalage_montee(dp), -dp),
			_lg._sol_m_tk.get(dp, "?"), _neige(dp), _lg.terrain(dp), _lg.y_cable(dp, true), " h_min %.1f" % float(p["h_min"]) if p.has("h_min") else ""]
	# dégagements : câble de montée, câble de retour et perche vide pendue dessous
	var g_m: Array = [INF, 0.0]
	var g_r: Array = [INF, 0.0]
	q = 15.0
	while q < _lg.longueur_h() - 15.0:
		var c_m: float = _cable(q) - _neige(q)
		var c_r: float = _lg.y_cable(q, false) - _lg._sol(_lg._x_brin(false) + _lg.decalage_descente(q) + _lg.decalage_axe(q), -q)
		if c_m < float(g_m[0]):
			g_m = [c_m, q]
		if c_r < float(g_r[0]):
			g_r = [c_r, q]
		q += 1.0
	var pend: float = (VehiculeRemontee.TKD_ATTACHE + VehiculeRemontee.TKD_REPOS) if tkd else (VehiculeRemontee.TKE_REPOS + VehiculeRemontee.TKE_PERCHE)
	if tkd:
		# têtes : celles de la trace ? (sinon la ligne les refait sur une trace terrassée pour d'autres)
		var inconnus: int = 0
		var ec_t: float = 0.0
		var ct: CouloirsTkd = (_main.get("relief") as ReliefBuilder).couloirs
		for e_c in (ct.couloirs if ct != null else []):
			if String(e_c["cle"]) != String(_lg.name):
				continue
			for i_t in range(_lg.pylones.size()):
				var vu: bool = false
				for ap in e_c["appuis"]:
					if absf(float(ap[0]) - float(_lg.pylones[i_t]["d"])) < 1.0:
						vu = true
						ec_t = maxf(ec_t, absf(float(ap[1]) - _lg._tetes[i_t] - _lg.global_position.y))
				inconnus += 0 if vu else 1
		print("   têtes : %d pylônes, %d inconnus de la trace, écart %.2f m au plus avec ses appuis" % [_lg.pylones.size(), inconnus, ec_t])
	print("   garde : câble de montée au plus bas %.2f m à %.0f m ; retour %.2f m à %.0f m, perche vide à %.2f m de la neige" % [g_m[0], g_m[1], g_r[0], g_r[1], float(g_r[0]) - pend])
	# (au pire endroit du retour : d'où vient la neige — pièce d'une gare, trace damée, relief ; relief fin ou à 25 m)
	var d_w: float = float(g_r[1])
	var x_w: float = _lg._x_brin(false) + _lg.decalage_descente(d_w) + _lg.decalage_axe(d_w)
	var w_r: Vector3 = _lg.global_transform * Vector3(x_w, 0.0, -d_w)
	var rl: ReliefBuilder = _main.get("relief")
	var h_b: float = rl._hauteur_tri(w_r.x, w_r.z)
	print("   retour au pire : neige %.2f (pièce %s, trace %.2f, relief %.2f, relief fin %s), câble %.2f" % [
		_lg._sol(x_w, -d_w) + _lg.global_position.y, "oui" if not is_nan(float(rl.terrain_piece(w_r.x, w_r.z)[0])) else "non",
		rl.couloirs.hauteur(w_r.x, w_r.z, h_b) if rl.couloirs != null else NAN, h_b, "oui" if rl.fin != null else "non", _lg.y_cable(d_w, false) + _lg.global_position.y])
	print("   montée au même endroit : câble %.2f, à la pince d'un skieur 3,5 m derrière %.2f" % [_cable(d_w) + _lg.global_position.y,
		_cable(minf(d_w + 3.5, _lg.longueur_h())) + _lg.global_position.y])
	# (5 cm de marge : à 7 ou 8 cm de la neige, la perche vide ne la touche pas — Teppes, Blaireau, 23/12/2026 ; seuil à
	# 10 cm avant)
	if float(g_r[0]) - pend < 0.05:
		print("[ECHEC] %s : perche vide dans la neige au retour" % _lg.name)
		_ok = false
	# endroits hors de la plage, d'un seul tenant
	if tkd:
		var deb: float = -1.0
		var ex: float = 0.0
		q = 13.0
		while q < _lg.longueur_h() - 1.0:
			var dep: float = _cable(q) - _neige(q) - _lg._plafond_tk(q)
			if dep > 0.05:
				deb = q if deb < 0.0 else deb
				ex = maxf(ex, dep)
			elif deb >= 0.0:
				tx += " | trop haut de %.0f à %.0f m (%.2f m)" % [deb, q, ex]
				deb = -1.0
				ex = 0.0
			q += 1.0
	if tkd:
		_terrassement()
		_bords_pieces()
	_croisements()
	print("   pylônes%s" % tx.left(1500))
	_pire_d = float(a[2]) if float(a[1]) > 0.0 else float(r["dl"])
	var n: int = 2 if _lg.famille == "perche_tbar" else 1
	if int(r["devant"]) > 0:
		print("[ECHEC] %s : course dépassée" % _lg.name)
		_ok = false
	if int(r["corps"]) > 0:
		print("[ECHEC] %s : perche plus droite que le corps ne le permet, %d pas, jusqu'à %.0f m" % [_lg.name, r["corps"], r["dcorps"]])
		_ok = false
	if float(r["t"]) > 1500.0 * n or float(r["t_moy"]) < 30.0:
		print("[ECHEC] %s : traction hors de l'ordre de grandeur" % _lg.name)
		_ok = false
	if ec > 0.15:
		print("[ECHEC] %s : mouvement différent à 30 et 120 images/s" % _lg.name)
		_ok = false


## `--profils` : câble, neige et relief de la ligne tous les mètres, en JSON (réglage de la trace hors du jeu).
func _profil() -> void:
	var c: CouloirsTkd = (_main.get("relief") as ReliefBuilder).couloirs
	var j: Dictionary = {"cle": String(_lg.name), "fam": _lg.famille, "L": _lg.longueur_h(), "v": _lg.vitesse, "e": _lg.espacement, "a": _lg._a_montee,
		"tetes": [], "cable": [], "neige": [], "retour": [], "neige_r": [], "base": [], "base_m": [], "base_r": [], "appuis": []}
	for i in range(_lg.pylones.size()):
		(j["tetes"] as Array).append([snappedf(float(_lg.pylones[i]["d"]), 0.01), snappedf(_lg._tetes[i] + _lg.global_position.y, 0.001)])
	for e in (c.couloirs if c != null else []):
		if String(e["cle"]) == j["cle"]:
			for ap in e["appuis"]:
				(j["appuis"] as Array).append([snappedf(float(ap[0]), 0.01), snappedf(float(ap[1]), 0.001)])
			j["gs"] = Array(e["gs"]).map(func(v: float) -> float: return snappedf(v, 0.001))
			j["dz"] = Array(e["dz"]).map(func(v: float) -> float: return snappedf(v, 0.001))
			j["y_gare"] = e["y_gare"]
			j["coude"] = Array(e["coude"]).map(func(v: Vector2) -> Array: return [snappedf(v.x, 0.01), snappedf(v.y, 0.01)])
			j["t"] = Array(e["t"]).map(func(v: float) -> Variant: return null if is_nan(v) else snappedf(v, 0.01))
	j["jeu"] = []
	for e2 in (c.couloirs if c != null else []):
		if String(e2["cle"]) == j["cle"]:
			for d2 in range(int(_lg.longueur_h()) + 1):
				var w2: Vector3 = _lg.global_transform * Vector3(_lg.decalage_montee(d2), 0.0, -d2)
				var dm: float = 999.0
				dm = CouloirsTkd.dist_fixes(e2["fixes"], Vector2(w2.x, w2.z))
				j["jeu"].append(snappedf(dm, 0.1))
	var y0: float = _lg.global_position.y
	for d in range(int(_lg.longueur_h()) + 1):
		var xm: float = _lg._x_brin(true) + _lg.decalage_montee(d)
		var xr: float = _lg._x_brin(false) + _lg.decalage_descente(d) + _lg.decalage_axe(d)
		j["cable"].append(snappedf(_cable(d) + y0, 0.01))
		j["neige"].append(snappedf(_neige(d) + y0, 0.01))
		j["retour"].append(snappedf(_lg.y_cable(d, false) + y0, 0.01))
		j["neige_r"].append(snappedf(_lg._sol(xr, -d) + y0, 0.01))
		if c != null:
			var k: int = 0
			for x in [_lg.decalage_montee(d), xm, xr]:
				var q: Vector3 = _lg.global_transform * Vector3(x, 0.0, -d)
				j[["base", "base_m", "base_r"][k]].append(snappedf(c._base(q.x, q.z), 0.01))
				k += 1
	print("PROFIL " + JSON.stringify(j))
	if _a >= 0.0:
		_sonde_pieces(_a)


## --profils --a=D : aménagements (pièces de gares) sous la montée à D m, leurs ouvrages et les gares proches.
func _sonde_pieces(d: float) -> void:
	var relief: ReliefBuilder = _main.get("relief")
	var w: Vector3 = _lg.global_transform * Vector3(_lg._x_brin(true) + _lg.decalage_montee(d), 0.0, -d)
	var q: Vector2 = Vector2(w.x, w.z)
	for am in relief.amenagements:
		if not (am["rect"] as Rect2).has_point(q):
			continue
		var l: String = "SONDE %s à %.0f m : pièce %s, clés %s" % [_lg.name, d, str(am["rect"]), str((am as Dictionary).keys())]
		for pl in am.get("plats", []):
			l += " | plat y %.2f fondu %.1f, à %.1f m%s" % [float(pl[1]), float(pl[2]), ReliefBuilder._dist_poly(q, pl[0]), " (dedans)" if Geometry2D.is_point_in_polygon(q, pl[0]) else ""]
		for rb in am.get("rabots", []):
			l += " | rabot y %.2f à %.1f m" % [float(rb[1]), ReliefBuilder._dist_poly(q, rb[0])]
		for tr in am.get("trous", []):
			l += " | trou à %.1f m" % ReliefBuilder._dist_poly(q, tr)
		print(l)
	for D in RemonteesDonnees.LIGNES:
		for bout in ["aval", "amont"]:
			var g: Vector2 = RemonteesDomaine.monde(float(D[bout][0]), float(D[bout][1]))
			if g.distance_to(q) < 120.0:
				print("SONDE gare %s %s (%s) à %.0f m" % [D["cle"], bout, D["famille"], g.distance_to(q)])


## Sol continu là où la trace entre dans la pièce de terrain d'une gare voisine ou en sort, et sol du décor (collision)
## égal au sol affiché : sur la voie et à 1,5, 4 et 8 m de part et d'autre, tous les 0,5 m.
func _bords_pieces() -> void:
	var relief: ReliefBuilder = _main.get("relief")
	var marche: Array = [0.0, 0.0, 0.0]
	var nb: int = 0
	for e in relief.couloirs.couloirs:
		if String(e["cle"]) != String(_lg.name):
			continue
		for x in [-8.0, -4.0, -1.5, 0.0, 1.5, 4.0, 8.0]:
			var d: float = 0.0
			var prec: Vector3 = Vector3.INF
			var dedans: bool = false
			while d < _lg.longueur_h():
				var q: Vector3 = _lg.global_transform * Vector3(x + _lg.decalage_montee(d), 0.0, -d)
				q.y = relief.hauteur_sol(q.x, q.z)
				var ici: bool = CouloirsTkd._dans(e["pieces"], Vector2(q.x, q.z))
				if prec != Vector3.INF and ici != dedans:
					nb += 1
					# (saut au passage, pente ordinaire retirée : pentes juste avant et juste après)
					var q0: Vector3 = _lg.global_transform * Vector3(x + _lg.decalage_montee(d - 1.0), 0.0, -d + 1.0)
					var q2: Vector3 = _lg.global_transform * Vector3(x + _lg.decalage_montee(d + 0.5), 0.0, -d - 0.5)
					var pa: float = prec.y - relief.hauteur_sol(q0.x, q0.z)
					var pb: float = relief.hauteur_sol(q2.x, q2.z) - q.y
					var m: float = absf(q.y - prec.y - 0.5 * (pa + pb))
					if m > float(marche[0]):
						marche = [m, d, x]
				dedans = ici
				prec = q
				d += 0.5
	if nb > 0:
		print("   pièces de gare voisines : %d passages, marche %.2f m au plus (à %.0f m, %.1f m de l'axe)" % [nb, marche[0], marche[1], marche[2]])
		if float(marche[0]) > 0.35:
			print("[ECHEC] %s : marche au bord d'une pièce de gare" % _lg.name)
			_ok = false


## Neige déplacée par la trace damée (CouloirsTkd) : déblai et remblai au plus, sur la ligne et dans l'arrivée ; pistes qui
## passent dans ses talus d'arrivée.
func _terrassement() -> void:
	var c: CouloirsTkd = (_main.get("relief") as ReliefBuilder).couloirs
	if c == null:
		return
	var dom: Object = _main.get("domaine")
	for e in c.couloirs:
		if String(e["cle"]) != String(_lg.name):
			continue
		var pts: PackedVector2Array = e["pts"]
		var t: PackedFloat32Array = e["t"]
		var deb: float = 0.0
		var rem: float = 0.0
		var deb_a: float = 0.0
		var l_a: float = 0.0
		var proche: float = INF
		for i in range(pts.size()):
			if is_nan(t[i]):
				continue
			var dz: float = t[i] - c._base(pts[i].x, pts[i].y)
			deb = maxf(deb, -dz)
			rem = maxf(rem, dz)
			if CouloirsTkd.BOUT_AVAL + CouloirsTkd.PAS * i > float(e["L"]) - CouloirsTkd.L_ARRIVEE:
				deb_a = maxf(deb_a, -dz)
				l_a += CouloirsTkd.PAS
				if dom != null:
					for ax in dom.get("_axes"):
						for k in range((ax as PackedVector2Array).size() - 1):
							proche = minf(proche, pts[i].distance_to(Geometry2D.get_closest_point_to_segment(pts[i], ax[k], ax[k + 1])))
		print("   trace damée : déblai %.2f m, remblai %.2f m au plus ; arrivée : %.2f m enlevés au plus sur %.0f m, axe de piste le plus proche à %.0f m (talus : %.0f m)" % [
			deb, rem, deb_a, l_a, proche, CouloirsTkd.DEMI_TRACE + CouloirsTkd.TALUS])


## Pistes que la ligne traverse : hauteur des deux brins au-dessus de la neige. 3 m au moins pour un skieur ; une dameuse
## (3,5 m avec son gyrophare, ESTIMÉ) ne passe pas sous des perches pendantes, quelle que soit la hauteur du câble : relevé.
func _croisements() -> void:
	var dom: Object = _main.get("domaine")
	if dom == null or dom.get("_axes") == null:
		print("   croisements : tracés des pistes absents")
		return
	var inv: Transform3D = _lg.global_transform.affine_inverse()
	var L: float = _lg.longueur_h()
	var nb: int = 0
	var bas: Array = [INF, 0.0]
	var dame: int = 0
	for ax in dom.get("_axes"):
		var pa: PackedVector2Array = ax
		for k in range(pa.size() - 1):
			var a: Vector3 = inv * Vector3(pa[k].x, 0.0, pa[k].y)
			var b: Vector3 = inv * Vector3(pa[k + 1].x, 0.0, pa[k + 1].y)
			if a.x * b.x > 0.0 or absf(a.x - b.x) < 1e-4:
				continue
			var d: float = -lerpf(a.z, b.z, a.x / (a.x - b.x))
			if d < 15.0 or d > L - 15.0 or absf(a.x - b.x) < absf(a.z - b.z) * 0.35:
				continue
			nb += 1
			var h: float = _cable(d) - _neige(d)
			if h < float(bas[0]):
				bas = [h, d]
			if h < 3.5:
				dame += 1
	print("   croisements de pistes : %d%s" % [nb, "" if nb == 0 else ", câble au plus bas %.2f m à %.0f m, %d sous 3,5 m" % [bas[0], bas[1], dame]])
	if nb > 0 and float(bas[0]) < 3.0:
		print("[ECHEC] %s : câble à moins de 3 m au-dessus d'une piste" % _lg.name)
		_ok = false


## Un skieur tiré qui passe au pire endroit : vue de côté.
func _prendre() -> void:
	var xf: Transform3D = _lg.global_transform
	var x: float = _lg._x_brin(true) + _lg.decalage_montee(_pire_d)
	var c: Vector3 = xf * Vector3(x, _neige(_pire_d) + 2.2, -_pire_d + 1.5)
	var cote: float = signf(_lg._x_brin(true))
	var cam: Camera3D = Camera3D.new()
	get_root().add_child(cam)
	cam.global_position = xf * Vector3(x + cote * 7.5, _neige(_pire_d) + 2.6, -_pire_d + 1.5)
	cam.look_at(c, Vector3.UP)
	cam.fov = 60.0
	cam.make_current()
	if _lg.etat != "marche":
		_lg.demarrer()
	var pris: bool = false
	for k in range(60 * 60):
		await process_frame
		if k > 240 and Engine.get_process_frames() % 2 == 0:
			for p in _lg.tires_positions:
				if absf(-(xf.affine_inverse() * p).z - _pire_d + 1.5) < 0.4:
					pris = true
		if pris:
			break
	DirAccess.make_dir_recursive_absolute(_capture)
	var img: Image = get_root().get_texture().get_image()
	if img != null:
		img.save_png("%s/%s_pire.png" % [_capture, _lg.name])
		print("  capture %s_pire.png (%s)" % [_lg.name, "skieur au pire endroit" if pris else "AUCUN skieur passé"])
	if _a >= 0.0:
		for vue in [["large", 26.0, 7.0, -10.0], ["arriere", 9.0, 4.0, 24.0], ["devant", -14.0, 5.0, -22.0], ["autre", -30.0, 9.0, 0.0], ["dessus", 0.5, 32.0, 1.0]]:
			var dl: float = clampf(_pire_d - float(vue[3]), 0.0, _lg.longueur_h())
			var pv: Vector3 = xf * Vector3(x + cote * float(vue[1]), 0.0, -dl)
			pv.y = (_main.get("relief") as ReliefBuilder).hauteur_sol(pv.x, pv.z) + float(vue[2])
			cam.global_position = pv
			cam.look_at(xf * Vector3(x, _neige(_pire_d) + 3.0, -_pire_d), Vector3.UP)
			for k2 in range(40):
				await process_frame
			get_root().get_texture().get_image().save_png("%s/%s_%s.png" % [_capture, _lg.name, vue[0]])
	cam.queue_free()
	_en_capture = false
	_suivante()
