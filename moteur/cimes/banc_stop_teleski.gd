## Bouton d'arrêt d'urgence des téléskis, du point de vue du joueur, sur une station quelconque.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_stop_teleski.gd -- --mode=normal --depart=domaine \
##       --station=X.cimes [--lignes=clé,clé] [--capture=dossier, avec écran]
## Pour chaque téléski à perches débrayables ou à enrouleurs : le joueur finit la montée sur sa perche, le jeu la lâche, puis
##   1. à ski il se tourne vers le panneau et avance (commandes du joueur seules) ; 2. il recommence à pied ;
##   on relève où et quand le bouton STOP paraît, ce qui manque sinon (distance, vitesse, à bord), le plus près qu'il arrive ;
##   3. touche E : la ligne s'arrête ; 4. il passe à 6 m/s devant : le bouton ne doit pas s'offrir.
## Sur la première ligne de chaque famille, en plus : clic sur le bouton rouge, doigt sur STOP, E de trop juste après le
## lâcher, bouton enfoncé, décompte, remise en marche. Sortie : BANC_STOP_TELESKI OK / ECHEC (code 1).
extends SceneTree

const Usager: GDScript = preload("res://scripts/arret_usager.gd")
const T_ESSAI: float = 14.0
var _main: Node = null
var _f: int = 0
var _pret: int = 0
var _depart: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _lignes: Array = []
var _lg: LigneRemontee = null
var _phase: String = ""
var _t: float = 0.0
var _familles: Dictionary = {}
var _complet: bool = false
var _essai: int = 0                       # 0 à ski, 1 à pied
var _m: Dictionary = {}
var _bilan: Dictionary = {"lignes": 0, "ski": 0, "pied": 0, "non": 0}
var _capture: String = ""
var _repos: Vector3 = Vector3.INF         # place du bouton sorti


func _initialize() -> void:
	_depart = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
	OccupationRemontees.heure_forcee = 11.0
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


## Ce qui arrive vraiment aux fonctions _input du jeu (dernier nœud de la racine : servi le premier).
class Sonde extends Node:
	var vus: Array = []
	func _input(e: InputEvent) -> void:
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
			vus.append("%s en %s, appareil %d" % [e.get_class(), e.position, e.device])


