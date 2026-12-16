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
##   garde_corps  c, r, h, m ;   barre  c, b (autre bout), r, m (câble ou barre droite, sans collision).     « solide » : false pour une pièce qu'on traverse (par défaut : boîtes et cylindres pleins).
##   ascenseur  c (palier bas, au sol), b (palier haut), r (rayon des paliers, 0,5 à 5 m), m (encadrement des portes),
##             vers (azimut de la sortie, degrés) : le skieur à pied qui attend ASC_ATTENTE s sur un palier est porté
##             à l'autre (ascenseur dans le rocher, cabine non dessinée).
##   depart    c (point au sol où le skieur arrive), vers (azimut du regard, degrés), nom (60 caractères au plus) : point
##             de départ proposé sur la carte (rien n'est dessiné dans l'édifice).

const F: GDScript = preload("res://cimes/formes.gd")
const FICHIER: String = "edifices.json"
const TAILLE_MAX: int = 2 * 1024 * 1024
const EDIFICES_MAX: int = 16
const PIECES_MAX: int = 300
const MATIERES_MAX: int = 48
const PORTEE: float = 9000.0

var pret: bool = false
var edifices: Array = []                   # {cle, noeud, pieces, triangles}
var _mats: Dictionary = {}
## Ascenseurs : [palier bas, palier haut (monde), rayon, direction de la sortie (monde)] ; _asc_local : ceux de l'édifice en
## cours de lecture, dans son repère.
var ascenseurs: Array = []
var _asc_local: Array = []
## Inscriptions en texte simple (pièce « texte » : nom d'une gare, altitudes…), jamais de logo : [transform local, texte,
## hauteur des lettres (m), couleur] de l'édifice en cours, posées en Label3D sur son nœud.
var _textes_local: Array = []
const TEXTE_MAX: int = 60
var departs: Array = []                    # points de départ : [position (monde), cap du regard (rad), nom]
var _dep_local: Array = []
const DEPARTS_MAX: int = 24
var _percees_solides: bool = true          # tous les rochers percés de l'édifice en cours portent (pièces `solide`)
var _percees_local: Array = []             # boîtes du relief de la station cachées, édifice en cours (Transform3D locales)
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
		var d: Dictionary = e
		var surfaces: Dictionary = {}
		var corps: StaticBody3D = StaticBody3D.new()
		corps.collision_layer = CollisionsJeu.COUCHE_DECOR
		corps.collision_mask = 0
		var n_pieces: int = 0
		_asc_local = []
		_textes_local = []
		_dep_local = []
		_percees_local = []
		_percees_solides = true
		for p in (d["pieces"] as Array).slice(0, PIECES_MAX):
			if p is Dictionary and _piece(p, surfaces, corps):
				n_pieces += 1
		if n_pieces == 0:
			corps.free()
			continue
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
		for a in _asc_local:
			ascenseurs.append([noeud.transform * (a[0] as Vector3), noeud.transform * (a[1] as Vector3), a[2],
				noeud.transform.basis * Vector3(cos(float(a[3])), 0.0, sin(float(a[3])))])
		for dp in _dep_local:
			if departs.size() < DEPARTS_MAX:
				var vu: Vector3 = noeud.transform.basis * Vector3(cos(float(dp[1])), 0.0, sin(float(dp[1])))
				departs.append([noeud.transform * (dp[0] as Vector3), atan2(-vu.x, -vu.z), dp[2]])
		edifices.append({"cle": _nom(d.get("cle")), "noeud": noeud, "pieces": n_pieces, "triangles": F.triangles(surfaces)})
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


