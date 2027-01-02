## Météo du domaine (29/11/2026, demande d'un utilisateur : « affiche en permanence l'heure réelle, l'heure du jeu et la
## météo réelle, et simule tout avec, avec l'option d'un grand beau temps, d'un jour de neige et de la météo réelle »).
## Trois modes, gardés dans user://meteo.cfg (et --meteo=reelle|beau|neige en ligne de commande) :
##   - « reelle » : les conditions du moment à Tignes (2 100 m), relevées toutes les 15 min auprès d'Open-Meteo
##     (service libre, sans clé ; la requête ne porte que les coordonnées du domaine) ; hors ligne : grand beau ;
##   - « beau »   : grand beau, ciel bleu, vent faible ;
##   - « neige »  : jour de neige, ciel couvert, visibilité réduite, flocons, vent soutenu à rafales.
## Ce qui en dépend : le vent des remontées (LigneRemontee.vent_monde : balancement des véhicules et souffle à bord),
## le ciel, le soleil et le brouillard (Main._maj_jour : Meteo.modifier_etat ; Main : visibilite), les flocons autour de la caméra
## (MeteoNeige), et le bandeau permanent du HUD (Meteo.bandeau).
## Bancs sans écran : vent d'avant (6 m/s de nord-ouest à rafales, sans hasard) et aucun effet visuel, sauf --meteo.
class_name Meteo
extends Node

const FICHIER: String = "user://meteo.cfg"
## Bulletin au point météo de la station (DonneesStation, table LIEU) ; "" si la station n'en donne pas.
const SERVICE: String = "https://api.open-meteo.com/v1/forecast"
const DEMANDE: String = "&current=temperature_2m,weather_code,cloud_cover,wind_speed_10m,wind_direction_10m,wind_gusts_10m,precipitation,snowfall,visibility,relative_humidity_2m,lightning_potential" \
	+ "&wind_speed_unit=ms&timezone="


## Points relevés : [[latitude, longitude, altitude]…] — le point de la station, puis la gare la plus haute et la plus
## basse de ses remontées (demande d'utilisateur du 25/12/2026 : « tu récupères les valeurs sur les sommets aussi ? » ;
## avant, un seul point, et la température des sommets n'était que déduite du gradient). Une gare à moins de
## ECART_POINTS m d'altitude d'un point déjà pris n'en fait pas un de plus.
const ECART_POINTS: float = 150.0


## Beaucoup de points (demande d'utilisateur du 01/01/2027 : « sommets, versants, vallées, tout ») : le point de la station, puis ceux
## de ses remontées — gares et milieux de ligne, donc fonds, versants de toutes les expositions, cols et sommets — pris un à un, chaque
## fois le plus éloigné de ceux qu'on a déjà (1 km à plat compte comme ECART_POINTS m de dénivelé), jusqu'à N_POINTS ou jusqu'à ce que
## plus aucun n'apporte rien (moins d'une de ces unités).
const N_POINTS: int = 16
static var _points: Array = []
static var _points_de: String = ""


static func points() -> Array:
	var lieu: Dictionary = DonneesStation.table("LIEU")
	if not lieu.has("meteo_latitude"):          # (moteur sans station : aucun point à demander)
		return []
	var cle: String = "%s %s %d" % [lieu["meteo_latitude"], lieu["meteo_longitude"], RemonteesDonnees.LIGNES.size()]
	if cle == _points_de:
		return _points
	var out: Array = [[float(lieu["meteo_latitude"]), float(lieu["meteo_longitude"]), float(lieu["meteo_altitude"])]]
	var cand: Array = []
	for D in RemonteesDonnees.LIGNES:
		var pr: Array = D.get("profil", [])
		if pr.is_empty():
			continue
		var y0: float = float(D["altitude_aval"])
		var lt: float = maxf(float(pr[pr.size() - 1][0]), 1.0)
		for k in [0, pr.size() / 2, pr.size() - 1]:
			var u: float = float(pr[k][0]) / lt
			cand.append([lerpf(float(D["aval"][0]), float(D["amont"][0]), u), lerpf(float(D["aval"][1]), float(D["amont"][1]), u), y0 + float(pr[k][1])])
	var kx: float = 111.32 * cos(deg_to_rad(float(out[0][0])))
	var ecart: Callable = func(a: Array, b: Array) -> float:
		return Vector3((float(a[1]) - float(b[1])) * kx, (float(a[0]) - float(b[0])) * 111.32, (float(a[2]) - float(b[2])) / ECART_POINTS).length()
	var plus_pres: PackedFloat32Array = PackedFloat32Array()
	for c in cand:
		plus_pres.append(ecart.call(c, out[0]))
	while out.size() < N_POINTS:
		var m: int = -1
		for k2 in cand.size():
			if m < 0 or plus_pres[k2] > plus_pres[m]:
				m = k2
		if m < 0 or plus_pres[m] < 1.0:
			break
		out.append(cand[m])
		for k3 in cand.size():
			plus_pres[k3] = minf(plus_pres[k3], ecart.call(cand[k3], cand[m]))
	_points = out
	_points_de = cle
	return out


static func url() -> String:
	var pts: Array = points()
	if pts.is_empty():
		return ""
	var la: PackedStringArray = PackedStringArray()
	var lo: PackedStringArray = PackedStringArray()
	var al: PackedStringArray = PackedStringArray()
	for p in pts:
		la.append(String.num(float(p[0]), 4))
		lo.append(String.num(float(p[1]), 4))
		al.append(String.num(float(p[2]), 0))
	return "%s?latitude=%s&longitude=%s&elevation=%s%s%s" % [SERVICE, ",".join(la), ",".join(lo), ",".join(al), DEMANDE,
		String(DonneesStation.table("LIEU")["fuseau"]).uri_encode()]

const PERIODE_S: float = 900.0
## Taille au-delà de laquelle la réponse du service météo est refusée (octets).
const REPONSE_MAX: int = 65536
## Densité du brouillard × visibilité : 1 % de contraste à la visibilité (e^-4,6)
const DENSITE_VIS: float = 4.6
## Visibilité par temps clair (m, ESTIMÉ) : l'air sec d'hiver en montagne porte à plus de 100 km ; le service météo
## plafonne sa valeur vers 24 km. À 60 km, la moitié du contraste était perdue à 9 km (essai à l'écran du 09/12/2026,
## Aiguilles Rouges vues des Grands Montets dans une brume blanche) ; à 120 km il en reste les trois quarts.
const VIS_CLAIR: float = 120000.0
const MODES: Array = ["reelle", "beau", "neige", "reglee"]
const LIBELLES: Dictionary = {"reelle": "MÉTÉO RÉELLE", "beau": "GRAND BEAU", "neige": "JOUR DE NEIGE", "reglee": "RÉGLÉE…"}

