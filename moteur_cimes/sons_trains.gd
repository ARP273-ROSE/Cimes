## Sons des trains (crémaillère et adhérence), enfant de TrainsDomaine. Demande d'utilisateur du 16/12/2026 (ligne du
## Gornergrat, Zermatt ↔ Gornergrat) : le roulement et la traction suivent la vitesse et la pente RÉELLES de la rame ;
## gong et annonce texte (écran défilant de la rame, bandeau) à l'approche de chaque arrêt ; portes et signal de départ
## en gare ; ambiance de quai (foule légère, annonce en gare).
##
## Sons : synthétisés (outils/sons_trains.py → res://sounds/trains/*.wav) ; s'ils sont là, des prises privées du même nom
## (res://modeles_prives/sons/{leger,complet}/NOM.ogg, hors dépôt) passent devant. Rien ne manque sans elles.
## Le jeu de sons est propre à chaque ligne (JEUX) : la donnée « sons » de sa rame, dans l'annexe trains.json
## (outils/complements/STATION.json → "trains" → CLÉ → "rame" → "sons"), dit lequel ; sans elle, le jeu commun.
##
## Quatre voix au plus (budget de la page web ; 5 à bord du Panoramic) : A, le roulement et la crémaillère (rame où l'on
## est, ou la plus proche) — deux boucles de vitesse à la fois au plus, en fondu croisé ; B, la traction à bord ou la foule
## sur le quai ; C, les sons brefs (gong, portes, départ, arrêt). À bord d'un train, les voix de bord des remontées
## (SonsRemontees : ligne, lanceur, skis) sont éteintes.
##
## Repères sourcés : ligne de 9,34 km, 1 485 m de dénivelé, 200 ‰ au plus, crémaillère Abt, triphasé 725 V 50 Hz,
## freinage par récupération (moteurs asynchrones en survitesse à la descente) — de.wikipedia « Gornergratbahn » ; arrêts
## Zermatt, Findelbach, Riffelalp, Riffelberg, Rotenboden, Gornergrat (même source et en.wikipedia) ; descente filmée en
## ~33 min arrêts compris (chapitres de la vidéo de référence, cabine de conduite, 01/03/2024). ESTIMÉS : tout le reste
## (langues et tournure des annonces, notes du gong, avance de l'annonce, niveaux, courbes volume/hauteur).
extends Node

const DOSSIER: String = "res://sounds/trains/"
const NOMS: Array = ["train_cremaillere", "train_cremaillere_lent", "train_cremaillere_moyen", "train_traction", "train_gong", "train_portes", "train_depart", "train_arret", "quai_foule",
	"train_demarrage", "train_freinage", "train_sifflet", "train_auxiliaires", "train_cremaillere_tres_lent"]
const BOUCLES: Array = ["train_cremaillere", "train_cremaillere_lent", "train_cremaillere_moyen", "train_traction", "quai_foule",
	"train_auxiliaires", "train_cremaillere_tres_lent"]
