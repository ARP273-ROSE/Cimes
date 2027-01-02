## Un câble ne change de direction que sur une poulie ou des galets (retour d'essai du 30/12/2026 : un « S » dans le vide, en gare).
## Pour chaque ligne à câble d'une station, le câble TEL QU'IL EST DESSINÉ, derrière le nez des deux gares, contre chaque roue qui
## tourne (LigneRemontee._poulies : place, axe et vitesse RÉELS ; le rayon est vitesse du câble / vitesse de la roue) :
##   SANS APPUI : virage (rayon < COURBE_MAX) qu'aucune roue ne porte, en degrés ; CASSURE : angle entre deux tronçons ;
##   ÉCART : du câble au fond de gorge, sur l'arc ; À CÔTÉ : hors du plan de la roue ; DEDANS : câble dans une roue ;
##   SENS : roue qui tourne à l'envers du câble ; roue que le câble ne touche pas ; en marche, ω·r contre la vitesse du câble.
## Puis --gabarit : au funitel, silhouette des cabines et de leurs pinces dans la partie droite de la gare contre tout ce qui est bâti.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_appuis_cable.gd -- --mode=normal --station=X.cimes
##       [--lignes=a,b] [--gabarit] [--detail]
extends SceneTree

const COURBE_MAX: float = 200.0          # m : au-dessous, c'est un changement de direction, plus une flèche
const SANS_APPUI_MAX: float = 1.5        # degrés (au nez, le câble passe de la pente de la ligne au plan de la gare sur les galets du nez)
const CASSURE_MAX: float = 5.0           # degrés entre deux tronçons dessinés
const ECART_MAX: float = 4.0             # mm
const COTE_MAX: float = 12.0             # mm
const VITESSE_MAX: float = 0.01          # part
const JEU_MIN: float = 0.04              # m entre une cabine et le bâti
const CASE: float = 0.02

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _debut: int = 0
var _noms: PackedStringArray = PackedStringArray()
var _detail: bool = false
var _gabarit: bool = false
var _occupe: bool = false
var _mauvaises: int = 0
var _faites: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_noms = a.trim_prefix("--lignes=").split(",", false)
		elif a == "--detail":
			_detail = true
		elif a == "--gabarit":
			_gabarit = true
	LigneRemontee.garder_traces = true
	_debut = Time.get_ticks_msec()
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _finir(ok: bool) -> void:
	print("BANC_APPUIS_CABLE %s : %d lignes, %d mauvaises" % ["OK" if ok else "ECHEC", _faites, _mauvaises])
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if ok else 1)


func _tick() -> void:
	_f += 1
	if _occupe or _f < 30:
		return
	var relief: Object = _main.get("relief")
	if not (relief != null and relief.pret and (_t0 == 0 or (_main.remontees != null and _main.remontees.pret))):
		if Time.get_ticks_msec() - _debut > 500000:
			print("[ECHEC] station pas chargée")
			_finir(false)
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur:
		return
	_occupe = true
	var l: Array = []
	for e in _main.remontees.lignes:
		if (_noms.is_empty() or String(e[0].name) in _noms) and e[0] is LigneRemontee:
			l.append(e[0])
	for lg in l:
		_main.aller_a_remontee(lg)
		var t: int = Time.get_ticks_msec()
		while not lg.pret and Time.get_ticks_msec() - t < 240000:
			await process_frame
		for k in range(30):
			await process_frame
		var bon: bool = lg.pret and not lg.traces.is_empty()
		if not bon:
			print("%s %s : pas construite ou sans tracé" % ["[ECHEC]" if not _noms.is_empty() else "[passée]", lg.name])
			_mauvaises += 1 if not _noms.is_empty() else 0
			continue
		_faites += 1
		bon = _statique(lg)
		bon = (await _marche(lg)) and bon
		if _gabarit and lg.funitel():
			bon = (await _passage(lg)) and bon
		_mauvaises += 0 if bon else 1
	_finir(_mauvaises == 0 and _faites > 0)


## Roues de la ligne, repère de la ligne : [nœud, centre, axe orienté (le câble tourne autour dans le sens direct), rayon].
func _roues(lg: LigneRemontee) -> Array:
	var inv: Transform3D = lg.global_transform.affine_inverse()
	var o: Array = []
	# (roues du 3S et des téléskis : une liste à part, même axe)
	for pl in lg._poulies + lg._poulies_3s:
		var x: Transform3D = inv * (pl[0] as Node3D).global_transform
		o.append([pl[0], x.origin, x.basis.y.normalized() * signf(float(pl[1])), lg.vitesse / absf(float(pl[1]))])
	return o


