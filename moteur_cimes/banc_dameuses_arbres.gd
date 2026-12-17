## Banc des dameuses et des arbres (retour d'essai du 17/12/2026, vallée de Chamonix : des dameuses traversaient les
## arbres ou butaient dessus). Forêt du pack HD (troncs de ReliefForet, chargés sans affichage avec --foret).
##   1. Sur toutes les pistes damées, les endroits où la forêt mord le plus sur la bande damée (±DEC_MAX + demi-largeur
##      de part et d'autre de l'axe) ; aux --endroits pires (8 par défaut), une dameuse posée 30 m avant, lancée
##      dessus, suivie --duree s (40 par défaut) : à chaque image, troncs dans l'emprise de sa caisse (DEMI_LONG ×
##      DEMI_LARG, moins MARGE m) — chaque tronc touché compte une fois.
##   2. Places des dameuses garées (pilotables) : troncs à moins de la demi-diagonale de leur caisse.
## Échec : un tronc touché, ou une place garée dans les arbres.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_dameuses_arbres.gd -- --mode=normal --station=X.cimes
##       --pack-hd=DOSSIER --relief-fin --hd-niveau=2 --foret --heure-jeu=2026-02-15T21:30 [--endroits=N] [--duree=S]
##   (sans --relief-fin, pas de relief fin ni de forêt sans affichage ; de jour, hors des heures de damage, main.gd
##   retire les dameuses en marche au bout de 3 s)
extends SceneTree

const MARGE: float = 0.15                 # m retirés de l'emprise (frôler n'est pas traverser)
const DEC_MAX: float = 0.32 * 30.0        # (PistesDonnees.LARGEUR : décalage maxi des passes)

var _main: Node = null
var _f: int = 0
var _t0: int = -1
var _ok: bool = true
var _phase: String = "charge"
var _endroits: Array = []                 # [piste, abscisse, troncs sur la bande]
var _n_endroits: int = 8
var _duree: float = 40.0
var _k: int = -1
var _e: Dictionary = {}
var _t: float = 0.0
var _touches: Dictionary = {}             # tronc (Vector2i en cm) → vrai, pour l'endroit en cours
var _total: int = 0
var _demi_tours: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--endroits="):
			_n_endroits = int(a.trim_prefix("--endroits="))
		elif a.begins_with("--duree="):
			_duree = float(a.trim_prefix("--duree="))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _foret() -> ReliefForet:
	var rel = _main.get("relief")
	if rel == null or rel.fin == null:
		return null
	return rel.fin.foret


## Troncs à moins de r de q, après avoir indexé toutes les cases voisines (ReliefForet en indexe 3 par appel).
func _troncs(fo: ReliefForet, q: Vector2, r: float) -> PackedFloat32Array:
	var t: PackedFloat32Array = fo.troncs_pres(q, r)
	for _i in range(9):
		var t2: PackedFloat32Array = fo.troncs_pres(q, r)
		if t2.size() == t.size():
			break
		t = t2
	return t


func _chercher_endroits(dm: Dameuses, fo: ReliefForet) -> void:
	var cands: Array = []
	for i in range(dm._axes.size()):
		var L: float = dm._long(i)
		if L < 250.0 or int(PistesDonnees.PISTES[i][1]) >= PistesDonnees.ITINERAIRE:
			continue
		var s: float = 40.0
		while s < L - 40.0:
			var q: Vector2 = dm._point(i, s)
			var q2: Vector2 = dm._point(i, s + 3.0)
			var tg: Vector2 = (q2 - q).normalized() if q2.distance_to(q) > 1e-3 else Vector2(0, -1)
			var nrm: Vector2 = Vector2(-tg.y, tg.x)
			var t: PackedFloat32Array = _troncs(fo, q, 22.0)
			var n: int = 0
			for k in range(0, t.size() - 1, 2):
				var d: Vector2 = Vector2(t[k], t[k + 1]) - q
				if absf(d.dot(tg)) < 10.0 and absf(d.dot(nrm)) < DEC_MAX + Dameuses.DEMI_LARG:
					n += 1
			if n > 0:
				cands.append([i, s, n])
			s += 20.0
	cands.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) > int(b[2]))
	# (endroits pris sur des pistes différentes d'abord)
	var pistes: Dictionary = {}
	for c in cands:
		if _endroits.size() >= _n_endroits:
			break
		if pistes.has(int(c[0])):
			continue
		pistes[int(c[0])] = true
		_endroits.append(c)
	print("endroits de forêt sur la bande damée : %d candidats, %d retenus %s" % [cands.size(), _endroits.size(),
		str(_endroits.map(func(c): return "%d@%.0f:%d" % [int(c[0]), float(c[1]), int(c[2])]))])


