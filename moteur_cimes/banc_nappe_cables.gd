## Banc des câbles DESSINÉS sous la charge (téléphériques, 3S, lignes pulsées ou à axe coudé) : le nuanceur du câble est
## rejoué ici sur les vrais sommets des tubes, avec les valeurs réellement données à la matière. Deux défauts cherchés :
##   NAPPE : une partie des sommets d'un tube suit la flèche et l'autre pas — triangles étirés en nappe grise ;
##   ÉCART : hauteur du porteur dessiné moins celle où roule le chariot, le long du chariot (téléphériques).
## Vu en jeu le 30/12/2026 sur une ligne à voie unique (axe de la voie à x = 0 : « nappe grise au-dessus du câble »,
## « chariot sous le câble »). Le profil complet du porteur est écrit pour la cabine à mi-portée, avec les flèches.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_nappe_cables.gd -- --mode=normal --station=X.cimes [--lignes=clé,clé]
##   … -- --fiche=RELEVÉ/ligne.json --reglages=COMPLÉMENT.json : cette ligne seule, sans station (quelques secondes)
extends SceneTree

const SEUIL_NAPPE: float = 0.25       # m de hauteur en trop, d'un sommet à l'autre d'un triangle
const SEUIL_ECART: float = 0.02       # m, le long du chariot

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _a_faire: Array = []
var _lg: LigneRemontee = null
var _depuis: int = 0
var _debut_ms: int = 0
var _fini: bool = false
var _vues: int = 0


func _initialize() -> void:
	var fiche: String = ""
	var regl: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--fiche="):
			fiche = a.trim_prefix("--fiche=")
		elif a.begins_with("--reglages="):
			regl = a.trim_prefix("--reglages=")
	if fiche != "":
		_lg = ligne_seule(fiche, regl)
		get_root().add_child(_lg)
		_lg.construire()
		process_frame.connect(_tick_seule)
		return
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


## La ligne d'une fiche de relevé, réglages pris dans « cables » du complément de sa station.
static func ligne_seule(fiche: String, regl: String) -> LigneRemontee:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fiche))
	var R: Dictionary = {}
	if regl != "":
		R = (JSON.parse_string(FileAccess.get_file_as_string(regl))["cables"] as Dictionary).get(String(D["cle"]), {})
	var tph: bool = String(D["famille"]) in ["telepherique", "cabine_tph"]
	var l: LigneRemontee = Telepherique.new() if tph else LigneRemontee.new()
	l.name = String(D["cle"])
	l.nom_ligne = String(D["nom"])
	var prof: PackedVector2Array = PackedVector2Array()
	for q in D["profil"]:
		prof.append(Vector2(float(q[0]), float(q[1])))
	l.profil = prof
	l.pylones = D["pylones"]
	l.famille = "cabine_tph" if tph else String(D["famille"])
	l.constructeur = String(D["constructeur"])
	l.annee = int(D["annee"])
	l.voie = float(D["voie"])
	l.vitesse = float(D["vitesse"])
	l.espacement = float(D["espacement"])
	l.sens_droite = bool(D["sens_droite"])
	l.diametre_cable = float(D["diametre_cable"])
	l.reglages = R.duplicate(true)
	l.reglages["places"] = D.get("places", 60)
	return l


func _tick_seule() -> void:
	_f += 1
	if _fini or not _lg.pret or _f < 30:
		return
	_fini = true
	_mesurer(_lg)
	print("BANC_NAPPE_CABLES %s (%d lignes)" % ["OK" if _ok else "ECHEC", _vues])
	quit(0 if _ok else 1)


func _verif(label: String, cond: bool, detail: String) -> void:
	print("%s %s — %s" % ["[OK]  " if cond else "[ECHEC]", label, detail])
	_ok = _ok and cond