## Jeux de sons : « prives », les prises privées que le jeu emploie ; « sans », les sons qu'il n'a pas. Chaque son est
## cherché dans les prises privées permises, puis les prises publiques, puis les sons synthétisés.
##   ""           : jeu commun, celui de toutes les lignes sans donnée ;
##   "gornergrat" : tout ce que donne la piste de la descente du Gornergrat (outils/sons_gornergrat_reels.py), jamais le
##                  sifflet d'une autre ligne (aucun n'est identifié dans cette piste) ;
##   "jungfrau"   : les prises publiques de la Jungfrau seules.
const PRIVES_COMMUNS: Array = ["train_cremaillere", "train_cremaillere_lent", "train_cremaillere_moyen", "train_arret"]
const JEUX: Dictionary = {
	"": {"prives": PRIVES_COMMUNS, "sans": ["train_auxiliaires"]},
	"gornergrat": {"prives": ["train_cremaillere", "train_cremaillere_lent", "train_cremaillere_moyen", "train_arret", "train_traction", "train_demarrage", "train_freinage", "train_gong", "train_auxiliaires"],
		"sans": ["train_sifflet"]},
	"jungfrau": {"prives": [], "sans": ["train_auxiliaires"]},
}
const DB_AUXILIAIRES: float = -20.0       # dB : rame à l'arrêt, prise d'auxiliaires (dans la piste : 23 dB sous le roulement ; ESTIMÉ)
## Boucles de roulement à plusieurs vitesses (prises privées de la descente, si elles sont là) : [nom, vitesse de la prise
## rapportée à la pleine, V_PRISE]. Rapports lus sur la raie d'engrènement des prises (128, 162, 184 Hz) : 0,70 et 0,88 ;
## pleine vitesse de la prise = 30 km/h ESTIMÉ. Sans elles : la boucle unique (prise privée ou synthétisée).
const PALIERS: Array = [["train_cremaillere_lent", 0.70], ["train_cremaillere_moyen", 0.88], ["train_cremaillere", 1.0]]
## Prises PUBLIQUES (res://sounds/trains/prises/NOM.ogg), tirées d'une vidéo en cabine de conduite avec l'accord écrit
## de son auteur (chaîne « lorirocks777 », descente du Jungfraujoch, 09/2013 ; crédit dans le README). Elles
## passent après les prises privées et avant les sons synthétisés. Vitesses lues sur la raie d'engrènement (crémaillère
## au pas de 100 mm) : 74,5 Hz = 7,45 m/s (26,8 km/h) pour la boucle pleine, rééchantillonnée × 1,1185 pour valoir
## V_PRISE ; 38,5 Hz = 3,85 m/s (13,9 km/h) pour la boucle très lente, d'où son rapport 0,462. ESTIMÉ : que ces raies
## soient bien l'engrènement (elles suivent la vitesse et leurs harmoniques sont nettes ; non écouté).
const DOSSIER_PRISES: String = "res://sounds/trains/prises/"
## Autres prises publiques (26/12/2026), montée vers le col filmée à l'avant de la rame (chaîne « AKSense - Zurich », avec
## l'accord de l'auteur ; minutage dans outils/sons_jungfrau_reels.py) : train_traction (boucle, en tunnel à la vitesse de
## ligne) remplace la traction synthétisée, mêmes courbes ; train_demarrage (les raies de la traction montent pendant
## 8 s) au départ ; train_freinage, lancé pour que l'arrêt de la prise (T_ARRET_FREINAGE) tombe sur l'arrêt prévu de la
## rame ; train_sifflet à la place du signal de départ synthétisé (un coup de sifflet précède le départ dans la prise ;
## ESTIMÉ : qu'il soit donné à chaque départ). Sans ces fichiers, rien ne change. Non écouté : choisi sur spectrogrammes.
const T_ARRET_FREINAGE: float = 11.8      # s : instant de l'arrêt dans train_freinage
const PALIER_TRES_LENT: Array = ["train_cremaillere_tres_lent", 0.462]
static var sans_prives: bool = false   # (bancs : comme dans le jeu public, sans les prises privées)
const Donnees: GDScript = preload("res://cimes/trains_donnees.gd")
const PAS_ABT: float = 0.12               # m : pas de la crémaillère Abt (deux lames décalées d'un demi-pas)
const V_PRISE: float = 8.333              # m/s : vitesse à laquelle les boucles sont jouées à hauteur 1 (30 km/h)
const G: float = 9.81
const PENTE_REF: float = 0.20             # 200 ‰ : effort de traction « plein » (pente la plus forte de la ligne)
const T_ANNONCE: float = 35.0             # s avant l'arrivée : gong puis annonce (ESTIMÉ)
const R_QUAI: float = 30.0                # m : au-delà, on n'est plus « sur le quai » (ESTIMÉ)
const PORTEE_RAME: float = 90.0           # m : roulement d'une rame entendu à pied jusque-là
const DUREE_ANNONCE: float = 22.0         # s : l'annonce reste à l'écran

