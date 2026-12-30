## Dameuses garées au pied des groupes de remontées (dameuses.json, outils/placer_dameuses.py) : pour chaque place (ou une
## sur `--pas=`), le jeu est mené sur place, gares construites : la dameuse est là, rien ne la touche (corps du décor, arbres,
## bâtiments, autre dameuse), hors de l'axe des pistes, pente du sol. Une sur `--conduire=` : montée à bord et départ. Puis le
## soir (celle du lieu part rejoindre sa piste) et le matin (elle revient se garer), sans saut ni disparition. Coût mesuré.
##   --vues=0,9,26 (rendu requis, avec --capture) : pour ces places seulement, une vue de haut (gare, couloir de la file et
##     dameuse) et une vue à hauteur de skieur ; puis coût du dessin, toutes les dameuses visibles et cachées
##   --dameuses=fichier.json : places d'essai, sans refaire le paquet ; --capture=BASE : deux images (rendu requis)
##   godot --headless --fixed-fps 60 --path moteur -s res://cimes/banc_dameuses_groupes.gd -- --station=X.cimes
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t: int = 0
var _etape: int = 0
var _k: int = 0
var _pas: int = 1
var _conduire: int = 8
var _fichier: String = ""
var _capture: String = ""
var _ok: bool = true
var _pil: DameusePilote = null
var _touche: Array = []
var _absentes: Array = []
var _piste: Array = []
var _pente_max: float = 0.0
var _vues: int = 0
var _montees: int = 0
var _ratees: Array = []
var _g: Dictionary = {}
var _p0: Vector3 = Vector3.ZERO
var _n_caps: int = 0
var _e: Dictionary = {}
var _k_soir: int = -1
var _saut: float = 0.0
var _partie: bool = false
var _t_revenue: int = -1
var _au_travail: bool = false
var _perdue: bool = false
var _t_maj: int = 0
var _vues_k: Array = []
var _cam: Camera3D = null


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pas="):
			_pas = maxi(1, int(a.trim_prefix("--pas=")))
		elif a.begins_with("--conduire="):
			_conduire = maxi(1, int(a.trim_prefix("--conduire=")))
		elif a.begins_with("--dameuses="):
			_fichier = a.trim_prefix("--dameuses=")
		elif a.begins_with("--vues="):
			_vues_k = Array(a.trim_prefix("--vues=").split(",")).map(func(x: String) -> int: return int(x))
		elif a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(nom: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ÉCHEC]", nom, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	HeureJeu.revenir_reelle(false)
	print("BANC_DAMEUSES_GROUPES " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


func _aller(n: int) -> void:
	_etape = n
	_t = _f


## Une image, la caméra du skieur tournée vers p.
func _image(nom: String) -> void:
	if _capture == "" or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_capture).get_base_dir())
	get_root().get_texture().get_image().save_png(ProjectSettings.globalize_path(_capture) + "_" + nom + ".png")


## Le skieur déplacé d'un coup : sans balayage, sinon le jeu le ramène d'où il vient (dix places « vides » sur 27 le 30/12/2026).
func _poser(q: Vector3) -> void:
	_main.skieur.velocity = Vector3.ZERO
	_main.skieur._poser_sans_balayage(q)
	_main.skieur.dernier_sol = q


## Le skieur à 14 m de la place, tourné vers elle.
func _mener(k: int) -> void:
	var p: Vector3 = _pil.place(k)
	var yaw: float = float(_pil._places[k][1])
	var q: Vector3 = p + Basis(Vector3.UP, yaw) * Vector3(-11.0, 0.0, 9.0)
	q.y = _main.relief.hauteur_sol(q.x, q.z) + 0.3
	var sk: SkieurJoueur = _main.skieur
	_poser(q)
	sk.cam_yaw = atan2(-(p.x - q.x), -(p.z - q.z))


func _garee(k: int) -> Dictionary:
	for g in (_main.dameuses as Dameuses).garees:
		if int(g.get("garee", -1)) == k:
			return g
	return {}


