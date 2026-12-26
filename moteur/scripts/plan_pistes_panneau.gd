extends Node3D
## Panneau lumineux de plan des pistes (25/12/2026, point 9 bis ; d'après une photo d'un grand panneau à pieds gainés de
## rouge, jamais copiée). Un grand panneau sur deux poteaux à boudins rouges, posé près des gares de départ les plus
## fréquentées du domaine, hors des pistes et à l'écart des axes des remontées.
##  - Le plan est DESSINÉ ICI depuis nos pistes et nos remontées : le tracé vient de CartePistes (le même maillage que
##    la carte du jeu, pas de double), sur un fond de relief ombré calculé depuis notre relief. Aucun plan de station
##    n'est copié. Aucun logo, aucune marque, aucun nom d'exploitant.
##  - Un voyant vert ou rouge par remontée (à sa gare de départ, avec son numéro) et par piste nommée (au milieu de son
##    plus long tronçon), et la liste « ouvert / fermé » sur le côté ; bandeau à diodes en haut avec les comptes.
##  - ÉTAT : celui du jeu. Pistes : DomaineSkiable.piste_fermee. Remontées : hors service (panne grave de
##    ExploitationRemontee) ou fermée par réglage (`fermer_remontee`, `--remontees-fermees=Nom;Nom`). Hors des heures
##    d'exploitation du jeu (OccupationRemontees.OUVERTURE … FERMETURE, les mêmes pour toutes les lignes : le jeu n'a
##    pas d'horaire par remontée), tout est affiché fermé. RÉGLAGE SIMPLE, à remplacer par de vrais horaires.
##  - Source réelle plus tard : il faudrait, par station, une table « nom de remontée ou de piste → ouvert / fermé »
##    (et les horaires par remontée), lue hors de la boucle de jeu puis passée à `fermer_remontee` et à
##    `DomaineSkiable.fermer_piste` ; le panneau suit sans autre changement. Rien n'est lu en ligne ici.
## Fluidité : UNE texture pour tous les panneaux, dessinée dans un SubViewport en « une fois », relue en image à mipmaps
## puis laissée telle quelle ; redessinée seulement quand l'état change (comparé une fois par seconde, et seulement si
## un panneau est à portée de la caméra). Pas de collision. Toutes les cotes sont ESTIMÉES.

const TEX: Vector2i = Vector2i(2048, 1344)
const L_ECRAN: float = 4.20            # largeur de l'écran (ESTIMÉ)
const H_ECRAN: float = 4.20 * 1344.0 / 2048.0
const Y_BAS: float = 1.15              # bas de l'écran au-dessus du sol (ESTIMÉ)
const D_POTEAU: float = 0.16           # (ESTIMÉ)
const D_BOUDIN: float = 0.50           # (ESTIMÉ)
const H_BOUDIN: float = 1.90           # (ESTIMÉ)
const EP_CAISSON: float = 0.14         # (ESTIMÉ)
const PORTEE: float = 420.0
const PORTEE_SUIVI: float = 450.0      # l'état n'est comparé que si un panneau est à cette distance de la caméra
const MAX_PANNEAUX: int = 8
const ECART_PANNEAUX: float = 450.0    # pas deux panneaux à moins de cette distance
const GARDE_AXE: float = 9.0           # distance au moins à l'axe d'une remontée
const GARDE_GARE: float = 13.0         # … et au point d'une gare
const BANDE: int = 150                 # bandeau à diodes (px)
const MARGE: int = 24
const L_PLAN: int = 1180
const VERT: Color = Color(0.10, 0.78, 0.20)
const ROUGE: Color = Color(0.92, 0.08, 0.08)
const AMBRE: Color = Color(1.0, 0.70, 0.10)

