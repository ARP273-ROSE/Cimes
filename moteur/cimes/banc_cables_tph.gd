## Banc des câbles DESSINÉS des téléphériques et du 3S d'une station : hors des sabots, le porteur doit suivre sa chaînette
## (rayon a·(1+p²)^1,5, des kilomètres) ; le tracteur libre doit quitter les attaches du chariot dans la pente de sa
## chaînette, de chaque côté, et ne jamais sauter quand la cabine avance.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_cables_tph.gd -- --mode=normal --station=X.cimes [--lignes=clé,clé]
## Chaque mesure est donnée AVANT (tracé de la 0.2.24, refait ici : porteur à plat jusqu'au nez, appuis du tracteur à
## ± 2,6 m du chariot, pylône d'un seul point) et APRÈS (tracé du moteur). Aucun nom de ligne ici.
##   PORTEUR : brisure la plus forte d'un segment dessiné au suivant (1 m), hors sabots, et le rayon qu'elle fait ;
##             écart de pente à la chaînette à 1,5 m du nez ; pente au quai.
##   TRACTEUR : cabine posée en 40 points de la ligne et près des gares et des pylônes ; angle entre le premier mètre
##             dessiné après l'attache et la chaînette de la portée, au pire ; saut le plus fort d'un point fixe à plus de
##             15 m des cabines quand elles avancent de 0,2 m, d'un bout à l'autre.
extends SceneTree

const SEUIL_PORTEUR: float = 0.3      # degrés par mètre, hors sabots
const SEUIL_TRACTEUR: float = 0.5     # degrés
const SEUIL_SAUT: float = 0.15        # m pour 0,2 m de cabine

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _a_faire: Array = []
var _lg: LigneRemontee = null
var _depuis: int = 0
var _avant: bool = false
var _fini: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String) -> void:
	print("%s %s — %s" % ["[OK]  " if cond else "[ECHEC]", label, detail])
	_ok = _ok and cond


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _fini or relief == null or not relief.pret or _f < 30:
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
			if (l is Telepherique and not (l is Funival) or l.tricable()) and (_seules.is_empty() or String(l.name) in _seules):
				_a_faire.append(l)
		_verif("lignes à mesurer", not _a_faire.is_empty(), "%d" % _a_faire.size())
		_depuis = _f
	if _lg == null:
		if _a_faire.is_empty():
			_fini = true
			print("BANC_CABLES_TPH " + ("OK" if _ok else "ECHEC"))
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
	if _lg is Telepherique:
		_mesurer(_lg as Telepherique)
	else:
		_mesurer_3s(_lg)
	_lg = null


func _deg(a: Vector2, b: Vector2) -> float:
	return rad_to_deg(atan2(b.y - a.y, b.x - a.x))


## Sabots de la ligne, en d : [début, fin].
func _sabots(lg: LigneRemontee) -> Array:
	var L: float = lg.longueur_h()
	var z: Array = []
	if lg.tricable():
		z = [[-99.0, LigneRemontee.NEZ_3S], [L - LigneRemontee.NEZ_3S, L + 99.0]]
		for p in lg.pylones:
			var b: Vector2 = LigneRemontee.bouts_sabot_3s(p)
			z.append([b.x, b.y])
		return z
	for p2 in lg.pylones:
		z.append([float(p2["d"]) - lg.sabot_vv() * 0.5, float(p2["d"]) + lg.sabot_vv() * 0.5])
	var arcs: Array = lg.get("_arc_nez")
	for k in range(2):
		var h: float = 2.0 * float(lg._h_nez[k])
		var a: float = (arcs[k] as Vector2).x
		if h > 0.0:
			z.append([0.0, h] if k == 0 else [L - h, L])
		if a > 0.0:
			z.append([-a, 0.0] if k == 0 else [L, L + a])
	return z


