## Câble dans la gorge des galets des batteries de nez de gare (et des pylônes avec --pylones) : pour chaque galet,
## l'écart du câble DESSINÉ (boucle tracée moins la flèche affichée) au fond de gorge, en 3D dans le repère du galet :
## radial (+ : câble décollé du galet, − : câble dans le galet) et latéral (le long de l'axe du galet). Galets calés
## comme près du point de vue (LigneRemontee._caler_galets). Échoue au-delà de --seuil (m, défaut 0,010).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_batteries.gd -- --mode=normal --station=X.cimes
##       --lignes=clé,clé | --monocables   [--pylones] [--seuil=0.01] [--calage-gd] (calage GDScript, pas le noyau)
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _i: int = -1
var _debut: int = 0
var _lg: LigneRemontee = null
var _lignes: PackedStringArray = PackedStringArray()
var _monocables: bool = false
var _pylones: bool = false
var _seuil: float = 0.010
var _a_faire: Array = []
var _ok: bool = true
var _vus: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_lignes = a.trim_prefix("--lignes=").split(",", false)
		elif a == "--monocables":
			_monocables = true
		elif a == "--calage-gd":
			LigneRemontee.calage_noyau = false
		elif a == "--pylones":
			_pylones = true
		elif a.begins_with("--seuil="):
			_seuil = float(a.trim_prefix("--seuil="))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		if _f > _t0 + 7200:
			print("BANC_BATTERIES ECHEC : remontées pas posées")
			FinBanc.quitter(self, _main, 1)
		return
	if _i < 0:
		for e in _main.remontees.lignes:
			var lg: LigneRemontee = e[0]
			if String(lg.name) in _lignes or (_monocables and not lg.tricable() and not lg.teleski() and not lg.vaetvient()):
				_a_faire.append(lg)
		print("LIGNES %d à mesurer" % _a_faire.size())
		_suivante()
		return
	var pret: bool = _lg.pret or (_lg.nombre_vehicules() > 0 and _f > _debut + 900)
	if not pret and _f < _debut + 18000:
		return
	if not pret:
		print("LIGNE %s : pas construite" % _lg.name)
		_ok = false
	else:
		_mesurer(_lg)
	_suivante()


func _suivante() -> void:
	_i += 1
	if _i >= _a_faire.size():
		print("BANC_BATTERIES %s (%d galets mesurés)" % ["OK" if _ok and _vus > 0 else "ECHEC", _vus])
		FinBanc.quitter(self, _main, 0 if _ok and _vus > 0 else 1)
		return
	_lg = _a_faire[_i]
	_debut = _f
	_main.aller_a_remontee(_lg)


## Hauteur du câble tracé (boucle) au droit de d, brin donné (comme bench_galets_lignes_3d).
func _y_trace(lg: LigneRemontee, d: float, montee: bool) -> float:
	# (segment du brin : x à 0,5 m de celui du brin en d — ligne coudée, l'axe décalé peut passer le brin de l'autre côté)
	var x: float = lg._point_brin(d, montee).x
	var b: PackedVector3Array = lg._boucle
	var n: int = b.size()
	for i in range(n):
		var a: Vector3 = b[i]
		var c: Vector3 = b[(i + 1) % n]
		if absf(a.x - c.x) > 0.5 or absf(a.x - x) > 0.5:
			continue
		var z0: float = minf(-a.z, -c.z)
		var z1: float = maxf(-a.z, -c.z)
		if d >= z0 and d <= z1 and z1 > z0:
			return lerpf(a.y, c.y, (d - (-a.z)) / ((-c.z) - (-a.z)))
	return lg.y_cable(d, montee)


## Point du câble dessiné en d (repère de la ligne).
func _cable(lg: LigneRemontee, d: float, montee: bool) -> Vector3:
	var p: Vector3 = lg._point_brin(d, montee)
	p.y = _y_trace(lg, d, montee) - lg._fleche_affichee(d, montee)
	return p


