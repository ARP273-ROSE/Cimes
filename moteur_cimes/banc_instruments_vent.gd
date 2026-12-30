## Anémomètres, girouettes et manches à air des remontées (InstrumentsVent) : tours par minute et cap attendus contre
## obtenus par vent nul, 5, 15 et 30 m/s, montée et descente, rafales, changement de direction, mesure de la ligne,
## « ignorer le vent », coût. Avec écran, `--sorties=dossier` : suite d'images de l'instrument du pylône et du toit.
##   godot --headless --path moteur -s res://cimes/banc_instruments_vent.gd
extends SceneTree

const Instruments: GDScript = preload("res://scripts/instruments_vent.gd")
const ToileVent: GDScript = preload("res://scripts/toile_vent.gd")
var _ok: bool = true
var _sorties: String = ""


func _verif(nom: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ÉCHEC]", nom, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _instrument(parent: Node3D, r: float) -> Node3D:
	var i: Node3D = Instruments.poser(parent, Vector3(0, 1.62, 0), Vector3(0.6, 1.58, 0), r)
	for q in range(3):
		var a: float = TAU * q / 3.0
		var p: Vector3 = Vector3(cos(a) * r, 0, sin(a) * r)
		RemonteeKit.barre(i.moulinet, Vector3.ZERO, p, 0.008, "acier_noir", 5)
		RemonteeKit.cylindre(i.moulinet, 0.05, 0.03, 0.07, Transform3D(Basis.IDENTITY, p), "acier_noir", 8)
	RemonteeKit.boite_en(i.girouette, Vector3(0.02, 0.12, 0.30), Vector3(0, 0, 0.05), "acier_noir")
	i.finir()
	return i


## Direction (monde) d'où l'instrument dit que le vent vient.
func _pointe(i: Node3D) -> Vector3:
	return -(i.girouette.global_basis.z).normalized()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--sorties="):
			_sorties = a.trim_prefix("--sorties=")
	_courir()


func _courir() -> void:
	await process_frame
	var g: Node3D = Node3D.new()
	g.rotation.y = 0.8                      # (les lignes sont tournées)
	root.add_child(g)
	var i: Node3D = _instrument(g, 0.17)
	i.set_process(false)
	await process_frame
	var inv: Basis = g.global_basis.inverse()
	var dt: float = 1.0 / 60.0
	for u in [0.0, 5.0, 15.0, 30.0]:
		var vers: Vector3 = Vector3(0, 0, 1)            # vent du nord : souffle vers +z
		for _k in range(60 * 60):
			i.avancer(dt, inv * (vers * u))
		var tpm: float = i.omega * 60.0 / TAU
		var att: float = u / (3.0 * 0.17) * 60.0 / TAU
		print("VENT %4.1f m/s : %.1f tr/min attendus, %.1f obtenus ; cap : la pointe vers %s" % [u, att, tpm, _pointe(i)])
		_verif("moulinet à %.0f m/s" % u, absf(tpm - att) <= maxf(att * 0.01, 0.5))
		if u > 0.0:
			_verif("girouette à %.0f m/s : pointe au nord" % u, _pointe(i).angle_to(Vector3(0, 0, -1)) < 0.02)
	# sens : bout de bras jamais à reculons à l'image
	for ips in [30.0, 60.0]:
		var a0: float = i.moulinet.rotation.y
		i.avancer(1.0 / ips, inv * Vector3(0, 0, 30))
		var pas: float = fposmod(i.moulinet.rotation.y - a0, TAU)
		_verif("30 m/s à %d images/s : pas de recul apparent" % int(ips), pas > 0.0 and pas < PI / 3.0, "%.0f°" % rad_to_deg(pas))
	# inertie : temps pour faire 63 % du chemin, de 5 à 15 puis de 15 à 5 m/s
	var temps: Array = []
	for e in [[5.0, 15.0], [15.0, 5.0]]:
		for _k in range(3600):
			i.avancer(dt, inv * Vector3(0, 0, e[0]))
		var w0: float = i.omega
		var w1: float = float(e[1]) / (3.0 * 0.17)
		var t: float = 0.0
		while absf(i.omega - w0) < 0.632 * absf(w1 - w0) and t < 30.0:
			i.avancer(dt, inv * Vector3(0, 0, e[1]))
			t += dt
		temps.append(t)
	_verif("il monte vite et ralentit doucement", temps[0] < temps[1] and temps[1] < 5.0, "%.2f s puis %.2f s" % temps)
	# changement de direction : du nord à l'est (souffle vers −x), dépassement et retour
	for _k in range(3600):
		i.avancer(dt, inv * Vector3(0, 0, 8))
	var depasse: float = 0.0
	var t_fin: float = 0.0
	for k in range(1200):
		i.avancer(dt, inv * Vector3(-8, 0, 0))
		var err: float = _pointe(i).signed_angle_to(Vector3(1, 0, 0), Vector3.UP)
		depasse = maxf(depasse, err if k > 0 else 0.0)
		if absf(err) > 0.05:
			t_fin = (k + 1) * dt
	_verif("vent qui tourne au nord-est : la pointe finit à l'est", _pointe(i).angle_to(Vector3(1, 0, 0)) < 0.02, "calmée en %.2f s" % t_fin)
	# mêmes calculs à 20 images/s (téléphone)
	for _k in range(1200):
		i.avancer(0.05, inv * Vector3(0, 0, 30))
	_verif("stable à 20 images/s par 30 m/s", _pointe(i).angle_to(Vector3(0, 0, -1)) < 0.05 and is_finite(i.cap))
	_meteo(i, inv)
	var n_c: int = 2000
	var t0: int = Time.get_ticks_usec()
	for k in range(n_c):
		i.avancer(dt, inv * Meteo.vent_lieu(k * dt, Vector3(100, 2000, 50)))
	print("COUT un instrument en vue : %.1f µs par image" % (float(Time.get_ticks_usec() - t0) / n_c))
	if _sorties != "":
		await _images()
	print("BANC_INSTRUMENTS_VENT %s" % ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)


