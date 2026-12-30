## Banc de la fermeture (retour d'essai du 30/12/2026 : « quand j'ai fait fermer la station, les gens continuent à prendre
## des téléskis ») : personne ne monte après l'ordre, la dernière perche rentre, le câble s'arrête, la banderole barre
## l'entrée, tout repart à la réouverture.
##   godot --headless --fixed-fps 30 --path moteur -s cimes/banc_fermeture_entrees.gd -- --mode=normal --meteo=beau \
##       --depart=domaine --station=X.cimes --lignes=clé,clé [--seule] [--max=1500] [--partiel=300]
## Pour chaque ligne : on s'y rend, on compte les montées pendant 60 s, on ferme LA STATION (--seule : la ligne), on compte
## les montées d'après l'ordre, on relève la dernière perche rentrée et l'arrêt, puis on rouvre.
## --partiel : à cette durée après l'ordre, on ne juge que les entrées, la file et la banderole (longue ligne à ranger).
## Sortie : BANC_FERMETURE_ENTREES OK / ECHEC (code 1).
extends SceneTree

const Calcul = preload("res://scripts/rangement_calcul.gd")
var DT: float = 1.0 / 30.0             # (--pas=12 avec --fixed-fps 12 : longues lignes)
var _main: Node = null
var _f: int = 0
var _pret: int = 0
var _depart: int = 0
var _ok: bool = true
var _lignes: Array = []
var _lg: LigneRemontee = null
var _st: Node = null
var _phase: String = ""
var _t: float = 0.0
var _seule: bool = false
var _max: float = 1500.0
var _partiel: float = 0.0
var _calme: bool = "--calme" in OS.get_cmdline_user_args()      # sans la sécurité « balancement » (le vent change la durée)
var _ouverte: float = 0.0                # --ouverte=220 : durée du témoin, station ouverte
var _avant: Dictionary = {}              # véhicule → portait quelqu'un en ligne à l'image d'avant
var _deja: Dictionary = {}               # véhicules déjà pris à l'instant de l'ordre
var _n: int = 0
var _v: Dictionary = {}


