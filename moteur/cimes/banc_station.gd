## Banc d'une station quelconque (--station=…) : on arrive à ski, puis on prend de bout en bout la première
## remontée de chaque modèle que la station porte — posé au point d'embarquement, emporté, déposé près de la gare
## amont, plus haut qu'au départ. Aucun nom de ligne ici : le banc lit ce que la station contient.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_station.gd -- --mode=normal --station=X.cimes
## Cabines où l'on entre à pied (`_a_pied` : funitel, 3S et toute télécabine débrayable) :
## le skieur attend sur le quai, à côté du passage des cabines, MARCHE dans celle qui passe portes ouvertes (vraies
## collisions : parois, vantaux, banquettes), fait le trajet, puis ressort à pied sur le quai d'arrivée. Posé dans le
## passage des cabines, il est poussé par leur paroi de bout et n'entre que si le lanceur la lui fait traverser
## (télécabines : paroi à 0,80 m du milieu ; au hasard, jamais à la Perdrix de 1974, essais du 27/12/2026) — jamais
## dans la grande caisse d'un funitel (paroi à 1,44 m). `--par-la-porte` : ancienne option, désormais d'office.
## Quai de départ sous un ouvrage (plate-forme d'une gare voisine) : relevé en échec, puis essai par le quai d'arrivée.
## `--suivi` : toutes les 2 s d'attente, place du skieur et des cabines de la gare aval.
extends SceneTree

var _main: Node = null
## Ligne et gare (aval ?) du quai essayé par _essais_quai : la ligne elle-même, ou le tronçon du dessous à une
## intermédiaire à arrêt réel.
var _lq: LigneRemontee = null
var _av_q: bool = true
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _phase: int = 0
var _t: float = 0.0
var _a_faire: Array = []
var _lg: LigneRemontee = null
var _y0: float = 0.0
var _repris: bool = false
var _i_funi: int = -1            # rame du funiculaire où il est posé
var _debut_ligne: int = 0
## Va-et-vient à quai fermé (funiculaire, téléphérique) : on y monte par leurs portes, pas à un point de la ligne
## (hors du banc par modèle ; un téléphérique nommé par --lignes est pris dans sa cabine à quai, voir `_tph`).
const NON_COUVERTES: Array = ["cabine_funi", "cabine_tph"]


## `--modeles=a,b` : ces modèles seulement (pour chercher la cause d'un échec sans rejouer toute la station).
var _seuls: PackedStringArray = PackedStringArray()
## `--lignes=clé,clé` : ces lignes-là (quel que soit leur modèle). Tronçon bas d'une ligne à plusieurs tronçons : on
## doit rester à bord à la gare intermédiaire et être déposé en haut du tronçon haut.
var _lignes: PackedStringArray = PackedStringArray()
var _relaye: bool = false
## Télécabine moderne (GareTcdModerne : quai au-dessus d'une fosse) : on y entre et on en sort toujours à pied ; avant, le
## skieur essaie le quai (_essais_quai). `--a-ski` : il arrive skis aux pieds et les retrouve dans la cabine ;
## `--modernes` : liste celles de la station et essaie les deux premières.
## `--descendre-inter` : avec --lignes, on demande la descente (bouton DESCENDRE ICI) : déposé à la 1re intermédiaire.
var _descendre: bool = false
var _lg_bord: LigneRemontee = null
var _etape: int = 0
var _pas: Array = []                     # (derniers pas de l'essai de poussée)
var _creux: Array = []
var _cab_visee: int = -1
var _cote_arrivee: bool = false
var _but_sortie: Vector3 = Vector3.ZERO      # (sens de la sortie : vers le quai)
var _cab_sortie: VehiculeRemontee = null
var _saut: float = 0.0
var _p_prec: Vector3 = Vector3.ZERO
## Gare d'angle (Grand Paradis) : vitesse du skieur à bord (m/s, d'une image à l'autre) dans la zone de la gare d'angle —
## [plus basse, plus haute, temps passé (s), nombre d'images].
var _angle: Array = []


## Ce qu'on sait de la ligne attendue au moment d'un échec : prête ou non, lancée ou non, laquelle se construit, à
## quelle distance du skieur, à quel cran de qualité.
func _etat() -> String:
	var rm: RemonteesDomaine = _main.remontees
	var ec: LigneRemontee = rm._en_cours
	var pm = _main.get("perf_manager")
	return "prête=%s lancée=%s en cours=%s (%s) à %.0f m ; skieur à %.0f m de la ligne ; cran %s ; traitée=%s ; véhicules=%d" % [
		_lg.pret, _lg.get_meta("lancee", false), ec.name if ec != null else "aucune",
		("%.0f %%" % (100.0 * float(ec.get("avancement")))) if ec != null and ec.get("avancement") != null else "?",
		rm._distance_ligne(ec, _main.skieur.global_position) if ec != null else -1.0,
		rm._distance_ligne(_lg, _main.skieur.global_position), pm.cran if pm != null else "?", _lg.is_processing(),
		_lg.nombre_vehicules() if _lg.pret else -1] + " ; skieur : mode=%s actif=%s embarqué=%s support=%s chaussé=%s physique=%s à %s, vitesse %.1f" % [
		_main.mode_skieur, _main.skieur.actif, _main.skieur.embarque, _main.skieur.support, _main.skieur.chausse,
		_main.skieur.is_physics_processing(), _main.skieur.global_position.snappedf(1.0), _main.skieur.velocity.length()] + _etat_siege(rm)


## Télésiège : pourquoi aucun siège ne le prend (écart au point d'embarquement, répit, dépose, sièges dans la fenêtre).
func _etat_siege(rm: RemonteesDomaine) -> String:
	if _lg.teleski() or _lg.famille.begins_with("cabine") or not _lg.pret:
		return ""
	var p: Vector3 = _main.skieur.global_position
	var q: Vector3 = _lg.global_transform * _lg.point_embarquement(true)
	var o: String = " ; embarquement : écart %s, répit %.1f, déposé de %s, gares proches %s, régime %.2f" % [(p - q).snappedf(0.01), rm._repos,
		(rm._depose[0] as Node).name if not rm._depose.is_empty() else "rien", _lg in rm._lignes_gares(p), _lg.regime()]
	var dm: float = INF
	for i in range(_lg.nombre_vehicules()):
		var v: VehiculeRemontee = _lg.vehicule(i)
		var loc: Vector3 = v.global_transform.affine_inverse() * p
		if loc.length() < dm:
			dm = loc.length()
			o += "" if dm > 12.0 else " ; siège %d à jour %s zone %s skieur %s assise %s" % [i, _lg.vehicule_a_jour(i),
				str(_lg.zone(float(_lg._vehicules[i][1]))), loc.snappedf(0.01), v.place_assise(0).snappedf(0.01)]
	return o


## Debout dans la cabine arrêtée à une gare intermédiaire à arrêt réel (Jardin Alpin) : resté immobile, on y est
## rassis quand elle repart, dans le même sens.
var _arrets_vus: Dictionary = {}


