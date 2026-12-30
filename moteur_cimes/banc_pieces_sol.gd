## Le joueur ne passe jamais sous le sol pendant que les pièces fines des gares se calculent dans un fil : déposé à pied d'un
## coup loin de tout (téléportation), puis arrivé à ski à 90 km/h et déchaussé au milieu de la pièce.
##   godot --path moteur -s cimes/banc_pieces_sol.gd -- --mode=normal --depart=domaine --station=X.cimes [--tranches] [--gares=10]
## Échec : pieds à plus de TOLERANCE sous le sol affiché, ou aucun calcul vu dans le fil.
## Sans écran (--headless), l'essai ne prouve RIEN : le jeu y coupe ces fils (LigneRemontee._fil_possible). À lancer avec écran.
extends SceneTree

const TOLERANCE: float = 0.35


class Meneur extends Node:
	var banc: SceneTree
	func _physics_process(delta: float) -> void:
		banc.call("_mener", delta)


var _main: Node = null
var _cas: Array = []          # [point, à ski]
var _k: int = -1
var _t: float = 0.0
var _calme: float = 0.0
var _min: float = 0.0
var _attente_vue: bool = false
var _rates: int = 0
var _fil: int = 0


func _initialize() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(_main)
	var m: Meneur = Meneur.new()
	m.banc = self
	m.process_physics_priority = 99
	get_root().add_child(m)


func _preparer() -> void:
	var n_max: int = 10
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gares="):
			n_max = int(a.trim_prefix("--gares="))
	var vus: Array = []
	var relief: ReliefBuilder = _main.get("relief")
	for pr in relief._rects_pieces + relief._rects_masque + relief._rects_couloirs:
		var c: Vector2 = (pr as Rect2).get_center()
		if vus.size() >= n_max or vus.any(func(v: Vector2) -> bool: return v.distance_to(c) < 600.0):
			continue
		# un point de neige libre dans la pièce (pas sous un bâtiment)
		for essai in range(60):
			var q: Vector2 = c + Vector2.from_angle(essai * 2.4) * (4.0 + essai * 0.6)
			var tp: Array = relief.terrain_piece(q.x, q.y)
			if (pr as Rect2).grow(-2.0).has_point(q) and not bool(tp[1]):
				vus.append(c)
				_cas.append([q, vus.size() % 2 == 0])
				break


func _mener(delta: float) -> void:
	var sk: SkieurJoueur = _main.get("skieur") as SkieurJoueur
	if sk == null or not sk.actif:
		return
	var relief: ReliefBuilder = _main.get("relief")
	var col: Object = _main.get("collisions")
	if _k < 0:
		for n in ["decor", "domaine", "remontees", "collisions"]:
			var o: Object = _main.get(n)
			if o != null and not bool(o.get("pret")):
				return
		_calme += delta
		if _calme < 5.0:
			return
		_preparer()
	_t += delta
	var c: Array = _cas[_k] if _k >= 0 else []
	if _k >= 0:
		if "_piece_tache" in col and (int(col.get("_piece_tache")) >= 0 or not (col.get("_pieces_attente") as Array).is_empty()):
			_attente_vue = true
		var p: Vector3 = sk.global_position
		if bool(c[1]) and sk.chausse and _t > 0.6:
			sk.basculer_ski()
		if not sk.chausse and sk.support == null:
			_min = minf(_min, p.y - relief.hauteur_sol(p.x, p.z))
	if _k < 0 or _t > 3.5:
		if _k >= 0:
			var bon: bool = _min > -TOLERANCE
			_rates += 0 if bon else 1
			_fil += 1 if _attente_vue else 0
			print("BANC_PIECES %s (%.0f, %.0f) : au plus bas %.2f m du sol, calcul dans le fil %s : %s" % ["à ski puis à pied" if c[1] else "déposé à pied",
				c[0].x, c[0].y, _min, "oui" if _attente_vue else "non", "bon" if bon else "SOUS LE SOL"])
		_k += 1
		_t = 0.0
		_min = 0.0
		_attente_vue = false
		if _k >= _cas.size():
			print("BANC_PIECES %s : %d arrivées, %d sous le sol, %d avec calcul en cours" % ["ÉCHEC" if _rates > 0 or _cas.is_empty() else ("BON" if _fil > 0 else "NE PROUVE RIEN (aucun calcul dans le fil : sans écran, il est coupé)"), _cas.size(), _rates, _fil])
			quit(0 if _rates == 0 and _fil > 0 else 1)
			return
		c = _cas[_k]
		var q: Vector2 = c[0]
		var cap: float = 0.7
		var d: Vector2 = Vector2(-sin(cap), -cos(cap))
		if bool(c[1]):
			q -= d * 15.0
		var p2: Vector3 = Vector3(q.x, relief.hauteur_sol(q.x, q.y) + 0.1, q.y)
		col.call("assurer_autour", p2)
		sk.activer(p2, cap)
		if bool(c[1]) != sk.chausse:
			sk.set("chausse", c[1])
		if bool(c[1]):
			sk.set("_cap_ski", cap)
			sk.set("_v_ski", Vector3(d.x, 0.0, d.y) * 25.0)