var td: Node = null
var _sons: Dictionary = {}                 # nom → son, du jeu en cours
var _jeu: String = ""                      # jeu en cours
var _jeux: Dictionary = {}                 # jeu → {sons, paliers : [[nom, rapport]], sources : nom → fichier}, chargés une fois
var _flux: Dictionary = {}                 # fichier → son
var _jeu_ligne: Dictionary = {}            # clé de ligne → jeu (annexe trains.json)
var _voix_a: Array = []                    # joueurs des boucles de roulement autres que la pleine vitesse
var _a: AudioStreamPlayer = null           # roulement à pleine vitesse (train_cremaillere)
var _a_paliers: Array = []                 # [joueur, nom, rapport] des boucles présentes, du plus lent au plus rapide
var _b: AudioStreamPlayer = null
var _c: AudioStreamPlayer = null
var _rame_prec: Dictionary = {}
var _portes_prec: float = -1.0
var _v_prec: float = 0.0
var _acc: float = 0.0
var _t: float = 0.0
var _t_lent: float = 0.0
var _annonces: Dictionary = {}            # clé (rame, arrêt, sens) → instant
var _file: Array = []                     # [instant, nom, volume dB]
var _t_annonce: float = -100.0
var _quai: Array = []                     # [ligne, arrêt] où l'on est à pied, ou []
var _effort: float = 0.0                  # (bancs) effort normalisé du moment : +1 montée à 200 ‰, −1 freinage
var mesure: Dictionary = {}               # (bancs) dernier relevé : v, pente, effort, volumes, hauteurs


static func regler_sans_prives(v: bool) -> void:
	sans_prives = v


func _ready() -> void:
	td = get_parent()
	_a = _joueur()
	for k in range(PALIERS.size()):
		_voix_a.append(_joueur())
	_b = _joueur()
	_c = _joueur()
	_jeu_ligne = _lire_jeux()
	_charger("")
	for cle in _jeu_ligne:
		_charger(_jeu_ligne[cle])
	_poser_jeu("")


## Jeu de chaque ligne : le texte « sons » de sa rame dans l'annexe ; un nom inconnu est ignoré (jeu commun).
func _lire_jeux() -> Dictionary:
	if DonneesStation.fichiers == null:
		return {}
	return jeux_de(DonneesStation.octets(Donnees.FICHIER, "").get_string_from_utf8())


static func jeux_de(texte: String) -> Dictionary:
	var out: Dictionary = {}
	var lu: Variant = JSON.parse_string(texte) if texte != "" else null
	if not (lu is Dictionary) or not ((lu as Dictionary).get("trains") is Array):
		return out
	for t in (lu as Dictionary)["trains"]:
		if t is Dictionary and (t as Dictionary).get("rame") is Dictionary:
			var j: Variant = (t["rame"] as Dictionary).get("sons")
			if j is String and JEUX.has(j):
				out[str(t.get("cle"))] = j
	return out


static func _boucler(st: AudioStream) -> AudioStream:
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	elif st is AudioStreamWAV:
		var w: AudioStreamWAV = (st as AudioStreamWAV).duplicate()
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = maxi(int(w.get_length() * w.mix_rate) - 1, 0)
		return w
	return st


func _charger(jeu: String) -> void:
	if _jeux.has(jeu):
		return
	var regle: Dictionary = JEUX[jeu]
	var bases: Array = ["res://modeles_prives/sons/" + ("leger/" if OS.has_feature("web") else "complet/"), "res://modeles_prives/sons/"]
	var sons: Dictionary = {}
	var sources: Dictionary = {}
	var pleine_publique: bool = false
	for nom in NOMS:
		if nom in regle["sans"]:
			continue
		var chemins: Array = []
		if nom in regle["prives"] and not sans_prives:
			for base in bases:
				chemins.append(base + nom + ".ogg")
		chemins.append(DOSSIER_PRISES + nom + ".ogg")
		chemins.append(DOSSIER + nom + ".wav")
		for ch in chemins:
			if ResourceLoader.exists(ch):
				# (un fichier, un seul son : deux jeux qui le partagent passent de l'un à l'autre sans coupure)
				if not _flux.has(ch):
					var st: AudioStream = load(ch) as AudioStream
					_flux[ch] = _boucler(st) if nom in BOUCLES else st
				if _flux[ch] != null:
					sons[nom] = _flux[ch]
					sources[nom] = ch
					if nom == "train_cremaillere":
						pleine_publique = String(ch).begins_with(DOSSIER_PRISES)
					break
	# (la boucle très lente ne va qu'avec la boucle pleine de la même prise)
	if not pleine_publique:
		sons.erase(PALIER_TRES_LENT[0])
	var paliers: Array = []
	for pl in [PALIER_TRES_LENT] + PALIERS:
		if sons.has(pl[0]):
			paliers.append(pl)
	_jeux[jeu] = {"sons": sons, "paliers": paliers, "sources": sources}