func _places(fo: ReliefForet) -> void:
	var pil = _main.get("dameuse_pilote")
	if pil == null:
		print("(pas de dameuse pilotable : places non contrôlées)")
		return
	pil.set("_places", [])
	pil.call("_calculer_places")
	var n: int = int(pil.call("n_places"))
	var dans: int = 0
	var r: float = Vector2(DameusePilote.BOITE.x, DameusePilote.BOITE.z).length() * 0.5 + 0.5
	for k in range(n):
		var p: Vector3 = pil.call("place", k)
		var q: Vector2 = Vector2(p.x, p.z)
		var t: PackedFloat32Array = _troncs(fo, q, r)
		for j in range(0, t.size() - 1, 2):
			if Vector2(t[j], t[j + 1]).distance_to(q) < r:
				dans += 1
				print("  place %d en %s : tronc à %.1f m" % [k, str(p.snappedf(0.1)), Vector2(t[j], t[j + 1]).distance_to(q)])
				break
	_verif("places des dameuses garées hors des arbres", dans == 0, "%d places, %d dans les arbres" % [n, dans])


func _tick() -> void:
	_f += 1
	var rel = _main.get("relief")
	if rel == null or not rel.pret or _f < 30:
		return
	if _t0 < 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret or _f < _t0 + 120:
		return
	var dm: Dameuses = _main.get("dameuses")
	var fo: ReliefForet = _foret()
	match _phase:
		"charge":
			if dm == null or not dm._prete:
				return
			if fo == null:
				_verif("forêt du pack HD chargée (--pack-hd, --foret)", false)
				_fin()
				return
			_chercher_endroits(dm, fo)
			_places(fo)
			_phase = "suivant"
		"suivant":
			for k in range(dm.engins.size() - 1, -1, -1):
				dm._retirer(k)
			_k += 1
			if _k >= _endroits.size():
				_verif("dameuses : aucun tronc traversé", _total == 0, "%d troncs touchés sur %d endroits, %d demi-tours devant les arbres" % [
					_total, _endroits.size(), _demi_tours])
				_fin()
				return
			var c: Array = _endroits[_k]
			var i: int = int(c[0])
			var s0: float = clampf(float(c[1]) - 30.0, 6.0, dm._long(i) - 6.0)
			var q: Vector2 = dm._point(i, s0)
			_main.skieur.global_position = Vector3(q.x, rel.hauteur_sol(q.x, q.y) + 1.0, q.y + 25.0)
			_e = dm.forcer(i, s0, 1.0)
			_e["dec"] = 0.0
			_touches = {}
			_t = 0.0
			_phase = "suivi"
		"suivi":
			_t += 1.0 / 60.0
			var nv = _e.get("noeud")
			if nv == null or not is_instance_valid(nv):
				print("  endroit %d : dameuse retirée après %.1f s, %d troncs touchés" % [_k + 1, _t, _touches.size()])
				_total += _touches.size()
				_phase = "suivant"
				return
			var n: Node3D = nv
			# (le skieur la suit à 25 m : loin de la caméra, Dameuses la retire)
			if int(_t * 60.0) % 30 == 0:
				var pn: Vector3 = n.global_position
				_main.skieur.global_position = Vector3(pn.x, rel.hauteur_sol(pn.x, pn.z + 25.0) + 1.0, pn.z + 25.0)
				var cam: Camera3D = get_root().get_viewport().get_camera_3d()
				if cam != null:
					cam.global_position = _main.skieur.global_position + Vector3(0, 2, 0)
			var tr: Transform3D = n.global_transform
			var c2: Vector2 = Vector2(tr.origin.x, tr.origin.z)
			var ax: Vector3 = tr.basis.x.normalized()
			var az: Vector3 = tr.basis.z.normalized()
			var t: PackedFloat32Array = fo.troncs_pres(c2, Dameuses.DEMI_LONG + 1.0)
			for j in range(0, t.size() - 1, 2):
				var d: Vector3 = Vector3(t[j] - c2.x, 0.0, t[j + 1] - c2.y)
				if absf(d.dot(ax)) < Dameuses.DEMI_LARG - MARGE and absf(d.dot(az)) < Dameuses.DEMI_LONG - MARGE:
					var cle: Vector2i = Vector2i(roundi(t[j] * 100.0), roundi(t[j + 1] * 100.0))
					if not _touches.has(cle):
						_touches[cle] = true
						if _touches.size() <= 3:
							print("    tronc en (%.1f, %.1f) dans la caisse (dameuse en %s, t = %.1f s)" % [t[j], t[j + 1], str(tr.origin.snappedf(0.1)), _t])
			if _t >= _duree:
				var c3: Array = _endroits[_k]
				var dt_n: int = int(_e.get("n_demi_arbres", 0))
				print("  endroit %d : piste %d à %.0f m (%d troncs sur la bande) — %d troncs touchés, %d demi-tours devant les arbres, décalage final %.1f m" % [
					_k + 1, int(c3[0]), float(c3[1]), int(c3[2]), _touches.size(), dt_n, float(_e.get("dec", 0.0))])
				_total += _touches.size()
				_demi_tours += dt_n
				_phase = "suivant"


func _fin() -> void:
	print("BANC_DAMEUSES_ARBRES " + ("OK" if _ok else "ECHEC"))
	_phase = "fin"
	FinBanc.quitter(self, _main, 0 if _ok else 1)