var dom: DomaineSkiable
var dir: RefCounted
var panneaux: Array = []               # [nœud, pied (Vector3), face (x, z)]
var revision: int = 0                  # nombre de dessins de la texture
var signature: String = ""             # état affiché (noms fermés)
var n_pistes: int = 0
var n_pistes_fermees: int = 0
var n_remontees: int = 0
var n_remontees_fermees: int = 0
var empreinte: int = 0                 # de l'image relue (0 sans écran)
var remontees_fermees: Dictionary = {} # nom de ligne → vrai (réglage)
var _vp: SubViewport = null
var _dessin: Dessin = null
var _tex: ImageTexture = null
var _mat_ecran: StandardMaterial3D = null
var _pistes: Array = []                # [nom affiché, couleur, milieu (monde), indices des tronçons]
var _centre: Vector2 = Vector2.ZERO    # du plan (monde)
var _echelle: float = 0.1              # px par mètre
var _fond_relief: ImageTexture = null
var _cle_fond: int = -1
var _t: float = 0.0
var _attente: bool = false


func _ready() -> void:
	set_process(false)


static func _rect_plan() -> Rect2:
	return Rect2(MARGE, BANDE + MARGE, L_PLAN, TEX.y - BANDE - 2 * MARGE)


func construire(d: DomaineSkiable, directions: RefCounted) -> void:
	dom = d
	dir = directions
	_lister_pistes()
	var places: Array = _placer()
	if places.is_empty():
		print("[PlanPistes] aucun emplacement de panneau")
		return
	_cadrer()
	await _relief_ombre()
	if dom._abandon:
		return
	_mat_ecran = StandardMaterial3D.new()
	_mat_ecran.resource_name = "plan_pistes_ecran"
	_mat_ecran.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED     # (écran lumineux : lisible la nuit)
	_mat_ecran.albedo_color = Color(0.10, 0.11, 0.13)
	_mat_ecran.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for pl in places:
		_poser(pl[0], pl[1])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--remontees-fermees="):
			for nom in a.trim_prefix("--remontees-fermees=").split(";", false):
				fermer_remontee(nom, true)
	print("[PlanPistes] %d panneaux, %d pistes nommées, échelle %.4f px/m" % [panneaux.size(), _pistes.size(), _echelle])
	set_process(true)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var p: Vector3 = cam.global_position
	for e in panneaux:
		if (e[1] as Vector3).distance_squared_to(p) < PORTEE_SUIVI * PORTEE_SUIVI:
			suivre_etat()
			return


## Ferme ou rouvre une remontée par son nom (réglage ; en plus des pannes graves et des heures d'exploitation).
func fermer_remontee(nom: String, ferme: bool = true) -> void:
	var cle: String = nom.strip_edges().to_lower()
	if ferme:
		remontees_fermees[cle] = true
	else:
		remontees_fermees.erase(cle)


## Heures d'exploitation du jeu (les mêmes pour tout le domaine).
static func exploitation_ouverte() -> bool:
	var h: float = OccupationRemontees.heure()
	return h >= OccupationRemontees.OUVERTURE and h <= OccupationRemontees.FERMETURE


func remontee_fermee(lg: LigneRemontee) -> bool:
	if not exploitation_ouverte() or remontees_fermees.has(lg.nom_ligne.to_lower()):
		return true
	return lg._exploit != null and lg._exploit.hors_service()


func _principal() -> Node:
	var n: Node = dom.get_parent()
	while n != null:
		if "remontees" in n:
			return n
		n = n.get_parent()
	return null


func _lignes() -> Array:
	var m: Node = _principal()
	var rm: Variant = m.get("remontees") if m != null else null
	var out: Array = []
	if rm != null:
		for e in (rm as Node).get("lignes"):
			out.append(e[0])
	out.sort_custom(func(a: LigneRemontee, b: LigneRemontee) -> bool: return a.nom_ligne.naturalnocasecmp_to(b.nom_ligne) < 0)
	return out