static var mode: String = "reelle"
## Météo réglée à la main (PanneauMeteo, demande d'utilisateur du 01/01/2027) : température au point météo de la station (°C), vent et
## rafales (m/s), d'où il vient (°), nuages (%), nature et intensité (mm/h d'eau) de ce qui tombe, visibilité (rang dans VISIBILITES),
## orage (0 à 4). Bornes : [mini, maxi, pas] ; tout est ramené à ces pas, si bien qu'un seul nombre la transmet en réseau (code_reglee).
const NATURES: Array = ["auto", "neige", "pluie", "gresil"]
const VISIBILITES: Array = [50, 100, 200, 400, 800, 1500, 3000, 6000, 12000, 20000, 40000, 120000]
const BORNES: Dictionary = {"temp": [-30.0, 30.0, 1.0], "vent": [0.0, 50.0, 1.0], "rafales": [0.0, 63.0, 1.0], "dir": [0.0, 345.0, 15.0],
	"nuages": [0.0, 100.0, 10.0], "nature": [0.0, 3.0, 1.0], "intensite": [0.0, 40.0, 1.0], "vis": [0.0, 11.0, 1.0], "orage": [0.0, 4.0, 1.0]}
static var reglage: Dictionary = {"temp": -4.0, "vent": 4.0, "rafales": 8.0, "dir": 300.0, "nuages": 60.0, "nature": 0.0, "intensite": 0.0,
	"vis": 11.0, "orage": 0.0}


static func regler(nom: String, v: float) -> void:
	_init_une_fois()
	if not BORNES.has(nom) or not is_finite(v):
		return
	var b: Array = BORNES[nom]
	reglage[nom] = clampf(snappedf(v, b[2]), b[0], b[1])
	if nom == "vent":
		reglage["rafales"] = maxf(reglage["rafales"], reglage["vent"])
	elif nom == "rafales":
		reglage["vent"] = minf(reglage["vent"], reglage["rafales"])
	elif nom in ["intensite", "orage"] and v > 0.0:
		reglage["nuages"] = maxf(reglage["nuages"], 90.0)      # (rien ne tombe d'un ciel bleu)
	mode = "reglee"
	_enregistrer()
	_calculer()


## Mode et réglages en un nombre (mode + 4 × réglages) et retour ; les anciennes versions du jeu n'y lisent que le mode.
static func code_monde() -> float:
	var n: int = maxi(MODES.find(mode), 0)
	if mode != "reglee":
		return float(n)
	var c: int = 0
	for nom in BORNES:
		var b: Array = BORNES[nom]
		c = c * (roundi((float(b[1]) - float(b[0])) / float(b[2])) + 1) + roundi((float(reglage[nom]) - float(b[0])) / float(b[2]))
	return float(n + 4 * c)


static func prendre_code(x: float) -> void:
	_init_une_fois()
	if not is_finite(x) or x < 0.0 or x > 9.0e15:
		return
	var n: int = int(x)
	var m: String = MODES[n % 4]
	if m == "reglee":
		var c: int = n / 4
		var noms: Array = BORNES.keys()
		noms.reverse()
		for nom in noms:
			var b: Array = BORNES[nom]
			var k: int = roundi((float(b[1]) - float(b[0])) / float(b[2])) + 1
			reglage[nom] = float(b[0]) + float(c % k) * float(b[2])
			c /= k
	mode = m
	_calculer()
static var actif: bool = true                   # faux : bancs sans écran (vent d'avant, pas d'effets)
## « Ignorer le vent » (demande d'utilisateur du 27/12/2026 : en météo réelle, la tempête arrêtait toutes les remontées
## et il restait bloqué) : les remontées ne sont plus ni ralenties (« vent_fort ») ni arrêtées (« tempete ») par le vent,
## relevé ou tiré au hasard (ExploitationRemontee, PannesRemontees.au_hasard). Rien d'autre ne change : le vent souffle
## toujours, balance les véhicules, pousse le skieur et les flocons, s'entend. Gardé dans user://meteo.cfg ; faux par
## défaut. Réseau : réglage local, jamais transmis — les pannes d'une ligne sont celles du joueur qui la pilote
## (ExploitationRemontee.miroir), donc c'est SON réglage qui vaut pour cette ligne, chez tous.
static var ignorer_vent: bool = false
## Conditions du moment : température (°C), vent moyen et rafales (m/s), direction d'où il vient (°), nuages (0..1),
## neige (cm/h), visibilité (m), code WMO, humidité relative « hr » (%, enneigement de culture : température humide ;
## grand beau 55 %, jour de neige 95 % : ESTIMÉ), source (« réelle hh:mm », « grand beau », …)
static var cond: Dictionary = {}
static var _reel: Dictionary = {}               # dernier relevé réel (vide : jamais reçu)
static var _charge: bool = false
## Vent imposé pour les essais : --vent=<m/s>[,<cap d'où il vient, 270 par défaut>[,<rafales, 1,4 × le vent>]]
static var vent_force: Array = []

var _http: HTTPRequest = null
var _t: float = 0.0


static func _init_une_fois() -> void:
	if _charge:
		return
	_charge = true
	table_rafales()              # (avant les fils de construction des lignes, qui la donnent au noyau)
	var c: ConfigFile = ConfigFile.new()
	if c.load(FICHIER) == OK:
		var m: String = String(c.get_value("meteo", "mode", "reelle"))
		if m in MODES:
			mode = m
		ignorer_vent = bool(c.get_value("meteo", "ignorer_vent", false))
		for nom in BORNES:
			var vr: Variant = c.get_value("meteo", "reglee_" + nom, reglage[nom])
			if (vr is float or vr is int) and is_finite(float(vr)):
				reglage[nom] = clampf(snappedf(float(vr), BORNES[nom][2]), BORNES[nom][0], BORNES[nom][1])
	var force: bool = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--meteo="):
			var m2: String = a.substr(8)
			if m2 in MODES:
				mode = m2
				force = true
		elif a.begins_with("--meteo-reglee="):          # (essais : temp=2,intensite=8,orage=3…)
			for e in a.substr(15).split(","):
				var nr: String = e.get_slice("=", 0)
				if BORNES.has(nr):
					reglage[nr] = clampf(e.get_slice("=", 1).to_float(), BORNES[nr][0], BORNES[nr][1])
			mode = "reglee"
			force = true
		elif a == "--ignorer-vent":
			ignorer_vent = true
		elif a.begins_with("--vent="):
			var vf: PackedStringArray = a.substr(7).split(",")
			vent_force = [maxf(vf[0].to_float(), 0.0), vf[1].to_float() if vf.size() > 1 else 270.0,
				maxf(vf[2].to_float(), 0.0) if vf.size() > 2 else maxf(vf[0].to_float(), 0.0) * 1.4]
	if DisplayServer.get_name() == "headless" and not force:
		actif = false
	_calculer()


