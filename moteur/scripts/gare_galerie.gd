class_name GareGalerie
extends RefCounted
## Couloir de tôle en porte-à-faux devant une gare (clé « galerie » d'une halle, GareFunitel) : la ligne entre par son bout
## ouvert, au-dessus de la pente, à l'abri du vent. Charpente apparente dedans, dessous sombre, chevalets d'acier inclinés
## et piles de béton jusqu'au sol. D'après photos (Perdrix 1974, gare amont) ; longueur et largeur relevées sur la photo
## aérienne IGN de 2004, hauteurs ESTIMÉES.
##   {"cotes": [longueur, demi-largeur, hauteur, plancher sous le quai],
##    "mur", "bout" (dernier tiers : bandes), "dessous", "charpente", "jambes": matières,
##    "chevalets": [[z du pied, z haut avant, z haut arrière], …], "piles": [[z, largeur, longueur], …]}   z : m devant la halle
## Repère : celui de l'enveloppe ; le couloir va de z = 0 à z = −longueur.


static func construire(lg: LigneRemontee, n: Node3D, f: Dictionary) -> void:
	var l: float = f["cotes"][0]
	var w: float = f["cotes"][1]
	var h: float = f["cotes"][2]
	var y0: float = -float(f["cotes"][3])
	var z1: float = 0.33                       # (contre la façade de la halle)
	var ch: String = f["charpente"]
	var ds: String = f["dessous"]
	# longs pans nervurés : tôle claire, puis bandes alternées au bout (tôles remplacées, photos)
	var zb: float = -l * 0.66
	for sx in [-1.0, 1.0]:
		var o: Vector2 = Vector2(sx, 0)
		GareFunitel._bande(n, Vector2(sx * w, zb), Vector2(sx * w, z1), o, y0, 0.0, {"h": h, "m": f["mur"], "cadre": f["mur"], "pas": 0.55})
		var k: int = 6
		for i in range(k):
			var a: float = lerpf(zb, -l, float(i) / k)
			var b: float = lerpf(zb, -l, (i + 1.0) / k)
			var m: String = f["mur"] if i % 2 == 1 else f["bout"]
			GareFunitel._bande(n, Vector2(sx * w, b), Vector2(sx * w, a), o, y0, 0.0, {"h": h, "m": m, "cadre": m, "pas": 0.55})
	# plancher, longerons et traverses du dessous
	RemonteeKit.boite_en(n, Vector3(2.0 * w, 0.14, l + z1), Vector3(0, y0 - 0.07, (z1 - l) * 0.5), ds)
	for x in [-w + 0.2, -w * 0.35, w * 0.35, w - 0.2]:
		RemonteeKit.boite_en(n, Vector3(0.26, 0.75, l), Vector3(x, y0 - 0.50, -l * 0.5), ds)
	var nt: int = int(l / 3.0)
	for i in range(nt + 1):
		RemonteeKit.boite_en(n, Vector3(2.0 * w, 0.34, 0.18), Vector3(0, y0 - 0.30, -lerpf(0.2, l - 0.1, float(i) / nt)), ds)
	# (marche entre le quai et le plancher du couloir)
	RemonteeKit.boite_en(n, Vector3(2.0 * w, -y0, 0.10), Vector3(0, y0 * 0.5 - 0.02, z1), "beton")
	# toit de bac, rives sombres, neige
	var yt: float = y0 + h
	RemonteeKit.boite_en(n, Vector3(2.0 * w + 0.3, 0.16, l + z1), Vector3(0, yt + 0.08, (z1 - l) * 0.5), "tole_grise")
	RemonteeKit.coussin(n, Vector3(2.0 * w - 0.2, 0.26, l - 0.6), Transform3D(Basis.IDENTITY, Vector3(0, yt + 0.26, -l * 0.5)), "neige_damee", 0.12)
	# charpente : portiques, croix dans les pans et sous le toit
	var np: int = maxi(3, int(round(l / 4.4)))
	for i in range(np + 1):
		var z: float = -lerpf(0.4, l - 0.12, float(i) / np)
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(n, Vector3(0.18, h, 0.18), Vector3(sx * (w - 0.20), y0 + h * 0.5, z), ch)
		RemonteeKit.boite_en(n, Vector3(2.0 * w - 0.4, 0.30, 0.18), Vector3(0, yt - 0.18, z), ch)
		if i == np:
			break
		var z2: float = -lerpf(0.4, l - 0.12, (i + 1.0) / np)
		for sx in [-1.0, 1.0]:
			RemonteeKit.poutre(n, Vector3(sx * (w - 0.16), y0 + 0.2, z), Vector3(sx * (w - 0.16), yt - 0.3, z2), 0.07, 0.07, ch)
			RemonteeKit.poutre(n, Vector3(sx * (w - 0.16), yt - 0.3, z), Vector3(sx * (w - 0.16), y0 + 0.2, z2), 0.07, 0.07, ch)
			RemonteeKit.poutre(n, Vector3(sx * (w - 0.3), yt - 0.16, z), Vector3(0, yt - 0.16, z2), 0.07, 0.07, ch)
	# pannes et passerelle de service au plafond, entre les deux voies
	for x in [-w * 0.62, 0.0, w * 0.62]:
		RemonteeKit.boite_en(n, Vector3(0.12, 0.14, l), Vector3(x, yt - 0.08, -l * 0.5), ch)
	# bout ouvert : cadre, et barre d'appui en travers
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(n, Vector3(0.34, h + 0.5, 0.30), Vector3(sx * (w - 0.05), y0 + h * 0.5 - 0.1, -l), ds)
	RemonteeKit.boite_en(n, Vector3(2.0 * w + 0.3, 0.45, 0.30), Vector3(0, yt - 0.05, -l), ds)
	RemonteeKit.boite_en(n, Vector3(2.0 * w, 0.5, 0.30), Vector3(0, y0 - 0.2, -l), ds)
	# chevalets : deux jambes par côté, en V dans le sens de la ligne, resserrées au pied
	var m: String = f["jambes"]
	for q in f["chevalets"]:
		for sx in [-1.0, 1.0]:
			var p: Vector3 = _pied(lg, n, Vector3(sx * w * 0.52, 0, -float(q[0])))
			RemonteeKit.boite_en(n, Vector3(1.5, 3.0, 1.9), p + Vector3(0, -1.1, 0), "beton")
			var hauts: Array = [Vector3(sx * (w - 0.5), y0 - 0.8, -float(q[1])), Vector3(sx * (w - 0.5), y0 - 0.8, -float(q[2]))]
			for i in range(2):
				RemonteeKit.poutre(n, p + Vector3(0, 0.1, 0.45 * (1.0 if i == 1 else -1.0)), hauts[i], 0.42, 0.36, m, Vector3.RIGHT)
			RemonteeKit.poutre(n, (p + Vector3(0, 0.1, 0)).lerp(hauts[0], 0.55), (p + Vector3(0, 0.1, 0)).lerp(hauts[1], 0.55), 0.20, 0.20, m)
		var g: Vector3 = _pied(lg, n, Vector3(-w * 0.52, 0, -float(q[0])))
		var d: Vector3 = _pied(lg, n, Vector3(w * 0.52, 0, -float(q[0])))
		for t in [[0.25, 0.75], [0.75, 0.25]]:
			var hg: Vector3 = Vector3(-w + 0.5, y0 - 0.8, -float(q[1]))
			var hd: Vector3 = Vector3(w - 0.5, y0 - 0.8, -float(q[1]))
			RemonteeKit.barre(n, g.lerp(hg, t[0]), d.lerp(hd, t[1]), 0.10, m, 8)
	for q in f["piles"]:
		var p: Vector3 = _pied(lg, n, Vector3(0, 0, -float(q[0])))
		var hp: float = y0 - 0.85 - p.y + 1.5
		if hp > 1.6:
			RemonteeKit.boite_en(n, Vector3(q[1], hp, q[2]), Vector3(0, y0 - 0.85 - hp * 0.5, p.z), "beton")


