## Trains d'une station : la voie est posée, les rames roulent selon l'horaire, ne se croisent que sur un évitement,
## et un piéton monté à bord à l'arrêt est emporté jusqu'à l'arrêt suivant.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_trains.gd -- --mode=normal --depart=domaine \
##       --heure-jeu=2026-02-15T11:00 --station=X.cimes
## Sortie : « [OK] / [ECHEC] … » par contrôle, puis « BANC_TRAINS OK » ou « BANC_TRAINS ECHEC ».
## Tour de ligne (au lieu de la première rame à quai, choisie par l'heure réelle) :
##   … --ligne=CLÉ --tour      le piéton fait le tour complet de cette ligne dans une rame : chaque tronçon, montée puis
##   … --toutes-lignes         descente ; ou de toutes les lignes de la station, l'une après l'autre
##   … --pas=0.0333            seconde d'horaire par image (défaut 1/60 : un joueur à 60 images par seconde)
## Toujours : profil en long sans cassure (rayon de raccordement vertical), quais et bâtiments hors du gabarit de toutes
## les voies, et — si le décor a des routes — un passage à niveau traversé par une rame : barrières levées et feux
## éteints avant, feux et sonnerie puis barrières baissées à l'approche, baissées au passage, relevées après.
## L'horaire est alors mené par le banc, image par image (horloge simulée : avec --fixed-fps le tour va aussi vite que la
## machine calcule, et le résultat ne dépend plus de l'heure ni de la charge). Une ligne « TRONCON … » par tronçon :
## mêmes seuils que le contrôle « emporté jusqu'à l'arrêt suivant », plus la dérive du piéton dans la voiture.
extends SceneTree
const TrainsDomaine: GDScript = preload("res://cimes/trains_domaine.gd")
var _main: Node
var _trains: Node = null
var _ok: bool = true
var _f: int = 0
var _phase: int = 0
var _rame: Dictionary = {}
var _voiture: Node3D = null
var _s_depart: float = 0.0
var _attente: int = 0
var _debut_ms: int = 0           # (les rames suivent l'heure réelle : les délais du banc aussi)
var _pire_local: float = 0.0
var _sortie: String = ""
# ce que le joueur lit en haut de l'écran pendant le trajet (ligne d'information : « N km/h · N m · … »)
var _kmh_max: int = 0
var _alt_lue_0: int = -99999
var _alt_lue: int = 0
var _y_0: float = 0.0
var _v_rame_max: float = 0.0
var _info_vue: String = ""
# pupitre : étapes en temps réel
var _pup: int = 0
var _pup_ms: int = 0
var _s_arret: float = 0.0
# tour de ligne (--tour, --toutes-lignes) : horloge de l'horaire menée par le banc
var _tour: bool = false
var _pas_sim: float = 1.0 / 60.0
var _t_sim: float = 0.0
var _a_faire: Array = []         # lignes dont le tour reste à faire
var _etape: int = 0              # 0 approche · 1 posé, à quai · 2 en route
var _n_troncons: int = 0
var _fautifs: Array = []
var _loc_depart: Vector3 = Vector3.ZERO
var _loc_tour: Vector3 = Vector3.ZERO
var _replace: int = 0            # fois où il a fallu le reposer dans la voiture pendant ce tour
var _portes_prec: float = 1.0
var _derive_max: float = 0.0
var _f_tour: int = 0
var _boite_decor: BoxShape3D = null
var _requete_decor: PhysicsShapeQueryParameters3D = null
var _decor_vu: Dictionary = {}   # « chemin du corps#forme » → [description, abscisse la plus basse, la plus haute]


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_TRAINS " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _tick() -> void:
	_f += 1
	if Time.get_ticks_msec() > (600 if _tour else 40) * 60 * 1000:
		_verif("banc terminé dans le temps", false, "phase %d" % _phase)
		_fin()
		return
	if _phase == 0:
		_trains = _main.get_node_or_null("Trains")
		if _trains == null or not _trains.pret or _main.skieur == null or not _main.skieur.actif:
			if Time.get_ticks_msec() > 6 * 60 * 1000:
				_verif("trains posés", false, "rien après 6 minutes")
				_fin()
			return
		_verif("trains posés", not _trains.lignes.is_empty() and not _trains.rames.is_empty(),
			"%d lignes, %d rames" % [_trains.lignes.size(), _trains.rames.size()])
		if not _ok:
			_fin()
			return
		_controler_horaires()
		_controler_voie()
		_phase = 30
		_debut_ms = Time.get_ticks_msec()
		return
	if _phase == 30 or _phase == 31:
		if _essai_passage():
			_phase = 1
			_debut_ms = 0
			_trains.instant_fige = NAN
			_preparer_tour()
		return
	if _phase == 10:
		_tour_de_ligne()
		return
	if _phase == 1:
		# une rame à quai, portes ouvertes : le piéton est posé dans sa première voiture
		for r in _trains.rames:
			var e: Dictionary = r["etat"]
			if not e.is_empty() and float(e["portes"]) >= 1.0:
				_rame = r
				break
		_attente += 1
		if _rame.is_empty():
			if _debut_ms == 0:
				_debut_ms = Time.get_ticks_msec()
			if Time.get_ticks_msec() - _debut_ms > 12 * 60 * 1000:
				_verif("une rame à quai", false, "aucune en 12 minutes")
				_fin()
			return
		_voiture = _rame["voitures"][0]["noeud"]
		_s_depart = float(_rame["etat"]["s"])
		var sk: Node = _main.skieur
		if sk.chausse:
			sk.chausse = false
		sk.velocity = Vector3.ZERO
		# une rame loin du joueur n'est ni posée ni solide : on s'en approche d'abord (tenu au-dessus d'elle le temps
		# qu'elle le soit), puis on se pose sur son plancher
		if not bool(_rame.get("vue", false)) or (_rame["voitures"][0]["corps"] as StaticBody3D).collision_layer == 0:
			var l0: Dictionary = _rame["ligne"]
			sk.global_position = _trains.point_voie(l0, _s_depart, _rame["etat"]["evite"]) + Vector3(0.0, 12.0, 0.0)
			_main.collisions.assurer_autour(sk.global_position)
			_rame = {}
			return
		sk.global_position = _voiture.to_global(Vector3(0.0, float(_rame["ligne"]["plancher"]) + 0.05, 0.0))
		_main.collisions.assurer_autour(sk.global_position)
		_verif("une rame à quai", true, "%s, abscisse %.0f m" % [_rame["ligne"]["cle"], _s_depart])
		_phase = 2
		_attente = 0
		_debut_ms = Time.get_ticks_msec()
		return
	if _phase == 3:
		_pupitre()
		return
	if _phase == 2:
		_attente += 1
		var sk2: Node3D = _main.skieur
		var loc: Vector3 = _voiture.to_local(sk2.global_position)
		var e2: Dictionary = _rame["etat"]
		if _attente > 120 and _pire_local <= 0.0 and _sortie == "":
			var hors: float = maxf(absf(loc.x) - 1.35, maxf(maxf(loc.z - 6.7, -9.3 - loc.z), absf(loc.y - float(_rame["ligne"]["plancher"])) - 0.5))
			if hors > 0.0 or sk2.support != _voiture:
				_sortie = ", sorti à l'abscisse %.0f m : %s, support=%s" % [float(e2["s"]), loc.snappedf(0.01), sk2.support]
		if _attente > 120:
			_pire_local = maxf(_pire_local, maxf(absf(loc.x) - 1.35, maxf(maxf(loc.z - 6.7, -9.3 - loc.z), absf(loc.y - float(_rame["ligne"]["plancher"])) - 0.5)))
		if _attente == 120:
			_verif("le piéton tient sur le plancher", sk2.support == _voiture and absf(loc.y - float(_rame["ligne"]["plancher"])) < 0.3,
				"support=%s, à %s dans la voiture, couche du corps %d, %d formes" % [sk2.support, loc.snappedf(0.01),
					(_rame["voitures"][0]["corps"] as StaticBody3D).collision_layer, (_rame["voitures"][0]["corps"] as Node).get_child_count()])
		# caméra en orbite (3e personne) : elle sort de la voiture, les caisses de sa rame ne l'arrêtent pas
		# (retour d'essai du 16/12/2026)
		if _attente == 150:
			sk2.set("premiere_personne", false)
			sk2.set("cam_dist", 9.0)
			sk2.set("cam_pitch", -0.25)
		if _attente == 420:
			var cam: Camera3D = sk2.get("camera")
			var lc: Vector3 = _voiture.to_local(cam.global_position)
			var dehors: bool = absf(lc.x) > float(_rame["ligne"]["desc"]["largeur"]) * 0.5 + 0.05 or lc.y > float(_rame["ligne"]["desc"]["hauteur"]) + 0.05 \
				or absf(lc.z) > float(_rame["ligne"]["desc"]["longueur_caisse"]) * 0.7
			var bras: SpringArm3D = sk2.get("bras")
			_verif("caméra en orbite hors de la voiture", dehors,
				"caméra à %s dans la voiture, bras %.1f m sur 9" % [lc.snappedf(0.01), bras.get_hit_length()])
		var lu: Array = _lire_info()
		if not lu.is_empty():
			if _alt_lue_0 == -99999 and _attente > 60:
				_alt_lue_0 = lu[1]
				_y_0 = sk2.global_position.y
			_alt_lue = lu[1]
			if int(lu[0]) > _kmh_max:
				_kmh_max = lu[0]
				_info_vue = String(_main.commandes_skieur._info.text)
		_v_rame_max = maxf(_v_rame_max, absf(float(e2["v"])))
		# arrivé à l'arrêt suivant : parti d'au moins 100 m, portes rouvertes
		if absf(float(e2["s"]) - _s_depart) > 100.0 and float(e2["portes"]) >= 1.0:
			var dy: float = sk2.global_position.y - _y_0
			_verif("vitesse affichée en haut de l'écran : celle de la rame", absf(_kmh_max - _v_rame_max * 3.6) <= 2.0,
				"%d km/h lus au plus, la rame a roulé à %.0f km/h au plus ; texte lu : « %s »" % [_kmh_max, _v_rame_max * 3.6, _info_vue])
			_verif("altitude affichée en haut de l'écran : elle suit le trajet", absf(float(_alt_lue - _alt_lue_0) - dy) <= 2.0,
				"lue %d m au départ, %d m à l'arrivée ; le piéton a changé d'altitude de %+.1f m" % [_alt_lue_0, _alt_lue, dy])
			_verif("emporté jusqu'à l'arrêt suivant", sk2.support == _voiture and _pire_local <= 0.0,
				"%.0f m parcourus, support=%s, à %s dans la voiture, pire sortie %.2f m" % [
					absf(float(e2["s"]) - _s_depart), sk2.support, loc.snappedf(0.01), _pire_local] + _sortie)
			_phase = 3
			_debut_ms = Time.get_ticks_msec()
			return
		if Time.get_ticks_msec() - _debut_ms > 15 * 60 * 1000:
			_verif("emporté jusqu'à l'arrêt suivant", false, "pas arrivé en 15 minutes, abscisse %.0f" % float(e2["s"]))
			_fin()