func _arret_inter(rm: RemonteesDomaine) -> bool:
	if rm._reste_cabine.is_empty() or not is_instance_valid(rm._reste_cabine[0]):
		return false
	var lg: LigneRemontee = rm._reste_cabine[0]
	var zn: String = lg.zone_vehicule(int(rm._reste_cabine[1]))
	if not lg.arret_inter(zn):
		return false
	var cle: String = "%s:%s" % [lg.name, zn]
	if not _arrets_vus.has(cle):
		_arrets_vus[cle] = true
		print("       %s : arrêt à la gare intermédiaire (%s), portes ouvertes, resté à bord après %.0f s" % [_lg.name, cle, _t])
	return true


## Téléphérique, pris seulement s'il est nommé par --lignes : embarqué dans la cabine à quai aval.
## Funiculaire nommé par --lignes (souterrain, à l'air libre, ancien) : de même, posé dans la rame à quai aval, portes
## ouvertes. La montée À PIED, du parvis à la rame puis de la rame au dehors en haut, est jouée par les bancs de chaque
## genre : banc_funi_air_libre (arrêts intermédiaires compris), banc_funi_souterrain, banc_funi_historique --pieton.
func _tph(lg: LigneRemontee) -> bool:
	return lg is Telepherique


## Ligne où le banc entre et sort à pied par la porte des cabines.
## (3S : ses cabines ont de vraies parois — posé dans leur passage, il n'était à bord que si une cabine arrivait pile sur
## lui ; sinon la suivante le poussait, ou la dépose le remettait sur son toit : « rien en 60 s », au hasard de l'heure
## d'arrivée, banc du 16/12/2026 à Zermatt et aux 3 Vallées)
func _a_pied(lg: LigneRemontee) -> bool:
	return lg.famille.begins_with("cabine") and not lg.vaetvient() and not lg.pulsee()


## Où il attend (repère de la ligne) : sur le quai, à `ecart` m du flanc des cabines, 2 m avant la ligne d'arrêt (les
## portes se referment 1 m après elle) ; `_cote_arrivee` : le long du brin d'arrivée, 2,5 m après la fin du freinage
## (les portes s'y ouvrent 1 m après elle), quand le quai de départ est encombré.
## Second tronçon d'une intermédiaire à arrêt réel : sur le quai de la cabine qui monte, qui est encore sur le tronçon
## du dessous (LigneRemontee.quai_inter).
## (`ici` : le quai de la gare aval de `lg` elle-même, pour les essais du quai.)
func _attente_quai(lg: LigneRemontee, ecart: float, ici: bool = false) -> Vector3:
	var qi: Array = [] if ici else lg.quai_inter(true)
	if not qi.is_empty():
		var b: LigneRemontee = qi[0]
		var sb: float = b.s_gare(false, float(qi[1]))
		var qb: Vector3 = (b._point_cable(sb)[0] as Vector3) + b._dehors(sb) * (b.demi_interieur().x + 0.35 + ecart)
		qb.y = b.terrain(b.longueur_h()) + 0.05 + (Machinerie3S.H_QUAI if b.tricable() else 0.0)
		if LigneRemontee.GareTcdModerne.quai_releve(b):
			qb.y += LigneRemontee.GareTcdModerne.hauteur(b, false, qb)
		return lg.global_transform.affine_inverse() * (b.global_transform * qb)
	var l: float = lg.longueur_zone(true)
	var s: float = lg.s_gare(true, (LigneRemontee.L_FREIN + 2.5) if _cote_arrivee else (lg.x_arret(l) - 2.0))
	var p: Vector3 = lg._point_cable(s)[0]
	var q: Vector3 = Vector3(p.x, 0.0, p.z) + lg._dehors(s) * (lg.demi_interieur().x + 0.35 + ecart)
	return Vector3(q.x, lg.terrain(0.0) + 0.05 + (Machinerie3S.H_QUAI if lg.tricable() else 0.0)
		+ (LigneRemontee.GareTcdModerne.hauteur(lg, true, q) if LigneRemontee.GareTcdModerne.quai_releve(lg) else 0.0), q.z)


## Marche pulsée (Panoramic) : petites cabines fermées en trains, arrêtées quelques secondes en gare (prolongé tant
## qu'un joueur est sur le quai), un train toutes les deux minutes environ. Comme un joueur : laissé où « Aller à » l'a
## déposé, il marche jusqu'au quai, attend en face de la cabine arrêtée la plus proche et y entre par le côté.
## (Posé au point d'embarquement — sur l'axe de la voie, au pied du quai — et attendu 60 s, il n'était jamais pris : pas
## de train à quai dans ces 60 s, et aucune cabine ne s'arrête sur ce point ; banc du 16/12/2026, t57 à t59.)
const T_PULSE: float = 420.0
var _att: Vector3 = Vector3.INF
var _bord: Vector3 = Vector3.INF


## Attente au départ avant de se replacer (s de jeu).
func _attente_max() -> float:
	return T_PULSE if _pulse(_lg) else 60.0


func _pulse(lg: LigneRemontee) -> bool:
	return lg.pulsee() and lg.famille.begins_with("cabine") and not lg.vaetvient()


## Point du quai de départ (monde), à 1,8 m de l'axe de la voie au droit du point d'arrêt (comme banc_traversee).
func _quai_pulse(lg: LigneRemontee) -> Vector3:
	var p: Vector3 = lg.point_embarquement(true)
	return lg.global_transform * (p + Vector3(signf(p.x) * lg.ecart_quai() if absf(p.x) > 0.05 else 1.8, 0.0, 0.0))


## Gare bâtie : bout, au quai de départ, du chemin à pied de son édifice (pièce « chemin », à moins de 8 m de ce quai), ou
## INF. On attend là comme un joueur : le point calculé en face de la cabine peut tomber dans un local de la gare (cabine
## vitrée du conducteur), et le skieur restait derrière la vitre (31/12/2026).
func _bord_bati(lg: LigneRemontee) -> Vector3:
	var ed: Node = get_root().find_child("Edifices", true, false)
	var best: Vector3 = Vector3.INF
	if ed == null or not bool(ed.get("pret")):
		return best
	var q: Vector3 = _quai_pulse(lg)
	var dm: float = 8.0
	for c in ed.chemins:
		var b: Vector3 = (c[1] as Array)[-1]
		if b.distance_to(q) < dm:
			dm = b.distance_to(q)
			best = b
	return best


## Centre de la boucle de la gare (aval : vrai), monde.
func _ctr_pulse(lg: LigneRemontee, aval: bool) -> Vector3:
	return lg.global_transform * Vector3(0.0, 0.0, lg.l_gare if aval else -(lg.longueur_h() + lg.l_gare))


## Cabine du train arrêté en gare aval la plus proche du skieur (à moins de 30 m), ou -1. (L'arrêt est prolongé par
## quarts de seconde tant qu'il est sur le quai : pulse_reprise reste sous 1 s, on ne s'y fie pas.)
func _cabine_pulse(lg: LigneRemontee, p: Vector3) -> int:
	if lg.vitesse_reelle > 0.0:
		return -1
	var best: int = -1
	var dm: float = 30.0
	for i in range(lg.nombre_vehicules()):
		if lg.zone_vehicule(i) != "gare_aval":
			continue
		var d: float = lg.vehicule(i).global_position.distance_to(p)
		if d < dm:
			dm = d
			best = i
	return best