## Compare l'état du jeu à celui qui est affiché ; ne redessine que s'il a changé.
func suivre_etat() -> void:
	if _mat_ecran == null or _attente:
		return
	var ouvert: bool = exploitation_ouverte()
	var lp: Array = []
	var lr: Array = []
	var sig: PackedStringArray = PackedStringArray()
	var nf: int = 0
	for e in _pistes:
		var f: bool = not ouvert
		for i in e[3]:
			f = f or dom.piste_fermee(i)
		lp.append([e[0], e[1], e[2], f])
		if f:
			nf += 1
			sig.append(e[0])
	var nrf: int = 0
	var lignes: Array = _lignes()
	for k in range(lignes.size()):
		var lg: LigneRemontee = lignes[k]
		var f: bool = remontee_fermee(lg)
		var o: Vector3 = lg.global_position
		lr.append([lg.nom_ligne, k + 1, Vector2(o.x, o.z), f])
		if f:
			nrf += 1
			sig.append("r:" + lg.nom_ligne)
	var s: String = "%d|%d|%s" % [lp.size(), lr.size(), "|".join(sig)]
	if s == signature:
		return
	signature = s
	n_pistes = lp.size()
	n_pistes_fermees = nf
	n_remontees = lr.size()
	n_remontees_fermees = nrf
	_dessiner(lp, lr)


func _dessiner(lp: Array, lr: Array) -> void:
	if _vp == null:
		_vp = SubViewport.new()
		_vp.name = "PlanPistesTexture"
		_vp.size = TEX
		_vp.disable_3d = true
		_vp.transparent_bg = false
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_vp)
		_dessin = Dessin.new()
		_dessin.size = Vector2(TEX)
		_vp.add_child(_dessin)
	if _cle_fond != lr.size():
		# tracé des pistes et des remontées : le maillage de la carte du jeu, à notre échelle
		_cle_fond = lr.size()
		var c: CartePistes = CartePistes.new()
		c.domaine = dom
		c.main = _principal()
		c.echelle = _echelle
		c._refaire_fond(c._remontees())
		_dessin.fond = c._fond
		_dessin.noms = c._noms_pistes.duplicate()
		c.free()
	_dessin.relief = _fond_relief
	_dessin.centre = _centre
	_dessin.echelle = _echelle
	_dessin.pistes = lp
	_dessin.remontees = lr
	_dessin.titre = DonneesStation.nom_station
	_dessin.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	revision += 1
	_attente = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_attente = false
	if not is_instance_valid(_vp):
		return
	var img: Image = _vp.get_texture().get_image()
	if img == null or img.is_empty():
		return                                   # (sans écran : pas d'image, l'état reste suivi)
	empreinte = hash(img.get_data())
	img.generate_mipmaps()
	if _tex == null:
		_tex = ImageTexture.create_from_image(img)
		_mat_ecran.albedo_texture = _tex
		_mat_ecran.albedo_color = Color(1, 1, 1)
	else:
		_tex.update(img)


# --- données fixes ---------------------------------------------------------------------------------------------------

func _lister_pistes() -> void:
	var par_nom: Dictionary = {}
	for k in range(dom._axes.size()):
		var brut: String = String(PistesDonnees.PISTES[k][0])
		if brut == "":
			continue
		var nom: String = DomaineSkiable.nom_affiche(brut)
		var pts: PackedVector2Array = dom._axes[k]
		var long: float = 0.0
		for i in range(1, pts.size()):
			long += pts[i].distance_to(pts[i - 1])
		if not par_nom.has(nom):
			par_nom[nom] = [nom, int(PistesDonnees.PISTES[k][1]), pts[pts.size() / 2], [k], long]
		else:
			var e: Array = par_nom[nom]
			(e[3] as Array).append(k)
			if long > float(e[4]):
				e[4] = long
				e[2] = pts[pts.size() / 2]
	var noms: Array = par_nom.keys()
	noms.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	_pistes.clear()
	for n in noms:
		_pistes.append(par_nom[n])