# --- tour de ligne ---------------------------------------------------------------------------------------------------

func _preparer_tour() -> void:
	var cle: String = ""
	var toutes: bool = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			cle = a.trim_prefix("--ligne=")
		elif a == "--toutes-lignes":
			toutes = true
		elif a.begins_with("--pas="):
			_pas_sim = clampf(float(a.trim_prefix("--pas=")), 0.001, 0.2)
	if not toutes and not (cle != "" and "--tour" in OS.get_cmdline_user_args()):
		return
	_tour = true
	var cles: PackedStringArray = PackedStringArray()
	for l in _trains.lignes:
		cles.append(String(l["cle"]))
		if toutes or String(l["cle"]) == cle:
			_a_faire.append(l)
	_verif("tour de ligne : ligne trouvée", not _a_faire.is_empty(), "« %s » ; lignes de la station : %s" % [cle, ", ".join(cles)])
	if _a_faire.is_empty():
		_fin()
		return
	_t_sim = Time.get_unix_time_from_system()
	_phase = 10
	_etape = -1


## Le piéton (hors == 0 : dans la voiture) — même mesure et mêmes cotes que le contrôle « emporté jusqu'à l'arrêt suivant ».
func _hors(loc: Vector3) -> float:
	return maxf(absf(loc.x) - 1.35, maxf(maxf(loc.z - 6.7, -9.3 - loc.z), absf(loc.y - float(_rame["ligne"]["plancher"])) - 0.5))