func _poser_jeu(jeu: String) -> void:
	_jeu = jeu
	_sons = _jeux[jeu]["sons"]
	_a_paliers = []
	var k: int = 0
	for pl in _jeux[jeu]["paliers"]:
		var p: AudioStreamPlayer = _a
		if String(pl[0]) != "train_cremaillere":
			p = _voix_a[k]
			k += 1
		_a_paliers.append([p, String(pl[0]), float(pl[1])])


## Passe au jeu de sons de la ligne `l`. Les boucles en cours s'éteignent d'abord (0,25 s) si un autre jeu les remplace :
## false tant que ce n'est pas fait.
func _prendre_jeu(l: Dictionary, delta: float) -> bool:
	var jeu: String = _jeu_ligne.get(String(l["cle"]), "")
	if jeu == _jeu:
		return true
	if not _jeux.has(jeu):
		_charger(jeu)
	var muet: bool = true
	for p in _joueurs_boucles():
		if p.playing and not (p.stream in (_jeux[jeu]["sons"] as Dictionary).values()):
			muet = _taire(p, delta) and muet
	if not muet:
		return false
	_poser_jeu(jeu)
	# (une boucle commune aux deux jeux continue ; les autres joueurs, déjà muets, sont libérés)
	for p in [_a] + _voix_a:
		if not _a_paliers.any(func(e): return e[0] == p and p.stream == _sons[e[1]]):
			p.stop()
	return true


func _taire(p: AudioStreamPlayer, delta: float) -> bool:
	p.volume_db = move_toward(p.volume_db, -60.0, delta * 240.0)
	if p.volume_db > -59.0:
		return false
	p.stop()
	return true


func _joueur() -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.bus = "Master"
	p.volume_db = -60.0
	if PNConstants.safari_web():
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(p)
	return p


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("sons_trains", t0_prof)
	else:
		_process_corps(delta)


# --- courbes (pures : lues par les bancs) ------------------------------------------------------------------------------

## Roulement et crémaillère : [volume dB, hauteur]. La hauteur EST la vitesse (engrènements de la roue dentée au pas Abt :
## 139 Hz à 30 km/h) ; le volume ~v² en puissance (20·log du rapport), +2 dB au freinage (dents chargées) — ESTIMÉ.
## Ligne à adhérence : la même boucle, une octave plus bas et 6 dB sous (pas de dents) — ESTIMÉ.
static func courbe_roulement(v: float, effort: float, cremaillere: bool) -> Array:
	var vr: float = absf(v) / V_PRISE
	if absf(v) < 0.05:
		return [-60.0, 1.0]
	var db: float = -6.0 + 20.0 * log(maxf(vr, 0.03)) / log(10.0) + (2.0 if effort < -0.2 else 0.0)
	var h: float = clampf(vr, 0.15, 1.6)
	if not cremaillere:
		return [db - 6.0, clampf(h * 0.5, 0.15, 1.6)]
	return [db, h]


## Traction (moteurs, convertisseur) : la hauteur suit la vitesse (fréquence statorique), le volume suit l'effort — pente
## et accélération : plein à la montée à 200 ‰, un peu moins en récupération à la descente, auxiliaires seuls à l'arrêt.
static func courbe_traction(v: float, effort: float) -> Array:
	var vr: float = absf(v) / V_PRISE
	if absf(v) < 0.05:
		return [-30.0, 0.35]           # (auxiliaires : ventilation, compresseur — silence relatif)
	var e: float = absf(effort) * (1.0 if effort >= 0.0 else 0.8)
	var db: float = -9.0 + 10.0 * log(0.06 + e) / log(10.0) + 6.0 * log(maxf(vr, 0.1)) / log(10.0)
	return [db, lerpf(0.35, 1.15, clampf(vr, 0.0, 1.3))]


