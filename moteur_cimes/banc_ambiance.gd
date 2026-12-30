## Ambiance sur les pistes (25/12/2026) : vérifie dans le jeu que la barrière de piste fermée SUIT l'état du jeu (fermée par
## DomaineSkiable.fermer_piste : barrière posée et visible, les skieurs tiennent la piste pour fermée ; rouverte : cachée),
## que les mâts de directions et les jalons de crête existent, puis prend une vue de chacun. Deuxième tranche (26/12) :
## cases de l'atlas, bourrelet et manchons de la limite du damé, potelets, banderoles hautes, bottes de jalons ;
## `--mesure-bords` : distribution des pentes au bord des pistes (réglage des seuils de crête).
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
	# panneaux ronds : un numéro de balise par panneau ; les deux premières vues montrent le plus proche, puis un nº 1
	var n_num: int = 0
	var pr_rond: Array = [null, null]
	for q0 in dom.get("_numeros"):
		for e0 in dom.get("_numeros")[q0]:
			n_num += 1
			for k0 in range(2):
				if (k0 == 0 or String(e0[1]) == "1") and (pr_rond[k0] == null
						or (e0[0] as Transform3D).origin.distance_to(ici) < (pr_rond[k0] as Transform3D).origin.distance_to(ici)):
					pr_rond[k0] = e0[0]
	if n_num == 0 or n_num != int(dom.get("n_panneaux")):
		_faute("panneaux ronds : %d numéros pour %d panneaux" % [n_num, int(dom.get("n_panneaux"))])
	for xf0 in pr_rond:
		if xf0 != null:
			var o0: Vector3 = (xf0 as Transform3D).origin
			var z0: Vector3 = (xf0 as Transform3D).basis.z
			_suite.append([Vector3(o0.x + z0.x * 3.0, 1.9, o0.z + z0.z * 3.0), Vector3(o0.x, 1.8, o0.z)])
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
		if n < 1 or b == null or not b.visible or b.get_child_count() != 3:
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
	# deuxième tranche : limite du damé, banderoles hautes, bottes, potelets ; cases de l'atlas
	for nom in ["avis_a", "avis_b", "ralentir_haut", "ruban"]:
		if Atlas.rang(nom) < 0:
			_faute("atlas : pas de case « %s »" % nom)
	if Atlas.rang("avis_b") != Atlas.rang("avis_a") + 1 or Atlas.rang("avis_a") % Atlas.COL == Atlas.COL - 1:
		_faute("atlas : « avis_a » et « avis_b » ne se suivent pas sur un rang")
	for e in ([["n_manchons", "manchon orange"], ["n_potelets", "potelet"]] + ([["n_bourrelet", "bourrelet"]] if bool(amb.get("avec_bourrelet")) else [])):
		if int(amb.get(e[0])) <= 0:
			_faute("aucun %s" % e[1])
	if int(amb.get("n_potelets")) != (int(amb.get("n_jalons")) - cretes.size()) * 2:
		_faute("potelets : %d pour %d jalons en %d tronçons" % [int(amb.get("n_potelets")), int(amb.get("n_jalons")), cretes.size()])
	var n_sec: int = 0
	for e in dom.get_meta("securite", []):
		n_sec += 1 if String(e[0]) == "croisement" or String(e[0]) == "ralentir" else 0
	var ral: Array = amb.get("ralentis")
	if ral.size() > n_sec or (n_sec > 0 and ral.is_empty()):
		_faute("banderoles hautes : %d pour %d croisements et arrivées" % [ral.size(), n_sec])
	var bot: Array = amb.get("bottes")
	if bot.size() != (mats.size() + 2) / 3:
		_faute("bottes de jalons : %d pour %d mâts" % [bot.size(), mats.size()])
	# vues : la banderole haute et la botte les plus proches, le bord droit de la piste fermée (manchons, bourrelet)
	var pres: Callable = func(l: Array, pos: Callable) -> int:
		var k0: int = -1
		for k in range(l.size()):
			if k0 < 0 or (pos.call(l[k]) as Vector3).distance_to(ici) < (pos.call(l[k0]) as Vector3).distance_to(ici):
				k0 = k
		return k0
	var kr: int = pres.call(ral, func(e: Array) -> Vector3: return e[0])
	if kr >= 0:
		var pr: Vector3 = ral[kr][0]
		var tr: Vector2 = ral[kr][1]
		print("AMBIANCE banderole haute en %.0f, %.0f" % [pr.x, pr.z])
		_suite.append([Vector3(pr.x - tr.x * 6.0 - tr.y * 2.0, 1.7, pr.z - tr.y * 6.0 + tr.x * 2.0), Vector3(pr.x, 1.3, pr.z)])
		_suite.append([Vector3(pr.x - tr.x * 30.0 + tr.y * 10.0, 2.2, pr.z - tr.y * 30.0 - tr.x * 10.0), Vector3(pr.x + tr.x * 20.0, 1.0, pr.z + tr.y * 20.0)])
	var kb: int = pres.call(bot, func(e: Vector3) -> Vector3: return e)
	if kb >= 0:
		var pb: Vector3 = bot[kb]
		print("AMBIANCE botte de jalons en %.0f, %.0f" % [pb.x, pb.z])
		_suite.append([Vector3(pb.x + 3.2, 1.5, pb.z + 3.2), Vector3(pb.x, 1.0, pb.z)])
		_suite.append([Vector3(pb.x - 3.2, 1.5, pb.z + 3.2), Vector3(pb.x, 1.0, pb.z)])
	# limite du damé : le bourrelet le plus proche, vu de la piste en enfilade et de près ; le manchon le plus proche
	var bou: Array = amb.get("bourrelets")
	var kq: int = pres.call(bou, func(e: Array) -> Vector3: return e[0])
	if kq >= 0:
		var pq: Vector3 = bou[kq][0]
		var nq: Vector2 = bou[kq][1]
		var tq: Vector2 = Vector2(-nq.y, nq.x)
		print("AMBIANCE bourrelet en %.0f, %.0f ; écart du sol affiché au sol de référence : %.2f m" % [pq.x, pq.z, float(dom.get("relief").call("ecart_sol", pq.x, pq.z))])
		_suite.append([Vector3(pq.x - nq.x * 3.0 - tq.x * 14.0, 1.6, pq.z - nq.y * 3.0 - tq.y * 14.0), Vector3(pq.x + tq.x * 12.0, 0.2, pq.z + tq.y * 12.0)])
		_suite.append([Vector3(pq.x - nq.x * 4.0, 1.0, pq.z - nq.y * 4.0), Vector3(pq.x, 0.1, pq.z)])
	var pm2: Vector3 = Vector3.INF
	var piq: Dictionary = dom.get("_piquets")
	for kp in piq:
		var ax: PackedVector2Array = dom.get("_axes")[kp]
		var haut0: bool = float(dom.get("relief").call("hauteur_sol", ax[0].x, ax[0].y)) >= float(dom.get("relief").call("hauteur_sol", ax[ax.size() - 1].x, ax[ax.size() - 1].y))
		var cote: Array = piq[kp][1 if haut0 else 0]
		for ke in range(3, cote.size(), 7):        # (un sur sept : loin des jalons qui portent un disque de piste)
			if not pm2.is_finite() or (cote[ke][0] as Vector3).distance_to(ici) < pm2.distance_to(ici):
				pm2 = cote[ke][0]
	if pm2.is_finite():
		print("AMBIANCE manchon orange en %.0f, %.0f" % [pm2.x, pm2.z])
		_suite.append([Vector3(pm2.x + 2.2, 1.7, pm2.z + 2.2), Vector3(pm2.x, 1.4, pm2.z)])
		_suite.append([Vector3(pm2.x - 7.0, 1.7, pm2.z - 7.0), Vector3(pm2.x, 1.3, pm2.z)])
	if ip >= 0:
		var p2: Vector2 = entrees[ip][0]
		var t2: Vector2 = entrees[ip][1]
		var n2: Vector2 = Vector2(-t2.y, t2.x)
		# ruban à chevrons : vu d'en haut de la piste, côté gauche
		var a4: Vector2 = p2 - t2 * 22.0 - n2 * 6.0
		var b4: Vector2 = p2 - t2 * 6.0 - n2 * (PistesDonnees.LARGEUR * 0.5 + 3.0)
		_suite.append([Vector3(a4.x, 1.8, a4.y), Vector3(b4.x, 0.8, b4.y)])
	# carte du jeu : l'appui long ferme puis rouvre la piste sous le doigt (ici : le milieu de la piste fermée)
	var cs: Variant = _main.get("commandes_skieur")
	var carte: Variant = (cs as Object).get("carte") if cs != null else null
	if carte != null and ip >= 0 and (carte as Object).get("domaine") != null and (carte as Object).get("skieur") != null:
		var axe: PackedVector2Array = dom.get("_axes")[ip]
		var pos: Vector2 = Vector2(170, 170) + (axe[axe.size() / 2] - (carte.call("_centre") as Vector2)) * float(carte.get("echelle"))
		var k: int = carte.call("piste_sous", pos)
		if k < 0:
			_faute("carte : aucune piste sous le milieu de « %s »" % String(PistesDonnees.PISTES[ip][0]))
		else:
			var etat: bool = dom.call("piste_fermee", k)
			if not carte.call("basculer_piste", k) or bool(dom.call("piste_fermee", k)) == etat:
				_faute("carte : la piste %d n'a pas changé d'état" % k)
			carte.call("basculer_piste", k)
			if bool(dom.call("piste_fermee", k)) != etat:
				_faute("carte : la piste %d n'est pas revenue à son état" % k)
			amb.call("suivre_etat")
			print("AMBIANCE carte : piste « %s » basculée deux fois" % String(PistesDonnees.PISTES[k][0]))
	else:
		print("AMBIANCE carte absente : bascule non vérifiée")
	if OS.get_cmdline_user_args().has("--mesure-bords"):
		amb.call("mesure_bords")
	_bilan(dom, amb)
	return true