## Rafales du jeu : l'instrument suit le vent de Meteo, ne dépasse pas la rafale du relevé (moyenne sur 3 s), et « ignorer
## le vent » ne le change pas.
func _meteo(i: Node3D, inv: Basis) -> void:
	var avant: bool = Meteo.actif
	Meteo.actif = true
	Meteo._init_une_fois()
	Meteo.cond = {"vent": 10.0, "rafales": 18.0, "dir": 270.0, "temp": -5.0}
	var p: Vector3 = Vector3(1200, 2100, -900)
	var dt: float = 0.05
	var somme: float = 0.0
	var somme_v: float = 0.0
	var pic: float = 0.0
	var fen: Array = []
	var s3: float = 0.0
	var cap_max: float = 0.0
	var n: int = int(600.0 / dt)
	for k in range(n):
		var w: Vector3 = Meteo.vent_lieu(k * dt, p)
		i.avancer(dt, inv * w)
		var lu: float = i.omega * 3.0 * 0.17
		somme += lu
		somme_v += w.length()
		fen.append(lu)
		s3 += lu
		if fen.size() > 60:
			s3 -= float(fen.pop_front())
			pic = maxf(pic, s3 / 60.0)
		if k > 200:
			cap_max = maxf(cap_max, _pointe(i).angle_to(-w.normalized()))
	print("RAFALES 10 m/s, 18 en pointe : vent moyen %.2f, lu au moulinet %.2f ; plus forte moyenne sur 3 s %.2f ; écart de cap %.1f° au pire" % [somme_v / n, somme / n, pic, rad_to_deg(cap_max)])
	_verif("vent moyen lu à 10 % près", absf(somme / somme_v - 1.0) < 0.10)
	_verif("pointe lue : au plus la rafale du relevé", pic <= 18.0 * 1.02)
	_verif("vent d'ouest : la pointe à l'ouest", _pointe(i).x < -0.9, str(_pointe(i)))
	_verif("girouette à moins de 10° du vent", cap_max < deg_to_rad(10.0))
	var w0: Vector3 = Meteo.vent_lieu(50.0, p)
	var ig: bool = Meteo.ignorer_vent
	Meteo.ignorer_vent = true
	_verif("« ignorer le vent » : l'instrument lit le même vent", Meteo.vent_lieu(50.0, p) == w0)
	Meteo.ignorer_vent = ig
	var h: float = Meteo.horloge()
	_verif("horloge du vent : celle du système", absf(angle_difference(TAU * h / 65536.0, TAU * fposmod(Time.get_unix_time_from_system(), 65536.0) / 65536.0)) < TAU / 65536.0 * 0.5)
	Meteo.actif = avant


func _images() -> void:
	DirAccess.make_dir_recursive_absolute(_sorties)
	var s: Node3D = Node3D.new()
	root.add_child(s)
	s.position = Vector3(500, 0, 0)
	s.rotation.y = 0.8
	var sol: DirectionalLight3D = DirectionalLight3D.new()
	sol.rotation = Vector3(-0.8, 0.6, 0)
	root.add_child(sol)
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.68, 0.85)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.8)
	root.add_child(env)
	RemonteeKit.barre(s, Vector3(0.3, 0, 0), Vector3(0.3, 1.7, 0), 0.03, "galva_patine", 8)
	RemonteeKit.barre(s, Vector3(0, 1.45, 0), Vector3(0.6, 1.45, 0), 0.02, "galva_patine", 6)
	RemonteeKit.barre(s, Vector3(-1.2, 0, 0), Vector3(-1.2, 1.7, 0), 0.045, "galva", 8)
	var i: Node3D = _instrument(s, 0.17)
	i.set_process(false)
	ToileVent.manche_de_toit(s, Vector3(-1.2, 1.6, 0))
	var cam: Camera3D = Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(500, 2.6, 3.6)
	cam.look_at(Vector3(499.7, 1.3, 0))
	cam.current = true
	for u in [0.0, 5.0, 15.0, 30.0]:
		for d in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
			for _k in range(600):
				i.avancer(1.0 / 60.0, s.global_basis.inverse() * (d * u))
			for im in range(3):
				i.avancer(1.0 / 60.0, s.global_basis.inverse() * (d * u))
				RenderingServer.global_shader_parameter_set("pn_vent", Vector4(d.x, d.z, u, 0.0))
				for _q in range(3):
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/vent%02d_%s_%d.png" % [_sorties, int(u), "est" if d.x > 0.0 else "sud", im])
