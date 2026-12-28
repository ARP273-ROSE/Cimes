## Capture d'écran du jeu à l'arrivée à ski, pour voir le rendu sur une machine sans carte graphique (lent).
##   xvfb-run -a godot --rendering-driver opengl3 --path moteur -s cimes/banc_capture.gd -- SORTIE.png \
##       --mode=normal --depart=domaine --heure-jeu=2026-02-15T11:00 [--station=X.cimes] [--cap=DEGRÉS] [--haut=M] [--images=N]
##       [--rame=N [--recul=M] --trains-d-un-coup]   la rame N des trains de la station, vue de trois quarts
##       [--rame=N --vue-rame=nez|dedans]   devant le nez de sa première caisse (girouette), ou dedans, face à
##       l'écran d'information voyageurs de la cloison de cabine
##       [--rame-pres=X,Z[,D]]   (au lieu de --rame=N) la rame la plus proche de X,Z ; avec D, attend qu'une rame y soit
##       arrêtée à moins de D m (en gare). Capture --images images (défaut 8) après la fin du chargement.
##       [--camera=X,H,Z --vise=X,H,Z]   caméra libre en un point du monde (H : hauteur au-dessus du sol affiché)
##       [--absolu]   (caméra libre, --suite) H est une altitude (intérieur d'un édifice, galerie)
##       [--attendre-ligne=CLÉ]   (caméra libre) capture seulement quand cette remontée est construite
##       [--batterie=amont|aval[,X,Y,Z]]   (avec --attendre-ligne) la caméra, une fois la ligne prête, se pose près de la
##       batterie de galets de ce nez de gare, en (X, Y, Z) dans son repère, Y depuis le câble (défaut 7,3,±12, côté ligne), regard sur elle
##       [--nez=aval|amont[,X,Y,Z[,V]]]   (avec --attendre-ligne, sans --camera) caméra au nez de gare de cette ligne, en
##       (X, Y, Z) dans son repère (X de côté, Y depuis le câble en gare, Z vers la ligne depuis le nez ; défaut 25,−4,−3),
##       regard sur le câble V m (défaut 12) devant le nez — sortie du câble de la gare
##       [--cabine=LIGNE[:N|:milieu] --camera=X,0,Z [--recul=D]]   le véhicule N (défaut 1 ; « milieu » : le plus loin
##       des deux gares) de LIGNE suivi à D m (défaut 8,6) ; le skieur attend en X,Z
##       [--a-quai] (va-et-vient : capture quand ce véhicule est à quai) [--cabine-dy=DY] (caméra et visée relevées de DY m)
##       [--portes-ouvertes] (avec --a-quai, télécabine débrayable : capture quand ce véhicule est à quai portes ouvertes)
##       [--profil] (--cabine : caméra de côté, dans l'axe des places, à --recul m)
extends SceneTree

var _main: Node = null
var _entre: int = 0
var _f: int = 0
var _sortie: String = ""
var _cap: float = INF
var _haut: float = 0.0
var _vers: Vector2 = Vector2.INF
var _rame: int = -1
var _recul: float = 26.0
var _vue_rame_mode: String = ""   # (--vue-rame=nez|dedans)
var _rame_pres: Vector3 = Vector3.INF   # (--rame-pres=X,Z[,D] : x, z, distance maxi)
var _cam_rame: Camera3D = null
var _images_donne: bool = false
var _vite: bool = false        # (--vite : dessin par le processeur, 12 s l'image ; le décor se pose sans attendre la vue)
var _sans_annexes: int = -1    # image où relief et domaine sont prêts sans nœud Trains ni Edifices
var _camera: Vector3 = Vector3.INF
var _vise: Vector3 = Vector3.INF
var _pose: int = 0
var couper_piques: bool = true     # (faux : banc qui contrôle les piques, banc_arret_jeu)
var _fiche_dite: bool = false
var _attendre_ligne: String = ""   # (--attendre-ligne=CLÉ : caméra libre, capture seulement une fois cette ligne construite)
var _batterie: String = ""         # (--batterie=amont|aval : caméra posée près de la batterie de galets de ce nez)
var _batterie_cam: Vector3 = Vector3.INF
var _nez: String = ""              # (--nez=aval|amont : caméra posée au nez de cette gare de la ligne attendue)
var _nez_cam: Vector3 = Vector3(25.0, -4.0, -3.0)
var _nez_vise: float = 12.0
var _absolu: bool = "--absolu" in OS.get_cmdline_user_args()   # H des caméras libres : altitude, et non hauteur au-dessus du sol
var _suite: Array = []         # vues suivantes de la même séance : [caméra, visée] (--suite=x,h,z,x,h,z;…)
var _n_vue: int = 0
var _t_image: int = 0          # (--prof : systèmes chronométrés des images de plus de 5 s)
var _prof: bool = false
var _cabine: String = ""       # (--cabine=LIGNE[:N])
var _cabine_n: int = 1
var _cabine_milieu: bool = false   # (--cabine=LIGNE:milieu : le véhicule le plus loin des deux gares)
var _cabine_quai: bool = false     # (--a-quai : téléphérique, capture quand le véhicule suivi est à quai)
var _portes_ouvertes: bool = false  # (--portes-ouvertes : avec --a-quai, attend LigneRemontee.arrivee_cabine non vide)
var _profil: bool = false        # (--profil en --cabine : caméra de côté, dans l'axe des places, à hauteur du véhicule)
var _cabine_dy: float = 0.0        # (--cabine-dy=DY : caméra et point visé décalés de DY m en hauteur — caisse sous le chariot)
var _recul_cabine: float = 8.6    # (--recul=D en --cabine : distance de la caméra au véhicule suivi, m)
var _cam_cabine: Camera3D = null
var _ligne_cabine: Node = null
var _images: int = 40          # images attendues après l'entrée (rendu logiciel : jusqu'à plusieurs minutes l'image)