## Côté extérieur de la boucle pour la cabine `v` (gare aval : vrai), vecteur unitaire à plat, monde.
func _dehors_pulse(lg: LigneRemontee, v: VehiculeRemontee, aval: bool) -> Vector3:
	var ya: float = v.place_assise(0).y
	var q: Vector3 = v.vers_monde(Vector3(0.0, ya, 0.0))
	var ctr: Vector3 = _ctr_pulse(lg, aval)
	var e1: Vector3 = v.vers_monde(Vector3(2.3, ya, 0.0))
	var e2: Vector3 = v.vers_monde(Vector3(-2.3, ya, 0.0))
	var e: Vector3 = e1 if Vector2(e1.x - ctr.x, e1.z - ctr.z).length() > Vector2(e2.x - ctr.x, e2.z - ctr.z).length() else e2
	return Vector3(e.x - q.x, 0.0, e.z - q.z).normalized() * (-1.0 if lg.quai_central() else 1.0)      # (quai entre les voies)


## Cabine de la gare aval, portes ouvertes, dont la baie est au droit du skieur : son numéro, ou -1.
## La ligne dont on prend une cabine au départ de `lg` : elle-même, ou le tronçon du dessous à une intermédiaire à arrêt.
func _lg_quai(lg: LigneRemontee) -> LigneRemontee:
	var qi: Array = lg.quai_inter(true)
	return lg if qi.is_empty() else qi[0]


## Portes ouvertes au quai de départ, pour la zone `z` d'une cabine de _lg_quai(lg) ?
func _au_quai(lg: LigneRemontee, z: Array) -> bool:
	if not lg.quai_inter(true).is_empty():
		return String(z[0]) == "gare_amont" and float(z[1]) > LigneRemontee.L_FREIN + LigneRemontee.PORTES_ARRET \
			and float(z[1]) < lg.fin_quai_arret() - LigneRemontee.PORTES_ARRET
	return String(z[0]) == "gare_aval" and minf(float(z[1]), float(z[2]) - float(z[1])) >= LigneRemontee.L_FREIN + 1.0


func _cabine_a_quai(lg0: LigneRemontee, p: Vector3) -> int:
	var lg: LigneRemontee = _lg_quai(lg0)
	for i in range(lg.nombre_vehicules()):
		var z: Array = lg.zone(float(lg._vehicules[i][1]))
		if not _au_quai(lg0, z) or (lg == lg0 and (float(z[1]) < float(z[2]) * 0.5) != _cote_arrivee):
			continue
		var loc: Vector3 = lg.vehicule(i).global_transform.affine_inverse() * p
		if absf(loc.z) < 0.45 and absf(loc.x) < 6.0:
			return i
	return -1


## Ce qui encombre le quai au point d'attente `q` (monde) : [hauteur au-dessus du quai (m), chemin du nœud], ou [] —
## le dessus d'un ouvrage à plus de 0,5 m au-dessus du plancher des cabines (plate-forme d'une gare voisine…).
func _encombre(q: Vector3) -> Array:
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(q + Vector3.UP * 2.2, q + Vector3.DOWN * 1.0,
		CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_RELIEF)
	var hit: Dictionary = _main.get_world_3d().direct_space_state.intersect_ray(rq)
	if hit.is_empty() or (hit["position"] as Vector3).y - q.y < 0.5:
		return []
	return [(hit["position"] as Vector3).y - q.y, str((hit["collider"] as Node).get_path())]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modeles="):
			_seuls = a.trim_prefix("--modeles=").split(",", false)
		elif a.begins_with("--lignes="):
			_lignes = a.trim_prefix("--lignes=").split(",", false)
		elif a == "--descendre-inter":
			_descendre = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(func() -> void:
		_tick()
		_piloter_ski())


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_STATION " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


func _suivante() -> void:
	_phase = 1
	_t = 0.0
	_lg = null
	_repris = false
	_relaye = false
	_saut = 0.0
	_angle = []
	_arrets_vus = {}
	_lg_bord = null
	_cab_visee = -1
	_cote_arrivee = false
	_cab_sortie = null
	if _main.skieur != null:
		_main.skieur.chemin = []
		_main.skieur.entree = Vector2.ZERO
	if _a_faire.is_empty():
		_fin()
		return
	_lg = _a_faire.pop_front()
	_lg_bord = _lg
	_debut_ligne = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)
	_main.collisions.assurer_autour(_lg.global_transform.origin)


## Télécabine moderne, skis aux pieds : conduit par la manette vers le point de `chemin` (le pilote à ski du jeu tient un
## dernier point pour atteint à moins de 4 m : il ne bougeait pas).
var _cible_ski: Vector3 = Vector3.INF


func _piloter_ski() -> void:
	var sk: SkieurJoueur = _main.get("skieur") if _main != null else null
	if sk == null or _lg == null or not (_phase in [2, 10]) or not sk.chausse or sk.embarque or not LigneRemontee.GareTcdModerne.quai_releve(_lg):
		if _cible_ski != Vector3.INF:
			_cible_ski = Vector3.INF
			sk.entree = Vector2.ZERO
		return
	if not sk.chemin.is_empty():
		_cible_ski = sk.chemin[0]
		sk.chemin = []
	if _cible_ski == Vector3.INF:
		return
	var d: Vector3 = _cible_ski - sk.global_position
	d.y = 0.0
	if d.length() < 0.4:
		_cible_ski = Vector3.INF
		sk.entree = Vector2.ZERO
		return
	sk.cam_yaw = atan2(-d.x, -d.z)
	# (allure de la marche : chasse-neige au-dessus de 1,6 m/s)
	# (à ski, la manette est un volant : elle tourne le cap des skis, la vue ne compte pas)
	var tour: float = wrapf(sk.cam_yaw - sk._cap_ski, -PI, PI)
	sk.entree = Vector2(clampf(-2.0 * tour, -0.7, 0.7), -0.6 if sk.velocity.length() > 1.6 else (0.7 if absf(tour) < 0.6 else 0.0))


