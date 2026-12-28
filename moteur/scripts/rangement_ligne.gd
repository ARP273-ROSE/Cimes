extends RefCounted
## Fermeture d'une remontée et rangement de ses véhicules : relie LigneRemontee au calcul (rangement_calcul.gd). Conception :
## docs/FERMETURE_STATION.md. Une instance par ligne, commune à tous les tronçons d'une chaîne ; créée par
## rangement_station.gd, jamais si l'option est coupée.
## Boucle débrayable seule (`fine`) : appelée à chaque pas de la ligne, véhicules rangés un à un. Les autres (pinces fixes,
## téléskis, va-et-vient, marche pulsée, tronçons enchaînés) se vident puis s'arrêtent : pas de garage.

const Calcul = preload("res://scripts/rangement_calcul.gd")
const T_REFUS: float = 20.0              # s dans la cabine arrivée avant la pique — ESTIMÉ
const T_OUBLI: float = 600.0             # s sans personne avant la pique « oubliée allumée » — ESTIMÉ
# encombrement le long du rail et en travers (m), comme outils/rangement_vehicules.py — ESTIMÉ
const CABINES: Array = [[4, 1.6, 1.6], [6, 1.9, 1.8], [8, 2.2, 2.0], [10, 2.5, 2.1], [12, 2.8, 2.2], [16, 3.2, 2.4],
	[24, 4.0, 2.6], [999, 5.0, 2.8]]

var lg: LigneRemontee = null
var c: Calcul = Calcul.new()
var fine: bool = false
var donnees: Dictionary = {}             # {type, ou, part, nombre} : réglage « rangement » de la ligne
var _constr: int = -1
var _masque: bool = false
var _t_monde: float = 0.0
var _monde: bool = false                 # passagers en ligne au dernier relevé
var _t_bord: float = 0.0
var _dit: Dictionary = {}
var _voyages: int = 0
var _quai_vu: bool = false
var _t_seule: float = 0.0
var _t_recu: float = -1e9
var publie: bool = false


func _init(ligne: LigneRemontee, d: Dictionary) -> void:
	lg = ligne
	donnees = d


func lignes() -> Array:
	return lg.chaine() if lg.jumele() else [lg]


func rd() -> RemonteesDomaine:
	return lg.get_parent() as RemonteesDomaine


func etat() -> int:
	return c.etat


func ouverte() -> bool:
	return c.etat == Calcul.OUVERTE


## Ligne construite (ou reconstruite) : places et géométrie relues, état remis.
func preparer() -> void:
	if not lg.pret or _constr == lg.constructions:
		return
	_constr = lg.constructions
	fine = lg._tab_s.size() > 1 and lg._vehicules.size() >= 3 and not (lg.vaetvient() or lg.navette() or lg.pulsee()
		or lg.teleski() or lg.fixe() or lg.jumele() or lg.crete != null)
	if not fine:
		return
	_relever()
	_geometrie()
	if c.etat != Calcul.OUVERTE:
		poser_d_un_coup(c.etat != Calcul.REMET)


func _relever() -> void:
	var p: PackedFloat64Array = PackedFloat64Array()
	for e in lg._vehicules:
		p.append(lg._t_de_s(float(e[1])))
	c.poser(p, (lg._tab_s.size() - 1) * 0.05)