func _sol_cam(x: float, z: float) -> float:
	return 0.0 if _absolu else float(_main.relief.hauteur_sol(x, z))


func _initialize() -> void:
	# (la caméra du skieur se reprend la main APRÈS ce script, dans le _process des nœuds : pc27b/pc27c du 10/12 ont
	# photographié la vue du skieur. On remet la nôtre juste avant chaque dessin.)
	RenderingServer.frame_pre_draw.connect(func() -> void:
		if _cam_forcee != null and is_instance_valid(_cam_forcee) and not _cam_forcee.current:
			_cam_forcee.make_current())
	for a in OS.get_cmdline_user_args():
		if a == "--vite":
			_vite = true
		if a == "--sans-interface":
			_sans_interface = true
		elif not a.begins_with("--"):
			_sortie = a
		elif a.begins_with("--cap="):
			_cap = deg_to_rad(float(a.trim_prefix("--cap=")))
		elif a.begins_with("--images="):
			_images = maxi(int(a.trim_prefix("--images=")), 3)
			_images_donne = true
		elif a.begins_with("--rame-pres="):
			var qr: PackedStringArray = a.trim_prefix("--rame-pres=").split(",")
			if qr.size() >= 2:
				_rame_pres = Vector3(float(qr[0]), float(qr[1]), float(qr[2]) if qr.size() > 2 else INF)
		elif a.begins_with("--rame="):
			_rame = int(a.trim_prefix("--rame="))
		elif a.begins_with("--vue-rame="):
			_vue_rame_mode = a.trim_prefix("--vue-rame=")
		elif a.begins_with("--recul="):
			_recul = float(a.trim_prefix("--recul="))
			_recul_cabine = clampf(_recul, 3.0, 2000.0)
		elif a.begins_with("--camera=") or a.begins_with("--vise="):
			var q3: PackedStringArray = a.get_slice("=", 1).split(",")
			if q3.size() == 3:
				if a.begins_with("--camera="):
					_camera = Vector3(float(q3[0]), float(q3[1]), float(q3[2]))
				else:
					_vise = Vector3(float(q3[0]), float(q3[1]), float(q3[2]))
		elif a.begins_with("--attendre-ligne="):
			_attendre_ligne = a.trim_prefix("--attendre-ligne=")
		elif a.begins_with("--batterie="):
			var qb: PackedStringArray = a.trim_prefix("--batterie=").split(",")
			_batterie = qb[0]
			if qb.size() == 4:
				_batterie_cam = Vector3(float(qb[1]), float(qb[2]), float(qb[3]))
		elif a.begins_with("--nez="):
			var qn: PackedStringArray = a.trim_prefix("--nez=").split(",")
			_nez = qn[0]
			if qn.size() >= 4:
				_nez_cam = Vector3(float(qn[1]), float(qn[2]), float(qn[3]))
			if qn.size() >= 5:
				_nez_vise = float(qn[4])
		elif a.begins_with("--cabine="):
			var qc: PackedStringArray = a.trim_prefix("--cabine=").split(":")
			_cabine = qc[0]
			if qc.size() > 1:
				_cabine_milieu = qc[1] == "milieu"
				_cabine_n = 0 if _cabine_milieu else int(qc[1])
		elif a == "--portes-ouvertes":
			_portes_ouvertes = true
		elif a == "--a-quai":
			_cabine_quai = true
		elif a == "--profil":
			_profil = true
		elif a.begins_with("--cabine-dy="):
			_cabine_dy = float(a.trim_prefix("--cabine-dy="))
		elif a == "--prof":
			_prof = true
		elif a.begins_with("--suite="):
			for bloc in a.trim_prefix("--suite=").split(";", false):
				var q6: PackedStringArray = bloc.split(",")
				if q6.size() == 6:
					_suite.append([Vector3(float(q6[0]), float(q6[1]), float(q6[2])), Vector3(float(q6[3]), float(q6[4]), float(q6[5]))])
		elif a.begins_with("--haut="):
			_haut = float(a.trim_prefix("--haut="))
		elif a.begins_with("--vers="):
			# point du monde à regarder (x,z) : le skieur y est posé avant la vue d'en haut
			var q: PackedStringArray = a.trim_prefix("--vers=").split(",")
			if q.size() == 2:
				_vers = Vector2(float(q[0]), float(q[1]))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