## Le plan couvre les pistes et les remontées, pas tout le relief.
func _cadrer() -> void:
	var e: Rect2 = Rect2()
	var vu: bool = false
	for k in range(dom._axes.size()):
		for q in dom._axes[k]:
			e = e.expand(q) if vu else Rect2(q, Vector2.ZERO)
			vu = true
	for D in RemonteesDonnees.LIGNES:
		for cle in ["aval", "amont"]:
			var q: Vector2 = RemonteesDomaine.monde(float(D[cle][0]), float(D[cle][1]))
			e = e.expand(q) if vu else Rect2(q, Vector2.ZERO)
			vu = true
	e = e.grow(250.0)
	var r: Rect2 = _rect_plan()
	_centre = e.get_center()
	_echelle = minf(r.size.x / maxf(e.size.x, 1.0), r.size.y / maxf(e.size.y, 1.0))


## Point du monde → point de la texture (px).
func vers_texture(q: Vector2) -> Vector2:
	return _rect_plan().get_center() + (q - _centre) * _echelle


## Fond du plan : notre relief ombré (lumière du nord-ouest), un point tous les 4 px.
func _relief_ombre() -> void:
	const PAS: int = 4
	var r: Rect2 = _rect_plan()
	var w: int = int(r.size.x) / PAS
	var h: int = int(r.size.y) / PAS
	var m: float = float(PAS) / _echelle
	var o: Vector2 = _centre - r.size * 0.5 / _echelle
	var alt: PackedFloat32Array = PackedFloat32Array()
	alt.resize((w + 1) * (h + 1))
	for j in range(h + 1):
		for i in range(w + 1):
			# (hors de notre relief : à plat, pas de stries)
			var q: Vector2 = o + Vector2(i, j) * m
			q.x = clampf(q.x, minf(ReliefDonnees.X_OUEST, ReliefDonnees.X_EST) + m, maxf(ReliefDonnees.X_OUEST, ReliefDonnees.X_EST) - m)
			q.y = clampf(q.y, minf(ReliefDonnees.Z_NORD, ReliefDonnees.Z_SUD) + m, maxf(ReliefDonnees.Z_NORD, ReliefDonnees.Z_SUD) - m)
			alt[j * (w + 1) + i] = dir._sol(q)
		if j % 48 == 47:
			await get_tree().process_frame
			if dom._abandon:
				return
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	var lum: Vector3 = Vector3(-0.55, 0.62, -0.55).normalized()
	for j in range(h):
		for i in range(w):
			var a: float = alt[j * (w + 1) + i]
			var n: Vector3 = Vector3(a - alt[j * (w + 1) + i + 1], m, a - alt[(j + 1) * (w + 1) + i]).normalized()
			var s: float = clampf(n.dot(lum) * 1.25, 0.0, 1.0)
			img.set_pixel(i, j, Color(0.50, 0.60, 0.74).lerp(Color(1.0, 1.0, 1.0), s))
	_fond_relief = ImageTexture.create_from_image(img)


# --- emplacements ----------------------------------------------------------------------------------------------------

## [pied (x, z), face (x, z)] près des gares de départ les plus fréquentées, hors piste, loin des axes des lignes.
func _placer() -> Array:
	var lignes: Array = []                # [débit, aval, amont]
	for D in RemonteesDonnees.LIGNES:
		var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
		var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
		lignes.append([float(D.get("debit", 0.0)) + a.distance_to(b) * 0.001, a, b])
	var ordre: Array = lignes.duplicate()
	ordre.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var out: Array = []
	for e in ordre:
		if out.size() >= MAX_PANNEAUX:
			break
		var a: Vector2 = e[1]
		var proche: bool = false
		for o in out:
			proche = proche or (o[0] as Vector2).distance_to(a) < ECART_PANNEAUX
		if proche:
			continue
		var d: Vector2 = ((e[2] as Vector2) - a).normalized()
		var pose: Array = []
		for r in [16.0, 20.0, 25.0, 31.0, 38.0, 46.0]:
			for ang in [150.0, -150.0, 120.0, -120.0, 180.0, 90.0, -90.0]:
				var p: Vector2 = a + d.rotated(deg_to_rad(ang)) * r
				var face: Vector2 = (a - p).normalized()
				if _libre(p, face, lignes):
					pose = [p, face]
					break
			if not pose.is_empty():
				break
		if not pose.is_empty():
			out.append(pose)
	return out