func _geometrie() -> void:
	var type: String = String(donnees.get("type", "aucun"))
	var ou: Array = donnees.get("ou", [])
	var n: int = lg._vehicules.size()
	var nombre: int = int(donnees.get("nombre", 0))
	var cabine: bool = lg.famille.begins_with("cabine") or lg.tricable()
	var enc: Array = [1.4 if (lg._vehicules[0][0] as VehiculeRemontee)._bulle != null else 1.1, 0.5 * lg.places_vehicule() + 0.5]
	if cabine:
		for e in CABINES:
			if lg.places_vehicule() <= int(e[0]):
				enc = [e[1], e[2]]
				break
	c.garage = [0, 0]
	c.contour = [0, 0]
	for g in 2:
		var aval: bool = g == 0
		var l: float = lg.longueur_zone(aval)
		var x0: float = LigneRemontee.L_FREIN + 2.5
		var x1: float = l - LigneRemontee.L_FREIN - 2.5
		var t := func(x: float) -> float: return lg._t_de_s(lg.s_gare(aval, x))
		c.t_aig[g] = t.call(minf(LigneRemontee.L_FREIN + 6.0, lerpf(x0, x1, 0.3)))
		var duree: float = fposmod(t.call(x1) - t.call(x0), c.T)
		c.quai[g] = [fposmod(t.call(x0) + duree * 0.5, c.T), duree * 0.5]
		var ici: bool = ("aval" if aval else "amont") in ou
		var r: float = maxf(lg.voie * 0.5, 0.5)
		var courbe: float = float(enc[0]) * r / maxf(r - float(enc[1]) * 0.5, 0.35)
		var f: Array = []
		var x: float = x1 if cabine == false or type == "contour" else l * 0.5
		var x_min: float = x0 if type == "contour" else LigneRemontee.L_FREIN + 6.5
		while x >= x_min:
			f.append(t.call(x))
			x -= courbe if absf(x - l * 0.5) < PI * r * 0.5 else float(enc[0])
		if f.is_empty():
			f.append(t.call(l * 0.5))
		c.fente[g] = f
		if not ici:
			continue
		var part: int = ceili(float(nombre) / ou.size()) if nombre > 0 else 0
		if type == "contour":
			c.contour[g] = mini(f.size() - 1, part if part > 0 else 9999)
		elif type in ["accole", "souterrain", "mixte"]:
			# (part inconnue : la moitié des véhicules — ESTIMÉ)
			var tout: bool = type != "mixte" and String(donnees.get("part", "tout")) == "tout"
			c.garage[g] = 9999 if tout else (part if part > 0 else ceili(0.5 * n / ou.size()))


# --- ordres ----------------------------------------------------------------------------------------------
func fermer() -> void:
	if c.etat in [Calcul.OUVERTE, Calcul.REMET, Calcul.SORT_UN]:
		c.fermer()
		_voyages = 0
		for l in lignes():
			if l.etat == "arret" and not l.exploitation()._arret_panne:
				l.demarrer()              # (arrêtée à la main, avec du monde peut-être : elle se vide d'abord)
		_changer()


## Départ demandé (bouton, pupitre, autre joueur, ancienne version) : la ligne rouvre, ou sort une seule cabine.
func ordre_demarrer(une: bool) -> void:
	if une and c.etat == Calcul.ARRETEE:
		c.sortir_un()
	elif not une:
		c.rallumer()
	_changer()


func allumer(une: bool = false) -> void:
	for l in lignes():
		var ex: ExploitationRemontee = l.exploitation()
		var auto: bool = ex.mode == "auto"
		if l.vaetvient() and auto:
			# (au poste, le départ est refusé portes ouvertes : en automatique, le va-et-vient les ferme lui-même)
			if LigneRemontee.sur_geste.is_valid():
				LigneRemontee.sur_geste.call(l, "", null)
			if ex.refus_depart() == "":
				l.demarrer()
				ordre_demarrer(une)
			continue
		ex.commande("demarrer", "une" if une else null)
		if auto:
			ex._regler_mode("auto")


## Portillons, tableaux et tirage des passagers : l'état « fermée » est le même que celui du plan des pistes.
func _changer() -> void:
	var ferme: bool = c.etat in [Calcul.SE_VIDE, Calcul.RANGE, Calcul.ARRETEE, Calcul.SORT_UN]
	for l in lignes():
		var cle: String = l.nom_ligne.to_lower()
		if ferme and not OccupationRemontees.fermees.has(cle):
			OccupationRemontees.fermees[cle] = true
			_dit["cle_" + cle] = true
		elif not ferme and _dit.has("cle_" + cle):
			OccupationRemontees.fermees.erase(cle)
			_dit.erase("cle_" + cle)


## Embarquement refusé pendant que la ligne se vide et se range ; pique au portillon.
func refuse(p: Vector3) -> bool:
	if not (c.etat in [Calcul.SE_VIDE, Calcul.RANGE]):
		return false
	for aval in ([] if lg.vaetvient() else [true, false]):
		if p.distance_to(lg.global_transform * lg.point_embarquement(aval)) < 5.0:
			if _a_bord().is_empty():
				_une_fois("ratee", "RANG_DERNIERE_MONTEE_RATEE", 60.0)
	return true


