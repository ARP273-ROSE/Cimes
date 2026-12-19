## Sièges « goutte d'eau » (2 et 3 places, pinces fixes) : sur chaque ligne de la station qui les porte, un siège en
## ligne de chaque brin, pris près du skieur (posé à la gare aval), est contrôlé dans le monde :
##   - regard des passagers (−Z du véhicule) dans le sens de la marche (déplacement mesuré sur 0,5 s) : face à
##     l'amont sur le brin montant, à l'aval sur le brin descendant ;
##   - oreille de la pince (pivot, +X du véhicule) à l'EXTÉRIEUR de la boucle du câble (côté opposé à l'autre brin) ;
##   - haut de la suspente du modèle (sommets les plus hauts du maillage « siege ») dans l'oreille, à 6 cm près.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_gouttes.gd -- --mode=normal [--station=X.cimes]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _i: int = -1
var _debut: int = 0
var _lg: LigneRemontee = null
var _a_faire: Array = []
var _ok: bool = true
var _suivis: Array = []      # [véhicule, position monde, brin montée ?]
var _n_ok: int = 0


func _initialize() -> void:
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
			print("BANC_GOUTTES ECHEC : remontées pas posées")
			FinBanc.quitter(self, _main, 1)
		return
	if _i < 0:
		for e in _main.remontees.lignes:
			var lg: LigneRemontee = e[0]
			var m: String = lg._modele_siege()
			if m.begins_with("siege_goutte"):
				_a_faire.append(lg)
				print("GOUTTE ligne %s (%s, %s, modèle %s), milieu %s" % [lg.name, lg.famille, "montée à droite" if lg.sens_droite else "montée à gauche",
					"présent" if Modeles3D.existe(m) else "ABSENT", e[1]])
		print("LIGNES %d à siège goutte" % _a_faire.size())
		_suivante()
		return
	if _suivis.is_empty():
		var pret: bool = _lg.pret and _f > _debut + 240
		if not pret and _f < _debut + 18000:
			return
		if not _lg.pret:
			print("VERDICT ECHEC %s : pas construite" % _lg.name)
			_ok = false
			_suivante()
			return
		_choisir(_lg)
		if _suivis.is_empty():
			print("VERDICT ECHEC %s : aucun siège en ligne près du skieur" % _lg.name)
			_ok = false
			_suivante()
		return
	if _f < _debut + 30:
		return
	_mesurer(_lg)
	_suivis.clear()
	_suivante()


func _suivante() -> void:
	_i += 1
	if _i >= _a_faire.size():
		print("BANC_GOUTTES %s (%d sièges contrôlés)" % ["OK" if _ok and _n_ok > 0 else "ECHEC", _n_ok])
		FinBanc.quitter(self, _main, 0 if _ok and _n_ok > 0 else 1)
		return
	_lg = _a_faire[_i]
	_debut = _f
	_main.aller_a_remontee(_lg)


func _local(lg: LigneRemontee, p: Vector3) -> Vector3:
	return lg.global_transform.affine_inverse() * p


## Par brin, le siège en ligne (hors gares, à jour) le plus proche de la gare aval.
func _choisir(lg: LigneRemontee) -> void:
	var L: float = lg.longueur_h()
	var x_m: float = signf(lg._x_brin(true))
	for montee in [true, false]:
		var best: VehiculeRemontee = null
		var best_d: float = INF
		for i in range(lg.nombre_vehicules()):
			var v: VehiculeRemontee = lg.vehicule(i)
			if not lg.vehicule_a_jour(i) or not v.is_inside_tree() or not v.visible:
				continue
			var p: Vector3 = _local(lg, v.global_position)
			var d: float = -p.z
			if d < 25.0 or d > L - 25.0 or (signf(p.x) == x_m) != montee:
				continue
			if d < best_d:
				best_d = d
				best = v
		if best != null:
			_suivis.append([best, best.global_position, montee])
	_debut = _f


## Haut de la suspente du modèle dans le repère du véhicule : milieu des sommets à moins de 3 cm du plus haut.
func _haut_suspente(v: VehiculeRemontee) -> Vector3:
	# (nœud « Siege » fusionné en ligne : sa place de VehiculeRemontee._siege_glb)
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, -v._haut_suspente() - 0.12, v._dz_siege()))
	var m: Mesh = (Modeles3D.maillages(v.modele_siege) as Dictionary).get("siege")
	if m == null:
		print("   maillages du modèle : ", (Modeles3D.maillages(v.modele_siege) as Dictionary).keys())
		return Vector3.INF
	var pts: Array = []
	var ymax: float = -INF
	for k in range(m.get_surface_count()):
		var a: PackedVector3Array = m.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]
		for q in a:
			ymax = maxf(ymax, q.y)
			pts.append(q)
	var s: Vector3 = Vector3.ZERO
	var n: int = 0
	for q in pts:
		if (q as Vector3).y > ymax - 0.03:
			s += q
			n += 1
	return xf * (s / maxf(n, 1))


func _mesurer(lg: LigneRemontee) -> void:
	var gx: Vector3 = lg.global_transform.basis.x.normalized()
	var verdict: bool = true
	var txt: PackedStringArray = PackedStringArray()
	var brins: Dictionary = {}
	for e in _suivis:
		var v: VehiculeRemontee = e[0]
		var montee: bool = e[2]
		brins[montee] = true
		var dep: Vector3 = v.global_position - (e[1] as Vector3)
		dep.y = 0.0
		var face: Vector3 = -v.global_transform.basis.z
		face.y = 0.0
		var cos_face: float = face.normalized().dot(dep.normalized()) if dep.length() > 0.05 else NAN
		# montée face à l'amont : d croît vers −Z de la ligne
		var amont: Vector3 = -lg.global_transform.basis.z
		amont.y = 0.0
		var face_amont: float = face.normalized().dot(amont.normalized())
		# extérieur de la boucle : du côté du brin, loin de l'autre
		var x_v: float = _local(lg, v.global_position).x
		var ext: Vector3 = gx * signf(x_v)
		var oreille: Vector3 = v.global_transform * v.pivot - v.global_position
		var o_ext: float = oreille.dot(ext)
		var hs: Vector3 = _haut_suspente(v)
		var ecart_susp: float = Vector2(hs.x - v.pivot.x, hs.z - v.pivot.z).length() if hs.is_finite() else INF
		var ok_v: bool = not is_nan(cos_face) and cos_face > 0.95 and o_ext > 0.10 and ecart_susp < 0.06 \
			and ((face_amont > 0.9) if montee else (face_amont < -0.9))
		verdict = verdict and ok_v
		if ok_v:
			_n_ok += 1
		txt.append("%s n°%d : regard·marche %.3f, regard·amont %+.3f, oreille %+.2f m vers l'extérieur, haut de suspente à %.3f m de l'oreille (%s), vitesse %.2f m/s → %s" % [
			"montée" if montee else "descente", v.numero, cos_face, face_amont, o_ext, ecart_susp,
			"%.2f,%.2f,%.2f" % [hs.x, hs.y, hs.z] if hs.is_finite() else "?", dep.length() / 0.5, "OK" if ok_v else "FAUX"])
	if brins.size() < 2:
		verdict = false
		txt.append("un seul brin trouvé")
	_ok = _ok and verdict
	print("VERDICT %s %s (%s, %d places) : %s" % ["OK" if verdict else "ECHEC", lg.name, lg.famille, 2 if lg.famille == "siege_fixe_2" else 3, " | ".join(txt)])
