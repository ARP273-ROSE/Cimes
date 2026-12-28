## Banc des pannes et de leur cause physique (28/12/2026 ; PhysiquePannes, docs/PANNES.md). Pour chaque panne essayée : la
## cause est posée, on mesure la grandeur à l'instant du message, l'effet (angle du pendule, vitesse, décélération, recul,
## skieur à terre), le temps jusqu'au retour à la normale. Échec si le message sort sans l'effet, ou l'effet sans message.
## Le joueur est assis dans un véhicule de la ligne (télésiège, télécabine, 3S, téléphérique) : c'est lui qu'on fait balancer.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_pannes_physique.gd -- --mode=normal --meteo=beau \
##       --depart=domaine --station=X.cimes --lignes=clé,clé [--essais=passagers,rafale,…] [--sorties=DOSSIER (à l'écran)]
## Avec --sorties : essai « passagers » seulement, suites d'images de dehors puis de dedans.
## Sortie : « PHYS [OK] / [ECHEC] … », puis BANC_PANNES_PHYSIQUE OK / ECHEC (code de sortie 1).
extends SceneTree

const ESSAIS: Array = ["calme", "passagers", "rafale", "urgence", "survitesse", "devire", "vitesse_entree", "surchauffe", "pression_huile",
	"variateur", "coupure_reseau", "chute", "usager_hors_trace", "pince", "vent_fort", "refus", "hasard", "cout"]

var _main: Node = null
var _f: int = 0
var _pret: int = 0
var _depart: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _essais: Array = ESSAIS
var _sorties: String = ""
var _lignes: Array = []
var _file: Array = []
var _lg: LigneRemontee = null
var _ex: ExploitationRemontee = null
var _e: String = ""                   # essai en cours
var _phase: String = "attente"
var _t: float = 0.0
var _m: Dictionary = {}
var _v_prec: float = 0.0
var _cam: Camera3D = null
var _img: int = 0
var _dehors: bool = true
var _mon_i: int = -1
var _dit: int = 0