func _statique(lg: LigneRemontee) -> bool:
	var L: float = lg.longueur_h()
	var rc: float = lg.diametre_cable * 0.0005
	var roues: Array = _roues(lg)
	var touche: Array = roues.map(func(_r: Array) -> int: return 0)
	var bon: bool = true
	for aval in [true, false]:
		var libre: float = 0.0
		var pire_libre: float = 0.0
		var pire_p: Vector3 = Vector3.ZERO
		var cassure: float = 0.0
		var ecart: float = 0.0
		var cote: float = 0.0
		var dedans: float = 0.0
		var envers: int = 0
		var devie: float = 0.0
		for b in lg.traces:
			var pts: PackedVector3Array = b
			var n: int = pts.size() - 1
			for i in range(n):
				var p: Vector3 = pts[i]
				# (gare aval d'un TKD : la poulie du nez et, gare tournée, celle du retour sont devant le nez)
				if (p.z if aval else -L - p.z) < (-1.6 if aval and lg.famille == "perche_debrayable" else 0.3):
					libre = 0.0
					continue
				var av: Vector3 = p - pts[(i - 1 + n) % n]
				var ap: Vector3 = pts[i + 1] - p
				if av.length() < 1e-4 or ap.length() < 1e-4:
					continue
				var ang: float = av.angle_to(ap)
				var courbe: bool = ang > 0.002 and (av.length() + ap.length()) * 0.5 / ang < COURBE_MAX
				if courbe:
					cassure = maxf(cassure, rad_to_deg(ang))
					devie += rad_to_deg(ang)
				var porte: bool = false
				for k in range(roues.size()):
					var r: Array = roues[k]
					var v: Vector3 = p - (r[1] as Vector3)
					var R: float = r[3]
					if v.length_squared() > (R + 1.0) * (R + 1.0):
						continue
					var h: float = v.dot(r[2])
					var u: Vector3 = v - (r[2] as Vector3) * h
					var d: float = u.length()
					var petit: bool = R < 0.5
					var attendu: float = R + rc if petit else R
					# (roue à deux gorges : la plus proche du câble)
					var hg: float = absf(h) if petit or absf(h) < 0.04 else minf(absf(absf(h) - 0.08), absf(h))
					if hg > 0.05:
						continue
					if d < attendu - 0.004:
						dedans = maxf(dedans, attendu - d)
					var pres: bool = absf(d - attendu) < 0.02
					if petit:
						# (galets : le câble est porté d'un galet à l'autre)
						var t: Vector3 = (av + ap).normalized()
						var a_plat: float = v.dot(t)
						var g: float = absf((v - t * a_plat - (r[2] as Vector3) * h).length() - attendu)
						if absf(a_plat) > 0.55 or g > 0.05:
							continue
						pres = true
						if absf(a_plat) < 0.17:
							g = 0.0 if g < a_plat * a_plat / 20.0 + 0.002 else g
							ecart = maxf(ecart, g)
							cote = maxf(cote, absf(h))
							touche[k] += 1
					elif pres and ang > 0.01:          # (presque droit juste après la tangence : il n'est plus sur la roue)
						ecart = maxf(ecart, absf(d - attendu))
						cote = maxf(cote, hg)
						touche[k] += 1
					if pres and courbe:
						# le virage se fait autour de cette roue, qui tourne comme le câble
						if (ap.normalized() - av.normalized()).dot(u) < 0.0:
							porte = true
						if (r[2] as Vector3).cross(u).dot(av + ap) < 0.0:
							envers += 1
				if courbe and not porte:
					libre += rad_to_deg(ang)
					if _detail:
						print("    sans appui : %s  %.2f° (%s)" % [(p - Vector3(0, lg.terrain(0.0 if aval else L), 0)).snappedf(0.01), rad_to_deg(ang), "aval" if aval else "amont"])
					if libre > pire_libre:
						pire_libre = libre
						pire_p = p
				elif porte:
					libre = 0.0
		var ok: bool = pire_libre <= SANS_APPUI_MAX and cassure <= CASSURE_MAX and ecart * 1000.0 <= ECART_MAX and cote * 1000.0 <= COTE_MAX and dedans * 1000.0 <= ECART_MAX and envers == 0
		bon = bon and ok
		print("%s %s %s : dévié de %.0f° en tout ; sans appui %.1f° d'affilée%s ; cassure %.1f° ; écart à la gorge %.1f mm ; à côté %.1f mm ; dedans %.1f mm ; à l'envers %d" % [
			"[bon]" if ok else "[ECHEC]", lg.name, "aval" if aval else "amont", devie, pire_libre, "" if pire_libre <= SANS_APPUI_MAX else " en %s" % pire_p.snappedf(0.1), cassure, ecart * 1000.0, cote * 1000.0, dedans * 1000.0, envers])
	var seules: PackedStringArray = PackedStringArray()
	for k in range(roues.size()):
		if int(touche[k]) == 0:
			seules.append("%s r %.2f" % [(roues[k][0] as Node).name, roues[k][3]])
	print("%s %s : %d roues, %d sans câble %s" % ["[bon]" if seules.is_empty() else "[ECHEC]", lg.name, roues.size(), seules.size(), ", ".join(seules)])
	return bon and seules.is_empty()


