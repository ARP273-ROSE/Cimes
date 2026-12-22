## Enneigement de culture (22/12/2026) : canons déplaçables et perches fixes. Vérifie la physique (température humide,
## régime jour/nuit, portée du jet, hélice et orientation à pas de temps variable), le placement (loin des lignes et des
## gares, hors des pistes, nombres), mesure le coût (nœuds, surfaces, triangles ; à chaque vue : primitives, appels de
## dessin, temps GPU et CPU) et capture quatre vues : canon de trois quarts, canon de face, perche, bord de piste.
##   … -s cimes/banc_enneigement.gd -- SORTIE.png --mode=normal --depart=domaine --heure-jeu=2026-02-15T21:00 --meteo=beau \
##       [--station=X.cimes] --camera=0,2,0 --vise=0,2,-10 [--images=N] [--sans-enneigement]
## (--sans-enneigement : placements calculés, rien de dessiné : mêmes vues, pour le coût avant / après)
extends "res://cimes/banc_capture.gd"

var _rempli: bool = false
var _journal: Journal = Journal.new()
var _ecarts: int = 0
var _gpu: Array = []
var _cpu: Array = []


class Journal extends Logger:
	var fautes: PackedStringArray = PackedStringArray()
	var verrou: Mutex = Mutex.new()

	func _log_error(_fonction: String, fichier: String, ligne: int, code: String, raison: String, _editeur: bool,
			genre: int, _piles: Array[ScriptBacktrace]) -> void:
		var t: String = raison if raison != "" else code
		if genre == Logger.ERROR_TYPE_SCRIPT or t.contains("caller thread"):
			verrou.lock()
			fautes.append("%s (%s:%d)" % [t, fichier, ligne])
			verrou.unlock()


func _initialize() -> void:
	OS.add_logger(_journal)
	super._initialize()
	RenderingServer.viewport_set_measure_render_time(get_root().get_viewport_rid(), true)
	_physique()


func _ecart(ok: bool, texte: String) -> void:
	print(("OK     " if ok else "ÉCART  ") + texte)
	if not ok:
		_ecarts += 1