## --vite (sans carte graphique) : vue 3D coupée et tranches larges tant que le décor se pose.
## --sans-interface : boutons et textes cachés (planches comparées à une photo).
var _sans_interface: bool = false


## Coût de chaque vue, moyenne des 100 images d'avant la capture : « MESURE {…} » (ms côté processeur et carte graphique,
## appels de dessin, triangles, mémoire vidéo et des tampons en Mo).
var _mes: PackedFloat64Array = PackedFloat64Array([0, 0, 0, 0, 0])


func _mesurer_cout() -> void:
	var v: RID = get_root().get_viewport_rid()
	if _f == _pose - 100:
		RenderingServer.viewport_set_measure_render_time(v, true)
		_mes.fill(0.0)
		return
	_mes[0] += RenderingServer.viewport_get_measured_render_time_cpu(v)
	_mes[1] += RenderingServer.viewport_get_measured_render_time_gpu(v)
	_mes[2] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_mes[3] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	_mes[4] += 1.0
	if _f == _pose:
		print("MESURE vue %d : processeur %.2f ms, carte graphique %.2f ms, %d appels, %d triangles, vidéo %d Mo, tampons %d Mo" % [_n_vue + 1,
			_mes[0] / _mes[4], _mes[1] / _mes[4], int(_mes[2] / _mes[4]), int(_mes[3] / _mes[4]),
			int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0)])


