extends Node3D
## Édifices remarquables d'une station (annexe `edifices.json` du paquet, écrite par outils/completer_station.py d'après
## photos et emprises relevées) : chacun est une liste de pièces simples — boîtes, cylindres, coupoles, toits, rangées de
## fenêtres, garde-corps — dans son repère (x vers l'est, z vers le sud, y vers le haut, tourné de `cap` degrés).
## Rien ici n'est propre à un lieu : le moteur ne connaît que les pièces. Chaque champ est contrôlé et borné ; une pièce
## mal formée est écartée, un édifice sans pièce aussi.
##   {"matieres": {nom: {"c": [r, v, b(, a)], "rug": 0.9, "metal": 0, "emission": 0}},
##    "edifices": [{"cle", "x", "z", "cap", "y" (altitude du niveau 0 ; absente : le sol affiché), "pieces": [{"f": …}]}]}
## Pièces (c : centre de la base, sauf coupole : centre de la sphère) :
##   boite     c, t [lx, ly, lz], m, cap ; cylindre  c, r, r2, h, m ; coupole  c, r, m, fente [azimut, largeur] ;
##   toit      c, t, retrait [rx, rz], m, dessus ; fenetres  c, vers, n, pas, l, h, m, cadre, volets, saillie ;
##   relief    c (centre, niveau 0), pas, n [nx, nz], h [nx·nz hauteurs, < 0 : trou], m (roche), m_plat (replats),
##             m_variante (taches de l'autre roche, étirées en hauteur comme des coulées),
##             percer [x0, x1, z0, z1] (repère de l'édifice : le relief de la station n'y est pas dessiné, le rocher fin
##             le remplace — tranchée creusée sous le relief à 25 m ; ReliefBuilder.percer_volume ; rocher `solide` :
##             le relief de la station n'y porte plus non plus) ;
##             galeries [[x0, x1, y0, y1, z0, z1(, cap)], …] (16 au plus, repère de l'édifice ; cap : la boîte tournée
##             autour de la verticale de son centre, comme une pièce boite) : le rocher n'est ni dessiné ni
##             solide dans ces boîtes — bouche d'une galerie creusée dans le rocher, dont le sol, les parois et la voûte
##             sont d'autres pièces (sous la surface du rocher on marche librement : elle n'arrête que d'un côté) ;
##   percement c, t [lx, ly, lz], cap : le relief de la station n'est pas dessiné dans cette boîte (il porte toujours) —
##             sol d'une halle posé au ras du terrain, que la neige perçait par plaques ; creux : true quand tous les
##             percements de l'édifice le demandent, il n'y porte plus non plus (sous-sol) ;
##   rocher    c (origine), lo, hi (boîte des sommets), complet et leger {nv, nt, d}, percer (comme « relief ») : maillage
##             fermé tiré d'un nuage de points (parois et surplombs compris, ce qu'une grille de hauteurs ne sait pas
##             faire) ; d : base64 d'un bloc compressé (zlib) — nv × 3 u16 (place dans la boîte), nv × 3 i8 (normale),
##             nv × 3 u8 (clarté relevée, creux, neige), nt × 3 u16 (sommets) ; « leger » sert aux machines allégées ;
##   prisme    c (origine), pts [[x, z(, hauteur)], …] (3 à 32 sommets, contour simple), h (hauteur des autres), m (murs),
##             dessus (toit) : volume droit à toit plat ou en pente ;
##   (matière : « lames » : largeur en m d'un bardage à lames verticales, dessiné par le calcul, « couche » : true pour des clins horizontaux ; « moellons » : hauteur
##    en m d'une assise de maçonnerie de moellons, dessinée par le calcul, joints à la teinte de la matière)
##   (boîte « vu » : false — collision seule, derrière un garde-corps de barres)
##   garde_corps  c, r, h, m ;   barre  c, b (autre bout), r, m (câble ou barre droite, sans collision) ; t [largeur,
##             hauteur] : profilé rectangulaire au lieu d'un rond.     « solide » : false pour une pièce qu'on traverse (par défaut : boîtes et cylindres pleins).
##   ascenseur  c (palier bas, au sol), b (palier haut), r (rayon des paliers, 0,5 à 5 m), m (encadrement des portes),
##             vers (azimut de la sortie, degrés) : le skieur à pied qui attend ASC_ATTENTE s sur un palier est porté
##             à l'autre (ascenseur dans le rocher, cabine non dessinée). « cabine » : true (paliers à la verticale l'un
##             de l'autre), « noms » [bas, haut] : cabine vitrée qui monte vraiment (ascenseur_cabine.gd) ; c et b au
##             centre de la gaine (3,1 × 3,1 m).
##   poulie, contrepoids  organes de machinerie liés à une remontée de la station (champ « ligne » : sa clé) — roues et
##             arbres qui tournent à la vitesse de son câble, contrepoids qui suivent la longueur de câble qu'elle
##             appelle ; champs et lois dans machinerie_gare.gd ;
##   horloge   c (centre du cadran), r (0,1 à 4 m), vers (azimut vers lequel elle se lit, degrés), m (cadran), cadre et
##             aiguilles (matières) : cadran rond, douze index, aiguilles à l'heure du jeu (horloge.gd) ;
##   chemin    nom, pts [[x, y, z], …] : trajet à pied que le banc banc_chemin_pied.gd parcourt (rien n'est dessiné) ;
##   depart    c (point au sol où le skieur arrive), vers (azimut du regard, degrés), nom (60 caractères au plus) : point
##             de départ proposé sur la carte (rien n'est dessiné dans l'édifice).

