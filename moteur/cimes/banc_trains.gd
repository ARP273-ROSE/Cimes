## Trains d'une station : la voie est posée, les rames roulent selon l'horaire, ne se croisent que sur un évitement,
## et un piéton monté à bord à l'arrêt est emporté jusqu'à l'arrêt suivant.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_trains.gd -- --mode=normal --depart=domaine \
##       --heure-jeu=2026-02-15T11:00 --station=X.cimes
## Sortie : « [OK] / [ECHEC] … » par contrôle, puis « BANC_TRAINS OK » ou « BANC_TRAINS ECHEC ».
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
	if Time.get_ticks_msec() > 40 * 60 * 1000:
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
		_phase = 1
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
		# arrivé à l'arrêt suivant : parti d'au moins 100 m, portes rouvertes
		if absf(float(e2["s"]) - _s_depart) > 100.0 and float(e2["portes"]) >= 1.0:
			_verif("emporté jusqu'à l'arrêt suivant", sk2.support == _voiture and _pire_local <= 0.0,
				"%.0f m parcourus, support=%s, à %s dans la voiture, pire sortie %.2f m" % [
					absf(float(e2["s"]) - _s_depart), sk2.support, loc.snappedf(0.01), _pire_local] + _sortie)
			_fin()
			return
		if Time.get_ticks_msec() - _debut_ms > 15 * 60 * 1000:
			_verif("emporté jusqu'à l'arrêt suivant", false, "pas arrivé en 15 minutes, abscisse %.0f" % float(e2["s"]))
			_fin()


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