func _initialize() -> void:
	_depart = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--essais="):
			_essais = Array(a.trim_prefix("--essais=").split(",", false))
		elif a.begins_with("--sorties="):
			_sorties = a.trim_prefix("--sorties=")
			_essais = ["passagers"]
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("PHYS %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_PANNES_PHYSIQUE %s" % ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() - _depart > 240000:
			_verif("station chargée", false)
			_fin()
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	_pret += 1
	if _pret < 60 or _main.remontees == null or not _main.remontees.pret:
		return
	if _pret == 60 or _lignes.is_empty() and _lg == null and _m.is_empty():
		for e in _main.remontees.lignes:
			if String(e[0].name) in _seules:
				_lignes.append(e[0])
		_verif("lignes trouvées", _lignes.size() == _seules.size(), "%d sur %d" % [_lignes.size(), _seules.size()])
		_m = {"debut": true}
		_ligne_suivante()
		return
	if _lg == null:
		return
	var dt: float = 1.0 / 60.0 if _sorties == "" else get_root().get_process_delta_time()
	_t += dt
	if _sorties != "" and Time.get_ticks_msec() - _dit > 20000:
		_dit = Time.get_ticks_msec()
		print("PHYS attente : %s, %.0f s, prête %s, roule %s, état %s, %.1f m/s, véhicule %d, angle %.3f" % [_phase, _t, _lg.pret, _lg.roule, _lg.etat, _v(), _mon_i, _ex.phys.angle_t if _ex != null else -1.0])
	match _phase:
		"construction":
			if _lg.pret and _lg.roule and _lg._vehicules.size() > 0:
				_ex = _lg.exploitation()
				_ex.hasard = false
				_ex.suivie = true
				_phase = "attendre"
				_t = 0.0
			elif _t > 6000.0 or Time.get_ticks_msec() - _depart > 1500000:
				_verif("%s construite" % _lg.name, false)
				_ligne_suivante()
		"attendre":
			_attendre()
		"mesurer":
			_mesurer(dt)


func _ligne_suivante() -> void:
	if _lignes.is_empty():
		_lg = null
		_fin()
		return
	_lg = _lignes.pop_front()
	_mon_i = -1
	print("PHYS ===== %s" % _lg.name)
	_main.aller_a_remontee(_lg)
	_file = _essais.duplicate()
	_e = _file.pop_front()
	_phase = "construction"
	_t = 0.0


func _suivant() -> void:
	Meteo.vent_force = []
	Meteo._calculer()
	if _file.is_empty():
		_main.remontees.quitter()
		_ligne_suivante()
		return
	_e = _file.pop_front()
	_phase = "attendre"
	_t = 0.0


func _v() -> float:
	return maxf(_lg.vitesse_reelle, 0.0)


func _a_bord() -> bool:
	return not _main.remontees.a_bord.is_empty() and _main.remontees.a_bord[0] == _lg


## Assied le joueur dans un véhicule en ligne, loin de la prochaine gare et chargé.
func _embarquer() -> bool:
	if _lg.teleski() or _lg is Funival:
		return true
	var ph: PhysiquePannes = _ex.phys
	if _a_bord():
		_mon_i = int(_main.remontees.a_bord[1])
		if _lg.zone_vehicule(_mon_i) == "ligne" and _reste_gare(_mon_i) > 60.0:
			return true
		if _lg.vaetvient():
			return false
		_main.remontees.quitter()
	if _lg.vaetvient() and (_lg.get("_phase") != "route" or _v() < 0.9 * _lg.vitesse):
		return false
	var best: int = -1
	for i in range(_lg._vehicules.size()):
		if _lg.zone_vehicule(i) == "ligne" and _reste_gare(i) > 90.0 and (best < 0 or _pax(ph, i) > _pax(ph, best)):
			best = i
	if best < 0:
		return false
	_lg._vehicules[best][0].visible = true
	_lg._placer(best)
	_main.remontees._rasseoir_reste(_lg, best, true, Vector3.ZERO)
	_mon_i = best
	return false


func _pax(ph: PhysiquePannes, i: int) -> int:
	_lg._vehicules[i][0].position = _lg.point(float(_lg._vehicules[i][1]))[0]
	return ph._pax(i)


func _reste_gare(i: int) -> float:
	var d: float = -(_lg.point(float(_lg._vehicules[i][1]))[0] as Vector3).z
	var sens: bool = _lg._cote(_lg.point(float(_lg._vehicules[i][1]))[0]) == signf(_lg._x_brin(true))
	if _lg is Telepherique:
		sens = (float(_lg.get("_sens")) > 0.0) == (i == 0)
	return ((_lg.longueur_h() - d) if sens else d) / maxf(_lg.vitesse, 0.5)


func _attendre() -> void:
	if _t > 1500.0:
		_verif("%s : %s : occasion de l'essayer" % [_lg.name, _e], false, "état %s, v %.1f, pannes %s, causes %s" % [_lg.etat, _v(), _noms(), str(_ex.phys.causes.keys())])
		_ex.commande("depanner")
		_suivant()
		return
	if _e in ["refus", "hasard", "cout"]:
		if _lg.vaetvient() and _lg.get("_phase") != "route" or _v() < 0.9 * _lg.vitesse:
			return
		call("_essai_" + _e)
		_suivant()
		return
	var va: bool = _lg.vaetvient()
	var utile: bool = {"devire": not va and not _lg.teleski(), "survitesse": not va, "vitesse_entree": va and not _lg is Funival,
		"chute": not va and not _lg.funitel() and _ex.groupe in ["tsd", "tsf", "tk", "tkd"], "usager_hors_trace": _lg.teleski(), "pince": _ex.groupe in ["tsd", "tcd", "tkd"] and not _lg.navette(),
		"passagers": _ex.groupe in ["tcd", "3s", "tph"], "rafale": _ex.groupe in ["tcd", "3s", "tph", "tsd", "tsf"],
		"vent_fort": true}.get(_e, true)
	if not utile:
		_suivant()
		return
	if _ex.pannes.is_empty() and _ex.phys.causes.is_empty() and _lg.etat == "marche" and _v() > 0.95 * _lg.vitesse and _embarquer() and _ex.phys.angle_t < 0.06 and _t > 8.0:
		_poser()


func _noms() -> String:
	return str(_ex.pannes.map(func(p: Dictionary) -> String: return String(p["id"])))


func _poser() -> void:
	_phase = "mesurer"
	_t = 0.0
	_m = {"v0": _v(), "a": 0.0, "ang": 0.0, "phi": 0.0, "vmax": 0.0, "vmin": INF, "msg": -1.0, "fin": -1.0, "recul": 0.0, "id": _e, "onde": 0.0, "rab": 0.0, "autres": {}}
	_v_prec = _v()
	_ex.suivie = true
	var ph: PhysiquePannes = _ex.phys
	match _e:
		"calme":
			_m["id"] = ""
		"passagers", "rafale":
			_m["id"] = "balancement"
			if _e == "rafale":
				# (rafales sous le seuil de ralentissement de la ligne, en travers de la ligne)
				var x: Vector3 = _lg.global_basis.x
				var s: Vector2 = ExploitationRemontee.SEUILS_VENT.get(_ex.groupe, Vector2(14.0, 19.0))
				Meteo.vent_force = [s.x * 0.65, fposmod(rad_to_deg(atan2(x.x, -x.z)) - 180.0, 360.0), s.x * 0.97]
				Meteo._calculer()
			var c: Dictionary = {"t": 0.0, "menu": true, "reparee": false, "veh": _mon_i, "kind": 1 if _e == "rafale" else 2}
			ph.causes["balancement"] = c
			ph._commencer_balancement(c)
			_m["pax"] = ph._pax(_mon_i)
		"urgence":
			_m["id"] = ""
			_ex._arret_panne = true
			_lg.arret_urgence()
		"chute":
			_ex.declencher("chute")
		"surchauffe", "pression_huile":
			_ex.declencher(_e, false, false)
		_:
			var r: String = _ex.commande("panne", _e)
			if r != "":
				print("PHYS %s : %s refusée : %s" % [_lg.name, _e, r])
				_suivant()


func _mesurer(dt: float) -> void:
	var v: float = _v()
	var ph: PhysiquePannes = _ex.phys
	if _t > 0.05:
		_m["a"] = maxf(_m["a"], (_v_prec - v) / dt)
	_v_prec = v
	_m["vmax"] = maxf(_m["vmax"], v)
	_m["recul"] = maxf(_m["recul"], _lg.v_recul)
	_m["rab"] = float(_m["rab"]) + _lg.v_recul * dt
	_m["onde"] = maxf(_m["onde"], _lg._onde_amp)
	if _mon_i >= 0 and _mon_i < _lg._vehicules.size():
		var w: VehiculeRemontee = _lg._vehicules[_mon_i][0]
		_m["ang"] = maxf(_m["ang"], absf(rad_to_deg(w.psi)))
		_m["phi"] = maxf(_m["phi"], absf(rad_to_deg(w.phi)))
	for p in _ex.pannes:
		if String(p["id"]) != String(_m["id"]):
			_m["autres"][String(p["id"])] = ph.detail(String(p["id"]), p, false) if not _m["autres"].has(String(p["id"])) else _m["autres"][String(p["id"])]
	if _sorties != "":
		_photographier()
		if _phase != "mesurer" or _lg == null:
			return
	var active: bool = _ex.a_panne(String(_m["id"]))
	if active and float(_m["msg"]) < 0.0:
		_m["msg"] = _t
		_m["ang_msg"] = maxf(ph.angle_t, 0.0)
		_m["v_msg"] = v
		_m["texte"] = ph.detail(String(_m["id"]), _ex.pannes[-1], false)
		_m["figure"] = not ph._figures.is_empty()
	if float(_m["msg"]) >= 0.0:
		_m["vmin"] = minf(_m["vmin"], v)
		if not active and float(_m["fin"]) < 0.0:
			_m["fin"] = _t
			_m["ang_fin"] = ph.angle_t
	var calme: bool = _ex.pannes.is_empty() and ph.causes.is_empty() and _lg.etat == "marche"
	var en_route: bool = v > 0.95 * _lg.vitesse or _lg.vaetvient()
	if _e == "calme" and _t > 25.0 or _e != "calme" and _t > 3.0 and calme and en_route:
		_bilan()
	elif _t > 900.0:
		_verif("%s : %s : retour à la normale" % [_lg.name, _e], false, "pannes %s, causes %s, état %s, v %.2f, valeurs %s" % [_noms(), str(ph.causes), _lg.etat, v, str(ph.valeurs)])
		_ex.commande("depanner")
		_suivant()


func _bilan() -> void:
	var id: String = _m["id"]
	var msg: bool = float(_m["msg"]) >= 0.0
	var txt: String = "message à %.1f s « %s », fini à %.0f s, normal à %.0f s ; v %.2f → mini %.2f, maxi %.2f m/s ; décélération maxi %.2f m/s² ; travers %.1f°, long %.1f° ; onde %.2f m ; recul %.2f m/s, %.2f m ; autres %s" % [
		_m["msg"], _m.get("texte", ""), _m["fin"], _t, _m["v0"], _m["vmin"] if msg else _m["v0"], _m["vmax"], _m["a"], _m["ang"], _m["phi"], _m["onde"], _m["recul"], _m["rab"], str(_m["autres"])]
	var nom: String = "%s : %s" % [_lg.name, _e]
	var seuil: float = rad_to_deg(PhysiquePannes.SEUIL_TRAVERS)
	match _e:
		"calme":
			_verif(nom + " : aucun message sans cause", (_m["autres"] as Dictionary).is_empty(), txt)
		"passagers":
			_verif(nom + " : la cabine balance, puis le message", msg and rad_to_deg(float(_m["ang_msg"])) >= seuil - 0.01 and float(_m["msg"]) > 2.0, "%d passagers ; " % _m["pax"] + txt)
			_verif(nom + " : plus petite vitesse, fini une fois calmée", float(_m["vmin"]) < 0.75 * float(_m["v0"]) and rad_to_deg(float(_m.get("ang_fin", 1.0))) < seuil * 0.5 + 0.1 or _lg.vaetvient(), txt if _lg.vaetvient() else "")
			_verif(nom + " : plus rien ne pousse le pendule", _lg._vehicules[_mon_i][0].psi_sol == 0.0)
		"rafale":
			_verif(nom + " : message si et seulement si l'angle passe le seuil", msg == (float(_m["ang"]) >= seuil or float(_m["phi"]) >= rad_to_deg(PhysiquePannes.SEUIL_LONG)), txt)
			_verif(nom + " : la rafale fait bouger la cabine", float(_m["ang"]) > 2.0)
		"urgence":
			_verif(nom + " : décélération réelle sous 2,5 m/s²", float(_m["a"]) > 0.7 and float(_m["a"]) <= 2.5, txt)
			_verif(nom + " : message d'onde ou de balancement selon la mesure", _lg.vaetvient() or _m["autres"].has("pompage") == (float(_m["onde"]) >= PhysiquePannes.ONDE_SEUIL))
		"survitesse", "vitesse_entree":
			_verif(nom + " : vraie survitesse puis arrêt", msg and float(_m["vmin"]) <= 0.01 and (_e != "survitesse" or float(_m["vmax"]) >= 1.095 * float(_m["v0"]) and float(_m["vmax"]) < 1.15 * _lg.vitesse), txt)
		"devire":
			_verif(nom + " : vrai recul, borné par la sécurité", msg and float(_m["recul"]) >= 0.045 * _lg.vitesse and float(_m["recul"]) < 0.1 * _lg.vitesse, txt)
		"surchauffe":
			_verif(nom + " : l'huile monte au seuil, la vitesse baisse, l'huile redescend", msg and float(_m["msg"]) > 5.0 and (_lg.vaetvient() or absf(float(_m["vmin"]) - 0.7 * _lg.vitesse) < 0.05 * _lg.vitesse), txt)
		"pression_huile", "variateur", "coupure_reseau", "pince":
			_verif(nom + " : cause mesurée, arrêt, reprise", msg and float(_m["vmin"]) <= 0.01, txt)
		"chute", "usager_hors_trace":
			_verif(nom + " : skieur à terre, arrêt, puis relevé", msg and bool(_m.get("figure", false)) and float(_m["vmin"]) <= 0.01 and _ex.phys._figures.is_empty(), txt)
		"vent_fort":
			_verif(nom + " : le vent monte vraiment, ralentit, retombe", msg and Meteo.coup_vent == 0.0 and (_lg.vaetvient() or float(_m["vmin"]) < 0.55 * _lg.vitesse), txt)
	_suivant()


func _essai_refus() -> void:
	for id in ["orage", "givre", "f_neige_voie"]:
		if _ex.groupe in (PannesRemontees.P[id]["g"] as Array):
			var r: String = _ex.commande("panne", id)
			_verif("%s : %s refusé par grand beau" % [_lg.name, id], r != "" and _ex.pannes.is_empty(), r)


## 20 000 tirages par grand beau, en marche : ni vent, ni gel, ni orage, ni grave, jamais deux fois la même de suite.
func _essai_hasard() -> void:
	var n: Dictionary = {}
	var prec: String = ""
	var bis: int = 0
	var t0: int = Time.get_ticks_usec()
	for k in range(4000):
		var id: String = PannesRemontees.au_hasard(_ex.groupe, _ex._facteur, prec)
		bis += 1 if id == prec else 0
		prec = id
		n[id] = int(n.get(id, 0)) + 1
	var mal: Array = n.keys().filter(func(i: String) -> bool: return i == "" or i in ["vent_fort", "tempete", "orage", "givre", "f_neige_voie", "devire"] or PannesRemontees.P[i]["grav"] == "grave")
	_verif("%s : tirage par grand beau" % _lg.name, mal.is_empty() and bis == 0, "%s ; %.0f µs par tirage" % [str(n), (Time.get_ticks_usec() - t0) / 4000.0])


func _essai_cout() -> void:
	var ph: PhysiquePannes = _ex.phys
	var t0: int = Time.get_ticks_usec()
	for k in range(6000):
		ph.avancer(1.0 / 60.0, false)
	var u: float = (Time.get_ticks_usec() - t0) / 6000.0
	_verif("%s : coût par image de la ligne suivie" % _lg.name, u < 100.0, "%.1f µs pour %d véhicules" % [u, _lg._vehicules.size()])


## Suites d'images : dehors (caméra de côté, fixe par rapport au câble) puis dedans (œil d'un passager).
func _photographier() -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 20000.0
		get_root().add_child(_cam)
		DirAccess.make_dir_recursive_absolute(_sorties)
	var w: VehiculeRemontee = _lg._vehicules[_mon_i][0]
	if float(_m["msg"]) < 0.0:
		return
	var tm: float = _t - float(_m["msg"])
	var per: float = TAU * sqrt(w.longueur_pendule / 9.81)
	_dehors = tm < 1.6 * per
	if _dehors:
		var tg: Vector3 = _lg.global_basis * Vector3(0, 0, -1)
		var c: Vector3 = w.global_position + Vector3(0, -w.longueur_pendule, 0)
		_cam.make_current()
		_cam.look_at_from_position(c + tg * (22.0 if w.famille == "cabine_tph" else 13.0) + Vector3(0, 1.0, 0), c + Vector3(0, 1.0, 0), Vector3.UP)
	else:
		# (œil d'un passager, attaché à la suspente : c'est le paysage qui penche)
		var o: Transform3D = Transform3D(w._susp.global_basis, w.global_position + w._susp.global_basis * Vector3(0, -w.longueur_pendule, 0))
		_cam.near = 0.05
		_cam.global_transform = o * Transform3D(Basis.from_euler(Vector3(-0.08, 0.35, 0.0)), Vector3(0.0, 0.1, 0.5))
		_cam.make_current()
	var k: int = int(tm / (per / 5.0))
	if k > _img and k <= 18 and not (k == 8):
		_img = k
		get_root().get_texture().get_image().save_png("%s/%s_%02d_%s_%+05.1f.png" % [_sorties, _lg.name, k, "dehors" if _dehors else "dedans", rad_to_deg(w.psi)])
	if k > 18:
		_img = 0
		print("PHYS images %s : travers maxi %.1f°, %s" % [_lg.name, _m["ang"], _m.get("texte", "")])
		_ex.commande("depanner")
		_suivant()
