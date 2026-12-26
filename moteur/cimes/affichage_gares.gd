extends Node3D
## Affichage voyageurs des gares de train (16/12/2026) : à chaque arrêt nommé, un écran des départs sur pied et des
## plaques au nom de la gare sur poteau, le long du quai. Posé par trains_domaine.gd (enfant du nœud « Trains ») dès
## que la voie est prête. Texte simple, sans logo ni marque, ni nom d'exploitant : un pictogramme de train neutre.
##
## Écran des départs (fond bleu, « Départs » et heure du jeu, une ligne par train : heure prévue en jaune, type et
## numéro en petit, destination en grand, arrêts desservis « › », pastille « Voie N », pastille « À l'heure » ou retard).
## Même typographie que l'écran d'information voyageurs des rames (trains_domaine.gd, Label3D, police 48).
## Page web (iPad) : pas de SubViewport. Cadre, faces et pictogramme sont cuits dans un seul maillage par gare (avec
## les plaques) ; le texte est un seul jeu d'étiquettes (deux faces × 34 Label3D), posé sur l'écran de la gare la plus
## proche de la caméra (à moins de PORTEE), seule la face tournée vers elle allumée, rempli une fois par seconde
## au plus, et une étiquette n'est réécrite que si son texte change. Coût mesuré : cout_moyen_us, cout_max_us.
## Plaques au nom de la gare : bleu nuit, liseré clair, nom en capitales blanches, recto-verso, sur poteau bleu,
## plusieurs le long du quai ; étiquettes fixes, éteintes au-delà de PORTEE_PLAQUES.
## Cotes ESTIMÉES (écran 1,30 × 0,78 m à 2,30 m du quai, plaques 0,42 m de haut à 2,30 m).

const F: GDScript = preload("res://cimes/formes.gd")

const PORTEE: float = 60.0                 # m : l'écran de la gare la plus proche reçoit le texte
const PORTEE_PLAQUES: float = 120.0
const PERIODE: float = 1.0                 # s : remplissage de l'écran
const N_RANGS: int = 4
const TAILLE_POLICE: int = 48
# écran : boîtier (u en travers du quai, y), face lumineuse (repère de la face : x à droite, y vers le haut)
const E_LARG: float = 1.30
const E_HAUT: float = 0.78
const E_BAS: float = 2.30                  # m au-dessus du quai : un skieur passe dessous (ESTIMÉ)
const E_EP: float = 0.09
const FACE_L: float = 1.22
const FACE_H: float = 0.70
const BANDEAU: float = 0.11                # titre
const RANG_H: float = 0.1475
# plaques
const P_HAUT: float = 0.42
const P_BAS: float = 2.30
const P_EP: float = 0.10
const POTEAU: float = 0.07
const V_COTE: float = 0.55                 # m : côté de la plaque du numéro de voie (ESTIMÉ)
const V_BAS: float = 2.30

## Sigles d'exploitant parfois accolés au nom d'un arrêt dans les données (« Zermatt GGB ») : retirés de l'affichage.
const SIGLES: Array = ["GGB", "MGB", "BVZ", "SNCF", "TER", "CFF", "SBB", "TMB", "MBC", "TMR", "FFS"]

const JAUNE: Color = Color(0.98, 0.85, 0.35)       # heures (comme l'écran des rames)
const BLANC: Color = Color(1.0, 1.0, 1.0)
const PALE: Color = Color(0.85, 0.88, 0.94)
const BLEU_VOIE: Color = Color(0.07, 0.22, 0.52)
const VERT: Color = Color(0.14, 0.62, 0.30)
const ORANGE: Color = Color(0.92, 0.47, 0.08)

var gares: Array = []      # {nom, l, k, centre (monde), ecran (Transform3D monde de la face avant), groupe, voie}
var plaques_posees: int = 0
var panneaux_voie_poses: int = 0
var _tr: Node = null
var _mats: Dictionary = {}
var _faces: Array = []     # deux faces : {noeud, labels, pastilles, badges, cache}
var _active: int = -1
var _t: float = 0.0
var _vue: Vector3 = Vector3.INF
## (bancs) caméra imposée ; sinon celle de la vue
var vue_banc: Node3D = null
## (bancs) dernier contenu de l'écran : [[heure, type, numéro, destination, arrêts, voie, statut], …]
var rangs_affiches: Array = []
var cout_moyen_us: float = 0.0
var cout_max_us: int = 0
var _n_images: int = 0
var _z_panneaux: Array = []   # places des anciens panneaux au nom du lieu (trains_domaine : sans lampadaire), d'abord prises


