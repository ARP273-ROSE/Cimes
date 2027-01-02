## Banc de ligne d'un téléphérique va-et-vient : flèches des câbles et garde au sol, d'une gare à l'autre.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_ligne_tph.gd -- --mode=normal --station=X.cimes --lignes=clé,clé
## FLÈCHES, par portée de plus de 100 m : porteur à vide et sous la cabine à mi-portée (m sous la corde des appuis et
##   % de la portée), tracteur sur ses portées libres, cabine à mi-portée puis à quai, et son écart au porteur à vide.
##   Réglages lus : tension horizontale, poids linéique, paramètre de chaînette, poids de la cabine.
## GARDE AU SOL : la cabine promenée tous les 2 m sur chaque voie ; dessous de la cabine, porteur à vide et tracteur
##   comparés au sol (relief affiché là où un édifice ne le perce pas, et ce qui porte : rocher fin, dalle, quai —
##   rayon vers le bas sur la couche du décor) ; échec si l'un passe sous le sol (hors des 3 derniers
##   mètres avant un quai bâti). --haut=N : le détail tous les 2 m sur les N derniers mètres (sol sous chaque voie,
##   dessous de la caisse, porteur), depuis le niveau du quai amont ; --bas=N : de même sur les N premiers mètres,
##   depuis le niveau du quai aval. --grille=X,Z,cap,x0,x1,z0,z1,pas : altitudes du relief affiché sur une grille du
##   repère d'un édifice (origine X, Z du jeu, cap en degrés), une rangée par z — pour y raccorder un rocher fin.
## QUAI BÂTI (réglage « quai_bati ») : le sol de l'édifice doit être au niveau du quai devant la porte de chaque cabine arrêtée.
##   Aucun nom de ligne ici.
extends SceneTree

const H_CAISSE: float = 0.45          # du plancher au dessous de la caisse — ESTIMÉ

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _a_faire: Array = []
var _lg: LigneRemontee = null
var _depuis: int = 0
var _fini: bool = false
var _haut: float = 0.0
var _bas: float = 0.0
var _grille: PackedFloat64Array = PackedFloat64Array()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--haut="):
			_haut = float(a.trim_prefix("--haut="))
		elif a.begins_with("--bas="):
			_bas = float(a.trim_prefix("--bas="))
		elif a.begins_with("--grille="):
			for v in a.trim_prefix("--grille=").split(","):
				_grille.append(float(v))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String) -> void:
	print("%s %s — %s" % ["[OK]  " if cond else "[ECHEC]", label, detail])
	_ok = _ok and cond


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _fini:
		return
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() > 240000:        # (temps réel : sans écran, les images défilent bien plus vite)
			_fini = true
			print("BANC_LIGNE_TPH ECHEC : station non chargée")
			FinBanc.quitter(self, _main, 1)
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if _depuis == 0:
		for e in _main.remontees.lignes:
			var l: LigneRemontee = e[0]
			if l is Telepherique and not (l is Funival) and (_seules.is_empty() or String(l.name) in _seules):
				_a_faire.append(l)
		_verif("lignes à mesurer", not _a_faire.is_empty(), "%d" % _a_faire.size())
		if _grille.size() == 8:
			var bg: Basis = Basis(Vector3.UP, -deg_to_rad(_grille[2]))
			print("GRILLE x %s à %s, z %s à %s, pas %s" % [_grille[3], _grille[4], _grille[5], _grille[6], _grille[7]])
			var zg: float = _grille[5]
			while zg <= _grille[6] + 0.001:
				var lig: String = "G"
				var xg: float = _grille[3]
				while xg <= _grille[4] + 0.001:
					var pg: Vector3 = bg * Vector3(xg, 0.0, zg)
					lig += " %.2f" % float(relief.hauteur_sol(_grille[0] + pg.x, _grille[1] + pg.z))
					xg += _grille[7]
				print(lig)
				zg += _grille[7]
		_depuis = _f
	if _lg == null:
		if _a_faire.is_empty():
			_fini = true
			print("BANC_LIGNE_TPH " + ("OK" if _ok else "ECHEC"))
			FinBanc.quitter(self, _main, 0 if _ok else 1)
			return
		_lg = _a_faire.pop_front()
		_depuis = _f
		_main.aller_a_remontee(_lg)
		return
	if not _lg.pret:
		if _f - _depuis > 36000:
			_verif(String(_lg.name), false, "pas construite")
			_lg = null
		return
	_mesurer(_lg as Telepherique)
	_lg = null