func _nom_arret(l: Dictionary, s: float) -> String:
	var mieux: String = ""
	var d: float = INF
	for st in l["stops"]:
		if absf(float(st["s"]) - s) < d:
			d = absf(float(st["s"]) - s)
			mieux = String(st["nom"])
	return mieux if mieux != "" else "%.0f m" % s


func _tour_de_ligne() -> void:
	var sk: Node3D = _main.skieur
	if _etape == -1:
		# ligne suivante : sa première rame, mise au terminus bas, portes ouvertes (6 s après son arrivée)
		if _a_faire.is_empty():
			print("TOUR : %d tronçons parcourus, %d fautifs%s ; dérive la plus forte sur un tronçon %.3f m" % [_n_troncons, _fautifs.size(),
				(" — " + " | ".join(_fautifs)) if not _fautifs.is_empty() else "", _derive_max])
			_fin()
			return
		var l: Dictionary = _a_faire.pop_front()
		_rame = {}
		for r in _trains.rames:
			if r["ligne"] == l:
				_rame = r
				break
		if _rame.is_empty():
			_verif("%s : une rame" % l["cle"], false, "aucune")
			return
		_voiture = _rame["voitures"][0]["noeud"]
		_t_sim = 2.0 * float(l["T"]) + TrainsDomaine.TERMINUS_S + 6.0 - float(_rame["phase"]) + float(l["retard"])
		_trains.instant_fige = _t_sim
		_etape = 0
		_attente = 0
		_replace = 0
		return
	var l1: Dictionary = _rame["ligne"]
	var e: Dictionary = _rame["etat"]
	if _etape == 0:
		# (une rame loin du joueur n'est ni posée ni solide : on s'en approche d'abord, l'horaire arrêté)
		_attente += 1
		if sk.chausse:
			sk.chausse = false
		sk.velocity = Vector3.ZERO
		if e.is_empty() or not bool(_rame.get("vue", false)) or (_rame["voitures"][0]["corps"] as StaticBody3D).collision_layer == 0 \
				or float(e["portes"]) < 1.0 or _attente < 30:
			if not e.is_empty():
				sk.global_position = _trains.point_voie(l1, float(e["s"]), e["evite"]) + Vector3(0.0, 12.0, 0.0)
				sk.support = null
				_main.collisions.assurer_autour(sk.global_position)
			if _attente > 3600:
				_verif("%s : rame posée au terminus" % l1["cle"], false, "pas en 3600 images")
				_etape = -1
			return
		sk.global_position = _voiture.to_global(Vector3(0.0, float(l1["plancher"]) + 0.05, 0.0))
		_main.collisions.assurer_autour(sk.global_position)
		_etape = 1
		_attente = 0
		return
	var loc: Vector3 = _voiture.to_local(sk.global_position)
	if _etape == 1:
		# posé : deux secondes pour tenir sur le plancher, l'horaire arrêté
		_attente += 1
		if _attente < 120:
			return
		_verif("%s : le piéton tient sur le plancher au terminus" % l1["cle"], sk.support == _voiture and absf(loc.y - float(l1["plancher"])) < 0.3,
			"support=%s, à %s dans la voiture" % [sk.support, loc.snappedf(0.01)])
		_etape = 2
		_s_depart = float(e["s"])
		_loc_depart = loc
		_loc_tour = loc
		_portes_prec = 1.0
		_pire_local = 0.0
		_sortie = ""
		_attente = 0
		_f_tour = 0
		return
	# en route : l'horaire avance d'un pas par image
	_t_sim += _pas_sim
	_trains.instant_fige = _t_sim
	_f_tour += 1
	var portes: float = float(e["portes"])
	var hors: float = _hors(loc)
	if _f_tour % 4 == 0:
		_sonder_decor(float(e["s"]))
	if portes <= 0.0:
		if _portes_prec > 0.0:
			# portes fermées : le tronçon commence
			_s_depart = float(e["s"])
			_loc_depart = loc
			_pire_local = 0.0
			_sortie = ""
		if (hors > 0.0 or sk.support != _voiture) and _sortie == "":
			_sortie = ", sorti à l'abscisse %.0f m : %s, support=%s" % [float(e["s"]), loc.snappedf(0.01), sk.support]
		_pire_local = maxf(_pire_local, hors)
	elif portes >= 1.0 and _portes_prec < 1.0 and absf(float(e["s"]) - _s_depart) > 1.0:
		# portes rouvertes à l'arrêt suivant : le tronçon est jugé
		_n_troncons += 1
		var tenu: bool = sk.support == _voiture and _pire_local <= 0.0 and _sortie == ""
		var sens: String = "montée" if float(e["s"]) > _s_depart else "descente"
		var nom: String = "%s %s %s → %s (%.0f → %.0f m)" % [l1["cle"], sens, _nom_arret(l1, _s_depart), _nom_arret(l1, float(e["s"])), _s_depart, float(e["s"])]
		var d: Vector3 = loc - _loc_depart
		if tenu:
			_derive_max = maxf(_derive_max, Vector2(d.x, d.z).length())
		print("TRONCON %s : %s, dérive dans la voiture x %+.3f z %+.3f y %+.3f m (de %s à %s), pire sortie %.2f m%s" % [nom,
			"tenu" if tenu else "FAUTIF", d.x, d.z, d.y, _loc_depart.snappedf(0.001), loc.snappedf(0.001), _pire_local, _sortie])
		if not tenu:
			_fautifs.append(nom)
			_ok = false
			# reposé dans la voiture, portes ouvertes : les tronçons suivants sont contrôlés aussi
			sk.velocity = Vector3.ZERO
			sk.global_position = _voiture.to_global(Vector3(0.0, float(l1["plancher"]) + 0.05, 0.0))
			_main.collisions.assurer_autour(sk.global_position)
			_replace += 1
		if float(e["s"]) < float(l1["stops"][0]["s"]) + 1.0 and sens == "descente":
			var dt: Vector3 = loc - _loc_tour
			print("LIGNE %s : tour fait en %d images (%.0f s d'horaire), %d fois reposé dans la voiture, dérive sur le tour x %+.3f z %+.3f m%s" % [
				l1["cle"], _f_tour, _f_tour * _pas_sim, _replace, dt.x, dt.z, "" if _replace == 0 else " (depuis le dernier tronçon tenu seulement : reposé)"])
			_dire_decor(l1)
			_etape = -1
	_portes_prec = portes
	if _f_tour * _pas_sim > float(l1["C"]) + 120.0:
		_verif("%s : tour terminé" % l1["cle"], false, "pas revenu au terminus bas après un cycle, abscisse %.0f m" % float(e["s"]))
		_etape = -1