func _libre(p: Vector2, face: Vector2, lignes: Array) -> bool:
	var t: Vector2 = face.orthogonal()
	var demi: float = L_ECRAN * 0.5 + 0.4
	for u in [-demi, 0.0, demi]:
		var q: Vector2 = p + t * u
		if not dom.hors_piste(Vector3(q.x, 0.0, q.y)):
			return false
		for e in lignes:
			if q.distance_to(e[1]) < GARDE_GARE or q.distance_to(e[2]) < GARDE_GARE:
				return false
			if Geometry2D.get_closest_point_to_segment(q, e[1], e[2]).distance_to(q) < GARDE_AXE:
				return false
	var s: float = dir._sol(p)
	if absf(dir._sol(p + t * demi) - dir._sol(p - t * demi)) > 0.9:
		return false
	return absf(dir._sol(p + face * 4.0) - s) < 1.6       # (on se tient devant)


# --- le panneau ------------------------------------------------------------------------------------------------------

var _mats: Dictionary = {}
var _mailles: Dictionary = {}


func _mat(nom: String, c: Color, metal: float = 0.0, rug: float = 0.8) -> StandardMaterial3D:
	if not _mats.has(nom):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.resource_name = nom
		m.albedo_color = c
		m.metallic = metal
		m.roughness = rug
		_mats[nom] = m
	return _mats[nom]


func _piece(parent: Node3D, cle: String, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	if not _mailles.has(cle):
		_mailles[cle] = mesh
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _mailles[cle]
	mi.material_override = mat
	mi.position = pos
	mi.visibility_range_end = PORTEE
	parent.add_child(mi)
	return mi


func _cylindre(d: float, h: float) -> CylinderMesh:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = d * 0.5
	c.bottom_radius = d * 0.5
	c.height = h
	c.radial_segments = 10
	c.rings = 1
	return c


func _boite(t: Vector3) -> BoxMesh:
	var b: BoxMesh = BoxMesh.new()
	b.size = t
	return b


func _poser(p: Vector2, face: Vector2) -> void:
	var t: Vector2 = face.orthogonal()
	var demi: float = L_ECRAN * 0.5 + D_POTEAU * 0.5 + 0.06
	var s0: float = dir._sol(p)
	var sols: Array = [dir._sol(p - t * demi), dir._sol(p + t * demi)]
	var y0: float = maxf(s0, maxf(sols[0], sols[1]))        # (écran de niveau, à hauteur du pied le plus haut)
	var n: Node3D = Node3D.new()
	n.name = "PlanPistes%d" % panneaux.size()
	add_child(n)
	# (+Z local : la face de l'écran ; +X local : la droite du panneau vu de derrière)
	var z: Vector3 = Vector3(face.x, 0.0, face.y)
	n.global_transform = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(p.x, y0, p.y))
	var haut: float = Y_BAS + H_ECRAN + 0.12
	var galva: StandardMaterial3D = _mat("plan_galva", Color(0.62, 0.64, 0.66), 0.6, 0.45)
	var rouge: StandardMaterial3D = _mat("plan_boudin", Color(0.74, 0.06, 0.07), 0.0, 0.75)
	var sombre: StandardMaterial3D = _mat("plan_caisson", Color(0.13, 0.14, 0.16), 0.2, 0.6)
	for c in range(2):
		var x: float = demi * (1.0 if c == 1 else -1.0)
		# (le sol local vu du nœud : +X local = UP × face)
		var qx: Vector2 = p + Vector2(n.global_basis.x.x, n.global_basis.x.z) * x
		var bas: float = dir._sol(qx) - y0 - 0.6
		_piece(n, "poteau%d" % int(round((haut - bas) * 4.0)), _cylindre(D_POTEAU, haut - bas), galva, Vector3(x, (haut + bas) * 0.5, 0.0))
		_piece(n, "boudin", _cylindre(D_BOUDIN, H_BOUDIN), rouge, Vector3(x, bas + 0.6 + H_BOUDIN * 0.5, 0.0))
	_piece(n, "caisson", _boite(Vector3(L_ECRAN + 0.12, H_ECRAN + 0.12, EP_CAISSON)), sombre, Vector3(0.0, Y_BAS + H_ECRAN * 0.5, 0.0))
	_piece(n, "casquette", _boite(Vector3(L_ECRAN + 0.5, 0.05, 0.42)), sombre, Vector3(0.0, Y_BAS + H_ECRAN + 0.10, 0.12))
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(L_ECRAN, H_ECRAN)
	_piece(n, "ecran", q, _mat_ecran, Vector3(0.0, Y_BAS + H_ECRAN * 0.5, EP_CAISSON * 0.5 + 0.004))
	# « vous êtes ici » : pastille propre à chaque panneau, posée sur l'écran
	var px: Vector2 = vers_texture(p)
	var ici: Vector3 = Vector3((px.x / float(TEX.x) - 0.5) * L_ECRAN, Y_BAS + (1.0 - px.y / float(TEX.y)) * H_ECRAN, EP_CAISSON * 0.5 + 0.007)
	var qi: QuadMesh = QuadMesh.new()
	qi.size = Vector2(0.07, 0.07)
	_piece(n, "ici", qi, _mat_ici(), ici)
	panneaux.append([n, Vector3(p.x, y0, p.y), face])


