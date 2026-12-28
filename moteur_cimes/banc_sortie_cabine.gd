## Banc de la sortie d'une cabine avant le départ (demande d'utilisateur du 22/12/2026), sans écran : sur chaque ligne à
## cabines donnée (télécabine, 3S, funitel, téléphérique), le skieur est assis dans une cabine à quai, côté départ
## (RemonteesDomaine._asseoir_cabine, comme en y entrant à pied), puis :
##   A. portes grandes ouvertes : ressortie_cabine() = 1, la touche E (main.agir) le relève — plus à bord, plus
##      embarqué, ni assis ; posé sur le quai devant la porte (hors de l'intérieur de la cabine, à moins de 0,4 m du
##      plancher en hauteur, à moins de 3 m de sa place ; téléphérique : debout dans la cabine, libre) ; place
##      libérée (LigneRemontee._places_joueurs vide, plus de charge du joueur) ; 2 s après, ni rassis ni tombé
##      (pas plus de 0,5 m plus bas) ;
##   B. portes en fermeture : ressortie_cabine() = 2, la touche E le laisse assis (refus poli) ;
##   C. posé debout dans une cabine aux portes fermées, sans y être monté (paroi traversée) : rendu au quai, pas emporté
##      (28/12/2026 ; pas les téléphériques).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_sortie_cabine.gd -- --mode=normal --station=X.cimes \
##       --lignes=clé,clé
## Sortie : BANC_SORTIE_CABINE OK / ECHEC (code 1).
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _etape: String = "init"
var _t: float = 0.0
var _cles: Array = []
var _lg: LigneRemontee = null
var _i: int = -1
var _p_sortie: Vector3 = Vector3.ZERO
var _debut: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_cles = Array(a.trim_prefix("--lignes=").split(","))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_SORTIE_CABINE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


func _aller(e: String) -> void:
	print("       → %s (%.0f s)" % [e, _t])
	_etape = e
	_t = 0.0


## Cabine à quai côté départ de la gare aval : portes grandes ouvertes (`ouvertes`) ou en fermeture. Indice ou −1.
func _cabine(lg: LigneRemontee, ouvertes: bool) -> int:
	if lg is Telepherique:
		var tp: Telepherique = lg
		if tp._phase != "quai":
			return -1
		for i in range(lg.nombre_vehicules()):
			if lg.zone_vehicule(i) == "gare_aval" or lg.nombre_vehicules() == 1:
				var o: float = tp.ouverture_portes()
				# (attente décomptée de T_QUAI à 0)
				if ouvertes and o > 0.999 and tp._t_quai > 6.0:
					return i
				if not ouvertes and o > 0.05 and o < 0.95 and tp._t_quai < Telepherique.T_QUAI * 0.5:
					return i
		return -1
	for i in range(lg.nombre_vehicules()):
		var z: Array = lg.zone(lg._vehicules[i][1])
		if z[0] != "gare_aval" or not lg.vehicule_a_jour(i):
			continue
		var x: float = z[1]
		var l: float = z[2]
		var reste: float = l - x - LigneRemontee.L_FREIN
		if ouvertes and x > l * 0.55 and reste > 4.0:
			return i
		if not ouvertes and reste > 0.4 and reste < 1.6:
			return i
	return -1