## Porteur dessiné (sommets d'un mètre) : [brisure maxi hors sabots (°/m), d, brisure maxi sur sabot, d].
func _brisures(lg: LigneRemontee, f: Callable, d0: float, d1: float) -> Array:
	var z: Array = _sabots(lg)
	var r: Array = [0.0, 0.0, 0.0, 0.0]
	var d: float = ceilf(d0) + 1.0
	while d < d1 - 1.0:
		var b: float = absf(_deg(Vector2(d, f.call(d)), Vector2(d + 1.0, f.call(d + 1.0))) - _deg(Vector2(d - 1.0, f.call(d - 1.0)), Vector2(d, f.call(d))))
		var sur: bool = false
		for q in z:
			sur = sur or (d > float(q[0]) - 1.0 and d < float(q[1]) + 1.0)
		var i: int = 2 if sur else 0
		if b > r[i]:
			r[i] = b
			r[i + 1] = d
		d += 1.0
	return r


func _dire_porteur(nom: String, quand: String, r: Array, a: float) -> void:
	print("  PORTEUR %s %s : hors sabots %.2f°/m à d=%.0f m (rayon %.0f m, chaînette ~%.0f m) ; sur sabot %.2f°/m à d=%.0f m (rayon %.1f m)" % [
		nom, quand, r[0], r[1], 1.0 / maxf(deg_to_rad(r[0]), 1e-6), a, r[2], r[3], 1.0 / maxf(deg_to_rad(r[2]), 1e-6)])


func _mesurer_3s(lg: LigneRemontee) -> void:
	var r: Array = _brisures(lg, func(d: float) -> float: return lg.y_cable(clampf(d, 0.0, lg.longueur_h()), true), 0.0, lg.longueur_h())
	_dire_porteur(String(lg.name), "3S", r, lg._a_montee)
	_verif("%s : porteur en chaînette hors sabots" % lg.name, r[0] < SEUIL_PORTEUR, "%.2f°/m" % r[0])


func _mesurer(lg: Telepherique) -> void:
	var n: String = String(lg.name)
	var L: float = lg.longueur_h()
	lg.set_process(false)
	var pyl: Array = []
	for p in lg.pylones:
		pyl.append(int(p["d"]))
	print("LIGNE %s L=%.0f m, pylônes %s, sabots dans la gare %s, en avant du nez %s, levée au nez %s, a=%.0f m" % [n, L, pyl,
		lg.get("_arc_nez"), lg._h_nez, lg._leve_nez, lg._a_montee])
	var d0: float = -13.0 if not lg.porte_a_faux(true) else -4.0
	var d1: float = L + (13.0 if not lg.porte_a_faux(false) else 4.0)
	var f: Callable = func(d: float) -> float: return lg._y_porteur_gare(d, true)
	var ap: Array = _brisures(lg, f, d0, d1)
	# le tracé d'avant : ni sabot dans la gare ni levée, porteur à plat jusqu'au nez (gares à sabot d'origine : inchangées)
	var garde: Array = [lg._h_nez.duplicate(), lg._leve_nez.duplicate(), lg._arc_nez.duplicate()]
	for k in range(2):
		if not lg._a_sabot(k == 0):
			lg._h_nez[k] = 0.0
			lg._leve_nez[k] = 0.0
			lg._arc_nez[k] = Vector2.ZERO
	var av: Array = _brisures(lg, f, d0, d1)
	lg._h_nez = garde[0]
	lg._leve_nez = garde[1]
	lg._arc_nez = garde[2]
	_dire_porteur(n, "avant", av, lg._a_montee)
	_dire_porteur(n, "après", ap, lg._a_montee)
	for aval in [true, false]:
		var s: float = 1.0 if aval else -1.0
		var nez: float = 0.0 if aval else L
		var bout: float = 2.0 * float(lg._h_nez[0 if aval else 1])
		var x: float = nez + s * (bout + 1.0)
		print("  gare %s : quai %.1f°, sortie du sabot %.2f°, 20 m plus loin %.2f°" % ["aval" if aval else "amont",
			_deg(Vector2(0, f.call(nez - s * 7.5)), Vector2(1, f.call(nez - s * 6.5))),
			_deg(Vector2(0, f.call(x)), Vector2(1, f.call(x + s))), _deg(Vector2(0, f.call(x + s * 20.0)), Vector2(1, f.call(x + s * 21.0)))])
	_verif("%s : porteur en chaînette hors sabots" % n, ap[0] < SEUIL_PORTEUR, "%.2f°/m (avant %.2f)" % [ap[0], av[0]])
	if lg.tracteur_libre():
		_tracteur(lg, n, L)
	lg.set_process(true)


