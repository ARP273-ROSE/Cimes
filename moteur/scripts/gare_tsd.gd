extends RefCounted
## Gares de télésiège débrayable, deux époques (photos d'utilisateur du 25/12/2026, référence seulement ; toutes les
## cotes sont ESTIMÉES d'après ces photos, aucune n'est relevée) :
##   récente (année >= LigneRemontee.ANNEE_CHALET_MODERNE) : habillage posé PAR-DESSUS le carénage du constructeur —
##     dessous en lames de bois bordé de caissons gris, arceau de couleur par-dessus le toit, balcon de visite à
##     garde-corps en tôle perforée derrière la gare, échelle à crinoline, mât à manche à air et anémomètre,
##     déflecteurs galvanisés aux entrées, pile carrée en béton teinté ;
##   ancienne (avant) : toit en berceau de tôle nervurée sombre, pignons vitrés en demi-lune, caisson blanc à lames,
##     plaque au nom de la ligne sous le pignon arrière, une seule jambe inclinée en béton.
## Rien ne touche aux quais, aux collisions ni aux vitesses : les colonnes gardent leur emprise (LigneRemontee
## pose leurs collisions à part). Petites pièces à portée limitée (PORTEE_DETAIL), gardée par la fusion de la gare.
## Repère : celui de la gare (X en travers, Y vers le haut, −Z vers l'amont).

const PORTEE_DETAIL: float = 150.0        # m — lames, garde-corps, échelle, mâts, nervures
const H_TOIT: float = 3.0                 # m, du dessous au faîte des carénages récents — ESTIMÉ
const H_CAISSON: float = 1.15             # m, caisson blanc de la gare ancienne — ESTIMÉ
const FLECHE: float = 2.1                 # m, flèche du berceau — ESTIMÉ
const DEBORD: float = 0.30                # m, débord du toit sur le caisson — ESTIMÉ
const P_BALCON: float = 1.2               # m, profondeur du balcon — ESTIMÉ
const H_GARDE: float = 1.1                # m, garde-corps

var lg: LigneRemontee
var gc: GareCarenage


func _init(ligne: LigneRemontee, carenage: GareCarenage) -> void:
	lg = ligne
	gc = carenage


static func _debrayable(l: LigneRemontee) -> bool:
	return l.famille.begins_with("siege") and not l.fixe() and l.alpha == null


## Gare récente : même critère d'année que le chalet d'opérateur contemporain.
static func recente(l: LigneRemontee) -> bool:
	return _debrayable(l) and l.chalet_moderne()


## Gare ancienne à toit en berceau. Tignes – Val d'Isère garde ses carénages dessinés d'après ses propres gares ;
## les lignes continues ou jumelées gardent aussi le leur (caisse commune aux deux tronçons).
static func ancienne(l: LigneRemontee) -> bool:
	if not _debrayable(l) or l.annee <= 0 or l.chalet_moderne():
		return false
	if DonneesStation.id_station == "" or DonneesStation.id_station == "tignes-val-disere":
		return false
	if l.continu or l.jumelee != null:
		return false
	var st: String = l.style_gare()
	return st == "poma_classique" or (st == "doppelmayr_uni" and l.constructeur.to_lower().find("doppelmayr") < 0)


func _limiter(g: Node3D, n0: int) -> void:
	for i in range(n0, g.get_child_count()):
		var mi: GeometryInstance3D = g.get_child(i) as GeometryInstance3D
		if mi != null:
			mi.visibility_range_end = PORTEE_DETAIL
			mi.visibility_range_end_margin = 10.0


func _demi_ellipse(a: float, b: float, y: float, z: float, n: int = 20) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	for i in range(n + 1):
		var t: float = PI * float(i) / n
		pts.append(Vector3(a * cos(t), y + b * sin(t), z))
	return pts


## Garde-corps de a à b (au niveau du plancher) : poteaux, lisse, sous-lisse, tôle perforée.
func _garde_corps(g: Node3D, a: Vector3, b: Vector3) -> void:
	var l: float = a.distance_to(b)
	var n: int = maxi(int(ceil(l / 1.3)), 1)
	var h: Vector3 = Vector3(0, H_GARDE, 0)
	for i in range(n + 1):
		var p: Vector3 = a.lerp(b, float(i) / n)
		RemonteeKit.barre(g, p, p + h, 0.022, "galva", 6)
	RemonteeKit.barre(g, a + h, b + h, 0.024, "galva", 6)
	RemonteeKit.barre(g, a + h * 0.62, b + h * 0.62, 0.016, "galva", 5)
	RemonteeKit.poutre(g, a + h * 0.30, b + h * 0.30, 0.012, 0.52, "caillebotis")


