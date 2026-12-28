## Banc des gares intermédiaires à ARRÊT RÉEL (lignes continues à « arrets », Jardin Alpin) :
##   A. monté en bas du premier tronçon, on DESCEND à la première intermédiaire (on se lève, on sort à pied) ;
##   B. là, on MONTE dans une cabine qui repart vers le haut : on reste à bord à l'intermédiaire suivante (on s'y lève,
##      immobile, et on s'y rassoit), déposé en haut du dernier tronçon, sans saut ;
##   C. monté au sommet dans une cabine qui DESCEND : on traverse les intermédiaires (arrêt, rassis) et l'on est déposé
##      en bas du premier tronçon, sans saut.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_arret.gd -- --mode=normal --station=X.cimes --ligne=CLÉ
## (CLÉ : un tronçon de la ligne ; défaut tcd6_jardin_alpin_1). Ligne continue SANS arrêt (Saulire Express, Olympe) :
## seulement C, la descente de bout en bout en restant à bord.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _etape: String = "init"
var _t: float = 0.0
var _cle: String = "tcd6_jardin_alpin_1"
var _chaine: Array = []
var _p_prec: Vector3 = Vector3.ZERO
var _saut: float = 0.0
var _t_saut: float = 0.0            # (pas de mesure du saut juste après un placement du banc)
var _arrets: Dictionary = {}
var _relais: int = 0
var _bord_prec: LigneRemontee = null
var _p_sortie: Vector3 = Vector3.ZERO
var _y0: float = 0.0
var _debut: int = 0
var _y_plancher: float = 0.0
var _n_arrets: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	_bilan_pnj()
	print("BANC_ARRET " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


func _aller(e: String) -> void:
	print("       → %s (%.0f s)" % [e, _t])
	_etape = e
	_t = 0.0
	_t_saut = 1.0
	_saut = 0.0
	_arrets = {}
	_relais = 0
	_bord_prec = null


## Gare intermédiaire entre le tronçon k et le suivant, repère monde (au coude).
func _coude(k: int) -> Vector3:
	var lg: LigneRemontee = _chaine[k]
	var L: float = lg.longueur_h()
	return lg.global_transform * Vector3(0, lg.terrain(L), -L)


## Durée de trajet admise d'un bout à l'autre de la chaîne (Olympe : ~1500 s).
func _duree_max() -> float:
	var t: float = 300.0
	for lg in _chaine:
		t += 1.6 * (lg as LigneRemontee).longueur_h() / maxf((lg as LigneRemontee).vitesse, 0.5) + 120.0
	return t


func _prets() -> bool:
	for lg in _chaine:
		if not (lg as LigneRemontee).pret or not (lg as LigneRemontee).roule:
			return false
	return true


## Cabine de `lg` dans la zone `nz`, portes ouvertes, hors du quai d'arrivée (on y monte) : indice ou −1.
func _cabine_a_quai(lg: LigneRemontee, nz: String) -> int:
	for i in range(lg.nombre_vehicules()):
		var z: Array = lg.zone(lg._vehicules[i][1])
		if z[0] != nz or not lg.vehicule_a_jour(i):
			continue
		var x: float = z[1]
		var l: float = z[2]
		# (intermédiaire à arrêt : quai court, la montée a sa fenêtre — LigneRemontee.x_montee_cabine)
		var m: Vector2 = lg.x_montee_cabine(l, nz) if lg.arret_inter(nz) else Vector2(LigneRemontee.L_FREIN + 7.0, l - LigneRemontee.L_FREIN - 4.0)
		if x > m.x and x < m.y:
			return i
	return -1


## Placé dans la cabine i (sur sa banquette) : le jeu l'y assoit de lui-même (RemonteesDomaine._entrer_cabine).
var _cible: Array = []


func _dans_cabine(lg: LigneRemontee, i: int) -> void:
	_cible = [lg, i]
	var v: VehiculeRemontee = lg.vehicule(i)
	var p: Vector3 = v.to_global(v.place_assise(2) + Vector3(0, 0.3, 0))
	_main.skieur.activer(p, 0.0)
	_main.skieur.dernier_sol = p
	_t_saut = 1.0


## Marche vers le quai : à l'extérieur du brin d'arrivée (montée), côté portes — la vue tournée de ce côté à chaque
## image (le pas suit la vue : SkieurJoueur._direction).
func _vers_quai(rm: RemonteesDomaine) -> void:
	var t: Array = rm._sortie_cabine if not rm._sortie_cabine.is_empty() else rm._reste_cabine
	if t.is_empty() or not is_instance_valid(t[0]):
		return
	var lg: LigneRemontee = t[0]
	var dir: Vector3 = lg.global_transform.basis.x * signf(lg._x_brin(true))
	_main.skieur.cam_yaw = atan2(-dir.x, -dir.z)
	_main.skieur.entree = Vector2(0, 1)


## Position du skieur dans la cabine qu'il quitte (repère de la cabine) et demi-intérieur.
func _loc_cabine(rm: RemonteesDomaine) -> String:
	var t: Array = rm._sortie_cabine if not rm._sortie_cabine.is_empty() else rm._reste_cabine
	if t.is_empty() and not _cible.is_empty():
		t = _cible
	if t.is_empty() or not is_instance_valid(t[0]):
		return "hors cabine"
	var lg: LigneRemontee = t[0]
	var v: VehiculeRemontee = lg.vehicule(int(t[1]))
	return "dans la cabine %d (zone %s) en %s, demi-intérieur %s ; x cabine %s, x ligne %s, brin montée %+.1f, cap %.2f" % [int(t[1]), str(lg.zone(lg._vehicules[int(t[1])][1])),
		(v.global_transform.affine_inverse() * _main.skieur.global_position).snappedf(0.01), lg.demi_interieur(),
		v.global_transform.basis.x.normalized().snappedf(0.01), lg.global_transform.basis.x.normalized().snappedf(0.01),
		lg._x_brin(true), _main.skieur._cap]


## Saut d'une image à l'autre, relais et arrêts vus, pendant un trajet.
func _suivre(rm: RemonteesDomaine, sk: SkieurJoueur) -> void:
	_t_saut = maxf(0.0, _t_saut - 1.0 / 60.0)
	if _t_saut <= 0.0:
		var dj: float = sk.global_position.distance_to(_p_prec)
		if dj > 1.0:
			print("       saut de %.1f m à %.1f s (%s)" % [dj, _t, _etat(rm)])
		_saut = maxf(_saut, dj)
	_p_prec = sk.global_position
	if not rm.a_bord.is_empty():
		if _bord_prec != null and rm.a_bord[0] != _bord_prec:
			_relais += 1
			print("       relais %s → %s à %.0f s" % [_bord_prec.name, (rm.a_bord[0] as Node).name, _t])
		_bord_prec = rm.a_bord[0]
	elif not rm._reste_cabine.is_empty() and is_instance_valid(rm._reste_cabine[0]):
		var lg: LigneRemontee = rm._reste_cabine[0]
		var zn: String = lg.zone_vehicule(int(rm._reste_cabine[1]))
		if lg.arret_inter(zn) and not _arrets.has("%s:%s" % [lg.name, zn]):
			_arrets["%s:%s" % [lg.name, zn]] = true
			print("       arrêt à l'intermédiaire %s:%s, portes ouvertes, debout, immobile (%.0f s)" % [lg.name, zn, _t])


func _etat(rm: RemonteesDomaine) -> String:
	if not rm.a_bord.is_empty():
		var lg: LigneRemontee = rm.a_bord[0]
		return "à bord de %s v%d %s monte=%s" % [lg.name, rm.a_bord[1], str(lg.zone(lg._vehicules[rm.a_bord[1]][1])), rm.a_bord[3]]
	return "reste=%s sortie=%s embarqué=%s" % [str(rm._reste_cabine.slice(1)), str(rm._sortie_cabine.slice(1)), _main.skieur.embarque]


## À bord, ou debout immobile dans une cabine arrêtée à une intermédiaire.
func _en_route(rm: RemonteesDomaine) -> bool:
	if not rm.a_bord.is_empty():
		return true
	if rm._reste_cabine.is_empty() or not is_instance_valid(rm._reste_cabine[0]):
		return false
	var lg: LigneRemontee = rm._reste_cabine[0]
	return lg.arret_inter(lg.zone_vehicule(int(rm._reste_cabine[1])))


## Skieurs du domaine (PNJ) aux intermédiaires à arrêt : passagers qui descendent, qui montent, PNJ sortis à pied près
## de la gare, et nombre de passagers dessinés au départ égal à celui du véhicule qui prend le relais (pas de saut).
var _pnj: Dictionary = {"descendus": 0, "montes": 0, "a_pied": 0, "departs": 0, "ecarts": 0, "cabines": {}}


func _sonder_pnj() -> void:
	if _chaine.size() < 2 or _n_arrets == 0:
		return
	var lg: LigneRemontee = _chaine[0]
	if not lg.pret or not lg.arret_inter("gare_amont"):
		return
	for i in range(lg.nombre_vehicules()):
		var z: Array = lg.zone(lg._vehicules[i][1])
		if z[0] != "gare_amont":
			continue
		var x: float = z[1]
		var l: float = z[2]
		var ech: Vector3i = lg.echange_inter(i, "gare_amont")
		var cle: String = "%d:%d" % [i, int(lg._pax_veh.get(i, [0, 0])[1])]
		if not _pnj["cabines"].has(cle) and x > lg.fin_quai_arret():
			_pnj["cabines"][cle] = true
			_pnj["descendus"] += ech.x - ech.y
			_pnj["montes"] += ech.z - ech.y
		if x > l - 0.3:
			var suc: Array = lg.successeur_inter(i, "gare_amont")
			if not suc.is_empty():
				_pnj["departs"] += 1
				_pnj["ecarts"] += int(lg.a_bord_cabine(i) != (suc[0] as LigneRemontee).prevus_sens(int(suc[1]), true))
	var sp: SkieursPistes = _main.domaine.skieurs if _main.domaine != null else null
	if sp != null and _f % 30 == 0:
		var g: Vector3 = _coude(0)
		var n: int = 0
		for d in sp._descendus:
			if (d as Dictionary).has("pied") and ((d as Dictionary)["q"] as Vector2).distance_to(Vector2(g.x, g.z)) < 60.0:
				n += 1
		_pnj["a_pied"] = maxi(int(_pnj["a_pied"]), n)


func _bilan_pnj() -> void:
	if _n_arrets == 0:
		return
	print("       PNJ à la 1re intermédiaire : %d cabines vues, %d passagers descendus, %d montés, jusqu'à %d à pied près de la gare (heure %.1f, affluence %.2f) ; %d départs, %d écarts au relais" % [
		_pnj["cabines"].size(), _pnj["descendus"], _pnj["montes"], _pnj["a_pied"], OccupationRemontees.heure(),
		OccupationRemontees.affluence_pistes(), _pnj["departs"], _pnj["ecarts"]])
	_verif("PNJ : nombre de passagers au départ de l'intermédiaire = celui du véhicule qui prend le relais",
		_pnj["departs"] > 0 and _pnj["ecarts"] == 0, "%d départs, %d écarts" % [_pnj["departs"], _pnj["ecarts"]])


func _tick() -> void:
	_f += 1
	if _etape != "init" and _etape != "construction":
		_sonder_pnj()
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
			var lg0: LigneRemontee = rm.ligne_par_id(_cle)
			if lg0 == null or not lg0.continu:
				_verif("ligne continue « %s »" % _cle, false, "absente ou sans tronçon voisin")
				_fin()
				return
			_chaine = lg0.chaine()
			for lg in _chaine:
				_n_arrets += int((lg as LigneRemontee).arret_amont)
			_verif("%d tronçons, %d gares intermédiaires à arrêt" % [_chaine.size(), _n_arrets], _chaine.size() >= 2 and _n_arrets in [0, _chaine.size() - 1],
				", ".join(_chaine.map(func(l: LigneRemontee) -> String: return String(l.name))))
			_main.aller_a_remontee(_chaine[0])
			_debut = Time.get_ticks_msec()
			_aller("construction")
		"construction":
			for lg in _chaine:
				_main.collisions.assurer_autour((lg as LigneRemontee).global_transform.origin)
			if _prets():
				var lg: LigneRemontee = _chaine[0]
				var q: Vector3 = lg.global_transform * lg.point_embarquement(true)
				sk.activer(q + Vector3(0, 0.1, 0), 0.0)
				sk.dernier_sol = q
				_aller("A_attente" if _n_arrets > 0 else "C_attente")
			elif Time.get_ticks_msec() - _debut > 600000:
				_verif("tronçons construits", false, "pas prêts après 600 s réelles")
				_fin()
		"A_attente":
			if not rm.a_bord.is_empty():
				_y0 = sk.global_position.y
				_aller("A_trajet")
			elif _t > 5.0 and rm._repos <= 0.0 and _cabine_a_quai(_chaine[0], "gare_aval") >= 0:
				# (par la porte ouverte : une cabine aux portes fermées ne prend plus personne à travers sa paroi)
				_dans_cabine(_chaine[0], _cabine_a_quai(_chaine[0], "gare_aval"))
			elif _t > 120.0:
				_verif("A : pris en bas du premier tronçon", false, "rien en 120 s")
				_fin()
		"A_trajet":
			_suivre(rm, sk)
			if rm.a_bord.is_empty() and _en_route(rm):
				# portes ouvertes à la première intermédiaire : on sort à pied, vers le quai
				_y_plancher = sk.global_position.y
				_vers_quai(rm)
				_aller("A_sortie")
			elif rm.a_bord.is_empty() or _t > maxf(400.0, 200.0 + 1.2 * _chaine[0].longueur_h() / _chaine[0].vitesse):
				_verif("A : arrêt à la première intermédiaire", false, "%.0f s, %s" % [_t, _etat(rm)])
				_fin()
		"A_sortie":
			_vers_quai(rm)
			if int(_t * 60.0) % 60 == 1:
				print("       sortie %.0f s : %s à %s, vitesse %.2f, %s" % [_t, _etat(rm), sk.global_position.snappedf(0.1),
					sk.velocity.length(), _loc_cabine(rm)])
			var dehors: bool = rm.a_bord.is_empty() and rm._reste_cabine.is_empty() and rm._sortie_cabine.is_empty() and not sk.embarque
			if dehors and _t > 1.5 or _t > 8.0:
				sk.entree = Vector2.ZERO
				_p_sortie = sk.global_position
				_aller("A_quai")
		"A_quai":
			# la cabine repart sans lui : il reste sur le quai de la gare intermédiaire
			if _t > 12.0:
				var g: Vector3 = _coude(0)
				var d: float = Vector2(sk.global_position.x - g.x, sk.global_position.z - g.z).length()
				var sol: float = _main.relief.hauteur_sol(sk.global_position.x, sk.global_position.z)
				_verif("A : descendu à la première intermédiaire, resté sur le quai",
					rm.a_bord.is_empty() and rm._reste_cabine.is_empty() and rm._sortie_cabine.is_empty() and not sk.embarque
						and d < 40.0 and sk.global_position.distance_to(_p_sortie) < 12.0 and absf(sk.global_position.y - _y_plancher) < 0.8,
					"à %.1f m de la gare, %.1f m au-dessus du relief, %+.2f m du plancher de la cabine, %.1f m parcourus depuis la sortie, %s" % [d,
						sk.global_position.y - sol, sk.global_position.y - _y_plancher, sk.global_position.distance_to(_p_sortie), _etat(rm)])
				_aller("B_attente")
		"B_attente":
			# une cabine du premier tronçon qui traverse l'intermédiaire vers le haut, portes ouvertes
			var lg: LigneRemontee = _chaine[0]
			var i: int = _cabine_a_quai(lg, "gare_amont")
			if i >= 0 and rm.a_bord.is_empty() and rm._reste_cabine.is_empty() and rm._sortie_cabine.is_empty() and rm._repos <= 0.0:
				_dans_cabine(lg, i)
				print("       B : placé dans la cabine %d, %s" % [i, str(lg.zone(lg._vehicules[i][1]))])
				_aller("B_monte")
			elif _t > 120.0:
				_verif("B : cabine à quai à l'intermédiaire", false, "aucune en 120 s (repos %.1f)" % rm._repos)
				_fin()
		"B_monte":
			if not rm.a_bord.is_empty():
				_verif("B : monté à l'intermédiaire, dans le sens de la montée", bool(rm.a_bord[3]), _etat(rm))
				_y0 = sk.global_position.y
				_aller("B_trajet")
			elif _t > 3.0:
				_verif("B : monté à l'intermédiaire", false, "%s, %s" % [_etat(rm), _loc_cabine(rm)])
				_fin()
		"B_trajet":
			_suivre(rm, sk)
			if not _en_route(rm):
				var dest: LigneRemontee = _chaine[-1]
				var L: float = dest.longueur_h()
				var haut: Vector3 = dest.global_transform * Vector3(0, dest.terrain(L), -L)
				var d: float = Vector2(sk.global_position.x - haut.x, sk.global_position.z - haut.z).length()
				_verif("B : déposé en haut du dernier tronçon, arrêts et relais sans saut",
					d < 45.0 and _relais == _chaine.size() - 1 and _arrets.size() == _chaine.size() - 2 and _saut < 1.0,
					"%.0f s, à %.1f m de la gare amont, %d relais, %d arrêt(s), plus grand déplacement d'une image : %.2f m" % [
						_t, d, _relais, _arrets.size(), _saut])
				# témoin : sortir à pied de la cabine au terminus, comme à l'intermédiaire
				_vers_quai(rm)
				_aller("T_sortie")
			elif _t > _duree_max():
				_verif("B : déposé en haut", false, "toujours à bord après %.0f s" % _t)
				_fin()
		"T_sortie":
			_vers_quai(rm)
			if int(_t * 60.0) % 60 == 1:
				print("       terminus %.0f s : %s à %s, vitesse %.2f, %s" % [_t, _etat(rm), sk.global_position.snappedf(0.1),
					sk.velocity.length(), _loc_cabine(rm)])
			var dehors_t: bool = rm.a_bord.is_empty() and rm._reste_cabine.is_empty() and rm._sortie_cabine.is_empty() and not sk.embarque
			if dehors_t and _t > 1.5 or _t > 8.0:
				sk.entree = Vector2.ZERO
				print("       témoin terminus : %s" % ("sorti à pied" if dehors_t else "PAS sorti (%s)" % _etat(rm)))
				_aller("C_attente")
		"C_attente":
			# au sommet : une cabine qui repart vers le bas (resté immobile dans la cabine arrivée, il y serait rassis
			# pour le retour : on le fait sortir d'abord)
			if not rm.a_bord.is_empty() or not rm._reste_cabine.is_empty():
				rm.quitter()
			var lg: LigneRemontee = _chaine[-1]
			var i: int = _cabine_a_quai(lg, "gare_amont")
			if _t > 10.0 and i >= 0 and rm.a_bord.is_empty() and rm._reste_cabine.is_empty() and rm._repos <= 0.0:
				_dans_cabine(lg, i)
				_aller("C_monte")
			elif _t > 150.0:
				_verif("C : cabine à quai au sommet", false, "aucune en 150 s — %s" % _etat(rm))
				_fin()
		"C_monte":
			if not rm.a_bord.is_empty():
				_verif("C : monté au sommet, dans le sens de la descente", not bool(rm.a_bord[3]), _etat(rm))
				_aller("C_trajet")
			elif _t > 3.0:
				_verif("C : monté au sommet", false, _etat(rm))
				_fin()
		"C_trajet":
			_suivre(rm, sk)
			if not _en_route(rm):
				var dest: LigneRemontee = _chaine[0]
				var bas: Vector3 = dest.global_transform * Vector3(0, dest.terrain(0.0), 0)
				var d: float = Vector2(sk.global_position.x - bas.x, sk.global_position.z - bas.z).length()
				_verif("C : descendu jusqu'en bas du premier tronçon, arrêts et relais sans saut",
					d < 45.0 and _relais == _chaine.size() - 1 and _arrets.size() == _n_arrets and _saut < 1.0,
					"%.0f s, à %.1f m de la gare aval, %d relais, %d arrêt(s), plus grand déplacement d'une image : %.2f m" % [
						_t, d, _relais, _arrets.size(), _saut])
				_fin()
			elif _t > _duree_max():
				_verif("C : déposé en bas", false, "toujours à bord après %.0f s — %s" % [_t, _etat(rm)])
				_fin()