## Effort normalisé à la jante (−1 … +1 environ) : composante du poids le long de la voie et accélération, dans le sens de
## marche ; 1 = rame à vitesse constante à la montée à 200 ‰ ; négatif : freinage électrique (récupération).
static func effort_norme(v: float, pente: float, acc: float) -> float:
	var u: float = signf(v) if absf(v) > 0.05 else 0.0
	return (acc * u + G * pente * u) / (G * PENTE_REF)


## Texte qui défile dans une largeur de `n` lettres (écran de la rame), avancé de 2 lettres toutes les 0,5 s.
static func defiler(txt: String, ms: int, n: int = 34) -> String:
	if txt.length() <= n:
		return txt
	var boucle: String = txt + "     "
	var d: int = (ms / 500 * 2) % boucle.length()
	return (boucle + boucle).substr(d, n)


## Annonce à bord (ESTIMÉ : allemand, anglais, français, l'usage des lignes de montagne suisses ; aucune transcription
## publique de la vidéo) : « prochain arrêt », ou « terminus » pour le dernier.
static func texte_annonce(nom: String, terminus: bool) -> String:
	if terminus:
		return "Endstation %s · Final stop %s · Terminus %s" % [nom, nom, nom]
	return "Nächster Halt %s · Next stop %s · Prochain arrêt %s" % [nom, nom, nom]


# --- image ------------------------------------------------------------------------------------------------------------

func _process_corps(delta: float) -> void:
	_t += delta
	if td == null or not bool(td.get("pret")) or (td.get("rames") as Array).is_empty():
		_eteindre(delta)
		return
	var mn: Node = td.get("_main")
	var sk: Node3D = mn.get("skieur") as Node3D if mn != null else null
	if sk == null or not bool(sk.get("actif")):
		_eteindre(delta)
		return
	var r: Dictionary = td.rame_de(sk)
	if not r.is_empty():
		_quai = []
		_a_bord(delta, r)
	else:
		_a_pied(delta, sk)
	_jouer_file()


func _eteindre(delta: float) -> void:
	for p in _joueurs_boucles():
		if p.playing:
			p.volume_db = move_toward(p.volume_db, -60.0, delta * 60.0)
			if p.volume_db <= -59.0:
				p.stop()


func _boucle(p: AudioStreamPlayer, nom: String, db: float, h: float, delta: float, vitesse_db: float = 40.0) -> void:
	if not _sons.has(nom):
		return
	if p.stream != _sons[nom]:
		p.stream = _sons[nom]
		p.volume_db = -60.0
		p.stop()
	if db > -59.0 and not p.playing:
		p.volume_db = -60.0
		p.play(randf() * 1.5)
	p.volume_db = move_toward(p.volume_db, db, delta * vitesse_db)
	p.pitch_scale = clampf(move_toward(p.pitch_scale, h, delta * 1.5), 0.1, 4.0)
	if db <= -59.0 and p.volume_db <= -59.0 and p.playing:
		p.stop()


func _joueurs_boucles() -> Array:
	var l: Array = [_a, _b]
	for e in _a_paliers:
		if e[0] != _a:
			l.append(e[0])
	return l


## Poids et hauteurs des boucles de roulement au rapport de vitesse vr (vitesse / V_PRISE), `rapports` : ceux des boucles
## présentes, croissants. Entre deux paliers, fondu croisé à puissance constante, chacune rejouée à la hauteur qui rend
## la vitesse vraie (vr / rapport de sa prise) ; sous le plus lent ou au-dessus du plus rapide, celle-là seule. Une seule
## boucle : poids 1, hauteur vr. [[poids (0…1), hauteur], …] dans l'ordre de `rapports` (pur : lu par les bancs).
static func melange_paliers(vr: float, rapports: Array) -> Array:
	var out: Array = []
	var n: int = rapports.size()
	for k in range(n):
		out.append([0.0, clampf(vr / float(rapports[k]), 0.15, 1.6)])
	if n == 0:
		return out
	if vr <= float(rapports[0]):
		out[0][0] = 1.0
	elif vr >= float(rapports[n - 1]):
		out[n - 1][0] = 1.0
	else:
		for k in range(n - 1):
			var a: float = rapports[k]
			var b: float = rapports[k + 1]
			if vr >= a and vr <= b:
				var u: float = (vr - a) / (b - a)
				out[k][0] = cos(u * PI * 0.5)
				out[k + 1][0] = sin(u * PI * 0.5)
	return out


