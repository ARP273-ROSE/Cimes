## Ambiance sur les pistes (25/12/2026) : vérifie dans le jeu que la barrière de piste fermée SUIT l'état du jeu (fermée par
## DomaineSkiable.fermer_piste : barrière posée et visible, les skieurs tiennent la piste pour fermée ; rouverte : cachée),
## que les mâts de directions et les jalons de crête existent, puis prend une vue de chacun.
##   … -s cimes/banc_ambiance.gd -- SORTIE.png --mode=normal --depart=domaine --heure-jeu=2026-02-15T11:00 --meteo=beau \
##       [--station=X.cimes] --camera=0,2,0 --vise=0,2,-10 [--images=N]
## Dit « BANC_AMBIANCE … : OK » ou « ÉCHEC » (code de sortie 1).
extends "res://cimes/banc_capture.gd"

var _rempli: bool = false
var _mauvais: bool = false
var _fautes: PackedStringArray = PackedStringArray()


func _tick() -> void:
	super._tick()
	if _mauvais and _pose > 1 and _f >= _pose and _n_vue >= _suite.size():
		quit(1)


func _faute(t: String) -> void:
	_fautes.append(t)
	print("ÉCART ", t)


func _annexes_pretes() -> bool:
	if not super._annexes_pretes():
		return false
	if _rempli:
		return true
	var dom: Node = _main.get("domaine")
	if dom == null or not bool(dom.get("pret")):
		return false
	_rempli = true
	var Atlas: GDScript = load("res://scripts/panneaux_atlas.gd")
	if String(Atlas.CASES[Atlas.RANG_UNIS2]) != "unis2" or Atlas.CASES.size() > Atlas.COL * Atlas.LIG:
		_faute("atlas : rang de « unis2 » ou nombre de cases")
	var amb: Node3D = dom.get("ambiance")
	if amb == null:
		_faute("pas de nœud AmbiancePistes")
		_bilan(dom, amb)
		return true
	var ici: Vector3 = _camera if _camera.is_finite() else Vector3.ZERO
	# piste fermée : la plus proche du joueur parmi les entrées, fermée par le réglage du jeu
	var entrees: Dictionary = amb.get("entrees")
	var ip: int = -1
	for k in entrees:
		var q: Vector2 = entrees[k][0]
		if not dom.call("piste_fermee", k) and (ip < 0 or q.distance_to(Vector2(ici.x, ici.z)) < (entrees[ip][0] as Vector2).distance_to(Vector2(ici.x, ici.z))):
			ip = k
	if ip < 0:
		_faute("aucune entrée de piste ouverte")
	else:
		var nom: String = String(PistesDonnees.PISTES[ip][0])
		amb.call("suivre_etat")
		if (amb.get("barrieres") as Dictionary).has(ip):
			_faute("barrière posée sur une piste ouverte")
		var n: int = dom.call("fermer_piste", nom, true)
		amb.call("suivre_etat")
		var b: Node3D = (amb.get("barrieres") as Dictionary).get(ip)
		var sk: Node = dom.get("skieurs")
		if n < 1 or b == null or not b.visible or b.get_child_count() != 2:
			_faute("piste « %s » fermée : pas de barrière visible" % nom)
		if not dom.call("piste_fermee", ip) or sk == null or not (sk.get("pistes_fermees") as Dictionary).has(ip):
			_faute("piste « %s » fermée : le jeu ne la tient pas pour fermée" % nom)
		dom.call("fermer_piste", nom, false)
		amb.call("suivre_etat")
		if b != null and b.visible:
			_faute("piste « %s » rouverte : barrière encore visible" % nom)
		if dom.call("piste_fermee", ip):
			_faute("piste « %s » rouverte : encore fermée pour le jeu" % nom)
		dom.call("fermer_piste", nom, true)        # (refermée pour la vue)
		amb.call("suivre_etat")
		var p: Vector2 = entrees[ip][0]
		var t: Vector2 = entrees[ip][1]
		print("AMBIANCE piste fermée « %s » en %.0f, %.0f" % [nom, p.x, p.y])
		_suite.append([Vector3(p.x - t.x * 11.0, 2.0, p.y - t.y * 11.0), Vector3(p.x, 0.9, p.y)])
		_suite.append([Vector3(p.x - t.x * 5.0 - t.y * 14.0, 1.8, p.y - t.y * 5.0 + t.x * 14.0), Vector3(p.x - t.y * 18.0, 1.4, p.y + t.x * 18.0)])
		_suite.append([Vector3(p.x - t.x * 3.6, 1.1, p.y - t.y * 3.6), Vector3(p.x, 0.85, p.y)])
		var qp: Vector2 = p + Vector2(-t.y, t.x) * (PistesDonnees.LARGEUR * 0.5 + 3.4)
		_suite.append([Vector3(qp.x - t.x * 3.2 - t.y * -0.8, 1.7, qp.y - t.y * 3.2 + t.x * -0.8), Vector3(qp.x, 1.5, qp.y)])
	# mâts de directions : le plus garni
	var mats: Array = (dom.get_meta("mats", []) as Array).duplicate()
	mats.sort_custom(func(a: Array, b2: Array) -> bool: return (a[1] as Array).size() > (b2[1] as Array).size())
	if mats.is_empty():
		_faute("aucun mât de directions")
	else:
		var pm: Vector3 = mats[0][0]
		var d: Vector2 = mats[0][1][0][1]
		_suite.append([Vector3(pm.x - d.y * 5.5, 2.4, pm.z + d.x * 5.5), Vector3(pm.x, 2.3, pm.z)])
	# bord de crête : le tronçon le plus long, vu depuis la piste
	var cretes: Array = amb.get("cretes")
	var long: Array = []
	for c in cretes:
		if (c as Array).size() > long.size():
			long = c
	if not long.is_empty():
		var pc: Vector3 = long[1][0]
		var dh: Vector2 = long[1][1]
		var pf: Vector3 = long[mini(long.size() - 1, 4)][0]
		var le: Vector3 = (pf - pc).normalized()
		print("AMBIANCE crête de %d jalons en %.0f, %.0f" % [long.size(), pc.x, pc.z])
		_suite.append([Vector3(pc.x - dh.x * 7.0, 2.0, pc.z - dh.y * 7.0) - le * 5.0, Vector3(pf.x, 1.3, pf.z)])
		_suite.append([Vector3(pc.x - dh.x * 4.0, 1.9, pc.z - dh.y * 4.0) - le * 3.0, Vector3(pc.x + dh.x * 0.6, 1.9, pc.z + dh.y * 0.6)])
	_bilan(dom, amb)
	return true


func _bilan(dom: Node, amb: Node3D) -> void:
	_mauvais = not _fautes.is_empty()
	var tri: int = 0
	var noeuds: int = 0
	if amb != null:
		for n in amb.find_children("*", "GeometryInstance3D", true, false):
			noeuds += 1
			if n is MeshInstance3D:
				tri += (n as MeshInstance3D).mesh.surface_get_array_index_len(0) / 3
			elif n is MultiMeshInstance3D:
				tri += (n as MultiMeshInstance3D).multimesh.mesh.surface_get_array_index_len(0) / 3 * (n as MultiMeshInstance3D).multimesh.instance_count
	print("BANC_AMBIANCE %d entrées de piste, %d mâts, crêtes : %d tronçons, %d jalons, %d poteaux ; %d nœuds, %d triangles, %d écarts : %s" % [
			(amb.get("entrees") as Dictionary).size() if amb != null else 0, (dom.get_meta("mats", []) as Array).size(),
			(amb.get("cretes") as Array).size() if amb != null else 0, int(amb.get("n_jalons")) if amb != null else 0,
			int(amb.get("n_panneaux")) if amb != null else 0, noeuds, tri, _fautes.size(), "ÉCHEC" if _mauvais else "OK"])