static func choisir(m: String) -> void:
	_init_une_fois()
	if not m in MODES:
		return
	mode = m
	_enregistrer()
	_calculer()


static func _enregistrer() -> void:
	var c: ConfigFile = ConfigFile.new()
	c.set_value("meteo", "mode", mode)
	c.set_value("meteo", "ignorer_vent", ignorer_vent)
	for nom in BORNES:
		c.set_value("meteo", "reglee_" + nom, reglage[nom])
	c.save(FICHIER)


static func choisir_ignorer_vent(oui: bool) -> void:
	_init_une_fois()
	ignorer_vent = oui
	_enregistrer()


## Mode pris sans l'enregistrer (réseau : celui de l'hôte).
static func prendre(m: String) -> void:
	_init_une_fois()
	if m in MODES:
		mode = m
		_calculer()


static func _calculer(doux: bool = false) -> void:
	_pose_profil = Vector3.INF if not doux else _pose_profil          # (choix du joueur : tout de suite ; nouveau bulletin : en douceur)
	if mode == "reglee":
		cond = {"temp": reglage["temp"], "vent": reglage["vent"], "rafales": maxf(reglage["rafales"], reglage["vent"]), "dir": reglage["dir"],
			"nuages": float(reglage["nuages"]) / 100.0, "precip": reglage["intensite"], "nature": NATURES[int(reglage["nature"])],
			"visibilite": minf(float(VISIBILITES[int(reglage["vis"])]), _vis_sous(reglage["intensite"])), "orage": float(reglage["orage"]) / 4.0,
			"hr": clampf(45.0 + 0.45 * float(reglage["nuages"]) + (10.0 if reglage["intensite"] > 0.0 else 0.0), 1.0, 97.0), "source": "réglée"}
		cond["code"] = 95 if reglage["orage"] > 0.0 else (73 if reglage["intensite"] > 0.0 else (3 if reglage["nuages"] > 75.0 else 0))
	elif mode == "neige":
		cond = {"temp": -6.0, "vent": 7.0, "rafales": 13.0, "dir": 300.0, "nuages": 1.0, "neige": 2.0, "visibilite": 2000.0,
			"code": 73, "source": "jour de neige", "hr": 95.0}
	elif mode == "reelle" and not _reel.is_empty():
		var et0: Array = cond.get("etages", [])
		cond = _reel.duplicate()
		if doux and et0.size() == NIVEAUX:
			cond["etages"] = et0
	else:
		cond = {"temp": -3.0, "vent": 2.5, "rafales": 4.5, "dir": 310.0, "nuages": 0.0, "neige": 0.0, "visibilite": VIS_CLAIR,
			"code": 0, "hr": 55.0, "source": "grand beau" if mode == "beau" else "réelle : en attente (grand beau)"}
	if not vent_force.is_empty():
		cond["vent"] = vent_force[0]
		cond["dir"] = vent_force[1]
		cond["rafales"] = maxf(vent_force[2], vent_force[0])
		for e in cond.get("etages", []):
			for n in ["vent", "dir", "rafales"]:
				e[n] = cond[n]


func _ready() -> void:
	name = "Meteo"
	_init_une_fois()
	if not actif:
		set_process(false)
		return
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	# (la réponse du service fait un kilo-octet : au-delà de REPONSE_MAX elle est abandonnée, pas gardée en mémoire)
	_http.body_size_limit = REPONSE_MAX
	_http.max_redirects = 2
	add_child(_http)
	_http.request_completed.connect(_recu)
	_demander()


func _process(delta: float) -> void:
	_maj_profil(delta)
	_maj_vent_vue(delta)
	_t += delta
	if _t >= PERIODE_S:
		_t = 0.0
		_demander()


## Les mesures : une demande à part, seulement si une station est proche du domaine. En panne ou refusée, le modèle reste seul.
var _http_mes: HTTPRequest = null


func _demander_mesures() -> void:
	if MeteoMesures.proches(points()).is_empty():
		return
	if _http_mes == null:
		_http_mes = HTTPRequest.new()
		_http_mes.timeout = 15.0
		_http_mes.body_size_limit = REPONSE_MAX
		_http_mes.max_redirects = 2
		add_child(_http_mes)
		_http_mes.request_completed.connect(_recu_mesures)
	if _http_mes.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_http_mes.request(MeteoMesures.SERVICE, PackedStringArray(["User-Agent: cimes"]))


func _recu_mesures(result: int, code: int, _entetes: PackedStringArray, corps: PackedByteArray) -> void:
	_mesures = {}
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		_mesures = MeteoMesures.lire(corps.get_string_from_utf8(), MeteoMesures.proches(points()), Time.get_unix_time_from_system())
	_assembler()
	if mode == "reelle" and not _reel.is_empty():
		_calculer(true)


func _demander() -> void:
	_demander_mesures()
	if _http == null or _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	if url() == "":
		return
	_http.request(url(), PackedStringArray(["User-Agent: cimes"]))


