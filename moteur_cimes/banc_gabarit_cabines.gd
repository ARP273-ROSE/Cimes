## Gabarit des cabines au passage d'un édifice (Gros Rognon du Panoramic : rocher et bâtiment sous la ligne) : la ligne
## tourne `--duree` s (400 par défaut) avec le skieur posé à 30 m de l'édifice (les véhicules lointains ne bougent pas) ;
## pour chaque véhicule à moins de `--rayon` m (60) de l'édifice, sa boîte englobante (pièces dessinées, balancement
## compris, dans le repère de l'édifice) ne doit toucher aucune forme de collision du décor ni du sol au mètre, et sa
## garde au sol dessous (rayons vers le bas) doit rester positive. Là où le relief de la station est percé
## (ReliefBuilder.percer_volume : pièce `relief` d'édifice à `percer`, rien n'y est dessiné), seul le décor compte.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_gabarit_cabines.gd -- --mode=normal --station=X.cimes \
##       --lignes=CLÉ --edifice=CLÉ [--duree=S] [--rayon=M] [--sous=ALT,X0,X1] [--profil] [--gare]
## --gare : l'édifice est une gare de la ligne — seules ses pièces comptent (la caisse y est au niveau du quai et du
## sol), les pièces touchées sont listées, et les véhicules n'ont pas à passer de part et d'autre.
## --halle=aval ou amont : au lieu d'un édifice, les murs de la gare de funitel décrite par la station (GareFunitel).
## --pylones : au lieu d'un édifice, tous les pylônes d'un funitel (GabaritPylones), cabine penchée par une rafale de
## travers de --vent m/s (28 par défaut, 100 km/h) ; 10 cm au moins.
## Sortie : enveloppe des véhicules autour du câble (dessous, dessus, de part et d'autre) et garde la plus faible.
## --sous=ALT,X0,X1 : les véhicules dont le centre passe entre x = X0 et X1 (repère de l'édifice) restent entiers sous
## l'altitude ALT (faîte d'un bâtiment que la ligne traverse). --profil : bas et haut des boîtes par tranche de 4 m, relief de la station dessous
## (hauteur_sol, sans les édifices).
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _t_mes: int = 0
var _ok: bool = true
var _cle_ligne: String = ""
var _cle_ed: String = ""
var _halle: String = ""
var _pylones: bool = false
var _vent: float = 28.0
var _duree: int = 400
var _rayon: float = 60.0
var _lg: Node = null
var _ed: Node3D = null
var _debut: int = 0
var _n: int = 0
var _contacts: int = 0
var _contact_1: String = ""
var _garde: float = INF
var _garde_ou: Vector3 = Vector3.ZERO
var _x_min: float = INF
var _x_max: float = -INF
var _sous: Vector3 = Vector3(INF, 0.0, 0.0)     # altitude, x0, x1
var _sous_n: int = 0
var _sous_haut: float = -INF
var _profil: bool = false
var _gare: bool = false
var _par_piece: Dictionary = {}
var _ou_piece: Dictionary = {}
var _n_perce: int = 0                           # mesures où le relief de la station est percé (décor seul)
var _tranches: Dictionary = {}                  # tranche de 4 m → [bas le plus bas, haut le plus haut]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_cle_ligne = a.trim_prefix("--lignes=")
		elif a.begins_with("--edifice="):
			_cle_ed = a.trim_prefix("--edifice=")
		elif a.begins_with("--duree="):
			_duree = int(a.trim_prefix("--duree="))
		elif a.begins_with("--rayon="):
			_rayon = float(a.trim_prefix("--rayon="))
		elif a.begins_with("--sous="):
			var t: PackedStringArray = a.trim_prefix("--sous=").split(",")
			if t.size() == 3:
				_sous = Vector3(float(t[0]), float(t[1]), float(t[2]))
		elif a.begins_with("--halle="):
			_halle = a.trim_prefix("--halle=")
			_gare = true
		elif a.begins_with("--vent="):
			_vent = float(a.trim_prefix("--vent="))
		elif a == "--pylones":
			_pylones = true
		elif a == "--gare":
			_gare = true
		elif a == "--profil":
			_profil = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_GABARIT_CABINES " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)
	_f = -1000000


## Le point est-il dans un volume où le relief de la station n'est pas dessiné ?
func _percee(w: Vector3) -> bool:
	var vols: Variant = _main.relief.get("_volumes")
	if not (vols is Dictionary):
		return false
	for l in (vols as Dictionary).values():
		for xf in l:
			var q: Vector3 = (xf as Transform3D).affine_inverse() * w
			if absf(q.x) <= 1.0 and absf(q.y) <= 1.0 and absf(q.z) <= 1.0:
				return true
	return false