func _axe(p: Vector3) -> float:
	var dm: Dameuses = _main.dameuses
	var d: float = INF
	for i in range(dm._axes.size()):
		var a: PackedVector2Array = dm._axes[i]
		for j in range(a.size() - 1):
			d = minf(d, Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), a[j], a[j + 1]).distance_to(Vector2(p.x, p.z)))
	return d


func _tick() -> void:
	_f += 1
	if _f > 60 * 4500:
		_verif("délai", false)
		_fin()
		return
	var relief: Variant = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	var dm: Dameuses = _main.dameuses
	# (sol pas encore construit là où on l'envoie : après 2,5 s de chute, le jeu le ramène au dernier sol sûr)
	if _etape in [2, 6] and (_f - _t) % 30 == 29 and _main.skieur.global_position.distance_to(_pil.place(_k)) > 40.0:
		_mener(_k)
	match _etape:
		0:
			if _fichier != "":
				var o: PackedByteArray = FileAccess.get_file_as_bytes(_fichier if _fichier.is_absolute_path() or _fichier.begins_with("res://") else ProjectSettings.globalize_path("res://").path_join(_fichier))
				_verif("places d'essai lues", not o.is_empty(), _fichier)
				if DonneesStation.fichiers == null:
					DonneesStation.fichiers = {}
				DonneesStation.fichiers["dameuses.json"] = o
			HeureJeu.regler(2026, 2, 15, 11, 0, 1.0, false)
			_main.basculer_skieur()
			_aller(1)
		1:
			if _main.remontees == null or not _main.remontees.pret or not _main.mode_skieur or _f - _t < 120:
				return
			_pil = _main.dameuse_pilote
			if (_pil == null or not _pil._places_faites or _pil._silhouettes.is_empty()) and _f - _t < 3600:
				return
			_verif("places de la station", _pil != null and _pil.n_places() > 0, "%d" % (_pil.n_places() if _pil != null else 0))
			if _pil == null or _pil.n_places() == 0:
				_fin()
				return
			if is_instance_valid(_main._chargement) and _f - _t < 20000:       # (vues : pas l'écran de chargement)
				return
			_memoire()
			if not _vues_k.is_empty():
				_cam = Camera3D.new()
				_cam.fov = 60.0
				_cam.far = 20000.0
				_main.add_child(_cam)
				_k = _vues_k.pop_front()
				_mener(_k)
				_aller(6)
				return
			_mener(0)
			_aller(2)
		6:
			_voir(dm)
		2:
			# (gares et décor du lieu construits : 5 s de jeu, davantage tant que des lignes proches se construisent)
			if _f - _t < 300:
				return
			_g = _garee(_k)
			if _g.is_empty() and _f - _t < 1800:
				return
			_vues += 1
			if _g.is_empty():
				_absentes.append(_k)
				var cm: Camera3D = get_root().get_camera_3d()
				print("ABSENTE %d : skieur à %.0f m, vue à %.0f m (%s), pause %s, %d garées, places faites %s, prête %s" % [_k,
					_main.skieur.global_position.distance_to(_pil.place(_k)), cm.global_position.distance_to(_pil.place(_k)) if cm != null else -1.0,
					cm.get_path() if cm != null else "aucune", paused, dm.garees.size(), _pil._places_faites, dm._prete])
				_suivante()
				return
			_examiner()
			if (_vues - 1) % _conduire != 0:
				_suivante()
				return
			if _n_caps < 2:
				_n_caps += 1
				_image("place%d" % _k)
			var n: Node3D = _g["noeud"]
			var q: Vector3 = n.global_transform * Vector3(-3.6, 0.0, -1.0)
			q.y = relief.hauteur_sol(q.x, q.z) + 0.05
			_poser(q)
			_aller(3)
		3:
			if _f - _t == 20:
				_main.agir()
				_p0 = (_g["noeud"] as Node3D).global_position
				if not _pil.a_bord:
					_ratees.append("%d : montée refusée" % _k)
					_suivante()
					return
				_pil.commande_banc = Vector2(0.0, 1.0)
			if _f - _t < 200:
				return
			_pil.commande_banc = Vector2.ZERO
			var d: float = (_g["noeud"] as Node3D).global_position.distance_to(_p0)
			if d < 5.0:
				_ratees.append("%d : %.1f m en 3 s (%s)" % [_k, d, _pil.heurt_quoi])
			else:
				_montees += 1
			_main.agir()
			_suivante()
		4:
			_soir(dm)
		5:
			_matin(dm)


