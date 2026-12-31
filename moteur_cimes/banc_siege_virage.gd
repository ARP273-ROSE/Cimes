## Télésiège (ou télécabine) à VIRAGE : les véhicules dans la courbe, sur les deux brins. Pour chaque ligne à axe coudé
## (ou --lignes=clé,clé), le véhicule n° 0 est posé tous les --pas mètres de câble, de trois portées avant le premier pylône
## de virage à trois après le dernier :
##  - saut : écart entre deux poses, moins l'avance demandée (m), et cran de cap (degrés par mètre de câble) ;
##  - pince : écart latéral entre le véhicule et le câble de la ligne ;
##  - passage : distance la plus courte entre l'enveloppe du véhicule (plate-forme, dossier, suspente, skieurs) balancé de
##    ±--bal degrés et les pièces fixes de chaque pylône (galets et patins compris au-dessus du câble exclus).
## Échoue au-delà de 2 cm de saut, 12°/m de cap, 1 cm de pince, ou si une pièce touche l'enveloppe (2 cm).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_siege_virage.gd -- --mode=normal --station=X.cimes
##       [--lignes=a,b] [--version=clé] [--pas=0.05] [--bal=8] [--dump]
extends SceneTree

const ANGLE_MINI: float = 0.005          # rad en plan : au-dessous, le pylône n'est pas dans le virage

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _debut: int = 0
var _pas: float = 0.05
var _bal: float = 8.0
var _dump: bool = false
var _lignes: PackedStringArray = PackedStringArray()
var _a_faire: Array = []
var _lg: LigneRemontee = null
var _lance: bool = false
var _ok: bool = true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_lignes = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--pas="):
			_pas = float(a.trim_prefix("--pas="))
		elif a.begins_with("--bal="):
			_bal = float(a.trim_prefix("--bal="))
		elif a == "--dump":
			_dump = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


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
	if _f < _t0 + 60 or _main.remontees == null or not _main.remontees.pret:
		if _f > _t0 + 7200:
			print("BANC_SIEGE_VIRAGE ECHEC : remontées pas posées")
			_fin(1)
		return
	if not _lance:
		_lance = true
		for e in _main.remontees.lignes:
			var lg: LigneRemontee = e[0]
			if String(lg.name) in _lignes or (_lignes.is_empty() and lg.axe_coude and not lg.teleski()):
				_a_faire.append(lg)
		if _a_faire.is_empty():
			print("BANC_SIEGE_VIRAGE : aucune ligne à virage")
			_fin(0 if _lignes.is_empty() else 1)
			return
		_suivante()
		return
	if _lg.pret:
		_mesurer()
		_suivante()
	elif _f > _debut + 18000:
		_verif("ligne %s construite" % _lg.name, false)
		_suivante()


func _suivante() -> void:
	if _a_faire.is_empty():
		print("BANC_SIEGE_VIRAGE " + ("OK" if _ok else "ECHEC"))
		_fin(0 if _ok else 1)
		return
	_lg = _a_faire.pop_front()
	_debut = _f
	_main.aller_a_remontee(_lg)


func _fin(code: int) -> void:
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, code)


## Boîtes du véhicule [taille, centre], repère de ses mailles.
func _enveloppe(v: Node3D) -> AABB:
	var b: AABB = AABB()
	var vide: bool = true
	for m in v.find_children("*", "MeshInstance3D", true, false):
		if not (m as MeshInstance3D).is_visible_in_tree() or (m as MeshInstance3D).mesh == null:
			continue
		var x: AABB = (v.global_transform.affine_inverse() * (m as MeshInstance3D).global_transform) * (m as MeshInstance3D).get_aabb()
		b = x if vide else b.merge(x)
		vide = false
	return b