func _tick() -> void:
	_f += 1
	if _pose > 1 and _f >= _pose - 100:
		_mesurer_cout()
	if _sans_interface and _pose > 1 and _f >= _pose - 2:
		for cl in get_root().find_children("*", "CanvasLayer", true, false):
			(cl as CanvasLayer).visible = false
	# (aucune pique d'humour sur les captures : « Trou noir… » couvrait la vue de la rame TMB, 17/12)
	var cs: Object = _main.get("commandes_skieur") if _main != null else null
	if cs != null:
		cs.set("pique_coupee", couper_piques)
	if _prof:
		var maintenant: int = Time.get_ticks_msec()
		if _t_image > 0 and maintenant - _t_image > 5000 and Prof.actif:
			var noms: Array = Prof.t.keys()
			noms.sort_custom(func(a, b) -> bool: return int(Prof.t[a]) > int(Prof.t[b]))
			var parts: PackedStringArray = PackedStringArray()
			for nom in noms.slice(0, 10):
				parts.append("%s %.0f" % [nom, int(Prof.t[nom]) / 1000.0])
			print("PROF image %d de %d ms : " % [_f, maintenant - _t_image], " · ".join(parts))
		Prof.t.clear()
		Prof.actif = true
		_t_image = maintenant
	if _entre == 0:
		if _main.mode_skieur and _main.skieur != null and _main.skieur.actif:
			_entre = _f
			if _cap != INF:
				_main.skieur.cam_yaw = _cap
		return
	if _haut > 0.0 and _f == _entre + 1:
		# vue d'en haut : caméra libre au-dessus du skieur, regard vers lui
		var cam: Camera3D = Camera3D.new()
		get_root().add_child(cam)
		if _vers.is_finite() and _main.relief != null:
			_main.skieur.global_position = Vector3(_vers.x, _main.relief.hauteur_sol(_vers.x, _vers.y) + 1.0, _vers.y)
		var p: Vector3 = _main.skieur.global_position
		cam.far = 250000.0
		cam.global_position = p + Vector3(_haut * 0.8, _haut, _haut * 0.8)
		cam.look_at(p)
		cam.make_current()
	if _cabine != "":
		_suivre_cabine()
		return
	if _nez != "" and not _camera.is_finite() and _main.remontees != null:
		# (--nez : la caméra libre part du nez de la gare, repositionnée exactement une fois la ligne prête)
		for e in _main.remontees.lignes:
			if String(e[0].name) == _attendre_ligne:
				var lgn: Node3D = e[0]
				var dn: float = 0.0 if _nez == "aval" else float(lgn.longueur_h())
				var pn: Vector3 = lgn.to_global(Vector3(0.0, 0.0, -dn))
				var pc: Vector3 = lgn.to_global(Vector3(_nez_cam.x, 0.0, -dn))
				_camera = Vector3(pc.x, 2.0, pc.z)
				_vise = Vector3(pn.x, 2.0, pn.z)
				break
	if _camera.is_finite() and _vise.is_finite():
		# caméra libre : le skieur est posé derrière elle (le décor se charge autour de lui), capture quand les trains
		# et les édifices de la station sont posés
		if _pose == 0 and _main.relief != null:
			var recul: Vector3 = Vector3(_camera.x - _vise.x, 0.0, _camera.z - _vise.z).normalized() * 25.0
			_main.skieur.global_position = Vector3(_camera.x + recul.x, _main.relief.hauteur_sol(_camera.x + recul.x, _camera.z + recul.z) + 1.0, _camera.z + recul.z)
			var cam3: Camera3D = Camera3D.new()
			get_root().add_child(cam3)
			cam3.far = 250000.0
			cam3.look_at_from_position(Vector3(_camera.x, _sol_cam(_camera.x, _camera.z) + _camera.y, _camera.z),
				Vector3(_vise.x, _sol_cam(_vise.x, _vise.z) + _vise.y, _vise.z))
			cam3.make_current()
			_cam_forcee = cam3
			_pose = 1
		# (--attendre-ligne : le skieur est REPOSÉ sous le point visé toutes les 30 images, comme en --cabine — posé une
		# seule fois, le scénario le ramenait au départ et la ligne lointaine ne se construisait jamais : pc23b à e)
		if _attendre_ligne != "" and _pose == 1 and _f % 30 == 0 and _main.relief != null:
			_main.skieur.global_position = Vector3(_vise.x, _main.relief.hauteur_sol(_vise.x, _vise.z) + 1.0, _vise.z)
		if _pose == 1 and _annexes_pretes() and not _voile_pose() and _ligne_prete():
			_pose = _f + _images
			if _batterie != "":
				_viser_batterie()
			if _nez != "":
				_viser_nez()
		if _pose > 1 and _f >= _pose:
			var fichier: String = _sortie if _n_vue == 0 else "%s_%d.png" % [_sortie.get_basename(), _n_vue + 1]
			get_root().get_texture().get_image().save_png(fichier)
			print("CAPTURE ", fichier)
			if _n_vue == 0:
				for l in get_root().find_children("*", "DirectionalLight3D", true, false):
					var dl: DirectionalLight3D = l
					print("LUMIERE ", dl.name, " vers ", -dl.global_basis.z, " énergie ", dl.light_energy, " visible ", dl.is_visible_in_tree(),
						" ombres ", dl.shadow_enabled, " portée ", dl.directional_shadow_max_distance, " masque ", dl.light_cull_mask)
			if _n_vue >= _suite.size():
				quit(0)
				return
			# vue suivante : le skieur derrière la caméra (le décor se charge autour de lui), puis la même attente, plus longue
			var cv: Array = _suite[_n_vue]
			_n_vue += 1
			var c0: Vector3 = cv[0]
			var v0: Vector3 = cv[1]
			var rc: Vector3 = Vector3(c0.x - v0.x, 0.0, c0.z - v0.z).normalized() * 25.0
			_main.skieur.global_position = Vector3(c0.x + rc.x, _main.relief.hauteur_sol(c0.x + rc.x, c0.z + rc.z) + 1.0, c0.z + rc.z)
			get_root().get_camera_3d().look_at_from_position(Vector3(c0.x, _sol_cam(c0.x, c0.z) + c0.y, c0.z),
				Vector3(v0.x, _sol_cam(v0.x, v0.z) + v0.y, v0.z))
			_pose = _f + _images * 3
		return
	if _rame >= 0 or _rame_pres.is_finite():
		_vue_rame_tick()
		return
	if _f == _entre + _images:
		get_root().get_texture().get_image().save_png(_sortie)
		print("CAPTURE ", _sortie)
		quit(0)