## Physique seule, sans la station.
func _physique() -> void:
	var tw: float = Enneigement.temperature_humide(20.0, 50.0)
	_ecart(absf(tw - 13.7) < 0.1, "Stull 2011 : Tw(20 °C, 50 %%) = %.2f °C (article : 13,7)" % tw)
	var tw_beau: float = Enneigement.temperature_humide(-3.0, 55.0)
	_ecart(tw_beau < -5.0 and tw_beau > -7.0, "grand beau −3 °C, 55 %% : Tw = %.2f °C" % tw_beau)
	_ecart(not Enneigement.produit(tw_beau, 11.0, Enneigement.SEUIL_CANON, false) and Enneigement.produit(tw_beau, 21.0, Enneigement.SEUIL_CANON, false)
		and Enneigement.produit(-9.0, 11.0, Enneigement.SEUIL_CANON, false) and not Enneigement.produit(-1.0, 21.0, Enneigement.SEUIL_CANON, false)
		and Enneigement.produit(-2.3, 21.0, Enneigement.SEUIL_CANON, true) and not Enneigement.produit(-2.3, 21.0, Enneigement.SEUIL_CANON, false),
		"régime : arrêt à 11 h par −5,9, marche à 21 h, de jour par −9, arrêt à −1, hystérésis à −2,3")
	var sol0: Callable = func(_p: Vector3) -> float: return 0.0
	var h: float = Enneigement.H_PIVOT + Enneigement.H_AXE
	var axe: Vector3 = Vector3(0, sin(Enneigement.ELEV), -cos(Enneigement.ELEV))
	var r: Array = Enneigement.trajectoire_canon(Vector3(0, h, 0), axe, Vector3.ZERO, Enneigement.U0, sol0)
	var portee: float = Vector2((r[0] as Vector3).x, (r[0] as Vector3).z).length()
	_ecart(portee > 30.0 and portee < 70.0, "canon, air calme, sol plat : portée %.1f m en %.1f s (constructeurs : 40 à 60 m)" % [portee, r[2]])
	var r2: Array = Enneigement.trajectoire_canon(Vector3(0, h, 0), axe, Vector3(4, 0, 0), Enneigement.U0, sol0)
	_ecart((r2[0] as Vector3).x > 4.0 * float(r2[2]) * 0.99, "canon, vent de travers 4 m/s : dérive %.1f m" % (r2[0] as Vector3).x)
	var hp: float = 0.9 + cos(Enneigement.INCL_PERCHE) * Enneigement.L_MAT
	var rp: Array = Enneigement.trajectoire_perche(Vector3(0, hp, 0), Vector3(0, 0.25, -1).normalized(), Vector3(3, 0, 0), sol0)
	_ecart(absf(float(rp[2]) - hp / Enneigement.V_LIM) < 1.5, "perche : tête à %.1f m, chute %.1f s, dérive %.1f m au vent de 3 m/s, %.1f m vers la piste" %
		[hp, rp[2], (rp[0] as Vector3).x, -(rp[0] as Vector3).z])
	# hélice, à deux pas de temps
	var t90: Array = []
	for dt in [1.0 / 60.0, 1.0 / 15.0]:
		var w: float = 0.0
		var t: float = 0.0
		while w < 0.9 * Enneigement.W_HELICE and t < 200.0:
			w = Enneigement.pas_helice(w, true, dt)
			t += dt
		t90.append(t)
	var wf: float = 0.0
	for _i in range(6000):
		wf = Enneigement.pas_helice(wf, true, 1.0 / 60.0)
	var tr: float = 0.0
	var w2: float = wf
	while w2 > 0.1 * Enneigement.W_HELICE and tr < 600.0:
		w2 = Enneigement.pas_helice(w2, false, 1.0 / 30.0)
		tr += 1.0 / 30.0
	_ecart(float(t90[0]) > 3.0 and float(t90[0]) < 40.0 and absf(float(t90[0]) - float(t90[1])) < 0.15 * float(t90[0])
		and absf(wf / Enneigement.W_HELICE - 1.0) < 0.04,
		"hélice : 90 %% en %.1f s (pas 1/60) et %.1f s (pas 1/15), régime %.0f tr/min, ralentie à 10 %% en %.0f s" %
		[t90[0], t90[1], wf * 60.0 / TAU, tr])
	# orientation, pas de temps variable
	var a: float = 0.0
	var wo: float = 0.0
	var sens: float = 1.0
	var a_max: float = 0.0
	var w_max: float = 0.0
	var inversions: int = 0
	var t2: float = 0.0
	var k: int = 0
	while t2 < 900.0:
		var dt2: float = [1.0 / 60.0, 1.0 / 20.0, 0.1][k % 3]
		k += 1
		var o: Array = Enneigement.pas_orientation(a, wo, sens, true, dt2)
		if float(o[2]) != sens:
			inversions += 1
		a = o[0]
		wo = o[1]
		sens = o[2]
		a_max = maxf(a_max, absf(a))
		w_max = maxf(w_max, absf(wo))
		t2 += dt2
	_ecart(a_max <= Enneigement.SECTEUR + 1e-4 and a_max > Enneigement.SECTEUR * 0.9 and w_max <= Enneigement.W_ORIENT + 1e-5 and inversions >= 8,
		"orientation : ±%.1f° (secteur ±%.0f°), %.2f °/s au plus, %d demi-tours en 15 min" % [rad_to_deg(a_max),
		rad_to_deg(Enneigement.SECTEUR), rad_to_deg(w_max), inversions])


var _fin_sans_ecran: int = -1


func _bilan_final() -> bool:
	for t in _journal.fautes:
		print("ÉCART erreur du moteur : ", t)
	var mauvais: bool = _ecarts > 0 or not _journal.fautes.is_empty()
	print("BANC_ENNEIGEMENT %d écarts, %d erreurs : %s" % [_ecarts, _journal.fautes.size(), "ÉCHEC" if mauvais else "OK"])
	return mauvais