## Décor (couche du décor : édifices, gares, ouvrages) dans le gabarit de la voiture du piéton, de 0,05 à 2,3 m au-dessus
## du plancher : relevé pour information (portes fermées, le décor n'arrête plus le passager) — une voie qui traverse un
## bâtiment se lit ici, avec la clé de l'édifice et la pièce touchée.
func _sonder_decor(s: float) -> void:
	var l: Dictionary = _rame["ligne"]
	if _boite_decor == null:
		_boite_decor = BoxShape3D.new()
		_requete_decor = PhysicsShapeQueryParameters3D.new()
		_requete_decor.shape = _boite_decor
		_requete_decor.collision_mask = CollisionsJeu.COUCHE_DECOR
	_boite_decor.size = Vector3(float(l["desc"]["largeur"]) - 0.2, 2.25, 16.0)
	_requete_decor.transform = _voiture.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, float(l["plancher"]) + 1.175, -1.3))
	for h in _voiture.get_world_3d().direct_space_state.intersect_shape(_requete_decor, 16):
		var co: CollisionObject3D = h["collider"] as CollisionObject3D
		if co == null:
			continue
		var forme: Node = co.shape_owner_get_owner(co.shape_find_owner(int(h["shape"]))) as Node
		var id: String = "%s#%d" % [co.get_path(), int(h["shape"])]
		if _decor_vu.has(id):
			_decor_vu[id][1] = minf(float(_decor_vu[id][1]), s)
			_decor_vu[id][2] = maxf(float(_decor_vu[id][2]), s)
			continue
		var quoi: String = String(co.get_path())
		var ed: Node = _main.get_node_or_null("Edifices")
		if ed != null and ed.get("edifices") != null:
			for x in ed.get("edifices"):
				if x["noeud"] == co.get_parent():
					quoi = "édifice « %s »" % x["cle"]
		if forme is CollisionShape3D:
			var cs: CollisionShape3D = forme
			quoi += ", forme n° %d : %s au centre %s (repère du corps)" % [cs.get_index(), cs.shape.get_class(), cs.position.snappedf(0.01)]
			if cs.shape is BoxShape3D:
				quoi += ", boîte %s" % (cs.shape as BoxShape3D).size.snappedf(0.01)
		_decor_vu[id] = [quoi, s, s]