## Télécabine moderne, avant l'embarquement. À pied : poussé vers la fosse là où les portes sont fermées, du sol au quai
## par le plan incliné, puis le long du bord jusqu'aux portes ouvertes. `--a-ski` : arrive vite au pied du plan incliné
## (il y est arrêté), puis lentement (déchaussé tout seul), et monte à pied.
## Intermédiaire à arrêt réel (LigneRemontee.quai_inter) : le quai essayé est celui où l'on monte, le long des cabines qui
## arrivent du tronçon du dessous (`_lq`, sa gare amont), portes ouvertes de la fin du freinage à fin_quai_arret. Il y
## est poussé vers la fosse 2 m APRÈS ce quai court, portes refermées, puis revient le long du bord jusqu'aux portes
## ouvertes. Avant, le banc essayait le quai de la gare aval de la ligne elle-même, à L_FREIN − 0,4 m : c'est là que
## s'arrêtent les cabines qui DESCENDENT, et sur leur traversée (LigneRemontee._pos_vehicule) elles sont en retard de
## 1,1 m sur l'abscisse de la zone — portes ouvertes à 70 % au droit du skieur (16,95 à 20,6 m pour un quai qui
## commence à 17 m, sonde du 26/12/2026). Il entrait, à bon droit, dans une cabine du sens opposé et le banc le suivait
## vers le bas : six contrôles en échec au troisième tronçon de Zermatt.
func _essais_quai(sk: SkieurJoueur, rm: RemonteesDomaine) -> void:
	var gm: GDScript = LigneRemontee.GareTcdModerne
	var qi: Array = _lg.quai_inter(true)
	_lq = _lg if qi.is_empty() else qi[0]
	_av_q = qi.is_empty()
	var lq: LigneRemontee = _lq
	var av: bool = _av_q
	var xf: Transform3D = lq.global_transform
	var y10: float = lq.terrain(0.0 if av else lq.longueur_h())
	var lz: float = lq.longueur_zone(av)
	var loc: Vector3 = xf.affine_inverse() * sk.global_position
	var e: float = gm.ecart(lq, av, loc).x
	var a: Callable = func(x: float, ec: float, y: float) -> Vector3:
		var sg: float = lq.s_gare(av, x)
		var c: Vector3 = lq._point_cable(sg)[0] if av else lq._pos_vehicule(0, sg)
		return xf * (Vector3(c.x, y10 + y, c.z) + lq._dehors(sg) * ec)
	var poser: Callable = func(q: Vector3, regard: Vector3) -> void:
		q.y = maxf(q.y, _main.relief.hauteur_sol(q.x, q.z) + 0.05)
		sk.activer(q, atan2(q.x - regard.x, q.z - regard.z))
		sk.dernier_sol = q
	var x_f: float = LigneRemontee.L_FREIN - 0.4 if av else lq.fin_quai_arret() + 2.0
	var x_a: float = _lg.x_arret(lz) - 2.0 if av else float(qi[1])
	var ski: bool = "--a-ski" in OS.get_cmdline_user_args()
	var pied: float = gm.e_pied(lq, av, xf.affine_inverse() * (a.call(lz * 0.5, 2.0, 0.0) as Vector3))
	match _etape:
		0:
			_creux = [INF, INF, Vector3.ZERO]
			_t = 0.0
			if ski:
				# (derrière la poulie, d'où l'on vient des pistes)
				poser.call(a.call(lz * 0.5, pied + 3.5, 0.0), a.call(lz * 0.5, 0.0, 0.0))
				if not sk.chausse:
					sk.basculer_ski(true)
				var v0: Vector3 = a.call(lz * 0.5, 0.0, 0.0) - sk.global_position
				v0.y = 0.0
				sk._cap_ski = atan2(-v0.x, -v0.z)
				sk._v_ski = v0.normalized() * 6.0
				_etape = 5
			else:
				poser.call(a.call(x_f, 2.2, gm.y_quai() + 0.1), a.call(x_f, 0.0, 0.0))
				_etape = 1
		1:
			sk.chemin = [a.call(x_f, 0.0, 0.0)]
			# (seconde moitié : il essaie aussi SE HISSER, une fois par seconde)
			if _t > 30.0 and fmod(_t, 1.0) < 1.0 / 60.0:
				sk.hisser()
			# (ramené s'il glisse le long du bord vers les portes ouvertes)
			var d0: Vector3 = a.call(x_f, 2.2, gm.y_quai() + 0.1)
			# (0,4 m le long du quai : au-delà, il entre dans la zone des portes ouvertes et monte dans une cabine, au hasard
			# de son passage — Grangettes, 21/12/2026 ; en travers, il doit pouvoir atteindre le bord)
			var le_long: Vector3 = (a.call(x_f + 1.0, 2.2, 0.0) as Vector3) - (a.call(x_f, 2.2, 0.0) as Vector3)
			le_long.y = 0.0
			if absf((sk.global_position - d0).dot(le_long.normalized())) > 0.4 and e > gm.E_BORD:
				poser.call(d0, a.call(x_f, 0.0, 0.0))
			# (derniers pas avant le bord : d'où vient un franchissement barrière fermée)
			var tch: Array = []
			var gf1: Node = lq.find_children("GardeFosse", "", true, false).filter(func(n0: Node) -> bool: return n0.get("aval") == av)[0]
			for ic in range(sk.get_slide_collision_count()):
				var kc: KinematicCollision3D = sk.get_slide_collision(ic)
				tch.append("%s %s" % [(kc.get_collider() as Node).name if kc.get_collider() != null else "?", kc.get_normal().snappedf(0.01)])
			_pas.append("%.3f s %s e=%.3f %s dégagé=%d barrière %s couche %d ramené %d %s" % [_t, (loc - Vector3(0, y10, 0)).snappedf(0.001), e, sk.debug_marche, sk.degagements, gf1.ferme, gf1.corps.collision_layer, gf1.retenus, tch])
			if _pas.size() > 14:
				_pas.pop_front()
			if _t > 0.05:
				if e < gm.E_BORD and float(_creux[1]) >= gm.E_BORD:
					print("       derniers pas :\n         " + "\n         ".join(_pas))
				_noter_creux(loc, y10, e)
			# (60 s : une quinzaine de cabines passent, portes fermées, devant lui)
			if _t > 60.0 or not rm.a_bord.is_empty():
				_verif("%s : poussé vers la fosse, il reste sur le quai (à pied)" % _lg.name,
					float(_creux[0]) == INF and rm.a_bord.is_empty() and float(_creux[1]) < gm.E_BORD + 0.35 and loc.y - y10 > gm.y_quai() - 0.1,
					"%s, ramené %d fois" % [_dire_creux(loc), gf1.retenus])
				poser.call(a.call(x_a, gm.E_PLAT + gm.L_PLAN + 0.15, 0.0), a.call(x_a, 0.0, 0.0))
				# (but sur le plat du quai : à 1,85 m de la paroi d'une grande cabine — 12 places —, il tombait encore sur le plan
				# incliné, le skieur s'y arrêtait, arrivé, et le banc le croyait bloqué)
				sk.chemin = [_lg.global_transform * _attente_quai(_lg, minf(1.5, gm.E_PLAT - 0.4 - lq.demi_interieur().x - 0.35), av)]
				_etape = 2
				_t = 0.0
		2:
			if (e < gm.E_PLAT + 0.1 and _t > 0.1) or _t > 15.0:
				_verif("%s : du sol au quai par le plan incliné" % _lg.name, loc.y - y10 > gm.y_quai() - 0.06 and e > gm.E_BORD,
					"%.1f s, à %.2f m du sol, à %.2f m du chemin des cabines, sol %s%s" % [_t, loc.y - y10, e, sk.nom_sol, "" if not sk.has_meta("skis_main") else ", skis à la main"])
				_t = 0.0
				_creux = [INF, INF, Vector3.ZERO]
				if ski:
					_etape = 0
					_phase = 2
				else:
					poser.call(a.call(x_f, 2.2, gm.y_quai() + 0.1), a.call(x_f, 0.0, 0.0))
					_etape = 3
		3:
			var x12: float = minf(x_f + 1.3 * _t, lz * 0.45) + 1.0 if av else maxf(x_f - 1.3 * _t, float(qi[1]))
			sk.chemin = [a.call(x12, 1.0, 0.0)]
			if rm.a_bord.is_empty():
				_noter_creux(loc, y10, e)
			# (intermédiaire : arrivé au milieu du quai court, il s'arrête là — immobile face à une porte ouverte, il passait
			# le bord vers son point à 1 m des cabines, s'y arrêtait entre quai et cabine et finissait dans la fosse ; la
			# montée par la porte est l'essai suivant)
			if _t > 14.0 or (not av and x12 <= float(qi[1])) or not rm.a_bord.is_empty():
				var gf: Node = lq.find_children("GardeFosse", "", true, false).filter(func(n0: Node) -> bool: return n0.get("aval") == av)[0]
				_verif("%s : glisse le long du quai jusqu'aux portes ouvertes, jamais dans la fosse (à pied)" % _lg.name,
					float(_creux[0]) > gm.y_quai() - 0.25 and int(gf.reposes) == 0, "%.1f s, %s, reposé %d fois%s" % [_t, _dire_creux(loc),
					gf.reposes, "" if rm.a_bord.is_empty() else ", entré dans une cabine"])
				_etape = 0
				_t = 0.0
				_phase = 2
				if rm.a_bord.is_empty():
					sk.chemin = []
					poser.call(_lg.global_transform * _attente_quai(_lg, 1.5), a.call(x_a, 0.0, 0.0))
				else:
					_cab_visee = int(rm.a_bord[1])
		5, 6:
			if sk.chausse:
				_creux[1] = minf(_creux[1], e - gm.e_pied(lq, av, loc))
				if _etape == 6:
					sk.chemin = [a.call(lz * 0.5, gm.E_PLAT, 0.0)]
			if not sk.chausse or _t > 25.0:
				_verif("%s : %s" % [_lg.name, "arrive vite à skis : arrêté au pied du plan incliné" if _etape == 5 else "arrive lentement à skis : déchaussé tout seul"],
					not sk.chausse and float(_creux[1]) > 0.0 and sk.has_meta("skis_main"),
					"%.1f s, à skis au plus près à %.2f m du pied, fini en %s" % [_t, _creux[1], loc.snappedf(0.01)])
				_creux[1] = INF
				_t = 0.0
				if _etape == 5:
					poser.call(a.call(lz * 0.5, pied + 2.5, 0.0), a.call(lz * 0.5, 0.0, 0.0))
					sk.basculer_ski(true)
					_etape = 6
				else:
					sk.chemin = [a.call(lz * 0.5, gm.E_PLAT - 0.5, 0.0), _lg.global_transform * _attente_quai(_lg, 1.5, av)]
					_etape = 2