## L'écran d'attente de la porte est-il encore posé ? (une capture prise sous lui ne montre que lui)
## --attendre-ligne : la ligne nommée est construite (elle ne se construit qu'à l'approche du skieur, posé derrière la
## caméra ; une longue ligne peut demander plusieurs minutes) ; « LIGNE attente » toutes les 600 images, abandon à 12 000.
func _ligne_prete() -> bool:
	if _attendre_ligne == "":
		return true
	# (plusieurs nœuds du même nom : la vue lointaine n'est jamais « prête », on regarde aussi la ligne construite)
	if _f % 60 == 0:
		_lg_attendue = null
		# (la construite d'abord : prête, sinon celle qui a le plus de véhicules — pc23d : on gardait la vue lointaine)
		for c in get_root().find_children(_attendre_ligne, "", true, false):
			if _lg_attendue == null or (bool(c.get("pret")) and not bool(_lg_attendue.get("pret"))) \
					or (not bool(_lg_attendue.get("pret")) and _n_vehicules(c) > _n_vehicules(_lg_attendue)):
				_lg_attendue = c
	# (une ligne pulsée garnie de ses trains ne passe pas toujours « prête » : pc23c/pc24c du 10/12. Ses véhicules
	# posés, on lui laisse 600 images pour finir câbles et gares.)
	var ok: bool = _lg_attendue != null and is_instance_valid(_lg_attendue) and bool(_lg_attendue.get("pret"))
	if not ok and _n_vehicules(_lg_attendue) > 0:
		if _ligne_vue < 0:
			_ligne_vue = _f
			print("LIGNE véhicules posés image %d (pas encore « prête »)" % _f)
		ok = _f > _ligne_vue + 600
	if not ok and _f % 600 == 0:
		print("LIGNE attente image %d : %s" % [_f, "trouvée, pas prête" if _lg_attendue != null else "pas encore créée"])
	if not ok and _f > 12000:
		print("LIGNE ÉCHEC : %s pas construite" % _attendre_ligne)
		quit(1)
	if ok and not _fiche_dite and _lg_attendue is LigneRemontee:
		# (la fiche du pupitre de cette ligne, telle que le joueur la lit : contrôle des fiches des stations)
		_fiche_dite = true
		print("FICHE %s : %s" % [_attendre_ligne, FichesRemontees.texte(_lg_attendue).replace("\n", " | ")])
	return ok


## --batterie : caméra posée près de la batterie de galets du nez de gare demandé de la ligne attendue (nœud
## « BatterieAmont » / « BatterieAval », LigneRemontee._batterie_gare), dans son repère ; sa place et son cap imprimés.
func _viser_batterie() -> void:
	var nom: String = "BatterieAmont" if _batterie == "amont" else "BatterieAval"
	var b: Node3D = null
	if _lg_attendue != null and is_instance_valid(_lg_attendue):
		b = _lg_attendue.find_child(nom, true, false) as Node3D
	if b == null:
		print("BATTERIE absente : ", nom)
		return
	var loc: Vector3 = _batterie_cam if _batterie_cam.is_finite() else Vector3(7.0, 3.0, 12.0 if _batterie == "amont" else -12.0)
	# (repère : origine au pied, au sol ; caméra et visée comptées depuis la hauteur du câble sur la batterie)
	var hc: float = float(b.call("hauteur_cable")) if b.has_method("hauteur_cable") else 4.0
	var cible: Vector3 = b.global_transform * Vector3(0.0, hc, 0.0)
	var cam: Camera3D = get_root().get_camera_3d()
	cam.look_at_from_position(b.global_transform * (loc + Vector3(0.0, hc, 0.0)), cible)
	print("BATTERIE %s : position %s, cap %.2f°" % [nom, b.global_position, rad_to_deg(b.rotation.y)])


## --nez : caméra posée au nez de gare demandé de la ligne attendue, dans le repère de la ligne.
func _viser_nez() -> void:
	if _lg_attendue == null or not is_instance_valid(_lg_attendue):
		print("NEZ : ligne absente")
		return
	var lg: Node3D = _lg_attendue
	var aval: bool = _nez == "aval"
	var dn: float = 0.0 if aval else float(lg.longueur_h())
	var sg: float = 1.0 if aval else -1.0
	var yg: float = float(lg.y_cable(dn, true))
	var cam_l: Vector3 = Vector3(_nez_cam.x, yg + _nez_cam.y, -(dn + sg * _nez_cam.z))
	var dv: float = dn + sg * _nez_vise
	var vise_l: Vector3 = Vector3(0.0, float(lg.y_cable(dv, true)), -dv)
	var cam: Camera3D = get_root().get_camera_3d()
	cam.look_at_from_position(lg.to_global(cam_l), lg.to_global(vise_l))
	print("NEZ %s %s : caméra %s" % [lg.name, _nez, lg.to_global(cam_l)])


var _lg_attendue: Node = null
var _cam_forcee: Camera3D = null
var _cabine_choisie: bool = false
var _nv_prec: int = -1
var _nv_depuis: int = 0
var _ligne_vue: int = -1