func _ready() -> void:
	name = "AffichageGares"
	_tr = get_parent()
	_mats = {"boitier": F.matiere(Color(0.07, 0.07, 0.08), 0.5, 0.3),
		"fond": F.matiere(Color(0.09, 0.36, 0.80), 0.6, 0.0, 0.55),
		"bandeau": F.matiere(Color(0.07, 0.29, 0.70), 0.6, 0.0, 0.55),
		"filet": F.matiere(Color(0.60, 0.84, 0.98), 0.6, 0.0, 0.8),
		"picto": F.matiere(Color(0.95, 0.97, 1.0), 0.6, 0.0, 0.8),
		"poteau": F.matiere(Color(0.10, 0.25, 0.60), 0.5, 0.4),
		"plaque": F.matiere(Color(0.05, 0.08, 0.20), 0.6),
		"lisere": F.matiere(Color(0.86, 0.89, 0.93), 0.6)}
	if _tr == null or not ("lignes" in _tr):
		return
	_poser()


## Nom affiché d'un arrêt : sans sigle d'exploitant.
static func nom_public(nom: String) -> String:
	var mots: PackedStringArray = []
	for m in nom.split(" ", false):
		if not SIGLES.has(m.to_upper().trim_suffix(",")):
			mots.append(m)
	var out: String = " ".join(mots).strip_edges().trim_suffix(" -").trim_prefix("- ")
	return out if out != "" else nom


# --- pose ----------------------------------------------------------------------------------------------------------------

func _poser() -> void:
	var groupes: Array = []          # [nom en minuscules, centre, voies déjà numérotées]
	for l in _tr.lignes:
		var stops: Array = l["stops"]
		for k in range(stops.size()):
			var st: Dictionary = stops[k]
			if String(st["nom"]) == "" or bool(st.get("garage", false)) or not st.has("cote"):
				continue
			var centre: Vector3 = _tr.point_voie(l, float(st["s"]), false)
			# même nom à moins de 300 m (deux lignes à la même gare) : un seul tableau, voies numérotées à la suite
			var g: int = -1
			for i in range(groupes.size()):
				if groupes[i][0] == String(st["nom"]).to_lower() and (groupes[i][1] as Vector3).distance_to(centre) < 300.0:
					g = i
			if g < 0:
				groupes.append([String(st["nom"]).to_lower(), centre, 0])
				g = groupes.size() - 1
			var double: bool = absf(float(_tr._ecart(l, float(st["s"])))) > 0.5
			var voie: int = int(groupes[g][2]) + 1
			groupes[g][2] = voie + (1 if double else 0)
			var ga: Dictionary = {"nom": nom_public(String(st["nom"])), "l": l, "k": k, "centre": centre, "groupe": g, "voie": voie,
				"double": double}
			_equiper(ga)
			gares.append(ga)


