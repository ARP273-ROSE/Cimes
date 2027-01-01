## Banc de la sortie des téléphériques va-et-vient d'une station quelconque, comme un joueur : le skieur, à pied, est pris
## au quai aval, monte, et à l'arrivée en haut
##     (posé debout dans la cabine du quai aval, portes ouvertes)
##   - reste immobile T_IMMOBILE s dans la cabine, puis marche (entrée poussée, comme la manette) vers le quai, puis
##     vers le fond de la gare, en longeant les murs qui l'arrêtent (vers l'axe de la ligne, puis de nouveau vers le fond…) :
##     il doit quitter la cabine, tenir debout sur le quai, puis se trouver debout à ciel ouvert à D_SORTIE m de la cabine
##     (sorti de la gare ; D_SORTIE ESTIMÉ : plus que la longueur d'un quai) ; sa position est relevée chaque seconde,
##     avec ce qu'il heurte ;
##   - pendant tout l'arrêt à quai, on compte les changements d'état des portes (ouvertes / fermées) : un arrêt en compte
##     deux, une ouverture et une fermeture ; la cabine ne doit pas changer de zone (gare / ligne) pendant l'arrêt.
## Aucun nom de ligne ici.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_sortie_tph.gd -- --mode=normal --station=X.cimes --lignes=clé,clé [--embarquer]
## (--embarquer : le skieur, à pied, n'est pas posé dans la cabine mais au sol à D_EMBARQUER m derrière le nez aval, dans
##  l'axe de la ligne, et marche vers la cabine à quai : il doit y monter seul — quai relevé, marche, portillon)
extends SceneTree

const T_IMMOBILE: float = 6.0
const D_SORTIE: float = 22.0
const D_EMBARQUER: float = 22.0

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _a_faire: Array = []
var _lg: Telepherique = null
var _seules: PackedStringArray = PackedStringArray()
var _etape: String = "init"
var _t: float = 0.0
var _debut: int = 0
var _cab: int = -1
var _portes: int = -1
var _changements: Array = []
var _t_arret: float = 0.0
var _en_arret: bool = false
var _arret_fini: bool = false
var _p_cabine: Vector3 = Vector3.ZERO
var _sorti_cabine: float = -1.0
var _sur_quai: float = -1.0
var _loin: float = 0.0
var _heurts: Dictionary = {}
var _pose: bool = false
var _zone: String = ""
var _zones: int = 0
var _rassis: int = 0
var _cap: int = 0
var _t_cap: float = 0.0
var _p_cap: Vector3 = Vector3.ZERO
var _virages: int = 0
var _d_min: float = INF
var _d_max: float = -INF
var _embarquer: bool = false
var _t_emb: float = -1.0
var _y_emb: float = 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a == "--embarquer":
			_embarquer = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _aller(e: String) -> void:
	_etape = e
	_t = 0.0