## Roulement : volume `db` (courbe_roulement), réparti entre les boucles de vitesse présentes. Ligne à adhérence : la
## boucle de pleine vitesse seule, une octave plus bas (comme avant).
func _roulement(db: float, vr: float, cremaillere: bool, delta: float) -> void:
	if _a_paliers.is_empty():
		return
	var rapports: Array = _a_paliers.map(func(e): return float(e[2]))
	var m: Array = melange_paliers(vr, rapports) if cremaillere else []
	for k in range(_a_paliers.size()):
		var e: Array = _a_paliers[k]
		var w: float = 0.0
		var h: float = 1.0
		if cremaillere:
			w = float(m[k][0])
			h = float(m[k][1])
		elif String(e[1]) == "train_cremaillere":
			w = 1.0
			h = clampf(vr * 0.5, 0.15, 1.6)
		var d: float = db + 20.0 * log(w) / log(10.0) if w > 0.01 else -60.0
		# (une boucle sortie du mélange se tait en 0,25 s : avec une prise longue sur la voix C — démarrage, freinage —
		# trois boucles en fondu auraient fait cinq voix)
		_boucle(e[0], e[1], maxf(d, -60.0), h, delta, 40.0 if w > 0.01 else 240.0)


func _bref(nom: String, db: float, apres: float = 0.0) -> void:
	if _sons.has(nom):
		_file.append([_t + apres, nom, db, _sons[nom]])


## Signal de départ : le sifflet de la prise s'il est là, sinon le signal synthétisé.
func _son_depart() -> String:
	return "train_sifflet" if _sons.has("train_sifflet") else "train_depart"


func _jouer_file() -> void:
	var reste: Array = []
	for c in _file:
		if float(c[0]) > _t:
			reste.append(c)
			continue
		_c.stream = c[3]
		_c.volume_db = float(c[2])
		_c.pitch_scale = 1.0
		_c.play()
	_file = reste


## Pente (dy/ds, + vers la fin du tracé) de la voie en s.
func _pente(l: Dictionary, s: float) -> float:
	var a: Vector3 = td._pt(l, s - 4.0)
	var b: Vector3 = td._pt(l, s + 4.0)
	return (b.y - a.y) / maxf(Vector2(b.x - a.x, b.z - a.z).length(), 0.5)


