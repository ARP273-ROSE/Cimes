class_name GareMatTeleski
extends RefCounted
## Gare motrice d'un téléski débrayable à MÂT UNIQUE (Montaz-Mautino, type D40, années 1970), d'après des photos de quatre
## gares (références hors dépôt) : gros fût d'acier dont la tête porte, par des haubans rigides, une longue
## charpente en porte-à-faux ; au bout arrière la roue motrice, son réducteur et le moteur debout ; au bout avant la poulie
## de déviation ; passerelle étroite suspendue côté file, garde-corps ; petite potence de manutention en tête du fût.
## Réglage de la station « gare_tkd » (liste fermée STYLES). Rail, lâcheur, guides et poulies restent ceux de TeleskiGare :
## tout est calé dessus. Cotes ESTIMÉES sur photo (une personne comme règle).

const STYLES: Array = ["mat_blanc", "mat_vert", "mat_vert_gris"]
const R_FUT: float = 0.27
const X_EXT: float = 0.62                # charpente extérieure, du brin de montée vers la file
const X_PASS: float = 0.78               # bord intérieur de la passerelle, du brin de montée
const L_PASS: float = 0.55
const SOUS: float = 1.15                 # passerelle sous le rail


static func style(lg: LigneRemontee) -> String:
	return String(lg.reglage("gare_tkd", ""))


static func z_fut(zc: float) -> float:
	return zc - LigneRemontee.R_POULIE_TKD - 1.25


static func matiere(lg: LigneRemontee) -> String:
	return {"mat_vert": "vert_bouteille", "mat_vert_gris": "vert_pylone_1975"}.get(style(lg), "blanc_treillis_1976")


## Dessous de la passerelle à z (les guides des perches y pendent).
static func accroche(tg: TeleskiGare, z: float) -> Vector3:
	var xm: float = tg.lg._x_brin(true)
	return Vector3(xm + signf(xm) * X_PASS, tg._y_passerelle(z) - SOUS, z)