func _tick() -> void:
	if _fin_sans_ecran > 0:
		_f += 1
		if _f >= _fin_sans_ecran:
			var dom: Node = _main.get("domaine")
			var en: Enneigement = dom.get("enneigement")
			var eau: int = 0
			var jets: int = 0
			for e in en.appareils:
				if float(e["eau"]) > 0.0:
					eau += 1
				if bool(e.get("jet_ok", false)):
					jets += 1
					if jets == 1:
						var j: Array = e["jet"]
						print("JET %s : fin %s (repère de la buse), %.1f s de vol, %.1f m le long" % [e["genre"], j[1], j[2], j[3]])
			print("SANS ÉCRAN 5 s de jeu : %d appareils à l'eau, %d jets calculés" % [eau, jets])
			quit(1 if _bilan_final() else 0)
		return
	if _pose > 1 and _f >= _pose - 30 and _f < _pose:
		_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_root().get_viewport_rid()))
		_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(get_root().get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu())
	if _pose > 1 and _f == _pose - 1:
		var g: float = 0.0
		var c: float = 0.0
		for x in _gpu:
			g += float(x)
		for x in _cpu:
			c += float(x)
		var n: int = maxi(_gpu.size(), 1)
		print("VUE %d : %d primitives, %d appels de dessin, %d objets, GPU %.2f ms, CPU rendu %.2f ms (moyenne de %d images)" % [_n_vue + 1,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), g / n, c / n, _gpu.size()])
		_gpu.clear()
		_cpu.clear()
		if _n_vue >= _suite.size():
			if _bilan_final():
				super._tick()
				quit(1)
				return
	super._tick()
	if not _rempli and _main != null:
		var rel: Variant = _main.get("relief")
		var s: int = Time.get_ticks_msec() / 1000
		if (s > 60 and (rel == null or not bool(rel.get("pret")))) or s > 900:
			print("BANC_ENNEIGEMENT station (ou domaine) pas chargée après %d s : ÉCHEC" % s)
			quit(1)