## Ce qui occupe déjà le fond du quai le long de la voie (repris de trains_domaine._equiper) : [[z, demi-longueur,
## bas ?], …] — « bas » : banc ou pied de poteau d'auvent, que la plaque (à 2,30 m) surplombe ; seul son poteau les évite.
func _encombrement(l: Dictionary, k: int, demi: float, larg: float) -> Array:
	var st: Dictionary = l["stops"][k]
	var s: float = st["s"]
	var nom: String = st["nom"]
	var rang: int = _tr._rang(l, k)
	var ouvr: PackedByteArray = l["ouvr"]
	var sous_voute: bool = ouvr[clampi(int(round(s / 2.0)), 0, ouvr.size() - 1)] == 1
	var dp: float = clampf(nom.length() * 0.1 + 0.3, 1.45, 2.6)
	var l_auvent: float = clampf(demi - 1.5 - 2.0 * dp, 4.0, 15.0) if rang == 2 and not sous_voute and not st.has("tranchee") else 0.0
	var z_panneaux: Array = [-(l_auvent + 0.8 + dp), l_auvent + 0.8 + dp] if rang == 2 else ([-6.5] if rang == 1 else [])
	var occ: Array = []
	_z_panneaux = z_panneaux
	var z: float = -demi + 1.0
	while z <= demi - 0.9:
		var libre: bool = absf(z) > l_auvent + 0.5 and (rang != 1 or absf(z - 6.0) > 3.0)
		for zp0 in z_panneaux:
			libre = libre and absf(z - float(zp0)) > 2.9
		if libre:
			occ.append([z, 0.15])
		z += 12.0
	if sous_voute:
		occ.append([4.0, 1.0, true])
	elif rang == 2:
		var n_int: int = maxi(1, int(round(2.0 * l_auvent / 6.0)))
		var pas_p: float = 2.0 * l_auvent / n_int
		for kp in range(n_int + 1):
			occ.append([-l_auvent + kp * pas_p, 0.25, true])
		for kb in {0: true, n_int / 2: true, n_int - 1: true}:
			occ.append([-l_auvent + pas_p * (int(kb) + 0.5), 1.0, true])
	else:
		occ.append([6.0, 2.45])
		occ.append([-2.5, 1.0, true])
	return occ


## Le z libre le plus proche de `cible` (pas de 0,25 m), à `demi_l` de tout encombrement (à `demi_bas` des encombrements
## bas, si ≥ 0) ; NAN si aucun.
static func _z_libre(occ: Array, cible: float, demi_l: float, borne: float, demi_bas: float = -1.0) -> float:
	for i in range(0, 200):
		for sg in [1.0, -1.0]:
			var z: float = cible + sg * 0.25 * i
			if absf(z) + demi_l > borne:
				continue
			var ok: bool = true
			for o in occ:
				var dl: float = demi_bas if demi_bas >= 0.0 and o.size() > 2 and bool(o[2]) else demi_l
				if absf(z - float(o[0])) < float(o[1]) + dl:
					ok = false
					break
			if ok:
				return z
	return NAN