## Trains et édifices posés. Une station sans annexe trains.json ni edifices.json (les 3 Vallées) n'a jamais ces
## nœuds : la porte ne les crée pas (gb/gb2/gb3_*_saulire du 17/12 attendaient « Trains » une heure, code 124). Ils
## sont créés au plus une seconde après relief et domaine prêts : sans eux 180 images plus tard, on ne les attend plus.
func _annexes_pretes() -> bool:
	var dc: Node = _main.get("decor") as Node if _main.get("decor") is Node else null
	if DecorPC.disponible() and (dc == null or not bool(dc.get("pret"))) and _f < _entre + 30000:
		if _vite:
			root.disable_3d = true
			if dc != null:
				dc.set("tranche_ms", 1500)
		return false          # (bâtiments et routes encore en pose : la première vue sortait sans murs)
	if _vite:
		root.disable_3d = false
	var tr: Node = _main.get_node_or_null("Trains")
	var ed: Node = _main.get_node_or_null("Edifices")
	if tr == null and ed == null:
		var r: Variant = _main.get("relief")
		var d: Variant = _main.get("domaine")
		if r == null or d == null or not bool(r.get("pret")) or not bool(d.get("pret")):
			return false
		if _sans_annexes < 0:
			_sans_annexes = _f
			print("ATTENTE image %d : relief et domaine prêts, pas (encore) de trains ni d'édifices" % _f)
		return _f > _sans_annexes + 180
	return (tr == null or bool(tr.get("pret"))) and (ed == null or bool(ed.get("pret")))


## --rame / --rame-pres : caméra sur, devant ou dans la rame, recalée à chaque image (elle roule) ; capture quand le
## chargement est fini (écran d'attente retiré, trains et édifices posés), puis --images images (défaut 8). Avant le
## 17/12 : capture 4 ou 8 images après « trains prêts », sous l'écran de chargement (t51/t52_*_tmb), --images ignoré.
func _vue_rame_tick() -> void:
	var trains: Node = _main.get_node_or_null("Trains")
	if _f > _entre + 30000:
		print("RAME ÉCHEC : pas de rame %s" % (str(_rame) if _rame >= 0 else "près de " + str(_rame_pres)))
		quit(1)
		return
	if trains == null or not trains.pret or (trains.rames as Array).is_empty():
		return
	if _rame_pres.is_finite() and _pose <= 1:
		# la plus proche (à plat) ; avec D, seulement une rame arrêtée à moins de D m
		var meilleure: int = -1
		var dm: float = INF
		for k in range((trains.rames as Array).size()):
			var e: Dictionary = trains.rames[k]["etat"]
			if e.is_empty():
				continue
			var q: Vector3 = trains.point_voie(trains.rames[k]["ligne"], float(e["s"]), e["evite"])
			var dk: float = Vector2(q.x - _rame_pres.x, q.z - _rame_pres.y).length()
			if is_finite(_rame_pres.z) and (dk > _rame_pres.z or absf(float(e["v"])) > 0.05):
				continue
			if dk < dm:
				dm = dk
				meilleure = k
		if meilleure < 0:
			if _f % 600 == 0:
				print("RAME attente image %d : aucune rame arrêtée à moins de %.0f m" % [_f, _rame_pres.z])
			return
		if meilleure != _rame:
			print("RAME %d choisie, à %.0f m de %.0f,%.0f" % [meilleure, dm, _rame_pres.x, _rame_pres.y])
		_rame = meilleure
	if _rame >= (trains.rames as Array).size() or (trains.rames[_rame]["etat"] as Dictionary).is_empty():
		return
	# (une rame à plus de PORTEE_RAME de la caméra n'est pas posée : son nœud garde une place périmée — t53 du 17/12,
	# skieur et caméra posés loin d'elle. Sa place vient donc de l'horaire, la voie au point s.)
	var r: Dictionary = trains.rames[_rame]
	var centre: Vector3 = trains.point_voie(r["ligne"], float(r["etat"]["s"]), r["etat"]["evite"])
	var v: Node3D = r["voitures"][0]["noeud"]
	if _cam_rame == null:
		_cam_rame = Camera3D.new()
		get_root().add_child(_cam_rame)
		_cam_rame.far = 250000.0
		# (la caméra du skieur reprend la main dans les _process : remise avant chaque dessin, cf. _initialize)
		_cam_forcee = _cam_rame
		trains.set("vue_banc", _cam_rame)
	# le skieur haut au-dessus de la rame (le décor se charge autour de lui, hors champ), reposé toutes les 30 images
	if _pose == 0 or _f % 30 == 0:
		_main.skieur.global_position = centre + Vector3(0.0, 300.0, 0.0)
		_pose = maxi(_pose, 1)
	var c: Camera3D = _cam_rame
	if not bool(r.get("vue", false)) or v.global_position.distance_to(centre) > 50.0:
		c.look_at_from_position(centre + Vector3(20.0, 15.0, 20.0), centre)
		return
	var vx: Transform3D = v.global_transform
	var b: Basis = vx.basis
	if _vue_rame_mode == "nez":
		var l_r: Dictionary = trains.rames[_rame]["ligne"]
		var z_nez: float = float(l_r["cotes"]["milieu"]) - float(l_r["desc"]["longueur_caisse"])
		c.global_position = vx * Vector3(1.2, 3.0, z_nez - 7.0)
		c.look_at(vx * Vector3(0.0, 2.9, z_nez), b.y)
	elif _vue_rame_mode == "dedans":
		var xe: Transform3D = trains.rames[_rame]["voitures"][0]["ecrans"][0]
		c.near = 0.05
		c.global_position = vx * (xe * Vector3(0.25, -0.55, 2.0))
		c.look_at(vx * xe.origin, b.y)
	else:
		c.global_position = v.global_position + b.x * _recul * 0.75 - b.z * _recul * 0.65 + Vector3(0.0, _recul * 0.30, 0.0)
		c.look_at(v.global_position + Vector3(0.0, 1.8, 0.0) + b.z * 6.0)
	if _pose == 1 and _annexes_pretes() and not _voile_pose():
		_pose = _f + (_images if _images_donne else 8)
	if _pose == 1 and _f % 600 == 0:
		print("RAME attente image %d : écran de chargement %s, rame %d posée à %s" % [_f, "posé" if _voile_pose() else "retiré", _rame, str(v.global_position)])
	if _pose > 1 and _f >= _pose:
		get_root().get_texture().get_image().save_png(_sortie)
		print("CAPTURE ", _sortie, " rame %d à l'abscisse " % _rame, trains.rames[_rame]["etat"]["s"])
		quit(0)