func _annexes_pretes() -> bool:
	if not super._annexes_pretes():
		return false
	if _rempli:
		return true
	var dom: Node = _main.get("domaine")
	if dom == null or not bool(dom.get("pret")) or dom.get("enneigement") == null:
		return false
	_rempli = true
	var en: Enneigement = dom.get("enneigement")
	# placement
	var rms: Array = (preload("res://scripts/panneaux_directions.gd") as GDScript).call("remontees")
	var d_ligne: float = INF
	var d_gare: float = INF
	var sur_piste: int = 0
	var en_marche: int = 0
	for e in en.appareils:
		var o: Vector3 = (e["xf"] as Transform3D).origin
		var p: Vector2 = Vector2(o.x, o.z)
		for rm in rms:
			d_ligne = minf(d_ligne, Geometry2D.get_closest_point_to_segment(p, rm[2], rm[3]).distance_to(p))
			d_gare = minf(d_gare, minf((rm[2] as Vector2).distance_to(p), (rm[3] as Vector2).distance_to(p)))
		if not dom.hors_piste(o):
			sur_piste += 1
		if bool(e["marche"]):
			en_marche += 1
	var tw: float = float(en.appareils[0]["tw"]) if not en.appareils.is_empty() else NAN
	_ecart(en.n_canons > 0 and en.n_perches > 0 and en.n_canons <= Enneigement.MAX_CANONS and en.n_perches <= Enneigement.MAX_PERCHES,
		"placement : %d canons, %d perches ; %d en marche à %s (Tw du premier %.1f °C, HR %.0f %%)" % [en.n_canons, en.n_perches,
		en_marche, HeureJeu.libelle(), tw, float(Meteo.cond.get("hr", NAN))])
	_ecart(d_ligne >= Enneigement.R_LIGNE - 0.5 and d_gare >= Enneigement.R_GARE - 0.5 and sur_piste == 0,
		"placement : %.0f m de la ligne la plus proche, %.0f m de la gare la plus proche, %d sur une piste" % [d_ligne, d_gare, sur_piste])
	# coût
	var noeuds: int = 0
	var surfaces: int = 0
	var tri: int = 0
	var parts: PackedStringArray = PackedStringArray()
	for c in en.find_children("*", "", true, false):
		noeuds += 1
		var mi: MultiMeshInstance3D = c as MultiMeshInstance3D
		if mi == null:
			continue
		surfaces += 1
		var m: Mesh = mi.multimesh.mesh
		var t1: int = 0
		for s in range(m.get_surface_count()):
			var ix: int = m.surface_get_array_index_len(s)
			t1 += (ix if ix > 0 else m.surface_get_array_len(s)) / 3
		tri += t1 * mi.multimesh.instance_count
		parts.append("%s %d tri" % [String(mi.get_meta("partie", mi.name)), t1])
	print("COUT %d nœuds, %d MultiMesh (une surface chacun), %d triangles en tout ; léger %s ; par modèle : %s" % [noeuds, surfaces, tri,
		en.leger, ", ".join(_uniques(parts))])
	if DisplayServer.get_name() == "headless":
		_attelage(en)
		_fin_sans_ecran = _f + 300
		return false
	# vues
	var canon: Dictionary = {}
	var perche: Dictionary = {}
	for e in en.appareils:
		if canon.is_empty() and e["genre"] == "canon":
			canon = e
		if perche.is_empty() and e["genre"] == "perche":
			perche = e
	var vues: Array = []
	if not canon.is_empty():
		var xf: Transform3D = canon["xf"]
		var o: Vector3 = xf.origin
		var av: Vector3 = -xf.basis.z
		var dr: Vector3 = xf.basis.x
		print("CANON %.1f %.1f %.1f" % [o.x, o.y, o.z])
		vues.append([o - av * 6.0 + dr * 6.5, o + Vector3(0, 1.6, 0) - Vector3(0, o.y, 0), 1.9])
		vues.append([o + av * 9.0 + dr * 2.0, o + Vector3(0, 1.9, 0) - Vector3(0, o.y, 0), 2.2])
		vues.append([o - av * 25.0 + dr * 30.0, o + av * 25.0 - Vector3(0, o.y, 0), 3.0])
		# le jet de côté, caméra basse : panache sur le ciel
		vues.append([o + av * 22.0 + dr * 34.0, o + av * 22.0 + Vector3(0, 5.0, 0) - Vector3(0, o.y, 0), 1.2])
	if not perche.is_empty():
		var xf: Transform3D = perche["xf"]
		var o: Vector3 = xf.origin
		var av: Vector3 = -xf.basis.z
		print("PERCHE %.1f %.1f %.1f" % [o.x, o.y, o.z])
		vues.append([o + av * 14.0 + xf.basis.x * 6.0, o + Vector3(0, 4.0, 0) - Vector3(0, o.y, 0), 1.8])
	if vues.is_empty():
		return true
	if "--sapins" in OS.get_cmdline_user_args():
		_planter(canon, perche)
	# première vue : la caméra libre déjà posée ; les autres à la suite
	var v0: Array = vues[0]
	var c0: Vector3 = v0[0]
	var vise0: Vector3 = v0[1]
	var rc: Vector3 = Vector3(c0.x - vise0.x, 0.0, c0.z - vise0.z).normalized() * 25.0
	_main.skieur.global_position = Vector3(c0.x + rc.x, _main.relief.hauteur_sol(c0.x + rc.x, c0.z + rc.z) + 1.0, c0.z + rc.z)
	get_root().get_camera_3d().look_at_from_position(Vector3(c0.x, _sol_cam(c0.x, c0.z) + float(v0[2]), c0.z),
		Vector3(vise0.x, _sol_cam(vise0.x, vise0.z) + vise0.y, vise0.z))
	for v in vues.slice(1):
		var c: Vector3 = v[0]
		var vi: Vector3 = v[1]
		_suite.append([Vector3(c.x, float(v[2]), c.z), Vector3(vi.x, vi.y, vi.z)])
	return true