## Pose la cabine 0 en d (l'autre en face).
func _poser(lg: Telepherique, d: float) -> void:
	lg._s = d
	lg._s_cab1 = lg._x_quai(true) + lg._x_quai(false) - d
	lg._maj_positions()


## Appuis d'avant (0.2.24).
func _appuis_avant(lg: Telepherique, d: float, montee: bool) -> Array:
	var L: float = lg.longueur_h()
	var y_tr: float = Telepherique.Y_TRACTEUR_TPH
	var ap: Array = [Vector3(0.0, lg.terrain(0.0) + lg.H_CABLE_GARE - y_tr, 0.0)]
	var a: float = clampf(d - 2.6, 0.0, L)
	var b: float = clampf(d + 2.6, 0.0, L)
	for p in lg.pylones:
		if float(p["d"]) > 2.0 and float(p["d"]) < a - 2.0:
			ap.append(Vector3(float(p["d"]), lg.y_cable(float(p["d"]), montee) - y_tr, 0.0))
	if a > 2.0 and a < L - 2.0:
		ap.append(Vector3(a, lg._y_chariot(a, montee) - y_tr, 0.0))
	if b > 2.0 and b < L - 2.0:
		ap.append(Vector3(b, lg._y_chariot(b, montee) - y_tr, 1.0))
	for p2 in lg.pylones:
		if float(p2["d"]) > b + 2.0 and float(p2["d"]) < L - 2.0:
			ap.append(Vector3(float(p2["d"]), lg.y_cable(float(p2["d"]), montee) - y_tr, 0.0))
	ap.append(Vector3(L, lg.terrain(L) + lg.H_CABLE_GARE - y_tr, 0.0))
	return ap


## Hauteur du câble en d entre ces appuis (rouleaux au sol non comptés), comme le nuanceur.
## `a` : paramètre de chaînette (m), ou de quoi le calculer par portée (Telepherique.a_tracteur_portee).
func _y(ap: Array, d: float, a: Variant) -> float:
	for i in range(1, ap.size()):
		if d <= ap[i].x:
			if ap[i].z > 0.75:
				return lerpf(ap[i - 1].y, ap[i].y, (d - ap[i - 1].x) / maxf(ap[i].x - ap[i - 1].x, 0.01))
			var ap_i: float = float((a as Callable).call(ap[i - 1], ap[i])) if a is Callable else float(a)
			return LigneRemontee.chainette(d, ap[i - 1].x, ap[i - 1].y, ap[i].x, ap[i].y, ap_i)
	return ap[ap.size() - 1].y


## Abscisse dessinée de l'anneau posé en d (glissé sur l'appui à moins d'un demi-pas).
func _glisse(ap: Array, d: float) -> float:
	var r: float = d
	for q in ap:
		if absf(q.x - d) < 0.5:
			r = q.x
			if q.z > 0.25:
				break
	return r


## Angle (°) entre la pente dessinée sur le mètre qui suit le bout du chariot (1,95 m) et celle 6 à 8 m plus loin.
func _angle(lg: Telepherique, ap: Array, d: float, montee: bool, sens: float, a: Variant, glisse: bool) -> float:
	var L: float = lg.longueur_h()
	var inc: float = lg._chariots[0 if montee else 1].y
	var att: float = d + sens * Telepherique.Z_ATTACHE_TR * cos(inc) + Telepherique.Y_TRACTEUR_TPH * sin(inc)
	var pas: float = L / float(maxi(int(ceil(L / Telepherique.PAS_TUBE_TRACTEUR)), 2))
	var dessine := func(x: float) -> float:
		# (l'anneau glissé peut passer de l'autre côté de x : on cherche le segment entre anneaux à leur place dessinée)
		var k: float = floorf(x / pas) - 1.0
		var u: float = k * pas
		var w: float = u
		for j in range(4):
			u = w if j > 0 else (_glisse(ap, u) if glisse else u)
			w = (k + 1.0 + j) * pas
			if glisse:
				w = _glisse(ap, w)
			if w >= x and w > u:
				break
		return lerpf(_y(ap, u, a), _y(ap, w, a), clampf((x - u) / maxf(w - u, 0.01), 0.0, 1.0))
	var p0: float = _deg(Vector2(0, dessine.call(att + sens * 0.1)), Vector2(1.0, dessine.call(att + sens * 1.1)))
	var p1: float = _deg(Vector2(0, dessine.call(att + sens * 6.0)), Vector2(2.0, dessine.call(att + sens * 8.0)))
	return absf(p0 - p1)


