## Guides d'entrée des gares de téléphérique : de part et d'autre de chaque baie, une paroi qui prolonge le quai devant le
## nez, suit la pente du câble à cet endroit et s'écarte en s'arrondissant. La cabine qui se balance en arrivant y glisse et
## entre droite dans sa baie. D'après photos (Bellevue : planches debout sur pieds d'acier ; Télémétro : tôle lisse ;
## Aiguille Rouge : lisses de bois). Allure et cotes par gare : réglages « guide_aval / _amont » (STYLES),
## « guide_aval_cotes / _amont_cotes » [nez, longueur, écart, hauteur, dessus], « guide_matiere », « guide_acier ».
## Sans réglage : lisses galvanisées aux gares du moteur (ESTIMÉ), rien aux gares bâties, qui dessinent les leurs.
class_name GuidesGare

const STYLES: Array = ["planches", "tole", "lisses", "tubes", "non"]
const MATIERES: Array = ["bois_meleze", "bois_blond", "bois_fonce", "bois_grise", "galva", "alu_use", "tole_grise", "peinture_gris",
	"peinture_anthracite", "rouge_val", "rouge_carmin", "jaune_securite", "blanc_plaque"]
const COTES: Array = [0.0, 3.2, 0.75, 1.15, 0.70]      # nez, longueur, écart au bout, hauteur, dessus sur le plancher (m)
const DEDANS: float = 0.5                              # la paroi commence d'autant avant le nez
const PAS: float = 0.20


static func style(lg: Telepherique, aval: bool) -> String:
	var s: String = String(lg.reglage("guide_aval" if aval else "guide_amont", ""))
	if s != "":
		return s
	var b: String = String(lg.reglage("gare_batie", ""))
	if lg.quai_bati(aval) or lg.porte_a_faux(aval) or b == "les_deux" or b == ("aval" if aval else "amont"):
		return "non"
	return "tubes"


static func cotes(lg: Telepherique, aval: bool) -> Array:
	var c: Array = lg.reglage("guide_aval_cotes" if aval else "guide_amont_cotes", []) as Array
	return c if c.size() == COTES.size() else COTES


## Point de la face côté cabine, à `u` m devant le nez (repère de la ligne) : y est le plancher de la cabine à cet endroit.
static func point(lg: Telepherique, aval: bool, montee: bool, cote: float, u: float) -> Vector3:
	var c: Array = cotes(lg, aval)
	var d: float = float(c[0]) + u if aval else lg.longueur_h() - float(c[0]) - u
	var xq: float = lg._x_quai(aval)
	var x0: float = lg._x_brin(montee)
	var xv: float = x0 + lg.dx_voie(d, x0)
	var e: float = float(c[2]) * pow(clampf(u / float(c[1]), 0.0, 1.0), 2.0)
	if cote * xv < 0.0:
		e = minf(e, maxf(absf(xv) - lg.demi_baie() - 0.20, 0.0))      # (entre les deux voies : les parois ne se croisent pas)
	var y: float = lg.terrain(0.0 if aval else lg.longueur_h()) + lg._y_porteur_dessine(d, montee) - lg._y_porteur_dessine(xq, montee)
	return Vector3(xv + cote * (lg.demi_baie() + 0.03 + e), y, -d)


## Les guides retiennent vraiment la cabine (demande d'utilisateur du 01/01/2027 : « quand ça balance, ça rentre dans les murs ») :
## le bas de la caisse ne peut pas s'écarter plus que les parois n'en laissent là où elle est. Au bout évasé le jeu est grand, au nez il
## n'en reste que quelques centimètres : une cabine qui balance est ramenée dans l'axe en entrant, à V_RAPPEL au plus. En long,
## le balancement est borné à l'approche du quai (butoir). Gares sans guides dessinés : évasement de SANS_GUIDE m.
const V_RAPPEL: float = 0.35           # rad/s — ESTIMÉ
const SANS_GUIDE: float = 0.30         # m — ESTIMÉ
const JEU_LONG: float = 0.25           # m, au bas de la caisse, à quai — ESTIMÉ


static func retenir(lg: Telepherique, v: VehiculeRemontee, d: float, dt: float) -> void:
	var aval: bool = d < lg.longueur_h() * 0.5
	var c: Array = cotes(lg, aval)
	var demi: float = v.demi_debout().y + 0.25
	var bras: float = v.h_susp_tph() + 0.08 + 2.70
	# abscisse, comptée du bout des parois vers la ligne, du bout de la caisse qui entre le premier
	var u: float = (d if aval else lg.longueur_h() - d) - demi - float(c[0])
	var jl: float = 0.6
	var jp: float = 0.6
	if u < float(c[1]):
		var w: float = pow(clampf(u / float(c[1]), 0.0, 1.0), 2.0)
		var evase: float = SANS_GUIDE if style(lg, aval) == "non" else float(c[2])
		jl = minf((lg.demi_baie() - lg._demi_largeur_caisse() + 0.03 + evase * w) / bras, 0.6)
		var reste: float = absf(d - lg._x_quai(aval))
		jp = minf((JEU_LONG + 0.35 * clampf(reste - 0.5, 0.0, 6.0)) / bras, 0.6)
	var r: float = V_RAPPEL * dt
	v.limite_psi = maxf(jl, minf(absf(v.psi), v.limite_psi) - r)
	v.limite_phi = maxf(jp, minf(absf(v.phi), v.limite_phi) - r)


