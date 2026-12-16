## Capture d'écran du jeu à l'arrivée à ski, pour voir le rendu sur une machine sans carte graphique (lent).
##   xvfb-run -a godot --rendering-driver opengl3 --path moteur -s cimes/banc_capture.gd -- SORTIE.png \
##       --mode=normal --depart=domaine --heure-jeu=2026-02-15T11:00 [--station=X.cimes] [--cap=DEGRÉS] [--haut=M] [--images=N]
##       [--rame=N [--recul=M] --trains-d-un-coup]   la rame N des trains de la station, vue de trois quarts
##       [--rame=N --vue-rame=nez|dedans]   devant le nez de sa première caisse (girouette), ou dedans, face à
##       l'écran d'information voyageurs de la cloison de cabine
##       [--camera=X,H,Z --vise=X,H,Z]   caméra libre en un point du monde (H : hauteur au-dessus du sol affiché)
##       [--attendre-ligne=CLÉ]   (caméra libre) capture seulement quand cette remontée est construite
##       [--cabine=LIGNE[:N|:milieu] --camera=X,0,Z [--recul=D]]   le véhicule N (défaut 1 ; « milieu » : le plus loin
##       des deux gares) de LIGNE suivi à D m (défaut 8,6) ; le skieur attend en X,Z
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
var _vue_rame: int = 0
var _vue_rame_mode: String = ""   # (--vue-rame=nez|dedans)
var _camera: Vector3 = Vector3.INF
var _vise: Vector3 = Vector3.INF
var _pose: int = 0
var _attendre_ligne: String = ""   # (--attendre-ligne=CLÉ : caméra libre, capture seulement une fois cette ligne construite)
var _suite: Array = []         # vues suivantes de la même séance : [caméra, visée] (--suite=x,h,z,x,h,z;…)
var _n_vue: int = 0
var _t_image: int = 0          # (--prof : systèmes chronométrés des images de plus de 5 s)
var _prof: bool = false
var _cabine: String = ""       # (--cabine=LIGNE[:N])
var _cabine_n: int = 1
var _cabine_milieu: bool = false   # (--cabine=LIGNE:milieu : le véhicule le plus loin des deux gares)
var _recul_cabine: float = 8.6    # (--recul=D en --cabine : distance de la caméra au véhicule suivi, m)
var _cam_cabine: Camera3D = null
var _ligne_cabine: Node = null
var _images: int = 40          # images attendues après l'entrée (rendu logiciel : jusqu'à plusieurs minutes l'image)


func _initialize() -> void:
	# (la caméra du skieur se reprend la main APRÈS ce script, dans le _process des nœuds : pc27b/pc27c du 10/12 ont
	# photographié la vue du skieur. On remet la nôtre juste avant chaque dessin.)
	RenderingServer.frame_pre_draw.connect(func() -> void:
		if _cam_forcee != null and is_instance_valid(_cam_forcee) and not _cam_forcee.current:
			_cam_forcee.make_current())
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_sortie = a
		elif a.begins_with("--cap="):
			_cap = deg_to_rad(float(a.trim_prefix("--cap=")))
		elif a.begins_with("--images="):
			_images = maxi(int(a.trim_prefix("--images=")), 3)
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
		elif a.begins_with("--cabine="):
			var qc: PackedStringArray = a.trim_prefix("--cabine=").split(":")
			_cabine = qc[0]
			if qc.size() > 1:
				_cabine_milieu = qc[1] == "milieu"
				_cabine_n = 0 if _cabine_milieu else int(qc[1])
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