func _a_bord(delta: float, r: Dictionary) -> void:
	var l: Dictionary = r["ligne"]
	var e: Dictionary = r["etat"]
	if e.is_empty():
		return
	var v: float = float(e["v"])
	if not is_same(r, _rame_prec):
		_rame_prec = r
		_v_prec = v
		_portes_prec = float(e["portes"])
		_acc = 0.0
	var a_inst: float = (absf(v) - absf(_v_prec)) / maxf(delta, 1e-3)
	_acc = lerpf(_acc, a_inst, clampf(delta * 3.0, 0.0, 1.0))
	var pente: float = _pente(l, float(e["s"]))
	_effort = effort_norme(v, pente, _acc)
	var cr: bool = bool(l["cremaillere"])
	var ro: Array = courbe_roulement(v, _effort, cr)
	var tr: Array = courbe_traction(v, _effort)
	if _prendre_jeu(l, delta):
		_roulement(float(ro[0]), absf(v) / V_PRISE, cr, delta)
		# à l'arrêt : les auxiliaires s'ils ont leur prise (même voix que la traction, l'une s'éteint avant l'autre)
		var nom_b: String = "train_auxiliaires" if absf(v) < 0.05 and _sons.has("train_auxiliaires") else "train_traction"
		if not _b.playing or _b.stream == _sons.get(nom_b) or _taire(_b, delta):
			if nom_b == "train_auxiliaires":
				_boucle(_b, nom_b, DB_AUXILIAIRES, 1.0, delta)
			else:
				_boucle(_b, nom_b, tr[0], tr[1], delta)
	var dom: AudioStreamPlayer = _dominant()
	mesure = {"v": v, "pente": pente, "effort": _effort, "roul_db": _db_total(), "roul_h": dom.pitch_scale, "roul_boucle": _nom_dominant(),
		"trac_db": _b.volume_db, "trac_h": _b.pitch_scale, "portes": float(e["portes"]), "voix": _voix()}
	# arrêt : desserrage d'air
	if absf(_v_prec) > 0.3 and absf(v) < 0.05:
		_bref("train_arret", -8.0)
	# portes : ouverture, fermeture (bips) ; une fois fermées à quai, le signal de départ
	var p: float = float(e["portes"])
	if _portes_prec <= 0.0 and p > 0.0:
		_bref("train_portes", -6.0)
	elif _portes_prec >= 1.0 and p < 1.0:
		_bref("train_portes", -6.0)
	elif _portes_prec > 0.0 and p <= 0.0:
		_bref(_son_depart(), -10.0, 0.6)
	if absf(_v_prec) < 0.05 and absf(v) >= 0.05:
		_bref("train_demarrage", -8.0)
	_portes_prec = p
	_v_prec = v
	# approche d'un arrêt : gong puis annonce (texte à l'écran de la rame et au bandeau)
	_t_lent -= delta
	if _t_lent > 0.0:
		return
	_t_lent = 0.25
	var pa: Dictionary = td.passages_rame(r)
	if pa.is_empty():
		return
	var liste: Array = pa["liste"]
	# freinage : la prise part T_ARRET_FREINAGE avant l'arrêt prévu (si l'on est déjà plus près, elle ne part pas)
	if String(pa["actuel"]) == "" and not liste.is_empty() and absf(v) > 0.5 and float(liste[0][1]) < T_ARRET_FREINAGE \
			and float(liste[0][1]) > T_ARRET_FREINAGE - 1.0:
		var cle_f: String = "frein:%s:%s:%s:%s" % [String(l["cle"]), str(r["phase"]), String(liste[0][0]), str(e["vers_debut"])]
		if not _annonces.has(cle_f) or _t - float(_annonces[cle_f]) > 60.0:
			_annonces[cle_f] = _t
			_bref("train_freinage", -8.0)
	if String(pa["actuel"]) == "" and not liste.is_empty() and float(liste[0][1]) < T_ANNONCE and absf(v) > 0.5:
		var cle: String = "%s:%s:%s:%s" % [String(l["cle"]), str(r["phase"]), String(liste[0][0]), str(e["vers_debut"])]
		if not _annonces.has(cle) or _t - float(_annonces[cle]) > 120.0:
			_annonces[cle] = _t
			_bref("train_gong", -4.0)
			var txt: String = texte_annonce(String(liste[0][0]), liste.size() == 1)
			td.set("annonce", txt)
			_t_annonce = _t
			_bandeau(txt)
	if _t - _t_annonce > DUREE_ANNONCE and String(td.get("annonce")) != "":
		td.set("annonce", "")


func _bandeau(txt: String) -> void:
	var mn: Node = td.get("_main")
	var hud: Object = mn.get("hud") if mn != null else null
	if hud != null and hud.has_method("flash"):
		hud.call("flash", txt, 6.0)


func _dominant() -> AudioStreamPlayer:
	var mx: AudioStreamPlayer = _a
	for e in _a_paliers:
		if (e[0] as AudioStreamPlayer).volume_db > mx.volume_db:
			mx = e[0]
	return mx


func _nom_dominant() -> String:
	for e in _a_paliers:
		if e[0] == _dominant():
			return String(e[1])
	return "train_cremaillere"


## Volume cumulé des boucles de roulement (somme des puissances, dB).
func _db_total() -> float:
	var pw: float = 0.0
	for e in _a_paliers:
		var p: AudioStreamPlayer = e[0]
		if p.playing:
			pw += pow(10.0, p.volume_db / 10.0)
	return maxf(10.0 * log(maxf(pw, 1e-6)) / log(10.0), -60.0)


