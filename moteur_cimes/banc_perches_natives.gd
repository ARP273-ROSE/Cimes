## Perches des débrayables : module C++ (NoyauPerches) contre script, perche par perche. Une image sur cinq, chaque perche en
## ligne est posée deux fois depuis le même état, par le script puis par le module ; écarts de place, d'angle et d'état. La
## ligne passe par la marche, l'arrêt, la reprise, l'arrêt d'urgence et la reprise, observateur en va-et-vient, perches vides et
## tenues. Puis la traction d'un skieur, la perche tendue et l'équilibre, sur des états tirés au sort (graine fixe).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_perches_natives.gd -- --mode=normal --station=X.cimes
##       --lignes=a,b [--vents=0,20] [--duree=90] [--pas-variable] [--journal=FICHIER [--script]]
## --journal : place de chaque bout de perche toutes les 10 images, pour comparer deux passages entiers (--script : sans module).
extends "res://cimes/banc_perches_saccades.gd"

const TOL_PLACE: float = 2.0e-4         # m, bout de perche
const TOL_ANGLE: float = 2.0e-5         # rad (0,001°)

const VEH: Array = ["_phi_perche", "_dphi_perche", "ecart_tkd", "_pente_tkd", "roulis_tkd", "serrage_tkd", "_x_art", "_vx_art", "_pousse", "_oeil_tkd", "longueur_tkd"]
const MEC: Array = ["theta", "dtheta", "phi", "dphi", "l", "dl", "tenue", "lachee", "image", "_p", "_vit", "_acc", "_cx", "_cz"]

var _phase: int = 0
var _pire: Dictionary = {}
var _n: Dictionary = {}
var _us: Dictionary = {"script": 0, "module": 0}
var _j: FileAccess = null
var _sans: bool = false


func _noeuds(v: VehiculeRemontee) -> Array:
	return [v, v._bras, v._attache_tkd, v._levier_tkd, v._anneaux_tkd, v._ressort_tkd, v._bas_tkd, v._assiette] + v._coulisses


func _etat_de(v: VehiculeRemontee) -> Array:
	var m: PercheMeca = v.meca_perche
	return [VEH.map(func(n: String) -> Variant: return v.get(n)), MEC.map(func(n: String) -> Variant: return m.get(n)),
		_noeuds(v).map(func(q: Node3D) -> Transform3D: return q.transform)]


func _remettre(v: VehiculeRemontee, e: Array) -> void:
	for k in range(VEH.size()):
		v.set(VEH[k], e[0][k])
	for k in range(MEC.size()):
		v.meca_perche.set(MEC[k], e[1][k])
	var q: Array = _noeuds(v)
	for k in range(q.size()):
		(q[k] as Node3D).transform = e[2][k]


## Assiette dans le repère du véhicule (dans celui du monde, un vecteur ne garde que 0,24 mm).
func _bout(v: VehiculeRemontee) -> Vector3:
	return v._bras.transform * (v._perche_tige.transform * (v._bas_tkd.transform * v._assiette.position))


func _noter(cle: String, x: float, ou: String) -> void:
	_n[cle] = int(_n.get(cle, 0)) + 1
	if is_nan(x) or x > float((_pire.get(cle, [-1.0, ""]) as Array)[0]):
		_pire[cle] = [INF if is_nan(x) else x, ou]


func _ecart(a: Variant, b: Variant) -> float:
	if a is Vector3:
		if not (a as Vector3).is_finite() and not (b as Vector3).is_finite():
			return 0.0
		return (a as Vector3).distance_to(b)
	if a is bool:
		return 0.0 if a == b else INF
	if is_nan(float(a)) and is_nan(float(b)):
		return 0.0
	return absf(float(a) - float(b))