## Hauteur relevée seulement de l'autre côté du bord (dans la fosse), avec l'endroit ; écart le plus petit partout.
func _noter_creux(loc: Vector3, y0: float, e: float) -> void:
	if e < LigneRemontee.GareTcdModerne.E_BORD and float(_creux[1]) >= LigneRemontee.GareTcdModerne.E_BORD:
		var t: String = ""
		for i in range(_lq.nombre_vehicules()):
			var z: Array = _lq.zone(float(_lq._vehicules[i][1]))
			if String(z[0]) == ("gare_aval" if _av_q else "gare_amont"):
				t += " %d à %.2f m portes %.2f" % [i, float(z[1]), _lq.vehicule(i)._etat_anim[3]]
		var gf: Node = _lq.find_children("GardeFosse", "", true, false).filter(func(n0: Node) -> bool: return n0.get("aval") == _av_q)[0]
		print("       bord passé à %.2f s en %s, barrière %s, à bord : %s, sol %s, zone de %.2f m ; cabines :%s" % [_t, loc.snappedf(0.01),
			"fermée" if gf.ferme else "levée", str(_main.remontees.a_bord.slice(1)), _main.skieur.nom_sol, _lq.longueur_zone(_av_q), t])
	_creux[1] = minf(_creux[1], e)
	if e < LigneRemontee.GareTcdModerne.E_BORD and loc.y - y0 < float(_creux[0]):
		_creux[0] = loc.y - y0
		_creux[2] = loc


