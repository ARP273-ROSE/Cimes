extends RefCounted
## Petites formes pour maillages construits à la main (trains, édifices) : surfaces par matière, quadrilatères, boîtes,
## cylindres, coupoles, profils extrudés. Rien ici ne touche à la scène : utilisable hors du fil principal.


## Une surface en construction (sommets et normales, trois par triangle ; couleurs de sommets facultatives : une par
## sommet, ou aucune).
class Surf:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()


## Surface de la matière `nom` dans `d` (créée au besoin).
static func surf(d: Dictionary, nom: String) -> Surf:
	var s: Surf = d.get(nom)
	if s == null:
		s = Surf.new()
		d[nom] = s
	return s


static func tri(s: Surf, a: Vector3, b: Vector3, c: Vector3) -> void:
	var nrm: Vector3 = (c - a).cross(b - a).normalized()
	s.v.append(a)
	s.v.append(b)
	s.v.append(c)
	s.n.append(nrm)
	s.n.append(nrm)
	s.n.append(nrm)


## Triangle tourné pour regarder vers `dehors`.
static func tri_vers(s: Surf, a: Vector3, b: Vector3, c: Vector3, dehors: Vector3) -> void:
	if (c - a).cross(b - a).dot(dehors) >= 0.0:
		tri(s, a, b, c)
	else:
		tri(s, a, c, b)


