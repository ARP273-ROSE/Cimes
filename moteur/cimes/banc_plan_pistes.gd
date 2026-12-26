## Panneau lumineux de plan des pistes (25/12/2026, point 9 bis) : vérifie dans le jeu que des panneaux sont posés (hors
## piste, à l'écart des axes des remontées), que leur contenu SUIT l'état du jeu (une piste fermée par
## DomaineSkiable.fermer_piste : l'état affiché, le compte et, avec un écran, l'image changent ; rouverte : ils
## reviennent), qu'une remontée fermée par réglage s'y lit aussi, puis prend des vues du premier panneau.
##   … -s cimes/banc_plan_pistes.gd -- SORTIE.png --mode=normal --depart=domaine --heure-jeu=2026-02-15T11:00 --meteo=beau \
##       [--station=X.cimes] --camera=0,2,0 --vise=0,2,-10 [--images=N] [--panneau=K] [--tous]
## --tous : une vue par panneau posé (SORTIE.png, SORTIE_2.png…) au lieu de six vues du panneau K ; --images=120 conseillé
## (la texture d'un panneau n'est dessinée qu'à l'approche de la caméra).
## Dit « BANC_PLAN_PISTES … : OK » ou « ÉCHEC » (code de sortie 1). Sans écran, l'image n'est pas relue (dit dans le bilan).
extends "res://cimes/banc_capture.gd"

var _etape: int = 0
var _f_etape: int = 0
var _mauvais: bool = false
var _fautes: PackedStringArray = PackedStringArray()
var _sig0: String = ""
var _rev0: int = 0
var _emp0: int = 0
var _npf0: int = 0
var _nrf0: int = 0
var _nom: String = ""
var _f_debut: int = 0
var _image_lue: bool = false
var _des0: int = 0


