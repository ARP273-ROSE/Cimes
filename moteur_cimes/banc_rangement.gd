## Banc de la fermeture d'une remontée et du rangement de ses véhicules, dans la vraie station (docs/FERMETURE_STATION.md).
##   godot --headless --fixed-fps 30 --path moteur -s cimes/banc_rangement.gd -- --mode=normal --meteo=beau \
##       --depart=domaine --station=X.cimes --rangements=../outils/rangement_vehicules.json --lignes=clé,clé [--entiere]
## Par ligne : fermeture en durée réelle (jamais d'arrêt avec quelqu'un en ligne, compte, chocs, sauts, quais), une cabine
## seule, remise en ligne (cadence), joueur resté à bord, puis fermeture et réouverture loin du joueur.
## « RANGJSON » : entrées réseau, relues par tests/test_rangement.py. Sortie : BANC_RANGEMENT OK / ECHEC (code 1).
extends SceneTree

const Calcul = preload("res://scripts/rangement_calcul.gd")
var _main: Node = null
var _f: int = 0
var _pret: int = 0
var _depart: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _lignes: Array = []
var _lg: LigneRemontee = null
var _st: Node = null
var _r: RefCounted = null
var _phase: String = ""
var _t: float = 0.0
var _defauts: Dictionary = {}
var _avant: Dictionary = {}
var _i: int = -1
var _messages: Array = []
var _vus: Dictionary = {}
var _tour: int = 0