func _dire_decor(l: Dictionary) -> void:
	for id in _decor_vu:
		var d: Array = _decor_vu[id]
		print("DECOR %s, abscisses %.0f à %.0f m : %s" % [l["cle"], d[1], d[2], d[0]])
	if _decor_vu.is_empty():
		print("DECOR %s : aucun décor dans le gabarit de la voiture" % l["cle"])
	_decor_vu = {}


## Pupitre du train, par les gestes du joueur : à bord, le bouton PUPITRE est là ; pressé, il ouvre le pupitre de la
## ligne de la rame ; rame lancée, il lit sa vitesse et son prochain arrêt ; ARRÊT l'immobilise, DÉPART la relance,
## PETITE la tient à la petite vitesse. Délais en temps réel (les rames suivent l'heure réelle).
func _pupitre() -> void:
	var cs: Node = _main.get("commandes_skieur")
	var pt: Node = cs.get("poste_train") if cs != null else null
	var l: Dictionary = _rame["ligne"]
	var e: Dictionary = _rame["etat"]
	var v: float = absf(float(e["v"]))
	var depuis: float = (Time.get_ticks_msec() - _pup_ms) / 1000.0
	if Time.get_ticks_msec() - _debut_ms > 12 * 60 * 1000:
		_verif("pupitre : essai terminé", false, "étape %d après 12 minutes" % _pup)
		_fin()
		return
	match _pup:
		0:
			var b: Button = cs.get("_b_poste") if cs != null else null
			if pt == null or b == null:
				_verif("pupitre de train à bord", false, "pas de pupitre de train dans le jeu")
				_fin()
				return
			# (le bouton suit le joueur deux fois par seconde)
			if not b.visible and Time.get_ticks_msec() - _debut_ms < 3000:
				return
			_verif("à bord : le bouton PUPITRE est affiché", b.visible)
			b.button_pressed = true
			_verif("PUPITRE pressé : le pupitre du train s'ouvre, sur la ligne de la rame", pt.visible and pt.get("ligne") == l,
				"visible %s, ligne « %s »" % [pt.visible, String((pt.get("ligne") as Dictionary).get("nom", ""))])
			if not (b.visible and pt.visible):
				_fin()
				return
			_pup = 1
		1:
			# rame lancée à sa vitesse de ligne
			if v < 0.9 * float(l["v_ligne"]):
				return
			var lu: Dictionary = pt.call("lecture")
			_verif("pupitre : vitesse de la rame et prochain arrêt", absf(float(lu["vitesse"]) - v) < 0.1 and String(lu["arret"]) != "" and bool(lu["a_bord"]),
				"%.0f km/h, %s, « %s »" % [float(lu["vitesse"]) * 3.6, lu["etat"], lu["arret"]])
			(pt.get("b_arret") as Button).pressed.emit()
			_pup_ms = Time.get_ticks_msec()
			_pup = 2
		2:
			if depuis < 11.0:
				return
			_s_arret = float(e["s"])
			_pup_ms = Time.get_ticks_msec()
			_pup = 3
		3:
			if depuis < 4.0:
				return
			var lu3: Array = _lire_info()
			_verif("ARRÊT : la rame s'immobilise en pleine voie, le joueur à bord", v == 0.0 and absf(float(e["s"]) - _s_arret) < 0.01 and _main.skieur.support == _voiture
					and not lu3.is_empty() and int(lu3[0]) == 0,
				"vitesse %.2f m/s, %.2f m parcourus en 4 s, en haut de l'écran « %s », pupitre « %s »" % [v, absf(float(e["s"]) - _s_arret),
					String(cs._info.text), (pt.call("lecture") as Dictionary)["etat"]])
			_pup_ms = Time.get_ticks_msec()
			if bool((pt.call("lecture") as Dictionary)["tunnel"]):
				_verif("PORTES : refusées en tunnel", (pt.get("b_portes") as Button).disabled)
				(pt.get("b_depart") as Button).pressed.emit()
				_pup = 4
				return
			(pt.get("b_portes") as Button).pressed.emit()
			_pup = 30
		30:
			# portes ouvertes en pleine voie, puis DÉPART : elles se referment avant que la rame bouge
			if depuis < 4.0:
				return
			_verif("PORTES : ouvertes en pleine voie, rame immobile", float(e["portes"]) > 0.95 and v == 0.0 and _main.skieur.support == _voiture,
				"ouverture %.2f, « %s »" % [float(e["portes"]), (pt.call("lecture") as Dictionary)["etat"]])
			_s_arret = float(e["s"])
			(pt.get("b_depart") as Button).pressed.emit()
			_pup_ms = Time.get_ticks_msec()
			_pup = 31
		31:
			if float(e["portes"]) > 0.0 and depuis < 8.0:
				if absf(float(e["s"]) - _s_arret) > 0.05:
					_verif("DÉPART : portes fermées avant de rouler", false, "%.2f m parcourus portes ouvertes" % absf(float(e["s"]) - _s_arret))
					_fin()
				return
			_verif("DÉPART : portes fermées avant de rouler", float(e["portes"]) <= 0.0, "fermées en %.1f s" % depuis)
			_pup_ms = Time.get_ticks_msec()
			_pup = 4
		4:
			if depuis < 11.0:
				return
			_verif("DÉPART : la rame repart", v > 0.5 and _main.skieur.support == _voiture, "%.1f m/s onze secondes après" % v)
			(pt.get("_crans")[0] as Button).pressed.emit()
			_pup_ms = Time.get_ticks_msec()
			_pup = 5
		5:
			# (hors d'un arrêt : la vitesse de l'horaire y passe par zéro)
			if depuis < 11.0 or float(e["portes"]) > 0.0:
				return
			var v_att: float = float(l["v_ligne"]) * float(LigneRemontee.CRANS[0])
			if v < 0.5 * v_att and depuis < 90.0:
				return
			var lu5: Array = _lire_info()
			_verif("PETITE vitesse : la rame roule à la consigne", v <= v_att + 0.05 and v > 0.5 * v_att and not lu5.is_empty() and absf(int(lu5[0]) - v * 3.6) <= 1.0,
				"%.1f km/h pour %.1f km/h au plus, en haut de l'écran « %s »" % [v * 3.6, v_att * 3.6, String(cs._info.text)])
			(pt.get("_crans")[LigneRemontee.CRANS.size() - 1] as Button).pressed.emit()
			_fin()