func _mesurer() -> void:
	var lg: LigneRemontee = _lg
	var rangs: Array = []
	var total: float = 0.0
	for i in range(lg.pylones.size()):
		var d: float = float(lg.pylones[i]["d"])
		var a: float = lg.cap_axe(d + 5.0) - lg.cap_axe(d - 5.0)
		total += a
		if absf(a) > ANGLE_MINI:
			rangs.append(i)
			print("  %s d=%.1f x=%.2f : %.2f°" % [lg.numero_pylone(i), d, float(lg.pylones[i].get("x", 0.0)), rad_to_deg(a)])
	print("LIGNE %s : %d pylônes de virage, %.2f° en tout, coudée %s" % [lg.name, rangs.size(), rad_to_deg(total), lg.axe_coude])
	if _dump:
		for i in range(lg.pylones.size()):
			var q: Dictionary = lg.pylones[i]
			var dq: float = float(q["d"])
			var xq: float = float(q.get("x", 0.0))
			print("  P%s d=%.1f x=%.2f h=%s profil=%.2f sol=%.2f tete=%.2f y=%.2f %s/%s" % [lg.numero_pylone(i), dq, xq, q.get("h", "-"), lg.terrain(dq), lg._sol(xq, -dq), lg._tetes[i], lg.y_cable(dq), q.get("montee"), q.get("descente")])
		print("  réglages bas %s mesure %s %s\n  h_nez %s l_gare %.1f H %.2f nez_par_pylone %s" % [lg.pylones_bas(), lg.hauteur_mesuree(3), lg.pylones[3], lg._h_nez, lg.l_gare, lg.H_CABLE_GARE, lg._nez_par_pylone])
	if rangs.is_empty():
		_verif("virage", false, "aucun pylône ne tourne")
		return
	var v: Node3D = lg._vehicules[0][0]
	v.visible = true
	var env: AABB = _enveloppe(v)
	print("  enveloppe du véhicule x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f" % [env.position.x, env.end.x, env.position.y, env.end.y, env.position.z, env.end.z])
	lg._dt = 0.0
	var dep: float = maxf(float(lg.pylones[rangs[0]]["d"]) - 30.0, 2.0)
	var fin: float = minf(float(lg.pylones[rangs[-1]]["d"]) + 30.0, lg.longueur_h() - 2.0)
	for montee in [true, false]:
		_brin(v, montee, dep, fin, rangs)


func _brin(v: Node3D, montee: bool, dep: float, fin: float, rangs: Array) -> void:
	var lg: LigneRemontee = _lg
	var s: float = -1.0
	# abscisse de boucle du départ, sur ce brin
	var sm: float = 0.0
	while sm < lg.longueur_boucle:
		var p: Vector3 = lg.point(sm)[0]
		if String(lg.zone(sm)[0]) == "ligne" and (lg._cote(p) == signf(lg._x_brin(true))) == montee and -p.z >= dep and -p.z <= fin:
			s = sm
			break
		sm += 0.5
	if s < 0.0:
		_verif("brin trouvé", false)
		return
	var n: String = "montée" if montee else "descente"
	var avant: Transform3D = Transform3D()
	var s_av: float = 0.0
	var pire_saut: float = 0.0
	var pire_cap: float = 0.0
	var d_cap: float = 0.0
	var pire_lat: float = 0.0
	var premier: bool = true
	var libre: Dictionary = {}
	var s0_v: float = lg._vehicules[0][1]
	while true:
		lg._vehicules[0][1] = s
		lg._placer(0)
		var t: Transform3D = v.transform
		var d: float = -t.origin.z
		if d < dep - 1.0 or d > fin + 1.0:
			break
		var sp: float = lg.s_pose(0)
		if not premier:
			var pas: float = absf(sp - s_av)
			pire_saut = maxf(pire_saut, absf(t.origin.distance_to(avant.origin) - pas))
			var dc: float = absf(rad_to_deg(angle_difference(atan2(t.basis.z.x, t.basis.z.z), atan2(avant.basis.z.x, avant.basis.z.z)))) / maxf(pas, 1e-4)
			if dc > pire_cap:
				pire_cap = dc
				d_cap = d
		pire_lat = maxf(pire_lat, absf(t.origin.x - lg._point_brin(d, montee).x))
		avant = t
		s_av = sp
		premier = false
		for i in rangs:
			if absf(d - float(lg.pylones[i]["d"])) < 4.0:
				_passage(v, i, montee, libre)
		s += _pas
	lg._vehicules[0][1] = s0_v
	_verif("%s : sièges sans saut" % n, pire_saut < 0.02, "%.1f mm au pire" % (pire_saut * 1000.0))
	_verif("%s : cap continu" % n, pire_cap < 12.0, "%.2f°/m au pire, d=%.1f" % [pire_cap, d_cap])
	_verif("%s : pince sur le câble en plan" % n, pire_lat < 0.01, "%.1f mm au pire" % (pire_lat * 1000.0))
	var txt: String = ""
	var pire: float = INF
	for i in rangs:
		var l: float = float(libre.get(i, INF))
		pire = minf(pire, l)
		txt += " %s %.2f" % [lg.numero_pylone(i), l]
		if _dump and l < 0.3:
			print("    %s : point du pylône %s (repère du véhicule), %s (du câble de l'axe)" % [lg.numero_pylone(i), _coupable[i][0], _coupable[i][1]])
	_verif("%s : passage libre aux pylônes, balancé de %d°" % [n, int(_bal)], pire > 0.02, "m :" + txt)