func _voix() -> int:
	var n: int = 0
	for p in _joueurs_boucles() + [_c]:
		if p.playing:
			n += 1
	return n


## À pied : la rame la plus proche s'entend (roulement atténué par la distance) ; sur un quai, la foule légère, l'annonce
## d'entrée en gare (gong et bandeau), les bips des portes et le signal de départ de la rame à quai.
func _a_pied(delta: float, sk: Node3D) -> void:
	if String(td.get("annonce")) != "":
		td.set("annonce", "")
	_rame_prec = {}
	var ici: Vector3 = td.to_local(sk.global_position)
	_t_lent -= delta
	if _t_lent <= 0.0:
		_t_lent = 0.5
		_quai = []
		var d_min: float = R_QUAI
		for l in td.get("lignes"):
			for k in range((l["stops"] as Array).size()):
				var st: Dictionary = l["stops"][k]
				if String(st["nom"]) == "":
					continue
				var d: float = (td._pt(l, float(st["s"])) as Vector3).distance_to(ici)
				if d < d_min:
					d_min = d
					_quai = [l, k]
		if not _quai.is_empty():
			_annonce_quai()
	# rame la plus proche, à portée
	var proche: Dictionary = {}
	var dp: float = PORTEE_RAME
	for r in td.get("rames"):
		var e: Dictionary = r["etat"]
		if e.is_empty():
			continue
		var d2: float = (td.point_voie(r["ligne"], float(e["s"]), bool(e["evite"])) as Vector3).distance_to(ici)
		if d2 < dp:
			dp = d2
			proche = r
	if proche.is_empty():
		if _quai.is_empty() or _prendre_jeu(_quai[0], delta):
			_roulement(-60.0, 0.0, true, delta)
	else:
		var e2: Dictionary = proche["etat"]
		var l2: Dictionary = proche["ligne"]
		var v2: float = float(e2["v"])
		var ro: Array = courbe_roulement(v2, effort_norme(v2, _pente(l2, float(e2["s"])), 0.0), bool(l2["cremaillere"]))
		if _prendre_jeu(l2, delta):
			_roulement(float(ro[0]) + 4.0 - 20.0 * log(maxf(dp, 6.0) / 6.0) / log(10.0), absf(v2) / V_PRISE, bool(l2["cremaillere"]), delta)
		# portes et départ de la rame à quai, entendus depuis le quai
		var p: float = float(e2["portes"])
		var p0: float = float(proche.get("portes_son", p))
		if dp < R_QUAI:
			if p0 >= 1.0 and p < 1.0:
				_bref("train_portes", -12.0)
			elif p0 > 0.0 and p <= 0.0:
				_bref(_son_depart(), -10.0, 0.6)
		proche["portes_son"] = p
	_boucle(_b, "quai_foule", -18.0 if not _quai.is_empty() else -60.0, 1.0, delta, 20.0)
	mesure = {"v": float(proche["etat"]["v"]) if not proche.is_empty() else 0.0, "roul_db": _db_total(), "roul_h": _dominant().pitch_scale,
		"foule_db": _b.volume_db, "quai": not _quai.is_empty(), "voix": _voix()}


## Annonce en gare : une rame arrive à cet arrêt dans moins de 40 s (ESTIMÉ) → gong du quai et bandeau.
func _annonce_quai() -> void:
	var l: Dictionary = _quai[0]
	var nom: String = String(l["stops"][int(_quai[1])]["nom"])
	for r in td.get("rames"):
		if r["ligne"] != l:
			continue
		var pa: Dictionary = td.passages_rame(r)
		if pa.is_empty() or (pa["liste"] as Array).is_empty():
			continue
		if String(pa["liste"][0][0]) == nom and float(pa["liste"][0][1]) < 40.0:
			var cle: String = "quai:%s:%s:%s" % [String(l["cle"]), str(r["phase"]), nom]
			if not _annonces.has(cle) or _t - float(_annonces[cle]) > 120.0:
				_annonces[cle] = _t
				_bref("train_gong", -10.0)
				var dest: String = String(pa["terminus"])
				_bandeau("Zug nach %s · Train to %s · Train pour %s — entre en gare" % [dest, dest, dest])