## [km/h, altitude] lus dans la ligne d'information du haut de l'écran (« 27 km/h · 2 210 m · … ») ; [] si elle est vide.
func _lire_info() -> Array:
	var cs: Node = _main.get("commandes_skieur")
	if cs == null or cs.get("_info") == null:
		return []
	var parts: PackedStringArray = String(cs._info.text).split(" · ")
	if parts.size() < 2 or not parts[0].ends_with(" km/h") or not parts[1].ends_with(" m"):
		return []
	return [int(parts[0].trim_suffix(" km/h")), int(parts[1].trim_suffix(" m"))]


## Vitesse la plus forte : celle de la ligne (description de la rame, sinon crémaillère/adhérence), ou celle que
## permet le plus long intervalle entre deux arrêts s'il est trop court pour l'atteindre ; à 3 % près, plus ce que la
## différence centrée sur une seconde perd au sommet d'un démarrage suivi d'un freinage (a/4). Avant : un seuil fixe
## de 3 m/s, puis 1 m/s — le petit train d'Émosson, 10 km/h dans son complément, sortait en échec à 2,8 m/s alors que
## son horaire était juste.
func _controler_horaires() -> void:
	for l in _trains.lignes:
		var c: Dictionary = _trains.controler(l)
		var stops: Array = l["stops"]
		var plus_long: float = 0.0
		for k in range(stops.size() - 1):
			plus_long = maxf(plus_long, float(stops[k + 1]["s"]) - float(stops[k]["s"]))
		var v_att: float = minf(float(l["v_ligne"]), sqrt(TrainsDomaine.ACCELERATION * plus_long))
		var v_max: float = c["v_max"]
		_verif("%s : horaire tenu" % l["cle"], not bool(c["hors"]) and absf(v_max - v_att) <= 0.03 * v_att + 0.25 * TrainsDomaine.ACCELERATION and v_max < 20.0,
			"%d rames, cycle %.0f s, %d arrêts, %d évitements, %.2f m/s au plus pour %.2f m/s attendus" % [l["n_rames"], l["C"],
				stops.size(), (l["boucles"] as Array).size(), v_max, v_att])
		_verif("%s : croisements sur évitement" % l["cle"], String(c["conflit"]) == "", c["conflit"])


