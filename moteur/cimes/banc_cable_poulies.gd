## Câble des téléskis au passage des poulies et galets de pylône (retour d'essai du 30/12/2026 : « ça reste au-dessus de la
## poulie, la courbe est pas bonne, ça rentre dans la poulie »). Pour chaque téléski d'une station, chaque pylône, chaque
## brin : le câble TEL QU'IL EST TRACÉ (la boucle moins la flèche du moment) contre chaque roue telle qu'elle est posée.
##   DEDANS : plus grand enfoncement du câble sous le fond de gorge (mm) ; ARC : plus grand jour entre câble et fond de
##   gorge sur l'arc de contact (la déviation réelle), mm ; À CÔTÉ : écart en travers du plan de la roue, mm.
## Puis, ligne en marche (--duree=S) : la pince des perches à moins d'un mètre d'un pylône, écart au câble tracé (mm).
## Hauteurs des deux brins au-dessus de la neige à chaque pylône, et le brin de retour sans appui dans un virage.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_cable_poulies.gd -- --mode=normal --station=X.cimes
##       [--lignes=a,b] [--virages : seulement les téléskis à virage] [--duree=20] [--detail] [--sans-hd]
extends SceneTree

const JOUR_MAX: float = 4.0               # mm, sur l'arc de contact
const DEDANS_MAX: float = 0.5             # mm : précision des nombres à 1 800 m d'altitude, et du tracé
const COTE_MAX: float = 12.0              # mm, dans la largeur de la gorge

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _debut: int = 0
var _ok: bool = true
var _noms: PackedStringArray = PackedStringArray()
var _duree: float = 20.0
var _detail: bool = false
var _virages: bool = false
var _a_faire: Array = []
var _occupe: bool = false
var _tot: Dictionary = {"lignes": 0, "roues": 0, "dedans": 0, "jour": 0, "cote": 0, "pire_dedans": 0.0, "pire_jour": 0.0, "pire_cote": 0.0,
	"pince": 0.0, "retour_virage_sans_appui": 0, "retour_max": 0.0}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_noms = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--duree="):
			_duree = float(a.trim_prefix("--duree="))
		elif a == "--virages":
			_virages = true
		elif a == "--detail":
			_detail = true
	LigneRemontee.fusion_pylones = false
	_debut = Time.get_ticks_msec()
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _finir() -> void:
	print("BILAN %s" % JSON.stringify(_tot))
	print("BANC_CABLE_POULIES " + ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _tick() -> void:
	_f += 1
	if _occupe or _f < 30:
		return
	var relief: Object = _main.get("relief")
	var pret: bool = relief != null and relief.pret and (_t0 == 0 or (_main.remontees != null and _main.remontees.pret))
	if not pret:
		if Time.get_ticks_msec() - _debut > 400000:
			print("[ECHEC] station pas chargée")
			_ok = false
			_finir()
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur:
		return
	_occupe = true
	for e in _main.remontees.lignes:
		var lg: LigneRemontee = e[0]
		if lg.teleski() and (_noms.is_empty() or String(lg.name) in _noms) and (lg.axe_coude or not _virages):
			_a_faire.append(lg)
	print("%d téléskis" % _a_faire.size())
	for lg in _a_faire:
		_main.aller_a_remontee(lg)
		var t: int = Time.get_ticks_msec()
		while not lg.pret and Time.get_ticks_msec() - t < 180000:
			await process_frame
		if not lg.pret:
			print("[ECHEC] %s pas construite" % lg.name)
			_ok = false
			continue
		await process_frame
		_mesurer(lg)
		if _duree > 0.0:
			await _marche(lg)
	_finir()


## Câble tracé d'un brin autour de d : points (repère de la ligne), flèche du moment comprise.
func _trace(lg: LigneRemontee, d: float, montee: bool, demi: float) -> PackedVector3Array:
	var sg: float = signf(lg._x_brin(true))
	var r: PackedVector3Array = PackedVector3Array()
	var B: PackedVector3Array = lg._boucle
	var k0: int = -1
	var mieux: float = INF
	for k in range(B.size()):
		if absf(-B[k].z - d) < mieux and (lg._cote(B[k]) == sg) == montee:
			mieux = absf(-B[k].z - d)
			k0 = k
	if k0 < 0:
		return r
	var a: int = k0
	var b: int = k0
	while a > 0 and absf(-B[a].z - d) < demi:
		a -= 1
	while b < B.size() - 1 and absf(-B[b].z - d) < demi:
		b += 1
	for k in range(a, b + 1):
		r.append(B[k] - Vector3(0, lg._fleche(-B[k].z, montee), 0))
	if r.size() > 1 and r[0].z < r[-1].z:
		r.reverse()
	return r


func _mesurer(lg: LigneRemontee) -> void:
	_tot["lignes"] += 1
	var r: Dictionary = _pires_roues(lg, true)
	for e in lg._pyl:
		_hauteurs(lg, e[0], float(e[1]))
	_tot["roues"] += r["n"]
	for cle in ["dedans", "jour", "cote"]:
		_tot["pire_" + cle] = maxf(_tot["pire_" + cle], r[cle])
	var bon: bool = r["dedans"] <= DEDANS_MAX and r["jour"] <= JOUR_MAX and r["cote"] <= COTE_MAX
	_ok = _ok and bon
	print("LIGNE %-26s %-18s %3d roues : dedans %6.1f mm (%s), jour %6.1f mm (%s), à côté %6.1f mm (%s)%s" % [lg.name, lg.famille, r["n"],
		r["dedans"], r["ou"]["dedans"], r["jour"], r["ou"]["jour"], r["cote"], r["ou"]["cote"], "" if bon else "  <<<"])


## Pires écarts du câble aux roues de la ligne, à cet instant ; `compter` : les ajouter au bilan.
func _pires_roues(lg: LigneRemontee, compter: bool = false) -> Dictionary:
	var rc: float = lg.diametre_cable * 0.0005
	var pire: Dictionary = {"dedans": 0.0, "jour": 0.0, "cote": 0.0}
	var ou: Dictionary = {"dedans": "", "jour": "", "cote": ""}
	var n_roues: int = 0
	for e in lg._pyl:
		var py: PyloneRemontee = e[0]
		var d: float = float(e[1])
		for m in [true, false]:
			if py.cote != 0 and m != (py.cote == 1):
				continue
			var tr: PackedVector3Array = _trace(lg, d, m, 4.0)
			if tr.size() < 2:
				continue
			# roues de ce brin : [centre, axe, rayon du fond de gorge]
			var roues: Array = []
			var inv: Transform3D = lg.global_transform.affine_inverse()
			for pq in py._poulies_tkd:
				var n: Node3D = pq[0]
				if String(n.name).begins_with("Detecteur"):
					continue
				var virage: bool = String(n.name).begins_with("RoueVirage")
				var t: Transform3D = inv * n.global_transform
				roues.append([t.origin, t.basis.x.normalized(), VirageTkd_R if virage else float(pq[2]) + 0.002])
			for g in py._galets_tk:
				var t2: Transform3D = inv * (g[0] as Node3D).global_transform
				roues.append([t2.origin, t2.basis.y.normalized(), 0.14])
			for c in py.get_children():
				if c is MeshInstance3D and String(c.name).begins_with("Galet"):
					var t3: Transform3D = inv * (c as Node3D).global_transform
					roues.append([t3.origin, t3.basis.y.normalized(), 0.14])
			# (train de n galets : chacun prend sa part de la déviation)
			var n_t: int = 0
			for q0 in roues:
				n_t += int((q0[0] as Vector3).distance_to(tr[0].lerp(tr[-1], 0.5)) < 4.5 and _pres(tr, q0[0]) < float(q0[2]) + 0.4)
			for q in roues:
				q.append(maxi(n_t, 1))
				var o: Vector3 = q[0]
				# (roue de l'autre brin : plus d'un mètre du câble)
				var dmin: float = INF
				for k in range(tr.size() - 1):
					dmin = minf(dmin, Geometry3D.get_closest_point_to_segment(o, tr[k], tr[k + 1]).distance_to(o))
				if dmin > float(q[2]) + 0.4:
					continue
				n_roues += 1
				var r: Array = _roue(tr, o, q[1], float(q[2]) + rc, _deviation(tr, q[1]) / float(q[3]))
				var place: String = "%s %s" % [py.name, "montée" if m else "retour"]
				if _detail and compter:
					print("    %s d %.1f R %.3f : dedans %.1f jour %.1f côté %.1f mm, déviation %.2f°" % [place, d, q[2], r[0], r[1], r[2], r[3]])
				if compter:
					_tot["dedans"] += int(r[0] > DEDANS_MAX)
					_tot["jour"] += int(r[1] > JOUR_MAX)
					_tot["cote"] += int(r[2] > COTE_MAX)
				for j in range(3):
					var cle: String = ["dedans", "jour", "cote"][j]
					if r[j] > pire[cle]:
						pire[cle] = r[j]
						ou[cle] = place
	pire["n"] = n_roues
	pire["ou"] = ou
	return pire


const VirageTkd_R: float = 0.50


## [enfoncement, jour sur l'arc, écart en travers (mm), déviation (°)] du câble contre une roue ; `r` : rayon où passe l'axe du câble.
## `th` : déviation que la roue doit prendre (câble des portées, relevé loin d'elle), donc arc où il doit la toucher.
func _roue(tr: PackedVector3Array, o: Vector3, axe: Vector3, r: float, th: float) -> Array:
	# points serrés (5 mm) à moins d'un rayon de la roue
	var pts: PackedVector3Array = PackedVector3Array()
	for k in range(tr.size() - 1):
		var l: float = tr[k].distance_to(tr[k + 1])
		if Geometry3D.get_closest_point_to_segment(o, tr[k], tr[k + 1]).distance_to(o) > r * 1.5:
			continue
		var n: int = maxi(int(ceil(l / 0.005)), 1)
		for j in range(n + 1):
			var p: Vector3 = tr[k].lerp(tr[k + 1], float(j) / n)
			if p.distance_to(o) < r * 1.5:
				pts.append(p)
	if pts.size() < 3:
		return [0.0, 0.0, 0.0, 0.0]
	var e: Vector3 = pts[mini(3, pts.size() - 1)] - pts[0]
	var s: Vector3 = pts[-1] - pts[maxi(pts.size() - 4, 0)]
	e = (e - axe * axe.dot(e)).normalized()
	s = (s - axe * axe.dot(s)).normalized()
	var dir: Vector3 = (e + s).normalized()
	var dedans: float = 0.0
	var jour: float = 0.0
	var cote: float = 0.0
	var pres: float = INF
	for p in pts:
		var v: Vector3 = p - o
		var x: float = v.dot(axe)
		var w: Vector3 = v - axe * x
		var ec: float = w.length() - r
		pres = minf(pres, ec)
		dedans = maxf(dedans, -ec)
		var a: float = absf(asin(clampf(w.normalized().dot(dir), -1.0, 1.0)))
		if a <= th * 0.5:
			jour = maxf(jour, ec)
			cote = maxf(cote, absf(x))
	# (déviation nulle : il suffit que le câble touche)
	jour = maxf(jour, pres)
	return [dedans * 1000.0, jour * 1000.0, cote * 1000.0, rad_to_deg(th)]


func _pres(tr: PackedVector3Array, o: Vector3) -> float:
	var dmin: float = INF
	for k in range(tr.size() - 1):
		dmin = minf(dmin, Geometry3D.get_closest_point_to_segment(o, tr[k], tr[k + 1]).distance_to(o))
	return dmin


## Déviation du câble (rad) entre les deux portées, dans le plan perpendiculaire à l'axe de la roue.
func _deviation(tr: PackedVector3Array, axe: Vector3) -> float:
	var e: Vector3 = tr[1] - tr[0]
	var s: Vector3 = tr[-1] - tr[-2]
	return (e - axe * axe.dot(e)).angle_to(s - axe * axe.dot(s))


func _hauteurs(lg: LigneRemontee, py: PyloneRemontee, d: float) -> void:
	if py.cote == -1:
		return
	var i: int = int(String(py.name).trim_prefix("P")) - 1
	var pm: Vector3 = lg._point_brin(d, true)
	var pr: Vector3 = lg._point_brin(d, false)
	var hm: float = pm.y - lg._sol(pm.x, pm.z)
	var hr: float = pr.y - lg._sol(pr.x, pr.z)
	var an: float = rad_to_deg(LigneRemontee.VirageTkd.angle(lg, i)) if (lg.pylones[i] as Dictionary).has("x") else 0.0
	var libre: bool = lg._retour_libre.has(i)
	_tot["retour_max"] = maxf(_tot["retour_max"], hr)
	if absf(an) > 2.9 and libre and lg.axe_coude:
		_tot["retour_virage_sans_appui"] += 1
		_ok = false
	print("  H %-24s %-4s d %7.1f virage %6.1f° montée %5.2f m, retour %5.2f m, écart %5.2f, mât %5.2f m%s" % [lg.name, py.name, d, an, hm, hr, pr.y - pm.y,
		_haut_mat(py, py) - lg._sol(py.position.x, py.position.z), "  RETOUR SANS APPUI" if libre else ""])


## Point le plus haut du pylône (altitude dans le repère de la ligne), tout compris : mât, potences, roues.
func _haut_mat(py: Node3D, n: Node) -> float:
	var y: float = -INF
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var t: Transform3D = Transform3D.IDENTITY
		var q: Node = n
		while q != null and q != py.get_parent():
			t = (q as Node3D).transform * t
			q = q.get_parent()
		var b: AABB = t * (n as MeshInstance3D).mesh.get_aabb()
		y = b.end.y
	for c in n.get_children():
		if c is Node3D:
			y = maxf(y, _haut_mat(py, c))
	return y


## Perches en marche : écart de chaque pince au câble tracé, à moins d'un mètre d'un pylône.
func _marche(lg: LigneRemontee) -> void:
	var traces: Dictionary = {}
	var pire: float = 0.0
	var n: int = 0
	var t: float = 0.0
	while t < _duree:
		await process_frame
		t += 1.0 / 60.0
		for v0 in lg._vehicules:
			var v: Node3D = v0[0]
			if not is_instance_valid(v):
				continue
			var p: Vector3 = v.position
			# (au-delà de 250 m, une perche au repos n'est plus recalculée à chaque image)
			if not v.visible or Vector2(p.x - lg.point_vue.x, p.z - lg.point_vue.z).length() > 240.0:
				continue
			for e in lg._pyl:
				if absf(-p.z - float(e[1])) > 1.0:
					continue
				var m: bool = lg._cote(p) == signf(lg._x_brin(true))
				var cle: String = "%s%s" % [e[1], m]
				if not traces.has(cle):
					traces[cle] = _trace(lg, float(e[1]), m, 4.0)
				var dmin: float = INF
				var tr: PackedVector3Array = traces[cle]
				for k in range(tr.size() - 1):
					dmin = minf(dmin, Geometry3D.get_closest_point_to_segment(p, tr[k], tr[k + 1]).distance_to(p))
				n += 1
				pire = maxf(pire, dmin)
	_tot["pince"] = maxf(_tot["pince"], pire * 1000.0)
	# arrêt d'urgence : le câble ondule entre les pylônes, il doit rester au fond des gorges
	lg.arret_urgence()
	var o_d: float = 0.0
	var o_j: float = 0.0
	var amp: float = 0.0
	for k in range(180):
		await process_frame
		amp = maxf(amp, lg._onde_amp)
		if k % 9 == 8:
			var r: Dictionary = _pires_roues(lg)
			o_d = maxf(o_d, r["dedans"])
			o_j = maxf(o_j, r["jour"])
	_tot["arret_dedans"] = maxf(_tot.get("arret_dedans", 0.0), o_d)
	_tot["arret_jour"] = maxf(_tot.get("arret_jour", 0.0), o_j)
	print("  ARRÊT %s : onde %.0f mm, dedans %.1f mm, jour %.1f mm" % [lg.name, amp * 1000.0, o_d, o_j])
	if pire > 0.005:
		_ok = false
	print("  MARCHE %s : %d passages mesurés, pince à %.1f mm du câble au plus" % [lg.name, n, pire * 1000.0])