func _voile_pose() -> bool:
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).layer == 120:
			return true
	return false


static func _n_vehicules(l: Variant) -> int:
	if l == null or not is_instance_valid(l) or not ("_vehicules" in (l as Object)):
		return -1
	return ((l as Object).get("_vehicules") as Array).size()


## --cabine : caméra à 9 m du véhicule, de trois quarts et un peu au-dessus, recalée à chaque image (il roule) ;
## le skieur est posé au sol sous elle (le décor se charge autour de lui). Capture _images images après la pose.
func _suivre_cabine() -> void:
	# lignes construites à l'approche du skieur seulement : tant que la cabine n'est pas là, il attend en
	# --camera=X,_,Z (près de la ligne)
	if _pose == 0 and _camera.is_finite() and _main.relief != null and _f % 30 == 0:
		_main.skieur.global_position = Vector3(_camera.x, _main.relief.hauteur_sol(_camera.x, _camera.z) + 1.0, _camera.z)
	# (cherchée toutes les 60 images seulement — find_child sur tout l'arbre coûtait 2 s par image — et de nouveau si
	# le nœud gardé a été libéré : la ligne lointaine est remplacée par la ligne construite)
	# (plusieurs nœuds peuvent porter le nom de la ligne — vue lointaine sans véhicules, ligne construite — : tant que le
	# nœud gardé n'a aucun véhicule, on reprend celui qui en a le plus ; pc27 du 10/12 restait sur le mauvais)
	var n0: int = _n_vehicules(_ligne_cabine)
	if n0 <= 0 and _f % 60 == 0:
		for c in get_root().find_children(_cabine, "", true, false):
			if _n_vehicules(c) > n0 or _ligne_cabine == null or not is_instance_valid(_ligne_cabine):
				_ligne_cabine = c
				n0 = _n_vehicules(c)
	var l: Node = _ligne_cabine if _ligne_cabine != null and is_instance_valid(_ligne_cabine) else null
	var n_v: int = _n_vehicules(l)
	if _f % 600 == 0:
		print("CABINE attente image %d : ligne %s, %d véhicules" % [_f, "trouvée" if l != null else "absente", n_v])
	if _f > _entre + (40000 if _cabine_quai else 6000) and _pose <= 1:
		print("CABINE ÉCHEC : véhicule %d de %s introuvable (%d véhicules)" % [_cabine_n, _cabine, n_v])
		quit(1)
		return
	if n_v <= _cabine_n:
		return
	# (les véhicules se posent un par un, train après train depuis la gare : on choisit une fois leur nombre stable
	# depuis 300 images — pc28/pc29 du 10/12 : choix fait au premier véhicule, encore hors de l'arbre)
	if n_v != _nv_prec:
		_nv_prec = n_v
		_nv_depuis = _f
	if _pose == 0 and _f < _nv_depuis + 300:
		return
	# (pc27b-d du 10/12 : le véhicule 2 du Panoramic était en gare, invisible, et la vue montrait une autre cabine :
	# on prend le premier véhicule visible EN LIGNE à partir du rang demandé)
	if _pose == 0 and not _cabine_choisie and _cabine_milieu:
		var a0: Vector3 = (l as Node3D).global_transform.origin
		var a1: Vector3 = (l as Node3D).global_transform * Vector3(0, 0, -float(l.call("longueur_h")))
		var meilleur: float = -1.0
		for k in range(n_v):
			var vk: Node3D = l._vehicules[k][0]
			if not vk.is_inside_tree():
				continue
			var q: Vector3 = vk.global_position
			var dm: float = minf(Vector2(q.x - a0.x, q.z - a0.z).length(), Vector2(q.x - a1.x, q.z - a1.z).length())
			if dm > meilleur:
				meilleur = dm
				_cabine_n = k
		print("CABINE milieu : véhicule %d, à %d m de la gare la plus proche" % [_cabine_n, int(meilleur)])
		_cabine_choisie = true
	if _pose == 0 and not _cabine_choisie:
		for k in range(n_v):
			var kk: int = (_cabine_n + k) % n_v
			var vk: Node3D = l._vehicules[kk][0]
			var zk: Array = l.call("zone", float(l._vehicules[kk][1])) if l.has_method("zone") else ["?"]
			if vk.is_inside_tree() and vk.is_visible_in_tree() and String(zk[0]) == "ligne":
				if kk != _cabine_n:
					print("CABINE véhicule %d pris à la place du %d (en ligne, visible)" % [kk, _cabine_n])
				_cabine_n = kk
				break
		_cabine_choisie = true
	var v: Node3D = l._vehicules[_cabine_n][0]
	if not v.is_inside_tree():
		return
	var p: Vector3 = v.global_position
	var b: Basis = v.global_basis
	var cp: Vector3 = p + (b.x.normalized() * 7.0 + b.z.normalized() * 5.0) * (_recul_cabine / 8.6) + Vector3(0, 1.5, 0)
	if _profil:
		cp = p + b.x.normalized() * _recul_cabine + Vector3(0, -1.0, 0)
	if _pose == 0:
		# (ce qu'on photographie : pc27b du 10/12 montrait une cabine claire là où la ligne porte une livrée sombre)
		var cs: Node = v.find_child("Caisse", true, false)
		print("CABINE suivie : %s, ligne %s (%s), famille %s, teinte « %s », sans_tige %s, caisse %s, %d m de haut, visible %s" % [
			v.get_path(), l.name, l.get_class(), str(v.get("famille")), str(v.get("teinte")), str(v.get("sans_tige")),
			str((cs as Node3D).scale) if cs is Node3D else "absente", int(p.y), str(v.is_visible_in_tree())])
		_main.skieur.global_position = Vector3(cp.x, _main.relief.hauteur_sol(cp.x, cp.z) + 1.0, cp.z)
		_cam_cabine = Camera3D.new()
		get_root().add_child(_cam_cabine)
		_cam_cabine.far = 250000.0
		_cam_forcee = _cam_cabine
		_pose = 1
	# (--a-quai : va-et-vient, on attend que le véhicule suivi soit à quai, portes ouvertes)
	var a_quai: bool = not _cabine_quai or not l.has_method("zone_vehicule") or String(l.call("zone_vehicule", _cabine_n)) != "ligne"
	if a_quai and _cabine_quai and _portes_ouvertes and l.has_method("arrivee_cabine"):
		a_quai = not (l.call("arrivee_cabine", _cabine_n) as Array).is_empty()
	# (--portes-ouvertes : le véhicule peut aller jusqu'à l'autre gare ; le skieur le suit, le décor se charge autour)
	if _portes_ouvertes and _pose == 1 and _f % 30 == 0:
		_main.skieur.global_position = Vector3(cp.x, _main.relief.hauteur_sol(cp.x, cp.z) + 1.0, cp.z)
	if _pose == 1 and _annexes_pretes() and not _voile_pose() and a_quai:
		_pose = _f + _images
		if _cabine_quai:
			print("CABINE à quai : %s, image %d" % [String(l.call("zone_vehicule", _cabine_n)) if l.has_method("zone_vehicule") else "?", _f])
	_cam_cabine.make_current()       # (la caméra du skieur se reprend la main en chemin)
	_cam_cabine.look_at_from_position(cp + Vector3(0, _cabine_dy, 0), p + Vector3(0, -1.0 + _cabine_dy, 0))
	if _pose > 1 and _f >= _pose:
		get_root().get_texture().get_image().save_png(_sortie)
		print("CAPTURE ", _sortie)
		quit(0)