## Échelle à crinoline du sol à la hauteur h, au point (x, z) ; `sg` : côté des arceaux.
func _echelle(g: Node3D, x: float, z: float, h: float, sg: float) -> void:
	for dx in [-0.22, 0.22]:
		RemonteeKit.barre(g, Vector3(x + dx, 0.0, z), Vector3(x + dx, h + 1.1, z), 0.022, "galva", 6)
	for k in range(int(h / 0.30)):
		var y: float = 0.30 * (k + 1)
		RemonteeKit.barre(g, Vector3(x - 0.22, y, z), Vector3(x + 0.22, y, z), 0.013, "galva", 4)
	var rc: float = 0.36
	var y_c: float = 2.3
	while y_c <= h + 0.9:
		var pts: PackedVector3Array = PackedVector3Array()
		for i in range(9):
			var t: float = PI * float(i) / 8
			pts.append(Vector3(x + rc * cos(t), y_c, z + sg * rc * 1.9 * sin(t)))
		RemonteeKit.tube(g, pts, 0.012, "galva", 4)
		y_c += 0.9
	for t2 in [PI * 0.25, PI * 0.5, PI * 0.75]:
		var o: Vector3 = Vector3(x + rc * cos(t2), 0.0, z + sg * rc * 1.9 * sin(t2))
		RemonteeKit.barre(g, o + Vector3(0, 2.3, 0), o + Vector3(0, h + 0.9, 0), 0.010, "galva", 4)


# --- gare récente : habillage par-dessus le carénage du constructeur -------------------------------------------------