## Ligne en marche : chemin fait par la gorge de chaque roue contre celui du câble.
func _marche(lg: LigneRemontee) -> bool:
	for k in range(600):
		if lg.vitesse_reelle > lg.vitesse * 0.5:
			break
		await process_frame
	var roues: Array = _roues(lg)
	var avant: Array = []
	var fait: Array = []
	for r in roues:
		avant.append((r[0] as Node3D).basis)
		fait.append(0.0)
	var cable: float = 0.0
	for i in range(120):
		await process_frame
		var bouge: bool = false
		for k in range(roues.size()):
			# (roue debout ou couchée : angle tourné autour de son axe)
			var y: Basis = (roues[k][0] as Node3D).basis
			var z0: Vector3 = (avant[k] as Basis).z.normalized()
			fait[k] += absf(z0.signed_angle_to(y.z.normalized(), y.y.normalized())) * float(roues[k][3])
			bouge = bouge or not y.is_equal_approx(avant[k])
			avant[k] = y
		if bouge:
			# (pas de temps de la LIGNE : loin, elle avance par à-coups, et le jeu ralentit son temps pendant un chargement)
			cable += lg.vitesse_reelle * lg._dt_ligne
	var pire: float = 0.0
	for k in range(roues.size()):
		pire = maxf(pire, absf(float(fait[k]) / maxf(cable, 1e-3) - 1.0))
	var ok: bool = cable > 1.0 and pire <= VITESSE_MAX
	if not ok and _detail:
		for k in range(roues.size()):
			print("    roue %s r %.2f en %s : %.2f m pour %.2f m de câble" % [(roues[k][0] as Node).get_path(), roues[k][3], (roues[k][1] as Vector3).snappedf(0.1), fait[k], cable])
	print("%s %s en marche (%.2f m/s) : câble %.2f m, gorges à %.2f %% près" % ["[bon]" if ok else "[ECHEC]", lg.name, lg.vitesse_reelle, cable, pire * 100.0])
	return ok


# --- gabarit --------------------------------------------------------------------------------------------------------

const X_DEMI: float = 2.4
const Y0: float = -1.5
const Y1: float = 3.4