func _mesurer(lg: LigneRemontee) -> void:
	# galets calés partout (pas seulement à 100 m du point de vue), deux passes (une image sur deux)
	var va: bool = lg.vue_active
	lg.vue_active = false
	# (va-et-vient : un seul brin d'un seul pylône recalé à chaque passe, FunitelMarche.caler_galets)
	for _p in range(4 * lg._pyl.size() + 2 if lg.navette() else 2):
		lg._caler_galets()
	lg.vue_active = va
	var pire: float = 0.0
	for q in lg._pyl:
		var py: PyloneRemontee = q[0]
		var batt: bool = String(py.name).begins_with("Batterie")
		if not batt and not _pylones:
			continue
		for montee in [true, false]:
			var tete: Node3D = py.get_node_or_null("TeteMontee" if montee else "TeteDescente")
			if tete == null:
				continue
			var dq: float = float(q[1])
			print("   %s %s d=%.1f : tracé − y_cable %+.0f mm, flèche affichée %+.0f mm, flèche %+.0f mm" % [py.name, "montée" if montee else "descente", dq,
				(_y_trace(lg, dq, montee) - lg.y_cable(dq, montee)) * 1000.0, lg._fleche_affichee(dq, montee) * 1000.0, lg._fleche(dq, montee) * 1000.0])
			var k: int = 0
			var rad: Array = []
			var lat: Array = []
			for e in py._paires[montee]:
				var s: float = e[5]
				var zp: float = (e[1] as Vector3).z
				var b: Array = py._base_paire(e)
				# (lacet de la paire posé à la construction sur une ligne coudée, PyloneRemontee.cable_lat)
				var xf_p: Transform3D = Transform3D(Basis.from_euler(Vector3(float(b[1]), (e[0] as Node3D).rotation.y, 0.0)), b[0])
				var xf: Transform3D = py.transform * tete.transform * xf_p
				for za in ([float(e[3])] if float(e[3]) == float(e[4]) else [float(e[3]), float(e[4])]):
					var c: Vector3 = xf * Vector3(0.0, -s * 0.11, za - zp)
					var ax: Vector3 = (xf.basis * Vector3.RIGHT).normalized()
					var haut: Vector3 = (xf.basis * Vector3.UP).normalized()
					# point du câble le plus proche de l'axe du galet (distance dans le plan du galet)
					var best: float = INF
					var v_best: Vector3 = Vector3.ZERO
					for j in range(-150, 151):
						var dk: float = -c.z + j * 0.01
						var v: Vector3 = _cable(lg, dk, montee) - c
						if lg.funitel():      # (_cable est au milieu de la voie, les deux câbles à ± e/2)
							v.x += lg.e_funitel() * 0.5 * (-1.0 if v.x > 0.0 else 1.0)
						var w: Vector3 = v - ax * v.dot(ax)
						if w.length() < best:
							best = w.length()
							v_best = v
					var w2: Vector3 = v_best - ax * v_best.dot(ax)
					# (s = −1 : galet sous le câble, le câble doit être au-dessus de l'axe du galet)
					var cote: float = signf(w2.dot(haut)) * -s
					var r: float = (w2.length() if cote > 0.0 else -w2.length()) - py.r_galet - PyloneRemontee.R_CABLE
					rad.append(r)
					lat.append(v_best.dot(ax))
					pire = maxf(pire, maxf(absf(r), absf(v_best.dot(ax))))
					if absf(r) > _seuil or absf(v_best.dot(ax)) > _seuil:
						_ok = false
					k += 1
					_vus += 1
			# galets fixes d'un grand pylône à cadres (PyloneCadres) : tous sous le câble
			for g in py.roues_fixes:
				if bool(g[2]) != montee:
					continue
				var c2: Vector3 = py.transform * (g[0] as Vector3)
				var v2: Vector3 = Vector3(0.0, INF, 0.0)
				for j in range(-60, 61):
					var v3: Vector3 = _cable(lg, -c2.z + j * 0.01, montee) - c2
					if Vector2(v3.y, v3.z).length() < Vector2(v2.y, v2.z).length():
						v2 = v3
				var r2: float = Vector2(v2.y, v2.z).length() * signf(v2.y) - py.r_galet - PyloneRemontee.R_CABLE
				# (_cable : au milieu de la voie ; en travers, chaque train est au droit de son câble par construction)
				rad.append(r2)
				lat.append(0.0)
				pire = maxf(pire, absf(r2))
				_ok = _ok and absf(r2) <= _seuil
				_vus += 1
			if rad.is_empty():
				continue
			var txt: PackedStringArray = PackedStringArray()
			for j in range(rad.size()):
				txt.append("%+.0f/%+.0f" % [float(rad[j]) * 1000.0, float(lat[j]) * 1000.0])
			var mx: float = 0.0
			for j in range(rad.size()):
				mx = maxf(mx, maxf(absf(float(rad[j])), absf(float(lat[j]))))
			print("GORGE %s %s %s %s : %d galets, pire %.0f mm (radial/latéral mm, du nez vers la ligne ou l'inverse) %s" % [
				"OK" if mx <= _seuil else "ECHEC", lg.name, py.name, "montée" if montee else "descente", rad.size(), mx * 1000.0, " ".join(txt)])
	print("LIGNE %s : pire écart %.0f mm" % [lg.name, pire * 1000.0])