func habiller(g: Node3D, znez: float, zc: float) -> void:
	var sg: float = signf(zc - znez)
	var R: float = lg.voie * 0.5
	var Ro: float = R + LigneRemontee.D_CAPOT + gc.elarg
	var y0: float = lg.H_CABLE_GARE + LigneRemontee.Y_CAPOT
	var z0: float = znez - sg * 0.55
	var z_ar: float = zc + sg * (Ro + 0.2)
	var r_in: float = R - 0.55
	var r_out: float = R + 0.60 + gc.elarg
	var couleur: String = "rouge_val" if gc._val() else "vert_treillis"
	# dessous en lames de bois (3,5 cm sous le dessous du carénage, bout arrondi autour de la poulie)
	gc._dessous(y0 - 0.035, z0, zc, sg, R, Ro - 0.28, zc, "bois_meleze")
	gc._valider(g, "DessousBois")
	# caissons gris : rive le long des flancs et autour du nez
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(0.30, 0.16, absf(zc - z0)), Vector3(sx * (Ro - 0.14), y0 - 0.08, (z0 + zc) * 0.5), "peinture_anthracite")
		RemonteeKit.boite_en(g, Vector3(Ro - 0.28 - r_out, 0.16, 0.30), Vector3(sx * (Ro - 0.28 + r_out) * 0.5, y0 - 0.08, z0 + sg * 0.15), "peinture_anthracite")
	RemonteeKit.boite_en(g, Vector3(2.0 * r_in, 0.16, 0.30), Vector3(0, y0 - 0.08, z0 + sg * 0.15), "peinture_anthracite")
	# arceau de couleur par-dessus le toit, au droit de la poulie et près du nez
	for z in [zc, z0 + sg * 0.6]:
		RemonteeKit.tube(g, _demi_ellipse(Ro + 0.32, H_TOIT + 0.55, y0 + 0.20, z), 0.13, couleur, 8)
	# pile carrée en béton teinté autour de la colonne du quai (même emprise que sa collision, à 8 cm près)
	RemonteeKit.boite_en(g, Vector3(1.16, y0, 1.16), Vector3(0, y0 * 0.5, GareCarenage.z_colonne(znez, zc)), "beton_ocre")
	# balcon de visite derrière la gare : plancher en caillebotis sur deux consoles
	var lb: float = Ro * 0.72            # demi-largeur
	var yb: float = y0 + 0.15
	var zb: float = z_ar + sg * P_BALCON
	RemonteeKit.boite_en(g, Vector3(2.0 * lb, 0.06, P_BALCON + 0.5), Vector3(0, yb - 0.03, z_ar + sg * (P_BALCON - 0.5) * 0.5), "caillebotis")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(0.10, 0.20, P_BALCON + 0.6), Vector3(sx * lb * 0.6, yb - 0.16, z_ar + sg * (P_BALCON - 0.6) * 0.5), "galva")
	var n0: int = g.get_child_count()
	# --- pièces de près seulement ---
	# joints des lames et traverses des caissons, entre les deux fentes
	var n_l: int = int(absf(zc - z0) / 0.6)
	for k in range(1, n_l):
		var zk: float = z0 + sg * 0.6 * k
		var caisson: bool = k % 4 == 0
		RemonteeKit.boite_en(g, Vector3(2.0 * r_in, 0.05 if caisson else 0.012, 0.20 if caisson else 0.025),
				Vector3(0, y0 - 0.045, zk), "peinture_anthracite" if caisson else "bois_fonce")
	# garde-corps du balcon (ouvert au droit de l'échelle)
	var cote: float = -signf(lg._x_brin(gc.aval))       # côté sans skieurs
	if cote == 0.0:
		cote = 1.0
	var xe: float = cote * (lb - 0.45)
	_garde_corps(g, Vector3(-cote * lb, yb, zb), Vector3(xe - cote * 0.32, yb, zb))
	for sx in [-1.0, 1.0]:
		_garde_corps(g, Vector3(sx * lb, yb, z_ar - sg * 0.5), Vector3(sx * lb, yb, zb))
	_echelle(g, xe, zb + sg * 0.06, yb, sg)
	# accès au toit : deux crosses au-dessus du faîte, mât de la manche à air, mât de l'anémomètre
	var yt: float = y0 + H_TOIT
	for dx in [-0.25, 0.25]:
		var c: PackedVector3Array = PackedVector3Array()
		for i in range(7):
			var t: float = PI * float(i) / 6
			c.append(Vector3(cote * 1.2 + dx, yt + 0.9 + 0.35 * sin(t), zc + sg * (Ro * 0.55 - 0.35 * cos(t))))
		c.insert(0, c[0] - Vector3(0, 1.6, 0))
		c.append(c[c.size() - 1] - Vector3(0, 1.6, 0))
		RemonteeKit.tube(g, c, 0.02, "galva", 5)
	# (manche et anémomètre grossis le 26/12 : à 3 cm de mât et 10 cm de manche, on ne les voyait pas du quai)
	var pm: Vector3 = Vector3(-cote * 1.6, yt - 0.9, zc + sg * Ro * 0.45)
	RemonteeKit.barre(g, pm, pm + Vector3(0, 3.6, 0), 0.045, "galva", 8)
	# manche à air : cône tronqué à bandes orange et blanches, cerceau d'entrée — ESTIMÉ (1,2 m de long, 0,30 m d'entrée)
	var bm: Basis = Basis(Vector3.BACK, PI * 0.5 + 0.22)        # couchée, un peu pendante
	for k3 in range(5):
		var r0: float = 0.15 - 0.022 * k3
		RemonteeKit.cylindre(g, r0, r0 - 0.022, 0.24, Transform3D(bm, pm + Vector3(0, 3.45, 0) + bm.y * (0.14 + 0.24 * k3)), "mousse_orange" if k3 % 2 == 0 else "blanc_plaque", 10)
	RemonteeKit.tube(g, RemonteeKit.arc(pm + Vector3(0, 3.45, 0), bm.x, bm.z, 0.155, 0.0, TAU, 12), 0.012, "galva", 4)
	var pa: Vector3 = Vector3(cote * 0.2, yt - 0.3, zc + sg * Ro * 0.45)
	RemonteeKit.barre(g, pa, pa + Vector3(0, 2.6, 0), 0.035, "galva", 8)
	RemonteeKit.barre(g, pa + Vector3(-0.45, 2.4, 0), pa + Vector3(0.45, 2.4, 0), 0.02, "galva", 5)
	for i in range(3):
		var a: float = TAU * float(i) / 3.0
		var pc: Vector3 = pa + Vector3(-0.45 + 0.15 * cos(a), 2.54, 0.15 * sin(a))
		RemonteeKit.barre(g, pa + Vector3(-0.45, 2.54, 0), pc, 0.008, "acier_noir", 4)
		RemonteeKit.cylindre(g, 0.055, 0.02, 0.07, Transform3D(Basis.IDENTITY, pc), "acier_noir", 8)
	RemonteeKit.barre(g, pa + Vector3(-0.45, 2.4, 0), pa + Vector3(-0.45, 2.54, 0), 0.012, "acier_noir", 4)
	RemonteeKit.boite_en(g, Vector3(0.03, 0.26, 0.20), pa + Vector3(0.45, 2.62, 0.16), "peinture_gris")      # girouette : empennage
	RemonteeKit.barre(g, pa + Vector3(0.45, 2.56, -0.22), pa + Vector3(0.45, 2.56, 0.24), 0.012, "peinture_gris", 4)
	RemonteeKit.barre(g, pa + Vector3(0.45, 2.4, 0), pa + Vector3(0.45, 2.56, 0), 0.012, "acier_noir", 4)
	# déflecteurs galvanisés aux entrées : deux tôles en entonnoir sous chaque fente, devant le nez
	for sx in [-1.0, 1.0]:
		for d in [-1.0, 1.0]:
			var xd: float = sx * (R + gc.elarg * 0.5) + d * (0.72 + gc.elarg * 0.5)
			RemonteeKit.boite(g, Vector3(0.03, 0.62, 0.9), Transform3D(Basis(Vector3.BACK, d * 0.38), Vector3(xd, y0 - 0.33, z0 - sg * 0.35)), "galva_pylone")
	_limiter(g, n0)