## Contact (intersect_shape ou intersect_ray) avec le relief de la station (couche relief, ou forme « relief » du
## corps du décor : CollisionsJeu._forme_relief) ?
func _de_relief(t: Dictionary) -> bool:
	var co: Object = t.get("collider")
	if not (co is CollisionObject3D):
		return false
	if ((co as CollisionObject3D).collision_layer & CollisionsJeu.COUCHE_DECOR) == 0:
		return true
	var own: Object = (co as CollisionObject3D).shape_owner_get_owner((co as CollisionObject3D).shape_find_owner(int(t.get("shape", 0))))
	return own is Node and (own as Node).has_meta("relief")


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 0 or relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		for e in _main.remontees.lignes:
			if String(e[0].name) == _cle_ligne:
				_lg = e[0]
		if _lg == null:
			_verif("ligne « %s » trouvée" % _cle_ligne, false)
			_fin()
			return
		_debut = Time.get_ticks_msec()
		_main.aller_a_remontee(_lg)
		return
	if not bool(_lg.get("pret")):
		if Time.get_ticks_msec() - _debut > 300000:
			_verif("%s prête en 300 s" % _cle_ligne, false)
			_fin()
		return
	if _pylones:
		for r in load("res://cimes/gabarit_pylones.gd").mesurer(_lg, _vent):
			_verif("%s, brin %s : 10 cm de jeu à %.0f m/s de travers" % [r["nom"], "montant" if r["montee"] else "descendant", _vent],
				float(r["jeu"]) >= 0.10 and float(r["jeu_fixe"]) > 0.0, "cabine %.2f m (%s) ; cadre %.2f m (%s)" % [r["jeu"], r["ou"], r["jeu_fixe"], r["ou_fixe"]])
		_fin()
		return
	if _ed == null and _halle != "":
		for h in _lg.find_children("Halle", "Node3D", true, false):
			if String(h.get_parent().name) == ("GareAval" if _halle == "aval" else "GareAmont") and h.has_node("CollisionsHalle"):
				_ed = h
		if _ed == null:
			_verif("halle de gare %s posée" % _halle, false)
			_fin()
			return
		_t_mes = _f
		return
	if _ed == null:
		var eds: Node = get_root().find_child("Edifices", true, false)
		if eds == null or not eds.get("pret"):
			return
		for x in eds.edifices:
			if String(x["cle"]) == _cle_ed:
				_ed = x["noeud"]
		if _ed == null:
			_verif("édifice « %s » posé" % _cle_ed, false)
			_fin()
			return
		_t_mes = _f
		return
	if _f - _t_mes > 60 * _duree:
		_verif("véhicules passés près de l'édifice", _n > 100 and (_gare or (_x_min < -_rayon * 0.5 and _x_max > _rayon * 0.5)),
			"%d mesures, de x = %.0f à %.0f m dans le repère de l'édifice" % [_n, _x_min, _x_max])
		_verif("aucune boîte de véhicule dans une pièce de l'édifice" if _gare else "aucune boîte de véhicule dans une forme du décor ou du sol", _contacts == 0,
			"%d contacts%s ; %d mesures sur relief percé (décor seul)" % [_contacts, (", le premier : " + _contact_1) if _contact_1 != "" else "", _n_perce])
		if _gare:
			var noms: Array = _par_piece.keys()
			noms.sort_custom(func(a, b): return int(_par_piece[a]) > int(_par_piece[b]))
			for nom in noms.slice(0, 8):
				print("       pièce touchée (centre, taille, repère de l'édifice) : %s × %d" % [nom, _par_piece[nom]] + ", première boîte de véhicule " + String(_ou_piece.get(nom, "")))
		if _sous.x < INF:
			_verif("véhicules sous %.2f m entre x = %.1f et %.1f" % [_sous.x, _sous.y, _sous.z], _sous_n > 0 and _sous_haut < _sous.x,
				"%d mesures, haut le plus haut %.2f m (marge %.2f m)" % [_sous_n, _sous_haut, _sous.x - _sous_haut])
		if _profil:
			var ks: Array = _tranches.keys()
			ks.sort()
			for k in ks:
				print("PROFIL x %4d .. %4d : bas %.2f  haut %.2f  relief de la station %.2f" % [k * 4, k * 4 + 4, _tranches[k][0],
					_tranches[k][1], _tranches[k][2]])
		_verif("garde au sol sous les véhicules", _garde > 0.0 or _gare, "%.2f m au plus juste, en %s (monde)" % [_garde, str(_garde_ou.snapped(Vector3.ONE * 0.1))])
		_fin()
		return
	var tr: Transform3D = _ed.global_transform
	if (_f - _t_mes) % 120 == 1:
		# (le skieur à 30 m : les véhicules proches de la caméra seulement sont posés à chaque image)
		var q: Vector3 = tr.origin + Vector3(30.0, 0.0, 0.0)
		_main.skieur.global_position = Vector3(q.x, float(_main.relief.hauteur_sol(q.x, q.z)) + 1.5, q.z)
	if (_f - _t_mes) % 3 != 0:
		return
	var inv: Transform3D = tr.affine_inverse()
	var etat: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
	var masque: int = CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_RELIEF
	for e in (_lg.get("_vehicules") as Array):
		var v: Node3D = e[0]
		var lp: Vector3 = inv * v.global_position
		if Vector2(lp.x, lp.z).length() > _rayon:
			continue
		var lo: Vector3 = Vector3(INF, INF, INF)
		var hi: Vector3 = -lo
		for m in v.find_children("*", "VisualInstance3D", true, false):
			var t: Transform3D = inv * (m as VisualInstance3D).global_transform
			var bb: AABB = (m as VisualInstance3D).get_aabb()
			for c in range(8):
				var p: Vector3 = t * bb.get_endpoint(c)
				lo = lo.min(p)
				hi = hi.max(p)
		if not lo.is_finite():
			continue
		_n += 1
		_x_min = minf(_x_min, lp.x)
		_x_max = maxf(_x_max, lp.x)
		# (édifice tourné autour de la verticale seulement : y du repère + niveau 0 = altitude)
		var y_bas: float = (tr * Vector3(0.0, lo.y, 0.0)).y
		var y_haut: float = (tr * Vector3(0.0, hi.y, 0.0)).y
		if lp.x >= _sous.y and lp.x <= _sous.z:
			_sous_n += 1
			_sous_haut = maxf(_sous_haut, y_haut)
		if _profil:
			var k: int = floori(lp.x / 4.0)
			var tv: Array = _tranches.get(k, [INF, -INF, -INF])
			var sol_st: float = -INF
			for c in [Vector2(lo.x, lo.z), Vector2(hi.x, lo.z), Vector2(lo.x, hi.z), Vector2(hi.x, hi.z)]:
				var w2: Vector3 = tr * Vector3(c.x, 0.0, c.y)
				sol_st = maxf(sol_st, float(_main.relief.hauteur_sol(w2.x, w2.z)))
			_tranches[k] = [minf(tv[0], y_bas), maxf(tv[1], y_haut), maxf(tv[2], sol_st)]
		var boite: BoxShape3D = BoxShape3D.new()
		# (dans une gare, le dessous de la caisse est au niveau du quai : 60 cm de jeu sur le plancher, balancement compris)
		var jeu: Vector3 = Vector3(0.0, 0.6, 0.0) if _gare else Vector3.ZERO
		boite.size = hi - lo - jeu
		var qs: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		qs.shape = boite
		qs.transform = tr * Transform3D(Basis.IDENTITY, (lo + hi + jeu) * 0.5)
		var dessous: Array = [Vector2(lo.x, lo.z), Vector2(hi.x, lo.z), Vector2(lo.x, hi.z), Vector2(hi.x, hi.z)]
		var perce: bool = true
		for c in dessous:
			perce = perce and _percee(tr * Vector3(c.x, lo.y, c.y)) and _percee(tr * Vector3(c.x, hi.y, c.y))
		qs.collision_mask = masque
		if perce:
			_n_perce += 1
		var touches: Array = []
		for t in etat.intersect_shape(qs, 16):
			if _gare:
				# (dans une gare, la caisse est au niveau du quai de sa ligne et du sol : seules les pièces de l'édifice comptent)
				var co: CollisionObject3D = t.get("collider") as CollisionObject3D
				if co == null or not _ed.is_ancestor_of(co):
					continue
				var fo: CollisionShape3D = co.shape_owner_get_owner(co.shape_find_owner(int(t["shape"]))) as CollisionShape3D
				if fo != null:
					var nom: String = "%s %s" % [str((_ed.global_transform.affine_inverse() * fo.global_position).snappedf(0.1)),
						str((fo.shape as BoxShape3D).size.snappedf(0.1)) if fo.shape is BoxShape3D else fo.shape.get_class()]
					if not _par_piece.has(nom):
						_ou_piece[nom] = "%s à %s" % [str(lo.snappedf(0.1)), str(hi.snappedf(0.1))]
					_par_piece[nom] = int(_par_piece.get(nom, 0)) + 1
				touches.append(t)
			elif not (perce and _de_relief(t)):
				touches.append(t)
		if not touches.is_empty():
			_contacts += 1
			if _contact_1 == "":
				_contact_1 = "%s à x = %.1f m (repère de l'édifice ; boîte %s à %s), t = %.1f s" % [
					str((touches[0] as Dictionary).get("collider")), lp.x, str(lo.snapped(Vector3.ONE * 0.1)),
					str(hi.snapped(Vector3.ONE * 0.1)), (_f - _t_mes) / 60.0]
		for c in [Vector2(lo.x, lo.z), Vector2(hi.x, lo.z), Vector2(lo.x, hi.z), Vector2(hi.x, hi.z), Vector2((lo.x + hi.x) * 0.5, (lo.z + hi.z) * 0.5)]:
			var w: Vector3 = tr * Vector3(c.x, lo.y, c.y)
			var pc: bool = _percee(w)
			var sol: float = -INF if pc else float(_main.relief.hauteur_sol(w.x, w.z))
			var de: Vector3 = w
			for _essai in range(8):
				var r: Dictionary = etat.intersect_ray(PhysicsRayQueryParameters3D.create(de, w - Vector3(0, 200, 0), masque))
				if r.is_empty():
					break
				if pc and _de_relief(r):
					de = (r["position"] as Vector3) - Vector3(0, 0.01, 0)
					continue
				sol = maxf(sol, (r["position"] as Vector3).y)
				break
			if w.y - sol < _garde:
				_garde = w.y - sol
				_garde_ou = w