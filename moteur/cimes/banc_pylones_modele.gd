## Pylônes de télésiège / télécabine d'après le modèle 3D acheté (PyloneRemontee, mode modèle) — ou le dessin, avec
## --sans-pylone-modele —, par ligne demandée, une fois construite et en marche :
##   - galets ↔ câble : pour chaque galet de chaque paire, le skieur posé au pied de chaque pylône (galets calés sur le
##     câble affiché), écart entre la jante du galet dessiné (sommets du maillage du modèle, dans le plan du câble ; le
##     dessin : cercle de rayon R_GALET) et la surface du câble, perpendiculairement au câble ; échec au-delà de 0,02 m ;
##   - balanciers : écart entre les axes des paires et les attaches de leur balancier (et des poutres), angle du
##     balancier moins l'angle de la corde de ses deux attaches ;
##   - coût : pour les pylônes de la ligne (nœuds P1, P2…), nombre de maillages, de surfaces (appels de dessin) et de
##     triangles comptés sur la scène construite ;
##   - --capture=DOSSIER : pylône --pylone=N (défaut : celui du milieu) en entier, sa tête en gros plan, puis la tête au
##     passage d'un véhicule ; appels de dessin et primitives de l'image (RenderingServer) à chaque vue.
##   godot --path moteur -s cimes/banc_pylones_modele.gd -- --mode=normal --station=X.cimes --lignes=a,b \
##       [--capture=DOSSIER] [--pylone=N] [--sans-pylone-modele]
extends SceneTree