static func dessiner(tg: TeleskiGare, g: Node3D, zc: float) -> void:
	var lg: LigneRemontee = tg.lg
	var m: String = matiere(lg)
	var xm: float = lg._x_brin(true)
	var sm: float = signf(xm)
	var cx: float = lg.x_poulie(true)
	var Rp: float = LigneRemontee.R_POULIE_TKD
	var th: float = atan(LigneRemontee.PENTE_TKD)
	var b: Basis = Basis(Vector3.RIGHT, -th)
	var u: Vector3 = b * Vector3.UP
	var c: Vector3 = Vector3(cx, lg.H_CABLE_GARE + lg.dz_roue_tkd(), zc)
	var zf: float = z_fut(zc)
	var ys: float = tg._gy(g, cx, zf)
	var yt: float = c.y + 2.5
	# --- fût : viroles, chapeau, échelons, câble électrique ---
	RemonteeKit.boite_en(g, Vector3(1.3, 0.5, 1.3), Vector3(cx, ys - 0.12, zf), "beton")
	RetourTeleski.fut(g, Vector3(cx, ys, zf), Vector3(cx, yt, zf), R_FUT + 0.04, R_FUT, m, 20)
	for y in [yt - 0.03, yt - 0.62, tg._y_passerelle(zf) - 0.45, lerpf(ys, yt, 0.30)]:
		RemonteeKit.cylindre(g, R_FUT + 0.05, R_FUT + 0.05, 0.05, Transform3D(Basis.IDENTITY, Vector3(cx, y, zf)), m, 20)
	RemonteeKit.barre(g, Vector3(cx - sm * (R_FUT + 0.06), ys, zf + 0.10), Vector3(cx - sm * (R_FUT + 0.04), c.y, zf + 0.10), 0.022, "noir_mat", 6)
	var ye: float = ys + 2.3
	while ye < yt - 0.8:
		RemonteeKit.barre(g, Vector3(cx - 0.17, ye, zf + R_FUT + 0.12), Vector3(cx + 0.17, ye, zf + R_FUT + 0.12), 0.012, m, 5)
		for dx in [-0.17, 0.17]:
			RemonteeKit.barre(g, Vector3(cx + dx, ye, zf + R_FUT + 0.12), Vector3(cx + dx * 0.9, ye, zf + R_FUT - 0.05), 0.010, m, 4)
		ye += 0.32
	# potence de manutention : deux bras et leur contrefiche, au-dessus du moteur
	var pt: Vector3 = Vector3(cx, yt + 0.35, zf + 1.75)
	for dx2 in [-0.2, 0.2]:
		RemonteeKit.barre(g, Vector3(cx + dx2, yt - 0.05, zf), pt + Vector3(dx2 * 0.3, 0, 0), 0.035, m, 6)
	RemonteeKit.barre(g, Vector3(cx, yt - 0.60, zf + R_FUT), pt, 0.035, m, 6)
	RemonteeKit.barre(g, Vector3(cx, yt - 0.02, zf + 0.85), Vector3(cx, yt - 0.18, zf + 0.85), 0.025, m, 5)
	# --- charpente en long, de la roue à la poulie de déviation : deux longerons au niveau du rail ---
	var xi: float = cx + sm * TeleskiGare.L_PASSERELLE * 0.5          # (celui qui porte les consoles du rail)
	var xo: float = cx - sm * 0.34
	var z_av: float = TeleskiGare.Z_ESCALIER - 0.35
	var bas := func(x: float, z: float, dy: float = -0.08) -> Vector3: return Vector3(x, tg._y_passerelle(z) + dy, z)
	RemonteeKit.poutre(g, bas.call(xi, z_av), bas.call(xi, zc + 0.35), 0.10, 0.20, m)
	RemonteeKit.poutre(g, bas.call(xo, zf - 1.6), bas.call(xo, zc + 0.35), 0.10, 0.20, m)
	for z in [zf - 1.6, zf - R_FUT - 0.08, zf + R_FUT + 0.08, zc + 0.35]:
		RemonteeKit.poutre(g, bas.call(xi, z), bas.call(xo, z), 0.09, 0.16, m)
	RemonteeKit.barre(g, bas.call(xo, zf - 1.6), bas.call(xi, zf - 3.0), 0.035, m, 6)
	# haubans rigides, de la tête du fût aux longerons, devant et derrière
	for zh in [zf - 2.9, zf - 1.5]:
		RemonteeKit.barre(g, Vector3(cx + sm * R_FUT, yt - 0.62, zf), bas.call(xi, zh, 0.02), 0.04, m, 8)
	RemonteeKit.barre(g, Vector3(cx - sm * R_FUT, yt - 0.62, zf), bas.call(xo, zf - 1.55, 0.02), 0.04, m, 8)
	for xh in [xi, xo]:
		RemonteeKit.barre(g, Vector3(cx + signf(xh - cx) * R_FUT, yt - 0.62, zf), bas.call(xh, zc + 0.1, 0.02), 0.04, m, 8)
		RemonteeKit.barre(g, Vector3(cx + signf(xh - cx) * R_FUT, yt - 1.15, zf), bas.call(xh, zf + 0.95, 0.02), 0.03, m, 6)
	# --- roue motrice : fusée, réducteur, moteur debout (rouge sous sa coiffe blanche ; peint comme la gare en vert) ---
	RemonteeKit.cylindre(g, 0.09, 0.09, 0.40, Transform3D(b, c - u * 0.10), "acier", 12)
	RemonteeKit.boite(g, Vector3(0.66, 0.10, 0.66), Transform3D(b, c + u * 0.24), m)
	RemonteeKit.cylindre(g, 0.30, 0.22, 0.36, Transform3D(b, c + u * 0.46), "peinture_gris", 20)
	var blanc: bool = style(lg) == "mat_blanc"
	RemonteeKit.cylindre(g, 0.19, 0.28, 0.58, Transform3D(b, c + u * 0.93), "rouge_rondelle" if blanc else m, 20)
	RemonteeKit.cylindre(g, 0.35, 0.33, 0.36, Transform3D(b, c + u * 1.34), "blanc_plaque" if blanc else m, 22)
	RemonteeKit.boite(g, Vector3(0.14, 0.26, 0.20), Transform3D(b, c + u * 0.92 + b * Vector3(-sm * 0.28, 0, 0)), "rouge_rondelle" if blanc else m)
	RemonteeKit.tube(g, PackedVector3Array([c + u * 1.1 + b * Vector3(sm * 0.26, 0, -0.1), c + u * 0.75 + b * Vector3(sm * 0.42, 0, -0.35),
		c + u * 0.35 + b * Vector3(sm * 0.25, 0, -1.0), Vector3(cx, c.y - 0.5, zf + R_FUT + 0.03)]), 0.028, "noir_mat", 6)
	# --- grande poulie du brin retour, sur le longeron de l'autre flanc ---
	var pc: Vector3 = lg.poulie_retour_tkd() - Vector3(0, g.position.y, 0)
	var w: Vector2 = lg._tangence_retour_tkd()[1]
	tg._poulie_verticale(g, pc, Rp, -1.0, atan2(-w.x, -w.y))
	var ap: Vector3 = Vector3(pc.x + sm * 0.16, pc.y, pc.z)
	RemonteeKit.poutre(g, Vector3(xo, pc.y, pc.z), ap, 0.11, 0.11, m)
	RemonteeKit.poutre(g, bas.call(xo, pc.z), Vector3(xo, pc.y + 0.06, pc.z), 0.10, 0.10, m)
	for dz in [-0.8, 0.8]:
		RemonteeKit.barre(g, bas.call(xo, pc.z + dz), Vector3(xo, pc.y, pc.z), 0.022, m, 5)
	# --- poulie de déviation au nez et sa charpente extérieure, liée au reste par des arceaux au-dessus du câble ---
	var Rv: float = PyloneRemontee.R_POULIE_PYL_TKD
	var pv: Vector3 = Vector3(xm, lg.y_cable(0.0) - g.position.y + Rv + 0.02, 0.0)
	tg._poulie_verticale(g, pv, Rv)
	var xe: float = xm + sm * X_EXT
	var ext := func(z: float, dy: float = 0.0) -> Vector3: return Vector3(xe, tg._y_passerelle(z) + 0.42 + dy, z)
	var z2: float = zf - 0.2
	RemonteeKit.poutre(g, ext.call(-0.15), ext.call(z2), 0.10, 0.18, m)
	RemonteeKit.cylindre(g, 0.04, 0.04, X_EXT, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3((xe + xm) * 0.5, pv.y, 0.0)), "acier", 10)
	RemonteeKit.poutre(g, Vector3(xe, pv.y - 0.1, 0), ext.call(0.0), 0.10, 0.12, m)
	RemonteeKit.barre(g, Vector3(xe, pv.y, 0), ext.call(1.3), 0.03, m, 6)
	for za in [z_av, (z_av + z2) * 0.5, z2]:
		RemonteeKit.poutre(g, bas.call(xi, za), bas.call(xi, za, 0.42), 0.07, 0.07, m)
		RemonteeKit.poutre(g, bas.call(xi, za, 0.42), ext.call(za), 0.07, 0.10, m)
	RemonteeKit.barre(g, Vector3(cx + sm * R_FUT, yt - 0.62, zf), ext.call(z_av), 0.04, m, 8)
	# --- passerelle suspendue, côté file : caillebotis, suspentes qui font poteaux, deux lisses ---
	var x1: float = xm + sm * X_PASS
	var x2: float = x1 + sm * L_PASS
	var zp0: float = -0.75
	var zp1: float = zc + 0.9
	var sol := func(x: float, z: float, dy: float = 0.0) -> Vector3: return Vector3(x, tg._y_passerelle(z) - SOUS + dy, z)
	var xa: float = (x1 + x2) * 0.5
	RemonteeKit.poutre(g, sol.call(xa, zp0), sol.call(xa, zp1), L_PASS, 0.04, "caillebotis")
	for x in [x1, x2]:
		RemonteeKit.poutre(g, sol.call(x, zp0, -0.04), sol.call(x, zp1, -0.04), 0.05, 0.10, m)
	var n: int = 6
	for k in range(n + 1):
		var zk: float = lerpf(zp0, zp1, float(k) / n)
		RemonteeKit.barre(g, sol.call(x2, zk), sol.call(x2, zk, 1.10), 0.022, m, 6)
		RemonteeKit.barre(g, sol.call(x1, zk, -0.04), sol.call(x2, zk, -0.04), 0.022, m, 5)
		if zk > -0.2 and zk < z2 + 0.3:
			RemonteeKit.barre(g, sol.call(x1, zk), ext.call(zk), 0.025, m, 6)
	for dy in [0.55, 1.10]:
		RemonteeKit.barre(g, sol.call(x2, zp0, dy), sol.call(x2, zp1, dy), 0.022, m, 6)
		for zb in [zp0, zp1]:
			RemonteeKit.barre(g, sol.call(x1, zb, dy), sol.call(x2, zb, dy), 0.022, m, 6)
	for zb2 in [zp0, zp1]:
		RemonteeKit.barre(g, sol.call(x1, zb2), sol.call(x1, zb2, 1.10), 0.022, m, 6)
	# (bout arrière tenu par un bras qui passe derrière le tour des perches, plus haut que la roue)
	RemonteeKit.poutre(g, bas.call(xi, zc + 0.35, 0.32), sol.call(x1, zc + 0.35, SOUS + 0.24), 0.07, 0.09, m)
	RemonteeKit.poutre(g, bas.call(xi, zc + 0.35), bas.call(xi, zc + 0.35, 0.36), 0.07, 0.07, m)
	RemonteeKit.barre(g, sol.call(x1, zc + 0.35), sol.call(x1, zc + 0.35, SOUS + 0.24), 0.028, m, 6)
	# nom de la ligne sur le fût, face à l'arrivée des skieurs
	var lab: MeshInstance3D = RemonteeKit.texte_fige(g, lg.nom_court().to_upper(), 64, 0.0030, Color(0.08, 0.20, 0.55))
	RemonteeKit.boite_en(g, Vector3(1.15, 0.28, 0.03), Vector3(cx, ys + 2.45, zf + R_FUT + 0.17), "blanc_plaque")
	lab.position = Vector3(cx, ys + 2.45, zf + R_FUT + 0.19)


static func collisions(tg: TeleskiGare, zc: float) -> Array:
	var cx: float = tg.lg.x_poulie(true)
	var z: float = z_fut(zc)
	return [[Vector3(0.60, 4.0, 0.60), Vector3(cx, tg._sol_g(cx, z) + 2.0, z)]]