func _concernee(l: LigneRemontee) -> bool:
	return (l.vaetvient() and not (l is Funival)) or l.tricable() or l.axe_coude or (l.pulsee() and not l.teleski())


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
			if _concernee(l) and (_seules.is_empty() or String(l.name) in _seules):
				_a_faire.append(l)
		print("LIGNES À MESURER : %d" % _a_faire.size())
		_depuis = _f
	if _lg == null:
		if _a_faire.is_empty():
			_fini = true
			print("BANC_NAPPE_CABLES %s (%d lignes)" % ["OK" if _ok else "ECHEC", _vues])
			FinBanc.quitter(self, _main, 0 if _ok else 1)
			return
		_lg = _a_faire.pop_front()
		_depuis = _f
		_debut_ms = Time.get_ticks_msec()
		_main.aller_a_remontee(_lg)
		return
	if not _lg.pret or _f - _depuis < 30:
		if _f - _depuis > 36000 and Time.get_ticks_msec() - _debut_ms > 400000:
			_verif(String(_lg.name), false, "pas construite")
			_lg = null
		return
	_mesurer(_lg)
	_lg = null


## Valeurs de la matière, comme le nuanceur les lit.
class Nuanceur:
	var n: int
	var ap: PackedFloat32Array = PackedFloat32Array()
	var sm: float
	var voie_seule: bool              # (le nuanceur sait-il qu'une voie unique n'a qu'un brin ?)
	var ad: PackedFloat32Array
	var ax: PackedFloat32Array
	var na: int
	var ch: Array = [[], []]
	var w: Array
	var wr: Array
	var zm: bool
	var zl: Vector2

	func _init(m: ShaderMaterial) -> void:
		n = int(m.get_shader_parameter("n_appuis"))
		var pa: PackedVector4Array = PackedVector4Array(m.get_shader_parameter("appuis"))
		for i in range(n):
			ap.append(pa[i / 4][i % 4])
		sm = float(m.get_shader_parameter("signe_montee"))
		voie_seule = m.shader.code.contains("signe_montee == 0.0")
		na = _d(m, "n_axe", 0)
		if na > 0:
			ad = PackedFloat32Array(m.get_shader_parameter("axe_d"))
			ax = PackedFloat32Array(m.get_shader_parameter("axe_x"))
		for k in range(2):
			var nc: int = _d(m, ["n_charges_m", "n_charges_d"][k], 0)
			var pc: Variant = m.get_shader_parameter(["charges_m", "charges_d"][k])
			for j in range(nc):
				var v: Vector4 = pc[j / 2]
				ch[k].append(Vector2(v.x, v.y) if j % 2 == 0 else Vector2(v.z, v.w))
		w = [_d(m, "w_m", 0.0), _d(m, "w_d", 0.0)]
		wr = [_d(m, "w_ref_m", 0.0), _d(m, "w_ref_d", 0.0)]
		zm = _d(m, "zone_mode", false)
		zl = _d(m, "zone_loc", Vector2(1, 0))

	func _d(m: ShaderMaterial, c: String, sinon: Variant) -> Variant:
		var v: Variant = m.get_shader_parameter(c)
		return sinon if v == null else v

	func x_axe(d: float) -> float:
		for k in range(1, na):
			if d <= ad[k]:
				return lerpf(ax[k - 1], ax[k], clampf((d - ad[k - 1]) / maxf(ad[k] - ad[k - 1], 0.01), 0.0, 1.0))
		return 0.0

	func montee(p: Vector3) -> bool:
		return (voie_seule and sm == 0.0) or signf(p.x - x_axe(-p.z)) == sm

	func fleche(d: float, mt: bool) -> float:
		if n < 2 or d <= ap[0] or d >= ap[n - 1]:
			return 0.0
		var i: int = clampi(ap.bsearch(d), 1, n - 1)
		var x1: float = ap[i - 1]
		var x2: float = ap[i]
		var l: float = maxf(x2 - x1, 0.01)
		var k: int = 0 if mt else 1
		var loc: bool = zm and x1 >= zl.x - 1e-3 and x2 <= zl.y + 1e-3
		var f: float = -float(wr[k] if loc else w[k]) * (d - x1) * (x2 - d) * 0.5
		if not zm or loc:
			for q in ch[k]:
				if q.x > x1 and q.x < x2:
					f += q.y * ((d - x1) * (x2 - q.x) if d < q.x else (q.x - x1) * (x2 - d)) / l
		return f


