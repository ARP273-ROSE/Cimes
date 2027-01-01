## Portes des téléphériques à quai : de quel côté y a-t-il un sol, et le vantail dessiné, la paroi qui bloque et le sol disent-ils la
## même chose ? godot --headless --script res://cimes/banc_cotes_quai.gd -- --station=… [--ligne=a,b]
extends SceneTree
var _main: Node
var _f: int = 0
var _part: Vector2i = Vector2i(0, 1)        # --part=i/n : une remontée sur n
var _noms: Array = []
var _l: Array = []
var _e: int = 0
var _t: float = 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			_part = Vector2i(int(a.get_slice("=", 1).get_slice("/", 0)) - 1, int(a.get_slice("/", 1)))
		if a.begins_with("--ligne="):
			_noms = Array(a.trim_prefix("--ligne=").split(","))
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	if _main.relief == null or not _main.relief.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	if _l.is_empty():
		for e in _main.remontees.lignes:
			if e[0] is Telepherique and not (e[0] is Funival) and (_noms.is_empty() or String(e[0].name) in _noms):
				_l.append(e[0])
		_l = _l.filter(func(x: Node) -> bool: return _l.find(x) % _part.y == _part.x)
		if _l.is_empty():
			quit()
			return
		_main.aller_a_remontee(_l[0])
		return
	var lg: Telepherique = _l[0]
	if not lg.pret or not lg.roule:
		return
	_t += root.get_process_delta_time()
	var aval: bool = _e == 0
	if _t < 0.3:
		lg.regler_portes_manu(true)
		var g: Vector3 = lg.to_global(Vector3(0, lg.terrain(0.0 if aval else lg.longueur_h()) + 1.0, 3.0 if aval else -lg.longueur_h() - 3.0))
		_main.skieur.global_position = g
		lg._quais_sondes.clear()
		return
	if lg._phase == "quai":
		lg.cycler_portes(true)
	if _t < 5.0:
		_main.skieur.velocity = Vector3.ZERO
		return
	for i in lg._vehicules.size():
		if lg.zone_vehicule(i) != ("gare_aval" if aval else "gare_amont"):
			continue
		var v: VehiculeRemontee = lg._vehicules[i][0]
		var cle: String = "%d%s" % [i, lg.zone_vehicule(i)]
		var ouverts: Dictionary = {-1.0: 0, 1.0: 0}
		for p in v._portes:
			if (p[0] as Node3D).position.distance_to(p[1]) > 0.2:
				ouverts[VehiculeRemontee.cote_vantail(p[0])] += 1
		var libres: Dictionary = {-1.0: 0, 1.0: 0}
		if i < lg._corps.size() and lg._corps[i] != null:
			for cs in lg._corps[i][1]:
				var xs: float = (v.global_transform.affine_inverse() * cs.global_position).x
				libres[signf(xs)] += int(cs.disabled)
		var ok: bool = true
		for s in [-1.0, 1.0]:
			ok = ok and (int(ouverts[s]) > 0) == (int(libres[s]) > 0)
		print("CQ %s %s %s cabine %d : sol %s, vantaux ouverts %d / %d, parois levées %d / %d, phase %s, dessin %s, %d vantaux" % ["OK" if ok and lg._quais_sondes.has(cle) else "ECHEC", lg.name,
			"aval" if aval else "amont", i, lg._quais_sondes.get(cle, "non sondé"), ouverts[-1.0], ouverts[1.0], libres[-1.0], libres[1.0], lg._phase, v._etat_anim[3], v._portes.size()])
	_t = 0.0
	_e += 1
	if _e > 1:
		_e = 0
		_l.pop_front()
		if _l.is_empty():
			quit()
			return
		_main.aller_a_remontee(_l[0])