func _asseoir(rm: RemonteesDomaine, lg: LigneRemontee, i: int) -> void:
	var zn: String = lg.zone_vehicule(i)
	if lg is Telepherique:
		zn = "gare_aval"
	var monte: bool = lg.monte_en_gare(i, zn) if not (lg is Telepherique) else true
	var v: VehiculeRemontee = lg.vehicule(i)
	var k: int = 1
	_main.skieur.activer(v.vers_monde(v.place_assise(k, not monte)) + Vector3(0, 0.05, 0), 0.0)
	rm._asseoir_cabine(lg, i, k, zn, not monte)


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
	match _etape:
		"init":
			if _cles.is_empty():
				_fin()
				return
			var cle: String = _cles.pop_front()
			_lg = rm.ligne_par_id(cle)
			if _lg == null:
				_verif("ligne « %s »" % cle, false, "absente")
				return
			if not rm.a_bord.is_empty():
				rm.a_bord = []
			sk.embarque = false
			sk.lever()
			_main.aller_a_remontee(_lg)
			_debut = Time.get_ticks_msec()
			_aller("construction")
		"construction":
			_main.collisions.assurer_autour(_lg.global_transform.origin)
			if _lg.pret and _lg.roule and _t > 3.0:
				_aller("A_attente")
			elif Time.get_ticks_msec() - _debut > 600000:
				_verif("%s construite" % _lg.name, false, "pas prête après 600 s réelles")
				_aller("init")
		"A_attente":
			_i = _cabine(_lg, true)
			if _i >= 0:
				_asseoir(rm, _lg, _i)
				var r: int = rm.ressortie_cabine()
				var assis: bool = not rm.a_bord.is_empty()
				_main.agir()
				var v: VehiculeRemontee = _lg.vehicule(_i)
				var loc: Vector3 = v.global_transform.affine_inverse() * sk.global_position
				var lim: Vector2 = _lg.demi_interieur()
				var y_pl: float = v.place_assise(0).y
				var dehors: bool = _lg is Telepherique or absf(loc.x) > lim.x + 0.2 or absf(loc.z) > lim.y + 0.2
				var place: float = sk.global_position.distance_to(v.vers_monde(v.place_assise(1)))
				_verif("%s, portes ouvertes : assis puis ressorti par E" % _lg.name,
					assis and r == 1 and rm.a_bord.is_empty() and not sk.embarque and not sk.assis,
					"ressortie %d, a_bord %s, embarqué %s, assis %s" % [r, str(rm.a_bord.slice(1)), sk.embarque, sk.assis])
				_verif("%s : sur le quai devant la porte" % _lg.name, dehors and absf(loc.y - y_pl) < 0.4 and place < 3.0,
					"repère de la cabine %s (demi-intérieur %s, plancher %.2f), à %.2f m de la place" % [loc.snappedf(0.01), lim, y_pl, place])
				_verif("%s : place libérée" % _lg.name, _lg._places_joueurs(_i, v).is_empty() and is_nan(v.psi0_joueur),
					"places joueurs %s, psi0_joueur %s" % [str(_lg._places_joueurs(_i, v)), v.psi0_joueur])
				_p_sortie = sk.global_position
				_aller("A_apres")
			elif _t > 180.0:
				_verif("%s : cabine à quai portes ouvertes" % _lg.name, false, "aucune en 180 s")
				_aller("init")
		"A_apres":
			if _t > 2.0:
				_verif("%s : 2 s après, ni rassis ni tombé" % _lg.name, rm.a_bord.is_empty() and sk.global_position.y > _p_sortie.y - 0.5
					and Vector2(sk.global_position.x - _p_sortie.x, sk.global_position.z - _p_sortie.z).length() < 2.0,
					"a_bord %s, déplacement %s" % [str(rm.a_bord.slice(1)), (sk.global_position - _p_sortie).snappedf(0.01)])
				_aller("B_attente")
		"B_attente":
			_i = _cabine(_lg, false)
			if _i >= 0:
				_asseoir(rm, _lg, _i)
				var r2: int = rm.ressortie_cabine()
				_main.agir()
				_verif("%s, portes en fermeture : refusé, reste assis" % _lg.name, r2 == 2 and not rm.a_bord.is_empty() and sk.assis != (_lg is Telepherique),
					"ressortie %d, a_bord %s" % [r2, str(rm.a_bord.slice(1))])
				_aller("init" if _lg is Telepherique else "C_attente")
			elif _t > 240.0:
				_verif("%s : cabine en fermeture de portes" % _lg.name, false, "aucune en 240 s")
				_aller("init")
		"C_attente":
			_dit_c = false
			_i = _cabine_fermee(_lg)
			if _i >= 0:
				# (relevé ici seulement : relevé avant, portes entrouvertes, il se rasseyait dans la cabine où il était)
				rm.a_bord = []
				sk.embarque = false
				sk.lever()
				var v3: VehiculeRemontee = _lg.vehicule(_i)
				var milieu: Vector3 = v3.place_assise(0)
				_main.skieur.activer(v3.vers_monde(Vector3(0.0, milieu.y, 0.0)) + Vector3(0, 0.05, 0), 0.0)
				sk.support = null
				_p_sortie = sk.global_position
				_aller("C_apres")
			elif _t > 240.0:
				_verif("%s : cabine portes fermées en gare" % _lg.name, false, "aucune en 240 s")
				_aller("init")
		"C_apres":
			if not rm.a_bord.is_empty() and not _dit_c:
				_dit_c = true
				var l5: Vector3 = _lg.vehicule(rm.a_bord[1]).global_transform.affine_inverse() * sk.global_position
				print("       C : assis à %.2f s dans %d (posé dans %d), portes fermées %s, zone %s, repère %s, refus %d" % [_t, rm.a_bord[1], _i,
					_lg.portes_fermees(rm.a_bord[1]), _lg.zone(_lg._vehicules[rm.a_bord[1]][1]), l5.snappedf(0.01), sk.cabines_refusees])
			if _t > 8.0:
				var v4: VehiculeRemontee = _lg.vehicule(_i)
				var l4: Vector3 = v4.global_transform.affine_inverse() * sk.global_position
				var d4: float = Vector2(sk.global_position.x - _p_sortie.x, sk.global_position.z - _p_sortie.z).length()
				_verif("%s, entré à travers la paroi d'une cabine fermée : rendu au quai, pas emporté" % _lg.name,
					sk.support == null and rm.a_bord.is_empty() and Vector2(l4.x, l4.z).length() > 2.0 and d4 < 6.0,
					"à %.1f m de l'entrée, à %.1f m de la cabine, porté %s, a_bord %s" % [d4, Vector2(l4.x, l4.z).length(), sk.support != null, str(rm.a_bord.slice(1))])
				_aller("init")


var _dit_c: bool = false


## Cabine en gare aval dont les portes viennent de se fermer, prête à partir ; −1 : aucune.
func _cabine_fermee(lg: LigneRemontee) -> int:
	for i in range(lg.nombre_vehicules()):
		var z: Array = lg.zone(lg._vehicules[i][1])
		if z[0] != "gare_aval" or not lg.vehicule_a_jour(i):
			continue
		var reste: float = float(z[2]) - float(z[1]) - LigneRemontee.L_FREIN
		if reste < -0.2 and reste > -1.2:
			return i
	return -1