func _poser(lg: Telepherique, d: float) -> void:
	lg._s = d
	lg._s_cab1 = lg._x_quai(true) + lg._x_quai(false) - d
	lg._maj_positions()


## Sol sous le point (x, y, d) de la ligne, dans son repère : le relief affiché là où il n'est pas percé par un édifice,
## et ce qui porte dessous (rocher fin, dalle, quai : rayon vers le bas sur la couche du décor, lancé de y).
func _sol(lg: Telepherique, x: float, d: float, y: float) -> float:
	var p: Vector3 = lg.global_transform * Vector3(x, y, -d)
	var h: float = float(_main.relief.hauteur_sol(p.x, p.z))
	var vols: Variant = _main.relief.get("_volumes")
	if vols is Dictionary:
		for cle in (vols as Dictionary):
			for b in (vols[cle] as Array):
				if b is Transform3D:
					var q: Vector3 = (b as Transform3D).affine_inverse() * Vector3(p.x, h, p.z)
					if absf(q.x) <= 1.0 and absf(q.z) <= 1.0:
						h = -INF
	var qr := PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -80.0, 0), CollisionsJeu.COUCHE_DECOR)
	var r: Dictionary = (_main as Node3D).get_world_3d().direct_space_state.intersect_ray(qr)
	if not r.is_empty():
		h = maxf(h, float((r["position"] as Vector3).y))
	if h == -INF:
		h = p.y - 80.0
	return h - lg.global_transform.origin.y