func _initialize() -> void:
	_depart = Time.get_ticks_msec()
	_seule = "--seule" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--max="):
			_max = float(a.trim_prefix("--max="))
		if a.begins_with("--ouverte="):
			_ouverte = float(a.trim_prefix("--ouverte="))
		if a.begins_with("--pas="):
			DT = 1.0 / float(a.trim_prefix("--pas="))
		if a.begins_with("--partiel="):
			_partiel = float(a.trim_prefix("--partiel="))
	OccupationRemontees.heure_forcee = 11.0
	load("res://scripts/rangement_station.gd").autorise = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("FERM %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_FERMETURE_ENTREES %s" % ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _aller(p: String) -> void:
	_phase = p
	_t = 0.0


func _suivante() -> void:
	if _lignes.is_empty():
		_fin()
		return
	_lg = _lignes.pop_front()
	print("FERM ===== %s (%s)" % [_lg.name, _lg.famille])
	_main.aller_a_remontee(_lg)
	_avant.clear()
	_deja.clear()
	_v = {}
	_n = 0
	_aller("construction")


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() - _depart > 900000:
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
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--lignes="):
				for cle in a.trim_prefix("--lignes=").split(",", false):
					var trouvee: Array = _main.remontees.lignes.filter(func(e: Array) -> bool: return String(e[0].name) == cle)
					_verif("ligne " + cle, not trouvee.is_empty())
					if not trouvee.is_empty():
						_lignes.append(trouvee[0][0])
		_deja_fermee = "--deja-fermee" in OS.get_cmdline_user_args()
		if _deja_fermee:                        # (arrivée dans un salon dont l'hôte a fermé la station : rien n'est construit)
			_st.recevoir([_st.NOM_STATION, 0.0, 0.0, 0.0, 0, 0, 0.0, [1.0, 7.0]], true, 0.0, func(_n: String) -> bool: return false)
			for r in _st.toutes():
				for l in r.lignes():
					_st.recevoir([String(l.name) + _st.SUITE, 0.0, 0.0, 0.0, 0, 0, 0.0, [float(Calcul.ARRETEE)]], true, 0.0, func(_n: String) -> bool: return true)
					l.etat = "arret"
					l.vitesse_reelle = 0.0
		_suivante()
		return
	_t += DT
	if _phase != "construction":
		_compter()
	if _calme:
		for l in _st.de(_lg).lignes():
			l.exploitation().phys.t_grace = 60.0
	if int(_t / 200.0) != int((_t - DT) / 200.0):
		print("FERM … %s, %.0f s (%d s de calcul), %s" % [_phase, _t, (Time.get_ticks_msec() - _depart) / 1000, Calcul.NOMS[_st.de(_lg).etat()]])
	call("_ph_" + _phase)


## Véhicules qui viennent de partir avec quelqu'un (skieurs du décor).
func _compter() -> void:
	if _lg.vaetvient():
		var q: bool = String(_lg.get("_phase")) == "quai"
		if _avant.get("quai", q) and not q:
			for i in 2:
				_n += int((_lg as Telepherique).passagers_cabine(i) > 0 and not _deja.has("cabines"))
			_deja.clear()
		_avant["quai"] = q
		return
	var rd: RemonteesDomaine = _main.remontees
	for i in _lg._vehicules.size():
		var plein: bool = false
		if _lg.zone_vehicule(i) == "ligne" and (_lg._au_magasin.is_empty() or _lg._au_magasin[i] < 0.0) and rd._brin_montant(_lg, i):
			plein = _lg.passagers(i, true) > 0
		if plein and _avant.get(i) == false:
			if _deja.has(i):
				_deja.erase(i)
			else:
				_n += 1
		_avant[i] = plein


## Ceux qui sont déjà assis, ou dans la cabine, quand l'ordre tombe.
func _relever_deja() -> void:
	_deja.clear()
	if _lg.vaetvient():
		# Embarquement commencé (deuxième moitié de l'attente à quai) : ceux-là partent.
		if String(_lg.get("_phase")) == "quai" and Telepherique.T_QUAI - float(_lg.get("_t_quai")) >= Telepherique.T_QUAI * 0.48:
			_deja["cabines"] = true
		return
	for i in _lg._vehicules.size():
		var z: Array = _lg.zone(float(_lg._vehicules[i][1]))
		if z[0] == "gare_aval" and _lg._au_magasin.is_empty():
			var x: float = _lg.x_montee_cabine(float(z[2])).x if _lg.famille.begins_with("cabine") else _lg.x_arret(float(z[2]))
			if float(z[1]) >= x:
				_deja[i] = true


## Perches encore dehors : tirées ou corde sortie (enrouleurs), à rentrer au magasin (débrayables).
func _perches_dehors() -> int:
	var n: int = 0
	if not _lg.teleski():
		return 0
	if not _lg._au_magasin.is_empty():
		if _lg.has_method("perches_a_rentrer"):
			return int(_lg.call("perches_a_rentrer"))
		for x in _lg._au_magasin:
			n += int(x < 0.0)
		return n
	for e in _lg._vehicules:
		var v: VehiculeRemontee = e[0]
		n += int(v.meca_perche != null and v._corde != null and -v._perche_tige.position.y > VehiculeRemontee.TKE_REPOS + 0.05)
	return n


func _en_ligne() -> int:
	var n: int = 0
	if _lg.vaetvient():
		return 0
	for i in _lg._vehicules.size():
		if _lg.zone_vehicule(i) == "ligne" and (_lg._au_magasin.is_empty() or _lg._au_magasin[i] < 0.0) and _main.remontees._brin_montant(_lg, i):
			n += int(_lg.passagers(i, true) > 0)
	return n


## Tous les véhicules, en ligne, à quai, dans le contour ou au garage.
func _a_bord_partout() -> int:
	var n: int = 0
	if _lg.vaetvient():
		for i in 2:
			n += (_lg as Telepherique).passagers_cabine(i)
		return n
	for l in _st.de(_lg).lignes():
		for i in l._vehicules.size():
			if l.teleski():
				continue
			var v: VehiculeRemontee = l._vehicules[i][0]
			var dessine: bool = v != null and v.is_visible_in_tree() and v._pax_n > 0
			n += int(dessine or l.zone_vehicule(i) != "ligne" and _st.de(_lg).assis_en_gare(l, i))
	return n


func _file() -> int:
	var n: int = 0
	for sp in _main.find_children("*", "SkieursPistes", true, false):
		for k in sp._files:
			if int(k[0]) == _lg.get_instance_id():
				n += (sp._files[k] as Array).size()
	return n


func _banderoles() -> int:
	return int(_st.call("n_banderoles", _lg)) if _st.has_method("n_banderoles") else 0


var _deja_fermee: bool = false           # --deja-fermee : la station l'était au chargement


func _ph_construction() -> void:
	if _deja_fermee:
		if _lg.pret and not _lg._vehicules.is_empty() and _t > 40.0 and _st.de(_lg).etat() == Calcul.ARRETEE and _lg.vitesse_reelle <= 0.0 or _t > 300.0:
			_verif("%s : arrêtée au chargement" % _lg.name, _st.de(_lg).etat() == Calcul.ARRETEE and _lg.vitesse_reelle <= 0.0, "%s à %.0f s" % [Calcul.NOMS[_st.de(_lg).etat()], _t])
			_verif("%s : personne, ni file ni à bord" % _lg.name, _n == 0 and _file() == 0 and _a_bord_partout() == 0 and _en_ligne() == 0, "file %d, à bord %d" % [_file(), _a_bord_partout()])
			_verif("%s : perches rentrées" % _lg.name, _perches_dehors() == 0, "%d" % _perches_dehors())
			_verif("%s : banderole posée" % _lg.name, _banderoles() >= 1, "%d" % _banderoles())
			_barriere()
			_v["vit"] = _lg.vitesse
			_n = 0
			_avant.clear()
			_st.rallumer(_lg)
			_aller("rouverte")
		return
	if _lg.pret and not _lg._vehicules.is_empty() and _lg.is_processing() and _t > 5.0 and _lg.regime() > 0.5:
		_aller("ouverte")
	elif _t > 600.0:
		_verif("construite", false)
		_suivante()


func _ph_ouverte() -> void:
	_v["file"] = maxi(int(_v.get("file", 0)), _file())
	var duree: float = maxf(240.0 if _lg.vaetvient() else 90.0, _ouverte)
	_panne()
	if _t < duree and not (_n >= 3 and _t > maxf(40.0, _ouverte)):
		return
	_v["n0"] = _n
	print("FERM ouverte : %d montées en %.0f s, file %d, %d en ligne, %d perches dehors, régime %.2f" % [_n, _t, _v["file"], _en_ligne(), _perches_dehors(), _lg.regime()])
	_verif("ouverte : sans banderole", _banderoles() == 0)
	_n = 0
	_relever_deja()
	_v["vit"] = _lg.vitesse_reelle
	if _seule:
		_st.fermer(_lg)
	else:
		_st.fermer_station()
	_aller("fermee")


## Ralentie par une panne mesurée (siège qui balance, vent) : la sécurité joue comme en service, ce n'est pas la fermeture.
func _panne() -> bool:
	var p: Array = _lg.exploitation().pannes.map(func(x: Dictionary) -> String: return String(x["id"]))
	if not p.is_empty() and not _v.has("panne"):
		_v["panne"] = p
		print("FERM %s à %.1f s, station %s : panne %s, plafond %.2f, mesures %s" % [_lg.name, _t, "ouverte" if _phase == "ouverte" else "fermée", p, _lg.cap_exploitation(), _lg.exploitation().phys.valeurs])
	if not p.is_empty():
		_reprise = true
	elif _lg.vitesse_reelle >= float(_v.get("vit", 0.0)) - 0.05:
		_reprise = false
	return _reprise


var _reprise: bool = false               # la vitesse remonte après la panne


func _ph_fermee() -> void:
	var e: int = _st.de(_lg).etat()
	if not _v.has("t_acc") and not OccupationRemontees.accueille(_lg):
		_v["t_acc"] = _t
	if _n > 0 and not _v.has("t_n"):
		_v["t_n"] = _t
	if _n > int(_v.get("n_vu", 0)):
		_v["n_vu"] = _n
		_v["t_dern_montee"] = _t
	if _t > 1.0 and not _v.has("band"):
		_v["band"] = _banderoles()
	if _t > 3.0:
		_v["file_f"] = maxi(int(_v.get("file_f", 0)), _file())
	if int(_t / DT) % 15 == 0:
		if _en_ligne() > 0:
			_v["t_vide"] = _t
		if _perches_dehors() > 0:
			_v["t_perche"] = _t
	if _lg.etat != "marche" and not _v.has("t_ordre_arret"):
		_v["t_ordre_arret"] = _t
		_v["reste"] = [_en_ligne(), _perches_dehors()]
	elif _lg.etat == "marche" and _lg.vitesse_reelle < float(_v["vit"]) - 0.05 and not _lg.vaetvient() and not _panne():
		if not _v.has("t_ral"):
			_v["t_ral"] = _t
			var ex: ExploitationRemontee = _lg.exploitation()
			_v["pourquoi"] = "cran %d, plafond %.2f, consigne %.2f, pannes %s, causes %s" % [_lg.cran, _lg.cap_exploitation(), ex.consigne,
				ex.pannes.map(func(p: Dictionary) -> String: return String(p["id"])), ex.phys.causes]
			print("FERM ralentie à %.1f s : %s" % [_t, _v["pourquoi"]])
		_v["ralenti"] = minf(float(_v.get("ralenti", INF)), _lg.vitesse_reelle)
	var entier: bool = e == Calcul.ARRETEE and _lg.vitesse_reelle <= 0.0
	if entier or _t > _max or _partiel > 0.0 and _t > _partiel:
		print("FERM fermée : plus d'accueil à %.1f s ; %d montées après l'ordre (première à %.0f s, dernière à %.0f s) ; file %d après 3 s ; dernier skieur en ligne %.0f s ; dernière perche rentrée %.0f s ; arrêt demandé %.0f s ; état %s à %.0f s" % [
			_v.get("t_acc", -1.0), _n, _v.get("t_n", -1.0), _v.get("t_dern_montee", -1.0), _v.get("file_f", 0), _v.get("t_vide", 0.0), _v.get("t_perche", 0.0), _v.get("t_ordre_arret", -1.0), Calcul.NOMS[e], _t])
		_verif("%s : personne ne monte après l'ordre" % _lg.name, _n == 0, "%d" % _n)
		_verif("%s : file vide" % _lg.name, int(_v.get("file_f", 0)) == 0, "%d" % int(_v.get("file_f", 0)))
		if _partiel > 0.0 and not entier:
			print("FERM %s : essai partiel, pas arrêtée à %.0f s ; %s" % [_lg.name, _t, _st.de(_lg).compte()])
			if _en_ligne() == 0:
				_verif("%s : plus personne à bord, gares et contours compris" % _lg.name, _a_bord_partout() == 0, "%d" % _a_bord_partout())
		else:
			_verif("%s : arrêtée, vide, perches rentrées" % _lg.name, e == Calcul.ARRETEE and _v.get("reste", [1, 1]) == [0, 0], "%s" % [_v.get("reste", "pas arrêtée")])
			_verif("%s : plus personne à bord, gares et contours compris" % _lg.name, _a_bord_partout() == 0, "%d" % _a_bord_partout())
		_verif("%s : câble jamais ralenti avant" % _lg.name, not _v.has("t_ral") or float(_v["t_ral"]) > float(_v.get("t_ordre_arret", 0.0)) - 0.5,
			"" if not _v.has("t_ral") else "%.2f m/s à %.1f s, arrêt demandé à %.1f s" % [_v["ralenti"], _v["t_ral"], _v.get("t_ordre_arret", -1.0)])
		_verif("%s : banderole posée" % _lg.name, int(_v.get("band", 0)) >= 1, "%d" % int(_v.get("band", 0)))
		_barriere()
		_n = 0
		_avant.clear()
		if _seule:
			_st.rallumer(_lg)
		else:
			_st.rallumer_tout()
		_aller("rouverte")


## Le joueur dehors ne passe pas ; dedans, il ressort.
func _barriere() -> void:
	if not _st.has_method("banderoles"):
		return
	for b in _st.call("banderoles", _lg):
		var bloque: Array = []
		for dehors in [true, false]:
			bloque.append(b.barre_depuis(dehors))
		_verif("%s : barre l'entrée, laisse sortir" % _lg.name, bloque == [true, false], "%s" % [bloque])


func _ph_rouverte() -> void:
	if not _v.has("t_b") and _t > 0.5 and _banderoles() == 0:
		_v["t_b"] = _t
	if not _v.has("t_marche") and _lg.vitesse_reelle > float(_v["vit"]) * 0.95:
		_v["t_marche"] = _t
	if _n >= 2 and _t > 20.0 or _t > (1700.0 if _lg is FuniHistorique else 400.0 if _lg.vaetvient() else 240.0):
		_verif("%s : repart" % _lg.name, _n >= (1 if _lg.vaetvient() else 2) and OccupationRemontees.accueille(_lg) and _v.has("t_b"),
			"%d montées en %.0f s ; vitesse à %.0f s ; banderole ôtée à %.1f s" % [_n, _t, _v.get("t_marche", -1.0), _v.get("t_b", -1.0)])
		_suivante()