func _choix(n: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--panneau="):
			return clampi(int(a.trim_prefix("--panneau=")), 0, n - 1)
	return 0


func _tick() -> void:
	super._tick()
	if _mauvais and _pose > 1 and _f >= _pose and _n_vue >= _suite.size():
		quit(1)
	if _f_debut > 0 and _f > _f_debut + 9000 and _etape < 9:
		print("BANC_PLAN_PISTES station non chargée ou panneau jamais prêt : ÉCHEC")
		quit(1)


func _faute(t: String) -> void:
	_fautes.append(t)
	print("ÉCART ", t)


func _annexes_pretes() -> bool:
	if _f_debut == 0:
		_f_debut = _f
	if not super._annexes_pretes():
		return false
	if _etape >= 9:
		return _f > _f_etape + _images * 2
	var dom: Node = _main.get("domaine")
	if dom == null or not bool(dom.get("pret")):
		return false
	var plan: Node3D = dom.get("plan_pistes")
	if plan == null:
		_faute("pas de nœud PlanPistes")
		return _finir(dom, null)
	# (les emplacements sont revus quand les bâtiments du décor sont lus : pas avant)
	if not bool(plan.get("revu")) or bool(plan.get("_attente")) or _f < _f_etape + 3:
		return false
	_f_etape = _f
	var panneaux: Array = plan.get("panneaux")
	match _etape:
		0:
			if panneaux.is_empty():
				_faute("aucun panneau posé")
				return _finir(dom, plan)
			var rm: Node = _main.get("remontees")
			if rm == null or (rm.get("lignes") as Array).is_empty():
				return false
			for e in panneaux:
				var pied: Vector3 = e[1]
				if (e[0] as Node3D).get_child_count() < 7:
					_faute("panneau incomplet en %.0f, %.0f" % [pied.x, pied.z])
				if not dom.call("hors_piste", pied):
					_faute("panneau sur une piste en %.0f, %.0f" % [pied.x, pied.z])
				for l in rm.get("lignes"):
					var lg: Node3D = l[0]
					var a: Vector3 = lg.global_position
					var b: Vector3 = lg.to_global(Vector3(0.0, 0.0, -float(lg.call("longueur_h"))))
					var q: Vector2 = Vector2(pied.x, pied.z)
					if Geometry2D.get_closest_point_to_segment(q, Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(q) < 6.0:
						_faute("panneau à moins de 6 m de l'axe de « %s »" % String(lg.get("nom_ligne")))
				print("PLAN_PISTES panneau en %.0f, %.0f, alt. %.0f m" % [pied.x, pied.z, pied.y])
			plan.set("epingle", _choix(panneaux.size()))
			plan.call("suivre_etat")
			_etape = 1
		1:
			_sig0 = plan.get("signature")
			_rev0 = plan.get("revision")
			_emp0 = plan.get("empreinte")
			_npf0 = plan.get("n_pistes_fermees")
			_nrf0 = plan.get("n_remontees_fermees")
			_image_lue = _emp0 != 0
			_des0 = plan.get("dessins")
			if _rev0 < 1 or _des0 < 1 or int(plan.get("n_remontees")) < 1:
				_faute("plan jamais dessiné, ou sans remontée (%d états, %d dessins, %d remontées)" % [_rev0, _des0, plan.get("n_remontees")])
			if (plan.get("_pistes") as Array).is_empty():
				print("PLAN_PISTES station sans piste nommée : suivi d'une piste non contrôlé")
				_etape = 3
				_sig0 = ""
				return false
			# (des pistes peuvent être fermées par le jeu lui-même : tracés de course)
			if _nrf0 != 0 and bool(plan.call("exploitation_ouverte")):
				_faute("aux heures d'exploitation et sans réglage, %d remontées affichées fermées" % _nrf0)
			# redemander sans changement d'état : pas de nouveau dessin
			plan.call("suivre_etat")
			if int(plan.get("revision")) != _rev0 or int(plan.get("dessins")) != _des0:
				_faute("texture redessinée sans changement d'état")
			for e in plan.get("_pistes"):
				if not dom.call("piste_fermee", int(e[3][0])):
					_nom = String(e[0])
					break
			if int(dom.call("fermer_piste", _nom, true)) < 1:
				_faute("piste « %s » introuvable" % _nom)
			plan.call("suivre_etat")
			_etape = 2
		2:
			if not bool(plan.call("exploitation_ouverte")):
				print("PLAN_PISTES hors des heures d'exploitation : tout est affiché fermé, suivi d'une piste non contrôlé")
			elif String(plan.get("signature")) == _sig0 or int(plan.get("revision")) != _rev0 + 1 or int(plan.get("n_pistes_fermees")) != _npf0 + 1:
				_faute("piste « %s » fermée : le panneau n'a pas changé" % _nom)
			if _image_lue and bool(plan.call("exploitation_ouverte")) and int(plan.get("empreinte")) == _emp0:
				_faute("piste « %s » fermée : image du panneau inchangée" % _nom)
			dom.call("fermer_piste", _nom, false)
			plan.call("suivre_etat")
			_etape = 3
		3:
			if _sig0 != "":
				if String(plan.get("signature")) != _sig0 or int(plan.get("n_pistes_fermees")) != _npf0:
					_faute("piste « %s » rouverte : le panneau la montre encore fermée" % _nom)
				if _image_lue and int(plan.get("empreinte")) != _emp0:
					_faute("piste « %s » rouverte : image différente de celle du départ" % _nom)
				# pour les vues : cette piste et des remontées fermées
				dom.call("fermer_piste", _nom, true)
			var rm: Node = _main.get("remontees")
			var k: int = 0
			for l in rm.get("lignes"):
				if k % 9 == 0:
					plan.call("fermer_remontee", String((l[0] as Node).get("nom_ligne")), true)
				k += 1
			plan.call("suivre_etat")
			_etape = 4
		4:
			if int(plan.get("n_remontees_fermees")) < 1 or (not bool(plan.call("exploitation_ouverte")) and int(plan.get("n_remontees_fermees")) != int(plan.get("n_remontees"))):
				_faute("remontée fermée par réglage : non comptée")
			if panneaux.is_empty():
				_faute("plus aucun panneau après la revue des emplacements")
				return _finir(dom, plan)
			var choix: int = clampi(int(plan.get("epingle")), 0, panneaux.size() - 1)
			var pied: Vector3 = panneaux[choix][1]
			pied.y = 0.0                              # (les vues donnent des hauteurs au-dessus du sol)
			var f2: Vector2 = panneaux[choix][2]
			var f: Vector3 = Vector3(f2.x, 0.0, f2.y)
			var t: Vector3 = Vector3(-f2.y, 0.0, f2.x)
			var vues: Array = [
				[pied + f * 8.5 + Vector3(0, 2.3, 0), pied + Vector3(0, 2.5, 0)],
				[pied + f * 2.6 + t * 0.2 + Vector3(0, 2.4, 0), pied + t * 0.2 + Vector3(0, 2.45, 0)],
				[pied + f * 1.5 - t * 1.2 + Vector3(0, 2.3, 0), pied - t * 1.2 + Vector3(0, 2.3, 0)],
				[pied + f * 13.0 + t * 11.0 + Vector3(0, 2.6, 0), pied + Vector3(0, 2.2, 0)],
				[pied + f * 42.0 + t * 6.0 + Vector3(0, 5.0, 0), pied + Vector3(0, 2.0, 0)],
				[pied - f * 9.0 - t * 5.0 + Vector3(0, 2.4, 0), pied + Vector3(0, 2.2, 0)],
			]
			if "--tous" in OS.get_cmdline_user_args():
				vues.clear()
				for e in panneaux:
					var pk: Vector3 = e[1]
					pk.y = 0.0
					var fk: Vector3 = Vector3((e[2] as Vector2).x, 0.0, (e[2] as Vector2).y)
					var tk: Vector3 = Vector3(-fk.z, 0.0, fk.x)
					vues.append([pk + fk * 10.0 + tk * 5.0 + Vector3(0, 2.8, 0), pk + Vector3(0, 2.3, 0)])
				plan.set("epingle", -1)
			for v in vues:
				# (hauteurs au-dessus du sol local : la caméra et la visée sont recalées par le banc de capture)
				var c: Vector3 = v[0]
				var w: Vector3 = v[1]
				_suite.append([Vector3(c.x, c.y, c.z), Vector3(w.x, w.y, w.z)])
			# la première vue remplace celle de la ligne de commande
			var v0: Array = _suite.pop_front()
			var c0: Vector3 = v0[0]
			var w0: Vector3 = v0[1]
			var rc: Vector3 = Vector3(c0.x - w0.x, 0.0, c0.z - w0.z).normalized() * 25.0
			_main.skieur.global_position = Vector3(c0.x + rc.x, _main.relief.hauteur_sol(c0.x + rc.x, c0.z + rc.z) + 1.0, c0.z + rc.z)
			get_root().get_camera_3d().look_at_from_position(Vector3(c0.x, _sol_cam(c0.x, c0.z) + c0.y, c0.z),
				Vector3(w0.x, _sol_cam(w0.x, w0.z) + w0.y, w0.z))
			if "--sans-plan" in OS.get_cmdline_user_args():      # (témoin : la même vue sans les panneaux)
				plan.visible = false
			return _finir(dom, plan)
	return false


func _finir(_dom: Node, plan: Node3D) -> bool:
	_mauvais = not _fautes.is_empty()
	_etape = 9
	_f_etape = _f
	print("BANC_PLAN_PISTES %d panneaux, %d pistes (%d fermées), %d remontées (%d fermées), %d dessins, image %s, %d écarts : %s" % [
			(plan.get("panneaux") as Array).size() if plan != null else 0, int(plan.get("n_pistes")) if plan != null else 0,
			int(plan.get("n_pistes_fermees")) if plan != null else 0, int(plan.get("n_remontees")) if plan != null else 0,
			int(plan.get("n_remontees_fermees")) if plan != null else 0, int(plan.get("dessins")) if plan != null else 0,
			"relue" if _image_lue else "non relue (sans écran)", _fautes.size(), "ÉCHEC" if _mauvais else "OK"])
	return false