func _equiper(ga: Dictionary) -> void:
	var l: Dictionary = ga["l"]
	var st: Dictionary = l["stops"][ga["k"]]
	var s: float = st["s"]
	var cote: float = st["cote"]
	var larg: float = st["largeur"]
	var demi: float = float(l["demi_rame"]) + 3.0
	var h: float = float(l["plancher"]) - 0.03
	var u1: float = float(l["desc"]["largeur"]) * 0.5 + 0.10 + larg      # fond du quai (JEU_QUAI : 0,10 m)
	var origine: Vector3 = ga["centre"]
	var occ: Array = _encombrement(l, ga["k"], demi, larg)
	var d: Dictionary = {}
	# écran : à 5 m du milieu (le point de départ du piéton est au milieu du quai), en travers du quai, sur un pied
	var ze: float = _z_libre(occ, 5.0, 0.7, demi - 0.8)
	if is_nan(ze):
		ze = _z_libre(occ, -5.0, 0.7, demi - 0.8)
	if not is_nan(ze):
		var x: Transform3D = _tr._repere_gare(l, s, ze, cote, origine)
		var uc: float = u1 - 0.20 - E_LARG * 0.5
		# pied : le poteau s'arrête sous le boîtier, fixé par une platine — tous deux plus minces que lui, jamais sur
		# une face (retour d'essai du 16/12/2026 : le poteau passait devant la dernière ligne)
		_boite(d, "poteau", x, uc - 0.04, uc + 0.04, h, h + E_BAS - 0.04, -0.035, 0.035)
		_boite(d, "poteau", x, uc - 0.14, uc + 0.14, h + E_BAS - 0.04, h + E_BAS, -0.035, 0.035)
		_boite(d, "poteau", x, uc - 0.25, uc + 0.25, h, h + 0.03, -0.18, 0.18)
		_boite(d, "boitier", x, uc - E_LARG * 0.5, uc + E_LARG * 0.5, h + E_BAS, h + E_BAS + E_HAUT, -E_EP * 0.5, E_EP * 0.5)
		var yc: float = h + E_BAS + E_HAUT * 0.5
		# les deux faces : repère (x à droite pour qui la regarde, y, z vers lui)
		var faces: Array = []
		for sg in [1.0, -1.0]:
			var bx: Basis = Basis(x.basis.x * sg, x.basis.y, x.basis.z * sg)
			var xf: Transform3D = Transform3D(bx, x * Vector3(uc, yc, sg * (E_EP * 0.5 + 0.001)))
			_face(d, xf)
			faces.append(Transform3D(bx, xf.origin + origine))
		ga["faces"] = faces
		occ.append([ze, 0.2])
	# plaques : une tous les 14 m environ, réparties sur le quai, recto-verso
	var nom: String = nom_public(String(st["nom"])).to_upper()
	var wp: float = clampf(_largeur_texte(nom, 64) * (0.24 / 64.0) + 0.45, 1.3, 3.2)
	var n: int = maxi(2, int(round(2.0 * demi / 14.0)) + 1)
	var labels: Array = []
	var cibles: Array = _z_panneaux.duplicate()
	for i in range(n):
		cibles.append(lerpf(-demi + 1.5 + wp * 0.5, demi - 1.5 - wp * 0.5, float(i) / float(n - 1)))
	for cible in cibles:
		var zp: float = _z_libre(occ, cible, wp * 0.5 + 0.3, demi - 0.5, 0.1)
		if is_nan(zp) or absf(zp - cible) > 8.0:
			continue
		occ.append([zp, wp * 0.5 + 0.3])
		var xp: Transform3D = _tr._repere_gare(l, s, zp, cote, origine)
		var up: float = u1 - 0.27
		_boite(d, "poteau", xp, up - POTEAU * 0.5, up + POTEAU * 0.5, h, h + 3.0, -POTEAU * 0.5, POTEAU * 0.5)
		_boite(d, "plaque", xp, up - P_EP * 0.5, up + P_EP * 0.5, h + P_BAS, h + P_BAS + P_HAUT, -wp * 0.5, wp * 0.5)
		for sg in [-1.0, 1.0]:
			# liseré clair à 1,5 cm du bord, large de 1,5 cm
			var uf: float = up + sg * (P_EP * 0.5 + 0.001)
			var uf2: float = up + sg * (P_EP * 0.5 + 0.002)
			_boite(d, "lisere", xp, uf, uf, h + P_BAS + 0.015, h + P_BAS + P_HAUT - 0.015, -wp * 0.5 + 0.015, wp * 0.5 - 0.015)
			_boite(d, "plaque", xp, uf2, uf2, h + P_BAS + 0.03, h + P_BAS + P_HAUT - 0.03, -wp * 0.5 + 0.03, wp * 0.5 - 0.03)
			# texte : face tournée vers −u (la voie) ou +u (le fond)
			var zf: Vector3 = xp.basis.x * sg
			var lb: Label3D = _label()
			lb.visibility_range_end = PORTEE_PLAQUES
			var xl: Vector3 = Vector3.UP.cross(zf).normalized()
			_texte(lb, {}, nom, 0.0, 0.0, 0.20, wp - 0.16, BLANC, 0)
			lb.transform = Transform3D(Basis(xl, Vector3.UP, zf), xp * Vector3(up + sg * (P_EP * 0.5 + 0.004), h + P_BAS + P_HAUT * 0.5, 0.0) + origine)
			add_child(lb)
			labels.append(lb)
		plaques_posees += 1
	ga["plaques"] = labels
	# numéro de voie : deux panneaux par quai (vers chaque bout), le même numéro que sur l'écran des départs ; la voie
	# d'évitement porte le numéro suivant, sur son propre quai
	var voies: Array = []
	for cible in [-demi + 2.5, demi - 2.5]:
		var zv: float = _z_libre(occ, cible, 0.45, demi - 0.3, 0.1)
		if is_nan(zv):
			continue
		occ.append([zv, 0.45])
		_panneau_voie(d, _tr._repere_gare(l, s, zv, cote, origine), origine, u1, h, int(ga["voie"]), voies)
		if bool(ga["double"]):
			# (repère du quai de l'évitement : de l'autre côté, compté depuis sa voie)
			var xe: Transform3D = _tr._repere(l, clampf(s + zv, 1.0, float(l["L"]) - 1.0), true)
			xe.origin -= origine
			if cote > 0.0:
				xe.basis = Basis(-xe.basis.x, xe.basis.y, -xe.basis.z)
			_panneau_voie(d, xe, origine, float(l["desc"]["largeur"]) * 0.5 + 0.10 + float(_tr.LARGEUR_QUAI), h, int(ga["voie"]) + 1, voies)
	ga["panneaux_voie"] = voies
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Affichage_" + String(st["nom"])
	mi.layers = 1 | 4                    # (comme la voie : Cabin.LAYER_VOIE)
	mi.mesh = F.maillage(d, _mats)
	mi.visibility_range_end = 1000.0
	mi.position = origine
	add_child(mi)