var _sonde: Sonde = null


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("STOP %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("STOP BILAN %d ligne(s) : bouton atteint à ski %d, à pied %d ; non faites %d" % [_bilan.lignes, _bilan.ski, _bilan.pied, _bilan.non])
	print("BANC_STOP_TELESKI %s" % ("OK" if _ok and _bilan.lignes > 0 else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok and _bilan.lignes > 0 else 1)
	_phase = "fini"


func _aller(p: String) -> void:
	_phase = p
	_t = 0.0


func _suivante() -> void:
	if _lignes.is_empty():
		_fin()
		return
	_lg = _lignes.pop_front()
	_essai = 0
	_main.aller_a_remontee(_lg)
	_aller("construction")


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() - _depart > 300000:
			_verif("station chargée", false)
			_fin()
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	_pret += 1
	if _pret < 60 or _main.remontees == null or not _main.remontees.pret or _phase == "fini":
		return
	if _phase == "":
		for e in _main.remontees.lignes:
			var l: LigneRemontee = e[0]
			if l.famille in ["perche_debrayable", "perche_enrouleur", "perche_tbar"] and (_seules.is_empty() or String(l.name) in _seules):
				_lignes.append(l)
		print("STOP %d téléski(s) à essayer" % _lignes.size())
		_suivante()
		return
	_t += 1.0 / 60.0
	call("_ph_" + _phase)


func _ph_construction() -> void:
	if _lg.pret and _lg.roule and _lg.panneaux.size() >= 4 and _lg.vitesse_reelle > 0.5 and _t > 2.0:
		if (_lg.panneaux[3] as PackedVector3Array).is_empty():
			_verif("%s : un bouton en haut" % _lg.name, false)
			_suivante()
			return
		_complet = not _familles.has(_lg.famille)
		_familles[_lg.famille] = true
		_repos = _bouton_y()
		_bilan.lignes += 1
		_aller("prendre")
	elif _t > 400.0:
		print("STOP [NON FAIT] %s : pas construite ou à l'arrêt" % _lg.name)
		_bilan.non += 1
		_suivante()


func _pied() -> Vector3:
	return _lg.to_global(_lg.panneaux[3][0])


func _lacher_commandes() -> void:
	_main.skieur.entree = Vector2.ZERO


## Le joueur est mis sur une perche qui passe à 25 m du lâcher ; la fin de la montée est celle du jeu.
func _ph_prendre() -> void:
	var rm: RemonteesDomaine = _main.remontees
	var sk: SkieurJoueur = _main.skieur
	if _t < 0.02:
		_lacher_commandes()
		if not rm.a_bord.is_empty():
			rm.quitter()
		_lg.exploitation().hasard = false
		var p: Vector3 = _pied()
		sk.activer(Vector3(p.x, _main.relief.hauteur_sol(p.x, p.z) + 0.3, p.z) + _lg.global_basis.z.normalized() * 30.0, 0.0)
		if not sk.chausse:
			sk.basculer_ski(true)
	rm._repos = 5.0
	if _t < 1.0:
		return
	var dl: float = -(_lg.panneaux[3][0] as Vector3).z
	for i in range(_lg._vehicules.size()):
		if _lg.zone_vehicule(i) != "ligne":
			continue
		var z: Vector3 = _lg.to_local(_lg.vehicule(i).global_position)
		var reste: float = dl + z.z
		if signf(z.x) == signf(_lg._x_brin(true)) and reste > 18.0 and reste < 32.0:
			rm.a_bord = [_lg, i, 0, true, false, "perche"]
			rm._perche_lat = 0.0
			rm._etat_bord = _lg.etat
			rm._perche_x = RemonteesDomaine.RECUL_PERCHE
			rm._perche_prise = true
			rm._perche_u = 5.0
			_lg.perche_joueur = i
			sk.embarque = true
			_aller("monter")
			return
	if _t > 120.0:
		print("STOP [NON FAIT] %s : aucune perche en 120 s" % _lg.name)
		_bilan.non += 1
		_suivante()


func _offert() -> bool:
	return Usager.du_skieur(_main.remontees, _main.skieur) == _lg


func _ph_monter() -> void:
	if not _main.remontees.a_bord.is_empty():
		if _t > 60.0:
			_verif("%s : la montée finit" % _lg.name, false)
			_suivante()
		return
	var sk: SkieurJoueur = _main.skieur
	var d: float = _plan(sk.global_position)
	_m = {"pres": d, "lacher": d, "vu": -1.0, "d_vu": 0.0, "v_vu": 0.0, "temps": 0.0, "pourquoi": {}}
	if _complet and _essai == 0:
		var skis: bool = sk.chausse
		_touche(KEY_E)
		_aller("double_e")
		_m["skis"] = skis
		return
	if _essai == 1:
		sk.basculer_ski(true)
	_aller("approcher")


func _plan(p: Vector3) -> float:
	var q: Vector3 = _pied()
	return Vector2(p.x - q.x, p.z - q.z).length()


## Un E de trop juste après le lâcher : ni arrêt, ni skis ôtés.
func _ph_double_e() -> void:
	if _t < 0.3:
		return
	_verif("%s : E de trop au lâcher sans effet" % _lg.name, _lg.etat == "marche" and _main.skieur.chausse == _m["skis"],
		"ligne %s, skis %s" % [_lg.etat, _main.skieur.chausse])
	if _lg.etat != "marche":
		_lg.exploitation().pannes.clear()
		_lg.exploitation()._regler_mode("auto")
	_aller("approcher")


## Il reste 1,5 s sans bouger (le temps de comprendre), puis se tourne vers le panneau et avance, freine en arrivant.
func _ph_approcher() -> void:
	var sk: SkieurJoueur = _main.skieur
	var d: float = _plan(sk.global_position)
	_m.pres = minf(_m.pres, d)
	if _offert():
		_m.temps += 1.0 / 60.0
		if _m.vu < 0.0:
			_m.vu = _t
			_m.d_vu = d
			_m.v_vu = sk.velocity.length()
	else:
		var r: String = "à bord" if not _main.remontees.a_bord.is_empty() or sk.embarque else ("distance" if d >= Usager.PORTEE else "vitesse")
		_m.pourquoi[r] = int(_m.pourquoi.get(r, 0)) + 1
	var q: Vector3 = _pied() - sk.global_position
	var cap: float = atan2(-q.x, -q.z)
	if _t > 1.5:
		if sk.chausse:
			# à ski : cap commandé par la gauche et la droite, avance s'il est tourné vers le panneau, freine de près
			var e: float = wrapf(cap - sk._cap_ski, -PI, PI)
			sk.entree = Vector2(clampf(-e * 1.5, -1.0, 1.0), (0.8 if absf(e) < 0.6 else 0.0) if d > 1.6 else -1.0)
		else:
			sk.cam_yaw = cap
			sk.entree = Vector2(0.0, 0.6) if d > 0.9 else Vector2.ZERO
	if _t < T_ESSAI:
		return
	_lacher_commandes()
	var n: String = "%s (%s), %s" % [_lg.name, _lg.famille.trim_prefix("perche_"), "à ski" if _essai == 0 else "à pied"]
	var ici: bool = _offert() and _m.temps > 3.0
	_verif(n + " : bouton atteint", ici, "lâcher à %.1f m, au plus près %.1f m ; STOP offert à %.1f s (%.1f m, %.1f m/s), %.1f s en tout ; refus : %s" % [
		_m.lacher, _m.pres, _m.vu, _m.d_vu, _m.v_vu, _m.temps, _m.pourquoi])
	_bilan["ski" if _essai == 0 else "pied"] += 1 if ici else 0
	if not ici:
		_apres()
		return
	_m["n"] = _lg.exploitation().n_appuis
	_m["skis"] = sk.chausse
	_touche(KEY_E)
	_aller("appui")


func _touche(k: int) -> void:
	for bas in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = bas
		Input.parse_input_event(e)


func _bouton_y() -> Vector3:
	var b: Node3D = _lg.get_node_or_null("Panneaux_stop_bouton") as Node3D
	return b.position if b != null else Vector3.INF


func _ph_appui() -> void:
	if _t < 0.4:
		return
	var ex: ExploitationRemontee = _lg.exploitation()
	_verif("%s : E arrête la ligne" % _lg.name, _lg.etat == "urgence" and ex.n_appuis == int(_m.n) + 1 and _main.skieur.chausse == _m.skis,
		"%s, %d appui" % [_lg.etat, ex.n_appuis - int(_m.n)])
	if _complet and _essai == 1:
		_aller("clic")
	else:
		ex.pannes.clear()
		ex._regler_mode("auto")
		_aller("relancer")


## Clic sur le bouton rouge lui-même, à l'endroit de l'écran où il se voit.
func _ph_clic() -> void:
	var cs: CommandesSkieur = _main.commandes_skieur
	var cam: Camera3D = _main.get_viewport().get_camera_3d()
	if not Usager.has_method("bouton"):
		_verif("%s : clic sur le bouton rouge" % _lg.name, false, "pas prévu")
		_aller("doigt")
		return
	var b: Vector3 = Usager.call("bouton", _lg)
	if _t < 0.02:
		_main.skieur.cam_yaw = atan2(-(b - _main.skieur.global_position).x, -(b - _main.skieur.global_position).z)
		return
	if not _m.has("droit"):
		_m["droit"] = cam.unproject_position(b)
		_m["dessous"] = cs._sur_un_bouton(_m.droit)
	# (le joueur baisse les yeux vers le bouton, tout près de lui : au milieu de l'écran, hors des boutons du bas)
	if not _m.has("clique") and _t < 3.0 and cam.unproject_position(b).y > _main.get_viewport().get_visible_rect().size.y * 0.55:
		_main.skieur.cam_pitch -= 0.02
		_m["t_clic"] = _t
		return
	if _t < maxf(0.6, float(_m.get("t_clic", 0.0)) + 0.3):
		return
	if not _m.has("clique"):
		_m["t_clique"] = _t
		_m["clique"] = _lg.exploitation().n_appuis
		var pos: Vector2 = cam.unproject_position(b)
		_m["pos"] = pos
		if _sonde == null:
			_sonde = Sonde.new()
			get_root().add_child(_sonde)
		_sonde.vus.clear()
		# (parse_input_event attend des pixels de fenêtre, la caméra donne ceux du dessin : sans écran, fenêtre de 64 × 64 pour un
		# dessin de 1600 × 1600, le clic tombait 25 fois trop loin)
		pos = _main.get_viewport().get_final_transform() * pos
		for bas in [true, false]:
			var e: InputEventMouseButton = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = bas
			e.position = pos
			e.global_position = pos
			Input.parse_input_event(e)
		return
	if _t < float(_m.t_clique) + 0.4:
		return
	_verif("%s : clic sur le bouton rouge" % _lg.name, _lg.exploitation().n_appuis == int(_m.clique) + 1, "visé %s ; tête droite %s sur un écran de %s, sous un bouton du jeu : %s ; reçu : %s" % [_m.pos, _m.droit, _main.get_viewport().get_visible_rect().size, _m.dessous, _sonde.vus])
	_verif("%s : bouton enfoncé" % _lg.name, _repos != Vector3.INF and _bouton_y().distance_to(_repos) > 0.015)
	_verif("%s : phrase d'arrêt ou décompte" % _lg.name, cs._msg.text != "", cs._msg.text)
	for cle in ["clique", "droit", "dessous", "t_clic", "t_clique"]:
		_m.erase(cle)
	_m["rouge"] = _lg.exploitation().n_appuis
	_sonde.vus.clear()
	_doigt(_main.get_viewport().get_final_transform() * cam.unproject_position(b))
	_aller("rouge")


## Doigt (tablette) sur le bouton rouge lui-même : un appui, pas deux (la souris imitée par le doigt ne compte pas).
func _ph_rouge() -> void:
	if _t < 0.5:
		return
	_verif("%s : doigt sur le bouton rouge" % _lg.name, _lg.exploitation().n_appuis == int(_m.rouge) + 1,
		"%d appui ; reçu : %s" % [_lg.exploitation().n_appuis - int(_m.rouge), _sonde.vus])
	_aller("doigt")


func _ph_doigt() -> void:
	var b: Button = _main.commandes_skieur._b_stop
	if _t < 0.5:
		return
	if not _m.has("doigt"):
		_m["doigt"] = _lg.exploitation().n_appuis
		_m["vu_stop"] = b.is_visible_in_tree()
		if DisplayServer.get_name() == "headless":
			b.pressed.emit()
		else:
			_doigt(_main.get_viewport().get_final_transform() * b.get_global_transform_with_canvas() * (b.size * 0.5))
		return
	if _t < 1.0:
		return
	_verif("%s : STOP à l'écran" % _lg.name, _m.vu_stop and _lg.exploitation().n_appuis == int(_m.doigt) + 1, "visible %s" % _m.vu_stop)
	_m.erase("doigt")
	_m["dits"] = {}
	_aller("minute")


func _doigt(pos: Vector2) -> void:
	for bas in [true, false]:
		var t: InputEventScreenTouch = InputEventScreenTouch.new()
		t.position = pos
		t.pressed = bas
		Input.parse_input_event(t)


func _ph_minute() -> void:
	_m.dits[_main.commandes_skieur._msg.text] = true
	if _t > 1.0 and _lg.etat == "marche" and _lg.vitesse_reelle > 0.05:
		if not _m.has("repart"):
			_m["repart"] = _t
			_m["dits_n"] = _m.dits.size()
		if _t < _m.repart + 1.5:
			return
		_verif("%s : repart seule à la minute" % _lg.name, absf(_m.repart - 60.0) < 2.5, "%.1f s" % _m.repart)
		_verif("%s : la minute se décompte à l'écran" % _lg.name, _m.dits_n > 30, "%d phrases différentes" % _m.dits_n)
		_verif("%s : bouton ressorti" % _lg.name, _repos != Vector3.INF and _bouton_y().distance_to(_repos) < 0.002)
		_aller("relancer")
	elif _t > 80.0:
		_verif("%s : repart seule à la minute" % _lg.name, false, _lg.etat)
		_lg.exploitation().pannes.clear()
		_lg.exploitation()._regler_mode("auto")
		_aller("relancer")


## La ligne remarche, puis passage à 6 m/s devant le panneau : rien ne doit s'offrir.
func _ph_relancer() -> void:
	var sk: SkieurJoueur = _main.skieur
	if _t < 0.02:
		if not sk.chausse:
			sk.basculer_ski(true)
		sk.global_position = _pied() + _lg.global_basis.x.normalized() * 1.0
		_m["offert"] = 0
	if _t < 0.5:
		var v: Vector3 = _lg.global_basis.z.normalized() * 6.0
		sk._v_ski = v
		sk.velocity = v
		sk._cap_ski = atan2(-v.x, -v.z)
		_m.offert += 1 if _offert() and _t > 0.05 else 0
		return
	if _m.has("offert"):
		_verif("%s : à 6 m/s, pas de bouton" % _lg.name, int(_m.offert) == 0, "%d images" % _m.offert)
		_m.erase("offert")
	if _lg.etat != "marche":
		_lg.demarrer()
	if (_lg.etat == "marche" and _lg.vitesse_reelle > 1.0) or _t > 60.0:
		_apres()


func _apres() -> void:
	_essai += 1
	if _essai < 2:
		_aller("prendre")
	else:
		_suivante()
