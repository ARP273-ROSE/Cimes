## Banc des règles de la dameuse (18/12/2026, retour d'essai) : la nuit, sur une piste en pente moyenne, une dameuse au
## travail (descendante, IA ≤ Dameuses.V_AV) ; le joueur à pied se poste 12 m devant elle : elle ralentit et s'arrête
## sans l'atteindre ; à côté de la cabine on monte (E). Au poste : marche avant en descente (vitesse vraie ≤
## DameusePilote.V_JOUEUR_AV, choix de jeu), marche arrière (≤ V_JOUEUR_AR) ; un mur du décor devant : arrêt net et
## pique de collision (DAMEUSE_HEURT_OBJET).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_dameuse_regles.gd [-- --etape=mur]
##   --etape=mur : version courte, sitôt à bord, seulement le mur et la pique de collision.
##   --etape=pente : sur le plat avant une montée de 18 à 29° : temps de 0 à 40 km/h sur le plat, vitesse vraie en
##   montée, et passage de la rupture de pente sans arrêt ni pique (le relief n'est pas un obstacle).
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t: int = 0
var _ok: bool = true
var _etape: int = 0
var _pil: DameusePilote = null
var _dam: Dictionary = {}
var _p_pied: Vector3 = Vector3.ZERO
var _v_av: float = 0.0
var _v_ar: float = 0.0
var _pente_max: float = 0.0
var _mur: StaticBody3D = null
var _mur_seul: bool = false
var _pente: bool = false
var _cible: Array = []                      # (--etape=pente) [piste, abscisse de la rupture, sens]
var _t_40: float = -1.0
var _v_montee: float = 0.0
var _t_montee: int = 0