func _recu(result: int, code: int, _entetes: PackedStringArray, corps: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var et_vide: bool = _reel.is_empty()
	if lire(JSON.parse_string(corps.get_string_from_utf8())) and mode == "reelle":
		_calculer(not et_vide)


## Réponse du service : un relevé par point demandé (un objet seul s'il n'y en a qu'un). Vrai si elle est lisible.
static func lire(j: Variant) -> bool:
	var liste: Array = j if j is Array else [j]
	var pts: Array = points()
	var lieu: Dictionary = DonneesStation.table("LIEU")
	var la0: float = float(lieu.get("latitude", 0.0))
	var lo0: float = float(lieu.get("longitude", 0.0))
	var lus: Array = []
	for k in mini(liste.size(), N_POINTS):
		var r: Variant = liste[k]
		if not (r is Dictionary) or not ((r as Dictionary).get("current") is Dictionary):
			return false
		var c: Dictionary = _conditions(r["current"])
		c["alt"] = float((r as Dictionary).get("elevation", NAN))
		if is_nan(float(c["alt"])):
			return false
		# (sa place dans le jeu : x vers l'est, −z vers le nord)
		c["x"] = (float(pts[k][1]) - lo0) * 111320.0 * cos(deg_to_rad(la0)) if k < pts.size() else 0.0
		c["z"] = -(float(pts[k][0]) - la0) * 111320.0 if k < pts.size() else 0.0
		lus.append(c)
	if lus.is_empty():
		return false
	_modele = lus
	_assembler()
	return true


## Points du modèle et, près d'une vraie station, sa mesure : un point de plus, plus lourd (MeteoMesures.POIDS), où ce qui n'est pas
## mesuré (nuages, visibilité, orage) vient du modèle au même endroit.
static var _modele: Array = []
static var _mesures: Dictionary = {}


static func _assembler() -> void:
	if _modele.is_empty():
		return
	var lus: Array = _modele.duplicate()
	var lieu: Dictionary = DonneesStation.table("LIEU")
	var la0: float = float(lieu.get("latitude", 0.0))
	var lo0: float = float(lieu.get("longitude", 0.0))
	for st in MeteoMesures.STATIONS:
		if not _mesures.has(st[0]):
			continue
		var x: float = (float(st[2]) - lo0) * 111320.0 * cos(deg_to_rad(la0))
		var z: float = -(float(st[1]) - la0) * 111320.0
		var pr: Array = _profil(_modele, Vector2(x, z))
		var q: Dictionary = (pr[0] as Dictionary).duplicate()
		for e in pr:
			if absf(float(e["alt"]) - float(st[3])) < absf(float(q["alt"]) - float(st[3])):
				q = (e as Dictionary).duplicate()
		q["alt"] = float(st[3])
		q.merge({"x": x, "z": z, "poids": MeteoMesures.POIDS}, true)
		q.merge(_mesures[st[0]], true)
		q["rafales"] = maxf(float(q["rafales"]), float(q["vent"]))
		lus.append(q)
	_reel = (_modele[0] as Dictionary).duplicate()
	_reel["points"] = lus
	_reel["etages"] = _profil(lus, Vector2(float(_modele[0]["x"]), float(_modele[0]["z"])))
	if not _mesures.is_empty():
		_reel["source"] = "%s, %d mesures MétéoSuisse" % [_reel["source"], _mesures.size()]


## Le temps qu'il fait au-dessus d'un endroit (x, z), à NIVEAUX altitudes du plus bas au plus haut des points relevés : à chaque niveau,
## moyenne des points pesés par leur proximité, à plat (PORTEE_POINT) et en altitude (ECART_POINTS) ; la température de chacun est
## d'abord ramenée au niveau par le gradient. Un versant, une vallée ou un sommet ont donc chacun leur temps, et l'on passe de l'un à
## l'autre sans saut. Visibilité : moyenne des extinctions (1 / distance) ; direction du vent : moyenne des vecteurs.
const NIVEAUX: int = 9
const PORTEE_POINT: float = 1200.0          # m — ESTIMÉ (maille du modèle : 1,3 km)
const _CHAMPS: Array = ["vent", "rafales", "nuages", "precip", "hr", "orage", "gel", "neige_maille"]


static func _profil(pts: Array, ici: Vector2) -> Array:
	var bas: float = INF
	var haut: float = -INF
	for p in pts:
		bas = minf(bas, float(p["alt"]))
		haut = maxf(haut, float(p["alt"]))
	var out: Array = []
	for n in NIVEAUX:
		var alt: float = lerpf(bas, haut, float(n) / (NIVEAUX - 1))
		var o: Dictionary = {"alt": alt, "temp": 0.0, "visibilite": 0.0}
		for c in _CHAMPS:
			o[c] = 0.0
		var w: float = 0.0
		var d: Vector2 = Vector2.ZERO
		var pm: float = -1.0
		for p in pts:
			var dh: float = ici.distance_to(Vector2(float(p["x"]), float(p["z"]))) / PORTEE_POINT
			var dv: float = (float(p["alt"]) - alt) / ECART_POINTS
			var k: float = float(p.get("poids", 1.0)) / pow(0.15 + dh * dh + dv * dv, 1.5)
			w += k
			var g: float = -0.0055 if float(p["nuages"]) > 0.75 else -0.0065
			o["temp"] += k * (float(p["temp"]) + g * (alt - float(p["alt"])))
			o["visibilite"] += k / maxf(float(p["visibilite"]), 50.0)
			for c2 in _CHAMPS:
				o[c2] += k * float(p.get(c2, 0.0))
			d += Vector2.from_angle(deg_to_rad(float(p["dir"]))) * k * maxf(float(p["vent"]), 0.3)
			if k > pm:
				pm = k
				o["code"] = p["code"]
		o["temp"] /= w
		o["visibilite"] = w / float(o["visibilite"])
		for c3 in _CHAMPS:
			o[c3] /= w
		o["dir"] = fposmod(rad_to_deg(d.angle()), 360.0)
		out.append(o)
	return out


## Le profil suit la vue : refait toutes les secondes, rejoint en T_PROFIL s (un nouveau bulletin arrive aussi en douceur : avant, tout
## sautait d'un coup toutes les 15 min) ; posé d'un bloc après un déplacement instantané.
const T_PROFIL: float = 20.0
static var _pose_profil: Vector3 = Vector3.INF
var _t_profil: float = 0.0


func _maj_profil(delta: float) -> void:
	_t_profil += delta
	if _t_profil < 1.0 or mode != "reelle" or not cond.has("points"):
		if mode != "reelle" or _pose_profil.is_finite() or not cond.has("points"):
			return
	var dt: float = _t_profil
	_t_profil = 0.0
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var p: Vector3 = cam.global_position
	var vise: Array = _profil(cond["points"], Vector2(p.x, p.z))
	var et: Array = cond.get("etages", [])
	if not _pose_profil.is_finite() or p.distance_to(_pose_profil) > 800.0 or et.size() != vise.size():
		et = vise
	else:
		var u: float = 1.0 - exp(-dt / T_PROFIL)
		for n in et.size():
			var a: Dictionary = et[n]
			var b: Dictionary = vise[n]
			for c in _CHAMPS + ["temp"]:
				a[c] = lerpf(float(a[c]), float(b[c]), u)
			a["visibilite"] = 1.0 / lerpf(1.0 / float(a["visibilite"]), 1.0 / float(b["visibilite"]), u)
			a["dir"] = fposmod(rad_to_deg(lerp_angle(deg_to_rad(float(a["dir"])), deg_to_rad(float(b["dir"])), u)), 360.0)
			a["code"] = b["code"]
	_pose_profil = p
	cond["etages"] = et
	if not vent_force.is_empty():
		for e in et:
			e["vent"] = vent_force[0]
			e["dir"] = vent_force[1]
			e["rafales"] = maxf(vent_force[2], vent_force[0])
	# (ceux qui lisent les conditions sans altitude : celles de la vue)
	cond["neige"] = _a_altitude("neige", altitude_vue)
	cond["hr"] = _a_altitude("hr", altitude_vue, 70.0)
	cond["nuages"] = _a_altitude("nuages", altitude_vue)
	cond["rafales"] = _a_altitude("rafales", altitude_vue)
	cond["code"] = 95 if orage() > 0.3 else mini(int((et[et.size() / 2] as Dictionary).get("code", 0)), 94)


## Température humide (°C) d'un air à `t` °C et `hr` % (Stull 2011, J. Appl. Meteorol. Climatol. 50).
static func temperature_humide(t: float, hr: float) -> float:
	return t * atan(0.151977 * sqrt(hr + 8.313659)) + atan(t + hr) - atan(hr - 1.676331) + 0.00391838 * pow(hr, 1.5) * atan(0.023101 * hr) - 4.686035


## Part de neige dans ce qui tombe à cette altitude (1 neige, 0 pluie) : selon la température humide, celle que prend un flocon qui fond
## — moitié-moitié vers 1 °C, neige sous 0,2, pluie au-dessus de 1,8 (bornes ESTIMÉES d'après les observations publiées en montagne).
static func part_neige(altitude: float) -> float:
	match String(cond.get("nature", "auto")):
		"neige":
			return 1.0
		"pluie", "gresil":
			return 0.0
	var t: float = temperature_a(altitude)
	return 1.0 - smoothstep(0.2, 1.8, temperature_humide(t, clampf(_a_altitude("hr", altitude, 90.0), 5.0, 99.0)))


## Ce qui tombe à l'endroit de la vue : pluie (mm/h), grésil (0..1), orage (0..1).
static func pluie() -> float:
	_init_une_fois()
	if not actif or gresil() > 0.0:
		return 0.0
	return maxf(_a_altitude("precip", altitude_vue), 0.0) * (1.0 - part_neige(altitude_vue)) if cond.has("precip") else 0.0


static func gresil() -> float:
	_init_une_fois()
	if not actif:
		return 0.0
	if String(cond.get("nature", "")) == "gresil":
		return clampf(float(cond.get("precip", 0.0)) / 15.0, 0.0, 1.0)
	return clampf(_a_altitude("precip", altitude_vue) / 10.0, 0.2, 1.0) if _a_altitude("gel", altitude_vue) > 0.5 else 0.0


static func orage() -> float:
	_init_une_fois()
	return clampf(_a_altitude("orage", altitude_vue), 0.0, 1.0) if actif else 0.0


## Visibilité (m) sous une averse de `mm` mm/h : loi en puissance (pluie forte de 40 mm/h : ~1,5 km), ESTIMÉ.
static func _vis_sous(mm: float) -> float:
	return VIS_CLAIR if mm <= 0.1 else 15000.0 * pow(mm, -0.63)


static func _conditions(c: Dictionary) -> Dictionary:
	var heure: String = String(c.get("time", ""))
	heure = heure.substr(heure.length() - 5) if heure.length() >= 5 else heure
	# (pluie et neige : cumuls de l'intervalle du modèle, 15 min — et non par heure : lues telles quelles, quatre fois trop faibles jusqu'au
	# 01/01/2027)
	var par_h: float = 3600.0 / clampf(float(c.get("interval", 900.0)), 300.0, 3600.0)
	var o: Dictionary = {"temp": float(c.get("temperature_2m", 0.0)), "vent": float(c.get("wind_speed_10m", 0.0)),
		"rafales": maxf(float(c.get("wind_gusts_10m", 0.0)), float(c.get("wind_speed_10m", 0.0))),
		"dir": float(c.get("wind_direction_10m", 0.0)), "nuages": clampf(float(c.get("cloud_cover", 0.0)) / 100.0, 0.0, 1.0),
		# (la visibilité des modèles plafonne vers 24 km : au-delà de 20 km relevés, c'est l'air clair — 60 km)
		"precip": maxf(_nb(c, "precipitation"), _nb(c, "snowfall") * 1.0) * par_h, "visibilite": _vis_relevee(float(c.get("visibility", 50000.0))),
		"code": int(c.get("weather_code", 0)), "source": "réelle %s" % heure,
		"hr": clampf(float(c.get("relative_humidity_2m", 80.0)), 1.0, 100.0)}
	# (il tombe quelque chose, sans cumul encore : bruine, pluie ou neige faibles d'après le code)
	var wmo: int = int(o["code"])
	if float(o["precip"]) < 0.3 and wmo >= 51 and wmo <= 86:
		o["precip"] = 0.3 if wmo in [51, 56, 61, 66, 71, 77, 80, 85] else 1.0
	# orage : code 95 à 99, ou potentiel d'éclairs du modèle (J/kg, orages à partir de quelques J/kg — seuils ESTIMÉS)
	o["orage"] = maxf(1.0 if wmo >= 95 else 0.0, smoothstep(3.0, 25.0, _nb(c, "lightning_potential")))
	o["gel"] = 1.0 if wmo in [96, 99, 77] else 0.0          # (grêle, grésil)
	return o


static func _nb(c: Dictionary, nom: String) -> float:
	var v: Variant = c.get(nom)
	return clampf(float(v), 0.0, 1.0e6) if (v is float or v is int) and is_finite(float(v)) else 0.0


## Condition `nom` (vent, rafales, nuages, neige, visibilite, hr…) à cette altitude : entre deux relevés, à proportion de
## l'altitude ; au-delà du plus haut ou du plus bas, sa valeur. Sans relevés étagés (beau, neige, hors ligne) : la même partout.
static func a_altitude(nom: String, altitude: float, defaut: float = 0.0) -> float:
	var x: float = _a_altitude(nom, altitude, defaut)
	if coup_vent > 0.0 and _souffle_vif() and (nom == "rafales" or nom == "vent"):
		x += coup_vent * (1.0 if nom == "rafales" else 0.6)
	return x


## Coup de vent passager sur tout le domaine (m/s ajoutés aux rafales ; 0,6 fois autant au vent moyen, ESTIMÉ) : cause
## posée par PhysiquePannes quand on demande « vent fort » au pupitre. Rafale isolée là où est la vue : même origine.
static var coup_vent: float = 0.0
static var rafale_vue: Vector3 = Vector3.ZERO
## Dernière pose (ms) : la ligne qui les a posés est mise au repos quand on s'en éloigne ; ils s'éteignent alors seuls.
static var t_souffle: int = -100000


static func _souffle_vif() -> bool:
	return Time.get_ticks_msec() - t_souffle < 2000


static func _a_altitude(nom: String, altitude: float, defaut: float = 0.0) -> float:
	_init_une_fois()
	if nom == "neige" and cond.has("precip"):
		# (cm/h de neige fraîche : un centimètre par millimètre d'eau)
		var q: float = _a_altitude("precip", altitude)
		return q * part_neige(altitude) if q > 0.01 else 0.0
	var et: Array = cond.get("etages", [])
	if et.size() < 2 or is_nan(altitude):
		return float(cond.get(nom, defaut))
	for k in range(et.size() - 1):
		var a: Dictionary = et[k]
		var b: Dictionary = et[k + 1]
		if altitude <= float(b["alt"]) or k == et.size() - 2:
			var u: float = clampf((altitude - float(a["alt"])) / maxf(float(b["alt"]) - float(a["alt"]), 1.0), 0.0, 1.0)
			if nom == "dir":
				return fposmod(rad_to_deg(lerp_angle(deg_to_rad(float(a["dir"])), deg_to_rad(float(b["dir"])), u)), 360.0)
			return lerpf(float(a.get(nom, defaut)), float(b.get(nom, defaut)), u)
	return float(cond.get(nom, defaut))


## Altitude à laquelle les conditions sont données (celle du relevé de la station), et altitude de la vue du moment
## (posée par Main) : le bandeau affiche la température à cette altitude.
static var altitude_vue: float = NAN


static func altitude_reference() -> float:
	var lieu: Dictionary = DonneesStation.table("LIEU")
	return float(lieu.get("meteo_altitude", NAN)) if not lieu.is_empty() else NAN


## Gradient de température (°C par mètre) : air sec par beau temps, air saturé sous les nuages ou la neige.
static func gradient() -> float:
	_init_une_fois()
	return -0.0055 if float(cond.get("nuages", 0.0)) > 0.75 or float(cond.get("neige", 0.0)) > 0.05 or float(cond.get("precip", 0.0)) > 0.1 else -0.0065


## Température (°C) à cette altitude : celle du relevé, corrigée du gradient (retour d'utilisateur du 07/12/2026 :
## « la température a l'air fixe alors qu'elle varie avec l'altitude »). Écart d'altitude borné à ±3 000 m.
static func temperature_a(altitude: float) -> float:
	_init_une_fois()
	var et: Array = cond.get("etages", [])
	if et.size() >= 2 and not is_nan(altitude):
		# (relevés à plusieurs altitudes : entre eux, la vraie variation, inversion comprise ; au-delà, le gradient)
		var bord: float = clampf(altitude, float(et[0]["alt"]), float(et[et.size() - 1]["alt"]))
		return a_altitude("temp", altitude) + gradient() * clampf(altitude - bord, -3000.0, 3000.0)
	var t0: float = float(cond.get("temp", 0.0))
	var ref: float = altitude_reference()
	if is_nan(ref) or is_nan(altitude):
		return t0
	return t0 + gradient() * clampf(altitude - ref, -3000.0, 3000.0)


## Température ressentie (°C) dans un air à `temp` °C qui passe à `v_air` m/s (indice de refroidissement éolien,
## valable sous 10 °C et au-dessus de 4,8 km/h ; hors de là : la température elle-même).
static func ressenti(temp: float, v_air: float) -> float:
	var kmh: float = v_air * 3.6
	if temp > 10.0 or kmh < 4.8:
		return temp
	var p: float = pow(kmh, 0.16)
	return minf(temp, 13.12 + 0.6215 * temp - 11.37 * p + 0.3965 * temp * p)


## Masse volumique de l'air (kg/m³) à cette altitude : gaz parfait ρ = p / (R·T), R = 287,05 J/(kg·K) (air sec),
## p = 101 325 · (1 − 2,25577e-5 · h)^5,25588 Pa (atmosphère type OACI, troposphère), T = température du moment à cette
## altitude (temperature_a) + 273,15. Repères : 1,225 au niveau de la mer à 15 °C ; ~1,03 à 2 000 m à −3 °C ; ~0,86 à
## 3 500 m à −13 °C. Altitude inconnue (NAN) : RHO_REF.
const RHO_REF: float = 1.0               # kg/m³ : la valeur fixe d'avant le 27/12/2026 (≈ 2 300 m à −3 °C)
static func rho(altitude: float) -> float:
	if is_nan(altitude):
		return RHO_REF
	var h: float = clampf(altitude, -500.0, 9000.0)
	var p: float = 101325.0 * pow(1.0 - 2.25577e-5 * h, 5.25588)
	return p / (287.05 * (clampf(temperature_a(h), -60.0, 45.0) + 273.15))


## Vent à hauteur d'homme, pour le skieur : le relevé est celui de 10 m (norme des stations et d'Open-Meteo,
## wind_speed_10m) ; profil logarithmique de la couche de surface u(z) = u(10) · ln(z / z0) / ln(10 / z0), à z = 1 m
## au-dessus d'une neige de rugosité z0 = 3 mm (ESTIMÉ : neige damée ou ventée 0,2 à 5 mm selon les auteurs) :
## ln(333) / ln(3333) = 0,72. Les véhicules des remontées, vers 10 m du sol, prennent le relevé tel quel.
## Bancs sans écran (Meteo.actif faux) : air calme pour le skieur, comme avant (bancs de glisse répétables).
## L'abri de la forêt et du relief n'est pas modélisé ; celui des gares et des tunnels, oui (dehors).
const K_SOL: float = 0.72
## Le joueur est dehors (posé par Main à chaque image, comme pour les flocons) ; à l'abri (gare, tunnel) : pas de vent.
static var dehors: bool = true
static func vent_sol(t: float, altitude: float) -> Vector3:
	_init_une_fois()
	if not actif or not dehors or not LigneRemontee.vent_actif:
		return Vector3.ZERO
	return vent_monde(t, altitude) * K_SOL


## Rafales (27/12/2026) : turbulence à large bande au lieu de deux sinus. L'ancienne raie à 1,9 rad/s tombait sur la
## pulsation propre d'un siège (1,8 rad/s) et le faisait résonner. Spectre longitudinal de Kaimal et al. (1972,
## J. Royal Met. Soc. 98), couche de surface neutre : n·S(n)/u*² = 105·f / (1 + 33·f)^(5/3), f = n·z/U ; pris une
## fois pour toutes à z = 10 m et U = U_SPECTRE (ESTIMÉ : le spectre glisse vers l'aigu quand le vent forcit).
## Synthèse : N_RAIES sinus d'amplitude √(2·S·Δn), fréquences de 1/T_RAFALES à N_MAX_HZ en progression géométrique,
## arrondies aux multiples de 1/T_RAFALES (table qui se referme sur elle-même), phases tirées d'une graine fixe (mêmes
## images d'une partie à l'autre). Échelle : la plus forte moyenne sur 3 s vaut 1 (définition de la rafale, OMM n° 8),
## donc vent = moyen + (rafales − moyen) × rafale(t) ; moyenne nulle : le vent moyen est celui du relevé.
const T_RAFALES: float = 1024.0          # s
const PAS_RAFALES: float = 0.125         # s
const N_RAIES: int = 72
const N_MAX_HZ: float = 1.0
const U_SPECTRE: float = 12.0            # m/s
static var _rafales: PackedFloat32Array = PackedFloat32Array()


static func table_rafales() -> PackedFloat32Array:
	if not _rafales.is_empty():
		return _rafales
	var n: int = roundi(T_RAFALES / PAS_RAFALES)
	var t: PackedFloat32Array = PackedFloat32Array()
	t.resize(n)
	var g: RandomNumberGenerator = RandomNumberGenerator.new()
	g.seed = 19720
	var q: float = pow(N_MAX_HZ * T_RAFALES, 1.0 / (N_RAIES - 1))
	var vus: Dictionary = {}
	for i in range(N_RAIES):
		var k: int = roundi(pow(q, i))
		while vus.has(k):
			k += 1                   # (graves : une raie par multiple)
		vus[k] = true
	var ks: Array = vus.keys()
	for i in range(ks.size()):
		var k: int = ks[i]
		var bas: float = float(ks[i - 1] + k) * 0.5 if i > 0 else 0.5
		var haut: float = float(ks[i + 1] + k) * 0.5 if i < ks.size() - 1 else float(k) + 0.5
		var f: float = float(k) / T_RAFALES * 10.0 / U_SPECTRE
		var a: float = sqrt(2.0 * 105.0 * f / pow(1.0 + 33.0 * f, 5.0 / 3.0) / float(k) * (haut - bas))
		# (sinus par récurrence : trois opérations par point, la table entière se remplit en quelques centièmes de s)
		var w: float = TAU * float(k) / float(n)
		var ph: float = g.randf() * TAU
		var c: float = 2.0 * cos(w)
		var x0: float = a * sin(ph - w)
		var x1: float = a * sin(ph)
		for j in range(n):
			t[j] += x1
			var x2: float = c * x1 - x0
			x0 = x1
			x1 = x2
	# (échelle : plus forte moyenne glissante sur 3 s)
	var m: int = roundi(3.0 / PAS_RAFALES)
	var s: float = 0.0
	for j in range(m):
		s += t[j]
	var pic: float = s
	for j in range(n):
		s += t[(j + m) % n] - t[j]
		pic = maxf(pic, s)
	var e: float = float(m) / pic
	for j in range(n):
		t[j] *= e
	_rafales = t
	return _rafales


## Rafale à l'instant t : 0 en moyenne, 1 à la plus forte (moyenne sur 3 s).
static func rafale(t: float) -> float:
	var tab: PackedFloat32Array = _rafales if not _rafales.is_empty() else table_rafales()
	var x: float = fposmod(t, T_RAFALES) / PAS_RAFALES
	var i: int = int(x)
	var n: int = tab.size()
	return lerpf(tab[i % n], tab[(i + 1) % n], x - i)


## Les rafales voyagent avec le vent moyen (turbulence figée de Taylor) : en un point `pos` (monde), on reçoit à t ce qui
## passait à l'origine à t − pos·AVANCE. Vecteur en s/m, du vent moyen au point météo (le même partout et sans le
## flottement de la direction : sinon le retard, à des kilomètres de l'origine, courrait plus vite que le temps).
static func avance_rafales() -> Vector3:
	_init_une_fois()
	var vers: float = deg_to_rad(float(cond.get("dir", 0.0)) + 180.0)
	return Vector3(sin(vers), 0.0, -cos(vers)) / maxf(float(cond.get("vent", 0.0)), 3.0)


## Vent à 10 m du sol sans les rafales : [direction où il souffle (unitaire, flotte de ±15°), moyen, rafales − moyen].
static func vent_moyen(t: float, altitude: float) -> Array:
	_init_une_fois()
	var v0: float = a_altitude("vent", altitude)
	# « vient du » nord (0°) : souffle vers le sud (+z) ; repère du jeu : x vers l'est, −z vers le nord
	var vers: float = deg_to_rad(a_altitude("dir", altitude) + 180.0 + 15.0 * sin(TAU * 7.0 / 2048.0 * t))
	return [Vector3(sin(vers), 0.0, -cos(vers)), v0, maxf(a_altitude("rafales", altitude, v0) - v0, 0.0)]


## Vent (m/s, vers où il souffle) à l'instant t : vent moyen et rafales du moment, sans hasard (mêmes images d'une
## partie à l'autre) ; la direction flotte de ±15°. `altitude` : celle où l'on est (défaut : celle de la vue).
static func vent_monde(t: float, altitude: float = altitude_vue) -> Vector3:
	var m: Array = vent_moyen(t, altitude)
	return (m[0] as Vector3) * maxf(float(m[1]) + float(m[2]) * rafale(t), 0.0) + (rafale_vue if rafale_vue != Vector3.ZERO and _souffle_vif() else Vector3.ZERO)


## Le même, là où est `pos` (monde) : les rafales y arrivent avec le vent moyen (avance_rafales), comme aux véhicules des
## lignes (LigneRemontee._maj_vent).
static func vent_lieu(t: float, pos: Vector3) -> Vector3:
	var m: Array = vent_moyen(t, pos.y)
	return (m[0] as Vector3) * maxf(float(m[1]) + float(m[2]) * rafale(t - pos.dot(avance_rafales())), 0.0)


## Heure du vent (s) : celle du système, la même chez tous les joueurs (avant le 30/12/2026, le temps depuis le lancement :
## chacun avait ses rafales). Ramenée à 65 536 s, multiple des périodes de vent_moyen et de la table des rafales.
static var _dec_horloge: float = -1.0
static func horloge() -> float:
	var t: float = Time.get_ticks_msec() / 1000.0
	if _dec_horloge < 0.0:
		_dec_horloge = fposmod(Time.get_unix_time_from_system() - t, 65536.0)
	return t + _dec_horloge


## Ciel, soleil, brouillard : l'état du jour (CycleJour.etat) voilé par les nuages. Ciel couvert : soleil direct
## éteint à 80 %, ciel gris à la luminosité du moment, lueur du couchant effacée, pas d'étoiles.
static func modifier_etat(e: Dictionary) -> void:
	_init_une_fois()
	if not actif:
		return
	var n: float = clampf(a_altitude("nuages", altitude_vue), 0.0, 1.0)
	if n <= 0.01:
		return
	var k: float = n * n * (3.0 - 2.0 * n)
	e["energie_soleil"] = float(e["energie_soleil"]) * (1.0 - 0.8 * k)
	e["k_soleil"] = float(e["k_soleil"]) * (1.0 - 0.8 * k)
	# (gris de la couche nuageuse à la luminosité de l'horizon du moment : un ciel couvert est clair et uniforme)
	var hz: Color = e["ciel_horizon"]
	var lum: float = minf((hz.r * 0.3 + hz.g * 0.59 + hz.b * 0.11) * 1.15, 1.0)
	var gris: Color = Color(0.80, 0.82, 0.86) * lum
	e["ciel_haut"] = (e["ciel_haut"] as Color).lerp(gris * 0.92, k)
	e["ciel_horizon"] = hz.lerp(gris, k)
	e["lueur"] = (e["lueur"] as Color) * (1.0 - k)
	e["nuit"] = float(e["nuit"]) * (1.0 - 0.95 * k)
	# (sous un nuage d'orage, épais de plusieurs kilomètres, il fait bien plus sombre — jusqu'à 45 % de moins, ESTIMÉ)
	var so: float = 1.0 - 0.45 * orage()
	if so < 0.99:
		for n2 in ["ciel_haut", "ciel_horizon"]:
			var c0: Color = e[n2]
			e[n2] = Color(c0.r * so * 0.97, c0.g * so, c0.b * minf(so * 1.05, 1.0), c0.a)
		e["energie_soleil"] = float(e["energie_soleil"]) * so


## Couverture nuageuse lissée (0..1) pour le ciel ; 0 sans météo (bancs).
static func couverture() -> float:
	_init_une_fois()
	if not actif:
		return 0.0
	var n: float = clampf(a_altitude("nuages", altitude_vue), 0.0, 1.0)
	return n * n * (3.0 - 2.0 * n)


## Visibilité du moment (m), bornée à 80 m – VIS_CLAIR.
static func _vis_relevee(v: float) -> float:
	return VIS_CLAIR if v >= 20000.0 else maxf(v, 50.0)


## Densité du voile d'air (brouillard exponentiel) : nulle par temps clair — contraste entier jusqu'à l'horizon
## (consigne de l'utilisateur, 09/12/2026 : « laisse le contraste à fond ») ; sinon 1 % de contraste à la visibilité.
## Neige qui tombe et vent fort : la neige soulevée s'y ajoute (densite_chasse).
static func densite_voile() -> float:
	var v: float = visibilite()
	return (0.0 if v >= VIS_CLAIR else DENSITE_VIS / v) + densite_chasse()


## Neige soufflée (27/12/2026). Vent à 10 m où la neige sèche commence à partir, selon sa température (°C) : Li et
## Pomeroy 1997 (J. Appl. Meteorol. 36), moyenne de seize stations : 9,43 + 0,18·T + 0,0033·T² (7,7 m/s à −15 °C, 8,5 à
## −6 °C) ; neige humide (0 °C et plus) : 9,9 m/s. Altitude inconnue : la température au point météo.
static func seuil_transport(temp: float) -> float:
	if temp >= 0.0:
		return 9.9
	var t: float = maxf(temp, -27.0)
	return 9.43 + 0.18 * t + 0.0033 * t * t


## Flux de neige soufflée, sans unité : q = ((U − U_seuil) / 12)³, donc 1 pour 12 m/s d'excès, vers 20 m/s de vent à 10 m
## (loi en cube de l'excès, ESTIMÉ ; les flux mesurés croissent comme U³ à U⁴). 0,02 à 12 m/s, 0,25 à 16, 6 à 30.
static func flux_neige(u: float, temp: float) -> float:
	return pow(maxf(u - seuil_transport(temp), 0.0) / 12.0, 3.0)


## Extinction ajoutée à hauteur d'homme par la neige soulevée (1/m) : K_CHASSE · q · intensité de la neige qui tombe.
## K_CHASSE calé sur la définition du blizzard (400 m de visibilité à 56 km/h, soit 15,6 m/s) — ESTIMÉ : 100 m à 20 m/s ; plafond :
## 40 m de visibilité. Sans neige qui tombe, la neige court au ras du sol (NeigeSoufflee) et l'air reste clair.
const K_CHASSE: float = 0.055
const VIS_CHASSE_MIN: float = 40.0
static var u_vue: float = 0.0                   # vent à 10 m là où est la vue, lissé sur 4 s (posé par _maj_vent_vue)
static func densite_chasse() -> float:
	if not actif or u_vue <= 7.0:
		return 0.0
	return minf(K_CHASSE * flux_neige(u_vue, temperature_a(altitude_vue)) * flocons(), DENSITE_VIS / VIS_CHASSE_MIN)


## Vent donné aux nuanceurs (pn_vent : direction x et z, vitesse à 10 m du moment, chemin de l'air en m) et à la brume.
## Le chemin est la somme de vitesse × temps : les voiles de neige accélèrent dans la rafale sans sauter.
static var chemin_air: float = 0.0
func _maj_vent_vue(delta: float) -> void:
	# (là où est la vue, comme aux anémomètres et aux véhicules voisins)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var w: Vector3 = vent_lieu(horloge(), Vector3(cam.global_position.x, altitude_vue, cam.global_position.z)) if cam != null else vent_monde(horloge())
	var u: float = w.length()
	u_vue = lerpf(u_vue, u, 1.0 - exp(-delta / 4.0))
	chemin_air = fposmod(chemin_air + u * delta, 6000.0)
	var d: Vector3 = w / u if u > 0.01 else Vector3.ZERO
	RenderingServer.global_shader_parameter_set("pn_vent", Vector4(d.x, d.z, u, chemin_air))


static func visibilite() -> float:
	_init_une_fois()
	return clampf(a_altitude("visibilite", altitude_vue, VIS_CLAIR), 80.0, VIS_CLAIR)


## Intensité des flocons (0..1) : 2 cm/h et plus = forte.
static func flocons() -> float:
	_init_une_fois()
	if not actif:
		return 0.0
	return clampf(a_altitude("neige", altitude_vue) / 2.0, 0.0, 1.0)


## Ligne du bandeau permanent : heure réelle à Tignes, heure de jeu, météo (ASCII sûr : polices des mobiles).
static func bandeau() -> String:
	_init_une_fois()
	var tr: float = Time.get_unix_time_from_system()
	var dr: Dictionary = Time.get_datetime_dict_from_unix_time(int(tr) + HeureJeu.decalage_paris(tr))
	var dj: Dictionary = HeureJeu.maintenant()
	var s: String = "Réel %02d:%02d   Jeu %02d:%02d" % [dr["hour"], dr["minute"], dj["hour"], dj["minute"]]
	if HeureJeu.choisie and (dj["day"] != dr["day"] or dj["month"] != dr["month"]):
		s += " (%02d/%02d)" % [dj["day"], dj["month"]]
	var ciel: String = "orage" if orage() > 0.3 else "gresil" if gresil() > 0.0 else "pluie" if pluie() > 0.1 else "neige" if a_altitude("neige", altitude_vue) > 0.05 else (
		"couvert" if a_altitude("nuages", altitude_vue) > 0.75 else ("nuageux" if a_altitude("nuages", altitude_vue) > 0.3 else "beau"))
	s += "   |   %s %+.0f C, vent %.0f km/h (raf. %.0f)" % [ciel, temperature_a(altitude_vue), a_altitude("vent", altitude_vue) * 3.6,
		a_altitude("rafales", altitude_vue) * 3.6]
	s += "   [%s]" % ("reelle" if mode == "reelle" else ("grand beau" if mode == "beau" else ("reglee" if mode == "reglee" else "jour de neige")))
	return s