const SEUIL: float = 0.02

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _a_faire: Array = []
var _lg: LigneRemontee = null
var _lance: bool = false
var _capture: String = ""
var _pyl_cap: int = -1
var _phase: String = ""
var _tp: int = 0
var _k: int = 0
var _debut: int = 0
var _occupe: bool = false
var _pire: float = 0.0
var _n_gal: int = 0
var _n_hors: int = 0
var _n_cales: int = 0
var _pire_bal: float = 0.0
var _pire_ang: float = 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
		elif a.begins_with("--pylone="):
			_pyl_cap = int(a.trim_prefix("--pylone=")) - 1
	print("pylônes : %s" % ("DESSIN (--sans-pylone-modele)" if PyloneRemontee.sans_modele else
		("MODÈLE" if Modeles3D.existe(PyloneRemontee.MODELE_TSD) else "DESSIN (modèle absent)")))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _suivante() -> void:
	if _a_faire.is_empty():
		print("BANC_PYLONES_MODELE " + ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		_lance = false
		_f = -1000000
		_lg = null
		return
	_lg = _a_faire.pop_front()
	_phase = "attente"
	_tp = 0
	_k = 0
	_pire = 0.0
	_n_gal = 0
	_n_hors = 0
	_n_cales = 0
	_pire_bal = 0.0
	_pire_ang = 0.0
	_debut = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 0 or relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if not _lance:
		_lance = true
		for e in _main.remontees.lignes:
			if String(e[0].name) in _seules:
				_a_faire.append(e[0])
		if _a_faire.size() != _seules.size():
			print("[ECHEC] lignes trouvées : %d sur %d" % [_a_faire.size(), _seules.size()])
			_ok = false
		_suivante()
		return
	if _lg == null or _occupe:
		return
	if not _lg.pret:
		if Time.get_ticks_msec() - _debut > 300000:
			print("[ECHEC] %s : pas prête après 300 s" % _lg.name)
			_ok = false
			_suivante()
		return
	_tp += 1
	match _phase:
		"attente":
			if _tp == 1:
				_cout()
				if _lg.etat != "marche":
					_lg.etat = "marche"
			if _lg.vitesse_reelle >= 0.9 * _lg.vitesse or _tp > 60 * 300:
				_phase = "galets"
				_tp = 0
		"galets":
			# skieur au pied du pylône _k (galets calés près du point de vue), mesure 40 images plus tard
			if _k >= _lg._pyl.size():
				_bilan()
				if _capture != "":
					_phase = "capture"
					_tp = 0
				else:
					_suivante()
				return
			var py: PyloneRemontee = _lg._pyl[_k][0]
			if _tp == 1:
				_poser_skieur(py)
			elif _tp == 40:
				_mesurer(py, float(_lg._pyl[_k][1]))
				_k += 1
				_tp = 0
		"capture":
			if _tp == 1:
				_occupe = true
				await _captures()
				_occupe = false
				_suivante()


func _poser_skieur(py: PyloneRemontee) -> void:
	var sk: Node3D = _main.get("skieur")
	if sk == null:
		return
	var p: Vector3 = py.global_transform * Vector3(py.voie * 0.5 + 6.0, 0, 0)
	p.y = float(_main.relief.hauteur_sol(p.x, p.z)) + 0.5
	sk.global_position = p
	if sk is CharacterBody3D:
		(sk as CharacterBody3D).velocity = Vector3.ZERO


## Jante d'un galet, repère de sa paire : sommets du maillage du modèle (dans le plan du câble), ou cercle du dessin.
func _jante(s: float, z: float, modele: bool) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	if modele:
		var g: Array = PyloneRemontee.tsd_galet()
		var k: float = PyloneRemontee.R_GALET / float(g[0])
		var m: ArrayMesh = PyloneRemontee._tsd_maille("galet", "moyeu")
		for si in range(m.get_surface_count()):
			for v in (MeshMerge.tableaux(m, si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var q: Vector3 = (v - (g[1] as Vector3)) * k
				if absf(q.x) < 0.02:
					out.append(q + Vector3(0, -s * 0.11, z))
	else:
		for i in range(96):
			var a: float = TAU * i / 96.0
			out.append(Vector3(0, -s * 0.11 + cos(a) * PyloneRemontee.R_GALET, z + sin(a) * PyloneRemontee.R_GALET))
	return out


func py_modele() -> bool:
	return not PyloneRemontee.sans_modele and Modeles3D.existe(PyloneRemontee.MODELE_TSD)


func _mesurer(py: PyloneRemontee, d: float) -> void:
	var cale: bool = _lg._cales_vues.has(py)
	_n_cales += 1 if cale else 0
	var pire_py: float = 0.0
	for brin in [true, false]:
		var tete: Node3D = py.get_node_or_null("TeteMontee" if brin else "TeteDescente")
		if tete == null:
			continue
		var yc := func(z: float) -> float:
			var dp: float = d - z
			return _lg.y_cable(dp, brin) - (_lg._fleche(dp, brin) if cale else 0.0) - py.position.y
		for e in py._paires[brin]:
			var piv: Node3D = e[0]
			var s: float = e[5]
			var demi: float = (float(e[3]) - float(e[4])) * 0.5
			var xf: Transform3D = tete.transform * piv.transform
			for dz in ([-demi, demi] if absf(demi) > 0.001 else [0.0]):
				var g: float = INF
				for q in _jante(s, dz, py._tsd):
					var v: Vector3 = xf * q
					var y0: float = yc.call(v.z)
					var ca: float = cos(atan2(float(yc.call(v.z + 0.5)) - float(yc.call(v.z - 0.5)), 1.0))
					var e2: float = ((y0 - v.y) if s < 0.0 else (v.y - y0)) * ca - PyloneRemontee.R_CABLE
					g = minf(g, e2)
				_n_gal += 1
				if absf(g) > SEUIL:
					_n_hors += 1
				if absf(g) > absf(pire_py):
					pire_py = g
		# balanciers (mode modèle) : attaches sur les axes des paires, angle sur leur corde
		for b in py._bal_tsd[brin]:
			var n: Node3D = b[0]
			var A: Vector3 = py._tsd_point(b[1])
			var B: Vector3 = py._tsd_point(b[2])
			# (la base du nœud contient le retournement et l'allongement : attaches du modèle telles quelles)
			var a2: Vector3 = n.transform * Vector3(0, float(b[5]), float(b[3]))
			var b2: Vector3 = n.transform * Vector3(0, float(b[5]), float(b[4]))
			_pire_bal = maxf(_pire_bal, maxf(a2.distance_to(A), b2.distance_to(B)))
			var ang: float = atan2(a2.y - b2.y, a2.z - b2.z) - atan2(A.y - B.y, A.z - B.z)
			_pire_ang = maxf(_pire_ang, absf(rad_to_deg(wrapf(ang, -PI, PI))))
	if absf(pire_py) > absf(_pire):
		_pire = pire_py
	print("  %s %s d=%.0f %s : pire écart galet ↔ câble %+.4f m" % [_lg.name, py.name, d, "calé" if cale else "repos", pire_py])


func _bilan() -> void:
	print("%s : %d galets mesurés sur %d pylônes (%d calés), pire écart %+.4f m, %d au-delà de %.2f m ; balanciers : attache ≤ %.4f m, angle ≤ %.2f°" % [
		_lg.name, _n_gal, _lg._pyl.size(), _n_cales, _pire, _n_hors, SEUIL, _pire_bal, _pire_ang])
	if _n_hors > 0 or _n_gal == 0:
		print("[ECHEC] %s : %d galets à plus de %.2f m du câble" % [_lg.name, _n_hors, SEUIL])
		_ok = false
	if _pire_bal > 0.005:
		print("[ECHEC] %s : balancier décroché de %.3f m" % [_lg.name, _pire_bal])
		_ok = false


## Maillages, surfaces et triangles des pylônes de la ligne (nœuds P1, P2…).
func _cout() -> void:
	var n_py: int = 0
	var n_mi: int = 0
	var n_surf: int = 0
	var n_tri: int = 0
	for c in _lg.get_children():
		if not (c is PyloneRemontee) or not String(c.name).begins_with("P"):
			continue
		n_py += 1
		for mi0 in (c as Node).find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = mi0
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			n_mi += 1
			for si in range(mi.mesh.get_surface_count()):
				n_surf += 1
				var am: ArrayMesh = mi.mesh as ArrayMesh
				if am != null:
					var ni: int = am.surface_get_array_index_len(si)
					n_tri += (ni if ni > 0 else am.surface_get_array_len(si)) / 3
				else:
					n_tri += MeshMerge.faces(mi.mesh).size() / 3 / maxi(mi.mesh.get_surface_count(), 1)
	print("COUT %s : %d pylônes, %d maillages, %d surfaces (appels de dessin), %d triangles (%.0f par pylône)" % [
		_lg.name, n_py, n_mi, n_surf, n_tri, float(n_tri) / maxf(n_py, 1)])


func _vue(cam: Camera3D, nom: String) -> void:
	cam.make_current()
	for _i in range(4):
		await process_frame
	DirAccess.make_dir_recursive_absolute(_capture)
	var img: Image = get_root().get_texture().get_image()
	var vp: RID = get_root().get_viewport_rid()
	var dc: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var pr: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	if img != null:
		img.save_png("%s/%s_%s.png" % [_capture, _lg.name, nom])
	print("  capture %s/%s_%s.png : %d appels de dessin, %d primitives" % [_capture, _lg.name, nom, dc, pr])


func _captures() -> void:
	var k: int = _pyl_cap if _pyl_cap >= 0 and _pyl_cap < _lg._pyl.size() else _lg._pyl.size() / 2
	var py: PyloneRemontee = _lg._pyl[k][0]
	_poser_skieur(py)
	for _i in range(40):
		await process_frame
	var cam: Camera3D = Camera3D.new()
	cam.fov = 40.0
	get_root().add_child(cam)
	var hc: float = py.hauteur_cable()
	var gt: Transform3D = py.global_transform
	# pylône entier, de côté (en travers de la ligne), un peu de trois quarts
	var c: Vector3 = gt * Vector3(0, hc * 0.5, 0)
	var dist: float = maxf(16.0, hc * 1.9)
	cam.global_position = c + (gt.basis * Vector3(0.85, 0.12, 0.5)).normalized() * dist
	cam.look_at(c, Vector3.UP)
	await _vue(cam, "P%d_entier" % (k + 1))
	# tête en gros plan, depuis l'extérieur de la voie montée, un peu en contrebas
	var xm: float = py.point_cable(true).x
	var t: Vector3 = gt * Vector3(xm, hc - 0.3, 0)
	cam.global_position = t + gt.basis * Vector3(signf(xm) * 5.5, -1.2, 3.0)
	cam.look_at(t, Vector3.UP)
	await _vue(cam, "P%d_tete" % (k + 1))
	# au passage d'un véhicule sur ce brin (au plus 90 s)
	var vu: bool = false
	for _j in range(60 * 90):
		await process_frame
		for e in _lg._vehicules:
			var vn: Node3D = e[0]
			if not vn.visible:
				continue
			var q: Vector3 = gt.affine_inverse() * vn.global_position
			if absf(q.z) < 1.2 and absf(q.x - xm) < 1.5:
				vu = true
				break
		if vu:
			break
	if vu:
		await _vue(cam, "P%d_tete_vehicule" % (k + 1))
		# et l'autre brin, depuis le dessous de la traverse
		var xd: float = py.point_cable(false).x
		var t2: Vector3 = gt * Vector3(xd, hc - 0.3, 0)
		cam.global_position = t2 + gt.basis * Vector3(-signf(xd) * 2.5, -3.0, 4.0)
		cam.look_at(t2, Vector3.UP)
		await _vue(cam, "P%d_tete_dessous" % (k + 1))
	else:
		print("  (aucun véhicule passé en 90 s)")
	cam.queue_free()
