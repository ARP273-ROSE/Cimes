## Images d'une remontée qui ferme : ouverte, en train de ranger, fermée, en train de ressortir ses véhicules, et les
## boutons (panneau de la station, poste). Une image par vue et par moment dans --sorties=DOSSIER, à regarder.
##   godot --path moteur --fixed-fps 30 -s cimes/banc_vues_rangement.gd -- --mode=normal --station=X.cimes --ligne=CLÉ \
##       --sorties=DOSSIER [--amont] [--vues=nom:x,y,d,x,y,d,champ;…] [--moments=30,90] [--rangements=FICHIER]
## Repère des vues : celui de banc_vues.gd (gare aval, ou amont avec --amont). Moments : secondes de rangement.
extends SceneTree

const Calcul = preload("res://scripts/rangement_calcul.gd")
var _main: Node = null
var _f: int = 0
var _cle: String = ""
var _amont: bool = false
var _sorties: String = ""
var _vues: Array = [["face", PackedFloat64Array([16.0, 5.0, 34.0, 0.0, 3.0, -4.0, 55.0])], ["cote", PackedFloat64Array([-24.0, 7.0, 4.0, 0.0, 3.0, -8.0, 60.0])]]
var _moments: PackedFloat64Array = PackedFloat64Array([30.0, 90.0])
var _lg: LigneRemontee = null
var _cam: Camera3D = null
var _st: Node = null
var _r: RefCounted = null
var _t: float = 0.0
var _attente: int = 0
var _etapes: Array = []
var _photos: Array = []                 # [nom, vue], à prendre
var _pose: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		if a == "--amont":
			_amont = true
		elif a.begins_with("--ligne="):
			_cle = v
		elif a.begins_with("--sorties="):
			_sorties = v
		elif a.begins_with("--moments="):
			_moments = v.split_floats(",")
		elif a.begins_with("--vues="):
			_vues = []
			for t in v.split(";", false):
				var n: PackedFloat64Array = t.get_slice(":", 1).split_floats(",")
				if n.size() == 7:
					_vues.append([t.get_slice(":", 0), n])
	OccupationRemontees.heure_forcee = 11.0
	load("res://scripts/rangement_station.gd").autorise = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _monde(x: float, y: float, d: float) -> Vector3:
	var l0: float = _lg.longueur_h() if _amont else 0.0
	var p: Vector3 = _lg.global_transform * Vector3(x, 0.0, -d - l0)
	p.y = (_lg.global_transform * Vector3(0.0, _lg.terrain(l0), 0.0)).y + y
	return p


func _finir(ok: bool, quoi: String = "") -> void:
	print("BANC_VUES_RANGEMENT %s %s" % ["OK" if ok else "ECHEC", quoi])
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if ok else 1)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		_lg = _main.remontees._ligne_nommee(_cle)
		if _lg == null:
			_finir(false, "ligne absente")
			return
		_st = load("res://scripts/rangement_station.gd").actif
		_cam = Camera3D.new()
		_cam.far = 12000.0
		get_root().add_child(_cam)
		_main.aller_a_remontee(_lg)
		_attente = Time.get_ticks_msec()
		return
	if not _lg.pret or not _lg.is_processing() or not _st.de(_lg).lignes().all(func(l: LigneRemontee) -> bool: return l.pret):
		if Time.get_ticks_msec() - _attente > 600000:
			_finir(false, "ligne pas construite")
		return
	_t += 1.0 / 30.0
	if _r == null:
		_r = _st.de(_lg)
		for l in _r.lignes():
			l.exploitation().hasard = false
		if _amont:
			_au_sommet()
		_etapes = [["ouverte", 30.0]]
		for m in _moments:
			_etapes.append(["range%03d" % int(m), m])
		_etapes.append_array([["fermee", 4.0], ["ressort", 40.0], ["boutons_station", 2.0], ["boutons_poste", 2.0]])
	if not _photos.is_empty():
		_photographier()
		return
	if _etapes.is_empty():
		_finir(true)
		return
	var e: Array = _etapes[0]
	if _t < float(e[1]):
		return
	var nom: String = e[0]
	_etapes.pop_front()
	print("%s : état %s, %d rangés sur %d, à quai %d/%d" % [nom, Calcul.NOMS[_r.etat()], _r.c.ranges(), _r.c.nombre(), _r.c.a_quai(0), _r.c.a_quai(1)])
	if nom.begins_with("boutons"):
		_photos = [[nom, null]]
	else:
		for v in _vues:
			_photos.append([nom + "_" + String(v[0]), v[1]])
	_pose = 0
	_main.commandes_skieur.visible = nom.begins_with("boutons")


## La ligne continue de tourner entre deux vues d'un même moment (trois images, un dixième de seconde).
func _photographier() -> void:
	var p: Array = _photos[0]
	_pose += 1
	if p[1] != null:
		var n: PackedFloat64Array = p[1]
		_cam.fov = n[6]
		_cam.look_at_from_position(_monde(n[0], n[1], n[2]), _monde(n[3], n[4], n[5]), Vector3.UP)
		_cam.make_current()
	if _pose < 8:
		return
	DirAccess.make_dir_recursive_absolute(_sorties)
	get_root().get_texture().get_image().save_png("%s/%s.png" % [_sorties, p[0]])
	print("capture : %s" % p[0])
	_photos.pop_front()
	_pose = 0
	if _photos.is_empty():
		_apres(p[0])


func _apres(nom: String) -> void:
	_t = 0.0
	var cs: Node = _main.commandes_skieur
	if nom.begins_with("ouverte"):
		# (dernière montée et vidage sautés : seul le rangement est à voir)
		_r.fermer()
		_r.c.aller(Calcul.RANGE)
		_r._changer()
	elif nom.begins_with("range"):
		_t = float(String(nom).substr(5, 3))
		if _etapes[0][0] == "fermee":
			_r.poser_d_un_coup(true)
			_t = 0.0
	elif nom.begins_with("fermee"):
		_st.rallumer(_lg)
	elif nom.begins_with("ressort"):
		_st.fermer_station()
		cs.visible = true
		load("res://scripts/panneau_rangement.gd").ouvrir(cs, func() -> LigneRemontee: return _lg)
	elif nom == "boutons_station":
		cs.get_node("FermetureStation").queue_free()
		cs.ouvrir_poste()


func _au_sommet() -> void:
	var sk: Node3D = _main.skieur
	var p: Vector3 = _monde(-signf(_lg._x_brin(true)) * (_lg.voie * 0.5 + 14.0), 0.0, 8.0)
	p.y = _main.relief.hauteur_sol(p.x, p.z) + 0.1
	if _main.collisions != null:
		_main.collisions.assurer_autour(p)
	var amont: Vector3 = -_lg.global_transform.basis.z
	sk.call("activer", p, atan2(-amont.x, -amont.z))
	sk.set("support", null)
	sk.set("refuge", p)
	sk.set("dernier_sol", p)
