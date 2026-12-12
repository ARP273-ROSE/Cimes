## Banc d'une correspondance à pied entre deux téléphériques d'une station quelconque : le skieur, déchaussé, est posé
## au milieu du quai amont de la ligne --de (entre les deux baies) et marche jusqu'au milieu du quai aval de la ligne
## --vers. On relève son altitude tous les 2 m (et le relief sous lui), la plus grande marche franchie d'un relevé au
## suivant et l'écart de niveau entre les deux quais ; il doit arriver, sur le quai de la seconde ligne, en moins de 120 s.
## Aucun nom de ligne ici.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_correspondance.gd -- --mode=normal --station=X.cimes --de=clé --vers=clé
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _phase: int = 0
var _t: float = 0.0
var _de: String = ""
var _vers: String = ""
var _a: Telepherique = null
var _b: Telepherique = null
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


func _attendre(lg: Telepherique) -> bool:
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
				if e[0] is Telepherique and String(e[0].name) == _de:
					_a = e[0]
				if e[0] is Telepherique and String(e[0].name) == _vers:
					_b = e[0]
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
			if sk.chausse:
				sk.chausse = false
			sk.chemin = []
			var d: Vector3 = _but - _depart
			sk.activer(_depart, atan2(-d.x, -d.z))
			sk.dernier_sol = _depart
			_main.collisions.assurer_autour(_depart)
			print("       quai amont de %s à %.2f m, quai aval de %s à %.2f m (écart %+.2f m), %.1f m à plat de l'un à l'autre" % [_a.name, _depart.y - 0.1,
				_b.name, _but.y - 0.05, _but.y - 0.05 - (_depart.y - 0.1), Vector2(d.x, d.z).length()])
			_phase = 3
			_t = 0.0
		3:
			# (une seconde posé : le quai le porte-t-il ?)
			if _t < 1.0:
				return
			_verif("posé sur le quai amont de %s" % _a.name, absf(sk.global_position.y - (_depart.y - 0.1)) < 0.5,
				"skieur à %.2f m, relief à %.2f m sous lui" % [sk.global_position.y, _main.relief.hauteur_sol(sk.global_position.x, sk.global_position.z)])
			_dernier = sk.global_position
			_bas = _dernier.y
			_haut = _dernier.y
			sk.chemin = [_but]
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
			if sk.chemin.is_empty() or _t > 120.0:
				print("       altitude du skieur / relief, tous les 2 m :%s" % _trace)
				_verif("correspondance à pied de %s à %s" % [_a.name, _b.name], reste < 1.0 and absf(p.y - (_but.y - 0.05)) < 0.5,
					"%.0f s, arrivé à %.2f m du milieu du quai et %+.2f m de son niveau ; plus grande marche %.2f m sur 2 m, plus bas %.2f m, plus haut %.2f m" % [
					_t, reste, p.y - (_but.y - 0.05), _marche, _bas, _haut])
				sk.chemin = []
				_fin()