## Quadrilatère a-b-c-d (deux triangles), face vue quand a, b, c, d tournent dans le sens des aiguilles d'une montre.
static func quad(s: Surf, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var nrm: Vector3 = (d - a).cross(b - a).normalized()
	if nrm == Vector3.ZERO:
		nrm = (d - b).cross(c - b).normalized()
	for p in [a, b, c, a, c, d]:
		s.v.append(p)
		s.n.append(nrm)


## Le même, tourné pour regarder vers `dehors`.
static func quad_vers(s: Surf, a: Vector3, b: Vector3, c: Vector3, d: Vector3, dehors: Vector3) -> void:
	if (d - a).cross(b - a).dot(dehors) >= 0.0:
		quad(s, a, b, c, d)
	else:
		quad(s, d, c, b, a)


## Boîte de `lo` à `hi` dans le repère `x` (identité : alignée sur les axes). `faces` : bits des faces gardées
## (1 −x, 2 +x, 4 −y, 8 +y, 16 −z, 32 +z).
static func boite(s: Surf, lo: Vector3, hi: Vector3, x: Transform3D = Transform3D.IDENTITY, faces: int = 63) -> void:
	var p: Array = []
	for k in range(8):
		p.append(x * Vector3(hi.x if k & 1 else lo.x, hi.y if k & 2 else lo.y, hi.z if k & 4 else lo.z))
	var b: Basis = x.basis
	if faces & 16:
		quad_vers(s, p[0], p[2], p[3], p[1], -b.z)
	if faces & 32:
		quad_vers(s, p[5], p[7], p[6], p[4], b.z)
	if faces & 1:
		quad_vers(s, p[4], p[6], p[2], p[0], -b.x)
	if faces & 2:
		quad_vers(s, p[1], p[3], p[7], p[5], b.x)
	if faces & 8:
		quad_vers(s, p[2], p[6], p[7], p[3], b.y)
	if faces & 4:
		quad_vers(s, p[4], p[0], p[1], p[5], -b.y)


## Cylindre d'axe y du repère `x`, de y0 à y1, rayons r0 (bas) et r1 (haut), normales lissées. `bouts` : 1 bas, 2 haut.
static func cylindre(s: Surf, x: Transform3D, r0: float, r1: float, y0: float, y1: float, cotes: int = 16, bouts: int = 3,
		a0: float = 0.0, a1: float = TAU) -> void:
	var pente: float = (r0 - r1) / maxf(y1 - y0, 1e-4)
	for k in range(cotes):
		var ang_a: float = lerpf(a0, a1, float(k) / cotes)
		var ang_b: float = lerpf(a0, a1, float(k + 1) / cotes)
		var da: Vector3 = Vector3(cos(ang_a), 0.0, sin(ang_a))
		var db: Vector3 = Vector3(cos(ang_b), 0.0, sin(ang_b))
		var p0: Vector3 = x * (da * r0 + Vector3(0.0, y0, 0.0))
		var p1: Vector3 = x * (db * r0 + Vector3(0.0, y0, 0.0))
		var p2: Vector3 = x * (db * r1 + Vector3(0.0, y1, 0.0))
		var p3: Vector3 = x * (da * r1 + Vector3(0.0, y1, 0.0))
		var na: Vector3 = (x.basis * (da + Vector3(0.0, pente, 0.0))).normalized()
		var nb: Vector3 = (x.basis * (db + Vector3(0.0, pente, 0.0))).normalized()
		for e in [[p0, na], [p2, nb], [p3, na], [p0, na], [p1, nb], [p2, nb]]:
			s.v.append(e[0])
			s.n.append(e[1])
		if bouts & 1 and r0 > 0.0:
			tri_vers(s, x * Vector3(0.0, y0, 0.0), p0, p1, -x.basis.y)
		if bouts & 2 and r1 > 0.0:
			tri_vers(s, x * Vector3(0.0, y1, 0.0), p3, p2, x.basis.y)


## Calotte de sphère de rayon r, centre à l'origine du repère `x`, de la latitude lat0 à lat1 (rad, π/2 : le pôle), entre
## les longitudes a0 et a1.
static func calotte(s: Surf, x: Transform3D, r: float, lat0: float, lat1: float, cotes: int = 24, tranches: int = 8,
		a0: float = 0.0, a1: float = TAU) -> void:
	for i in range(tranches):
		var la: float = lerpf(lat0, lat1, float(i) / tranches)
		var lb: float = lerpf(lat0, lat1, float(i + 1) / tranches)
		for k in range(cotes):
			var ang_a: float = lerpf(a0, a1, float(k) / cotes)
			var ang_b: float = lerpf(a0, a1, float(k + 1) / cotes)
			var d: Array = []
			for e in [[la, ang_a], [lb, ang_a], [lb, ang_b], [la, ang_b]]:
				d.append(Vector3(cos(e[0]) * cos(e[1]), sin(e[0]), cos(e[0]) * sin(e[1])))
			for j in [0, 2, 1, 0, 3, 2]:
				s.v.append(x * ((d[j] as Vector3) * r))
				s.n.append((x.basis * (d[j] as Vector3)).normalized())


## Profil en travers (x à droite, y en haut) extrudé du repère `a` au repère `b` : un quadrilatère par segment, face
## vue du côté gauche du profil parcouru (profil donné dans le sens des aiguilles d'une montre vu de l'avant).
static func extruder(s: Surf, a: Transform3D, b: Transform3D, profil: PackedVector2Array) -> void:
	for k in range(profil.size() - 1):
		var p0: Vector3 = Vector3(profil[k].x, profil[k].y, 0.0)
		var p1: Vector3 = Vector3(profil[k + 1].x, profil[k + 1].y, 0.0)
		quad(s, a * p0, b * p0, b * p1, a * p1)


## Maillage des surfaces `d` (matière → Surf), matières prises dans `mats` (nom → Material).
static func maillage(d: Dictionary, mats: Dictionary) -> ArrayMesh:
	var m: ArrayMesh = ArrayMesh.new()
	for nom in d:
		var s: Surf = d[nom]
		if s.v.is_empty():
			continue
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = s.v
		a[Mesh.ARRAY_NORMAL] = s.n
		if s.c.size() == s.v.size():
			a[Mesh.ARRAY_COLOR] = s.c
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		if mats.has(nom):
			if (mats[nom] as Material).resource_name == "":
				(mats[nom] as Material).resource_name = String(nom)      # (banc_nuit_structures : parties lumineuses déclarées par nom)
			m.surface_set_material(m.get_surface_count() - 1, mats[nom])
	return m


## Couleur `col` aux sommets de `s` qui n'en ont pas encore (ceux posés depuis la dernière teinte).
static func teindre(s: Surf, col: Color) -> void:
	for _i in range(s.v.size() - s.c.size()):
		s.c.append(col)


## Nombre de triangles des surfaces `d`.
static func triangles(d: Dictionary) -> int:
	var n: int = 0
	for nom in d:
		n += (d[nom] as Surf).v.size() / 3
	return n


## Vitre claire quand on regarde à travers (demande du 01/01/2027 : ni teinte bleutée ni assombrissement) : sa teinte
## s'efface tout près de l'œil et ne revient qu'avec la distance, où elle fait voir la vitre d'une cabine ou d'une façade.
const VERRE_PRES: float = 3.5
const VERRE_LOIN: float = 18.0


static func verre_clair(m: StandardMaterial3D, neutre: bool = false) -> void:
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = VERRE_PRES
	m.distance_fade_max_distance = VERRE_LOIN
	# le reflet reste, à toute distance : lumière AJOUTÉE (ni teinte ni ombre), surtout de biais. Sans lui, du quai, la
	# vitre disparaissait et la cabine paraissait ouverte, ses passagers dehors.
	var r: StandardMaterial3D = StandardMaterial3D.new()
	r.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	r.albedo_color = Color(0.015, 0.015, 0.015, 1.0)
	r.roughness = 0.08
	r.metallic_specular = 0.3
	r.cull_mode = m.cull_mode
	m.next_pass = r
	if neutre:
		var c: Color = m.albedo_color
		var g: float = c.get_luminance()
		m.albedo_color = Color(g, g, g, c.a)


## Matière simple : couleur, rugosité, métal ; `emission` > 0 : lumineuse ; alpha < 1 : vitrage.
static func matiere(c: Color, rugosite: float = 0.8, metal: float = 0.0, emission: float = 0.0, double_face: bool = false) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rugosite
	m.metallic = metal
	if c.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if rugosite <= 0.2:                            # (vitrage ; filets et grillages, mats, gardent leur teinte)
			verre_clair(m, true)
	if double_face:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = emission
	return m