## Attelage (API de la dameuse) : porté loin de son regard, posé de niveau et débranché ; rapporté et reposé : rebranché.
func _attelage(en: Enneigement) -> void:
	var c: Dictionary = {}
	for e in en.appareils:
		if e["genre"] == "canon":
			c = e
			break
	if c.is_empty():
		return
	var xf0: Transform3D = c["xf"]
	var crochet: Vector3 = xf0 * Vector3(0, 0.8, -1.3)
	var trouve: bool = en.canon_a_atteler(crochet + Vector3(1.0, 0, 0), 3.0) == c
	var loin: Transform3D = xf0.translated(Vector3(12.0, 0.4, 3.0))
	en.porter(c, loin)
	var porte: bool = bool(c["attele"]) and not bool(c["branche"]) and not bool(c["marche"]) and (c["xf"] as Transform3D).origin.is_equal_approx(loin.origin)
	en.poser(c)
	var o: Vector3 = (c["xf"] as Transform3D).origin
	var pose_loin: bool = not bool(c["attele"]) and not bool(c["branche"]) and o.y >= _main.relief.hauteur_sol(o.x, o.z) - 0.01
	en.porter(c, xf0.translated(Vector3(0, 0.35, 0)))
	en.poser(c)
	# jets, vent de travers de 3 m/s
	var vus: Dictionary = {}
	for e in en.appareils:
		if not vus.has(e["genre"]):
			vus[e["genre"]] = true
			var j: Array = en.calculer_jet(e, Vector3(3, 0, 0))
			print("JET %s : fin %s (repère de la buse), point de contrôle %s, %.1f s de vol, %.1f m le long" % [e["genre"], j[1], j[0], j[2], j[3]])
	# coût du calcul par image, au pire (tous les appareils proches : animés, jets recalculés deux fois par seconde)
	var cam: Camera3D = get_root().get_camera_3d()
	if cam != null:
		cam.global_position = (c["xf"] as Transform3D).origin + Vector3(8, 2, 8)
	var t0: int = Time.get_ticks_usec()
	for _i in range(600):
		en._process(1.0 / 60.0)
	print("CALCUL Enneigement._process : %.0f µs par image en moyenne (600 images, %d appareils, caméra au premier canon)" % [
		(Time.get_ticks_usec() - t0) / 600.0, en.appareils.size()])
	_ecart(trouve and porte and pose_loin and bool(c["branche"]) and (c["xf"] as Transform3D).origin.distance_to(xf0.origin) < 0.05,
		"attelage : trouvé par ses crochets, porté débranché, posé de niveau loin (débranché), reposé à son regard (rebranché)")


## --sapins (sans pack HD) : les conifères de la forêt du jeu (ReliefForet : maillage et nuanceur tels quels), plantés en
## lisière autour du canon et de la perche, pour voir la neige des branches.
func _planter(canon: Dictionary, perche: Dictionary) -> void:
	var f: ReliefForet = ReliefForet.new()
	f._rel = _main.relief
	f.set_process(false)
	for _i in range(3):
		f._preparer_pas()
	get_root().add_child(f)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = f._meshes[0]
	var xs: Array = []
	var alea: RandomNumberGenerator = RandomNumberGenerator.new()
	alea.seed = 21
	for e in [canon, perche]:
		if e.is_empty():
			continue
		var xf: Transform3D = e["xf"]
		for k in range(26):
			# derrière l'appareil (côté hors piste, +Z), en lisière de 12 à 45 m
			var a: float = alea.randf_range(-1.3, 1.3)
			var d: float = alea.randf_range(12.0, 45.0)
			var p: Vector3 = xf * Vector3(sin(a) * d, 0.0, cos(a) * d)
			var h: float = alea.randf_range(11.0, 22.0)
			var r: float = h * alea.randf_range(0.22, 0.30)
			xs.append(Transform3D(Basis().scaled(Vector3(r, h, r)).rotated(Vector3.UP, alea.randf() * TAU),
				Vector3(p.x, _main.relief.hauteur_sol(p.x, p.z) - 0.3, p.z)))
	mm.instance_count = xs.size()
	for k in range(xs.size()):
		mm.set_instance_transform(k, xs[k])
		mm.set_instance_color(k, Color(1.0, alea.randf_range(0.85, 1.15), 1.0))
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = f._mats[0]
	get_root().add_child(mi)
	print("SAPINS %d plantés (hiver %.2f)" % [xs.size(), float(_main.relief.get("_hiver"))])


static func _uniques(l: PackedStringArray) -> PackedStringArray:
	var r: PackedStringArray = PackedStringArray()
	for x in l:
		if not r.has(x):
			r.append(x)
	return r