func _tick() -> void:
	_f += 1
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
	if _camera.is_finite() and _vise.is_finite():
		# caméra libre : le skieur est posé derrière elle (le décor se charge autour de lui), capture quand les trains
		# et les édifices de la station sont posés
		if _pose == 0 and _main.relief != null:
			var recul: Vector3 = Vector3(_camera.x - _vise.x, 0.0, _camera.z - _vise.z).normalized() * 25.0
			_main.skieur.global_position = Vector3(_camera.x + recul.x, _main.relief.hauteur_sol(_camera.x + recul.x, _camera.z + recul.z) + 1.0, _camera.z + recul.z)
			var cam3: Camera3D = Camera3D.new()
			get_root().add_child(cam3)
			cam3.far = 250000.0
			cam3.look_at_from_position(Vector3(_camera.x, _main.relief.hauteur_sol(_camera.x, _camera.z) + _camera.y, _camera.z),
				Vector3(_vise.x, _main.relief.hauteur_sol(_vise.x, _vise.z) + _vise.y, _vise.z))
			cam3.make_current()
			_cam_forcee = cam3
			_pose = 1
		# (--attendre-ligne : le skieur est REPOSÉ sous le point visé toutes les 30 images, comme en --cabine — posé une
		# seule fois, le scénario le ramenait au départ et la ligne lointaine ne se construisait jamais : pc23b à e)
		if _attendre_ligne != "" and _pose == 1 and _f % 30 == 0 and _main.relief != null:
			_main.skieur.global_position = Vector3(_vise.x, _main.relief.hauteur_sol(_vise.x, _vise.z) + 1.0, _vise.z)
		var tr: Node = _main.get_node_or_null("Trains")
		var ed: Node = _main.get_node_or_null("Edifices")
		if _pose == 1 and tr != null and tr.pret and ed != null and ed.pret and not _voile_pose() and _ligne_prete():
			_pose = _f + _images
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
			get_root().get_camera_3d().look_at_from_position(Vector3(c0.x, _main.relief.hauteur_sol(c0.x, c0.z) + c0.y, c0.z),
				Vector3(v0.x, _main.relief.hauteur_sol(v0.x, v0.z) + v0.y, v0.z))
			_pose = _f + _images * 3
		return
	if _rame >= 0:
		# la rame demandée : caméra posée à côté d'elle dès que les trains sont prêts, capture trois images après
		var trains: Node = _main.get_node_or_null("Trains")
		if trains == null or not trains.pret or trains.rames.size() <= _rame or (trains.rames[_rame]["etat"] as Dictionary).is_empty():
			return
		var v: Node3D = trains.rames[_rame]["voitures"][0]["noeud"]
		if _vue_rame == 0:
			var cam2: Camera3D = Camera3D.new()
			get_root().add_child(cam2)
			cam2.far = 250000.0
			cam2.make_current()
			_main.skieur.global_position = v.global_position + Vector3(0.0, 300.0, 0.0)
			set_meta("cam_rame", cam2)
		var c: Camera3D = get_meta("cam_rame")
		var b: Basis = v.global_transform.basis
		c.global_position = v.global_position + b.x * _recul * 0.75 - b.z * _recul * 0.65 + Vector3(0.0, _recul * 0.30, 0.0)
		c.look_at(v.global_position + Vector3(0.0, 1.8, 0.0) + b.z * 6.0)
		var vx: Transform3D = v.global_transform
		if _vue_rame_mode != "":
			_cam_forcee = c
			trains.set("vue_banc", c)
		if _vue_rame_mode == "nez":
			var l_r: Dictionary = trains.rames[_rame]["ligne"]
			var z_nez: float = float(l_r["cotes"]["milieu"]) - float(l_r["desc"]["longueur_caisse"])
			c.global_position = vx * Vector3(1.2, 3.0, z_nez - 7.0)
			c.look_at(vx * Vector3(0.0, 2.9, z_nez), vx.basis.y)
		elif _vue_rame_mode == "dedans":
			var xe: Transform3D = trains.rames[_rame]["voitures"][0]["ecrans"][0]
			c.near = 0.05
			c.global_position = vx * (xe * Vector3(0.25, -0.55, 2.0))
			c.look_at(vx * xe.origin, vx.basis.y)
		_vue_rame += 1
		if _vue_rame >= (8 if _vue_rame_mode != "" else 4):
			get_root().get_texture().get_image().save_png(_sortie)
			print("CAPTURE ", _sortie, " rame à l'abscisse ", trains.rames[_rame]["etat"]["s"])
			quit(0)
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
	return ok


var _lg_attendue: Node = null
var _cam_forcee: Camera3D = null
var _cabine_choisie: bool = false
var _nv_prec: int = -1
var _nv_depuis: int = 0
var _ligne_vue: int = -1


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
	if _f > _entre + 6000 and _pose <= 1:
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
	var tr: Node = _main.get_node_or_null("Trains")
	var ed: Node = _main.get_node_or_null("Edifices")
	if _pose == 1 and tr != null and tr.pret and ed != null and ed.pret and not _voile_pose():
		_pose = _f + _images
	_cam_cabine.make_current()       # (la caméra du skieur se reprend la main en chemin)
	_cam_cabine.look_at_from_position(cp, p + Vector3(0, -1.0, 0))
	if _pose > 1 and _f >= _pose:
		get_root().get_texture().get_image().save_png(_sortie)
		print("CAPTURE ", _sortie)
		quit(0)