## [matière, sommets (repère de la ligne)] de chaque tube fléchi par le nuanceur.
func _tubes(lg: LigneRemontee) -> Array:
	var r: Array = []
	var inv: Transform3D = lg.global_transform.affine_inverse()
	for g in lg.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = g
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var m: Material = mi.get_active_material(s)
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("fleche_points") \
					and m.get_shader_parameter("n_appuis") != null and int(m.get_shader_parameter("n_appuis")) >= 2:
				var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				var xf: Transform3D = inv * mi.global_transform
				r.append([m, v if xf.is_equal_approx(Transform3D.IDENTITY) else xf * v])
	return r


## Pire hauteur en trop d'un triangle, sommets déplacés comme par le nuanceur : [m, d, triangles fautifs, vus].
func _nappe(tubes: Array) -> Array:
	var pire: Array = [0.0, 0.0, 0, 0]
	for t in tubes:
		var nu: Nuanceur = Nuanceur.new(t[0])
		var v: PackedVector3Array = t[1]
		# (tubes de dizaines de milliers de sommets : un triangle sur 7, tous les rangs du tour y passent)
		var pas: int = 21 if v.size() > 20000 else 3
		for i in range(0, v.size() - 2, pas):
			var a: Vector3 = v[i]
			var b: Vector3 = v[i + 1]
			var c: Vector3 = v[i + 2]
			var fa: float = nu.fleche(-a.z, nu.montee(a))
			var fb: float = nu.fleche(-b.z, nu.montee(b))
			var fc: float = nu.fleche(-c.z, nu.montee(c))
			# (part normale : la pente du câble, au plus 1 m pour 4 m)
			var e: float = maxf(fa, maxf(fb, fc)) - minf(fa, minf(fb, fc)) - 0.25 * maxf(absf(a.z - b.z), absf(a.z - c.z))
			pire[3] += 1
			if e > SEUIL_NAPPE:
				pire[2] += 1
			if e > pire[0]:
				pire[0] = e
				pire[1] = -a.z
	return pire


## Porteurs dessinés aux abscisses `ds` (axe du tube : moyenne de chaque anneau, droit d'un anneau au suivant) :
## [[x du tube, [y…]]…].
func _porteurs_en(lg: LigneRemontee, tubes: Array, ds: PackedFloat32Array) -> Array:
	var r: Array = []
	for t in tubes:
		if t[0] != lg._mat_porteurs:
			continue
		var nu: Nuanceur = Nuanceur.new(t[0])
		var v: PackedVector3Array = t[1]
		var xm: float = 0.0
		for i in range(48):
			xm += v[i].x / 48.0
		var ys: PackedFloat32Array = PackedFloat32Array()
		# (48 sommets par segment d'un mètre : premier anneau en 0, 3, 5, second en 1, 2, 4 de chaque facette)
		var d_ini: float = -v[0].z
		for d in ds:
			var k: int = floori(d - d_ini + 0.02) * 48
			# (bouts donnés par la station, « fond_porteur_* » : segments plus longs qu'un mètre au fond de la gare)
			while k >= 48 and k < v.size() + 48 and (k + 48 > v.size() or -v[k].z > d + 0.05):
				k -= 48
			while k >= 0 and k + 96 <= v.size() and -v[k + 48].z <= d:
				k += 48
			if k < 0 or k + 48 > v.size():
				ys.append(NAN)
				continue
			var a: Vector2 = Vector2.ZERO
			var b: Vector2 = Vector2.ZERO
			for f in range(8):
				var pa: Vector3 = v[k + f * 6]
				var pb: Vector3 = v[k + f * 6 + 1]
				a += Vector2(-pa.z, pa.y - nu.fleche(-pa.z, nu.montee(pa))) / 8.0
				b += Vector2(-pb.z, pb.y - nu.fleche(-pb.z, nu.montee(pb))) / 8.0
			ys.append(lerpf(a.y, b.y, clampf((d - a.x) / maxf(b.x - a.x, 0.01), 0.0, 1.0)))
		r.append([xm, ys])
	return r


