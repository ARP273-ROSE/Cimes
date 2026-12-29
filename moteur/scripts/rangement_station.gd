extends Node
## Fermeture de la station entière, remise en route la nuit (docs/FERMETURE_STATION.md). Enfant de RemonteesDomaine, posé
## seulement si l'option est mise (`--rangement`, ou `autorise` avant la construction) : sans elle, rien ne change.
## Commandes : fermer_station(), rallumer_tout(), fermer(lg), rallumer(lg), sortir_une(lg). Seul l'hôte d'un salon ferme ;
## chacun peut rallumer. Une ligne près du joueur se range en durée réelle ; loin de tous, elle prend d'un coup son
## état final. Les trains suivent leur horaire.

const Ligne = preload("res://scripts/rangement_ligne.gd")
const Calcul = preload("res://scripts/rangement_calcul.gd")
const PERIODE: float = 0.25
const PORTEE_LIEN: float = 800.0         # m : une ligne en dessert une autre quand son arrivée est à moins de cela — ESTIMÉ
const SUITE: String = "_rg"              # entrée réseau d'une ligne (40 signes au plus avec son nom : relais)
const NOM_STATION: String = "station_rangement"

static var autorise: bool = "--rangement" in OS.get_cmdline_user_args()
static var actif: Node = null
static var fermeture_auto: bool = false  # réglage du joueur : ferme à l'heure de fermeture, rouvre à l'ouverture
const REGLAGE: String = "user://rangement.cfg"
static var _essai: Dictionary = {}       # --rangements=FICHIER.json (rangement_vehicules.json)

var domaine: RemonteesDomaine = null
var fermee: bool = false                 # vœu du salon : station fermée
var seq: int = 0                         # numéro du vœu : le plus grand l'emporte
var _t: float = 0.0
var _h: float = -1.0
var _a_fermer: Array = []
var _t_main: Dictionary = {}


static func poser(rd: RemonteesDomaine) -> void:
	if autorise and actif == null:
		var n: Node = load("res://scripts/rangement_station.gd").new()
		n.name = "RangementStation"
		n.domaine = rd
		rd.add_child(n)


static func choisir_auto(oui: bool) -> void:
	fermeture_auto = oui
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("rangement", "fermeture_auto", oui)
	cf.save(REGLAGE)


func _enter_tree() -> void:
	actif = self
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(REGLAGE) == OK:
		fermeture_auto = cf.get_value("rangement", "fermeture_auto", false) == true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rangements="):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(a.trim_prefix("--rangements=")))
			for st in (d as Dictionary).get("lignes", {}) if d is Dictionary else {}:
				_essai.merge(d["lignes"][st])


func _exit_tree() -> void:
	if actif == self:
		actif = null


func de(lg: LigneRemontee) -> Ligne:
	if lg.rangement == null:
		var ch: Array = lg.chaine() if lg.jumele() else [lg]
		var r: Ligne = Ligne.new(ch[0], _essai)
		for l in ch:
			l.rangement = r
	return lg.rangement


func toutes() -> Array:
	var out: Array = []
	for e in domaine.lignes:
		var r: Ligne = de(e[0])
		if not r in out:
			out.append(r)
	return out


func _hote() -> bool:
	var r: ReseauClient = _reseau()
	return r == null or not r.connecte or r.hote_id == r.mon_id


func _reseau() -> ReseauClient:
	var m: Node = get_tree().current_scene if is_inside_tree() else null
	if m == null or m.get("reseau") == null:
		m = domaine.get_parent()
	return m.get("reseau") as ReseauClient if m != null else null


# --- commandes -------------------------------------------------------------------------------------------
func fermer_station() -> bool:
	if not _hote():
		return false
	_voeu(true, seq + 1)
	return true


func rallumer_tout() -> void:
	_voeu(false, seq + 1)
	if domaine.skieur != null and domaine.skieur.actif and not OccupationRemontees.embarque(null):
		var lg: LigneRemontee = domaine.ligne_courante(domaine.skieur.global_position)
		if lg != null:
			domaine.pique.emit("RANG_STATION_RALLUMEE_POUR_UN_SEUL", lg)


func fermer(lg: LigneRemontee) -> bool:
	if not _hote():
		return false
	if LigneRemontee.sur_geste.is_valid():
		for l in de(lg).lignes():
			LigneRemontee.sur_geste.call(l, "", null)       # (la main sur la ligne : son état fera foi)
	de(lg).fermer()
	return true


func rallumer(lg: LigneRemontee) -> void:
	_a_fermer.erase(de(lg))
	de(lg).allumer()


func sortir_une(lg: LigneRemontee) -> void:
	de(lg).allumer(true)


func _voeu(f: bool, n: int) -> void:
	fermee = f
	seq = n
	_a_fermer = toutes() if f else []
	if not f:
		for r in toutes():
			if not r.ouverte():
				r.ordre_demarrer(false)
				for l in r.lignes():
					if not l.exploitation().miroir and l.exploitation().refus_depart() == "":
						l.demarrer()