## Une pièce : ses faces dans `surfaces`, sa forme de collision dans `corps`. Faux si elle est mal formée.
func _piece(p: Dictionary, surfaces: Dictionary, corps: StaticBody3D) -> bool:
	var c: Variant = _v3(p.get("c"), -400.0, 400.0)
	if c == null or not (p.get("f") is String):
		return false
	var m: RefCounted = F.surf(surfaces, _mat(p.get("m")))
	var solide: bool = p.get("solide", true) != false
	match String(p["f"]):
		"boite":
			var t: Variant = _v3(p.get("t"), 0.01, 300.0)
			if t == null:
				return false
			var x: Transform3D = Transform3D(Basis(Vector3.UP, -deg_to_rad(float(p["cap"])) if _nombre(p.get("cap"), -360.0, 360.0) else 0.0), c)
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
		"barre":
			# barre ou câble droit de c à b (haubans, câbles de suspension) : sans collision
			var b: Variant = _v3(p.get("b"), -400.0, 400.0)
			if b == null or not _nombre(p.get("r"), 0.005, 5.0) or ((b as Vector3) - (c as Vector3)).length() < 0.05:
				return false
			var axe: Vector3 = ((b as Vector3) - (c as Vector3))
			var y: Vector3 = axe.normalized()
			var x0: Vector3 = (Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).cross(y).normalized()
			var bz: Basis = Basis(x0, y, x0.cross(y))
			F.cylindre(m, Transform3D(bz, c), float(p["r"]), float(p["r"]), 0.0, axe.length(), 6)
		"relief":
			# rocher levé finement (aiguille, piton) : hauteurs au-dessus de c, rangées du nord au sud, d'ouest en est ;
			# une valeur négative est un trou (le relief de la station y reste seul). Facettes peu pentues : « m_plat ».
			var nn: Variant = p.get("n")
			var hh: Variant = p.get("h")
			if not (nn is Array) or (nn as Array).size() != 2 or not _nombre(nn[0], 2.0, 200.0) or not _nombre(nn[1], 2.0, 200.0):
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
			var plat: RefCounted = F.surf(surfaces, _mat(p.get("m_plat", p.get("m"))))
			var autre: RefCounted = F.surf(surfaces, _mat(p.get("m_variante", p.get("m"))))
			var o: Vector3 = (c as Vector3) - Vector3((nx - 1) * pas_r * 0.5, 0.0, (nz - 1) * pas_r * 0.5)
			var gal: Array = _galeries(p.get("galeries"))
			var faces: PackedVector3Array = PackedVector3Array()
			for j in range(nz - 1):
				for i in range(nx - 1):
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
							F.tri_vers(plat if absf(nrm.y) > 0.82 else raide, t3[0], t3[1], t3[2], Vector3.UP)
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
				var carte: HeightMapShape3D = HeightMapShape3D.new()
				carte.map_width = nx
				carte.map_depth = nz
				var hc: PackedFloat32Array = hs.duplicate()
				for k in range(hc.size()):
					hc[k] = maxf(hc[k], 0.0) / pas_r
				carte.map_data = hc
				var cs3: CollisionShape3D = CollisionShape3D.new()
				cs3.shape = carte
				cs3.position = c
				cs3.scale = Vector3(pas_r, pas_r, pas_r)
				corps.add_child(cs3)
			var pc: Variant = p.get("percer")
			if pc is Array and (pc as Array).size() == 4 and _nombre(pc[0], -400.0, 400.0) and _nombre(pc[1], -400.0, 400.0) \
					and _nombre(pc[2], -400.0, 400.0) and _nombre(pc[3], -400.0, 400.0) and float(pc[1]) > float(pc[0]) \
					and float(pc[3]) > float(pc[2]):
				# (de 30 m sous la base du rocher à 30 m au-dessus de son plus haut point)
				var y0: float = (c as Vector3).y - 30.0
				var y1: float = (c as Vector3).y + hs[0] + 30.0
				for k in range(hs.size()):
					y1 = maxf(y1, (c as Vector3).y + hs[k] + 30.0)
				_percees_solides = _percees_solides and solide
				_percees_local.append(Transform3D(Basis(Vector3((float(pc[1]) - float(pc[0])) * 0.5, 0, 0), Vector3(0, (y1 - y0) * 0.5, 0),
					Vector3(0, 0, (float(pc[3]) - float(pc[2])) * 0.5)), Vector3((float(pc[0]) + float(pc[1])) * 0.5, (y0 + y1) * 0.5,
					(float(pc[2]) + float(pc[3])) * 0.5)))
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
			_asc_local.append([c, b2, float(p["r"]), vers])
			# encadrement de porte à chaque palier, face à la sortie (sans collision)
			var dehors3: Vector3 = Vector3(cos(vers), 0.0, sin(vers))
			for q in [c, b2]:
				var xa: Transform3D = Transform3D(Basis(Vector3.UP.cross(dehors3), Vector3.UP, dehors3), (q as Vector3) - dehors3 * float(p["r"]))
				F.boite(m, Vector3(-0.75, 0.0, -0.1), Vector3(-0.6, 2.3, 0.1), xa)
				F.boite(m, Vector3(0.6, 0.0, -0.1), Vector3(0.75, 2.3, 0.1), xa)
				F.boite(m, Vector3(-0.75, 2.3, -0.1), Vector3(0.75, 2.5, 0.1), xa)
		"depart":
			if not (p.get("nom") is String) or String(p["nom"]).strip_edges() == "" or String(p["nom"]).length() > 60:
				return false
			_dep_local.append([c, deg_to_rad(float(p["vers"])) if _nombre(p.get("vers"), -360.0, 360.0) else 0.0,
				String(p["nom"]).strip_edges()])
		_:
			return false
	return true


## Ascenseurs : le skieur à pied, immobile sur un palier, est porté à l'autre après ASC_ATTENTE s ; il faut sortir
## du palier avant de reprendre l'ascenseur.
func _process(delta: float) -> void:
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