func _a_vrai(lg: Telepherique, d: float, montee: bool) -> Callable:
	return func(p: Vector3, q: Vector3) -> float: return lg.a_tracteur_portee(p.x, p.y, q.x, q.y, montee, p.x > d)


func _tracteur(lg: Telepherique, n: String, L: float) -> void:
	var a: float = float(lg.reglage("a_tracteur", 1000.0))
	var pos: Array = []
	for k in range(1, 40):
		pos.append(L * k / 40.0)
	for e in [12.0, 20.0, 40.0]:
		pos.append(e)
		pos.append(L - e)
		for p in lg.pylones:
			pos.append(float(p["d"]) - e - 10.0)
			pos.append(float(p["d"]) + e + 10.0)
	var pire: Array = [0.0, 0.0]
	var moy: Array = [0.0, 0.0]
	var ou: Array = ["", ""]
	var nb: int = 0
	for d in pos:
		_poser(lg, d)
		for i in range(2):
			var dv: float = lg._vehicules[i][1]
			var aps: Array = [_appuis_avant(lg, dv, i == 0), lg.appuis_tracteur(dv, i == 0)]
			for sens in [-1.0, 1.0]:
				# (pas d'appui dans les 10 m après le bout : la pente de la chaînette ne se lit pas sur un galet)
				var bout: float = dv + sens * 6.5
				var gene: bool = bout < 4.0 or bout > L - 4.0
				for p2 in lg.pylones:
					gene = gene or absf(bout - float(p2["d"])) < 13.0
				if gene:
					continue
				nb += 1
				for q in range(2):
					var an: float = _angle(lg, aps[q], dv, i == 0, sens, a if q == 0 else _a_vrai(lg, dv, i == 0), q == 1)
					moy[q] += an
					if an > pire[q]:
						pire[q] = an
						ou[q] = "voie %d, cabine à %.0f m, côté %s" % [i, dv, "amont" if sens > 0.0 else "aval"]
	# sauts, cabine poussée de 0,2 m d'un quai à l'autre
	var saut: Array = [0.0, 0.0]
	var ou_s: Array = ["", ""]
	var prec: Array = [[], []]
	var dc: float = lg._x_quai(true)
	while dc < lg._x_quai(false):
		_poser(lg, dc)
		for q2 in range(2):
			var ys: PackedFloat32Array = PackedFloat32Array()
			var ap: Array = _appuis_avant(lg, dc, true) if q2 == 0 else lg.appuis_tracteur(dc, true)
			for k2 in range(1, 24):
				ys.append(_y(ap, L * k2 / 24.0, a if q2 == 0 else _a_vrai(lg, dc, true)))
			if not (prec[q2] as Array).is_empty():
				for k3 in range(23):
					var x: float = L * (k3 + 1) / 24.0
					var dy: float = absf(ys[k3] - prec[q2][0][k3])
					if absf(x - dc) > 15.0 and dy > saut[q2]:
						saut[q2] = dy
						ou_s[q2] = "point à %.0f m, cabine à %.0f m" % [x, dc]
			prec[q2] = [ys]
		dc += 0.2
	for q3 in range(2):
		print("  TRACTEUR %s %s : départ du chariot à %.2f° de sa chaînette au pire (%s), %.2f° en moyenne sur %d départs ; saut %.3f m au pire pour 0,2 m (%s)" % [
			n, ["avant", "après"][q3], pire[q3], ou[q3], moy[q3] / maxi(nb, 1), nb, saut[q3], ou_s[q3]])
	_verif("%s : tracteur dans sa chaînette dès l'attache" % n, pire[1] < SEUIL_TRACTEUR, "%.2f° (avant %.2f°)" % [pire[1], pire[0]])
	_verif("%s : tracteur sans saut" % n, saut[1] < SEUIL_SAUT, "%.3f m (avant %.3f m)" % [saut[1], saut[0]])