const F: GDScript = preload("res://cimes/formes.gd")
const Horloge: GDScript = preload("res://cimes/horloge.gd")
const FICHIER: String = "edifices.json"
const TAILLE_MAX: int = 4 * 1024 * 1024
const EDIFICES_MAX: int = 24
const PIECES_MAX: int = 1000
const MATIERES_MAX: int = 96
const PORTEE: float = 9000.0
const ROCHER_TRI_MAX: int = 120000
## Rocher tiré d'un nuage de points : même loi de lumière et de neige que le relief de la station (ReliefBuilder,
## en_hiver), pour qu'il s'y fonde ; granite gris à coulées dorées, clarté et creux portés par les sommets, grain de
## près calculé (aucune photographie).
const SHADER_ROCHER: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;
uniform float gamma = 1.0;
uniform float leger = 0.0;
uniform sampler2D ortho : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 emprise_ortho = vec4(0.0, 0.0, 1.0, 1.0);
uniform float avec_ortho = 0.0;
uniform float dorure = 1.0;
global uniform vec3 pn_soleil;
global uniform vec3 pn_jour;
global uniform vec4 pn_meteo;
varying vec3 pw;
varying vec3 pl;
varying vec3 nw;
varying vec4 teinte;
void vertex() {
	pl = VERTEX;
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	teinte = COLOR;
}
float hache(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float bruit(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hache(i), hache(i + vec3(1.0, 0.0, 0.0)), f.x),
		mix(hache(i + vec3(0.0, 1.0, 0.0)), hache(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hache(i + vec3(0.0, 0.0, 1.0)), hache(i + vec3(1.0, 0.0, 1.0)), f.x),
		mix(hache(i + vec3(0.0, 1.0, 1.0)), hache(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}
void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	float d = distance(pw, cam);
	vec3 n = nw / max(length(nw), 1e-4);
	vec3 q = pl + 500.0;
	// coulées : taches étirées dans la hauteur
	float coulee = bruit(q * vec3(0.13, 0.035, 0.13));
	// (granite ocre au soleil : faces sud et ouest et piton ; gris-brun au nord et en bas)
	float ocre = smoothstep(0.38, 0.72, coulee) * mix(0.35, 1.0, clamp(max(n.z, -n.x) * 0.9 + 0.35 + (pl.y - 175.0) / 60.0, 0.0, 1.0));
	vec3 roche = mix(vec3(0.225, 0.21, 0.195), vec3(0.335, 0.27, 0.19), ocre * dorure);
	roche *= 0.62 + 0.76 * teinte.x;
	float grain = 0.0;
	float pres = clamp(1.0 - d / 220.0, 0.0, 1.0) * (1.0 - leger);
	if (pres > 0.0) {
		// joints du granite (étirés dans la hauteur) et cristaux
		grain = (bruit(q * vec3(1.1, 0.22, 1.1)) - 0.5) * 0.45 + (bruit(q * vec3(3.1, 0.8, 3.1)) - 0.5) * 0.35
			+ (bruit(q * 7.3) - 0.5) * 0.22;
		grain *= pres;
	}
	roche *= 1.0 + grain;
	float neige = smoothstep(0.35, 0.65, teinte.z + 0.25 * (coulee - 0.5) + 0.25 * grain);
	vec3 s = normalize(pn_soleil);
	// neige ventée : bosses de 25, 6 et 1,5 m qui accrochent la lumière, et ciel qui éclaire l'ombre
	vec3 nn = n;
	if (leger < 0.5 && neige > 0.0) {
		vec3 b1 = vec3(bruit(q * 0.04), bruit(q * 0.04 + 31.0), bruit(q * 0.04 + 67.0)) - 0.5;
		vec3 b2 = vec3(bruit(q * vec3(0.17, 0.17, 0.11)), 0.5, bruit(q * vec3(0.17, 0.17, 0.11) + 47.0)) - 0.5;
		vec3 b3 = vec3(bruit(q * vec3(0.7, 0.7, 0.4)), 0.5, bruit(q * vec3(0.7, 0.7, 0.4) + 19.0)) - 0.5;
		nn = normalize(n + b1 * 0.50 + b2 * 0.34 + b3 * 0.22 * clamp(1.0 - d / 400.0, 0.0, 1.0));
	}
	float l = 0.36 + 0.74 * max(dot(n, s), 0.0);
	float ln = 0.36 + 0.74 * max(dot(nn, s), 0.0) + 0.20 * clamp(nn.y + 0.35 * dot(nn, s), 0.0, 1.0) * (1.0 - smoothstep(0.0, 0.5, dot(nn, s)));
	vec3 poudre = vec3(0.74, 0.79, 0.88) * 1.06;
	vec3 c = mix(roche * l, poudre * ln, neige) * mix(0.45, 1.0, teinte.y);
	// bord : la loi du terrain de la station (ReliefBuilder, en_hiver), sur sa teinte
	if (teinte.a < 0.999 && avec_ortho > 0.5) {
		vec3 o = texture(ortho, (pw.xz - emprise_ortho.xy) / (emprise_ortho.zw - emprise_ortho.xy)).rgb;
		vec3 blanc = vec3(0.74, 0.79, 0.88) * (0.74 + 0.36 * dot(o, vec3(0.30, 0.59, 0.11)));
		c = mix(mix(o * 0.80, blanc, smoothstep(0.62, 0.80, n.y)) * l, c, smoothstep(0.0, 1.0, teinte.a));
	}
	ALBEDO = pow(max(mix(c, pn_meteo.yzw, 1.0 - exp(-d * pn_meteo.x)) * pn_jour, vec3(0.0)), vec3(gamma));
}
"""

var pret: bool = false
var edifices: Array = []                   # {cle, noeud, pieces, triangles}
var _mats: Dictionary = {}
## Ascenseurs : [palier bas, palier haut (monde), rayon, direction de la sortie (monde)] ; _asc_local : ceux de l'édifice en
## cours de lecture, dans son repère.
var ascenseurs: Array = []
var _asc_local: Array = []
const AscenseurCabine: GDScript = preload("res://cimes/ascenseur_cabine.gd")
var _asc_cabines: Array = []               # édifice en cours : [bas, course, azimut de la sortie, noms]
var cabines: Array = []                    # nœuds AscenseurCabine posés
const MachinerieGare: GDScript = preload("res://cimes/machinerie_gare.gd")
var _mach_local: Array = []                # édifice en cours : [« poulie » ou « contrepoids », champs contrôlés, matière]
var machineries: Array = []                # nœuds MachinerieGare posés
## Inscriptions en texte simple (pièce « texte » : nom d'une gare, altitudes…), jamais de logo : [transform local, texte,
## hauteur des lettres (m), couleur] de l'édifice en cours, posées en Label3D sur son nœud.
var _textes_local: Array = []
var _horl_local: Array = []                # édifice en cours : [repère du cadran, rayon, matière des aiguilles]
const TEXTE_MAX: int = 60
var departs: Array = []                    # points de départ : [position (monde), cap du regard (rad), nom]
var _dep_local: Array = []
## Lignes dont un édifice donne le point d'arrivée (pièce « depart » à clé « ligne ») : nom de la ligne -> [position, cap].
var departs_lignes: Dictionary = {}
var chemins: Array = []                    # pièces « chemin » (bancs) : [nom, [points, monde]]
var origine_chemins: Vector3 = Vector3.ZERO
var _chem_local: Array = []
const DEPARTS_MAX: int = 24
var _percees_solides: bool = true          # tous les rochers percés de l'édifice en cours portent (pièces `solide`)
var _percees_local: Array = []             # boîtes du relief de la station cachées, édifice en cours (Transform3D locales)
var _rochers_local: Array = []             # maillages des pièces « rocher » de l'édifice en cours : [ArrayMesh, position, triangles]
var _main: Node = null
const ASC_ATTENTE: float = 3.0             # s à attendre sur le palier (portes, ESTIMÉ)
var _asc_t: float = 0.0
var _asc_k: int = -1                       # palier où l'on attend (2·i + 0 bas, + 1 haut)
var _asc_quitte: bool = true               # descendu du palier depuis le dernier trajet


static func _nombre(v: Variant, lo: float, hi: float) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and float(v) >= lo and float(v) <= hi


## [a, b, c] de nombres bornés → Vector3, ou null.
static func _v3(v: Variant, lo: float, hi: float) -> Variant:
	if not (v is Array) or (v as Array).size() != 3:
		return null
	for x in (v as Array):
		if not _nombre(x, lo, hi):
			return null
	return Vector3(float(v[0]), float(v[1]), float(v[2]))


## Bruit de valeur dans [0, 1], continu, déterministe (taches de la roche) : hachage des sommets du réseau entier.
static func _bruit(p: Vector3) -> float:
	var b: Vector3 = p.floor()
	var f: Vector3 = p - b
	f = f * f * (Vector3(3.0, 3.0, 3.0) - 2.0 * f)
	var v: Array = []
	for k in range(8):
		var q: Vector3 = b + Vector3(k & 1, (k >> 1) & 1, (k >> 2) & 1)
		var hsh: int = (int(q.x) * 73856093) ^ (int(q.y) * 19349663) ^ (int(q.z) * 83492791)
		v.append(float(posmod(hsh, 1000)) / 999.0)
	var x0: float = lerpf(lerpf(v[0], v[1], f.x), lerpf(v[2], v[3], f.x), f.y)
	var x1: float = lerpf(lerpf(v[4], v[5], f.x), lerpf(v[6], v[7], f.x), f.y)
	return lerpf(x0, x1, f.z)


static func _nom(v: Variant) -> String:
	if not (v is String) or String(v).length() > 24:
		return ""
	for k in range(String(v).length()):
		var o: int = String(v).unicode_at(k)
		if not ((o >= 97 and o <= 122) or (o >= 48 and o <= 57) or o == 95):
			return ""
	return String(v)


func _matieres(v: Variant) -> void:
	_mats = {"defaut": F.matiere(Color(0.6, 0.6, 0.6), 0.9)}
	if not (v is Dictionary):
		return
	for nom in (v as Dictionary):
		if _mats.size() >= MATIERES_MAX or _nom(nom) == "" or not ((v as Dictionary)[nom] is Dictionary):
			continue
		var d: Dictionary = (v as Dictionary)[nom]
		var c: Variant = d.get("c")
		if not (c is Array) or (c as Array).size() < 3 or (c as Array).size() > 4:
			continue
		var bon: bool = true
		for x in (c as Array):
			bon = bon and _nombre(x, 0.0, 1.0)
		if not bon:
			continue
		_mats[nom] = F.matiere(Color(float(c[0]), float(c[1]), float(c[2]), float(c[3]) if (c as Array).size() == 4 else 1.0),
			float(d["rug"]) if _nombre(d.get("rug"), 0.0, 1.0) else 0.85, float(d["metal"]) if _nombre(d.get("metal"), 0.0, 1.0) else 0.0,
			float(d["emission"]) if _nombre(d.get("emission"), 0.0, 8.0) else 0.0)
		if _nombre(d.get("lames"), 0.1, 5.0):
			var ma: StandardMaterial3D = _mats[nom]
			# (« couche » : clins posés à l'horizontale ; un joint debout tous les seize clins)
			var couche: bool = d.get("couche", false) == true
			ma.albedo_texture = _texture_lames(couche)
			ma.uv1_triplanar = true
			ma.uv1_triplanar_sharpness = 8.0
			ma.uv1_scale = (Vector3(0.25, 1.0, 0.25) if couche else Vector3(1.0, 0.5, 1.0)) / (float(d["lames"]) * 4.0)
			ma.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		elif _nombre(d.get("crepi"), 0.2, 20.0):
			var mk: StandardMaterial3D = _mats[nom]
			mk.albedo_texture = _texture_crepi()
			mk.uv1_triplanar = true
			mk.uv1_scale = Vector3.ONE / float(d["crepi"])
			mk.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		elif _nombre(d.get("moellons"), 0.1, 5.0):
			var mm: StandardMaterial3D = _mats[nom]
			mm.albedo_texture = _texture_moellons()
			mm.uv1_triplanar = true
			mm.uv1_triplanar_sharpness = 8.0
			mm.uv1_scale = Vector3.ONE / (float(d["moellons"]) * 4.0)
			mm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


## Enduit ou béton, calculé (« crepi » : côté en m du motif) : grain fin, nuages larges, quelques coulures ; sans raccord.
static var _crepi: ImageTexture = null
static func _texture_crepi() -> ImageTexture:
	if _crepi == null:
		var n: int = 128
		var im: Image = Image.create(n, n, true, Image.FORMAT_RGB8)
		var gr: RandomNumberGenerator = RandomNumberGenerator.new()
		gr.seed = 1936
		var grilles: Array = []
		for cote in [4, 8, 16, 32, 64]:
			var g: PackedFloat32Array = PackedFloat32Array()
			for k in range(cote * cote):
				g.append(gr.randf())
			grilles.append([cote, g])
		var poids: Array = [0.16, 0.14, 0.14, 0.22, 0.34]
		for y in range(n):
			for x in range(n):
				var v: float = 0.0
				for o in range(5):
					var c: int = grilles[o][0]
					var g2: PackedFloat32Array = grilles[o][1]
					var fx: float = float(x) * c / n
					var fy: float = float(y) * c / n
					var i: int = int(fx)
					var j: int = int(fy)
					var u: float = smoothstep(0.0, 1.0, fx - i)
					var w: float = smoothstep(0.0, 1.0, fy - j)
					v += float(poids[o]) * lerpf(lerpf(g2[j * c + i], g2[j * c + (i + 1) % c], u),
						lerpf(g2[((j + 1) % c) * c + i], g2[((j + 1) % c) * c + (i + 1) % c], u), w)
				v = clampf(0.86 + 0.22 * v, 0.0, 1.0)
				im.set_pixel(x, y, Color(v, v, v))
		im.generate_mipmaps()
		_crepi = ImageTexture.create_from_image(im)
	return _crepi


## Bardage à lames verticales, calculé : quatre lames de clartés un peu différentes, joints creux, un joint horizontal.
static var _lames: ImageTexture = null
static var _clins: ImageTexture = null
static func _texture_lames(couche: bool = false) -> ImageTexture:
	if couche:
		if _clins == null:
			var ic: Image = _texture_lames().get_image()
			ic.clear_mipmaps()
			ic.rotate_90(CLOCKWISE)
			ic.generate_mipmaps()
			_clins = ImageTexture.create_from_image(ic)
		return _clins
	if _lames == null:
		var im: Image = Image.create(128, 128, true, Image.FORMAT_RGB8)
		var clartes: Array = [0.96, 0.86, 1.0, 0.90]
		for x in range(128):
			for y in range(128):
				var v: float = clartes[(x / 32 + (1 if y >= 64 else 0) * 2) % 4]
				v *= 0.55 if x % 32 < 3 else (1.0 if x % 32 > 5 else 0.85)
				v *= 0.7 if y % 64 < 1 else 1.0
				im.set_pixel(x, y, Color(v, v, v))
		im.generate_mipmaps()
		_lames = ImageTexture.create_from_image(im)
	return _lames


## Maçonnerie de moellons assisés, calculée : quatre assises de pierres de largeurs inégales, décalées d'une assise à
## l'autre, clartés un peu différentes, joints de mortier plus clairs que la pierre (la teinte de la matière est celle
## du joint ; la pierre en garde 55 à 80 %).
static var _moellons: ImageTexture = null
static func _texture_moellons() -> ImageTexture:
	if _moellons == null:
		var im: Image = Image.create(128, 128, true, Image.FORMAT_RGB8)
		var bords: Array = [[0, 34, 58, 97], [14, 49, 84, 112], [6, 30, 71, 103], [20, 52, 77, 118]]
		var clartes: Array = [0.62, 0.74, 0.56, 0.80, 0.68, 0.59, 0.77]
		for y in range(128):
			var a: int = y / 32
			var b: Array = bords[a]
			for x in range(128):
				var k: int = 0
				var joint: bool = y % 32 < 2
				for i in range(4):
					if x >= int(b[i]):
						k = i + 1
					if x >= int(b[i]) and x < int(b[i]) + 2:
						joint = true
				var v: float = 1.0 if joint else float(clartes[(a * 3 + k * 2) % 7])
				im.set_pixel(x, y, Color(v, v, v))
		im.generate_mipmaps()
		_moellons = ImageTexture.create_from_image(im)
	return _moellons


func _mat(v: Variant) -> String:
	var n: String = _nom(v)
	return n if _mats.has(n) else "defaut"


## Lit l'annexe et pose les édifices sous ce nœud. `seul` ≥ 0 : celui-là seulement, à l'origine (banc de modèle).
func preparer(main: Node, seul: int = -1) -> void:
	name = "Edifices"
	var relief: Object = main.get("relief") if main != null else null
	var brut: PackedByteArray = DonneesStation.octets(FICHIER, "") if DonneesStation.fichiers != null else PackedByteArray()
	if brut.is_empty() or brut.size() > TAILLE_MAX:
		pret = true
		return
	var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not (lu is Dictionary) or not ((lu as Dictionary).get("edifices") is Array):
		push_error("Édifices : annexe mal formée, ignorée")
		pret = true
		return
	_matieres((lu as Dictionary).get("matieres"))
	_main = main
	var rang: int = -1
	for e in ((lu as Dictionary)["edifices"] as Array).slice(0, EDIFICES_MAX):
		rang += 1
		if seul >= 0 and rang != seul:
			continue
		if not (e is Dictionary) or not _nombre((e as Dictionary).get("x"), -100000.0, 100000.0) \
				or not _nombre((e as Dictionary).get("z"), -100000.0, 100000.0) or not ((e as Dictionary).get("pieces") is Array):
			push_error("Édifices : un édifice mal formé écarté")
			continue
		var ctx: Dictionary = {}
		_etapes.append(_etape_debut.bind(e, seul, ctx))
		for p in ((e as Dictionary)["pieces"] as Array).slice(0, PIECES_MAX):
			if p is Dictionary:
				_etapes.append(_etape_piece.bind(p, ctx))
		_etapes.append(_etape_poser.bind(e, seul, ctx, main, relief))
	_etapes.append(_etape_fin)
	# (avec un écran, par étapes : d'un trait, trains et édifices figeaient l'écran de chargement 2,1 s — 28/12/2026)
	if seul >= 0 or main == null or not (DisplayServer.get_name() != "headless" or ReliefBuilder.tranches_forcees):
		_avancer_etapes(1 << 62)


const ETAPES_US: int = 12000
var tranche_us: int = 0              # part élargie derrière l'écran d'attente (porte.gd)
var _etapes: Array = []
var _rang_etape: int = 0


## Étapes jusqu'à l'échéance (une au moins), après les trains : ils lisent le sol avant qu'un rocher le remplace.
func _avancer_etapes(fin_us: int) -> void:
	while _rang_etape < _etapes.size():
		var e: Callable = _etapes[_rang_etape]
		_rang_etape += 1
		var t0: int = Time.get_ticks_usec()
		e.call()
		if Prof.actif:
			Prof.ajouter("édifices %s" % e.get_method(), t0)
		if Time.get_ticks_usec() > fin_us:
			return
	_etapes = []


func _exit_tree() -> void:
	# (scène quittée pendant la pose : le corps en cours n'est pas encore dans l'arbre)
	for e in _etapes.slice(_rang_etape):
		for a in (e as Callable).get_bound_arguments():
			if a is Dictionary and a.get("corps") is StaticBody3D and is_instance_valid(a["corps"]):
				(a["corps"] as StaticBody3D).free()
	_etapes = []
	_finir_sols_rochers(false)


func _etape_debut(d: Dictionary, seul: int, ctx: Dictionary) -> void:
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	ctx["corps"] = corps
	ctx["surfaces"] = {}
	ctx["n"] = 0
	_asc_local = []
	_asc_cabines = []
	_mach_local = []
	_textes_local = []
	_horl_local = []
	_dep_local = []
	_chem_local = []
	_percees_local = []
	_rochers_local = []
	_percees_solides = true
	_pose_ed = Transform3D(Basis(Vector3.UP, -deg_to_rad(float(d["cap"])) if _nombre(d.get("cap"), -360.0, 360.0) else 0.0),
		Vector3(float(d["x"]), float(d["y"]) if seul < 0 and _nombre(d.get("y"), -500.0, 9000.0) else NAN, float(d["z"])))
	_origine_ed = Vector3(float(d["x"]), float(d["y"]) if seul < 0 and _nombre(d.get("y"), -500.0, 9000.0) and not _nombre(d.get("cap"), 0.01, 360.0) else NAN, float(d["z"]))


func _etape_piece(p: Dictionary, ctx: Dictionary) -> void:
	if _piece(p, ctx["surfaces"], ctx["corps"]):
		ctx["n"] += 1


func _etape_poser(d: Dictionary, seul: int, ctx: Dictionary, main: Node, relief: Object) -> void:
	var surfaces: Dictionary = ctx["surfaces"]
	var corps: StaticBody3D = ctx["corps"]
	var n_pieces: int = ctx["n"]
	ctx.erase("corps")
	if n_pieces == 0:
		corps.free()
		return
	var noeud: Node3D = Node3D.new()
	var x: float = d["x"]
	var z: float = d["z"]
	var y: float = 0.0
	if _nombre(d.get("y"), -500.0, 9000.0):
		y = float(d["y"])
	elif relief != null:
		var h: float = float(relief.call("hauteur_sol", x, z))
		y = h if is_finite(h) else 0.0
	if seul >= 0:
		noeud.position = Vector3.ZERO
	else:
		noeud.position = Vector3(x, y, z)
		noeud.rotation.y = -deg_to_rad(float(d["cap"])) if _nombre(d.get("cap"), -360.0, 360.0) else 0.0
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.layers = 1 | Cabin.LAYER_VOIE          # (le Soleil du skieur n'éclaire que cette couche)
	mi.mesh = F.maillage(surfaces, _mats)
	mi.visibility_range_end = PORTEE
	noeud.add_child(mi)
	var tri_rochers: int = 0
	for ro in _rochers_local:
		var mr: MeshInstance3D = MeshInstance3D.new()
		mr.layers = mi.layers
		mr.mesh = ro[0]
		mr.position = ro[1]
		mr.visibility_range_end = PORTEE
		noeud.add_child(mr)
		tri_rochers += int(ro[2])
	noeud.add_child(corps)
	add_child(noeud)
	if not _percees_local.is_empty() and relief != null and seul < 0 and relief.has_method("percer_volume"):
		var boites: Array = []
		for b in _percees_local:
			boites.append(noeud.transform * (b as Transform3D))
		# (rocher solide : il porte à la place du relief de la station, qui ne porte plus dans le volume)
		relief.call("percer_volume", "edifice_%s" % _nom(d.get("cle")), boites, _percees_solides)
	for tx in _textes_local:
		var lab: Label3D = Label3D.new()
		lab.text = tx[1]
		lab.font_size = 96
		lab.pixel_size = float(tx[2]) / 96.0
		lab.modulate = tx[3]
		lab.outline_size = 0
		lab.shaded = not bool(tx[4])
		lab.double_sided = false
		lab.transform = tx[0]
		lab.visibility_range_end = PORTEE
		noeud.add_child(lab)
	for ho in _horl_local:
		var hj: Node3D = Horloge.new()
		hj.name = "Horloge"
		hj.transform = ho[0]
		noeud.add_child(hj)
		hj.preparer(float(ho[1]), _mats.get(ho[2]))
	for a in _asc_local:
		ascenseurs.append([noeud.transform * (a[0] as Vector3), noeud.transform * (a[1] as Vector3), a[2],
			noeud.transform.basis * Vector3(cos(float(a[3])), 0.0, sin(float(a[3])))])
	for ac in _asc_cabines:
		var cab: Node3D = AscenseurCabine.new()
		cab.name = "Ascenseur"
		noeud.add_child(cab)
		var dz: Vector3 = Vector3(cos(float(ac[2])), 0.0, sin(float(ac[2])))
		cab.transform = Transform3D(Basis(Vector3.UP.cross(dz), Vector3.UP, dz), ac[0])
		cab.preparer(main, float(ac[1]), ac[3], y + (ac[0] as Vector3).y, _mats)
		cabines.append(cab)
	if not _mach_local.is_empty():
		var mach: Node3D = MachinerieGare.new()
		mach.name = "Machinerie_%s" % _nom(d.get("cle"))
		noeud.add_child(mach)
		mach.preparer(main, _mats)
		for om in _mach_local:
			if String(om[0]) == "poulie":
				mach.ajouter_poulie(om[1], String(om[2]))
			else:
				mach.ajouter_contrepoids(om[1], String(om[2]))
		machineries.append(mach)
	for ch in _chem_local:
		var mondiaux: Array = []
		for q4 in ch[1]:
			mondiaux.append(noeud.transform * (q4 as Vector3))
		chemins.append([ch[0], mondiaux])
		origine_chemins = noeud.position
	for dp in _dep_local:
		if departs.size() < DEPARTS_MAX:
			var vu: Vector3 = noeud.transform.basis * Vector3(cos(float(dp[1])), 0.0, sin(float(dp[1])))
			departs.append([noeud.transform * (dp[0] as Vector3), atan2(-vu.x, -vu.z), dp[2]])
			if String(dp[3]) != "":
				departs_lignes[String(dp[3])] = [departs[-1][0], departs[-1][1]]
	edifices.append({"cle": _nom(d.get("cle")), "noeud": noeud, "pieces": n_pieces, "triangles": F.triangles(surfaces) + tri_rochers})


func _etape_fin() -> void:
	_finir_sols_rochers(true)
	pret = true
	var resume: Array = []
	for ed in edifices:
		resume.append({"cle": ed["cle"], "pieces": ed["pieces"], "triangles": ed["triangles"]})
	print("CIMES_EDIFICES ", JSON.stringify(resume))


## Boîtes « galeries » d'un rocher → inverses des boîtes (un point p est dedans si |inv · p| ≤ 1 sur les trois axes),
## comme ReliefBuilder.volumes_sans_sol ; boîtes mal formées écartées.
static func _galeries(v: Variant) -> Array:
	var inv: Array = []
	if not (v is Array):
		return inv
	for b in (v as Array).slice(0, 16):
		if not (b is Array) or not ((b as Array).size() in [6, 7]):
			continue
		var bon: bool = true
		for x in (b as Array):
			bon = bon and _nombre(x, -400.0, 700.0)
		if not bon or float(b[1]) <= float(b[0]) or float(b[3]) <= float(b[2]) or float(b[5]) <= float(b[4]):
			continue
		# (septième valeur : la boîte tourne de ce cap autour de la verticale de son centre, comme une pièce « boite »)
		var tour: Basis = Basis(Vector3.UP, -deg_to_rad(float(b[6]))) if (b as Array).size() == 7 and absf(float(b[6])) <= 360.0 else Basis.IDENTITY
		inv.append(Transform3D(tour * Basis(Vector3((float(b[1]) - float(b[0])) * 0.5, 0, 0), Vector3(0, (float(b[3]) - float(b[2])) * 0.5, 0),
			Vector3(0, 0, (float(b[5]) - float(b[4])) * 0.5)), Vector3((float(b[0]) + float(b[1])) * 0.5, (float(b[2]) + float(b[3])) * 0.5,
			(float(b[4]) + float(b[5])) * 0.5)).affine_inverse())
	return inv


## Emprises en plan des pièces bâties des édifices (boîtes, toits, prismes, cylindres, coupoles, percements), lues dans
## l'annexe sans rien construire : le domaine plante ses panneaux et ses jalons AVANT que les édifices soient posés, et
## ne doit rien mettre dans une halle ou sur une terrasse. `sol` : hauteur du sol affiché en (x, z), pour les édifices
## sans altitude propre. [[centre (monde), rayon, [[centre, axe x (monde), demi-largeur x, demi-largeur z, bas, haut]…]]…]
static func emprises(sol: Callable) -> Array:
	var out: Array = []
	var brut: PackedByteArray = DonneesStation.octets(FICHIER, "") if DonneesStation.fichiers != null else PackedByteArray()
	if brut.is_empty() or brut.size() > TAILLE_MAX:
		return out
	var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not (lu is Dictionary) or not ((lu as Dictionary).get("edifices") is Array):
		return out
	for e in ((lu as Dictionary)["edifices"] as Array).slice(0, EDIFICES_MAX):
		if not (e is Dictionary) or not _nombre((e as Dictionary).get("x"), -100000.0, 100000.0) \
				or not _nombre((e as Dictionary).get("z"), -100000.0, 100000.0) or not ((e as Dictionary).get("pieces") is Array):
			continue
		var d: Dictionary = e
		var o: Vector2 = Vector2(float(d["x"]), float(d["z"]))
		var y: float = float(d["y"]) if _nombre(d.get("y"), -500.0, 9000.0) else float(sol.call(o.x, o.y))
		var b: Basis = Basis(Vector3.UP, -deg_to_rad(float(d["cap"])) if _nombre(d.get("cap"), -360.0, 360.0) else 0.0)
		var rects: Array = []
		var rayon: float = 0.0
		for p in (d["pieces"] as Array).slice(0, PIECES_MAX):
			if not (p is Dictionary) or not ((p as Dictionary).get("f") is String):
				continue
			var c: Variant = _v3((p as Dictionary).get("c"), -400.0, 400.0)
			if c == null:
				continue
			var demi: Vector2 = Vector2.ZERO
			var h: float = 0.0
			var bp: Basis = Basis.IDENTITY
			var dc: Vector3 = Vector3.ZERO           # centre de l'emprise, depuis c
			match String(p["f"]):
				"boite", "percement", "toit":
					var t: Variant = _v3(p.get("t"), 0.01, 300.0)
					if t == null:
						continue
					demi = Vector2(t.x, t.z) * 0.5
					h = t.y
					if String(p["f"]) != "toit" and _nombre(p.get("cap"), -360.0, 360.0):
						bp = Basis(Vector3.UP, -deg_to_rad(float(p["cap"])))
				"cylindre", "coupole":
					if not _nombre(p.get("r"), 0.02, 100.0):
						continue
					var r: float = maxf(float(p["r"]), float(p["r2"]) if _nombre(p.get("r2"), 0.0, 100.0) else 0.0)
					demi = Vector2(r, r)
					h = float(p["h"]) if _nombre(p.get("h"), 0.01, 300.0) else r
				"prisme":
					if not (p.get("pts") is Array) or (p["pts"] as Array).size() < 3 or (p["pts"] as Array).size() > 32:
						continue
					var bb: Rect2 = Rect2()
					var premier: bool = true
					var h_max: float = float(p["h"]) if _nombre(p.get("h"), 0.01, 300.0) else 0.0
					var bon: bool = true
					for q in (p["pts"] as Array):
						if not (q is Array) or (q as Array).size() < 2 or not _nombre(q[0], -400.0, 400.0) or not _nombre(q[1], -400.0, 400.0):
							bon = false
							break
						bb = Rect2(float(q[0]), float(q[1]), 0.0, 0.0) if premier else bb.expand(Vector2(float(q[0]), float(q[1])))
						premier = false
						if (q as Array).size() > 2 and _nombre(q[2], 0.01, 300.0):
							h_max = maxf(h_max, float(q[2]))
					if not bon:
						continue
					demi = bb.size * 0.5
					dc = Vector3(bb.get_center().x, 0.0, bb.get_center().y)
					h = h_max
				_:
					continue
			if maxf(demi.x, demi.y) < 0.5:
				continue
			var cl: Vector3 = b * ((c as Vector3) + bp * dc)
			var ul: Vector3 = b * (bp * Vector3.RIGHT)
			rects.append([o + Vector2(cl.x, cl.z), Vector2(ul.x, ul.z), demi.x, demi.y, y + (c as Vector3).y, y + (c as Vector3).y + h])
			rayon = maxf(rayon, Vector2(cl.x, cl.z).length() + demi.length())
		if not rects.is_empty():
			out.append([o, rayon, rects])
	return out


## Volume percé dans le relief de la station par un rocher : `pc` [x0, x1, z0, z1] (repère de l'édifice), de y0 à y1.
func _percer(pc: Variant, y0: float, y1: float, solide: bool) -> void:
	if not (pc is Array) or (pc as Array).size() != 4:
		return
	for v in (pc as Array):
		if not _nombre(v, -400.0, 400.0):
			return
	if float(pc[1]) <= float(pc[0]) or float(pc[3]) <= float(pc[2]):
		return
	_percees_solides = _percees_solides and solide
	_percees_local.append(Transform3D(Basis(Vector3((float(pc[1]) - float(pc[0])) * 0.5, 0, 0), Vector3(0, (y1 - y0) * 0.5, 0),
		Vector3(0, 0, (float(pc[3]) - float(pc[2])) * 0.5)), Vector3((float(pc[0]) + float(pc[1])) * 0.5, (y0 + y1) * 0.5,
		(float(pc[2]) + float(pc[3])) * 0.5)))


## Hauteurs d'une pièce « relief » menées, sur `fondu` m depuis ses quatre bords, au relief affiché de la station.
func _fondre_relief(hs: PackedFloat32Array, nx: int, nz: int, pas: float, c: Vector3, fondu: float) -> void:
	var relief: Object = _main.get("relief") if _main != null else null
	if relief == null or not is_finite(_pose_ed.origin.y):
		return
	for j in range(nz):
		for i in range(nx):
			var d: float = float(mini(mini(i, nx - 1 - i), mini(j, nz - 1 - j))) * pas
			if d >= fondu or hs[j * nx + i] < 0.0:
				continue
			var x: Vector3 = Vector3((i - (nx - 1) * 0.5) * pas, 0.0, (j - (nz - 1) * 0.5) * pas) + c
			var o: Vector3 = _pose_ed * x
			var h: float = float(relief.call("hauteur_relief", o.x, o.z)) - _pose_ed.origin.y - c.y + 0.03
			hs[j * nx + i] = maxf(lerpf(h, hs[j * nx + i], smoothstep(0.0, fondu, d)), 0.0)


## Ce terrain est connu de tout ce qui demande la hauteur du sol (skieurs, dépose, bancs) : ReliefBuilder.hauteur_sol.
func _poser_sol(hs: PackedFloat32Array, nx: int, nz: int, pas: float, c: Vector3) -> void:
	var relief: Object = _main.get("relief") if _main != null else null
	if relief == null or not is_finite(_pose_ed.origin.y) or not relief.has_method("poser_sol_edifice"):
		return
	var pose: Transform3D = Transform3D(_pose_ed.basis, _pose_ed * (c - Vector3((nx - 1) * pas * 0.5, 0.0, (nz - 1) * pas * 0.5)))
	relief.call("poser_sol_edifice", "%.1f,%.1f" % [pose.origin.x, pose.origin.z], pose, nx, nz, pas, hs.duplicate())


## Normale de la surface au point `q` (repère du premier nœud) : pentes centrées des quatre nœuds voisins, mêlées.
static func _normale_lisse(hs: PackedFloat32Array, nx: int, nz: int, pas: float, q: Vector3) -> Vector3:
	var i: int = clampi(floori(q.x / pas), 0, nx - 2)
	var j: int = clampi(floori(q.z / pas), 0, nz - 2)
	var u: float = clampf(q.x / pas - i, 0.0, 1.0)
	var v: float = clampf(q.z / pas - j, 0.0, 1.0)
	var g: Vector2 = Vector2.ZERO
	for k in range(4):
		var a: int = i + (k & 1)
		var b: int = j + (k >> 1)
		var w: float = (u if k & 1 else 1.0 - u) * (v if k >> 1 else 1.0 - v)
		var h: float = hs[b * nx + a]
		var x0: float = hs[b * nx + maxi(a - 1, 0)]
		var x1: float = hs[b * nx + mini(a + 1, nx - 1)]
		var z0: float = hs[maxi(b - 1, 0) * nx + a]
		var z1: float = hs[mini(b + 1, nz - 1) * nx + a]
		g += w * Vector2((x1 if x1 >= 0.0 else h) - (x0 if x0 >= 0.0 else h), (z1 if z1 >= 0.0 else h) - (z0 if z0 >= 0.0 else h)) / (2.0 * pas)
	return Vector3(-g.x, 1.0, -g.y).normalized()


## Pièce « rocher » (voir en tête) : maillage et collision (le maillage lui-même). Faux si elle est mal formée.
## Bord d'un rocher fondu dans le terrain AFFICHÉ (maille fine du PC ou grille large de la version légère : seule la
## station ouverte la connaît) : sur FONDU m, coins arrondis, hauteurs et normales passent de l'un à l'autre ; la part du
## rocher va dans l'alpha des sommets, et le nuanceur fond de même les teintes.
const FONDU: float = 28.0
const FONDU_COIN: float = 60.0
var _pose_ed: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, NAN, 0.0))      # le même, tourné de son cap
var _origine_ed: Vector3 = Vector3(0.0, NAN, 0.0)      # édifice en cours (NAN : sans altitude propre, pas de fondu)


func _fondre(v: PackedVector3Array, n: PackedVector3Array, t: PackedColorArray, c: Vector3, pc: Variant) -> void:
	var relief: Object = _main.get("relief") if _main != null else null
	if relief == null or not is_finite(_origine_ed.y) or not (pc is Array) or (pc as Array).size() != 4:
		return
	var o: Vector3 = _origine_ed + c
	for k in range(v.size()):
		var dx: float = minf(v[k].x - float(pc[0]), float(pc[1]) - v[k].x)
		var dz: float = minf(v[k].z - float(pc[2]), float(pc[3]) - v[k].z)
		var d: float = minf(dx, dz)
		if dx < FONDU_COIN and dz < FONDU_COIN:
			d = minf(d, FONDU_COIN - Vector2(FONDU_COIN - dx, FONDU_COIN - dz).length())
		if d >= FONDU:
			continue
		var w: float = smoothstep(0.0, FONDU, d - 0.5)
		var h: float = float(relief.call("hauteur_sol", o.x + v[k].x, o.z + v[k].z))
		if not is_finite(h):
			continue
		v[k].y = lerpf(h - o.y, v[k].y, w)
		n[k] = (relief.call("normale_sol", o.x + v[k].x, o.z + v[k].z) as Vector3).lerp(n[k], w).normalized()
		t[k].a = w


## Terrain autour d'un rocher : la teinte de la station y est presque noire dans les parois (ombre comptée deux fois) ; la
## roche y est ramenée au gris-brun du granite jusqu'à ECLAIRCI m, en fondu. La neige (bleutée) n'est pas touchée.
const ECLAIRCI: float = 1500.0


func _eclaircir_roche(tex: ImageTexture, centre: Vector2) -> void:
	if tex.has_meta("roche_eclaircie"):
		return
	tex.set_meta("roche_eclaircie", true)
	var im: Image = tex.get_image()
	if im == null or im.is_empty() or im.is_compressed():
		return
	var mips: bool = im.has_mipmaps()
	var pas: Vector2 = Vector2(ReliefDonnees.X_EST - ReliefDonnees.X_OUEST, ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD) / Vector2(im.get_size())
	if pas.x <= 0.0 or pas.y <= 0.0:
		return
	var q: Vector2 = (centre - Vector2(ReliefDonnees.X_OUEST, ReliefDonnees.Z_NORD)) / pas
	var zone: Rect2i = Rect2i(Vector2i(q - Vector2.ONE * ECLAIRCI / pas), Vector2i(Vector2.ONE * 2.0 * ECLAIRCI / pas)).intersection(Rect2i(Vector2i.ZERO, im.get_size()))
	for j in range(zone.position.y, zone.end.y):
		for i in range(zone.position.x, zone.end.x):
			var f: float = 1.0 - smoothstep(ECLAIRCI * 0.4, ECLAIRCI, ((Vector2(i, j) + Vector2(0.5, 0.5) - q) * pas).length())
			var col: Color = im.get_pixel(i, j)
			f *= clampf((1.05 - col.b / maxf(col.r, 0.01)) / 0.14, 0.0, 1.0)
			if f > 0.0:
				im.set_pixel(i, j, col.lerp(Color(0.545, 0.515, 0.475), f * 0.9))
	if mips:
		im.generate_mipmaps()
	tex.update(im)


## Matière du rocher : `ortho`, teinte du terrain de la station (ou rien) pour les bords fondus ; `dorure`, part des coulées ocre.
static func _matiere_rocher(ortho: Variant, dorure: float) -> ShaderMaterial:
	var sh: Shader = Shader.new()
	sh.code = SHADER_ROCHER
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("gamma", ReliefBuilder.GAMMA_WEB if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0)
	mat.set_shader_parameter("leger", 1.0 if PerfManager.allege else 0.0)
	mat.set_shader_parameter("dorure", dorure)
	if ortho is Texture2D:
		mat.set_shader_parameter("ortho", ortho)
		mat.set_shader_parameter("emprise_ortho", Vector4(ReliefDonnees.X_OUEST, ReliefDonnees.Z_NORD, ReliefDonnees.X_EST, ReliefDonnees.Z_SUD))
		mat.set_shader_parameter("avec_ortho", 1.0)
	return mat


## Terrain au mètre à bord fondu (pièce « relief » à « fondu ») : une seule surface lisse, avec la matière des rochers —
## la neige y tient selon la pente, bord irrégulier au point près, et sur la bande fondue c'est la loi et la teinte du
## terrain de la station. (Avant : triangles plats de deux matières, « grandes facettes », 30/12/2026.)
func _terrain_fondu(hs: PackedFloat32Array, nx: int, nz: int, pas: float, c: Vector3, fondu: float, neige: bool = false) -> void:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var t: PackedColorArray = PackedColorArray()
	var ind: PackedInt32Array = PackedInt32Array()
	v.resize(nx * nz)
	n.resize(nx * nz)
	t.resize(nx * nz)
	var o: Vector3 = Vector3(-(nx - 1) * pas * 0.5, 0.0, -(nz - 1) * pas * 0.5)
	for j in range(nz):
		for i in range(nx):
			var k: int = j * nx + i
			var q: Vector3 = Vector3(i * pas, hs[k], j * pas)
			var nrm: Vector3 = _normale_lisse(hs, nx, nz, pas, q)
			v[k] = o + q
			n[k] = nrm
			# creux et bosses à 3 mailles : les creux gardent la neige et l'ombre
			var m: float = 0.0
			for w in [[-3, 0], [3, 0], [0, -3], [0, 3]]:
				m += maxf(hs[clampi(j + int(w[1]), 0, nz - 1) * nx + clampi(i + int(w[0]), 0, nx - 1)], 0.0) * 0.25
			var creux: float = clampf((m - hs[k]) / (3.0 * pas), -1.0, 1.0)
			var d: float = float(mini(mini(i, nx - 1 - i), mini(j, nz - 1 - j))) * pas
			t[k] = Color(clampf(0.5 + (_bruit(v[k] / 5.0) - 0.5) * 0.7 - creux * 0.25, 0.0, 1.0), 1.0 - 0.45 * maxf(creux, 0.0),
				clampf((nrm.y - PLAT_NY) / 0.34 + 0.5 + creux * 0.6, 0.0, 1.0), clampf(d / fondu, 0.0, 1.0))
	for j in range(nz - 1):
		for i in range(nx - 1):
			var a: int = j * nx + i
			if minf(minf(hs[a], hs[a + 1]), minf(hs[a + nx], hs[a + nx + 1])) >= 0.0:
				ind.append_array([a, a + 1, a + nx + 1, a, a + nx + 1, a + nx])
	if ind.is_empty():
		return
	var tab: Array = []
	tab.resize(Mesh.ARRAY_MAX)
	tab[Mesh.ARRAY_VERTEX] = v
	tab[Mesh.ARRAY_NORMAL] = n
	tab[Mesh.ARRAY_COLOR] = t
	tab[Mesh.ARRAY_INDEX] = ind
	var mesh: ArrayMesh = ArrayMesh.new()
	var relief: Object = _main.get("relief") if _main != null else null
	# (terrain en neige : la neige de la station elle-même, pas celle des rochers)
	if neige and relief != null and is_finite(_pose_ed.origin.y) and relief.has_method("materiau_neige_edifice"):
		var uv: PackedVector2Array = PackedVector2Array()
		for q in v:
			var w: Vector3 = _pose_ed * (q + c)
			uv.append(ReliefBuilder.uv_terrain(w.x, w.z))
		tab[Mesh.ARRAY_TEX_UV] = uv
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tab)
		mesh.surface_set_material(0, relief.call("materiau_neige_edifice"))
		_rochers_local.append([mesh, c, ind.size() / 3])
		return
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tab)
	mesh.surface_set_material(0, _matiere_rocher(relief.get("_tex_ortho") if relief != null and is_finite(_pose_ed.origin.y) else null, 0.35))
	_rochers_local.append([mesh, c, ind.size() / 3])


static func _carte_solide(hs: PackedFloat32Array, nx: int, nz: int, pas: float, c: Vector3, corps: StaticBody3D) -> void:
	var carte: HeightMapShape3D = HeightMapShape3D.new()
	carte.map_width = nx
	carte.map_depth = nz
	var hc: PackedFloat32Array = hs.duplicate()
	for k in range(hc.size()):
		hc[k] = maxf(hc[k], 0.0) / pas
	carte.map_data = hc
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = carte
	cs.position = c
	cs.scale = Vector3(pas, pas, pas)
	corps.add_child(cs)


## (de 30 m sous la base du rocher à 30 m au-dessus de son plus haut point)
func _percer_relief(pc: Variant, hs: PackedFloat32Array, c: Vector3, solide: bool) -> void:
	var y1: float = c.y + 30.0
	for h in hs:
		y1 = maxf(y1, c.y + h + 30.0)
	_percer(pc, c.y - 30.0, y1, solide)


func _rocher(p: Dictionary, c: Vector3, solide: bool, corps: StaticBody3D) -> bool:
	var lo: Variant = _v3(p.get("lo"), -600.0, 600.0)
	var hi: Variant = _v3(p.get("hi"), -600.0, 600.0)
	var e: Variant = p.get("leger") if PerfManager.allege and p.get("leger") is Dictionary else p.get("complet")
	if lo == null or hi == null or not (e is Dictionary) or not ((e as Dictionary).get("d") is String) \
			or not _nombre((e as Dictionary).get("nv"), 3.0, 65535.0) or not _nombre((e as Dictionary).get("nt"), 1.0, float(ROCHER_TRI_MAX)):
		return false
	var nv: int = int(e["nv"])
	var nt: int = int(e["nt"])
	var brut: PackedByteArray = Marshalls.base64_to_raw(e["d"]).decompress(nv * 12 + nt * 6, FileAccess.COMPRESSION_DEFLATE)
	if brut.size() != nv * 12 + nt * 6:
		return false
	var ech: Vector3 = ((hi as Vector3) - (lo as Vector3)) / 65535.0
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var t: PackedColorArray = PackedColorArray()
	var ind: PackedInt32Array = PackedInt32Array()
	v.resize(nv)
	n.resize(nv)
	t.resize(nv)
	ind.resize(nt * 3)
	for k in range(nv):
		v[k] = (lo as Vector3) + ech * Vector3(brut.decode_u16(k * 6), brut.decode_u16(k * 6 + 2), brut.decode_u16(k * 6 + 4))
		var a: int = nv * 6 + k * 3
		n[k] = Vector3(brut.decode_s8(a), brut.decode_s8(a + 1), brut.decode_s8(a + 2)).normalized()
		a = nv * 9 + k * 3
		t[k] = Color(brut[a] / 255.0, brut[a + 1] / 255.0, brut[a + 2] / 255.0)
	_fondre(v, n, t, c, p.get("percer"))
	var base: int = nv * 12
	for k in range(nt * 3):
		var i: int = brut.decode_u16(base + k * 2)
		if i >= nv:
			return false
		ind[k] = i
	var tab: Array = []
	tab.resize(Mesh.ARRAY_MAX)
	tab[Mesh.ARRAY_VERTEX] = v
	tab[Mesh.ARRAY_NORMAL] = n
	tab[Mesh.ARRAY_COLOR] = t
	tab[Mesh.ARRAY_INDEX] = ind
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tab)
	var relief: Object = _main.get("relief") if _main != null else null
	var ortho: Variant = relief.get("_tex_ortho") if relief != null and is_finite(_origine_ed.y) else null
	if ortho is ImageTexture:
		_eclaircir_roche(ortho as ImageTexture, Vector2(_origine_ed.x + c.x, _origine_ed.z + c.z))
	mesh.surface_set_material(0, _matiere_rocher(ortho, 1.0))
	_rochers_local.append([mesh, c, nt])
	if solide:
		var faces: PackedVector3Array = PackedVector3Array()
		faces.resize(nt * 3)
		for k in range(nt * 3):
			faces[k] = v[ind[k]]
		var forme: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		forme.backface_collision = true
		forme.set_faces(faces)
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = forme
		cs.position = c
		corps.add_child(cs)
		if _main != null and _main.get("relief") != null and is_finite(_pose_ed.origin.y):
			# (son dessus, relevé tous les mètres hors du fil principal, devient un sol connu du jeu : _etape_fin)
			var nx: int = clampi(ceili((hi as Vector3).x - (lo as Vector3).x) + 1, 2, 1200)
			var nz: int = clampi(ceili((hi as Vector3).z - (lo as Vector3).z) + 1, 2, 1200)
			var o: Vector3 = lo
			var res: Array = [PackedFloat32Array(), 0]
			var pose: Transform3D = Transform3D(_pose_ed.basis, _pose_ed * (c + o))
			_sols_rochers.append([WorkerThreadPool.add_task(func() -> void: _dessus_rocher(faces, o, nx, nz, res)), pose, nx, nz, res])
	_percer(p.get("percer"), c.y + (lo as Vector3).y - 30.0, c.y + (hi as Vector3).y + 30.0, solide)
	return true


## Dessus d'un rocher sur une grille d'un mètre (rayon vertical venu du ciel : la face la plus haute), au-dessus de `o` ;
## négatif là où il n'y a pas de rocher. `res` : [hauteurs, durée en µs].
var _sols_rochers: Array = []            # [tâche, repère, nx, nz, résultat]


static func _dessus_rocher(faces: PackedVector3Array, o: Vector3, nx: int, nz: int, res: Array) -> void:
	var t0: int = Time.get_ticks_usec()
	var hs: PackedFloat32Array = PackedFloat32Array()
	hs.resize(nx * nz)
	hs.fill(-1.0)
	for k in range(0, faces.size(), 3):
		var a: Vector3 = faces[k] - o
		var b: Vector3 = faces[k + 1] - o
		var c: Vector3 = faces[k + 2] - o
		var det: float = (b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z)
		if absf(det) < 1e-6:
			continue
		var i1: int = mini(floori(maxf(a.x, maxf(b.x, c.x)) + 1e-4), nx - 1)
		var j1: int = mini(floori(maxf(a.z, maxf(b.z, c.z)) + 1e-4), nz - 1)
		for j in range(maxi(ceili(minf(a.z, minf(b.z, c.z)) - 1e-4), 0), j1 + 1):
			for i in range(maxi(ceili(minf(a.x, minf(b.x, c.x)) - 1e-4), 0), i1 + 1):
				var u: float = ((i - a.x) * (c.z - a.z) - (c.x - a.x) * (j - a.z)) / det
				var v: float = ((b.x - a.x) * (j - a.z) - (i - a.x) * (b.z - a.z)) / det
				if u >= -1e-3 and v >= -1e-3 and u + v <= 1.001:
					var h: float = maxf(a.y + (b.y - a.y) * u + (c.y - a.y) * v, 0.0)
					if h > hs[j * nx + i]:
						hs[j * nx + i] = h
	res[0] = hs
	res[1] = Time.get_ticks_usec() - t0


func _finir_sols_rochers(poser: bool) -> void:
	var relief: Object = _main.get("relief") if _main != null and is_instance_valid(_main) else null
	for s in _sols_rochers:
		var t0: int = Time.get_ticks_usec()
		WorkerThreadPool.wait_for_task_completion(s[0])
		if not poser or relief == null or not relief.has_method("poser_sol_edifice"):
			continue
		var pose: Transform3D = s[1]
		relief.call("poser_sol_edifice", "%.1f,%.1f" % [pose.origin.x, pose.origin.z], pose, s[2], s[3], 1.0, s[4][0])
		print("[Édifices] dessus d'un rocher connu du jeu : %d x %d m, %d ms hors du fil principal, %d ms sur lui" % [s[2], s[3], int(s[4][1]) / 1000, (Time.get_ticks_usec() - t0) / 1000])
	_sols_rochers = []


## Une pièce : ses faces dans `surfaces`, sa forme de collision dans `corps`. Faux si elle est mal formée.
func _piece(p: Dictionary, surfaces: Dictionary, corps: StaticBody3D) -> bool:
	var c: Variant = _v3(p.get("c"), -400.0, 400.0)
	if c == null or not (p.get("f") is String):
		return false
	var m: RefCounted = F.surf(surfaces, _mat(p.get("m")))
	var solide: bool = p.get("solide", true) != false
	# (une vitre arrête, même si la station ne l'a pas dit : on passait à travers, retour d'essai du 01/01/2027 ;
	# « franchissable » : true pour un vantail qu'on traverse)
	var mv: Variant = _mats.get(_mat(p.get("m")))
	var verre: bool = mv is StandardMaterial3D and (mv as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA \
			and p.get("franchissable", false) != true
	solide = solide or verre
	match String(p["f"]):
		"boite":
			var t: Variant = _v3(p.get("t"), 0.01, 300.0)
			if t == null:
				return false
			var x: Transform3D = Transform3D(Basis(Vector3.UP, -deg_to_rad(float(p["cap"])) if _nombre(p.get("cap"), -360.0, 360.0) else 0.0), c)
			if p.get("vu", true) != false:
				F.boite(m, Vector3(-t.x * 0.5, 0.0, -t.z * 0.5), Vector3(t.x * 0.5, t.y, t.z * 0.5), x)
			if solide:
				var forme: BoxShape3D = BoxShape3D.new()
				forme.size = t
				var cs: CollisionShape3D = CollisionShape3D.new()
				cs.shape = forme
				cs.transform = x * Transform3D(Basis.IDENTITY, Vector3(0.0, t.y * 0.5, 0.0))
				corps.add_child(cs)
		"cylindre":
			if not _nombre(p.get("r"), 0.02, 100.0) or not _nombre(p.get("h"), 0.01, 300.0):
				return false
			var r2: float = float(p["r2"]) if _nombre(p.get("r2"), 0.0, 100.0) else float(p["r"])
			var cotes: int = clampi(int(p["cotes"]), 6, 48) if _nombre(p.get("cotes"), 6.0, 48.0) else 28
			F.cylindre(m, Transform3D(Basis.IDENTITY, c), float(p["r"]), r2, 0.0, float(p["h"]), cotes)
			if solide:
				var cyl: CylinderShape3D = CylinderShape3D.new()
				cyl.radius = maxf(float(p["r"]), r2)
				cyl.height = float(p["h"])
				var cs2: CollisionShape3D = CollisionShape3D.new()
				cs2.shape = cyl
				cs2.position = (c as Vector3) + Vector3(0.0, float(p["h"]) * 0.5, 0.0)
				corps.add_child(cs2)
		"prisme":
			# volume droit sur un contour quelconque, toit à une ou plusieurs pentes (une hauteur par sommet)
			var ct: PackedVector2Array = PackedVector2Array()
			var ht: Array = []
			var bt: Array = []                          # (4e valeur d'un sommet : dessous en pente, au-dessus de c.y)
			if not (p.get("pts") is Array) or (p["pts"] as Array).size() < 3 or (p["pts"] as Array).size() > 32:
				return false
			for q5 in (p["pts"] as Array):
				if not (q5 is Array) or (q5 as Array).size() < 2 or not _nombre(q5[0], -400.0, 400.0) or not _nombre(q5[1], -400.0, 400.0):
					return false
				var hq: Variant = q5[2] if (q5 as Array).size() > 2 else p.get("h")
				if not _nombre(hq, 0.01, 300.0):
					return false
				ct.append(Vector2(float(q5[0]), float(q5[1])))
				ht.append(float(hq))
				bt.append(minf(float(q5[3]), float(hq)) if (q5 as Array).size() > 3 and _nombre(q5[3], 0.0, 300.0) else 0.0)
			var it: PackedInt32Array = Geometry2D.triangulate_polygon(ct)
			if it.is_empty():
				return false
			var md: RefCounted = F.surf(surfaces, _mat(p.get("dessus", p.get("m"))))
			var bas := func(k: int) -> Vector3: return (c as Vector3) + Vector3(ct[k].x, float(bt[k]), ct[k].y)
			var haut := func(k: int) -> Vector3: return (c as Vector3) + Vector3(ct[k].x, float(ht[k]), ct[k].y)
			var faces: PackedVector3Array = PackedVector3Array()
			for k in range(0, it.size(), 3):
				F.tri_vers(md, haut.call(it[k]), haut.call(it[k + 1]), haut.call(it[k + 2]), Vector3.UP)
				F.tri_vers(m, bas.call(it[k]), bas.call(it[k + 1]), bas.call(it[k + 2]), Vector3.DOWN)
				faces.append_array([haut.call(it[k]), haut.call(it[k + 1]), haut.call(it[k + 2])])
			var sens: float = -1.0 if Geometry2D.is_polygon_clockwise(ct) else 1.0
			for k in range(ct.size()):
				var k1: int = (k + 1) % ct.size()
				var ar: Vector2 = ct[k1] - ct[k]
				F.quad_vers(m, bas.call(k), bas.call(k1), haut.call(k1), haut.call(k), Vector3(ar.y, 0.0, -ar.x) * sens)
				faces.append_array([bas.call(k), bas.call(k1), haut.call(k1), bas.call(k), haut.call(k1), haut.call(k)])
			if solide:
				var cc: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
				cc.backface_collision = true
				cc.set_faces(faces)
				var cs5: CollisionShape3D = CollisionShape3D.new()
				cs5.shape = cc
				corps.add_child(cs5)
		"barre":
			# barre ou câble droit de c à b (haubans, câbles de suspension) : sans collision
			var b: Variant = _v3(p.get("b"), -400.0, 400.0)
			if b == null or not _nombre(p.get("r"), 0.005, 5.0) or ((b as Vector3) - (c as Vector3)).length() < 0.05:
				return false
			var axe: Vector3 = ((b as Vector3) - (c as Vector3))
			var y: Vector3 = axe.normalized()
			var x0: Vector3 = (Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).cross(y).normalized()
			var bz: Basis = Basis(x0, y, x0.cross(y))
			var se: Variant = p.get("t")
			if se is Array and (se as Array).size() == 2 and _nombre(se[0], 0.01, 40.0) and _nombre(se[1], 0.01, 5.0):
				# (profilé : largeur en travers, hauteur dans le plan vertical de la barre)
				F.boite(m, Vector3(-float(se[0]) * 0.5, 0.0, -float(se[1]) * 0.5), Vector3(float(se[0]) * 0.5, axe.length(), float(se[1]) * 0.5), Transform3D(bz, c))
				return true
			F.cylindre(m, Transform3D(bz, c), float(p["r"]), float(p["r"]), 0.0, axe.length(),
				clampi(int(p["cotes"]), 6, 48) if _nombre(p.get("cotes"), 6.0, 48.0) else (6 if float(p["r"]) < 0.25 else 24))
		"relief":
			# rocher levé finement (aiguille, piton) : hauteurs au-dessus de c, rangées du nord au sud, d'ouest en est ;
			# une valeur négative est un trou (le relief de la station y reste seul). Facettes peu pentues : « m_plat ».
			var nn: Variant = p.get("n")
			var hh: Variant = p.get("h")
			if not (nn is Array) or (nn as Array).size() != 2 or not _nombre(nn[0], 2.0, 600.0) or not _nombre(nn[1], 2.0, 600.0) \
					or float(nn[0]) * float(nn[1]) > 40000.0:
				return false
			var nx: int = int(nn[0])
			var nz: int = int(nn[1])
			if not _nombre(p.get("pas"), 0.25, 20.0) or not (hh is Array) or (hh as Array).size() != nx * nz:
				return false
			var pas_r: float = p["pas"]
			var hs: PackedFloat32Array = PackedFloat32Array()
			hs.resize(nx * nz)
			for k in range(nx * nz):
				if not _nombre(hh[k], -1.0, 600.0):
					return false
				hs[k] = float(hh[k])
			# (« fondu » : largeur en m de la bande où le bord rejoint le relief AFFICHÉ de la station, fin ou large)
			var fondu: bool = _nombre(p.get("fondu"), 1.0, 60.0)
			if fondu:
				_fondre_relief(hs, nx, nz, pas_r, c, float(p["fondu"]))
			if solide:
				_poser_sol(hs, nx, nz, pas_r, c)
			if fondu and not (p.get("galeries") is Array):
				_terrain_fondu(hs, nx, nz, pas_r, c, float(p["fondu"]), p.get("m") == "mv_neige")
				if solide:
					_carte_solide(hs, nx, nz, pas_r, c, corps)
				_percer_relief(p.get("percer"), hs, c, solide)
				return true
			var plat: RefCounted = F.surf(surfaces, _mat(p.get("m_plat", p.get("m"))))
			var autre: RefCounted = F.surf(surfaces, _mat(p.get("m_variante", p.get("m"))))
			var o: Vector3 = (c as Vector3) - Vector3((nx - 1) * pas_r * 0.5, 0.0, (nz - 1) * pas_r * 0.5)
			var gal: Array = _galeries(p.get("galeries"))
			var faces: PackedVector3Array = PackedVector3Array()
			var ny: PackedFloat32Array = _pentes_relief(hs, nx, nz, pas_r) if gal.is_empty() else PackedFloat32Array()
			for j in range(nz - 1):
				for i in range(nx - 1):
					var k00: int = j * nx + i
					var h00: float = hs[j * nx + i]
					var h10: float = hs[j * nx + i + 1]
					var h01: float = hs[(j + 1) * nx + i]
					var h11: float = hs[(j + 1) * nx + i + 1]
					if h00 < 0.0 or h10 < 0.0 or h01 < 0.0 or h11 < 0.0:
						continue
					var q00: Vector3 = o + Vector3(i * pas_r, h00, j * pas_r)
					var q10: Vector3 = o + Vector3((i + 1) * pas_r, h10, j * pas_r)
					var q01: Vector3 = o + Vector3(i * pas_r, h01, (j + 1) * pas_r)
					var q11: Vector3 = o + Vector3((i + 1) * pas_r, h11, (j + 1) * pas_r)
					for t3 in [[q00, q10, q11], [q00, q11, q01]]:
						var nrm: Vector3 = ((t3[1] as Vector3) - (t3[0] as Vector3)).cross((t3[2] as Vector3) - (t3[0] as Vector3)).normalized()
						var g: Vector3 = ((t3[0] as Vector3) + (t3[1] as Vector3) + (t3[2] as Vector3)) / 3.0
						var raide: RefCounted = autre if _bruit(Vector3(g.x / 7.0, g.y / 26.0, g.z / 7.0)) > 0.56 else m
						if gal.is_empty():
							var v3: Vector3 = Vector3(ny[k00], ny[k00 + nx + 1], ny[k00 + nx]) if t3[2] == q01 else Vector3(ny[k00], ny[k00 + 1], ny[k00 + nx + 1])
							_tri_neige(plat, raide, t3, v3 - Vector3.ONE * PLAT_NY)
							continue
						# (galeries : le triangle est redécoupé au bord des boîtes, ce qui reste est dessiné et porte)
						var reste: PackedVector3Array = CollisionsJeu.hors_volumes(PackedVector3Array([t3[0], t3[1], t3[2]]), gal)
						for k3 in range(0, reste.size() - 2, 3):
							F.tri_vers(plat if absf(nrm.y) > 0.82 else raide, reste[k3], reste[k3 + 1], reste[k3 + 2], Vector3.UP)
						faces.append_array(reste)
			if solide and not gal.is_empty():
				# (une carte de hauteurs ne se troue pas : maillage de collision, des deux côtés — un rocher percé se
				# touche aussi par l'intérieur de la bouche)
				var trous: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
				trous.backface_collision = true
				trous.set_faces(faces)
				var cs4: CollisionShape3D = CollisionShape3D.new()
				cs4.shape = trous
				corps.add_child(cs4)
			elif solide:
				_carte_solide(hs, nx, nz, pas_r, c, corps)
			_percer_relief(p.get("percer"), hs, c, solide)
		"rocher":
			return _rocher(p, c, solide, corps)
		"percement":
			var tp: Variant = _v3(p.get("t"), 0.1, 300.0)
			if tp == null or _percees_local.size() >= 8:
				return false
			var ap: float = -deg_to_rad(float(p["cap"])) if _nombre(p.get("cap"), -360.0, 360.0) else 0.0
			# (creux : sous-sol dont le plancher est une autre pièce ; le relief n'y porte plus)
			_percees_solides = _percees_solides and p.get("creux") == true
			_percees_local.append(Transform3D(Basis(Vector3.UP, ap) * Basis.from_scale((tp as Vector3) * 0.5),
				(c as Vector3) + Vector3(0.0, (tp as Vector3).y * 0.5, 0.0)))
		"coupole":
			if not _nombre(p.get("r"), 0.2, 60.0):
				return false
			var r: float = p["r"]
			F.calotte(m, Transform3D(Basis.IDENTITY, c), r, 0.0, PI * 0.5, 28, 8)
			var fente: Variant = p.get("fente")
			if fente is Array and (fente as Array).size() == 2 and _nombre(fente[0], -360.0, 360.0) and _nombre(fente[1], 1.0, 90.0):
				# trappe d'observation : une bande du bord au zénith, et son volet relevé
				var a0: float = deg_to_rad(float(fente[0]) - float(fente[1]) * 0.5)
				var a1: float = deg_to_rad(float(fente[0]) + float(fente[1]) * 0.5)
				F.calotte(F.surf(surfaces, _mat(p.get("m_fente"))), Transform3D(Basis.IDENTITY, c), r + 0.03, 0.12, PI * 0.5, 3, 8, a0, a1)
				for a in [a0, a1]:
					F.calotte(m, Transform3D(Basis.IDENTITY, c), r + 0.09, 0.05, PI * 0.5, 1, 8, a - 0.025, a + 0.025)
		"toit":
			var t2: Variant = _v3(p.get("t"), 0.01, 300.0)
			var re: Variant = p.get("retrait")
			if t2 == null or not (re is Array) or (re as Array).size() != 2 or not _nombre(re[0], 0.0, 150.0) or not _nombre(re[1], 0.0, 150.0):
				return false
			var hx: float = t2.x * 0.5
			var hz: float = t2.z * 0.5
			var sx: float = maxf(hx - float(re[0]), 0.0)
			var sz: float = maxf(hz - float(re[1]), 0.0)
			var b: Array = [Vector3(-hx, 0.0, -hz), Vector3(hx, 0.0, -hz), Vector3(hx, 0.0, hz), Vector3(-hx, 0.0, hz)]
			var h: Array = [Vector3(-sx, t2.y, -sz), Vector3(sx, t2.y, -sz), Vector3(sx, t2.y, sz), Vector3(-sx, t2.y, sz)]
			for k in range(4):
				var k1: int = (k + 1) % 4
				var dehors: Vector3 = ((b[k] as Vector3) + (b[k1] as Vector3)) * 0.5 + Vector3(0.0, 0.5, 0.0)
				F.quad_vers(m, (c as Vector3) + b[k], (c as Vector3) + b[k1], (c as Vector3) + h[k1], (c as Vector3) + h[k], dehors)
			if sx > 0.0 and sz > 0.0:
				F.quad_vers(F.surf(surfaces, _mat(p.get("dessus", p.get("m")))), (c as Vector3) + h[0], (c as Vector3) + h[1],
					(c as Vector3) + h[2], (c as Vector3) + h[3], Vector3.UP)
		"fenetres":
			if not _nombre(p.get("vers"), -360.0, 360.0) or not _nombre(p.get("l"), 0.1, 30.0) or not _nombre(p.get("h"), 0.1, 30.0):
				return false
			var n: int = clampi(int(p["n"]), 1, 60) if _nombre(p.get("n"), 1.0, 60.0) else 1
			var pas: float = float(p["pas"]) if _nombre(p.get("pas"), 0.1, 60.0) else 2.5
			var l: float = p["l"]
			var hf: float = p["h"]
			var saillie: float = float(p["saillie"]) if _nombre(p.get("saillie"), 0.01, 4.0) else 0.06
			# repère de la rangée : x le long du mur, z vers le dehors
			var az: float = deg_to_rad(float(p["vers"]))
			var dehors2: Vector3 = Vector3(cos(az), 0.0, sin(az))
			var xr: Transform3D = Transform3D(Basis(Vector3.UP.cross(dehors2), Vector3.UP, dehors2), c)
			var cadre: String = _mat(p.get("cadre")) if p.has("cadre") else ""
			var volets: String = _mat(p.get("volets")) if p.has("volets") else ""
			for k in range(n):
				var xk: float = (k - (n - 1) * 0.5) * pas
				if cadre != "":
					F.boite(F.surf(surfaces, cadre), Vector3(xk - l * 0.5 - 0.10, -0.10, -0.05), Vector3(xk + l * 0.5 + 0.10, hf + 0.10, saillie), xr)
					F.boite(m, Vector3(xk - l * 0.5, 0.0, saillie), Vector3(xk + l * 0.5, hf, saillie + 0.02), xr)
				else:
					F.boite(m, Vector3(xk - l * 0.5, 0.0, -0.05), Vector3(xk + l * 0.5, hf, saillie), xr)
				if verre:
					var fv: BoxShape3D = BoxShape3D.new()
					fv.size = Vector3(l, hf, 0.08)
					var cv: CollisionShape3D = CollisionShape3D.new()
					cv.shape = fv
					cv.transform = xr * Transform3D(Basis.IDENTITY, Vector3(xk, hf * 0.5, 0.0))
					corps.add_child(cv)
				if volets != "":
					for cote in [-1.0, 1.0]:
						var xv: float = xk + cote * (l * 0.5 + 0.12 + l * 0.22)
						F.boite(F.surf(surfaces, volets), Vector3(xv - l * 0.22, 0.0, -0.05), Vector3(xv + l * 0.22, hf, 0.05), xr)
		"texte":
			# inscription en texte simple, posée sur un mur : « vers » = direction (degrés, comme « fenetres ») vers
			# laquelle elle se lit ; « h » = hauteur des lettres ; « couleur » [r, g, b] ; « lumineux » : true. Caractères de contrôle retirés.
			if not (p.get("t") is String) or not _nombre(p.get("vers"), -360.0, 360.0) or not _nombre(p.get("h"), 0.05, 10.0):
				return false
			var txt: String = ""
			for ch in String(p["t"]).substr(0, TEXTE_MAX):
				if ch.unicode_at(0) >= 32:
					txt += ch
			if txt.strip_edges().is_empty():
				return false
			var col: Color = Color(0.9, 0.9, 0.9)
			var cv: Variant = _v3(p.get("couleur"), 0.0, 1.0)
			if cv != null:
				col = Color((cv as Vector3).x, (cv as Vector3).y, (cv as Vector3).z)
			var az3: float = deg_to_rad(float(p["vers"]))
			var d3: Vector3 = Vector3(cos(az3), 0.0, sin(az3))
			# (« lumineux » : lettres éclairées de l'intérieur, sans ombrage — visibles la nuit)
			_textes_local.append([Transform3D(Basis(Vector3.UP.cross(d3), Vector3.UP, d3), c), txt, float(p["h"]), col,
				p.get("lumineux", false) == true])
		"horloge":
			if not _nombre(p.get("r"), 0.1, 4.0) or not _nombre(p.get("vers"), -360.0, 360.0) or _horl_local.size() >= 8:
				return false
			var rh: float = p["r"]
			var ah: float = deg_to_rad(float(p["vers"]))
			var dh: Vector3 = Vector3(cos(ah), 0.0, sin(ah))
			var xh: Transform3D = Transform3D(Basis(Vector3.UP.cross(dh), Vector3.UP, dh), c)
			var xc: Transform3D = xh * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)       # (axe du cylindre vers le regard)
			var noir: RefCounted = F.surf(surfaces, _mat(p.get("cadre")))
			F.cylindre(noir, xc, rh * 1.10, rh * 1.10, -0.06, 0.03, 36)
			F.cylindre(m, xc, rh, rh, 0.0, 0.04, 36)
			for kh in range(12):
				var gros: bool = kh % 3 == 0
				var lh: float = rh * (0.20 if gros else 0.11)
				var eh: float = rh * (0.075 if gros else 0.04)
				F.boite(noir, Vector3(-eh * 0.5, rh * 0.94 - lh, 0.03), Vector3(eh * 0.5, rh * 0.94, 0.047), xh * Transform3D(Basis(Vector3.BACK, -TAU * kh / 12.0), Vector3.ZERO))
			_horl_local.append([xh * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.045)), rh, _mat(p.get("aiguilles", p.get("cadre")))])
		"garde_corps":
			if not _nombre(p.get("r"), 0.3, 100.0):
				return false
			var rg: float = p["r"]
			var hg: float = float(p["h"]) if _nombre(p.get("h"), 0.3, 3.0) else 1.1
			var xg: Transform3D = Transform3D(Basis.IDENTITY, c)
			for yb in [hg - 0.05, hg * 0.5]:
				F.cylindre(m, xg, rg, rg, yb, yb + 0.05, 32, 0)
				F.cylindre(m, xg, rg - 0.04, rg - 0.04, yb, yb + 0.05, 32, 0)
			for k in range(16):
				var ak: float = TAU * k / 16.0
				F.boite(m, Vector3(rg * cos(ak) - 0.03, 0.0, rg * sin(ak) - 0.03), Vector3(rg * cos(ak) + 0.03, hg, rg * sin(ak) + 0.03), xg)
		"ascenseur":
			var b2: Variant = _v3(p.get("b"), -400.0, 400.0)
			if b2 == null or not _nombre(p.get("r"), 0.5, 5.0) or ((b2 as Vector3) - (c as Vector3)).length() < 3.0:
				return false
			var vers: float = deg_to_rad(float(p["vers"])) if _nombre(p.get("vers"), -360.0, 360.0) else 0.0
			if p.get("cabine", false) == true and Vector2((b2 as Vector3).x - (c as Vector3).x, (b2 as Vector3).z - (c as Vector3).z).length() < 0.05:
				var nn2: PackedStringArray = PackedStringArray(["", ""])
				if p.get("noms") is Array and (p["noms"] as Array).size() == 2:
					nn2 = PackedStringArray([String(str(p["noms"][0])).substr(0, TEXTE_MAX), String(str(p["noms"][1])).substr(0, TEXTE_MAX)])
				_asc_cabines.append([c, (b2 as Vector3).y - (c as Vector3).y, vers, nn2])
				return true
			_asc_local.append([c, b2, float(p["r"]), vers])
			# encadrement de porte à chaque palier, face à la sortie (sans collision)
			var dehors3: Vector3 = Vector3(cos(vers), 0.0, sin(vers))
			for q in [c, b2]:
				var xa: Transform3D = Transform3D(Basis(Vector3.UP.cross(dehors3), Vector3.UP, dehors3), (q as Vector3) - dehors3 * float(p["r"]))
				F.boite(m, Vector3(-0.75, 0.0, -0.1), Vector3(-0.6, 2.3, 0.1), xa)
				F.boite(m, Vector3(0.6, 0.0, -0.1), Vector3(0.75, 2.3, 0.1), xa)
				F.boite(m, Vector3(-0.75, 2.3, -0.1), Vector3(0.75, 2.5, 0.1), xa)
		"poulie", "contrepoids":
			var om: Variant = MachinerieGare.lire_poulie(p, c) if String(p["f"]) == "poulie" else MachinerieGare.lire_contrepoids(p, c)
			if om == null or _mach_local.size() >= 64:
				return false
			_mach_local.append([String(p["f"]), om, _mat(p.get("m"))])
		"chemin":
			if not (p.get("pts") is Array) or not (p.get("nom") is String) or (p["pts"] as Array).size() > 600:
				return false
			var suite: Array = []
			for q3 in (p["pts"] as Array):
				var v3: Variant = _v3(q3, -400.0, 400.0)
				if v3 == null:
					return false
				suite.append(v3)
			_chem_local.append([String(p["nom"]).substr(0, TEXTE_MAX), suite])
		"depart":
			if not (p.get("nom") is String) or String(p["nom"]).strip_edges() == "" or String(p["nom"]).length() > 60:
				return false
			_dep_local.append([c, deg_to_rad(float(p["vers"])) if _nombre(p.get("vers"), -360.0, 360.0) else 0.0,
				String(p["nom"]).strip_edges(), _nom(p.get("ligne"))])
		_:
			return false
	return true


## Ascenseurs : le skieur à pied, immobile sur un palier, est porté à l'autre après ASC_ATTENTE s ; il faut sortir
## du palier avant de reprendre l'ascenseur.
func _process(delta: float) -> void:
	if not _etapes.is_empty():
		var tr: Node = get_parent().get_node_or_null("Trains") if get_parent() != null else null
		if tr == null or not bool(tr.call("en_preparation")):
			_avancer_etapes(Time.get_ticks_usec() + maxi(ETAPES_US, tranche_us))
		return
	if ascenseurs.is_empty() or _main == null:
		return
	var sk: Variant = _main.get("skieur")
	if sk == null or not (sk is CharacterBody3D) or not sk.get("actif") or sk.get("embarque"):
		_asc_t = 0.0
		return
	var pos: Vector3 = (sk as Node3D).global_position
	var k_ici: int = -1
	for i in range(ascenseurs.size()):
		for haut in [0, 1]:
			var q: Vector3 = ascenseurs[i][haut]
			if Vector2(pos.x - q.x, pos.z - q.z).length() < float(ascenseurs[i][2]) and absf(pos.y - q.y) < 2.5:
				k_ici = 2 * i + haut
	if k_ici < 0:
		_asc_quitte = true
		_asc_t = 0.0
		_asc_k = -1
		return
	if not _asc_quitte:
		return
	if k_ici != _asc_k:
		_asc_k = k_ici
		_asc_t = 0.0
		_message("Ascenseur : départ dans %d s" % int(ceil(ASC_ATTENTE)))
	_asc_t += delta
	if _asc_t < ASC_ATTENTE:
		return
	var e: Array = ascenseurs[k_ici / 2]
	var vers_haut: bool = k_ici % 2 == 0
	var but: Vector3 = (e[1] if vers_haut else e[0]) as Vector3
	var dehors: Vector3 = e[3]
	if sk.has_method("activer"):
		sk.call("activer", but + Vector3(0.0, 0.1, 0.0), atan2(-dehors.x, -dehors.z))
	sk.set("refuge", but)
	sk.set("dernier_sol", but)
	_asc_quitte = false
	_asc_t = 0.0
	_message("Ascenseur : %s (%.0f m)" % ["en haut" if vers_haut else "en bas", absf((e[1] as Vector3).y - (e[0] as Vector3).y)])


func _message(t: String) -> void:
	var cs: Variant = _main.get("commandes_skieur")
	if cs != null and (cs as Object).has_method("message"):
		cs.call("message", t, 3.0)


## Limite entre replats (« m_plat », neige) et parois (roche) d'un « relief » : la ligne où la pente vaut PLAT_NY, tracée à
## travers les facettes. Une matière par facette entière donnait un bord en dents de scie (Sancy, 27/12/2026).
const PLAT_NY: float = 0.82


## Composante verticale de la normale à chaque sommet de la grille (différences centrées ; un trou voisin est ignoré).
static func _pentes_relief(hs: PackedFloat32Array, nx: int, nz: int, pas: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(nx * nz)
	for j in range(nz):
		for i in range(nx):
			var h: float = hs[j * nx + i]
			var g: Vector2 = Vector2.ZERO
			for axe in range(2):
				var n: int = nx if axe == 0 else nz
				var k: int = i if axe == 0 else j
				var saut: int = 1 if axe == 0 else nx
				var avant: float = hs[j * nx + i - saut] if k > 0 else -1.0
				var apres: float = hs[j * nx + i + saut] if k < n - 1 else -1.0
				var pas_n: float = (1.0 if avant >= 0.0 else 0.0) + (1.0 if apres >= 0.0 else 0.0)
				if pas_n > 0.0:
					g[axe] = ((apres if apres >= 0.0 else h) - (avant if avant >= 0.0 else h)) / (pas_n * pas)
			out[j * nx + i] = 1.0 / sqrt(1.0 + g.length_squared())
	return out


## Triangle `t`, coupé là où `d` (écart au seuil, un par sommet) change de signe : le côté positif en `plat`, l'autre en `raide`.
static func _tri_neige(plat: RefCounted, raide: RefCounted, t: Array, d: Vector3) -> void:
	for cote in [1.0, -1.0]:
		var poly: PackedVector3Array = PackedVector3Array()
		for k in range(3):
			var k1: int = (k + 1) % 3
			var da: float = d[k] * cote
			var db: float = d[k1] * cote
			if da > 0.0 or (da == 0.0 and cote > 0.0):
				poly.append(t[k])
			if da * db < 0.0:
				poly.append((t[k] as Vector3).lerp(t[k1], da / (da - db)))
		for k in range(1, poly.size() - 1):
			F.tri_vers(plat if cote > 0.0 else raide, poly[0], poly[k], poly[k + 1], Vector3.UP)