func _initialize() -> void:
	_mur_seul = "--etape=mur" in OS.get_cmdline_user_args()
	_pente = "--etape=pente" in OS.get_cmdline_user_args()
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	HeureJeu.revenir_reelle(false)
	print("BANC_DAMEUSE_REGLES " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


func _aller(n: int) -> void:
	_etape = n
	_t = _f


func _tick() -> void:
	_f += 1
	if _f > 60 * 600:
		_verif("délai", false)
		_fin()
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	var dm: Dameuses = _main.dameuses
	match _etape:
		0:
			HeureJeu.regler(2026, 2, 15, 22, 0, 1.0, false)
			_main._t_jour = 0.0
			_main.basculer_skieur()
			_aller(1)
		10:
			if _f - _t < 300:
				return
			_dam = dm.forcer(int(_cible[0]), float(_cible[1]) - float(_cible[2]) * 40.0, float(_cible[2]))
			_aller(2)
		1:
			if _main.remontees == null or not _main.remontees.pret or not _main.mode_skieur or _f - _t < 240:
				return
			_pil = _main.dameuse_pilote
			_verif("la nuit : dameuses et pilote prêts", dm != null and _pil != null and dm.actives)
			if dm == null or _pil == null:
				_fin()
				return
			var c: Vector3 = _main.skieur.global_position
			if _pente:
				_chercher_rupture(dm, c)
				_verif("plat puis montée de 18 à 29° trouvés", not _cible.is_empty(), str(_cible))
				if _cible.is_empty():
					_fin()
					return
				# le skieur près du départ, le temps que le relief s'y charge
				var q0: Vector2 = dm._point(int(_cible[0]), float(_cible[1]) - float(_cible[2]) * 20.0)
				_main.skieur.global_position = Vector3(q0.x, relief.hauteur_sol(q0.x, q0.y) + 0.05, q0.y)
				_main.skieur.velocity = Vector3.ZERO
				_aller(10)
				return
			var best: Array = []
			var dmin: float = INF
			for x in dm._echantillons(Vector2(c.x, c.z), 0.0, 3000.0):
				var pe: float = absf(dm.pente(int(x[0]), float(x[1])))
				var d: float = (x[2] as Vector2).distance_to(Vector2(c.x, c.z))
				if pe > 0.2 and pe < 0.4 and dm._long(int(x[0])) > 300.0 and d < dmin:
					dmin = d
					best = x
			_verif("piste en pente moyenne trouvée", not best.is_empty(), str(best))
			if best.is_empty():
				_fin()
				return
			var sens: float = -1.0 if dm.pente(int(best[0]), float(best[1])) > 0.0 else 1.0   # descendante
			_dam = dm.forcer(int(best[0]), float(best[1]), sens)
			_aller(2)
		2:
			if _f - _t < 60:
				return
			_verif("au travail, vitesse IA ≤ plafond", float(_dam.get("v_vraie", 0.0)) > 1.0
				and float(_dam["v_vraie"]) <= Dameuses.V_AV + 0.01, "%.1f km/h" % (float(_dam.get("v_vraie", 0.0)) * 3.6))
			# le joueur à pied, 12 m devant la lame
			var r: Node3D = _dam["noeud"]
			var p: Vector3 = r.global_transform * Vector3(0.0, 0.0, -(Dameuses.DEMI_LONG + 12.0))
			p.y = relief.hauteur_sol(p.x, p.z) + 0.05
			if _main.skieur.chausse:
				_main.basculer_ski()
			_main.skieur.global_position = p
			_main.skieur.velocity = Vector3.ZERO
			_aller(3)
		3:
			if _f - _t == 30:
				_verif("elle ralentit pour le piéton", bool(_dam.get("retenue", false)) and float(_dam.get("frein", 1.0)) < 0.9,
					"frein %.2f" % float(_dam.get("frein", 1.0)))
			if _f - _t < 60 * 6:
				return
			var dc: float = float(Dameuses.distance_caisse(_dam, _main.skieur.global_position)[0])
			_verif("arrêtée devant le piéton, sans l'atteindre", Dameuses.arretee(_dam) and dc > 2.0, "%.1f m de la caisse" % dc)
			var r2: Node3D = _dam["noeud"]
			var p2: Vector3 = r2.global_transform * Vector3(-3.6, 0.0, -1.0)
			p2.y = relief.hauteur_sol(p2.x, p2.z) + 0.05
			_main.skieur.global_position = p2
			_main.skieur.velocity = Vector3.ZERO
			_aller(4)
		4:
			if _f - _t < 60:
				return
			_verif("toujours arrêtée, à côté de la cabine : on peut monter", Dameuses.arretee(_dam) and _pil.peut_monter())
			_main.agir()
			_verif("E : à bord", _pil.a_bord and _main.skieur.embarque)
			if not _pil.a_bord:
				_fin()
				return
			if _mur_seul:
				_aller(7)
				return
			if _pente:
				_aller(20)
				return
			_pil.commande_banc = Vector2(0.0, 1.0)
			_aller(5)
		5:
			_v_av = maxf(_v_av, _pil.vitesse_vraie)
			_pente_max = maxf(_pente_max, absf(_pil.pente_long))
			if _f - _t < 60 * 6:
				return
			_verif("marche avant (descente) : vitesse vraie ≤ %.0f km/h" % (DameusePilote.V_JOUEUR_AV * 3.6),
				_v_av <= DameusePilote.V_JOUEUR_AV + 0.01 and _v_av > DameusePilote.V_JOUEUR_AV * 0.95,
				"%.1f km/h, pente jusqu'à %.0f°" % [_v_av * 3.6, _pente_max])
			_pil.commande_banc = Vector2(0.0, -1.0)
			_aller(6)
		6:
			_v_ar = maxf(_v_ar, -_pil.vitesse_vraie)
			if _f - _t < 60 * 9:
				return
			_verif("marche arrière : vitesse vraie ≤ %.0f km/h" % (DameusePilote.V_JOUEUR_AR * 3.6),
				_v_ar <= DameusePilote.V_JOUEUR_AR + 0.01 and _v_ar > DameusePilote.V_JOUEUR_AR * 0.95, "%.1f km/h" % (_v_ar * 3.6))
			_pil.commande_banc = Vector2(0.0, 0.0)
			_aller(7)
		7:
			if _f - _t < 60:
				return
			_mur = StaticBody3D.new()
			_mur.collision_layer = CollisionsJeu.COUCHE_DECOR
			_mur.collision_mask = 0
			var cs_m := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(14.0, 6.0, 1.0)
			cs_m.shape = bx
			_mur.add_child(cs_m)
			_main.add_child(_mur)
			var rm: Node3D = _dam["noeud"]
			var fw: Vector3 = Vector3(-sin(_pil._yaw), 0.0, -cos(_pil._yaw))
			_mur.global_transform = Transform3D(Basis(Vector3.UP, _pil._yaw), rm.global_position + fw * 12.0 + Vector3(0.0, 2.0, 0.0))
			PNQuips._ms_derniere = -1000000       # (écart commun des piques : celles du piéton, plus tôt)
			_pil.commande_banc = Vector2(0.0, 0.6)
			_aller(8)
		8:
			if _f - _t < 60 * 5:
				return
			_verif("mur : arrêtée net", _pil.bloque, "heurt %s" % _pil.heurt_quoi)
			_verif("pique de collision déclenchée et dite", "DAMEUSE_HEURT_OBJET" in _pil.piques_voulues
				and _pil.derniere_pique == "DAMEUSE_HEURT_OBJET", "voulues %s, dite %s" % [str(_pil.piques_voulues), _pil.derniere_pique])
			_pil.commande_banc = Vector2.INF
			_fin()
		20:
			# plein avant, cap sur l'axe de la piste 40 m au-delà de la rupture
			var sv: float = float(_cible[1]) + float(_cible[2]) * 40.0
			var q: Vector2 = dm._point(int(_cible[0]), clampf(sv, 0.0, dm._long(int(_cible[0]))))
			var pp: Vector3 = _pil._pos
			var err: float = wrapf(atan2(-(q.x - pp.x), -(q.y - pp.z)) - _pil._yaw, -PI, PI)
			_pil.commande_banc = Vector2(clampf(-err * 2.0, -1.0, 1.0), 1.0)
			var tt: float = float(_f - _t) / 60.0
			if _t_40 < 0.0 and _pil.vitesse_vraie >= DameusePilote.V_JOUEUR_AV - 0.15:
				_t_40 = tt                       # (départ arrêté sur le plat ; la rupture peut venir avant les 40 km/h)
			if _pil.pente_long > 15.0:
				_v_montee = maxf(_v_montee, _pil.vitesse_vraie)
				_t_montee += 1
			_pente_max = maxf(_pente_max, _pil.pente_long)
			if _pil.bloque:
				_verif("rupture de pente : jamais bloquée", false, "heurt %s à %.1f s, pente %.0f°" % [_pil.heurt_quoi, tt, _pil.pente_long])
				_fin()
				return
			if _t_montee < 60 * 2 and tt < 30.0:
				return
			_verif("0 → %.0f km/h en 4 à 5 s (ESTIMÉ), départ arrêté sur le plat" % (DameusePilote.V_JOUEUR_AV * 3.6), _t_40 > 0.0 and _t_40 <= 5.5,
				"%.1f s" % _t_40)
			_verif("rupture de pente franchie sans arrêt (montée jusqu'à %.0f°)" % _pente_max, _t_montee >= 60 * 2 and _pente_max >= 15.0)
			_verif("en montée : vitesse vraie au plafond, pas bridée", _v_montee >= DameusePilote.V_JOUEUR_AV * 0.95,
				"%.1f km/h" % (_v_montee * 3.6))
			var hq: Array = _pil.piques_voulues.filter(func(k: String) -> bool: return k.begins_with("DAMEUSE_HEURT") or k == "DAMEUSE_PENTE")
			_verif("aucune pique d'obstacle ni de pente", hq.is_empty(), str(_pil.piques_voulues))
			_pil.commande_banc = Vector2.INF
			_fin()


## (--etape=pente) Une piste plate (< 4°) sur 45 m, puis qui monte de 18 à 29° dans le même sens (la plus proche de 24°).
func _chercher_rupture(dm: Dameuses, c: Vector3) -> void:
	var best: float = INF
	var vues: Dictionary = {}
	for x in dm._echantillons(Vector2(c.x, c.z), 0.0, 6000.0):
		var i: int = int(x[0])
		if vues.has(i):
			continue
		vues[i] = true
		var lg: float = dm._long(i)
		for k in range(0, int(lg / 5.0)):
			var sb: float = 5.0 * k
			for sens in [1.0, -1.0]:
				if sb - sens * 50.0 < 5.0 or sb - sens * 50.0 > lg - 5.0 or sb + sens * 35.0 < 5.0 or sb + sens * 35.0 > lg - 5.0:
					continue
				var plat: float = 0.0
				for d in [12.0, 25.0, 40.0]:
					plat = maxf(plat, absf(dm.pente(i, sb - sens * d)))
				if plat > 0.07:
					continue
				var m1: float = sens * dm.pente(i, sb + sens * 12.0)
				var m2: float = sens * dm.pente(i, sb + sens * 25.0)
				if minf(m1, m2) < 0.32 or maxf(m1, m2) > 0.55:
					continue
				var sc: float = absf(m1 - 0.45) + absf(m2 - 0.45) + dm._point(i, sb).distance_to(Vector2(c.x, c.z)) / 20000.0
				if sc < best:
					best = sc
					_cible = [i, sb, sens, "%.0f°/%.0f° après un plat ≤ %.0f°" % [rad_to_deg(atan(m1)), rad_to_deg(atan(m2)), rad_to_deg(atan(plat))]]