func _pas() -> void:
	_sans = "--script" in OS.get_cmdline_user_args()
	LigneRemontee.PerchesNatives.desactive = _sans
	if _phase == 0 or _t == 0.0:
		_phase = 1 if _phase == 0 else _phase
		_lg.demarrer()
		_caler_depart()
	var t: float = fmod(_t, 90.0)
	var voulu: int = 1 if t < 25.0 else (2 if t < 38.0 else (3 if t < 58.0 else (4 if t < 70.0 else 5)))
	if voulu != _phase:
		_phase = voulu
		if voulu == 2:
			_lg.arreter()
		elif voulu == 4:
			_lg.arret_urgence()
		else:
			_lg.exploitation().acquitter() if _lg.exploitation().has_method("acquitter") else null
			_lg.demarrer()
	var avant: LigneRemontee = _lg
	super._pas()
	if _lg != avant or _lg == null or _iv >= _vents.size():
		return
	if _j == null:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--journal="):
				_j = FileAccess.open(a.trim_prefix("--journal="), FileAccess.WRITE)
	if _j != null:
		if int(_t * 60.0) % 10 == 0:
			for i in range(_lg._vehicules.size()):
				var w: VehiculeRemontee = _lg._vehicules[i][0]
				var b: Vector3 = w.assiette_monde() - _lg.global_position
				_j.store_line("%s;%d;%.3f;%d;%.4f;%.4f;%.4f;%.5f" % [_lg.name, _iv, _t, i, b.x, b.y, b.z, float(_lg._vehicules[i][1])])
		return
	if _sans or _t < 1.0 or Engine.get_process_frames() % 5 != 0:
		return
	_comparer(1.0 / 60.0 if not _variable else _alea.randf_range(1.0 / 120.0, 1.0 / 15.0))


## Le chargement dure un nombre d'images qui change d'un passage à l'autre, et la ligne tourne déjà : les perches partent
## donc d'une place qui diffère d'une image ou plus. --depart-fixe : même départ à chaque passage (multiple de 0,5 m).
func _caler_depart() -> void:
	var s0: float = -1.0
	for i in range(_lg._vehicules.size()):
		if s0 < 0.0 and (_lg._au_magasin.is_empty() or _lg._au_magasin[i] < 0.0):
			s0 = float(_lg._vehicules[i][1])
	print("NATIVES départ %s : image %d, première perche en ligne à %.5f m" % [_lg.name, Engine.get_process_frames(), s0])
	if not "--depart-fixe" in OS.get_cmdline_user_args():
		return
	for i in range(_lg._vehicules.size()):
		if _lg._au_magasin.is_empty() or _lg._au_magasin[i] < 0.0:
			_lg._vehicules[i][1] = fposmod(snappedf(float(_lg._vehicules[i][1]) - s0, 0.001) + snappedf(s0, 0.5), _lg.longueur_boucle)