static func _triangles(m: Mesh) -> int:
	return (m as ArrayMesh).surface_get_array_index_len(0) / 3 if m is ArrayMesh else m.get_faces().size() / 3


func _bilan(dom: Node, amb: Node3D) -> void:
	_mauvais = not _fautes.is_empty()
	var tri: int = 0
	var noeuds: int = 0
	if amb != null:
		for n in amb.find_children("*", "GeometryInstance3D", true, false):
			noeuds += 1
			if n is MeshInstance3D:
				tri += _triangles((n as MeshInstance3D).mesh)
			elif n is MultiMeshInstance3D:
				tri += _triangles((n as MultiMeshInstance3D).multimesh.mesh) * (n as MultiMeshInstance3D).multimesh.instance_count
	if amb != null:
		print("BANC_AMBIANCE limite du damé : %d segments de bourrelet, %d manchons ; %d potelets, %d « passage interdit », %d banderoles hautes, %d bottes ; %.0f ms de calcul" % [
				int(amb.get("n_bourrelet")), int(amb.get("n_manchons")), int(amb.get("n_potelets")), int(amb.get("n_interdits")),
				(amb.get("ralentis") as Array).size(), (amb.get("bottes") as Array).size(), float(amb.get("ms_calcul"))])
	print("BANC_AMBIANCE %d entrées de piste, %d mâts, crêtes : %d tronçons, %d jalons, %d poteaux ; %d nœuds, %d triangles, %d écarts : %s" % [
			(amb.get("entrees") as Dictionary).size() if amb != null else 0, (dom.get_meta("mats", []) as Array).size(),
			(amb.get("cretes") as Array).size() if amb != null else 0, int(amb.get("n_jalons")) if amb != null else 0,
			int(amb.get("n_panneaux")) if amb != null else 0, noeuds, tri, _fautes.size(), "ÉCHEC" if _mauvais else "OK"])