func _mesurer(lg: Telepherique) -> void:
	var n: String = String(lg.name)
	var L: float = lg.longueur_h()
	var a_p: float = lg._a_montee
	var h: float = lg.tension_h()
	var a_t: float = float(lg.reglage("a_tracteur", 0.0))
	print("%s : %.0f m en plan, dénivelé %.0f m ; porteur H = %.0f kN, w = %.1f N/m (a = %.0f m) ; tracteur a = %.0f m ; cabine %.0f kg (%.1f kN) ; %d appuis" % [
		n, L, lg.terrain(L) - lg.terrain(0.0), h / 1000.0, h / maxf(a_p, 1.0), a_p, a_t, lg.masse_cabine(0), lg.poids_cabine(0) / 1000.0, lg._n_appuis])
	# --- flèches ---
	for k in range(lg._n_appuis - 1):
		var x1: float = lg._appuis[k]
		var x2: float = lg._appuis[k + 1]
		var l: float = x2 - x1
		if l < 100.0:
			continue
		var m: float = (x1 + x2) * 0.5
		_poser(lg, 0.0)
		var y1: float = lg.y_cable(x1, true)
		var y2: float = lg.y_cable(x2, true)
		var corde: float = (y1 + y2) * 0.5
		var f_vide: float = corde - lg.y_cable(m, true)
		_poser(lg, m)
		var f_charge: float = corde - lg._y_chariot(m, true)
		print("  portée %.0f–%.0f m (%.0f m) : porteur à vide %.1f m (%.1f %%), sous la cabine à mi-portée %.1f m (%.1f %%)" % [x1, x2, l, f_vide, 100.0 * f_vide / l, f_charge, 100.0 * f_charge / l])
		if a_t > 0.0:
			for cas in [["cabine à mi-portée", m], ["cabine à quai", 0.0]]:
				_poser(lg, float(cas[1]))
				var ap: Array = lg.appuis_tracteur(float(cas[1]), true)
				for j in range(ap.size() - 1):
					var p0: Vector3 = ap[j]
					var p1: Vector3 = ap[j + 1]
					if p1.x - p0.x < 100.0 or p1.x < x1 - 1.0 or p0.x > x2 + 1.0:
						continue
					var mt: float = (p0.x + p1.x) * 0.5
					var yt: float = LigneRemontee.chainette(mt, p0.x, p0.y, p1.x, p1.y, lg.a_tracteur_portee(p0.x, p0.y, p1.x, p1.y, true, p0.x > float(cas[1])))
					var ft: float = (p0.y + p1.y) * 0.5 - yt
					print("    tracteur, %s, portée libre %.0f–%.0f m : %.1f m (%.1f %%) ; à %.1f m sous le porteur à vide en son milieu" % [
						String(cas[0]), p0.x, p1.x, ft, 100.0 * ft / (p1.x - p0.x), lg.y_cable(mt, true) - yt])
	# --- garde au sol ---
	var h_bas: float = lg.H_CABLE_GARE + H_CAISSE
	for montee in [true, false]:
		var x: float = lg._x_porteur(montee)
		var pire_c: float = INF
		var ou_c: float = 0.0
		var pire_t: float = INF
		var ou_t: float = 0.0
		var pire_p: float = INF
		var ou_p: float = 0.0
		var sous: Array = []
		var d: float = 2.0
		while d < L - 3.0:
			_poser(lg, d if montee else lg._x_quai(true) + lg._x_quai(false) - d)
			var y_c: float = lg._y_chariot(d, montee) - h_bas
			var g: float = y_c - _sol(lg, x, d, y_c + 0.3)
			if g < pire_c:
				pire_c = g
				ou_c = d
			if g < 0.0:
				sous.append(d)
			var gp: float = lg.y_cable(d, montee) - _sol(lg, x, d, lg.y_cable(d, montee) - 0.2)
			if gp < pire_p:
				pire_p = gp
				ou_p = d
			if a_t > 0.0 and int(d) % 20 == 0:
				var ap2: Array = lg.appuis_tracteur(d, montee)
				for j2 in range(ap2.size() - 1):
					var q0: Vector3 = ap2[j2]
					var q1: Vector3 = ap2[j2 + 1]
					if q1.z > 0.75 or q1.x - q0.x < 4.0:
						continue
					var dt: float = q0.x + 2.0
					while dt < q1.x - 2.0:
						var y_t: float = lg.y_tracteur_libre(dt, montee)          # (le câble dessiné, rouleaux au sol compris)
						var gt: float = y_t - _sol(lg, x, dt, y_t - 0.2)
						if gt < pire_t and dt < L - 3.0 and dt > 3.0:
							pire_t = gt
							ou_t = dt
						dt += 4.0
			d += 2.0
		var voie: String = "voie de la cabine 0" if montee else "voie de la cabine 1"
		_verif("%s, %s : la cabine ne touche pas le sol" % [n, voie], pire_c >= 0.0,
			"garde mini du dessous de la caisse %.1f m à d = %.0f m%s" % [pire_c, ou_c, "" if sous.is_empty() else " ; sous le sol de %.0f à %.0f m" % [sous[0], sous[sous.size() - 1]]])
		_verif("%s, %s : le porteur à vide au-dessus du sol" % [n, voie], pire_p >= 0.3, "garde mini %.1f m à d = %.0f m" % [pire_p, ou_p])
		if a_t > 0.0:
			_verif("%s, %s : le tracteur au-dessus du sol, cabine où qu'elle soit" % [n, voie], pire_t >= 0.3, "garde mini %.1f m à d = %.0f m" % [pire_t, ou_t])
	# --- gare bâtie (réglage « quai_bati ») : le quai est-il sous la porte de la cabine arrêtée ? ---
	for aval in [true, false]:
		if not lg.quai_bati(aval):
			continue
		for montee3 in [true, false]:
			var xq: float = lg._x_porteur(montee3)
			xq -= signf(xq) * (lg.demi_baie() + 0.7)          # (côté de l'axe : le quai central)
			var dq: float = lg._x_quai(aval)
			var y_bati: float = lg.terrain(0.0 if aval else L)
			var y_s: float = _sol(lg, xq, dq, y_bati + 0.8)
			_verif("%s, gare %s, voie de la cabine %d : le quai du bâtiment est sous la porte" % [n, "aval" if aval else "amont", 0 if montee3 else 1],
				absf(y_s - y_bati) < 0.15, "sol à %+.2f m du quai" % (y_s - y_bati))
	for bout in [[_haut, L - _haut, L, lg.terrain(L), "haut", "amont"], [_bas, 0.0, _bas, lg.terrain(0.0), "bas", "aval"]]:
		if float(bout[0]) <= 0.0:
			continue
		var y_q: float = bout[3]
		print("  détail du %s (m depuis le niveau du quai %s ; d, puis par voie : sol, dessous de la caisse, porteur) :" % [bout[4], bout[5]])
		var dd: float = bout[1]
		while dd <= float(bout[2]) + 0.01:
			var lig: String = "   d = %6.1f" % dd
			for montee2 in [true, false]:
				var x2b: float = lg._x_porteur(montee2)
				_poser(lg, dd if montee2 else lg._x_quai(true) + lg._x_quai(false) - dd)
				var y_c2: float = lg._y_chariot(dd, montee2) - h_bas
				lig += "  |  sol %+6.1f  caisse %+6.1f  porteur %+6.1f" % [_sol(lg, x2b, dd, y_c2 + 0.3) - y_q, y_c2 - y_q, lg.y_cable(dd, montee2) - y_q]
			print(lig)
			dd += 2.0 if bout[4] == "haut" else 4.0
	_poser(lg, 0.0)