# --- marche ----------------------------------------------------------------------------------------------
## À la fin de chaque pas de la ligne (LigneRemontee._process_corps) ; les lignes simples, par rangement_station.gd.
func avancer(delta: float, simple: bool = false) -> void:
	if delta <= 0.0 or fine == simple:
		return
	if c.etat == Calcul.OUVERTE:
		return
	var etat0: int = c.etat
	var miroir: bool = lg.exploitation().miroir
	if fine and c.ranges() == 0 and c._tenir.is_empty() and c.etat != Calcul.ARRETEE:
		for k in c.dents.size():              # (tout est sur le câble : la ligne donne les places exactes)
			c.dents[k] = lg._t_de_s(float(lg._vehicules[c.sur_dent[k]][1])) - lg.regime() * delta
	var bord: Array = _a_bord()
	_t_monde -= delta
	if _t_monde <= 0.0 or not bord.is_empty():
		_t_monde = 1.0 if fine else 0.0
		_monde = _quelqu_un(bord)
	var v: float = maxf(lg.vitesse_reelle, 0.0)
	var frein: float = v * v / (2.0 * maxf(lg.a_arret(), 0.05) * maxf(lg.vitesse, 0.1)) if fine else 0.0
	if not miroir and c.etat == Calcul.ARRETEE and lg.etat == "marche":
		c.rallumer()                          # (remise en marche au poste, ou par une version sans rangement)
	# (réseau : un autre joueur mène la ligne, les changements d'état viennent de lui — recevoir)
	# (va-et-vient : regime() y vaut toujours 1)
	if c.avancer(maxf(lg.regime(), 0.0) * delta if fine else v * delta, delta, frein, _monde or miroir, bord, miroir or _joueur_pres()):
		for l in lignes():
			l.arreter()
			l.exploitation()._arret_panne = false
			if l.vaetvient() and l.etat == "arret_normal":
				l.etat = "arret"                 # (déjà immobile à quai)
	if fine:
		_poser()
	if c.etat != etat0:
		_changer()
	_prevenir(bord, delta)


func _poser() -> void:
	for ev in c.evts:
		if String(ev[0]) in ["part", "ressort"]:
			lg._vehicules[ev[1]][1] = lg._s_de_t(c.place(ev[1]))
		elif String(ev[0]) == "range":
			lg._vehicules[ev[1]][1] = lg._s_de_t(c.t_aig[0 if ev[1] in c.au_garage[0] else 1])
			_maj_masque()
			_cacher_net(ev[1])
	for f in c.files:
		for i in f:
			lg._vehicules[i][1] = lg._s_de_t(c.place(i))
	_maj_masque()


## Caché tout de suite, sans attendre la prochaine étape de la ligne (version allégée : ses instances sont posées en lot
## à l'étape suivante).
func _cacher_net(i: int) -> void:
	if lg._lod_mm.size() != 2:
		cacher(i)


## Le module C++ avance et montre tous les véhicules : tant que certains sont tenus, la ligne passe par GDScript.
func masque() -> bool:
	return _masque


func _maj_masque() -> void:
	var m: bool = fine and (c.ranges() > 0 or not c._tenir.is_empty())
	if m == _masque:
		return
	_masque = m
	if lg._noyau == null:
		return
	if m:
		if not lg._rids_loin.is_empty():
			lg._noyau.set_lointains(lg._rids_loin, lg._rels_loin, LigneRemontee.LOINTAINS_DES, lg._vehicules_jusqua)
			for rid in lg._rids_loin:
				RenderingServer.multimesh_set_visible_instances(rid, 0)
		lg._caches_loin.clear()
	else:
		lg._noyau_vehicules(lg._noyau)


func tient(i: int) -> bool:
	return _masque and c.tenu(i)


func cache(i: int) -> bool:
	return _masque and c.cache(i)


