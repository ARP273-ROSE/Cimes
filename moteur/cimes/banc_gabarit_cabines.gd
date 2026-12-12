## Gabarit des cabines au passage d'un édifice (Gros Rognon du Panoramic : rocher et bâtiment sous la ligne) : la ligne
## tourne `--duree` s (400 par défaut) avec le skieur posé à 30 m de l'édifice (les véhicules lointains ne bougent pas) ;
## pour chaque véhicule à moins de `--rayon` m (60) de l'édifice, sa boîte englobante (pièces dessinées, balancement
## compris, dans le repère de l'édifice) ne doit toucher aucune forme de collision du décor ni du sol au mètre, et sa
## garde au sol dessous (rayons vers le bas) doit rester positive.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_gabarit_cabines.gd -- --mode=normal --station=X.cimes \
##       --lignes=CLÉ --edifice=CLÉ [--duree=S] [--rayon=M]
## Sortie : enveloppe des véhicules autour du câble (dessous, dessus, de part et d'autre) et garde la plus faible.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _t_mes: int = 0
var _ok: bool = true
var _cle_ligne: String = ""
var _cle_ed: String = ""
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
		_verif("véhicules passés près de l'édifice", _n > 100 and _x_min < -_rayon * 0.5 and _x_max > _rayon * 0.5,
			"%d mesures, de x = %.0f à %.0f m dans le repère de l'édifice" % [_n, _x_min, _x_max])
		_verif("aucune boîte de véhicule dans une forme du décor ou du sol", _contacts == 0,
			"%d contacts%s" % [_contacts, (", le premier : " + _contact_1) if _contact_1 != "" else ""])
		_verif("garde au sol sous les véhicules", _garde > 0.0, "%.2f m au plus juste, en %s (monde)" % [_garde, str(_garde_ou.snapped(Vector3.ONE * 0.1))])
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
		var boite: BoxShape3D = BoxShape3D.new()
		boite.size = hi - lo
		var qs: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		qs.shape = boite
		qs.transform = tr * Transform3D(Basis.IDENTITY, (lo + hi) * 0.5)
		qs.collision_mask = masque
		var touches: Array = etat.intersect_shape(qs, 4)
		if not touches.is_empty():
			_contacts += 1
			if _contact_1 == "":
				_contact_1 = "%s à x = %.1f m (repère de l'édifice), t = %.1f s" % [str((touches[0] as Dictionary).get("collider")), lp.x,
					(_f - _t_mes) / 60.0]
		for c in [Vector2(lo.x, lo.z), Vector2(hi.x, lo.z), Vector2(lo.x, hi.z), Vector2(hi.x, hi.z), Vector2((lo.x + hi.x) * 0.5, (lo.z + hi.z) * 0.5)]:
			var w: Vector3 = tr * Vector3(c.x, lo.y, c.y)
			var sol: float = float(_main.relief.hauteur_sol(w.x, w.z))
			var r: Dictionary = etat.intersect_ray(PhysicsRayQueryParameters3D.create(w, w - Vector3(0, 200, 0), masque))
			if not r.is_empty():
				sol = maxf(sol, (r["position"] as Vector3).y)
			if w.y - sol < _garde:
				_garde = w.y - sol
				_garde_ou = w