func _initialize() -> void:
	_depart = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
	OccupationRemontees.heure_forcee = 11.0
	load("res://scripts/rangement_station.gd").autorise = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("RANG %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_RANGEMENT %s" % ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _aller(p: String) -> void:
	_phase = p
	_t = 0.0
	_defauts = {}
	_avant = {}


func _suivante() -> void:
	if _lignes.is_empty():
		if "--entiere" in OS.get_cmdline_user_args() and not _vus.has("entiere"):
			_r = null
			_vus = {"entiere": true, "ordre": []}
			for r in _st.toutes():
				_st.rallumer(r.lg) if not r.ouverte() else null
			_aller("entiere")
			return
		_fin()
		return
	_lg = _lignes.pop_front()
	print("RANG ===== %s" % _lg.name)
	_main.aller_a_remontee(_lg)
	_aller("construction")


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() - _depart > 300000:
			_verif("station chargée", false)
			_fin()
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	_pret += 1
	if _pret < 60 or _main.remontees == null or not _main.remontees.pret:
		return
	if _st == null:
		_st = load("res://scripts/rangement_station.gd").actif
		_verif("option posée", _st != null)
		for e in _main.remontees.lignes:
			if String(e[0].name) in _seules:
				_lignes.append(e[0])
		_verif("lignes trouvées", _lignes.size() == _seules.size(), "%d sur %d" % [_lignes.size(), _seules.size()])
		_main.remontees.message.connect(func(t: String) -> void: _messages.append(t))
		_main.remontees.pique.connect(func(e: String, _l: LigneRemontee) -> void: _messages.append(e))
		if not _ok:
			_fin()
			return
		_suivante()
		return
	var dt: float = 1.0 / 30.0
	_t += dt
	_tour += 1
	if _r != null and _phase != "construction":
		_surveiller(dt)
	call("_ph_" + _phase)


## À chaque image : arrêt avec du monde, saut d'un véhicule dessiné, choc ou perte.
func _surveiller(dt: float) -> void:
	var c: Calcul = _r.c
	if _tour % 15 == 0:
		if _r.fine:
			var e: String = c.controle()
			if e != "":
				_defauts[e.substr(0, 40)] = true
		if _lg.etat != "marche" and _lg.exploitation().pannes.is_empty() and _phase in ["fermer", "bord"] and _monde() > 0:
			_defauts["arrêt demandé avec %d véhicules chargés en ligne" % _monde()] = true
	if not _r.fine or (_phase == "retour" and _t < 2.0 or _phase == "asseoir"):
		return                              # (retour : la ligne vient d'être construite, à plusieurs centaines de mètres)
	for i in _lg._vehicules.size():
		var v: Node3D = _lg._vehicules[i][0]
		if c.cache(i):
			if v.visible and v.position.y > -1000.0:
				_defauts["véhicule au garage visible"] = true
			_avant.erase(i)
			continue
		var d2: float = v.position.distance_to(_lg.point_vue)
		if d2 > 100.0 or not v.visible:
			_avant.erase(i)
			continue
		if _avant.has(i) and v.position.distance_to(_avant[i]) > _lg.vitesse * dt * 1.6 + 0.25:
			_defauts["saut du véhicule %d de %.1f m" % [i, v.position.distance_to(_avant[i])]] = true
		_avant[i] = v.position


func _monde() -> int:
	var n: int = 0
	for l in _r.lignes():
		for i in l._vehicules.size():
			if (l._au_magasin.is_empty() or l._au_magasin[i] < 0.0) and l.zone_vehicule(i) == "ligne" and not l.vaetvient() \
					and not (l == _lg and _r.tient(i)) and l.passagers(i, _main.remontees._brin_montant(l, i)) > 0:
				n += 1
	return n


func _bilan() -> String:
	return "défauts : " + (", ".join(_defauts.keys().slice(0, 4)) if not _defauts.is_empty() else "aucun")


func _ph_construction() -> void:
	if not (_lg.pret and _lg.roule and _lg.is_processing()) or _t < 5.0:
		if Time.get_ticks_msec() - _depart > 2400000:
			_verif("%s construite" % _lg.name, false)
			_fin()
		return
	_lg.exploitation().hasard = false
	_r = _st.de(_lg)
	_r.preparer()
	var c: Calcul = _r.c
	print("RANG type %s, calcul %s, module C++ %s, %d véhicules, tour %.0f s, écart %.1f s, contour %s (places %d/%d), garage %s, %d véhicules chargés" % [
		_r.donnees.get("type", "sans clé"), _r.fine, _lg._noyau != null, _lg._vehicules.size(), c.T, c.pas, c.contour,
		(c.fente[0] as Array).size(), (c.fente[1] as Array).size(), c.garage, _monde()])
	_vus = {"n": _lg._vehicules.size(), "noyau": _lg._noyau != null}
	_st.fermer(_lg)
	_aller("fermer")


func _ph_fermer() -> void:
	var c: Calcul = _r.c
	if c.etat == Calcul.RANGE and not _vus.has("range"):
		_vus["range"] = _t
		_vus["prevu"] = c.duree_restante() if _r.fine else 0.0
	if c.etat == Calcul.ARRETEE and _lg.vitesse_reelle <= 0.0 and _t > float(_vus.get("arret", 1e9)) + 5.0:
		_verif("fermeture", _defauts.is_empty(), "annonce + vidage %.0f s, rangement %.0f s (prévu %.0f + arrêt) ; %s" % [_vus.get("range", -1.0),
			float(_vus["arret"]) - float(_vus.get("range", 0.0)), _vus.get("prevu", 0.0), _bilan()])
		if _r.fine:
			_verif("arrêtée", _lg._vehicules.size() == _vus["n"] and c.a_quai(0) >= 1 and c.a_quai(1) >= 1, "%d en ligne, %d + %d en file, %d + %d au garage, à quai %d/%d" % [
				c.en_ligne(), c.files[0].size(), c.files[1].size(), c.au_garage[0].size(), c.au_garage[1].size(), c.a_quai(0), c.a_quai(1)])
		_verif("fermée aux passagers", not OccupationRemontees.embarque(_lg))
		_vus["entree"] = load("res://scripts/rangement_station.gd").entree_ligne(_lg)
		print("RANGJSON " + JSON.stringify(_vus["entree"]))
		_st.sortir_une(_lg)
		_aller("une")
	elif c.etat == Calcul.ARRETEE and not _vus.has("arret"):
		_vus["arret"] = _t
	elif _t > 5000.0:
		_verif("fermeture", false, "bloquée à %s, %d chargés, %s" % [Calcul.NOMS[c.etat], _monde(), _bilan()])
		_suivante()


func _ph_une() -> void:
	if _t < 100.0:
		return
	var c: Calcul = _r.c
	_verif("une cabine sortie", _defauts.is_empty() and _lg.etat == "marche" and (c.etat == Calcul.SORT_UN) and (not c.tout_rentre() or not _r.fine or c.en_ligne() == 2),
		"%d en ligne ; %s" % [c.en_ligne(), _bilan()])
	_st.rallumer(_lg)
	_aller("rouvrir")


func _ph_rouvrir() -> void:
	var c: Calcul = _r.c
	if c.etat == Calcul.OUVERTE and _t > float(_vus.get("rouvert", 1e9)) + 3.0:
		var ecart: float = 0.0
		if _r.fine:
			var ts: Array = []
			for e in _lg._vehicules:
				ts.append(_lg._t_de_s(float(e[1])))
			ts.sort()
			for k in ts.size():
				ecart = maxf(ecart, absf(fposmod(ts[(k + 1) % ts.size()] - ts[k], c.T) - c.pas))
		_verif("rouverte", _defauts.is_empty() and OccupationRemontees.embarque(_lg) and ecart < 0.05 + 0.01 * c.pas and _lg._vehicules.size() == _vus["n"]
			and (_lg._noyau == null or _lg._noyau_valide()), "en %.0f s, cadence à %.3f s près ; %s" % [_vus["rouvert"], ecart, _bilan()])
		if _r.fine:
			_aller("reseau")
		elif _lg.vaetvient():
			_aller("asseoir")
		else:
			_aller("loin")
	elif c.etat == Calcul.OUVERTE and not _vus.has("rouvert"):
		_vus["rouvert"] = _t
	elif _t > 4000.0:
		_verif("rouverte", false, "bloquée à %s" % Calcul.NOMS[c.etat])
		_aller("loin")


## L'état d'un autre joueur, tel que le relais le donne : repris d'un coup, puis rouvert de même ; la fermeture de la
## station n'est acceptée que de l'hôte, la réouverture de chacun.
func _ph_reseau() -> void:
	var st: GDScript = load("res://scripts/rangement_station.gd")
	var c: Calcul = _r.c
	var e: Array = JSON.parse_string(JSON.stringify(_vus["entree"]))
	var oui := func(_n: String) -> bool: return true
	_lg.appliquer_etat_reseau(2, _lg.cran, 1.0)
	_lg.vitesse_reelle = 0.0
	var pris: bool = st.recevoir(e, false, 0.2, oui)
	var n: int = 0
	for j in range(3, (e[7] as Array).size()):
		n += int(e[7][j]) / 300
	_verif("réseau : état repris", pris and c.etat == Calcul.ARRETEE and c.en_ligne() == n and c.controle() == ""
		and c.files[0].size() == int(e[7][1]) / 1000 and c.files[1].size() == int(e[7][1]) % 1000, "%d en ligne, %d + %d en file %s" % [
		c.en_ligne(), c.files[0].size(), c.files[1].size(), c.controle()])
	var s0: int = _st.seq
	st.recevoir([st.NOM_STATION, 0.0, 0.0, 0.0, 0, 0, 0.0, [1.0, s0 + 1.0]], false, 0.0, oui)
	_verif("réseau : seul l'hôte ferme la station", _st.seq == s0 and not _st.fermee)
	_verif("réseau : entrée des pannes laissée aux pannes", not st.recevoir(["x_pannes", 0.0, 0.0, 0.0, 0, 0, 0.0, []], true, 0.0, oui))
	_lg.cap_reseau = -1.0
	_r.poser_d_un_coup(false)
	_verif("réseau : rouverte", c.etat == Calcul.OUVERTE and c.en_ligne() == _vus["n"] and _lg.etat == "marche")
	_aller("asseoir")


## Le joueur est assis dans un véhicule qui descend vers le bas, et n'en sort pas de lui-même.
func _ph_asseoir() -> void:
	var rd: RemonteesDomaine = _main.remontees
	if _lg.vaetvient() and _lg.get("_phase") != "route":
		return
	for i in _lg._vehicules.size():
		if _lg.zone_vehicule(i) == "ligne" and (_lg.vaetvient() or not rd._brin_montant(_lg, i) and _lg.point(float(_lg._vehicules[i][1]))[0].z < -0.4 * _lg.longueur_h()):
			rd.quitter()
			rd.a_bord = [_lg, i, 0, false, true] if not rd._brin_montant(_lg, i) else [_lg, i, 0, true, false]
			_main.skieur.embarque = true
			_i = i
			_messages.clear()
			_vus["arrive"] = -1.0
			_st.fermer(_lg)
			_r.c.t_etat = 100.0
			_aller("bord")
			return


func _ph_bord() -> void:
	var c: Calcul = _r.c
	var rd: RemonteesDomaine = _main.remontees
	var en_ligne: bool = _lg.zone_vehicule(_i) == "ligne"
	if float(_vus["arrive"]) < 0.0 and en_ligne and _lg.etat != "marche":
		_defauts["arrêt avec le joueur en ligne"] = true
	if float(_vus["arrive"]) < 0.0 and not en_ligne:
		_vus["arrive"] = _t
	if c.cache(_i) and not rd.vehicule_du_skieur().is_empty():
		_defauts["joueur au garage"] = true
	if c.etat == Calcul.ARRETEE and _t > float(_vus["arrive"]) + 40.0 and _lg.vitesse_reelle <= 0.0:
		var ici: Array = rd.vehicule_du_skieur()
		var p: Vector3 = _main.skieur.global_position
		_verif("joueur à bord pendant la fermeture", _defauts.is_empty(), "arrivé après %.0f s ; encore dans le véhicule : %s ; portes fermées %s ; %s ; dit : %s" % [
			_vus["arrive"], not ici.is_empty(), _lg.portes_fermees(_i), _bilan(), _messages])
		if not ici.is_empty():
			_verif("il peut sortir", _lg.vaetvient() or not _lg.portes_fermees(_i))
			_verif("il est prévenu", _messages.any(func(m: String) -> bool: return m.begins_with("Terminus") or m.begins_with("End of the")))
		rd.quitter()
		_verif("« descendre » le libère", rd.a_bord.is_empty() and not _main.skieur.embarque and p.distance_to(_main.skieur.global_position) < 20.0)
		_st.rallumer(_lg)
		_aller("loin")
	elif _t > 5000.0:
		_verif("joueur à bord", false, "bloquée à %s ; %s" % [Calcul.NOMS[c.etat], _bilan()])
		_aller("loin")


## Loin de tous : fermée d'un coup, retrouvée fermée au retour.
func _ph_loin() -> void:
	if _t < 0.05:
		var p: Vector3 = _lg.global_position
		var loin: LigneRemontee = null
		for e in _main.remontees.lignes:
			if e[0] != _lg and (loin == null or e[0].global_position.distance_to(p) > loin.global_position.distance_to(p)):
				loin = e[0]
		_main.aller_a_remontee(loin)
		_vus["loin"] = loin.global_position.distance_to(p)
	elif _lg.is_processing() and _t < 600.0:
		return
	elif not _vus.has("ferme_loin"):
		_vus["ferme_loin"] = _t
		_st.rallumer(_lg) if not _r.ouverte() else null
		_vus["proche"] = _lg.is_processing()
		if _r.ouverte():
			_st.fermer(_lg)
		else:
			_vus.erase("ferme_loin")
	elif _t > float(_vus["ferme_loin"]) + 3.0:
		_verif("loin (%.0f m) : fermée d'un coup" % _vus["loin"], _vus["proche"] or _r.etat() == Calcul.ARRETEE and _lg.etat == "arret",
			"trop près, non essayé" if _vus["proche"] else "")
		if _vus["proche"]:
			_suivante()
			return
		_main.aller_a_remontee(_lg)
		_aller("retour")


func _ph_retour() -> void:
	if not (_lg.pret and _lg.is_processing()) or _t < 5.0:
		if _t > 3000.0:
			_verif("retour", false, "ligne pas revenue")
			_suivante()
		return
	var c: Calcul = _r.c
	var caches: int = 0
	for i in _lg._vehicules.size():
		caches += int(c.cache(i))
	_verif("retour : toujours fermée", c.etat == Calcul.ARRETEE and _lg.etat == "arret" and _defauts.is_empty() and _lg.vitesse_reelle <= 0.0,
		"%d en ligne, %d cachés, à quai %d/%d ; %s" % [c.en_ligne(), caches, c.a_quai(0) if _r.fine else -1, c.a_quai(1) if _r.fine else -1, _bilan()])
	if _lg.vaetvient():
		_st.rallumer(_lg)
	else:
		_lg.exploitation().commande("demarrer")     # (au pupitre, ou un joueur d'une version sans rangement)
	_aller("pupitre")


func _ph_pupitre() -> void:
	if _t < 15.0:
		return
	_verif("remise en marche au pupitre : la ligne rouvre", _r.etat() in [Calcul.REMET, Calcul.OUVERTE] and _lg.etat == "marche", Calcul.NOMS[_r.etat()])
	_suivante()


## Station entière : tout ferme, du haut vers le bas, puis tout se rallume.
func _ph_entiere() -> void:
	if _t < 60.0:
		return
	var l: Array = _st.toutes()
	if not _vus.has("t0"):
		_vus["t0"] = _t
		_verif("station entière : fermeture acceptée", _st.fermer_station())
	for r in l:
		if r.etat() == Calcul.ARRETEE and not r in _vus["ordre"]:
			_vus["ordre"].append(r)
	var reste: Array = l.filter(func(r: RefCounted) -> bool: return r.etat() != Calcul.ARRETEE)
	if reste.is_empty() or _t > 9000.0:
		_verif("station entière fermée", reste.is_empty(), "%d remontées en %.0f s ; restent %s ; ordre : %s" % [l.size(), _t - float(_vus["t0"]),
			reste.map(func(r: RefCounted) -> String: return "%s %s" % [r.lg.name, Calcul.NOMS[r.etat()]]),
			_vus["ordre"].map(func(r: RefCounted) -> String: return "%s %.0f m" % [r.lg.name, _st._haut(r).y])])
		_st.rallumer_tout()
		_aller("tout")


func _ph_tout() -> void:
	var reste: Array = _st.toutes().filter(func(r: RefCounted) -> bool: return not r.ouverte())
	if reste.is_empty() or _t > 1500.0:
		_verif("tout rallumé", reste.is_empty() and not _st.fermee and OccupationRemontees.fermees.is_empty(), "en %.0f s ; restent %d ; fermées %s" % [
			_t, reste.size(), OccupationRemontees.fermees.keys()])
		_fin()