## Véhicule au garage : ni dessiné, ni solide, hors de portée. Rend vrai si les instances allégées ont changé.
func cacher(i: int) -> bool:
	(lg._vehicules[i][0] as Node3D).position = Vector3(0.0, -2000.0, 0.0)
	if i < lg._corps.size():
		lg._corps_actif(i, false)
	if lg._lod_mm.size() == 2:
		return lg._lod_niveau(i, 3, 0.0)
	lg._cacher_loin(i, true)
	return false


func part_en_ligne() -> float:
	return float(c.en_ligne()) / maxf(c.nombre(), 1.0) if _masque else 1.0


## Places décalées d'un coup par le réseau (LigneRemontee.decaler_phase).
func decaler(dt: float) -> void:
	for k in c.dents.size():
		c.dents[k] = fposmod(c.dents[k] + dt, c.T)
		if c.sur_dent[k] >= 0:
			lg._vehicules[c.sur_dent[k]][1] = lg._s_de_t(c.dents[k])


# --- qui est là ------------------------------------------------------------------------------------------
## Véhicule de cette ligne où se trouve notre joueur : [i] ou [].
func _a_bord() -> Array:
	var r: RemonteesDomaine = rd()
	if r == null:
		return []
	var v: Array = r.vehicule_du_skieur()
	return [int(v[1])] if not v.is_empty() and v[0] in lignes() and int(v[1]) >= 0 else []


func _quelqu_un(bord: Array) -> bool:
	var r: RemonteesDomaine = rd()
	if r != null and not bord.is_empty():
		var l0: LigneRemontee = r.vehicule_du_skieur()[0]
		var gare: bool = l0.zone_vehicule(bord[0]) != "ligne"
		# (assis en gare : il part, sauf s'il est déjà tenu à quai ou resté dans la cabine à l'arrivée)
		if not gare or not r.a_bord.is_empty() and not (l0 == lg and tient(bord[0])):
			return true
	if RemonteesDomaine.autres_joueurs.is_valid():
		for j in RemonteesDomaine.autres_joueurs.call():
			for l in lignes():
				if String(j[1]) == String(l.name):
					return true
	if lg.vaetvient() or lg.navette():
		# (à quai après un voyage entier sans embarquement : les cabines sont vides)
		var a_quai: bool = LigneRemontee.FunitelMarche.a_quai(lg) if lg.navette() else String(lg.get("_phase")) == "quai"
		if a_quai and not _quai_vu:
			_voyages += 1
		_quai_vu = a_quai
		return not (a_quai and _voyages >= 2)
	for l in lignes():
		if r != null and l.pret:
			for i in l._vehicules.size():
				if (l._au_magasin.is_empty() or l._au_magasin[i] < 0.0) and not (l == lg and tient(i)) \
						and l.zone_vehicule(i) == "ligne" and l.passagers(i, r._brin_montant(l, i)) > 0:
					return true
	return lg.pulsee() and lg._pulse_attente <= 0.0


func _joueur_pres() -> bool:
	var r: RemonteesDomaine = rd()
	if r == null:
		return false
	var pts: Array = []
	if r.skieur != null and r.skieur.actif:
		pts.append(r.skieur.global_position)
	if RemonteesDomaine.autres_joueurs.is_valid():
		for j in RemonteesDomaine.autres_joueurs.call():
			pts.append(j[0])
	for p in pts:
		for l in lignes():
			if r._pres_des_gares(l, p, 40.0):
				return true
	return not _a_bord().is_empty()


# --- messages --------------------------------------------------------------------------------------------
func _dire(fr: String, en: String) -> void:
	var t: String = lg.exploitation()._tr([fr, en])
	lg.exploitation()._evt("info", t)
	if rd() != null and _joueur_pres():
		rd().message.emit(t + " — " + lg.nom_ligne)


func _une_fois(cle: String, evt: String, repos: float) -> void:
	var t: float = Time.get_ticks_msec() * 0.001
	if t - float(_dit.get(cle, -1e9)) < repos or rd() == null:
		return
	_dit[cle] = t
	rd()._piquer(evt, lg)