## Mémoire des silhouettes et d'un engin complet (octets du moteur, hors textures partagées).
func _memoire() -> void:
	var m0: int = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var g: Dictionary = _pil._engin_libre()
	print("MEMOIRE %d silhouettes d'une seule forme de %d triangles ; un engin complet de plus : %d Ko" % [_pil._silhouettes.size(),
		Dameuses.silhouette().get_faces().size() / 3, (int(Performance.get_monitor(Performance.MEMORY_STATIC)) - m0) / 1024])
	(g["noeud"] as Node3D).queue_free()


## Gare du bas la plus proche de p : [ligne, point du quai, sens amont (vers le haut)], [] sans ligne construite.
func _gare(p: Vector3) -> Array:
	var best: Array = []
	var dmin: float = INF
	for paire in _main.remontees.lignes:
		var lg: LigneRemontee = paire[0]
		var a: Vector3 = lg.global_position              # (origine de la ligne : sa gare du bas)
		var d: float = Vector2(a.x - p.x, a.z - p.z).length()
		if d < dmin:
			dmin = d
			best = [lg, a]
	return best


func _voir(dm: Dameuses) -> void:
	var n: int = _f - _t
	var p: Vector3 = _pil.place(_k)
	var g: Array = _gare(p)
	var a: Vector3 = g[1] if not g.is_empty() else p
	a.y = _main.relief.hauteur_sol(a.x, a.z)
	var u: Vector3 = Vector3(p.x - a.x, 0.0, p.z - a.z)
	var d: float = maxf(u.length(), 1.0)
	u /= d
	var haut: bool = n < 460
	var m: Vector3 = (a + p) * 0.5
	var o: Vector3 = p + u * (0.35 * d + 12.0) + Vector3(u.z, 0.0, -u.x) * 0.45 * d + Vector3.UP * (0.5 * d + 14.0)
	if not haut:
		o = p + u * 10.0 + Vector3(u.z, 0.0, -u.x) * 9.0
		m = p + Vector3.UP * 1.2
	o.y = maxf(o.y if haut else -INF, _main.relief.hauteur_sol(o.x, o.z) + 1.8)
	_cam.look_at_from_position(o, m, Vector3.UP)
	_cam.make_current()
	if n == 440:
		_image("vue%d_haut" % _k)
	if n < 480:
		return
	# (dessin : mêmes vue et image, silhouettes puis engins complets cachés)
	if n in [480, 484, 488]:
		var ri: Array = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
		print("DESSIN %d %s : %d appels, %d triangles" % [_k, {480: "tout", 484: "sans silhouettes", 488: "sans aucune dameuse"}[n], ri[0], ri[1]])
		if n == 480:
			_image("vue%d_pres" % _k)
		for mi in _pil._silhouettes:
			(mi as MeshInstance3D).layers = 0 if n < 488 else 1 | Cabin.LAYER_VOIE
		for ga in dm.garees:
			(ga["noeud"] as Node3D).visible = n != 484
	if n < 492:
		return
	print("VUE %d : %s à %.0f m, dameuse %s" % [_k, (g[0] as Node).name if not g.is_empty() else "aucune ligne", d, "là" if not _garee(_k).is_empty() else "ABSENTE"])
	if not _vues_k.is_empty():
		_k = _vues_k.pop_front()
		_mener(_k)
		_aller(6)
		return
	_fin()