func _mat_ici() -> StandardMaterial3D:
	if not _mats.has("plan_ici"):
		const T: int = 32
		var img: Image = Image.create_empty(T, T, false, Image.FORMAT_RGBA8)
		for y in T:
			for x in T:
				var r: float = Vector2(x - 15.5, y - 15.5).length()
				img.set_pixel(x, y, Color(0, 0, 0, 0) if r > 15.5 else (Color(0.05, 0.05, 0.05) if r > 13.0 else (Color(1, 1, 1) if r > 8.5 else Color(0.95, 0.10, 0.55))))
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.resource_name = "plan_ici"
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_mats["plan_ici"] = m
	return _mats["plan_ici"]


# --- le dessin (dans le SubViewport) ---------------------------------------------------------------------------------

class Dessin extends Control:
	var fond: ArrayMesh = null
	var noms: Array = []                 # CartePistes._noms_pistes : [cadre, nom, milieu, couleur]
	var relief: Texture2D = null
	var centre: Vector2 = Vector2.ZERO
	var echelle: float = 0.1
	var pistes: Array = []               # [nom, couleur, milieu, fermée]
	var remontees: Array = []            # [nom, numéro, gare de départ, fermée]
	var titre: String = ""
	var _police: Font = ThemeDB.fallback_font

	func _voyant(c: Vector2, r: float, ferme: bool) -> void:
		HUD.disque(self, c, r + 2.2, Color(0.05, 0.05, 0.06))
		HUD.disque(self, c, r + 1.2, Color(1, 1, 1))
		HUD.disque(self, c, r, ROUGE if ferme else VERT)

	func _texte(p: Vector2, t: String, taille: int, col: Color, larg: float = -1.0, halo: bool = false) -> void:
		if halo:
			draw_string_outline(_police, p, t, HORIZONTAL_ALIGNMENT_LEFT, larg, taille, 4, Color(1, 1, 1, 0.92))
		draw_string(_police, p, t, HORIZONTAL_ALIGNMENT_LEFT, larg, taille, col)

	func _draw() -> void:
		var T: Vector2 = Vector2(TEX)
		draw_rect(Rect2(Vector2.ZERO, T), Color(0.16, 0.17, 0.19))
		# bandeau à diodes
		draw_rect(Rect2(0, 0, T.x, BANDE), Color(0.02, 0.02, 0.02))
		var nrf: int = 0
		for r in remontees:
			nrf += 1 if r[3] else 0
		var npf: int = 0
		for p in pistes:
			npf += 1 if p[3] else 0
		_texte(Vector2(MARGE + 6, 62), "PLAN DES PISTES" + ("" if titre == "" else "  ·  " + titre.to_upper()), 50, AMBRE)
		_texte(Vector2(MARGE + 6, 128), "REMONTÉES OUVERTES %d / %d" % [remontees.size() - nrf, remontees.size()], 46,
			VERT.lightened(0.25) if nrf < remontees.size() else ROUGE.lightened(0.2))
		_texte(Vector2(T.x * 0.5 + 20, 128), "PISTES OUVERTES %d / %d" % [pistes.size() - npf, pistes.size()], 46,
			VERT.lightened(0.25) if npf < pistes.size() else ROUGE.lightened(0.2))
		for x in range(0, int(T.x), 5):
			draw_rect(Rect2(x, 0, 1.5, BANDE), Color(0, 0, 0, 0.55))
		for y in range(0, BANDE, 5):
			draw_rect(Rect2(0, y, T.x, 1.5), Color(0, 0, 0, 0.55))
		# plan
		var rp: Rect2 = Rect2(MARGE, BANDE + MARGE, L_PLAN, T.y - BANDE - 2 * MARGE)
		var o: Vector2 = rp.get_center()
		if relief != null:
			draw_texture_rect(relief, rp, false)
		else:
			draw_rect(rp, Color(0.93, 0.95, 0.98))
		if fond != null:
			draw_mesh(fond, null, Transform2D(0.0, o - centre * echelle))
		var pris: Array = []
		for p in pistes:
			_voyant(o + ((p[2] as Vector2) - centre) * echelle, 3.2, p[3])
		for r in remontees:
			var g: Vector2 = o + ((r[2] as Vector2) - centre) * echelle
			_voyant(g, 5.0, r[3])
			pris.append(Rect2(g - Vector2(8, 8), Vector2(16, 16)))
		for r in remontees:
			var g: Vector2 = o + ((r[2] as Vector2) - centre) * echelle
			var t: String = str(r[1])
			var cadre: Rect2 = Rect2(g + Vector2(7, -7), Vector2(7.0 * t.length() + 2.0, 13))
			pris.append(cadre)
			_texte(g + Vector2(8, 5), t, 12, Color(0.03, 0.03, 0.05), -1.0, true)
		# noms des longues pistes, s'ils ne recouvrent rien
		for np in noms:
			var nom: String = DomaineSkiable.nom_affiche(String(np[1]))
			var q: Vector2 = o + ((np[2] as Vector2) - centre) * echelle + Vector2(6, -4)
			var cadre: Rect2 = Rect2(q + Vector2(0, -11), Vector2(6.2 * nom.length(), 14))
			var libre: bool = rp.encloses(cadre)
			for c in pris:
				libre = libre and not (c as Rect2).intersects(cadre)
			if libre:
				pris.append(cadre)
				_texte(q, nom, 11, (np[3] as Color).darkened(0.35), -1.0, true)
		HUD.contour(self, rp, Color(0.03, 0.03, 0.04), 3.0)
		# légende, en bas à gauche du plan
		var lg: Rect2 = Rect2(rp.position + Vector2(8, rp.size.y - 62), Vector2(700, 54))
		draw_rect(lg, Color(1, 1, 1, 0.90))
		HUD.contour(self, lg, Color(0.1, 0.1, 0.1), 1.5)
		var x: float = lg.position.x + 14
		var y: float = lg.position.y + 19
		_voyant(Vector2(x, y - 5), 5.0, false)
		_texte(Vector2(x + 12, y), "ouvert", 15, Color(0.05, 0.05, 0.05))
		_voyant(Vector2(x + 90, y - 5), 5.0, true)
		_texte(Vector2(x + 102, y), "fermé", 15, Color(0.05, 0.05, 0.05))
		HUD.segment(self, Vector2(x + 176, y - 5), Vector2(x + 212, y - 5), Color(0.05, 0.05, 0.06), 3.0)
		_texte(Vector2(x + 220, y), "remontée (numéro : voir la liste)", 15, Color(0.05, 0.05, 0.05))
		HUD.disque(self, Vector2(x + 478, y - 5), 7.0, Color(0.05, 0.05, 0.05))
		HUD.disque(self, Vector2(x + 478, y - 5), 5.8, Color(1, 1, 1))
		HUD.disque(self, Vector2(x + 478, y - 5), 3.8, Color(0.95, 0.10, 0.55))
		_texte(Vector2(x + 492, y), "vous êtes ici", 15, Color(0.05, 0.05, 0.05))
		y += 24
		var xc: float = x - 6
		for k in range(PistesDonnees.NOMS_COULEURS.size()):
			var col: Color = DomaineSkiable.COULEURS[k] if k < DomaineSkiable.COULEURS.size() else (CartePistes.ORANGE_HM if k == PistesDonnees.HAUTE_MONTAGNE else Color(0.95, 0.80, 0.10))
			draw_rect(Rect2(xc, y - 11, 22, 8), col)
			_texte(Vector2(xc + 27, y), String(PistesDonnees.NOMS_COULEURS[k]), 14, Color(0.05, 0.05, 0.05))
			xc += 40.0 + 8.2 * String(PistesDonnees.NOMS_COULEURS[k]).length()
		# liste ouvert / fermé
		var rl: Rect2 = Rect2(MARGE * 2 + L_PLAN, BANDE + MARGE, T.x - 3 * MARGE - L_PLAN, T.y - BANDE - 2 * MARGE)
		draw_rect(rl, Color(0.96, 0.97, 0.98))
		HUD.contour(self, rl, Color(0.03, 0.03, 0.04), 3.0)
		var lignes: Array = [[0, "REMONTÉES"]]
		for r in remontees:
			lignes.append([1, "%d  %s" % [r[1], r[0]], r[3]])
		lignes.append([0, "PISTES"])
		for p in pistes:
			lignes.append([2, p[0], p[3], p[1]])
		var taille: int = 10
		var col_n: int = 1
		for s in [20, 18, 16, 15, 14, 13, 12, 11, 10]:
			var par_col: int = int((rl.size.y - 16.0) / (s + 5.0))
			col_n = int(ceil(float(lignes.size()) / maxf(par_col, 1.0)))
			taille = s
			if (rl.size.x - 12.0) / col_n >= s * 13.0:
				break
		var pas: float = taille + 5.0
		var par_col2: int = maxi(int((rl.size.y - 16.0) / pas), 1)
		var lc: float = (rl.size.x - 12.0) / col_n
		for k in range(lignes.size()):
			var e: Array = lignes[k]
			var c2: int = k / par_col2
			if c2 >= col_n:
				break
			var q: Vector2 = rl.position + Vector2(8.0 + lc * c2, 10.0 + pas * (k % par_col2) + taille)
			if int(e[0]) == 0:
				draw_rect(Rect2(q + Vector2(-3, -taille), Vector2(lc - 6, pas - 1)), Color(0.13, 0.14, 0.16))
				_texte(q + Vector2(3, -1), String(e[1]), taille, Color(1, 1, 1), lc - 14)
				continue
			var rv: float = taille * 0.34
			_voyant(q + Vector2(rv + 2, -taille * 0.36), rv, e[2])
			var xt: float = rv * 2.0 + 9.0
			if int(e[0]) == 2:
				var ci: int = int(e[3])
				var col: Color = DomaineSkiable.COULEURS[ci] if ci >= 0 and ci < DomaineSkiable.COULEURS.size() else (CartePistes.ORANGE_HM if ci == PistesDonnees.HAUTE_MONTAGNE else Color(0.95, 0.80, 0.10))
				draw_rect(Rect2(q + Vector2(xt, -taille * 0.78), Vector2(taille * 0.55, taille * 0.8)), col)
				xt += taille * 0.55 + 5.0
			_texte(q + Vector2(xt, 0), String(e[1]), taille, Color(0.45, 0.05, 0.05) if e[2] else Color(0.05, 0.05, 0.06), lc - xt - 6)