## Panneau de voie sur mât au fond du quai (repère de gare x, fond du quai en u1) : potence vers la voie, plaque bleue
## carrée en travers du quai (chiffre blanc sur ses deux faces, lu en marchant sur le quai) et plaque tournée vers la
## voie (lue depuis le train). Chiffre seul, sans logo. Cotes ESTIMÉES.
func _panneau_voie(d: Dictionary, x: Transform3D, origine: Vector3, u1: float, h: float, voie: int, labels: Array) -> void:
	var um: float = u1 - 0.12
	var uc: float = um - 0.50
	var y0: float = h + V_BAS
	var y1: float = y0 + V_COTE
	_boite(d, "poteau", x, um - POTEAU * 0.5, um + POTEAU * 0.5, h, y1 + 0.10, -POTEAU * 0.5, POTEAU * 0.5)
	_boite(d, "poteau", x, uc - V_COTE * 0.5, um, y1, y1 + 0.05, -0.025, 0.025)
	_boite(d, "fond", x, uc - V_COTE * 0.5, uc + V_COTE * 0.5, y0, y1, -0.02, 0.02)
	_boite(d, "fond", x, uc - V_COTE * 0.5 - 0.04, uc - V_COTE * 0.5, y0, y1, -V_COTE * 0.5, V_COTE * 0.5)
	# faces : [normale, centre]
	for f in [[x.basis.z, Vector3(uc, 0.0, 0.024)], [-x.basis.z, Vector3(uc, 0.0, -0.024)], [-x.basis.x, Vector3(uc - V_COTE * 0.5 - 0.044, 0.0, 0.0)]]:
		var zf: Vector3 = (f[0] as Vector3).normalized()
		var lb: Label3D = _label()
		lb.visibility_range_end = PORTEE_PLAQUES
		_texte(lb, {}, str(voie), 0.0, 0.0, V_COTE * 0.72, V_COTE - 0.08, BLANC, 0)
		lb.transform = Transform3D(Basis(Vector3.UP.cross(zf).normalized(), Vector3.UP, zf), x * ((f[1] as Vector3) + Vector3(0.0, (y0 + y1) * 0.5, 0.0)) + origine)
		add_child(lb)
		labels.append(lb)
	panneaux_voie_poses += 1