func _examiner() -> void:
	var n: Node3D = _g["noeud"]
	var avant: Dictionary = _pil.e
	var y0: float = _pil._yaw
	_pil.e = _g
	_pil._yaw = _pil._yaw_de(n.global_transform)
	_pil.heurt_quoi = ""
	if _pil._heurte(n.global_position, _pil._yaw):
		_touche.append("%d (%s)" % [_k, _pil.heurt_quoi])
	_pil.e = avant
	_pil._yaw = y0
	var pe: float = rad_to_deg(n.global_basis.y.angle_to(Vector3.UP))
	_pente_max = maxf(_pente_max, pe)
	if pe > 9.0:
		print("PENTE %d : %.1f°, sol à ±4 m : %s" % [_k, pe, str([Vector2(-4, 0), Vector2(4, 0), Vector2(0, -4), Vector2(0, 4), Vector2.ZERO].map(
			func(o: Vector2) -> float: return snappedf(_main.relief.hauteur_sol(n.global_position.x + o.x, n.global_position.z + o.y), 0.01)))])
	var a: float = _axe(n.global_position)
	if a < 9.0:
		_piste.append("%d (%.0f m)" % [_k, a])


func _suivante() -> void:
	_k += _pas
	if _k < _pil.n_places():
		_mener(_k)
		_aller(2)
		return
	print("DAMEUSES %d places vues sur %d ; pente au pire %.1f° ; conduites %d" % [_vues, _pil.n_places(), _pente_max, _montees])
	_verif("chaque place a sa dameuse", _absentes.is_empty(), str(_absentes))
	_verif("rien ne la touche", _touche.is_empty(), ", ".join(_touche))
	_verif("hors de l'axe des pistes", _piste.is_empty(), ", ".join(_piste))
	_verif("à plat (9° au plus)", _pente_max <= 9.0)
	_verif("montée à bord et départ", _ratees.is_empty(), ", ".join(_ratees))
	var t0: int = Time.get_ticks_usec()
	for _i in range(200):
		_pil._t_garees = 1.0
		_pil._maj_garees(0.0)
	var t1: int = Time.get_ticks_usec()
	for _i in range(50):
		_pil._t_garees = 0.0
		_pil._maj_garees(0.0)
	print("COUT %.2f µs par image, %.0f µs deux fois par seconde ; %d engins complets" % [(t1 - t0) / 200.0, (Time.get_ticks_usec() - t1) / 50.0, _main.dameuses.garees.size()])
	# le soir, à la première place qui a un chemin jusqu'à sa piste
	for k in range(_pil.n_places()):
		if not _pil._sortie(k).is_empty():
			_k_soir = k
			break
	_verif("une dameuse a un chemin jusqu'aux pistes", _k_soir >= 0)
	if _k_soir < 0:
		_fin()
		return
	_mener(_k_soir)
	_aller(4)


func _suivre_engin() -> void:
	if not is_instance_valid(_e.get("noeud")):
		_perdue = true
		return
	var p: Vector3 = (_e["noeud"] as Node3D).global_position
	_saut = maxf(_saut, p.distance_to(_p0))
	_p0 = p