## Sol sous un point du couloir, repère de l'enveloppe.
static func _pied(lg: LigneRemontee, n: Node3D, p: Vector3) -> Vector3:
	var q: Vector3 = n.transform * p
	return Vector3(p.x, minf(lg._sol(q.x, q.z) - lg.terrain(-q.z), -0.2), p.z) if q.z > -1.0 \
		else Vector3(p.x, minf(lg._sol(q.x, q.z) - lg.terrain(lg.longueur_h()), -0.2), p.z)


## Murs, plancher et appuis : [taille, centre], repère de l'enveloppe.
static func boites(lg: LigneRemontee, f: Dictionary, aval: bool) -> Array:
	var l: float = f["cotes"][0]
	var w: float = f["cotes"][1]
	var h: float = f["cotes"][2]
	var y0: float = -float(f["cotes"][3])
	var o: Array = []
	for sx in [-1.0, 1.0]:
		o.append([Vector3(0.25, h, l), Vector3(sx * w, y0 + h * 0.5, -l * 0.5)])
	o.append([Vector3(2.0 * w, 0.8, l), Vector3(0, y0 - 0.42, -l * 0.5)])
	var xf: Transform3D = Transform3D(Basis.IDENTITY if aval else Basis(Vector3.UP, PI), Vector3(0, 0, 0.0 if aval else -lg.longueur_h()))
	var yg: float = lg.terrain(0.0 if aval else lg.longueur_h())
	for q in f["chevalets"]:
		for sx in [-1.0, 1.0]:
			var p: Vector3 = xf * Vector3(sx * w * 0.52, 0, -float(q[0]))
			o.append([Vector3(1.5, 4.0, 1.9), Vector3(sx * w * 0.52, lg._sol(p.x, p.z) - yg + 0.6, -float(q[0]))])
	for q in f["piles"]:
		var p2: Vector3 = xf * Vector3(0, 0, -float(q[0]))
		var ys: float = lg._sol(p2.x, p2.z) - yg
		o.append([Vector3(q[1], maxf(y0 - ys, 0.5), q[2]), Vector3(0, (y0 + ys) * 0.5, -float(q[0]))])
	return o