func _mesurer(lg: LigneRemontee) -> void:
	_vues += 1
	var n: String = String(lg.name)
	var L: float = lg.longueur_h()
	if not (lg is Telepherique):
		var tb: Array = _tubes(lg)
		var p0: Array = _nappe(tb)
		_verif("%s : pas de nappe" % n, int(p0[2]) == 0 and int(p0[3]) > 0, "%d triangles étirés sur %d vus (%d tubes), au pire %.2f m à d=%.0f m" % [p0[2], p0[3], tb.size(), p0[0], p0[1]])
		return
	var tp: Telepherique = lg
	tp.set_process(false)
	var pn: Array = [0.0, 0.0, 0, 0]
	var pe: float = 0.0
	var pe_d: float = 0.0
	for u in [0.004, 0.02, 0.1, 0.25, 0.5, 0.75, 0.9, 0.98, 0.996]:
		tp._s = L * u
		tp._s_cab1 = tp._x_quai(true) + tp._x_quai(false) - tp._s
		tp._maj_positions()
		tp._charges_ponctuelles()
		var tubes: Array = _tubes(lg)
		var q: Array = _nappe(tubes)
		pn[2] += int(q[2])
		pn[3] += int(q[3])
		if float(q[0]) > float(pn[0]):
			pn[0] = q[0]
			pn[1] = q[1]
		for i in range(1 if tp.voie_unique() else 2):
			var dv: float = tp._vehicules[i][1]
			var ds: PackedFloat32Array = PackedFloat32Array()
			for z in range(-6, 7):
				ds.append(dv + z * 0.5)
			for e in _porteurs_en(lg, tubes, ds):
				if not tp.voie_unique() and signf(float(e[0])) != signf(tp._x_porteur(i == 0)):
					continue
				for k in range(ds.size()):
					if not is_nan(e[1][k]) and ds[k] > 0.0 and ds[k] < L:
						var ec: float = e[1][k] - tp._y_porteur_dessine(ds[k], i == 0)
						if absf(ec) > absf(pe):
							pe = ec
							pe_d = ds[k]
		if u == 0.5:
			_profil(tp, tubes, L)
	_verif("%s : pas de nappe" % n, int(pn[2]) == 0 and int(pn[3]) > 0, "%d triangles étirés sur %d vus, au pire %.2f m à d=%.0f m" % [pn[2], pn[3], pn[0], pn[1]])
	_verif("%s : porteur dessiné là où roule le chariot" % n, absf(pe) < SEUIL_ECART, "écart au pire %+.3f m à d=%.0f m" % [pe, pe_d])
	tp.set_process(true)


## Profil : hauteur dessinée des porteurs de la voie 0 moins hauteur de roulement, cabine à mi-portée ; flèches.
func _profil(tp: Telepherique, tubes: Array, L: float) -> void:
	var ds: PackedFloat32Array = PackedFloat32Array()
	for k in range(1, 20):
		ds.append(floorf(L * k / 20.0))
	for e in _porteurs_en(tp, tubes, ds):
		if not tp.voie_unique() and signf(float(e[0])) != signf(tp._x_porteur(true)):
			continue
		var t: String = ""
		for k in range(ds.size()):
			t += " %.0f:%+.2f" % [ds[k], float(e[1][k]) - tp._y_chariot(ds[k], true)]
		print("PROFIL %s, porteur x=%+.2f, cabine à mi-portée, dessiné − roulement (d:m) :%s" % [tp.name, e[0], t])
	if tp.pylones.is_empty():
		var c: float = (tp._y_porteur_gare(0.0, true) + tp._y_porteur_gare(L, true)) * 0.5
		print("FLECHE %s : à mi-portée, à vide %.1f m, cabine au milieu %.1f m sous la corde (portée %.0f m)" % [tp.name,
			c - tp.y_cable(L * 0.5, true), c - tp._y_chariot(L * 0.5, true), L])