func _soir(dm: Dameuses) -> void:
	if _f - _t == 400:
		HeureJeu.regler(2026, 2, 15, 18, 0, 1.0, false)
		_main._t_jour = 0.0
	if _f - _t < 400:
		return
	if not _partie:
		for e in dm.engins:
			if int(e.get("origine", -1)) == _k_soir:
				_partie = true
				_e = e
				_p0 = (e["noeud"] as Node3D).global_position
				_verif("le soir : elle part de sa place", Vector2(_p0.x - _pil.place(_k_soir).x, _p0.z - _pil.place(_k_soir).z).length() < 2.0)
		if _f - _t > 1600 and not _partie:
			_verif("le soir : elle part de sa place", false, "%d au travail" % dm.engins.size())
			_fin()
		return
	_suivre_engin()
	if not _au_travail and not bool(_e.get("hors_piste", false)):
		_au_travail = true
		_t_maj = _f
		print("SOIR arrivée sur sa piste en %.0f s" % ((_f - _t - 400) / 60.0))
	if _perdue or _f - _t > 60 * 240 or _au_travail and _f - _t_maj > 600:
		_verif("le soir : elle rejoint sa piste et travaille", _au_travail and not _perdue)
		_verif("le soir : sans saut", _saut < 0.5, "%.2f m par image au pire" % _saut)
		_saut = 0.0
		HeureJeu.regler(2026, 2, 16, 9, 0, 1.0, false)
		_main._t_jour = 0.0
		_aller(5)


func _matin(dm: Dameuses) -> void:
	# (le skieur la suit des yeux, à 35 m du trajet — plus près, elle s'arrête pour lui : elle ne doit pas être rangée d'un coup)
	var sk: SkieurJoueur = _main.skieur
	if _f - _t == 1:
		var pl: Vector3 = _pil.place(_k_soir)
		var so: Vector2 = _pil._sortie(_k_soir)[2]
		var v: Vector2 = (Vector2(pl.x, pl.z) - so).normalized() * 35.0
		var y: float = _main.relief.hauteur_sol(pl.x + v.x, pl.z + v.y) + 0.3
		_poser(Vector3(pl.x + v.x, y, pl.z + v.y))
	if (_f - _t) % 3600 == 60 and is_instance_valid(_e.get("noeud")):
		print("MATIN %d s : abscisse %.0f, hors piste %s, retenue %s, bloquée %s, frein %.2f, à %.0f m de sa place" % [(_f - _t) / 60, _e.s, _e.get("hors_piste", false),
			_e.get("retenue", false), _e.get("bloquee", false), _e.get("frein", 1.0), (_e["noeud"] as Node3D).global_position.distance_to(_pil.place(_k_soir))])
	if is_instance_valid(_e.get("noeud")):
		var p: Vector3 = (_e["noeud"] as Node3D).global_position
		sk.cam_yaw = atan2(-(p.x - sk.global_position.x), -(p.z - sk.global_position.z))
		_suivre_engin()
		if _f - _t < 60 * 600:
			return
	var g: Dictionary = _garee(_k_soir)
	var pos: Vector3 = (g["noeud"] as Node3D).global_position if not g.is_empty() else Vector3.INF
	if _t_revenue < 0:
		_t_revenue = _f
	# (le jeu ne retire les engins hors de vue que toutes les 3 s)
	if _f - _t_revenue < 240 and not g.is_empty():
		return
	print("MATIN revenue en %.0f s" % ((_t_revenue - _t) / 60.0))
	_verif("le matin : revenue à sa place", not g.is_empty() and pos.distance_to(_p0) < 1.0, "%.2f m entre la dernière image et la place" % pos.distance_to(_p0))
	_verif("le matin : sans saut", _saut < 0.5, "%.2f m par image au pire" % _saut)
	for x in dm.engins:
		if is_instance_valid(x.get("noeud")):
			print("RESTE origine %s, à %.0f m, retour %s, route %s" % [x.get("origine", "aucune"), (x["noeud"] as Node3D).global_position.distance_to(sk.global_position), x.get("retour", "-"), x.has("route")])
	# (aucune ne disparaît sous les yeux du joueur : celles qu'il voit restent tant qu'il les regarde)
	var cam: Camera3D = get_root().get_viewport().get_camera_3d()
	_verif("le matin : plus aucune au travail hors de vue", dm.engins.all(func(x: Dictionary) -> bool:
		var px: Vector3 = (x["noeud"] as Node3D).global_position
		return x.has("origine") or Dameuses._en_vue(cam, px, Vector2(px.x - cam.global_position.x, px.z - cam.global_position.z).length())))
	_fin()