## Silhouette (en travers, repère de la voie : x > 0 vers le dehors de la gare) d'une cabine de chaque voie de la gare du bas, réunies.
func _passage(lg: LigneRemontee) -> bool:
	var nx: int = int(2.0 * X_DEMI / CASE)
	var ny: int = int((Y1 - Y0) / CASE)
	var L: float = lg.longueur_h()
	var bon: bool = true
	var mob: PackedByteArray = PackedByteArray()
	mob.resize(nx * ny)
	var vide: PackedByteArray = mob.duplicate()
	for aval in [true, false]:
		var rep: Transform3D = (lg.global_transform * Transform3D(Basis.IDENTITY if aval else Basis(Vector3.UP, PI), Vector3(0, lg.terrain(0.0 if aval else L), 0.0 if aval else -L))).affine_inverse()
		var g: Node = lg.get_node("GareAval" if aval else "GareAmont")
		if aval:
			for sx in [-1.0, 1.0]:
				var v: VehiculeRemontee = null
				for essai in range(3000):
					for e in lg._vehicules:
						var q: Vector3 = rep * (e[0] as Node3D).global_position
						if e[0] is VehiculeRemontee and (e[0] as Node3D).visible and q.z > 2.6 and q.z < 16.5 and signf(q.x) == sx:
							v = e[0]
					if v != null:
						break
					await process_frame
				if v == null:
					print("[ECHEC] %s : aucune cabine en gare, voie %+d" % [lg.name, int(sx)])
					return false
				_silhouette(v, rep, sx * lg.voie * 0.5, sx, mob, nx, ny, -100.0, 100.0)
			var bas: String = ""
			for x in [1.45, 1.50, 1.55, 1.60, 1.65, 1.70, 1.75, 1.80, 1.85]:
				for j in range(ny):
					if mob[j * nx + int((x + X_DEMI) / CASE)] == 1:
						bas += " %.2f:%.2f" % [x, Y0 + j * CASE - lg.H_CABLE_GARE]
						break
			print("    dessous des pinces, à x de l'axe : m sous le câble%s" % bas)
		# (le câble porte galet et pince l'un contre l'autre, comme sur un pylône : les galets de déviation sont comptés à part)
		for quoi in [["bâti", ["Bati", "Halle", "Dressee*", "Derivation*", "Travers*"]], ["galets", ["GaletDeviation*"]]]:
			for sx2 in [-1.0, 1.0]:
				var fixe: PackedByteArray = vide.duplicate()
				for nom in quoi[1]:
					for h in g.find_children(nom, "", true, false):
						_silhouette(h, rep, sx2 * lg.voie * 0.5, sx2, fixe, nx, ny, 0.9, 17.0)
				var pire: float = 1.0
				var ou: Vector2 = Vector2.ZERO
				for c in range(nx * ny):
					if fixe[c] == 0:
						continue
					var ci: int = c % nx
					var cj: int = c / nx
					var m: int = mini(int(pire / CASE) + 1, 12)
					for dj in range(maxi(-m, -cj), mini(m, ny - 1 - cj) + 1):
						for di in range(maxi(-m, -ci), mini(m, nx - 1 - ci) + 1):
							if mob[(cj + dj) * nx + ci + di] == 1:
								var d: float = maxf(Vector2(di, dj).length() - 1.0, 0.0) * CASE
								if d < pire:
									pire = d
									ou = Vector2(-X_DEMI + ci * CASE, Y0 + cj * CASE)
				var ok: bool = pire >= JEU_MIN
				if quoi[0] == "bâti":
					bon = bon and ok
				print("%s %s gare %s, voie %+d, %s : cabine et pinces passent à %.2f m%s (à %.2f m de l'axe, %.2f m du quai)" % [
					"[bon]" if ok else ("[ECHEC]" if quoi[0] == "bâti" else "[note]"), lg.name, "aval" if aval else "amont", int(sx2), quoi[0], pire, " au moins" if pire >= 0.22 else "", ou.x, ou.y])
	return bon


func _silhouette(n: Node, rep: Transform3D, xc: float, sx: float, c: PackedByteArray, nx: int, ny: int, za: float, zb: float) -> void:
	var l: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		l.append(n)
	for mi in l:
		if (mi as MeshInstance3D).mesh == null or not (mi as Node3D).visible:
			continue
		var x: Transform3D = rep * (mi as Node3D).global_transform
		var f: PackedVector3Array = (mi as MeshInstance3D).mesh.get_faces()
		for k in range(0, f.size(), 3):
			var a: Vector3 = x * f[k]
			var b: Vector3 = x * f[k + 1]
			var d: Vector3 = x * f[k + 2]
			if maxf(a.z, maxf(b.z, d.z)) < za or minf(a.z, minf(b.z, d.z)) > zb:
				continue
			var p: Array = []
			for w in [a, b, d]:
				p.append(Vector2(((w.x - xc) * sx + X_DEMI) / CASE, (w.y - Y0) / CASE))
			var i0: int = maxi(int(minf(p[0].x, minf(p[1].x, p[2].x))), 0)
			var i1: int = mini(int(maxf(p[0].x, maxf(p[1].x, p[2].x))), nx - 1)
			var j0: int = maxi(int(minf(p[0].y, minf(p[1].y, p[2].y))), 0)
			var j1: int = mini(int(maxf(p[0].y, maxf(p[1].y, p[2].y))), ny - 1)
			if i1 < i0 or j1 < j0:
				continue
			var fin: bool = i1 - i0 < 1 or j1 - j0 < 1
			for j in range(j0, j1 + 1):
				for i in range(i0, i1 + 1):
					if c[j * nx + i] == 0 and (fin or _dans(Vector2(i + 0.5, j + 0.5), p)):
						c[j * nx + i] = 1


func _dans(q: Vector2, p: Array) -> bool:
	if Geometry2D.point_is_inside_triangle(q, p[0], p[1], p[2]):
		return true
	for k in range(3):
		if Geometry2D.get_closest_point_to_segment(q, p[k], p[(k + 1) % 3]).distance_squared_to(q) < 0.5:
			return true
	return false