# --- gare ancienne : toit en berceau, pignons en demi-lune, jambe unique ---------------------------------------------

func tonneau(g: Node3D, znez: float, zc: float) -> void:
	var sg: float = signf(zc - znez)
	var R: float = lg.voie * 0.5
	var Ro: float = R + LigneRemontee.D_CAPOT + gc.elarg
	var y0: float = lg.H_CABLE_GARE + LigneRemontee.Y_CAPOT
	var z0: float = znez - sg * 1.0
	var z_ar: float = zc + sg * (Ro + 0.2)
	var rt: float = Ro + DEBORD
	var prof: Array = [[Ro, 0.0], [Ro + 0.10, H_CAISSON], [rt, H_CAISSON]]
	prof.append_array(GareCarenage._voute(rt, H_CAISSON, H_CAISSON + FLECHE, 2.0, 14))
	var mat := func(h: float) -> String: return "blanc_plaque" if h < H_CAISSON else "toit_bardeaux"
	var pignon := func(h: float) -> String: return "blanc_plaque" if h < H_CAISSON else "bois_grise"
	gc._balayer(prof, y0, z0, z_ar, mat)
	gc._face(prof, y0, z0, pignon)
	gc._face(prof, y0, z_ar, pignon)
	gc._dessous(y0, z0, zc, sg, R, Ro, z_ar, "blanc_plaque")
	# vitrage en demi-lune des deux pignons
	var rv: float = rt * 0.80
	var hb: float = H_CAISSON + 0.22
	var hv: float = H_CAISSON + FLECHE * 0.86
	var lune: Array = [[rv, hb]]
	lune.append_array(GareCarenage._voute(rv, hb, hv, 2.0, 10))
	var verre := func(_h: float) -> String: return "vitrage_sombre"
	gc._face(lune, y0, z0 - sg * 0.03, verre)
	gc._face(lune, y0, z_ar + sg * 0.03, verre)
	gc._valider(g, "Capot")
	# rive du toit aux deux pignons
	for z in [z0, z_ar]:
		gc._cadre(g, prof.slice(2), y0, z, 0.07, "bois_grise")
	# jambe unique inclinée en béton, pied à la colonne du quai (sa collision reste à cette place)
	var zj: float = GareCarenage.z_colonne(znez, zc)
	RemonteeKit.poutre(g, Vector3(0, -0.5, zj - sg * 0.25), Vector3(0, y0 + 0.05, zj + sg * 1.45), 1.5, 1.9, "beton_ocre")
	RemonteeKit.boite_en(g, Vector3(2.4, 0.5, 2.6), Vector3(0, y0 - 0.25, zj + sg * 1.45), "beton_ocre")      # chapiteau
	# plaque au nom de la ligne sous le pignon arrière
	var zp: float = z_ar + sg * 0.04
	RemonteeKit.boite_en(g, Vector3(5.2, 0.62, 0.04), Vector3(0, y0 + 0.62, zp), "blanc_plaque")
	gc._nom(g, "Télésiège " + lg.nom_court(), Vector3(0, y0 + 0.62, zp + sg * 0.035), 0.0 if sg > 0.0 else PI, Color(0.10, 0.24, 0.62), 0.0024)
	var n0: int = g.get_child_count()
	# --- pièces de près seulement ---
	# meneaux des demi-lunes : un montant d'axe, deux montants de côté, l'appui
	for zf in [z0 - sg * 0.05, z_ar + sg * 0.05]:
		for fx in [-0.45, 0.0, 0.45]:
			var x: float = rv * fx
			var hx: float = hb + (hv - hb) * sqrt(1.0 - fx * fx)
			RemonteeKit.boite_en(g, Vector3(0.10, hx - hb, 0.05), Vector3(x, y0 + (hb + hx) * 0.5, zf), "bois_grise")
		RemonteeKit.boite_en(g, Vector3(2.0 * rv, 0.10, 0.06), Vector3(0, y0 + hb, zf), "bois_grise")
	# nervures de la tôle du toit
	var n_n: int = int(absf(z_ar - z0) / 1.2)
	for k in range(1, n_n):
		gc._cadre(g, prof.slice(2), y0, lerpf(z0, z_ar, float(k) / n_n), 0.03, "toit_noir", 0.01)
	# lames du caisson blanc
	for sx in [-1.0, 1.0]:
		for i in range(1, 5):
			var h: float = H_CAISSON * i / 5.0
			var x2: float = sx * (Ro + 0.10 * h / H_CAISSON + 0.008)
			RemonteeKit.barre(g, Vector3(x2, y0 + h, z0), Vector3(x2, y0 + h, z_ar), 0.012, "peinture_gris", 4)
	_limiter(g, n0)
