## Panneaux de la station ouverte, sans la scène du jeu (16/12/2026) : faces des panneaux ronds de piste (une verte,
## une bleue, une rouge, une noire, tirées des pistes de la station) par le chemin de la page web (atlas dessiné à
## l'exécution, DomaineSkiable._faces_atlas) ou par celui du PC (--pc : une face par piste), et la plaque « lâchez la
## perche » des téléskis de face et de dos (TeleskiGare.plaque). Compte les textures et cibles de rendu créées.
##   xvfb-run -a godot --rendering-driver opengl3 --path moteur -s cimes/banc_panneaux.gd -- SORTIE (sans .png) \
##       --station=X.cimes [--pc] [--longs]   (--longs : planche des 10 noms de piste les plus longs, 5 × 2)
##       [--secteurs=A,B,…]   (deux pistes de chaque secteur, 6 par rangée ; et SORTIE_35.png : un panneau n° 35
##                             « Point de Vue Pylônes », noir, domaine LES GRANDS MONTETS, en volume sur son poteau)
## Sorties : SORTIE_faces.png, SORTIE_perche.png ; ligne « BANC_PANNEAUX … » ; code 1 si une face manque.
extends SceneTree

var _sortie: String = ""
var _pc: bool = false
var _longs: bool = false
var _secteurs: PackedStringArray = PackedStringArray()
var _sv35: SubViewport = null
var _noeuds35: Array = []
var _dom: DomaineSkiable = null
var _cam: Camera3D = null
var _etape: int = 0
var _f: int = 0
var _sv_crees: int = 0
var _choisies: Array = []
var _total: int = 0
var _perche: Node3D = null


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_sortie = a
		elif a == "--pc":
			_pc = true
		elif a == "--longs":
			_longs = true
		elif a.begins_with("--secteurs="):
			_secteurs = a.trim_prefix("--secteurs=").split(",", false)
	if _sortie == "":
		_sortie = "res://../build/banc_panneaux"
	node_added.connect(func(n: Node) -> void:
		if n is SubViewport:
			_sv_crees += 1)
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.68, 0.85)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	root.add_child(env)
	var sol: DirectionalLight3D = DirectionalLight3D.new()
	sol.rotation = Vector3(-0.8, 0.5, 0.0)
	root.add_child(sol)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.position = Vector3(0, 0, 4.2)
	root.add_child(_cam)