# --- voie, quais, passages à niveau ------------------------------------------------------------------------------------

## Profil en long : rayon de raccordement vertical le plus court (sur ±10 m) au moins celui de la ligne, et pas de
## cassure d'un pas au suivant (essai à l'écran du 15/12/2026 : « tes rails forment des angles quand il y a une
## variation de pente »). Quais et bâtiments : hors du gabarit de toutes les voies.
func _controler_voie() -> void:
	for l in _trains.lignes:
		var r_min: float = TrainsDomaine.RAYON_MIN_CREM if l["cremaillere"] else TrainsDomaine.RAYON_MIN_ADH
		var rv: Array = _trains.rayon_vertical_min(l)
		var cm: Array = _trains.cassure_max(l)
		_verif("%s : profil en long sans cassure" % l["cle"], float(rv[0]) >= r_min and float(cm[0]) <= 1.5 * TrainsDomaine.PAS / r_min,
			"rayon vertical le plus court %.0f m (abscisse %.0f, %.0f m demandés), plus forte cassure %.4f (abscisse %.0f)" % [
				float(rv[0]), float(rv[1]), r_min, float(cm[0]), float(cm[1])])
	var fautes: Array = _trains.controler_quais()
	var det: PackedStringArray = PackedStringArray()
	for f in fautes:
		det.append("%s : %.2f m en %s" % [f[0], float(f[1]), (f[2] as Vector3).snappedf(0.1)])
	_verif("quais et bâtiments hors du gabarit des voies", fautes.is_empty(),
		("%d contrôlés" % _trains._geo_quais.size()) if fautes.is_empty() else "; ".join(det))
	for q in _trains.quais_corriges:
		print("        (corrigé) ", q)


var _pn: Dictionary = {}
var _pn_t: Array = []            # [entrée de la rame sur le passage, sortie, fin de l'essai]
var _pn_vu: Dictionary = {}