# --- suite -----------------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	_t += delta
	if _t < PERIODE or domaine == null or not domaine.pret:
		return
	var dt: float = _t
	_t = 0.0
	_horaire()
	_ordre()
	for r in toutes():
		r.preparer()
		if r.ouverte():
			if not OccupationRemontees.embarque(null) and _visible(r) and r.lg.etat == "marche" and seq > 0:
				r.surveiller_oubli(dt)
			continue
		if _visible(r):
			r.avancer(dt, true)
		elif not _autre_pres(r):
			if r.etat() in [Calcul.DERNIERE, Calcul.SE_VIDE, Calcul.RANGE, Calcul.SORT_UN]:
				r.poser_d_un_coup(true)
			elif r.etat() == Calcul.REMET:
				r.poser_d_un_coup(false)


func _visible(r: Ligne) -> bool:
	return r.lignes().any(func(l: LigneRemontee) -> bool: return l.pret and l.is_processing())


## Un autre joueur du salon est sur la ligne ou assez près pour la voir : elle n'est pas rangée d'un coup.
func _autre_pres(r: Ligne) -> bool:
	if not RemonteesDomaine.autres_joueurs.is_valid():
		return false
	for j in RemonteesDomaine.autres_joueurs.call():
		for l in r.lignes():
			if String(j[1]) == String(l.name) or domaine._distance_ligne(l, j[0]) < domaine.VEHICULES_JUSQUA:
				return true
	return false


func _horaire() -> void:
	var h: float = OccupationRemontees.heure()
	var h0: float = _h
	_h = h
	if h0 < 0.0 or not fermeture_auto or not _hote() or absf(h - h0) > 1.0:
		return
	if h0 <= OccupationRemontees.FERMETURE and h > OccupationRemontees.FERMETURE:
		fermer_station()
	elif h0 < OccupationRemontees.OUVERTURE and h >= OccupationRemontees.OUVERTURE and fermee:
		_voeu(false, seq + 1)


func _haut(r: Ligne) -> Vector3:
	var l: LigneRemontee = r.lignes()[-1]
	return l.global_transform * Vector3(0.0, l.terrain(l.longueur_h()), -l.longueur_h())


func _bas(r: Ligne) -> Vector3:
	var l: LigneRemontee = r.lignes()[0]
	return l.global_transform * Vector3(0.0, l.terrain(0.0), 0.0)


## Du haut vers le bas : une ligne ferme quand celles qui partent de son arrivée et montent plus haut sont vides.
func _ordre() -> void:
	if _a_fermer.is_empty():
		return
	for r in _a_fermer.duplicate():
		var p: Vector3 = _haut(r)
		var attend: bool = false
		for q in _a_fermer:
			if q != r and _haut(q).y > p.y and Vector2(_bas(q).x - p.x, _bas(q).z - p.z).length() < PORTEE_LIEN:
				attend = true
				break
		if attend:
			continue
		if r.ouverte() or r.etat() == Calcul.REMET:
			if r.lg.exploitation().miroir:
				_prendre_la_main(r.lg)      # (menée par une version sans rangement : elle n'enverra jamais d'état)
			else:
				r.fermer()
		elif r.etat() in [Calcul.RANGE, Calcul.ARRETEE]:
			_a_fermer.erase(r)


func _prendre_la_main(lg: LigneRemontee) -> void:
	var t: float = Time.get_ticks_msec() * 0.001
	if not _hote() or t - float(_t_main.get(lg.name, t - 5.0)) < 10.0:
		_t_main[lg.name] = _t_main.get(lg.name, t)
		return
	_t_main[lg.name] = t
	if LigneRemontee.sur_geste.is_valid():
		for l in de(lg).lignes():
			LigneRemontee.sur_geste.call(l, "", null)


# --- réseau (ReseauClient) : entrées à part, que les versions d'avant ignorent -----------------------------
static func entree_station() -> Array:
	if actif == null or actif.seq == 0:
		return []
	return [NOM_STATION, 0.0, 0.0, 0.0, 0, 0, 0.0, [1.0 if actif.fermee else 0.0, float(actif.seq)]]


static func entree_ligne(lg: LigneRemontee) -> Array:
	if actif == null or lg.rangement == null or lg.rangement.lg != lg or String(lg.name).length() + SUITE.length() > 40:
		return []
	var r: Ligne = lg.rangement
	if r.ouverte() and not r.publie:
		return []
	r.publie = true
	return [String(lg.name) + SUITE, 0.0, 0.0, clampf(lg.regime(), 0.0, 1.5), 0, 0, 0.0, r.etat_reseau()]


## Entrée reçue : vrai si elle était pour nous.
static func recevoir(e: Array, hote: bool, age: float, pilote: Callable) -> bool:
	var n: String = String(e[0])
	var x: Array = e[7]
	if n == NOM_STATION:
		if actif != null and x.size() >= 2 and int(x[1]) > actif.seq and (hote or float(x[0]) < 0.5):
			actif._voeu(float(x[0]) > 0.5, int(x[1]))
		return true
	if not n.ends_with(SUITE):
		return false
	var nl: String = n.trim_suffix(SUITE)
	if actif != null and pilote.call(nl):
		var lg: LigneRemontee = actif.domaine._ligne_nommee(nl)
		if lg != null:
			actif.de(lg).recevoir(x, float(e[3]), age)
	return true