static func poser(lg: Telepherique, parent: Node3D, aval: bool, corps: StaticBody3D) -> int:
	var st: String = style(lg, aval)
	if st == "non":
		return 0
	var c: Array = cotes(lg, aval)
	var bois: bool = st in ["planches", "lisses"]
	var mat: String = String(lg.reglage("guide_matiere", "bois_meleze" if bois else "galva"))
	var acier: String = String(lg.reglage("guide_acier", "galva"))
	var haut: float = c[4]
	var bas: float = haut - float(c[3])
	var y_nez: float = lg.terrain(0.0 if aval else lg.longueur_h())
	var n: int = maxi(4, int(round((float(c[1]) + DEDANS) / PAS)))
	var poses: int = 0
	for montee in ([true] if lg.voie_unique() else [true, false]):
		for cote in [-1.0, 1.0]:
			var pts: Array = []
			for k in range(n + 1):
				pts.append(point(lg, aval, montee, cote, -DEDANS + (float(c[1]) + DEDANS) * k / n))
			for k in range(n):
				var a: Vector3 = pts[k]
				var b: Vector3 = pts[k + 1]
				var dx: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
				var cap: Basis = Basis(Vector3.UP, atan2(dx.x, dx.z))
				# (biais de la pente : bords du haut et du bas lisses, planches debout)
				var biais: Basis = Basis(cap.x, Vector3.UP, (b - a) / maxf(dx.length(), 0.001))
				var m: Vector3 = (a + b) * 0.5 + Vector3(cote * 0.03, 0.0, 0.0)
				match st:
					"planches":
						# une planche debout, 6 mm de jour avec sa voisine
						RemonteeKit.boite(parent, Vector3(0.045, c[3], dx.length() - 0.006), Transform3D(biais, m + Vector3(0, (haut + bas) * 0.5, 0)), mat)
					"tole":
						RemonteeKit.boite(parent, Vector3(0.02, c[3], dx.length() + 0.01), Transform3D(biais, m + Vector3(0, (haut + bas) * 0.5, 0)), mat)
					_:
						for j in range(3):
							var dy: Vector3 = Vector3(cote * 0.03, lerpf(bas, haut, j / 2.0), 0.0)
							if st == "tubes":
								RemonteeKit.barre(parent, a + dy, b + dy, 0.038, mat, 8)
							else:
								RemonteeKit.boite(parent, Vector3(0.07, 0.18, a.distance_to(b) + 0.01),
									Transform3D(Basis.looking_at((a - b).normalized(), Vector3.UP), m + Vector3(0, dy.y, 0)), mat)
				if st in ["planches", "tole"]:
					# lisse d'acier qui raidit le dos, en haut et en bas
					for y in [bas + 0.18, haut - 0.18]:
						var r: Vector3 = Vector3(cote * 0.09, y, 0.0)
						RemonteeKit.barre(parent, a + r, b + r, 0.028, acier, 6)
				if corps != null:
					var cs: CollisionShape3D = CollisionShape3D.new()
					var bx: BoxShape3D = BoxShape3D.new()
					bx.size = Vector3(0.10, c[3], dx.length() + 0.02)
					cs.shape = bx
					cs.transform = Transform3D(cap, m + Vector3(cote * 0.04, (haut + bas) * 0.5, 0.0))
					corps.add_child(cs)
			# pieds : deux montants au dos, une console sous le nez et sa jambe de force
			for f in [0.45, 0.85]:
				var q: Vector3 = pts[int(round(f * n))] + Vector3(cote * 0.13, 0.0, 0.0)
				RemonteeKit.barre(parent, q + Vector3(0, bas - 0.10, 0), q + Vector3(0, haut - 0.10, 0), 0.04, acier, 6)
				var z_n: float = (pts[0] as Vector3).z
				var x_n: float = (pts[0] as Vector3).x + cote * 0.13
				RemonteeKit.barre(parent, Vector3(x_n, y_nez - 0.35, z_n), q + Vector3(0, bas - 0.05, 0), 0.05, acier, 6)
				RemonteeKit.barre(parent, Vector3(x_n, y_nez - 1.25, z_n), q + Vector3(0, bas - 0.05, 0), 0.04, acier, 6)
			poses += 1
	return poses
