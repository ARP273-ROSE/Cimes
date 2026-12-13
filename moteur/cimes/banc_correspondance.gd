## Banc d'une correspondance à pied entre deux téléphériques d'une station quelconque : le skieur, déchaussé, est posé
## au milieu du quai amont de la ligne --de (entre les deux baies) et marche jusqu'au milieu du quai aval de la ligne
## --vers. On relève son altitude tous les 2 m (et le relief sous lui), la plus grande marche franchie d'un relevé au
## suivant et l'écart de niveau entre les deux quais ; il doit arriver, sur le quai de la seconde ligne, en moins de 120 s
## (240 s jusqu'à un arrêt de train).
## Aucun nom de ligne ici.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_correspondance.gd -- --mode=normal --station=X.cimes --de=clé --vers=clé
## `--vers-arret=NOM` (à la place de --vers) : jusqu'à l'arrêt de train dont le nom contient NOM, sur sa voie. `--de` peut
## alors être une ligne quelconque : le skieur est posé sur le quai de sa gare amont (à mi-longueur, entre le carénage et
## le bâtiment), sort par l'arrière de la gare, rejoint la voie (bout du tracé ou douze sommets avant l'arrêt) puis la suit.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _phase: int = 0
var _t: float = 0.0
var _de: String = ""
var _vers: String = ""
var _a: LigneRemontee = null
var _b: LigneRemontee = null
var _vers_arret: String = ""
var _arret: Vector3 = Vector3.INF
var _etape: Vector3 = Vector3.INF
var _etape2: Vector3 = Vector3.INF
var _bouts_voie: Array = []
var _debut: int = 0
var _depart: Vector3
var _but: Vector3
var _dernier: Vector3
var _marche: float = 0.0
var _bas: float = INF
var _haut: float = -INF
var _trace: String = ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--de="):
			_de = a.trim_prefix("--de=")
		elif a.begins_with("--vers="):
			_vers = a.trim_prefix("--vers=")
		elif a.begins_with("--vers-arret="):
			_vers_arret = a.trim_prefix("--vers-arret=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_CORRESPONDANCE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)
	_phase = 9


## Point de la voie à l'arrêt de train dont le nom contient `nom`.
func _point_arret(nom: String) -> Vector3:
	var td: GDScript = load("res://cimes/trains_donnees.gd")
	for l in td.lire():
		var pts: PackedVector3Array = l["points"]
		for a in l["arrets"]:
			if not String(a["nom"]).containsn(nom):
				continue
			var cumul: float = 0.0
			for k in range(1, pts.size()):
				var pas: float = Vector2(pts[k].x - pts[k - 1].x, pts[k].z - pts[k - 1].z).length()
				if cumul + pas >= float(a["d"]) or k == pts.size() - 1:
					_bouts_voie = [pts[maxi(k - 1 - 12, 0)], pts[mini(k + 12, pts.size() - 1)]]
					return pts[k - 1].lerp(pts[k], clampf((float(a["d"]) - cumul) / maxf(pas, 0.001), 0.0, 1.0))
				cumul += pas
	return Vector3.INF


func _attendre(lg: LigneRemontee) -> bool:
	if lg.pret:
		return true
	if Time.get_ticks_msec() - _debut > 300000:
		_verif("%s : construit" % lg.name, false, "pas prêt après 300 s réelles")
		_fin()
	return false


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _phase == 9 or relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	_t += 1.0 / 60.0
	var sk: Node3D = _main.skieur
	match _phase:
		0:
			for e in _main.remontees.lignes:
				if (e[0] is Telepherique or _vers_arret != "") and String(e[0].name) == _de:
					_a = e[0]
				if e[0] is Telepherique and String(e[0].name) == _vers:
					_b = e[0]
			if _vers_arret != "":
				_arret = _point_arret(_vers_arret)
				_b = _a
				_verif("la ligne et l'arrêt de train sont dans la station", _a != null and _arret != Vector3.INF, "%s → %s" % [_de, _vers_arret])
				if _a == null or _arret == Vector3.INF:
					_fin()
					return
			else:
				_verif("les deux téléphériques sont dans la station", _a != null and _b != null, "%s → %s" % [_de, _vers])
			if _a == null or _b == null:
				_fin()
				return
			_debut = Time.get_ticks_msec()
			_main.aller_a_remontee(_a)
			_main.collisions.assurer_autour(_a.global_transform.origin)
			_phase = 1
		1:
			if not _attendre(_a):
				return
			_debut = Time.get_ticks_msec()
			_main.aller_a_remontee(_b)
			_main.collisions.assurer_autour(_b.global_transform.origin)
			_phase = 2
		2:
			if not _attendre(_b) or not _a.pret:
				return
			var L: float = _a.longueur_h()
			_depart = _a.global_transform * Vector3(0.0, _a.terrain(L) + 0.1, -(L + Telepherique.D_QUAI))
			_but = _b.global_transform * Vector3(0.0, _b.terrain(0.0) + 0.05, Telepherique.D_QUAI)
			if _vers_arret != "":
				_but = _arret + Vector3(0.0, 0.05, 0.0)
				if not (_a is Telepherique):
					# (sur le quai, à mi-longueur de la gare, entre le carénage et le bâtiment d'accueil ; puis derrière la gare, du
					# même côté : dans l'axe, il croise le contour des cabines et l'une d'elles l'emmène)
					var cote: float = signf(_a._x_brin(false))
					_depart = _a.global_transform * Vector3(cote * (_a.voie * 0.5 + LigneRemontee.D_CAPOT + 2.0), _a.terrain(L) + 0.1, -(L + _a.l_gare * 0.5))
					_etape = _a.global_transform * Vector3(cote * (_a.voie * 0.5 + LigneRemontee.D_CAPOT + 2.0), _a.terrain(L) + 0.1, -(L + _a.l_gare + _a.voie * 0.5 + 4.0))
					# (arrivée par la voie, depuis le point du tracé le plus proche à douze sommets au plus de l'arrêt — souvent
					# le bout de la voie : le bâtiment de la gare du train est à côté)
					_etape2 = _bouts_voie[0] if _etape.distance_to(_bouts_voie[0]) < _etape.distance_to(_bouts_voie[1]) else _bouts_voie[1]
					_etape2 += Vector3(0.0, 0.05, 0.0)
			if sk.chausse:
				sk.chausse = false
			sk.chemin = []
			var d: Vector3 = _but - _depart
			sk.activer(_depart, atan2(-d.x, -d.z))
			sk.dernier_sol = _depart
			_main.collisions.assurer_autour(_depart)
			print("       quai amont de %s à %.2f m, %s à %.2f m (écart %+.2f m), %.1f m à plat de l'un à l'autre" % [_a.name, _depart.y - 0.1,
				("arrêt « %s »" % _vers_arret) if _vers_arret != "" else ("quai aval de %s" % _b.name), _but.y - 0.05, _but.y - 0.05 - (_depart.y - 0.1),
				Vector2(d.x, d.z).length()])
			_phase = 3
			_t = 0.0
		3:
			# (une seconde posé : le quai le porte-t-il ?)
			if _t < 1.0:
				return
			_verif("posé sur le quai amont de %s" % _a.name, absf(sk.global_position.y - (_depart.y - 0.1)) < (0.5 if _a is Telepherique else 1.5),
				"skieur à %.2f m, relief à %.2f m sous lui" % [sk.global_position.y, _main.relief.hauteur_sol(sk.global_position.x, sk.global_position.z)])
			_dernier = sk.global_position
			_bas = _dernier.y
			_haut = _dernier.y
			sk.chemin = [_but] if _etape == Vector3.INF else [_etape, _etape2, _but]
			_phase = 4
			_t = 0.0
		4:
			var p: Vector3 = sk.global_position
			_bas = minf(_bas, p.y)
			_haut = maxf(_haut, p.y)
			if Vector2(p.x - _dernier.x, p.z - _dernier.z).length() >= 2.0:
				_marche = maxf(_marche, absf(p.y - _dernier.y))
				_trace += " %.1f/%.1f" % [p.y, _main.relief.hauteur_sol(p.x, p.z)]
				_dernier = p
			var reste: float = Vector2(p.x - _but.x, p.z - _but.z).length()
			if sk.chemin.is_empty() or _t > (120.0 if _vers_arret == "" else 240.0):
				print("       altitude du skieur / relief, tous les 2 m :%s" % _trace)
				_verif("correspondance à pied de %s à %s" % [_a.name, ("l'arrêt « %s »" % _vers_arret) if _vers_arret != "" else String(_b.name)], reste < 1.0 and absf(p.y - (_but.y - 0.05)) < 0.5,
					"%.0f s, arrivé à %.2f m du milieu du quai et %+.2f m de son niveau ; plus grande marche %.2f m sur 2 m, plus bas %.2f m, plus haut %.2f m" % [
					_t, reste, p.y - (_but.y - 0.05), _marche, _bas, _haut])
				sk.chemin = []
				_fin()