## Boîte en coordonnées de gare (u en travers vers le quai, y, z le long de la voie) dans le repère x.
static func _boite(d: Dictionary, nom: String, x: Transform3D, u0: float, u1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	if u0 == u1:      # plaque mince (faces des panneaux) : 2 mm
		u0 -= 0.001
		u1 += 0.001
	F.boite(F.surf(d, nom), Vector3(minf(u0, u1), minf(y0, y1), minf(z0, z1)), Vector3(maxf(u0, u1), maxf(y0, y1), maxf(z0, z1)), x)


## Face lumineuse de l'écran dans son repère xf (x à droite, y vers le haut, z vers le lecteur) : fond, bandeau du titre,
## filets entre les rangs, pictogramme de train neutre (caisse, deux baies, deux roues).
static func _face(d: Dictionary, xf: Transform3D) -> void:
	var hx: float = FACE_L * 0.5
	var hy: float = FACE_H * 0.5
	F.boite(F.surf(d, "fond"), Vector3(-hx, -hy, 0.0), Vector3(hx, hy - BANDEAU, 0.002), xf)
	F.boite(F.surf(d, "bandeau"), Vector3(-hx, hy - BANDEAU, 0.0), Vector3(hx, hy, 0.002), xf)
	for i in range(N_RANGS):
		var y: float = hy - BANDEAU - i * RANG_H
		F.boite(F.surf(d, "filet"), Vector3(-hx, y - 0.002, 0.002), Vector3(hx, y + 0.002, 0.003), xf)
	var px: float = -hx + 0.025
	var py: float = hy - BANDEAU * 0.5
	F.boite(F.surf(d, "picto"), Vector3(px, py - 0.026, 0.002), Vector3(px + 0.052, py + 0.030, 0.003), xf)
	for bx in [px + 0.008, px + 0.029]:
		F.boite(F.surf(d, "bandeau"), Vector3(bx, py + 0.004, 0.003), Vector3(bx + 0.015, py + 0.022, 0.004), xf)
	for rx in [px + 0.006, px + 0.036]:
		F.boite(F.surf(d, "picto"), Vector3(rx, py - 0.040, 0.002), Vector3(rx + 0.010, py - 0.030, 0.003), xf)


# --- texte ---------------------------------------------------------------------------------------------------------------

static func _largeur_texte(txt: String, taille: int) -> float:
	return ThemeDB.fallback_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x


func _label() -> Label3D:
	var lb: Label3D = Label3D.new()
	lb.font_size = TAILLE_POLICE
	lb.outline_size = 0
	lb.shaded = false
	lb.double_sided = false
	lb.layers = 1 | 4
	return lb


## Texte de `haut` m, réduit pour tenir dans `larg` ; cale : 0 centré en x0, 1 à gauche depuis x0, 2 à droite contre x0.
## Réécrit seulement si le texte ou sa place change (cache : étiquette → clé).
static func _texte(lb: Label3D, cache: Dictionary, txt: String, x0: float, y: float, haut: float, larg: float, col: Color, cale: int) -> void:
	var cle: String = "%s|%.3f|%.3f|%.3f|%.3f|%s" % [txt, x0, y, haut, larg, col.to_html()]
	if cache.get(lb, "") == cle:
		return
	cache[lb] = cle
	lb.text = txt
	lb.modulate = col
	if txt == "":
		return
	var px: float = haut / float(lb.font_size)
	var w: float = _largeur_texte(txt, lb.font_size) * px
	if w > larg:
		px *= larg / w
		w = larg
	lb.pixel_size = px
	var cx: float = x0 if cale == 0 else (x0 + w * 0.5 if cale == 1 else x0 - w * 0.5)
	lb.position = Vector3(cx, y, lb.position.z)


## Un jeu d'étiquettes pour une face : titre, heure, et par rang heure, statut, type, numéro, destination, arrêts,
## « Voie », numéro de voie ; pastille de statut et pastille de voie (quads).
func _creer_face() -> Dictionary:
	var nd: Node3D = Node3D.new()
	nd.name = "FaceDeparts"
	nd.visible = false
	add_child(nd)
	var lbs: Array = []
	for i in range(2 + 8 * N_RANGS):
		var lb: Label3D = _label()
		lb.visibility_range_end = PORTEE + 10.0
		lb.position.z = 0.006
		nd.add_child(lb)
		lbs.append(lb)
	var pastilles: Array = []
	var badges: Array = []
	for i in range(N_RANGS):
		for liste in [pastilles, badges]:
			var q: MeshInstance3D = MeshInstance3D.new()
			var qm: QuadMesh = QuadMesh.new()
			q.mesh = qm
			q.layers = 1 | 4
			var m: StandardMaterial3D = StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(0.88, 0.90, 0.93) if liste == badges else VERT
			q.material_override = m
			q.visibility_range_end = PORTEE + 10.0
			nd.add_child(q)
			liste.append(q)
	return {"noeud": nd, "labels": lbs, "pastilles": pastilles, "badges": badges, "cache": {}}


func _process(delta: float) -> void:
	if gares.is_empty():
		return
	var t0: int = Time.get_ticks_usec()
	var vue: Vector3 = Vector3.INF
	if vue_banc != null and is_instance_valid(vue_banc):
		vue = vue_banc.global_position
	else:
		var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
		if cam != null:
			vue = cam.global_position
	if vue != Vector3.INF:
		_t -= delta
		if _t <= 0.0:
			_t = PERIODE
			_choisir(vue)
			if _active >= 0:
				_remplir()
		# face tournée vers la caméra seule allumée (chaque image : un produit scalaire)
		if _active >= 0:
			for f in _faces:
				var nd: Node3D = f["noeud"]
				var voit: bool = nd.global_transform.basis.z.dot(vue - nd.global_position) > 0.0
				if nd.visible != voit:
					nd.visible = voit
	var dt: int = Time.get_ticks_usec() - t0
	_n_images += 1
	cout_moyen_us += (float(dt) - cout_moyen_us) / float(mini(_n_images, 600))
	cout_max_us = maxi(cout_max_us, dt)


func _choisir(vue: Vector3) -> void:
	var meilleur: int = -1
	var d_min: float = PORTEE * PORTEE
	for i in range(gares.size()):
		if not gares[i].has("faces"):
			continue
		var d2: float = ((gares[i]["faces"][0] as Transform3D).origin).distance_squared_to(vue)
		if d2 < d_min:
			d_min = d2
			meilleur = i
	if meilleur == _active:
		return
	_active = meilleur
	if _active < 0:
		for f in _faces:
			(f["noeud"] as Node3D).visible = false
		return
	if _faces.is_empty():
		_faces = [_creer_face(), _creer_face()]
	for j in range(2):
		(_faces[j]["noeud"] as Node3D).global_transform = gares[_active]["faces"][j]


## Départs de la gare (toutes les lignes du même nom) : [[secondes d'ici le départ, heure prévue (heure du jeu, s),
## type, numéro, destination, arrêts, voie, retard (min du jeu)], …], du plus proche au plus lointain.
func departs_gare(i: int) -> Array:
	var g: int = gares[i]["groupe"]
	var t_jeu: float = HeureJeu.unix_utc()
	var loc: float = t_jeu + float(HeureJeu.decalage_paris(t_jeu))
	var acc: float = HeureJeu.acceleration if HeureJeu.choisie else 1.0
	var out: Array = []
	for ga in gares:
		if int(ga["groupe"]) != g:
			continue
		var l: Dictionary = ga["l"]
		var k: int = ga["k"]
		var stops: Array = l["stops"]
		var n: int = stops.size()
		var duree: float = l["T"]
		var cycle: float = l["C"]
		var t_term: float = cycle * 0.5 - duree          # attente au terminus (TERMINUS_S)
		var tab: Dictionary = {}
		for a in l["arrets_t"]:
			tab[int(a[2])] = [float(a[0]), float(a[1])]
		var sens: Array = []                             # [instant du départ dans le cycle, vers le début ?]
		if k < n - 1:
			sens.append([0.0 if k == 0 else float(tab[k][1]), false])
		if k > 0:
			sens.append([duree + t_term if k == n - 1 else 2.0 * duree + t_term - float(tab[k][0]), true])
		var retard: float = float(l.get("retard", 0.0))
		var li: int = _tr.lignes.find(l)
		var ri: int = 0
		for r in _tr.rames:
			if r["ligne"] != l:
				continue
			ri += 1
			var e: Dictionary = r["etat"]
			if e.is_empty():
				continue
			for sv in sens:
				var reste: float = fposmod(float(sv[0]) - float(e["u"]), cycle)
				var vers_debut: bool = sv[1]
				var dest: String = nom_public(String(stops[0 if vers_debut else n - 1]["nom"]))
				if dest == "":       # bout de ligne qui n'est pas une gare : le terminus des données de la station
					dest = String(l["desc"].get("vers_debut" if vers_debut else "vers_fin", l["desc"].get("girouette", "")))
				var arrets: Array = []
				var kk: int = k + (-1 if vers_debut else 1)
				while kk > 0 and kk < n - 1:
					var st: Dictionary = stops[kk]
					if String(st["nom"]) != "" and not bool(st.get("garage", false)):
						arrets.append(nom_public(String(st["nom"])))
					kk += -1 if vers_debut else 1
				if arrets.size() > 4:
					arrets = arrets.slice(0, 4)
					arrets.append("…")
				var voie: int = int(ga["voie"]) + (1 if vers_debut and bool(ga["double"]) else 0)
				out.append([reste, loc + (reste - retard) * acc, "Crémaillère" if bool(l["cremaillere"]) else "Train",
					"%d%02d" % [li + 1, ri * 2 - (0 if vers_debut else 1)], dest,
					("› " + " › ".join(arrets)) if not arrets.is_empty() else "Direct", voie, int(retard * acc / 60.0)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return out


static func _hhmm(loc: float) -> String:
	var m: int = int(fposmod(loc, 86400.0) / 60.0)
	return "%02d:%02d" % [m / 60, m % 60]


func _remplir() -> void:
	var dep: Array = departs_gare(_active)
	var t_jeu: float = HeureJeu.unix_utc()
	var loc: float = t_jeu + float(HeureJeu.decalage_paris(t_jeu))
	rangs_affiches = []
	for j in range(mini(N_RANGS, dep.size())):
		var r: Array = dep[j]
		rangs_affiches.append([_hhmm(float(r[1])), r[2], r[3], r[4], r[5], "Voie %d" % int(r[6]),
			"À l'heure" if int(r[7]) <= 0 else "Retard +%d min" % int(r[7])])
	var hx: float = FACE_L * 0.5
	var hy: float = FACE_H * 0.5
	for f in _faces:
		var lbs: Array = f["labels"]
		var c: Dictionary = f["cache"]
		var yt: float = hy - BANDEAU * 0.5
		_texte(lbs[0], c, "Départs", -hx + 0.095, yt, 0.050, 0.6, BLANC, 1)
		_texte(lbs[1], c, _hhmm(loc), hx - 0.025, yt, 0.050, 0.3, BLANC, 2)
		for i in range(N_RANGS):
			var b: int = 2 + 8 * i
			var top: float = hy - BANDEAU - i * RANG_H
			var pas: MeshInstance3D = f["pastilles"][i]
			var bad: MeshInstance3D = f["badges"][i]
			if i >= rangs_affiches.size():
				for j2 in range(8):
					_texte(lbs[b + j2], c, "", 0.0, 0.0, 0.02, 0.1, BLANC, 1)
				pas.visible = false
				bad.visible = false
				continue
			var ra: Array = rangs_affiches[i]
			var a_l_heure: bool = String(ra[6]) == "À l'heure"
			_texte(lbs[b], c, String(ra[0]), -hx + 0.025, top - 0.045, 0.052, 0.17, JAUNE, 1)
			_texte(lbs[b + 1], c, String(ra[6]), -hx + 0.11, top - 0.108, 0.026, 0.165, BLANC, 0)
			_texte(lbs[b + 2], c, String(ra[1]).to_upper(), -hx + 0.30, top - 0.040, 0.022, 0.17, PALE, 0)
			_texte(lbs[b + 3], c, String(ra[2]), -hx + 0.30, top - 0.095, 0.024, 0.17, PALE, 0)
			_texte(lbs[b + 4], c, String(ra[3]), -hx + 0.40, top - 0.045, 0.054, hx - 0.17 + hx - 0.40, BLANC, 1)
			_texte(lbs[b + 5], c, String(ra[4]), -hx + 0.40, top - 0.105, 0.028, hx - 0.17 + hx - 0.40, PALE, 1)
			_texte(lbs[b + 6], c, "Voie", hx - 0.085, top - 0.038, 0.028, 0.12, BLEU_VOIE, 0)
			_texte(lbs[b + 7], c, String(ra[5]).trim_prefix("Voie "), hx - 0.085, top - 0.095, 0.050, 0.12, BLEU_VOIE, 0)
			# pastilles : statut (vert à l'heure, orange en retard) et voie (gris clair)
			pas.visible = true
			(pas.mesh as QuadMesh).size = Vector2(0.18, 0.038)
			pas.position = Vector3(-hx + 0.11, top - 0.108, 0.004)
			(pas.material_override as StandardMaterial3D).albedo_color = VERT if a_l_heure else ORANGE
			bad.visible = true
			(bad.mesh as QuadMesh).size = Vector2(0.13, 0.125)
			bad.position = Vector3(hx - 0.085, top - 0.072, 0.004)