var _coupable: Dictionary = {}
var _sommets: Dictionary = {}


## Points (arêtes découpées tous les 15 cm) des pièces du pylône i plus basses que la pince (repère de la ligne).
func _points(i: int) -> PackedVector3Array:
	if _sommets.has(i):
		return _sommets[i]
	var out: PackedVector3Array = PackedVector3Array()
	var py: Node3D = null
	for e in _lg._pyl:
		if absf(float(e[1]) - float(_lg.pylones[i]["d"])) < 0.05:
			py = e[0]
	var yc: float = _lg.y_cable(float(_lg.pylones[i]["d"]))
	for m in py.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.mesh == null or not mi.visible or "leger" in String(mi.name).to_lower():
			continue
		var t: Transform3D = _lg.global_transform.affine_inverse() * mi.global_transform
		var f: PackedVector3Array = mi.mesh.get_faces()
		for k in range(0, f.size(), 3):
			for j in range(3):
				var a: Vector3 = t * f[k + j]
				var b: Vector3 = t * f[k + (j + 1) % 3]
				if minf(a.y, b.y) > yc - 0.45:
					continue
				var nb: int = maxi(1, int(a.distance_to(b) / 0.15))
				for q in range(nb):
					var c: Vector3 = a.lerp(b, float(q) / nb)
					if c.y < yc - 0.45:
						out.append(c)
	_sommets[i] = out
	return out


func _passage(v: Node3D, i: int, montee: bool, libre: Dictionary) -> void:
	# (partie large du véhicule : du bas à 1,2 m au-dessus de l'assise ; balancé autour de la pince)
	var env: AABB = _enveloppe(v)
	var pts: PackedVector3Array = _points(i)
	var r: float = float(libre.get(i, INF))
	for sgn in [-1.0, 0.0, 1.0]:
		var bal: Transform3D = Transform3D(Basis(Vector3.BACK, deg_to_rad(_bal) * sgn), Vector3.ZERO)
		var inv: Transform3D = (v.transform.orthonormalized() * bal).affine_inverse()
		for p in pts:
			var q: Vector3 = inv * p
			var bas: float = env.position.y
			var e: Vector3 = Vector3(maxf(maxf(env.position.x - q.x, q.x - env.end.x), 0.0), maxf(maxf(bas - q.y, q.y - (bas + 1.9)), 0.0),
				maxf(maxf(env.position.z - q.z, q.z - env.end.z), 0.0))
			if e.length() < r:
				r = e.length()
				_coupable[i] = [q, p - Vector3(float(_lg.pylones[i].get("x", 0.0)), _lg.y_cable(float(_lg.pylones[i]["d"])), -float(_lg.pylones[i]["d"]))]
	libre[i] = r