## Un passage à niveau traversé par une rame, l'horaire mené par le banc (0,25 s par image). Rend vrai une fois fini.
func _essai_passage() -> bool:
	if _phase == 30:
		if not _trains.passages_cherches:
			if Time.get_ticks_msec() - _debut_ms > 4 * 60 * 1000:
				_verif("passages à niveau cherchés", not DecorPC.disponible(), "routes du décor pas lues en 4 minutes")
				return true
			return false
		_verif("passages à niveau posés", true, "%d" % _trains.passages.size())
		if _trains.passages.is_empty():
			return true
		# la première entrée d'une rame sur le passage, au moins une annonce et 20 s plus tard, sans demande 12 s avant
		# l'annonce
		var maintenant: float = Time.get_unix_time_from_system()
		for pn in _trains.passages:
			var l: Dictionary = pn["l"]
			for r in _trains.rames:
				if r["ligne"] != l:
					continue
				for iv in pn["occupe"]:
					var t_e: float = float(iv[0]) - float(r["phase"]) + float(l["retard"])
					while t_e < maintenant + 60.0:
						t_e += float(l["C"])
					var t_s: float = t_e + float(iv[1]) - float(iv[0])
					if not _trains._pn_demande(pn, t_e - TrainsDomaine.PN_ANNONCE_S - 12.0) and _pn.is_empty():
						_pn = pn
						_pn_t = [t_e, t_s, t_s + TrainsDomaine.PN_COURSE + 8.0]
		if _pn.is_empty():
			_verif("passage à niveau : une rame le traverse", false, "aucune entrée libre sur un cycle")
			return true
		# le piéton à côté du passage : la caméra y est, les nœuds y sont animés
		var sk: Node3D = _main.skieur
		sk.global_position = (_pn["p"] as Vector3) + Vector3(12.0, 2.0, 12.0)
		_main.collisions.assurer_autour(sk.global_position)
		# (10 s de plus : l'état d'avant, à l'heure réelle, a le temps de retomber)
		_trains.instant_fige = float(_pn_t[0]) - TrainsDomaine.PN_ANNONCE_S - 22.0
		_pn_vu = {"avant": [], "annonce": false, "au_passage": [], "apres": [], "son": false, "bras_bas": INF}
		_phase = 31
		return false
	var t: float = _trains.instant_fige
	var t_e: float = _pn_t[0]
	var t_s: float = _pn_t[1]
	if t >= t_e - TrainsDomaine.PN_ANNONCE_S - 11.0 and (_pn_vu["avant"] as Array).is_empty():
		_pn_vu["avant"] = [_pn["barre"], _pn["feux_on"], _pn["sonne"]]
	if t > t_e - TrainsDomaine.PN_ANNONCE_S + 0.5 and t < t_e - TrainsDomaine.PN_ANNONCE_S + TrainsDomaine.PN_RETARD_BARRIERE - 0.5:
		if bool(_pn["feux_on"]) and bool(_pn["sonne"]) and float(_pn["barre"]) == 0.0:
			_pn_vu["annonce"] = true
		if (_pn["son"] as AudioStreamPlayer3D).playing:
			_pn_vu["son"] = true
	if t >= (t_e + t_s) * 0.5 and (_pn_vu["au_passage"] as Array).is_empty():
		var s_rame: float = INF
		for r in _trains.rames:
			if r["ligne"] == _pn["l"] and not (r["etat"] as Dictionary).is_empty():
				s_rame = minf(s_rame, absf(float(r["etat"]["s"]) - float(_pn["s"])))
		var b: Basis = (_pn["bras"][0][0] as Node3D).basis
		_pn_vu["au_passage"] = [_pn["barre"], _pn["feux_on"], s_rame]
		_pn_vu["bras_bas"] = absf(b.x.y)          # bras à plat : son axe x horizontal
	if t >= float(_pn_t[2]):
		_pn_vu["apres"] = [_pn["barre"], _pn["feux_on"], _pn["sonne"]]
		var av: Array = _pn_vu["avant"]
		var pa: Array = _pn_vu["au_passage"]
		var ap: Array = _pn_vu["apres"]
		var lieu: String = "%s, abscisse %.0f m" % [_pn["l"]["cle"], float(_pn["s"])]
		_verif("passage à niveau : avant, barrières levées, feux éteints, sonnerie muette", float(av[0]) == 0.0 and not bool(av[1]) and not bool(av[2]),
			"%s : barre %.2f, feux %s, sonnerie %s" % [lieu, float(av[0]), av[1], av[2]])
		_verif("passage à niveau : à l'approche, feux et sonnerie, puis les barrières", bool(_pn_vu["annonce"]) and bool(_pn_vu["son"]),
			"feux et sonnerie barrières levées : %s ; son 3D joué : %s" % [_pn_vu["annonce"], _pn_vu["son"]])
		_verif("passage à niveau : au passage de la rame, barrières baissées, feux", float(pa[0]) >= 0.999 and bool(pa[1]) \
			and float(pa[2]) < float(_pn["l"]["demi_rame"]) + 1.0 and float(_pn_vu["bras_bas"]) < 0.06,
			"barre %.2f, feux %s, rame à %.1f m du passage, bras %.3f" % [float(pa[0]), pa[1], float(pa[2]), float(_pn_vu["bras_bas"])])
		_verif("passage à niveau : après, tout relevé et éteint", float(ap[0]) == 0.0 and not bool(ap[1]) and not bool(ap[2]),
			"barre %.2f, feux %s, sonnerie %s" % [float(ap[0]), ap[1], ap[2]])
		return true
	_trains.instant_fige = t + 0.25
	return false
