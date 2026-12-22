## Gros plans du skieur assis (chantier « bien assis partout », 22/12/2026) : pour chaque ligne donnée, le joueur est
## posé à une place d'un véhicule en ligne sur le brin montant, près de la gare aval (siège : RemonteesDomaine.
## _asseoir_siege ; cabine, téléphérique : _asseoir_cabine), puis trois vues suivent le véhicule : de trois quarts
## avant, et de profil des deux côtés, à hauteur du bassin. Passagers dessinés comme en jeu.
##   godot --path moteur -s cimes/banc_assis_vue.gd -- DOSSIER --mode=normal --depart=domaine --station=X.cimes \
##       --heure-jeu=2026-02-15T11:00 --meteo=beau --lignes=clé,clé [--place=K] [--images=N]
## Images : DOSSIER/<clé>_<vue>.png (vue : face, droite, gauche). Sortie : « VUE_ASSIS … » par image, puis
## BANC_ASSIS_VUE OK / ECHEC.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _etape: String = "init"
var _t: float = 0.0
var _dossier: String = ""
var _cles: Array = []
var _cle: String = ""
var _lg: LigneRemontee = null
var _i: int = -1
var _place: int = 1
var _images: int = 30
var _vue: int = 0
var _f_vue: int = 0
var _cam: Camera3D = null
var _debut: int = 0
const VUES: Array = ["face", "droite", "gauche"]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dossier = a
		elif a.begins_with("--lignes="):
			_cles = Array(a.trim_prefix("--lignes=").split(","))
		elif a.begins_with("--place="):
			_place = int(a.trim_prefix("--place="))
		elif a.begins_with("--images="):
			_images = maxi(4, int(a.trim_prefix("--images=")))
	if _dossier != "":
		DirAccess.make_dir_recursive_absolute(_dossier)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	RenderingServer.frame_pre_draw.connect(func() -> void:
		if _cam != null and is_instance_valid(_cam):
			_poser_camera()
			if not _cam.current:
				_cam.make_current())
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_ASSIS_VUE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


func _aller(e: String) -> void:
	_etape = e
	_t = 0.0


## Véhicule en ligne sur le brin montant, à 40-160 m de la gare aval (le plus proche de 80 m) : indice ou −1.
func _vehicule(lg: LigneRemontee) -> int:
	var best: int = -1
	var dmin: float = INF
	var a: Vector3 = lg.global_transform * Vector3(0, lg.terrain(0.0), 0)
	var xm: float = signf(lg._x_brin(true))
	for i in range(lg.nombre_vehicules()):
		if lg.zone_vehicule(i) != "ligne" or not lg.vehicule_a_jour(i):
			continue
		var v: VehiculeRemontee = lg.vehicule(i)
		if lg is Telepherique:
			pass
		elif signf(v.position.x) != xm:
			continue
		var d: float = Vector2(v.global_position.x - a.x, v.global_position.z - a.z).length()
		if d > 40.0 and d < 160.0 and absf(d - 80.0) < dmin:
			dmin = absf(d - 80.0)
			best = i
	return best


## Bassin du joueur (monde) et repère du véhicule.
func _poser_camera() -> void:
	if _lg == null or not is_instance_valid(_lg) or _i < 0 or _vue >= VUES.size():
		return
	var sk: SkieurJoueur = _main.skieur
	var v: VehiculeRemontee = _lg.vehicule(_i)
	var b: Basis = v.global_transform.basis.orthonormalized()
	var bassin: Vector3 = sk._visuel.global_transform * Vector3(0, 0.62, 0)
	var av: Vector3 = -b.z
	var cp: Vector3 = Vector3.ZERO
	match VUES[_vue]:
		"face":
			cp = bassin + av * 2.4 + b.x * 1.4 + b.y * 0.5
		"droite":
			cp = bassin + b.x * 2.6 + av * 0.25 + b.y * 0.15
		_:
			cp = bassin - b.x * 2.6 + av * 0.25 + b.y * 0.15
	_cam.look_at_from_position(cp, bassin, Vector3.UP)


## Voile de chargement encore posé (calque 120, comme banc_capture).
func _voile_pose() -> bool:
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).layer == 120:
			return true
	return false


var _sans_annexes: int = -1


func _annexes_pretes() -> bool:
	var tr: Node = _main.get_node_or_null("Trains")
	var ed: Node = _main.get_node_or_null("Edifices")
	if tr == null and ed == null:
		if _sans_annexes < 0:
			_sans_annexes = _f
		return _f > _sans_annexes + 180
	return (tr == null or bool(tr.get("pret"))) and (ed == null or bool(ed.get("pret")))


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		if _f > _t0 + 7200:
			_verif("remontées posées", false, "rien après deux minutes de jeu")
			_fin()
		return
	var sk: SkieurJoueur = _main.skieur
	var rm: RemonteesDomaine = _main.remontees
	_t += 1.0 / 60.0
	match _etape:
		"init":
			if _cles.is_empty():
				_fin()
				return
			_cle = _cles.pop_front()
			_lg = rm.ligne_par_id(_cle)
			_i = -1
			if _lg == null:
				_verif("ligne « %s »" % _cle, false, "absente")
				return
			if not rm.a_bord.is_empty():
				rm.a_bord = []
			sk.embarque = false
			sk.lever()
			_main.aller_a_remontee(_lg)
			_debut = Time.get_ticks_msec()
			_aller("construction")
		"construction":
			_main.collisions.assurer_autour(_lg.global_transform.origin)
			if _lg.pret and _lg.roule and _t > 3.0 and not _voile_pose() and _annexes_pretes():
				_i = _vehicule(_lg)
				if _i >= 0:
					var v: VehiculeRemontee = _lg.vehicule(_i)
					sk.activer(v.vers_monde(v.place_assise(_place)) + Vector3(0, 0.05, 0), 0.0)
					if v.cabine:
						rm._asseoir_cabine(_lg, _i, mini(_place, v.places_banquette() - 1), "gare_aval", false)
					else:
						rm._asseoir_siege(_lg, _i, mini(_place, v.places - 1), true)
					print("VUE_ASSIS %s : véhicule %d (%s, modèle siège « %s », caisse « %s »), place %d, a_bord %s, pose %s" % [_cle, _i,
						v.famille, v.modele_siege, v.modele_cabine, _place, str(rm.a_bord.slice(1)),
						v.call("pose_assise") if v.has_method("pose_assise") else "assis"])
					_aller("attente")
			elif Time.get_ticks_msec() - _debut > 900000:
				_verif("%s construite" % _cle, false, "pas prête après 900 s réelles")
				_aller("init")
		"attente":
			if _t > 3.0:
				if _cam == null:
					_cam = Camera3D.new()
					_cam.fov = 50.0
					_cam.near = 0.05
					_cam.far = 250000.0
					get_root().add_child(_cam)
				_vue = 0
				_f_vue = _f
				_aller("vues")
		"vues":
			if rm.a_bord.is_empty():
				_verif("%s : à bord pendant les vues" % _cle, false)
				_aller("init")
				return
			if _f - _f_vue >= _images:
				var fichier: String = "%s/%s_%s.png" % [_dossier, _cle, VUES[_vue]]
				var err: int = get_root().get_texture().get_image().save_png(fichier)
				print("VUE_ASSIS %s %s (erreur %d)" % [fichier, VUES[_vue], err])
				_ok = _ok and err == OK
				_vue += 1
				_f_vue = _f
				if _vue >= VUES.size():
					_aller("init")
