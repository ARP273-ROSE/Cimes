## Images de la banderole « FERMÉ » devant des remontées que l'on vient de fermer, et essai de la barrière avec le vrai joueur.
##   godot --fixed-fps 30 --path moteur -s cimes/banc_vues_banderole.gd -- DOSSIER --station=X.cimes --mode=normal \
##       --depart=domaine --meteo=beau --lignes=clé,clé [--barriere-seule] [--vite]  (--vite : dessin par le processeur)
## Par ligne : CLÉ_face.png (qui arrive), CLÉ_cote.png, CLÉ_dedans.png. Le joueur est poussé contre la toile du dehors (il ne
## passe pas), puis du dedans (il ressort). Sortie : BANC_BANDEROLE OK / ECHEC (code 1).
extends SceneTree

var _main: Node = null
var _st: Node = null
var _cam: Camera3D = null
var _f: int = 0
var _pret: int = 0
var _k: int = 0
var _lignes: PackedStringArray = PackedStringArray()
var _dossier: String = ""
var _lg: LigneRemontee = null
var _phase: String = ""
var _t: int = 0
var _ok: bool = true
var _seule: bool = false
var _vite: bool = "--vite" in OS.get_cmdline_user_args()      # (images seulement, peu d'images d'attente)
var _b: Array = []
var _j: int = 0
var _piques: Array = []


func _initialize() -> void:
	OccupationRemontees.heure_forcee = 11.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_lignes = a.trim_prefix("--lignes=").split(",", false)
		elif not a.begins_with("--") and _dossier == "":
			_dossier = a
	_seule = "--barriere-seule" in OS.get_cmdline_user_args()
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	get_root().disable_3d = _vite            # (on ne dessine le relief que pour les vues)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("BAND %s %s — %s" % ["[OK]  " if cond else "[ECHEC]", label, detail])
	_ok = _ok and cond


func _aller(p: String) -> void:
	_phase = p
	_t = 0


func _suivante() -> void:
	if _k >= _lignes.size():
		process_frame.disconnect(_tick)
		print("BANC_BANDEROLE %s" % ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		return
	_lg = _main.remontees._ligne_nommee(_lignes[_k])
	_k += 1
	if _lg == null:
		_verif("ligne " + _lignes[_k - 1], false)
		_suivante()
		return
	_main.aller_a_remontee(_lg)
	_aller("attendre")


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	_pret += 1
	if _pret < 60 or _main.remontees == null or not _main.remontees.pret:
		return
	if _st == null:
		_st = load("res://scripts/rangement_station.gd").actif
		_main.remontees.pique.connect(func(e: String, _l: LigneRemontee) -> void: _piques.append(e))
		_cam = Camera3D.new()
		_cam.far = 12000.0
		get_root().add_child(_cam)
		_suivante()
		return
	_t += 1
	call("_ph_" + _phase)


func _ph_attendre() -> void:
	if _t > 40000:
		_verif("%s construite" % _lg.name, false)
		_suivante()
	elif _lg.pret and _t > (300 if _seule else 300 if _vite else 900):
		_st.fermer(_lg)
		_aller("tendue")


func _ph_tendue() -> void:
	if _t < 60:
		return
	_b = _st.banderoles(_lg)
	_verif("%s : banderole posée" % _lg.name, not _b.is_empty(), "%d" % _b.size())
	if _b.is_empty():
		_suivante()
		return
	_j = 0
	for b in _b:
		var q: Vector3 = _lg.global_transform.affine_inverse() * b.global_position
		print("BAND %s : au point %s de la ligne, %.1f m de large, %d dessins" % [_lg.name, q.snappedf(0.1), b.largeur,
			b.find_children("*", "GeometryInstance3D", true, false).size()])
	_aller("pousser" if _seule else "photo")


const VUES: Array = [["face", Vector3(0.6, 1.9, 7.5), Vector3(0, 1.0, -3.0)], ["cote", Vector3(5.5, 2.4, 5.0), Vector3(0, 0.8, -1.0)],
	["large", Vector3(-6.0, 6.0, 14.0), Vector3(0, 0.5, -4.0)], ["dedans", Vector3(-1.0, 1.8, -5.0), Vector3(0, 0.8, 1.0)]]


func _ph_photo() -> void:
	_main.commandes_skieur.visible = false
	_main.skieur.visible = false
	var v: Array = VUES[_j % VUES.size()]
	var b: Node3D = _b[_j / VUES.size()]
	_cam.fov = 60.0
	_cam.make_current()
	_cam.look_at_from_position(b.to_global(v[1]), b.to_global(v[2]), Vector3.UP)
	if _vite and _t == 1:
		_cam.far = 500.0
		get_root().msaa_3d = Viewport.MSAA_DISABLED
		for l in get_root().find_children("*", "Light3D", true, false):
			(l as Light3D).shadow_enabled = false
	get_root().disable_3d = _vite and _t < 3
	if _t < (5 if _vite else 40):
		return
	DirAccess.make_dir_recursive_absolute(_dossier)
	get_root().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [_dossier, _lg.name, "aval" if _j / VUES.size() == 0 else "amont", v[0]])
	_j += 1
	_t = 0
	if _j >= VUES.size() * _b.size():
		_j = 0
		_main.skieur.visible = true
		if _vite:
			_suivante()
		else:
			_aller("pousser")


## Le vrai joueur, lancé à 3 m/s à travers la toile, du dehors puis du dedans.
var _cote: int = 0
var _z_min: float = 0.0
func _ph_pousser() -> void:
	var b: Node3D = _b[0]
	var sk: CharacterBody3D = _main.skieur
	var s: float = 1.0 if _cote == 0 else -1.0
	if _t == 1:
		var p: Vector3 = b.to_global(Vector3(0.3, 0.0, 2.5 * s))
		p.y = _sol(p) + 0.1
		var d: Vector3 = b.global_transform.basis * Vector3(0, 0, -s)
		sk.call("activer", p, atan2(-d.x, -d.z))
		_piques.clear()
		return
	var v: Vector3 = b.global_transform.basis * Vector3(0, 0, -s) * 3.0
	sk.velocity = Vector3(v.x, sk.velocity.y, v.z)
	if _t < 150:
		return
	var z: float = b.to_local(sk.global_position).z
	for i in range(sk.get_slide_collision_count()):
		var c: KinematicCollision3D = sk.get_slide_collision(i)
		var o: Object = c.get_collider()
		print("  contre %s en %s (repère de la banderole), normale %s" % [o.get_path() if o is Node else str(o),
			b.to_local(c.get_position()).snapped(Vector3.ONE * 0.01), (b.global_transform.basis.inverse() * c.get_normal()).snapped(Vector3.ONE * 0.01)])
	if _cote == 0:
		_verif("%s : le joueur du dehors est arrêté par la toile" % _lg.name, z > 0.1 and z < 2.0, "à %.2f m devant, piques %s" % [z, _piques])
		_verif("%s : une pique quand il insiste" % _lg.name, "RANG_BANDEROLE_FORCEE" in _piques, "")
		_cote = 1
		_t = 0
		return
	_verif("%s : le joueur du dedans ressort" % _lg.name, z > 0.3, "à %.2f m dehors" % z)
	_cote = 0
	_st.rallumer(_lg)
	_aller("rouverte")


func _sol(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 6.0, CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_RELIEF)
	var t: Dictionary = (_main as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return p.y if t.is_empty() else (t["position"] as Vector3).y


func _ph_rouverte() -> void:
	if _t < 60:
		return
	_verif("%s : banderole ôtée à la réouverture" % _lg.name, _st.n_banderoles(_lg) == 0, "")
	_suivante()