func _process(_d: float) -> bool:
	_f += 1
	if _etape == 0:
		if _f < 3:
			return false
		var porte: Node = root.get_node_or_null("CimesPorte")
		if porte != null and not String(porte.get("code_refus")).is_empty():
			printerr("BANC_PANNEAUX refus de la porte : ", porte.get("code_refus"))
			quit(2)
			return true
		# une piste nommée de chaque couleur
		var vues: Dictionary = {}
		for ip in range(PistesDonnees.PISTES.size()):
			var c: int = PistesDonnees.PISTES[ip][1]
			if c >= 0 and String(PistesDonnees.PISTES[ip][0]) != "" and not vues.has(c):
				vues[c] = ip
		var poses: Dictionary = {}           # ip → position de la face vue
		if _longs:
			var rangs: Array = []
			var noms_vus: Dictionary = {}       # (un nom par face : les tronçons d'une même piste en portent le même)
			for ip in range(PistesDonnees.PISTES.size()):
				var nm: String = String(PistesDonnees.PISTES[ip][0])
				if int(PistesDonnees.PISTES[ip][1]) >= 0 and nm != "" and not noms_vus.has(nm):
					noms_vus[nm] = true
					rangs.append(ip)
			rangs.sort_custom(func(x: int, y: int) -> bool:
				return String(PistesDonnees.PISTES[x][0]).length() > String(PistesDonnees.PISTES[y][0]).length())
			for q in range(mini(10, rangs.size())):
				poses[rangs[q]] = Vector3(-2.2 + 1.1 * (q % 5), 0.56 - 1.12 * (q / 5), 0.0)
		elif not _secteurs.is_empty():
			# deux pistes nommées par secteur, de couleurs différentes si possible
			var q2: int = 0
			for sect in _secteurs:
				var pris: Array = []
				for ip in range(PistesDonnees.PISTES.size()):
					var nm2: String = String(PistesDonnees.PISTES[ip][0])
					var c3: int = int(PistesDonnees.PISTES[ip][1])
					if c3 < 0 or nm2 == "" or DomaineSkiable.station_de_piste(ip) != sect:
						continue
					if pris.is_empty() or (pris.size() == 1 and int(PistesDonnees.PISTES[pris[0]][1]) != c3
							and String(PistesDonnees.PISTES[pris[0]][0]) != nm2):
						pris.append(ip)
					if pris.size() == 2:
						break
				for ip in pris:
					poses[ip] = Vector3(-3.25 + 1.3 * (q2 % 6), 1.15 - 2.1 * (q2 / 6), 0.0)
					q2 += 1
			_cam.position = Vector3(0, -0.25, 7.5)
		else:
			for c0 in vues:
				poses[vues[c0]] = Vector3(-1.65 + 1.1 * c0, 0.0, 0.0)
		var par_piste: Dictionary = {}
		var k: int = 0
		for ip in range(PistesDonnees.PISTES.size()):
			var c2: int = PistesDonnees.PISTES[ip][1]
			if c2 < 0 or String(PistesDonnees.PISTES[ip][0]) == "":
				continue
			# toutes les pistes de la station passent dans l'atlas (taille réelle) ; quatre seulement sont vues
			var xs: Array = []
			if poses.has(ip):
				xs.append(Transform3D(Basis.IDENTITY, poses[ip]))
				_choisies.append([ip, String(PistesDonnees.PISTES[ip][0]), PistesDonnees.NOMS_COULEURS[c2],
						DomaineSkiable.station_de_piste(ip)])
			else:
				xs.append(Transform3D(Basis.IDENTITY, Vector3(0.0, -1000.0, 0.0)))
			par_piste[ip] = [PistesDonnees.PISTES[ip][0], c2, xs]
			k += 1
		print("BANC_PANNEAUX station=%s nom=%s pistes=%d" % [DonneesStation.id_station, DonneesStation.nom_station, k])
		for e in _choisies:
			print("  face : piste %d « %s » %s — %s" % e)
		_total = k
		DomaineSkiable.atlas_force = not _pc
		_dom = DomaineSkiable.new()
		root.add_child(_dom)
		_dom._faces_panneaux(par_piste)
		_etape = 1
		_f = 0
		return false
	if _etape == 1:
		var faces: Array = _dom.find_children("*", "MultiMeshInstance3D", false, false)
		if faces.size() < _total and _f < 2000:
			return false
		var textures: Dictionary = {}
		for mi in faces:
			var m: StandardMaterial3D = (mi as MultiMeshInstance3D).material_override
			if m != null and m.albedo_texture != null:
				textures[m.albedo_texture.get_rid()] = true
		_dom._maj_panneaux(_dom._case_numero(Vector3.ZERO))     # (pose les instances autour de la caméra, comme en jeu)
		print("BANC_PANNEAUX chemin=%s faces=%d textures_faces=%d sous_fenetres=%d atlas=%s vram_textures=%.1f Mo" % [
				"pc" if _pc else "atlas", faces.size(), textures.size(), _sv_crees, DomaineSkiable.atlas_taille,
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
		if faces.is_empty():
			quit(1)
			return true
		_etape = 2
		_f = 0
		return false
	if _etape == 2:
		if _f < 4:
			return false
		root.get_texture().get_image().save_png(_sortie + "_faces.png")
		_dom.visible = false
		if not _secteurs.is_empty():
			# panneau n° 35 d'après la photo : face dessinée hors atlas, posée en volume sur son poteau
			_sv35 = SubViewport.new()
			_sv35.size = Vector2i(256, roundi(256 * PanneauPiste.RAPPORT))
			_sv35.disable_3d = true
			_sv35.render_target_update_mode = SubViewport.UPDATE_ONCE
			var f35: PanneauPiste = PanneauPiste.new()
			f35.couleur = DomaineSkiable.COULEURS[3]
			f35.numero = "35"
			f35.nom = "Point de Vue Pylônes"
			f35.station = "LES GRANDS MONTETS"
			f35.size = Vector2(_sv35.size)
			_sv35.add_child(f35)
			root.add_child(_sv35)
			_etape = 10
			_f = 0
			return false
		_perche_poser()
		return false
	if _etape == 10:
		if _f < 4:
			return false
		var img: Image = _sv35.get_texture().get_image()
		img.generate_mipmaps()
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var face: MeshInstance3D = MeshInstance3D.new()
		face.mesh = DomaineSkiable._disque_texture(DomaineSkiable.R_DISQUE + 0.06)
		face.material_override = m
		face.position = Vector3(0, 0.25, 0.02)
		root.add_child(face)
		_noeuds35.append(face)
		var dos: MeshInstance3D = MeshInstance3D.new()
		dos.mesh = DomaineSkiable._queue_volume(DomaineSkiable.R_DISQUE + 0.06, 0.0175)
		dos.rotation = Vector3(PI * 0.5, 0, 0)
		dos.position = Vector3(0, 0.25, 0)
		var md: StandardMaterial3D = StandardMaterial3D.new()
		md.albedo_color = DomaineSkiable.COULEURS[3]
		md.cull_mode = BaseMaterial3D.CULL_DISABLED
		dos.material_override = md
		root.add_child(dos)
		_noeuds35.append(dos)
		var pot: MeshInstance3D = MeshInstance3D.new()
		var cy: CylinderMesh = CylinderMesh.new()
		cy.top_radius = 0.075
		cy.bottom_radius = 0.075
		cy.height = 1.6
		pot.mesh = cy
		var mp: StandardMaterial3D = StandardMaterial3D.new()
		mp.albedo_color = Color(0.78, 0.79, 0.80)
		mp.metallic = 0.5
		mp.roughness = 0.4
		pot.material_override = mp
		pot.position = Vector3(0, 0.25 - 0.51 * (2.0 * PanneauPiste.RAPPORT - 1.0) - 0.75, -0.08)
		root.add_child(pot)
		_noeuds35.append(pot)
		_cam.position = Vector3(0, -0.2, 3.0)
		_etape = 11
		_f = 0
		return false
	if _etape == 11:
		if _f < 4:
			return false
		root.get_texture().get_image().save_png(_sortie + "_35.png")
		_sv35.queue_free()
		for n in _noeuds35:
			(n as Node).queue_free()
		_cam.position = Vector3(0, 0, 4.2)
		_perche_poser()
		return false
	if _f < 4:
		return false
	root.get_texture().get_image().save_png(_sortie + "_perche.png")
	print("BANC_PANNEAUX_OK")
	quit(0)
	return true


func _perche_poser() -> void:
	_perche = Node3D.new()
	root.add_child(_perche)
	var g1: Node3D = Node3D.new()
	g1.position = Vector3(-0.85, 0, 0)
	_perche.add_child(g1)
	TeleskiGare.plaque(g1, "LÂCHEZ\nLA PERCHE", 48, Color(0.65, 0.06, 0.08), Vector3(0, 0.15, 0), -1.5)
	var g2: Node3D = Node3D.new()           # la même, vue de dos
	g2.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.85, 0, 0))
	_perche.add_child(g2)
	TeleskiGare.plaque(g2, "LÂCHEZ\nLA PERCHE", 48, Color(0.65, 0.06, 0.08), Vector3(0, 0.15, 0), -1.5)
	_etape = 3
	_f = 0