func _suivante() -> void:
	if _a_faire.is_empty():
		print("BANC_SORTIE_TPH " + ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		_aller("fin")
		return
	_lg = _a_faire.pop_front()
	_debut = Time.get_ticks_msec()
	_cab = -1
	_portes = -1
	_changements = []
	_en_arret = false
	_arret_fini = false
	_sorti_cabine = -1.0
	_sur_quai = -1.0
	_loin = 0.0
	_heurts = {}
	_pose = false
	_zones = 0
	_rassis = 0
	_cap = 0
	_virages = 0
	_d_min = INF
	_d_max = -INF
	_t_emb = -1.0
	_main.skieur.entree = Vector2.ZERO
	_main.aller_a_remontee(_lg)
	_aller("construction")


## Portes de la cabine suivie pendant son arrêt en haut, telles qu'elles sont dessinées (ouverture posée sur le véhicule) :
## changements d'état datés depuis l'arrêt, jusqu'à ce que la cabine ait redescendu de 5 m ; écart de la cabine au quai
## (rebond du câble) et changements de zone (gare / ligne) pendant l'arrêt.
func _suivre_portes() -> void:
	if _cab < 0 or _arret_fini:
		return
	var L: float = _lg.longueur_h()
	var d: float = float(_lg._vehicules[_cab][1])
	if not _en_arret:
		if not (_lg._phase == "quai" and absf(d - _lg._x_quai(false)) < 2.0):
			return
		_en_arret = true
		_t_arret = 0.0
		_portes = 0
		_zone = _lg.zone_vehicule(_cab)
	if d < _lg._x_quai(false) - 5.0:
		_arret_fini = true
		return
	_t_arret += 1.0 / 60.0
	if _lg._phase == "quai":
		_d_min = minf(_d_min, d - _lg._x_quai(false))
		_d_max = maxf(_d_max, d - _lg._x_quai(false))
		var zn: String = _lg.zone_vehicule(_cab)
		if zn != _zone:
			_zone = zn
			_zones += 1
	var o: int = int(float((_lg.vehicule(_cab) as VehiculeRemontee)._etat_anim[3]) > 0.5)
	if o != _portes:
		_portes = o
		_changements.append("%.2f s %s" % [_t_arret, "ouvertes" if o == 1 else "fermées"])


func _heurt(sk: CharacterBody3D) -> String:
	var noms: PackedStringArray = PackedStringArray()
	for k in range(sk.get_slide_collision_count()):
		var c: KinematicCollision3D = sk.get_slide_collision(k)
		if c.get_normal().y > 0.7:
			continue
		var n: Node = c.get_collider() as Node
		var nom: String = "?" if n == null else "%s/%s" % [n.get_parent().name if n.get_parent() != null else "", n.name]
		nom += " (normale %s)" % str(c.get_normal().snappedf(0.1))
		if not nom in noms:
			noms.append(nom)
		_heurts[nom] = int(_heurts.get(nom, 0)) + 1
	return ", ".join(noms)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _etape == "fin" or relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	var sk: SkieurJoueur = _main.skieur
	var rm: RemonteesDomaine = _main.remontees
	_t += 1.0 / 60.0
	_suivre_portes()
	match _etape:
		"init":
			for e in rm.lignes:
				if e[0] is Telepherique and String(e[0].name) in _seules:
					_a_faire.append(e[0])
			_verif("téléphériques demandés présents", _a_faire.size() == _seules.size() and not _a_faire.is_empty(), "%d sur %d" % [_a_faire.size(), _seules.size()])
			_suivante()
		"construction":
			_main.collisions.assurer_autour(_lg.global_transform.origin)
			if _lg.pret:
				_aller("attente")
			elif Time.get_ticks_msec() - _debut > 300000:
				_verif("%s : construit" % _lg.name, false, "pas prêt après 300 s réelles")
				_suivante()
		"attente":
			# une cabine au quai aval, portes ouvertes : le skieur y est posé debout, à pied ; le jeu l'y assoit
			if not rm.a_bord.is_empty() and rm.a_bord[0] == _lg:
				_cab = int(rm.a_bord[1])
				if _embarquer:
					sk.entree = Vector2.ZERO
					_verif("%s : monté seul dans la cabine depuis le sol" % _lg.name, true, "en %.1f s de marche, %.2f m plus haut qu'au départ" % [
						_t - _t_emb, sk.global_position.y - _y_emb])
				_aller("trajet")
			elif _t > 900.0:
				_verif("%s : pris au quai aval" % _lg.name, false, "rien en 900 s, skieur à %s" % str(sk.global_position.snappedf(0.1)))
				_suivante()
			elif _embarquer and _pose:
				# vers la cabine à quai, entrée poussée à fond
				var vc: Node3D = _lg.vehicule(0) if _lg.zone_vehicule(0) == "gare_aval" else _lg.vehicule(1)
				var dv: Vector3 = vc.global_position - sk.global_position
				sk.cam_yaw = atan2(-dv.x, -dv.z)
				sk.entree = Vector2(0, 1)
				var h2: String = _heurt(sk)
				if int(round((_t - _t_emb) * 60.0)) % 120 == 1:
					print("       vers la cabine %2.0f s : skieur %s (+%.2f m), à %.1f m de la cabine, au sol %s%s" % [_t - _t_emb, str(sk.global_position.snappedf(0.01)),
						sk.global_position.y - _y_emb, Vector2(dv.x, dv.z).length(), sk.is_on_floor(), (" ; heurte " + h2) if h2 != "" else ""])
				if _t - _t_emb > 60.0:
					sk.entree = Vector2.ZERO
					var hs2: PackedStringArray = PackedStringArray()
					for k in _heurts:
						hs2.append("%s × %d" % [k, _heurts[k]])
					_verif("%s : monté seul dans la cabine depuis le sol" % _lg.name, false, "pas à bord après 60 s, skieur %s (+%.2f m), quai à %.2f m ; heurté : %s" % [
						str(sk.global_position.snappedf(0.01)), sk.global_position.y - _y_emb, (_lg.global_transform * Vector3(0, _lg.terrain(0.0), 0)).y,
						", ".join(hs2) if not hs2.is_empty() else "rien"])
					_suivante()
			elif _lg._phase == "quai" and _lg.portes_ouvertes() and rm.a_bord.is_empty() and not _pose and _embarquer:
				# au sol, derrière le nez aval dans l'axe de la ligne
				var pl: Vector3 = _lg.global_transform * Vector3(0.0, 0.0, D_EMBARQUER)
				pl.y = float(_main.relief.hauteur_sol(pl.x, pl.z)) + 0.1
				var rq2 := PhysicsRayQueryParameters3D.create(pl + Vector3(0, 60, 0), pl, sk.collision_mask)
				var rh2: Dictionary = sk.get_world_3d().direct_space_state.intersect_ray(rq2)
				if not rh2.is_empty():
					print("       (point de départ sous un décor : %s à %.2f m)" % [str((rh2["collider"] as Node).get_path()), (rh2["position"] as Vector3).y])
				_main.collisions.assurer_autour(pl)
				sk.activer(pl, 0.0)
				if sk.chausse:
					sk.basculer_ski()
				sk.support = null
				sk.dernier_sol = pl
				_pose = true
				_t_emb = _t
				_y_emb = pl.y
				_heurts = {}
				print("       posé au sol à %s, quai aval à %.2f m" % [str(pl.snappedf(0.01)), (_lg.global_transform * Vector3(0, _lg.terrain(0.0), 0)).y])
			elif _lg._phase == "quai" and _lg.portes_ouvertes() and rm.a_bord.is_empty() and not _pose:
				for i in range(_lg.nombre_vehicules()):
					if _lg.zone_vehicule(i) == "gare_aval":
						var v0: VehiculeRemontee = _lg.vehicule(i)
						var q: Vector3 = v0.vers_monde(v0.place_assise(2)) + Vector3(0, 0.05, 0)
						_main.collisions.assurer_autour(q)
						sk.activer(q, 0.0)
						if sk.chausse:
							sk.basculer_ski()
						sk.support = null
						sk.dernier_sol = q
						_pose = true
		"trajet":
			if rm.a_bord.is_empty():
				var haut: bool = _lg.zone_vehicule(_cab) == "gare_amont"
				_verif("%s : arrivé en haut, portes ouvertes, debout dans la cabine" % _lg.name, haut, "après %.0f s, cabine %d, plancher à %.2f m, quai à %.2f m" % [
					_t, _cab, sk.global_position.y, (_lg.global_transform * Vector3(0, _lg.terrain(_lg.longueur_h()), 0)).y])
				if not haut:
					_suivante()
					return
				_p_cabine = (_lg.vehicule(_cab) as Node3D).global_position
				_aller("immobile")
			elif _t > 1500.0:
				_verif("%s : arrivé en haut" % _lg.name, false, "encore à bord après 1500 s")
				_suivante()
		"immobile":
			if _t >= T_IMMOBILE:
				_aller("sortie")
		"sortie":
			# vers le quai d'abord (côté extérieur de sa voie), puis vers le fond de la gare, entrée poussée à fond
			var v: Node3D = _lg.vehicule(_cab)
			var loc: Vector3 = v.global_transform.affine_inverse() * sk.global_position
			var dc: Vector2 = _lg._demi_caisse()
			var dehors: bool = absf(loc.x) > dc.x + 0.4 or absf(loc.z) > dc.y + 0.4
			var cote: Vector3 = _lg.global_transform.basis.x * signf(_lg._x_brin(_cab == 0))
			if CabineMonoporteur.forme((v as VehiculeRemontee).teinte) == "rivetee":
				cote = -cote          # (ancienne cabine du Sancy : un seul quai, au milieu)
			var dir: Vector3 = cote
			if absf(loc.x) > dc.x + 0.6 or _cap > 0:
				# sorti de la cabine : vers le fond de la gare ; arrêté par un mur (moins de 0,3 m en 1,5 s), il le longe
				# vers l'axe de la ligne, puis reprend vers le fond au mur suivant, et ainsi de suite
				if _cap == 0:
					_cap = 1
					_t_cap = _t
					_p_cap = sk.global_position
				elif _t - _t_cap > 1.5:
					if Vector2(sk.global_position.x - _p_cap.x, sk.global_position.z - _p_cap.z).length() < 0.3:
						_cap = 3 - _cap
						_virages += 1
					_t_cap = _t
					_p_cap = sk.global_position
				dir = -_lg.global_transform.basis.z if _cap == 1 else -cote
			sk.cam_yaw = atan2(-dir.x, -dir.z)
			sk.entree = Vector2(0, 1)
			var h: String = _heurt(sk)
			_rassis += int(not rm.a_bord.is_empty())
			if dehors and _sorti_cabine < 0.0:
				_sorti_cabine = _t
			if dehors and sk.is_on_floor() and _sur_quai < 0.0:
				_sur_quai = _t
				print("       sur le quai à %.1f s : %s" % [_t, str(sk.global_position.snappedf(0.01))])
			_loin = Vector2(sk.global_position.x - _p_cabine.x, sk.global_position.z - _p_cabine.z).length()
			if int(round(_t * 60.0)) % 120 == 1:
				print("       sortie %2.0f s : skieur %s, dans la cabine en %s, vitesse %.2f m/s, au sol %s, à %.1f m%s" % [_t, str(sk.global_position.snappedf(0.01)),
					str(loc.snappedf(0.01)), sk.velocity.length(), sk.is_on_floor(), _loin, (" ; heurte " + h) if h != "" else ""])
			var rq := PhysicsRayQueryParameters3D.create(sk.global_position + Vector3(0, 2.2, 0), sk.global_position + Vector3(0, 60.0, 0), sk.collision_mask, [sk.get_rid()])
			rq.hit_back_faces = true
			var ciel: bool = sk.get_world_3d().direct_space_state.intersect_ray(rq).is_empty()
			var sorti: bool = _loin >= D_SORTIE and sk.is_on_floor() and ciel and dehors
			if sorti or _t > 90.0:
				sk.entree = Vector2.ZERO
				_verif("%s : sorti de la cabine" % _lg.name, _sorti_cabine >= 0.0, ("en %.1f s" % _sorti_cabine) if _sorti_cabine >= 0.0 else "toujours dedans après %.0f s de marche" % _t)
				print("       images où le jeu l'a rassis dans la cabine pendant la sortie : %d" % _rassis)
				_verif("%s : debout sur le quai" % _lg.name, _sur_quai >= 0.0, ("à %.1f s" % _sur_quai) if _sur_quai >= 0.0 else "")
				_verif("%s : sorti de la gare (%.0f m de la cabine, debout, à ciel ouvert)" % [_lg.name, D_SORTIE], sorti,
					"à %.1f m après %.0f s et %d changement(s) de direction, en %s, ciel %s" % [_loin, _t, _virages, str(sk.global_position.snappedf(0.01)),
					"ouvert" if ciel else "couvert"])
				var hs: PackedStringArray = PackedStringArray()
				for k in _heurts:
					hs.append("%s × %d" % [k, _heurts[k]])
				print("       obstacles heurtés pendant la sortie : %s" % (", ".join(hs) if not hs.is_empty() else "aucun"))
				_aller("fin_arret")
		"fin_arret":
			if _arret_fini or _t > 400.0:
				_verif("%s : portes à quai en haut, une ouverture et une fermeture" % _lg.name, _arret_fini and _changements.size() == 2,
					"%d changement(s) en %.0f s d'arrêt : %s" % [_changements.size(), _t_arret, ", ".join(_changements.slice(0, 12))])
				_verif("%s : cabine tenue en gare pendant l'arrêt" % _lg.name, _zones == 0,
					"%d changement(s) de zone, cabine de %+.3f à %+.3f m du quai" % [_zones, _d_min, _d_max])
				_suivante()