func _prevenir(bord: Array, delta: float) -> void:
	for ev in c.evts:
		match String(ev[0]):
			"derniere_montee":
				_dire("Dernière montée", "Last ride")
			"se_vide":
				_dire("Fermée : la remontée se vide", "Closed: the lift is emptying")
			"arretee":
				_dire("Remontée arrêtée", "Lift stopped")
			"ouverte":
				_dire("Remontée ouverte", "Lift open")
	var dedans: bool = not bord.is_empty() and lg.zone_vehicule(bord[0]) != "ligne"
	if c.etat == Calcul.SORT_UN and not bord.is_empty():
		var vent: bool = lg.exploitation().a_panne("vent_fort") or lg.exploitation().a_panne("tempete")
		_une_fois("nuit", "RANG_SIEGE_SORTI_EN_PLEINE_TEMPETE" if vent and not lg.famille.begins_with("cabine")
			else "RANG_CABINE_UNIQUE_LA_NUIT", 600.0)
	if not dedans or not (c.etat in [Calcul.RANGE, Calcul.ARRETEE]):
		_t_bord = 0.0
		return
	if _t_bord == 0.0:
		_dire("Terminus : la remontée ferme, descendez", "End of the line: the lift is closing, please get off")
	_t_bord += delta
	if _t_bord > T_REFUS:
		_une_fois("refus", "RANG_TASSE_DANS_LE_CONTOUR" if c.range_au_contour() and c.etat == Calcul.ARRETEE
			else "RANG_REFUS_DE_DESCENDRE", 300.0)


## Rallumée la nuit et oubliée : une pique, pas d'arrêt.
func surveiller_oubli(delta: float) -> void:
	_t_seule = 0.0 if _joueur_pres() else _t_seule + delta
	if _t_seule > T_OUBLI:
		_t_seule = -1e9
		if rd() != null:
			rd().pique.emit("RANG_REMONTEE_OUBLIEE_ALLUMEE", lg)


# --- d'un coup, loin du joueur ---------------------------------------------------------------------------
func poser_d_un_coup(ferme: bool) -> void:
	c.poser_final(ferme)
	for l in lignes():
		l.sonnerie_t = -1.0
		l.etat = "arret" if ferme else "marche"
		l.vitesse_reelle = 0.0 if ferme else l.vitesse * LigneRemontee.CRANS[l.cran]
	_appliquer_places()
	_changer()


func _appliquer_places() -> void:
	if not fine or not lg.pret:
		return
	for i in lg._vehicules.size():
		lg._vehicules[i][1] = lg._s_de_t(c.t_aig[0 if i in c.au_garage[0] else 1] if c.cache(i) else c.place(i))
	_masque = not (c.ranges() > 0)            # (bascule refaite dans tous les cas)
	_maj_masque()
	for i in lg._vehicules.size():
		if c.cache(i):
			_cacher_net(i)


# --- réseau ----------------------------------------------------------------------------------------------
## Huit nombres au plus (relais) : [état, files aval × 1000 + amont, première dent (s), suites deux par deux × 300].
func etat_reseau() -> Array:
	var x: Array = [float(c.etat)]
	if not fine:
		return x
	var s: Array = c.suites()
	if s.size() > 11 or c.nombre() > 299:
		return x
	x.append(float((c.files[0] as Array).size() * 1000 + (c.files[1] as Array).size()))
	x.append(snappedf(float(s[0]), 0.001))
	for j in range(1, s.size(), 2):
		x.append(float(int(s[j]) * 300 + (int(s[j + 1]) if j + 1 < s.size() else 0)))
	return x


func recevoir(x: Array, regime: float, age: float) -> void:
	if x.is_empty():
		return
	preparer()
	var e: int = clampi(int(x[0]), 0, Calcul.REMET)
	var change: bool = e != c.etat
	if change:
		c.aller(e)
	if fine and x.size() >= 4 and _a_bord().is_empty():
		var s: Array = [float(x[2]) + regime * age]
		var pris: int = 0
		for j in range(3, x.size()):
			s.append(int(x[j]) / 300)
			s.append(int(x[j]) % 300)
			pris += int(x[j]) / 300
		var ecart: int = absi(pris - c.en_ligne())
		if ecart > (0 if e == Calcul.ARRETEE and lg.vitesse_reelle <= 0.0 else 2):
			if c.reprendre(e, s, [int(x[1]) / 1000, int(x[1]) % 1000]):
				_appliquer_places()
	if change:
		_changer()