func _comparer(dt: float) -> void:
	var np: RefCounted = _lg._np
	if np == null:
		_noter("module absent", INF, _lg.name)
		return
	var dt0: float = _lg._dt
	for i in range(_lg._vehicules.size()):
		var v: VehiculeRemontee = _lg._vehicules[i][0]
		var s: float = _lg._vehicules[i][1]
		if v == null or not v.visible or v.meca_perche == null or float(_lg._au_magasin[i]) >= 0.0 or String(_lg.zone(s)[0]) != "ligne":
			continue
		var e0: Array = _etat_de(v)
		e0[1][8] = int(e0[1][8]) - 1            # (elle vient d'être posée : comme si c'était à l'image d'avant)
		for proche in [true, false]:
			_lg._corps_proche = proche
			_lg._dt = dt if proche else 4.0 * dt
			_remettre(v, e0)
			var u0: int = Time.get_ticks_usec()
			var fait: bool = np.placer(v, v.meca_perche, s, _lg._dt, proche, i == _lg.perche_joueur or _lg._tires_tendues.has(i))
			var u1: int = Time.get_ticks_usec()
			if not fait:
				_noter("laissée au script (virage)", 0.0, "")
				_remettre(v, e0)
				continue
			var a: Array = _etat_de(v)
			var ba: Vector3 = _bout(v)
			_remettre(v, e0)
			_lg._np = null
			var u2: int = Time.get_ticks_usec()
			_lg._placer(i)
			var u3: int = Time.get_ticks_usec()
			_lg._np = np
			_us["module"] += u1 - u0
			_us["script"] += u3 - u2
			var b: Array = _etat_de(v)
			var ou: String = "%s perche %d, d = %.1f m, %s, %s, t = %.1f" % [_lg.name, i, -v.position.z, "montée" if _lg._cote(v.position) == signf(_lg._x_brin(true)) else "descente",
				"tenue" if _lg._tires_tendues.has(i) else "vide", _t]
			var cl: String = ("tenue" if _lg._tires_tendues.has(i) else "vide") + (" proche" if proche else " loin")
			_noter("place de la pince", (a[2][0] as Transform3D).origin.distance_to((b[2][0] as Transform3D).origin), ou)
			_noter("bout, " + cl, ba.distance_to(_bout(v)), ou)
			_noter("angle, " + cl, maxf(absf(float(a[1][0]) - float(b[1][0])), absf(float(a[0][0]) - float(b[0][0]))), ou)
			var qa: Array = a[2]
			for k in range(qa.size()):
				var ta: Transform3D = qa[k]
				var tb: Transform3D = b[2][k]
				_noter("pièces, place", ta.origin.distance_to(tb.origin), ou + ", pièce %d" % k)
				_noter("pièces, axes", maxf(maxf(ta.basis.x.distance_to(tb.basis.x), ta.basis.y.distance_to(tb.basis.y)), ta.basis.z.distance_to(tb.basis.z)), ou + ", pièce %d" % k)
			for k in range(VEH.size()):
				_noter("état " + String(VEH[k]), _ecart(a[0][k], b[0][k]), ou)
			for k in range(MEC.size()):
				_noter("état " + String(MEC[k]), _ecart(a[1][k], b[1][k]), ou)
			_remettre(v, e0)
		# skieur tiré : cible au sort
		var pn: GDScript = LigneRemontee.PerchesNatives
		var cible: Vector3 = Vector3(_alea.randf_range(-0.8, 0.8), _alea.randf_range(-5.5, -2.5), _alea.randf_range(-0.5, 5.0))
		v.tendre_perche(cible)
		var c: Array = _etat_de(v)
		var ar: Vector3 = np.arriere(v, 2.3)
		_remettre(v, e0)
		pn.set("desactive", true)
		_lg._np = null
		v.tendre_perche(cible)
		var c2: Array = _etat_de(v)
		var tr0: TractionTeleski = v.traction
		v.traction = TractionTeleski.new()
		v.traction.x = 2.3
		_noter("direction du skieur tiré", ar.distance_to(PercheMeca.arriere_tire(_lg, v)), _lg.name)
		v.traction = tr0
		_lg._np = np
		pn.set("desactive", false)
		for k in range(c[2].size()):
			_noter("perche tendue, place", (c[2][k] as Transform3D).origin.distance_to((c2[2][k] as Transform3D).origin), _lg.name)
			_noter("perche tendue, axes", (c[2][k] as Transform3D).basis.y.distance_to((c2[2][k] as Transform3D).basis.y), _lg.name)
		_remettre(v, e0)
		# traction
		var tk: bool = _alea.randf() < 0.7
		var arg: Array = [_alea.randf_range(0.0, 0.1), _alea.randf_range(0.0, 5.0), _alea.randf_range(-1.5, 2.5), _alea.randf_range(2.0, 7.0), _alea.randf_range(-0.5, 1.1)]
		var r: Array = []
		for natif in [true, false]:
			pn.set("desactive", not natif)
			var tr: TractionTeleski = TractionTeleski.new()
			tr.oeil = Vector2(0.05, 0.31) if tk else Vector2.ZERO
			tr.x = arg[0] * 40.0
			tr.vs = arg[1] * 0.8
			tr.pas(arg[0], arg[1], arg[2], arg[3], arg[4], tk, 1 if tk else 2)
			r.append([tr.x, tr.vs, tr.tension, tr.longueur])
			tr.etablir(arg[3], arg[4], arg[1], tk, 1)
			r[-1].append(tr.x)
		pn.set("desactive", false)
		for k in range(5):
			_noter("traction " + ["écart", "vitesse", "tension", "longueur", "équilibre"][k], absf(float(r[0][k]) - float(r[1][k])), _lg.name)
	_lg._dt = dt0


func _finir() -> void:
	# (les sauts relevés par banc_perches_saccades, à pas variable, ne jugent pas le module)
	var bon: bool = true
	var cles: Array = _pire.keys()
	cles.sort()
	for c in cles:
		var x: float = _pire[c][0]
		var tol: float = INF if String(c).begins_with("laissée") else (TOL_ANGLE if String(c).begins_with("angle") or String(c).contains("axes") else (TOL_PLACE if not String(c).begins_with("état") else 1.0e-2))
		if x > tol:
			bon = false
		print("NATIVES %-32s %8d cas, pire %s%s" % [c, _n[c], String.num_scientific(x), "  <== %s" % _pire[c][1] if x > tol * 0.1 else ""])
	if not _sans and _j == null and int(_n.get("bout, vide proche", 0)) < 1000:
		print("NATIVES NE PROUVE RIEN : trop peu de perches comparées")
		bon = false
	var nb: int = int(_n.get("bout, vide proche", 0)) + int(_n.get("bout, tenue proche", 0)) + int(_n.get("bout, vide loin", 0)) + int(_n.get("bout, tenue loin", 0))
	if nb > 0:
		print("NATIVES pose d'une perche : script %.1f µs, module %.1f µs" % [float(_us["script"]) / nb, float(_us["module"]) / nb])
	print("BANC_PERCHES_NATIVES " + ("OK" if bon else "ECHEC"))
	_ok = bon
	super._finir()