func _dire_creux(loc: Vector3) -> String:
	return "au plus près à %.2f m du chemin des cabines (bord à %.2f), %s, fini en %s" % [_creux[1], LigneRemontee.GareTcdModerne.E_BORD,
		"jamais passé le bord" if float(_creux[0]) == INF else "passé le bord, au plus bas à %.2f m du sol en %s" % [_creux[0], (_creux[2] as Vector3).snappedf(0.01)], loc.snappedf(0.01)]


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		if _f > _t0 + 7200:
			_verif("remontées posées", false, "rien après deux minutes de jeu")
			_fin()
		return
	var sk: SkieurJoueur = _main.skieur
	var rm: RemonteesDomaine = _main.remontees
	_t += 1.0 / 60.0
	match _phase:
		0:
			var vus: Dictionary = {}
			for e in rm.lignes:
				var lg: LigneRemontee = e[0]
				if "--modernes" in OS.get_cmdline_user_args():
					if LigneRemontee.GareTcdModerne.quai_releve(lg):
						print("       télécabine moderne : %s (%s, %d, %d places, %.0f m)" % [lg.name, lg.famille, lg.annee, lg.places_tc(), lg.longueur_h()])
						if _a_faire.size() < 2:
							_a_faire.append(lg)
					continue
				if not _lignes.is_empty():
					if String(lg.name) in _lignes:
						_a_faire.append(lg)
					continue
				if not vus.has(lg.famille):
					vus[lg.famille] = true
					if not _seuls.is_empty() and not (lg.famille in _seuls):
						continue
					if lg.famille in NON_COUVERTES:
						print("       %s (%s) : non couvert par ce banc (embarquement propre à l'appareil)" % [lg.name, lg.famille])
					else:
						_a_faire.append(lg)
			_verif("la station porte des remontées", not _a_faire.is_empty(), "%d ligne(s), %d modèle(s)" % [rm.lignes.size(), _a_faire.size()])
			_suivante()
		1:
			if not _lg.pret:
				# (délai en temps réel : la construction se fait par tranches de temps réel, le jeu du banc va plus vite)
				if Time.get_ticks_msec() - _debut_ligne > 300000:
					_verif("%s (%s) : construite" % [_lg.name, _lg.famille], false, "pas prête après 300 s réelles — " + _etat())
					_suivante()
				return
			# (téléphérique demandé par --lignes : pas de point d'embarquement sur un câble — ses tableaux de zones
			# sont vides, point_embarquement sortait des bornes et le skieur n'était jamais à bord ; il est posé debout
			# au milieu de la cabine à quai aval, portes ouvertes, où le jeu l'assoit)
			if _tph(_lg):
				var iq: int = -1
				for i in range(_lg.nombre_vehicules()):
					if _lg.zone_vehicule(i) == "gare_aval" and (_lg as Telepherique).portes_ouvertes():
						iq = i
				if iq < 0:
					if _t > 900.0:
						_verif("%s (%s) : cabine à quai aval" % [_lg.name, _lg.famille], false, "aucune portes ouvertes en 900 s — " + _etat())
						_suivante()
					return
				var vq: VehiculeRemontee = _lg.vehicule(iq)
				var qc: Vector3 = vq.global_transform * Vector3(0.0, vq.place_assise(0).y - 0.3, 0.0)
				if _lg is Funival:
					qc = vq.global_transform * (vq.place_assise(4) + Vector3(0.0, 0.1, 0.0))     # (debout, au milieu de la rame)
				print("       %s : cabine %d à quai aval, portes ouvertes, après %.0f s — posé dedans" % [_lg.name, iq, _t])
				_i_funi = iq
				sk.activer(qc, 0.0)
				sk.dernier_sol = qc
				_phase = 2
				_t = 0.0
				return
			if _pulse(_lg):
				# (première fois : là où « Aller à » l'a laissé, une fois la dépose finie ; après un échec, sur le quai)
				if _main.get("_depose_remontee") != null or _t < 11.0:
					return
				var qp: Vector3 = _quai_pulse(_lg)
				_main.collisions.assurer_autour(qp)
				if _repris:
					sk.activer(qp + Vector3(0, 0.1, 0), sk.cam_yaw)
					sk.dernier_sol = qp
				else:
					var dq: float = Vector2(qp.x - sk.global_position.x, qp.z - sk.global_position.z).length()
					_verif("%s : déposé par « Aller à » sur le quai de départ" % _lg.name, dq < 3.0 and absf(qp.y - sk.global_position.y) < 1.0,
						"en %s, quai en %s (%.1f m, %+.1f m)" % [str(sk.global_position.snappedf(0.1)), str(qp.snappedf(0.1)), dq,
						qp.y - sk.global_position.y])
				_bord = _bord_bati(_lg)
				sk.chemin = [qp if _bord == Vector3.INF else _bord]
				_att = Vector3.INF
				_phase = 2
				_t = 0.0
				return
			var q: Vector3 = _lg.global_transform * _lg.point_embarquement(true)
			if _lg.famille.begins_with("perche"):
				q = _lg.global_transform * (_lg.point_embarquement(true) + Vector3(0, 0, 2.5))
				q.y = _main.relief.hauteur_sol(q.x, q.z)
			if _a_pied(_lg):
				q = _lg.global_transform * _attente_quai(_lg, 1.5)
				var enc: Array = _encombre(q) if not _repris else []
				if not _repris:
					_verif("%s : quai de départ dégagé" % _lg.name, enc.is_empty(), "" if enc.is_empty() else
						"à %.2f m au-dessus du plancher des cabines : %s — on ne peut pas y monter ; essai par le quai d'arrivée" % [float(enc[0]), enc[1]])
				if not enc.is_empty():
					_cote_arrivee = true
					q = _lg.global_transform * _attente_quai(_lg, 1.5)
				sk.chemin = []
				_cab_visee = -1
			sk.activer(q + Vector3(0, 0.1, 0), 0.0)
			sk.dernier_sol = q
			_phase = 2
			_t = 0.0
			if LigneRemontee.GareTcdModerne.quai_releve(_lg):
				if sk.chausse:
					sk.basculer_ski(true)
				if not _repris:
					_phase = 10
		10:
			_essais_quai(sk, rm)
		2:
			# funiculaire : porté par le plancher de la rame (pas de siège, rm.a_bord reste vide) — pris quand
			# la rame part avec lui à bord, puis emporté jusqu'au quai amont ; la rame attend son heure au quai (600 s)
			if _lg is Funival:
				var sup: Node3D = sk.support
				var porte: bool = sup != null and is_instance_valid(sup) and sup.has_meta("funival")
				if _phase == 2 and _lg.zone_vehicule(_i_funi) == "ligne":
					_verif("%s (%s) : pris au départ, dans la rame" % [_lg.name, _lg.famille], porte, "après %.0f s" % _t)
					_phase = 20 if porte else 2
					_t = 0.0
					if not porte:
						_suivante()
					return
				if _phase == 2 and _t > 600.0:
					_verif("%s (%s) : pris au départ" % [_lg.name, _lg.famille], false, "rame pas partie en 600 s — " + _etat())
					_suivante()
				return
			if _a_pied(_lg) and rm.a_bord.is_empty() and int(_t * 60.0) % 120 == 0 and "--suivi" in OS.get_cmdline_user_args():
				var lz: float = _lg.longueur_zone(true)
				var txt: String = ""
				for i in range(_lg.nombre_vehicules()):
					var zz: Array = _lg.zone(float(_lg._vehicules[i][1]))
					if String(zz[0]) == "gare_aval":
						txt += " %d:%.1f%s" % [i, float(zz[1]), (_lg.vehicule(i).global_transform.affine_inverse() * sk.global_position).snappedf(0.1)]
				print("       suivi %.0f s : skieur %s (ligne), zone %.1f m, arrêt %.1f, cabines en gare aval%s" % [_t,
					(_lg.global_transform.affine_inverse() * sk.global_position).snappedf(0.1), lz, _lg.x_arret(lz), txt])
			if _a_pied(_lg) and rm.a_bord.is_empty():
				# (il vise le milieu de la cabine qui passe, tant que ses portes sont ouvertes)
				if _cab_visee >= 0:
					var zv: Array = _lg_quai(_lg).zone(float(_lg_quai(_lg)._vehicules[_cab_visee][1]))
					if not _au_quai(_lg, zv):
						print("       %s : portes refermées avant d'être assis (cabine %d), retour sur le quai" % [_lg.name, _cab_visee])
						_cab_visee = -1
						sk.chemin = [_lg.global_transform * _attente_quai(_lg, 1.5)]
				if _cab_visee < 0 and (sk.chemin.is_empty() or _t < 0.5):
					_cab_visee = _cabine_a_quai(_lg, sk.global_position)
					if _cab_visee >= 0:
						print("       %s : cabine %d au droit du quai, portes ouvertes, après %.1f s — il y marche" % [_lg.name, _cab_visee, _t])
				if _cab_visee >= 0:
					var vv: VehiculeRemontee = _lg_quai(_lg).vehicule(_cab_visee)
					var lv: Vector3 = vv.global_transform.affine_inverse() * sk.global_position
					sk.chemin = [vv.global_transform * Vector3(0.0, lv.y, 0.0)]
			if _pulse(_lg) and rm.a_bord.is_empty() and _bord != Vector3.INF:
				# (gare bâtie : il attend au bout du chemin de l'édifice, puis va en face de la porte et entre tout droit, comme
				# banc_trajet_pulse)
				var ib: int = _cabine_pulse(_lg, _bord)
				if ib >= 0 and not _lg.portes_fermees(ib):
					var v3: VehiculeRemontee = _lg.vehicule(ib)
					var l3: Vector3 = v3.global_transform.affine_inverse() * sk.global_position
					var cote3: float = signf((v3.global_transform.affine_inverse() * _bord).x)
					if ib != _cab_visee:
						print("       %s : train à quai après %.0f s, du chemin de la gare bâtie vers la cabine %d" % [_lg.name, _t, ib])
					_cab_visee = ib
					sk.chemin = [v3.global_position if absf(l3.z) < 0.25 else v3.to_global(Vector3(cote3 * 1.9, l3.y, 0.0))]
				else:
					_cab_visee = -1
					sk.chemin = [_bord] if Vector2(sk.global_position.x - _bord.x, sk.global_position.z - _bord.z).length() > 0.6 else []
			elif _pulse(_lg) and rm.a_bord.is_empty():
				# (train arrêté : il va en face de la cabine la plus proche, à 2,8 m d'elle côté extérieur de la boucle, en
				# contournant la poulie, puis y entre par le côté ; les trains suivants s'arrêtent au même endroit)
				var ip: int = _cabine_pulse(_lg, sk.global_position)
				if ip >= 0:
					var v2: VehiculeRemontee = _lg.vehicule(ip)
					var q2: Vector3 = v2.vers_monde(Vector3(0.0, v2.place_assise(0).y, 0.0))
					if _att == Vector3.INF:
						var ctr: Vector3 = _ctr_pulse(_lg, true)
						_att = Vector3(q2.x, sk.global_position.y, q2.z) + _dehors_pulse(_lg, v2, true) * 2.8
						var mi: Vector3 = (sk.global_position + _att) * 0.5 - ctr
						mi.y = 0.0
						sk.chemin = [ctr + mi.normalized() * maxf(mi.length(), 7.5), _att]
						_cab_visee = ip
						print("       %s : train à quai après %.0f s, attente en face de la cabine %d en %s (skieur en %s)" % [_lg.name, _t, ip,
							str(_att.snappedf(0.1)), str(sk.global_position.snappedf(0.1))])
					elif sk.chemin.is_empty() and Vector2(sk.global_position.x - q2.x, sk.global_position.z - q2.z).length() < 4.2:
						sk.chemin = [Vector3(q2.x, sk.global_position.y, q2.z)]
						_cab_visee = ip
				elif _att != Vector3.INF and sk.chemin.size() <= 1 \
						and Vector2(sk.global_position.x - _att.x, sk.global_position.z - _att.z).length() > 0.6 \
						and (sk.chemin.is_empty() or (sk.chemin[0] as Vector3).distance_to(_att) > 0.1):
					sk.chemin = [_att]          # (le train est reparti sans lui : retour au point d'attente)
			if not rm.a_bord.is_empty():
				_y0 = sk.global_position.y
				sk.chemin = []
				if _a_pied(_lg):
					_verif("%s : entré à pied par la porte, dans la cabine visée" % _lg.name, int(rm.a_bord[1]) == _cab_visee and rm.a_bord[0] == _lg_quai(_lg),
						"cabine %d, visée %d" % [int(rm.a_bord[1]), _cab_visee])
				if "--a-ski" in OS.get_cmdline_user_args() and LigneRemontee.GareTcdModerne.quai_releve(_lg):
					var vs: VehiculeRemontee = (rm.a_bord[0] as LigneRemontee).vehicule(int(rm.a_bord[1]))
					_verif("%s : ses skis dans les fentes de la cabine" % _lg.name, vs.skis_fentes.visible and vs._skis_joueur,
						"%d paire(s) pour %d passager(s)" % [vs.skis_fentes.multimesh.visible_instance_count, vs._pax_n])
				var ab0: LigneRemontee = rm.a_bord[0]
				print("       %s : à bord après %.1f s (%s, véhicule %d, zone %s, skieur à %s de la ligne)" % [_lg.name, _t, ab0.name, int(rm.a_bord[1]),
					str(ab0.zone(float(ab0._vehicules[int(rm.a_bord[1])][1]))), (_lg.global_transform.affine_inverse() * sk.global_position).snappedf(0.1)])
				_phase = 3
				_t = 0.0
			elif not _repris and _t < 8.0 and fmod(_t, 0.4) < 1.0 / 60.0 and "--suivi" in OS.get_cmdline_user_args():
				var tch: Array = []
				for ic in range(sk.get_slide_collision_count()):
					var kc: KinematicCollision3D = sk.get_slide_collision(ic)
					tch.append("%s %s" % [(kc.get_collider() as Node).get_path() if kc.get_collider() != null else "?", kc.get_normal().snappedf(0.01)])
				print("       %s : %.1f s, skieur à %s de la ligne, vitesse %s, support %s, touche %s" % [_lg.name, _t,
					(_lg.global_transform.affine_inverse() * sk.global_position).snappedf(0.01), sk.velocity.snappedf(0.1), sk.support, tch])
			elif not _repris and _t > 1.0 and fmod(_t, 15.0) < 1.0 / 60.0 and "--suivi" in OS.get_cmdline_user_args():
				print("       %s : attente %.0f s%s ; vitesse %.2f" % [_lg.name, _t, _etat_siege(rm), sk.velocity.length()])
			elif _t > _attente_max() and not _repris:
				# (comme un joueur qui a raté le véhicule : on se replace une fois)
				print("       %s : rien en %.0f s, replacé au point d'embarquement%s" % [_lg.name, _attente_max(), _etat_siege(rm)])
				_repris = true
				_phase = 1
			elif _t > _attente_max():
				_verif("%s (%s) : pris au départ" % [_lg.name, _lg.famille], false, "rien en %.0f s, deux fois — %s" % [_attente_max(), _etat()])
				_suivante()
		20:
			# (funiculaire : emporté jusqu'au quai amont, toujours dans la rame)
			var sup2: Node3D = sk.support
			var porte2: bool = sup2 != null and is_instance_valid(sup2) and sup2.has_meta("funival")
			if _lg.zone_vehicule(_i_funi) == "gare_amont" or not porte2 or _t > 1200.0:
				_verif("%s : emporté jusqu'en gare amont, dans la rame" % _lg.name, porte2 and _lg.zone_vehicule(_i_funi) == "gare_amont",
					"après %.0f s, zone %s, dans la rame %s" % [_t, _lg.zone_vehicule(_i_funi), porte2])
				_suivante()
		3:
			if _descendre and not rm.descente_inter and rm.descente_inter_possible():
				rm.basculer_descente_inter()
			if not rm.a_bord.is_empty() and rm.a_bord[0] != _lg_bord and rm.a_bord[0] in _lg.chaine():
				_relaye = true
				_lg_bord = rm.a_bord[0]
				print("       %s : passé sur %s à la gare intermédiaire après %.0f s" % [_lg.name, _lg_bord.name, _t])
			# (saut du skieur d'une image à l'autre : au relais, l'autre véhicule doit être au même endroit)
			if _t > 1.0 and not rm.a_bord.is_empty():
				var dj: float = sk.global_position.distance_to(_p_prec)
				if dj > 5.0:
					var ab: LigneRemontee = rm.a_bord[0]
					print("       saut de %.1f m à %.1f s sur %s, véhicule %d, zone %s, de %s à %s" % [dj, _t, ab.name, rm.a_bord[1],
						str(ab.zone(ab._vehicules[rm.a_bord[1]][1])), _p_prec.snappedf(0.1), sk.global_position.snappedf(0.1)])
					var sv: float = float(ab._vehicules[rm.a_bord[1]][1])
					var pn: Vector3 = ab.point(sv)[0]
					print("         s %.2f, véhicule posé en %s, câble nu en %s (y avant %.2f, après %.2f), flèche affichée %.2f, zone locale %s, appuis %s" % [sv,
						ab.vehicule(rm.a_bord[1]).position.snappedf(0.01), pn.snappedf(0.01), (ab.point(sv - 0.1)[0] as Vector3).y, (ab.point(sv + 0.1)[0] as Vector3).y,
						ab._fleche_affichee(-pn.z, true), ab._zone_loc, ab._appuis.slice(0, 4)])
				_saut = maxf(_saut, dj)
				var ab2: LigneRemontee = rm.a_bord[0]
				if ab2.angle_inter(ab2.zone_vehicule(rm.a_bord[1])):
					if _angle.is_empty():
						_angle = [INF, 0.0, 0.0, 0]
					if _angle[3] % 30 == 0:
						print("       gare d'angle : %.2f m/s à %.1f s, %s, zone %s" % [dj * 60.0, _t, ab2.name,
							str(ab2.zone(ab2._vehicules[rm.a_bord[1]][1]))])
					if dj * 60.0 > 8.0:
						print("       pointe dans la gare d'angle : %.2f m en une image, %.1f s, %s véhicule %d, zone %s" % [dj, _t,
							ab2.name, rm.a_bord[1], str(ab2.zone(ab2._vehicules[rm.a_bord[1]][1]))])
					_angle[0] = minf(_angle[0], dj * 60.0)
					_angle[1] = maxf(_angle[1], dj * 60.0)
					_angle[2] += 1.0 / 60.0
					_angle[3] += 1
			_p_prec = sk.global_position
			if rm.a_bord.is_empty() and _arret_inter(rm):
				pass               # (gare intermédiaire à arrêt réel : debout, immobile, il reste dans la cabine)
			elif rm.a_bord.is_empty():
				var dest: LigneRemontee = _lg
				if _descendre and _lg.continu and _lg.lien(false) != null:
					_verif("%s : descendu à la gare intermédiaire, sans relais" % _lg.name, not _relaye and _saut < 1.0,
						"plus grand déplacement d'une image à l'autre : %.2f m" % _saut)
				elif _lg.continu and _lg.lien(false) != null:
					dest = _lg.chaine()[-1]
					if _lg.angle_amont:
						_verif("%s : gare d'angle passée sans arrêt" % _lg.name, not _angle.is_empty() and _angle[0] > 1.0,
							"vitesse du skieur dans la gare d'angle : %.2f à %.2f m/s, %.1f s" % [_angle[0], _angle[1], _angle[2]]
							if not _angle.is_empty() else "jamais vu dans la gare d'angle")
					_verif("%s : resté à bord à la gare intermédiaire, sans saut" % _lg.name, _relaye and _saut < 1.0,
						"plus grand déplacement d'une image à l'autre : %.2f m" % _saut)
				var L: float = dest.d_crete if dest.d_crete > 0.0 else dest.longueur_h()      # (télésiège de crête : le sommet)
				var haut: Vector3 = dest.global_transform * Vector3(0, dest.terrain(L), -L)
				var d: float = Vector2(sk.global_position.x - haut.x, sk.global_position.z - haut.z).length()
				var sol: float = _main.relief.hauteur_sol(sk.global_position.x, sk.global_position.z)
				# (siège dessiné, s'il n'est pas celui de la famille : réglage « siege » de la ligne)
				var ms: String = _lg._modele_siege() if _lg.famille.begins_with("siege") else _lg.famille
				_verif("%s (%s) : pris, emporté, déposé en haut" % [_lg.name, _lg.famille + ("" if ms == _lg.famille else " → " + ms)],
					not sk.embarque and d < 45.0 and (sk.global_position.y - _y0) * signf(haut.y - _y0) > 0.5 * absf(haut.y - _y0),   # (un tronçon peut descendre)
					"%.0f s de trajet sur %.0f m, à %.1f m de la gare amont, +%.0f m, %.2f m du sol" % [_t, L, d,
					sk.global_position.y - _y0, sk.global_position.y - sol])
				if (_a_pied(_lg) or _pulse(_lg)) and not rm._reste_cabine.is_empty() and is_instance_valid(rm._reste_cabine[0]):
					# (debout dans la cabine, portes ouvertes : il sort à pied sur le quai d'arrivée, manette poussée vers
					# les portes — sans commande, le jeu le garde dans la cabine pour le retour ; la vue est tournée vers
					# les portes par le banc, le jeu n'y tourne que le skieur)
					var lr: LigneRemontee = rm._reste_cabine[0]
					_cab_sortie = lr.vehicule(int(rm._reste_cabine[1]))
					var cote: float = signf(lr._x_brin(true))
					var vers: Vector3 = lr.global_transform.basis.x * cote
					if _pulse(lr):
						vers = _dehors_pulse(lr, _cab_sortie, false)          # (côté extérieur de la boucle)
					_but_sortie = vers
					sk.cam_yaw = atan2(-vers.x, -vers.z)
					sk.entree = Vector2(0.0, 0.9)
					_phase = 4
					_t = 0.0
					return
				_suivante()
			elif _t > maxf(900.0, _lg.chaine().reduce(func(acc: float, l2: LigneRemontee) -> float: return acc + 1.6 * l2.longueur_h() / maxf(l2.vitesse, 0.5) + 120.0, 0.0)):
				_verif("%s (%s) : déposé en haut" % [_lg.name, _lg.famille], false, "toujours à bord après 900 s")
				_suivante()
		4:
			var lo: Vector3 = _cab_sortie.global_transform.affine_inverse() * sk.global_position
			# (dehors : à 1 m au moins du flanc de la caisse, du côté du quai)
			var ecart: float = (sk.global_position - _cab_sortie.global_position).dot(_but_sortie)
			var dehors: bool = ecart > _lg.demi_interieur().x + 0.35 + 1.0
			if dehors or _t > 20.0 or not rm.a_bord.is_empty():
				var sol2: float = _main.relief.hauteur_sol(sk.global_position.x, sk.global_position.z)
				_verif("%s (%s) : sorti à pied sur le quai d'arrivée" % [_lg.name, _lg.famille], dehors and rm.a_bord.is_empty() and not sk.embarque,
					"%.1f s, à %.2f m de la cabine (en travers %.2f, en long %.2f), %.2f m du sol%s" % [_t, Vector2(lo.x, lo.z).length(), lo.x, lo.z,
					sk.global_position.y - sol2, "" if rm.a_bord.is_empty() else ", rassis dans la cabine"])
				sk.entree = Vector2.ZERO
				_suivante()
