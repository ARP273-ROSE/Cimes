extends Node3D
## Ambiance sur les pistes, première tranche (25/12/2026, d'après des photos prises sur place, jamais copiées) :
##  - PISTE FERMÉE : filet orange à grandes mailles sur de fins piquets rouges en travers de l'entrée, banderole blanche
##    « fermé » en quatre langues à disque rouge, plaque rouge « fermé » sur un poteau à matelas orange avec sa chaîne.
##    Suit l'état du jeu : DomaineSkiable.piste_fermee (réglage `fermer_piste` / `--pistes-fermees=Nom;Nom`, et les
##    pistes que SkieursPistes tient pour fermées). La barrière d'une piste n'est construite qu'à sa première fermeture.
##  - BORD DE CRÊTE : hauts jalons jaune fluo à bandes noires reliés par deux cordes, là où le bord d'une piste longe une
##    rupture de pente forte ; triangle « avalanche » et plaque « hors piste » sur un poteau en tête de chaque tronçon.
## Aucun logo ni marque. Toutes les cotes sont ESTIMÉES sur les photos. Pas de collision.
## Fluidité : jalons en MultiMesh et cordes en un maillage par case de terrain, portée limitée ; rien n'est créé par image
## (l'état des pistes est relu deux fois par seconde, et seulement comparé).

const Atlas: GDScript = preload("res://scripts/panneaux_atlas.gd")
const PORTEE: float = 260.0           # barrière de piste fermée
const PORTEE_CRETE: float = 240.0     # jalons et cordes, mesurée au centre de la case (plus sa demi-diagonale)
const RECUL_ENTREE: float = 14.0      # la barrière est à cette distance sous le haut de la piste (ESTIMÉ)
const PAS_PIQUET: float = 2.5         # entre deux piquets du filet (ESTIMÉ)
const H_PIQUET: float = 1.45          # (ESTIMÉ)
const H_FILET: float = 1.10           # (ESTIMÉ)
const MAILLE: float = 0.12            # grandes mailles (ESTIMÉ)
const PAS_CRETE: float = 9.0          # jalons tous les 8 à 10 m (photos)
const H_JALON: float = 2.6            # (ESTIMÉ)
const H_CORDES: Array = [0.95, 1.65]  # (ESTIMÉ)
const DEHORS: float = 10.0            # la pente du dehors est mesurée sur cette distance au-delà du bord
const PENTE_RUPTURE: float = 0.52     # pente du dehors (≈ 27°) à partir de laquelle le bord est une crête (ESTIMÉ)
const SAUT_PENTE: float = 0.25        # … et de combien elle dépasse le dévers de la piste (ESTIMÉ)
const MIN_TRONCON: int = 4            # jalons de suite pour faire un tronçon
const PAS_PANNEAU: int = 16           # un poteau à panneaux tous les N jalons d'un tronçon
const MAX_JALONS: int = 5000
const CASE: float = 120.0

var dom: DomaineSkiable
var dir: RefCounted                    # PanneauxDirections : axes orientés, sol
var entrees: Dictionary = {}           # indice de piste → [point de la barrière, sens de la descente]
var barrieres: Dictionary = {}         # indice de piste → Node3D, construite à la première fermeture
var cretes: Array = []                 # tronçons : [[pied (Vector3), dehors (Vector2)]…]
var n_jalons: int = 0
var n_panneaux: int = 0
var n_noeuds: int = 0
var _t: float = 0.0
var _etat: int = -1
var _pris: Dictionary = {}
var _mat_filet: StandardMaterial3D = null


func _ready() -> void:
	set_process(false)


func construire(d: DomaineSkiable, directions: RefCounted) -> void:
	dom = d
	dir = directions
	_entrees()
	await _cretes()
	if dom._abandon:
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pistes-fermees="):
			for nom in a.trim_prefix("--pistes-fermees=").split(";", false):
				print("[Ambiance] piste fermée par réglage : %s (%d tronçons)" % [nom, dom.fermer_piste(nom, true)])
	print("[Ambiance] %d entrées de piste, crêtes : %d tronçons, %d jalons, %d poteaux, %d nœuds" % [entrees.size(), cretes.size(), n_jalons, n_panneaux, n_noeuds])
	set_process(true)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	suivre_etat()


## Montre la barrière des pistes fermées, cache celle des pistes rouvertes. Ne construit qu'au changement d'état.
func suivre_etat() -> void:
	var f: Dictionary = dom.pistes_fermees()
	var h: int = f.hash()
	if h == _etat:
		return
	_etat = h
	for ip in entrees:
		var ferme: bool = f.has(ip)
		if ferme and not barrieres.has(ip):
			barrieres[ip] = _barriere(ip)
		if barrieres.has(ip):
			(barrieres[ip] as Node3D).visible = ferme


# --- piste fermée ----------------------------------------------------------------------------------------------------

## Entrée de chaque piste : RECUL_ENTREE sous son haut. Un tronçon qui prolonge un autre tronçon du même nom n'en a pas.
func _entrees() -> void:
	var bas: Dictionary = {}               # nom → [bas des tronçons]
	var axes: Dictionary = {}
	for ip in range(PistesDonnees.PISTES.size()):
		var nom: String = String(PistesDonnees.PISTES[ip][0])
		if nom == "" or (dom._axes[ip] as PackedVector2Array).size() < 2:
			continue
		var pts: PackedVector2Array = dir._descente(ip)
		axes[ip] = pts
		if not bas.has(nom):
			bas[nom] = []
		(bas[nom] as Array).append([ip, pts[pts.size() - 1]])
	for ip in axes:
		var pts: PackedVector2Array = axes[ip]
		var suite: bool = false
		for e in bas[String(PistesDonnees.PISTES[ip][0])]:
			suite = suite or (int(e[0]) != ip and (e[1] as Vector2).distance_to(pts[0]) < 30.0)
		if suite:
			continue
		var d: float = RECUL_ENTREE
		for i in range(pts.size() - 1):
			var l: float = pts[i].distance_to(pts[i + 1])
			if l < 0.5:
				continue
			if d <= l or i == pts.size() - 2:
				var t: Vector2 = (pts[i + 1] - pts[i]) / l
				var p: Vector2 = pts[i] + t * minf(d, l)
				if d <= l and dom.relief.dans_le_bloc(p.x, p.y):
					entrees[ip] = [p, t]
				break
			d -= l


func _matiere_filet() -> StandardMaterial3D:
	if _mat_filet == null:
		var img: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.95, 0.36, 0.07, 0.0))
		img.fill_rect(Rect2i(0, 0, 32, 4), Color(0.95, 0.36, 0.07, 1.0))
		img.fill_rect(Rect2i(0, 0, 4, 32), Color(0.95, 0.36, 0.07, 1.0))
		img.generate_mipmaps()
		_mat_filet = StandardMaterial3D.new()
		_mat_filet.resource_name = "filet_orange"
		_mat_filet.albedo_texture = ImageTexture.create_from_image(img)
		_mat_filet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_filet.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_filet.texture_repeat = true
		_mat_filet.roughness = 0.8
	return _mat_filet


## Barrière en travers de l'entrée de la piste ip : deux nœuds (pièces pleines, filet).
func _barriere(ip: int) -> Node3D:
	var p: Vector2 = entrees[ip][0]
	var t: Vector2 = entrees[ip][1]
	var n: Vector2 = Vector2(-t.y, t.x)
	var racine: Node3D = Node3D.new()
	racine.name = "PisteFermee%d" % ip
	var centre: Vector3 = Vector3(p.x, dir._sol(p), p.y)
	var l: RefCounted = Atlas.Lot.new()
	l.o = centre
	var demi: float = PistesDonnees.LARGEUR * 0.5 + 2.0
	var nb: int = ceili(demi * 2.0 / PAS_PIQUET)
	var pas: float = demi * 2.0 / nb
	var V: PackedVector3Array = PackedVector3Array()
	var N: PackedVector3Array = PackedVector3Array()
	var U: PackedVector2Array = PackedVector2Array()
	var I: PackedInt32Array = PackedInt32Array()
	var nf: Vector3 = Vector3(-t.x, 0, -t.y)
	var prec: Vector3 = Vector3.ZERO
	for i in range(nb + 1):
		var q: Vector2 = p + n * (-demi + i * pas)
		var s: Vector3 = Vector3(q.x, dir._sol(q), q.y)
		l.barre(s + Vector3(0, -0.4, 0), s + Vector3(0, H_PIQUET, 0), 0.03, 0.03, 2)
		if i > 0:
			var j: int = V.size()
			for e in [[prec, 0.0, 0.0], [prec, 0.0, 1.0], [s, 1.0, 0.0], [s, 1.0, 1.0]]:
				V.append((e[0] as Vector3) - centre + Vector3(0, 0.2 + H_FILET * float(e[2]), 0))
				N.append(nf)
				U.append(Vector2(float(e[1]) * pas, (1.0 - float(e[2])) * H_FILET) / MAILLE)
			I.append_array([j, j + 1, j + 2, j + 1, j + 3, j + 2])
		prec = s
	# banderole de 2,7 × 0,9 m au milieu, face à qui arrive d'en haut ; dos blanc
	var b: Transform3D = Transform3D(Basis.looking_at(Vector3(t.x, 0, t.y), Vector3.UP), centre + Vector3(0, 0.2 + H_FILET * 0.5 + 0.1, 0))
	var c: int = Atlas.rang("ferme_a")
	for s in [-1.0, 1.0]:
		l.quad(b * Transform3D(Basis.IDENTITY, Vector3(s * 0.675, 0, 0.04)), c if s < 0.0 else c + 1, Rect2(0.5 if s < 0.0 else 0.0, 0.5, 95.5, 63), 1.35, 0.90)
		l.quad(b * Transform3D(Basis(Vector3.UP, PI), Vector3(s * 0.675, 0, -0.04)), 2, Rect2(10, 8, 24, 16), 1.35, 0.90)
	# poteau au bord droit : matelas orange lacé, plaque rouge « fermé », chaîne jusqu'au pied du dernier piquet
	var bx: Vector3 = b.basis.x
	var bz: Vector3 = b.basis.z
	var q0: Vector2 = p + n * (demi + 1.4)
	var s0: Vector3 = Vector3(q0.x, dir._sol(q0), q0.y)
	l.barre(s0 + Vector3(0, -0.6, 0), s0 + Vector3(0, 2.42, 0), 0.06, 0.06, 5)
	l.barre(s0 + Vector3(0, -0.3, 0), s0 + Vector3(0, 1.40, 0), 0.30, 0.30, 9, bx)
	for k in range(5):
		var sg: float = 1.0 if k % 2 == 0 else -1.0
		l.barre(s0 + bx * (-sg * 0.09) + bz * 0.155 + Vector3(0, 0.06 + k * 0.26, 0), s0 + bx * (sg * 0.09) + bz * 0.155 + Vector3(0, 0.28 + k * 0.26, 0), 0.016, 0.010, 4, bx)
	var cp: Vector3 = s0 + Vector3(0, 2.15, 0)
	l.barre(cp + Vector3(0, -0.235, 0), cp + Vector3(0, 0.235, 0), 0.70, 0.016, 2, bx)
	for a in [0.0, PI]:
		l.quad(Transform3D(b.basis * Basis(Vector3.UP, a), cp + bz * (0.010 if a == 0.0 else -0.010)), c, Rect2(0.5, 64.5, 95, 63), 0.68, 0.45)
	var ca: Vector3 = s0 + Vector3(0, 1.0, 0) - bx * 0.16
	var cb: Vector3 = prec + Vector3(0, 0.12, 0)
	for k in range(14):
		var u0: float = k / 14.0
		var u1: float = (k + 1.15) / 14.0
		l.barre(ca.lerp(cb, u0) - Vector3(0, 0.22 * sin(PI * u0), 0), ca.lerp(cb, u1) - Vector3(0, 0.22 * sin(PI * minf(u1, 1.0)), 0), 0.035, 0.012, 11, bz if k % 2 == 0 else Vector3.UP)
	racine.add_child(l.noeud("Barriere", PORTEE))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_INDEX] = I
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, _matiere_filet())
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Filet"
	mi.mesh = am
	mi.position = centre
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = PORTEE
	racine.add_child(mi)
	add_child(racine)
	return racine


# --- bord de crête ---------------------------------------------------------------------------------------------------

## Pied du jalon si le bord de la piste, à cet endroit et de ce côté, longe une rupture de pente forte ; sinon Vector3.INF.
func _rupture(q: Vector2, nrm: Vector2) -> Vector3:
	var demi: float = PistesDonnees.LARGEUR * 0.5 + 1.5
	var e: Vector2 = q + nrm * demi
	var o: Vector2 = e + nrm * DEHORS
	if not dom.relief.dans_le_bloc(e.x, e.y) or not dom.relief.dans_le_bloc(o.x, o.y):
		return Vector3.INF
	var he: float = dir._sol(e)
	var dehors: float = (he - dir._sol(o)) / DEHORS
	if dehors < PENTE_RUPTURE:
		return Vector3.INF
	var devers: float = maxf(0.0, (dir._sol(q) - he) / demi)
	if dehors - devers < SAUT_PENTE or not dom.hors_piste(Vector3(e.x + nrm.x * 8.0, 0, e.y + nrm.y * 8.0)):
		return Vector3.INF
	return Vector3(e.x, he, e.y)


func _cretes() -> void:
	for ip in range(PistesDonnees.PISTES.size()):
		if n_jalons >= MAX_JALONS:
			break
		if String(PistesDonnees.PISTES[ip][0]) == "" or int(PistesDonnees.PISTES[ip][1]) == PistesDonnees.HAUTE_MONTAGNE \
				or (dom._axes[ip] as PackedVector2Array).size() < 2:
			continue
		var pts: PackedVector2Array = dir._descente(ip)
		for sg in [-1.0, 1.0]:
			var cours: Array = []
			var reste: float = PAS_CRETE * 0.5
			for i in range(pts.size() - 1):
				var l: float = pts[i].distance_to(pts[i + 1])
				if l < 1e-3:
					continue
				var t: Vector2 = (pts[i + 1] - pts[i]) / l
				var nrm: Vector2 = Vector2(-t.y, t.x) * sg
				var u: float = reste
				while u < l:
					var pied: Vector3 = _rupture(pts[i] + t * u, nrm)
					var cle: Vector2i = Vector2i(floori(pied.x / 5.0), floori(pied.z / 5.0)) if pied != Vector3.INF else Vector2i.ZERO
					if pied != Vector3.INF and not _pris.has(cle):
						_pris[cle] = true
						cours.append([pied, nrm])
					else:
						_troncon(cours)
						cours = []
					u += PAS_CRETE
				reste = u - l
			_troncon(cours)
		await dom._tranche()
		if dom._abandon:
			return
	_poser_cretes()


func _troncon(cours: Array) -> void:
	if cours.size() >= MIN_TRONCON and n_jalons < MAX_JALONS:
		cretes.append(cours)
		n_jalons += cours.size()


## Jalon jaune fluo à bandes noires (pied à l'origine, 0,4 m enfoncé) : un seul maillage, partagé par les MultiMesh.
func _maillage_jalon() -> Mesh:
	var l: RefCounted = Atlas.Lot.new()
	l.o = Vector3.ZERO
	var y: float = -0.4
	for e in [[0.90, 10], [0.25, 4], [0.50, 10], [0.25, 4], [0.50, 10], [0.25, 4], [0.35, 10]]:
		l.barre(Vector3(0, y, 0), Vector3(0, y + float(e[0]), 0), 0.045, 0.045, int(e[1]))
		y += float(e[0])
	var mi: MeshInstance3D = l.noeud("Jalon", 1.0)
	var m: Mesh = mi.mesh
	mi.free()
	return m


func _poser_cretes() -> void:
	if cretes.is_empty():
		return
	var jalon: Mesh = _maillage_jalon()
	var cases: Dictionary = {}             # Vector2i → [origine, [Transform3D], Lot]
	for cours in cretes:
		for k in range(cours.size()):
			var p: Vector3 = cours[k][0]
			var cle: Vector2i = Vector2i(floori(p.x / CASE), floori(p.z / CASE))
			if not cases.has(cle):
				var lot: RefCounted = Atlas.Lot.new()
				lot.o = Vector3((cle.x + 0.5) * CASE, p.y, (cle.y + 0.5) * CASE)
				cases[cle] = [lot.o, [], lot]
			var l: RefCounted = cases[cle][2]
			(cases[cle][1] as Array).append(Transform3D(Basis.IDENTITY, p - (cases[cle][0] as Vector3)))
			if k > 0:
				for h in H_CORDES:
					l.barre((cours[k - 1][0] as Vector3) + Vector3(0, h, 0), p + Vector3(0, h, 0), 0.022, 0.022, 10)
			if k % PAS_PANNEAU == 1:
				# poteau galva juste derrière les cordes : triangle « avalanche », plaque « hors piste », face à la piste
				var d: Vector2 = cours[k][1]
				var q: Vector2 = Vector2(p.x, p.z) + d * 0.6
				var b: Transform3D = Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), Vector3(q.x, dir._sol(q), q.y))
				l.barre(b.origin + Vector3(0, -0.6, 0), b.origin + Vector3(0, 2.55, 0), 0.06, 0.06, 5)
				l.triangle(b * Transform3D(Basis.IDENTITY, Vector3(0, 2.18, 0.035)), Atlas.rang("avalanche"), 0.62)
				l.plaque(b * Transform3D(Basis.IDENTITY, Vector3(0, 1.52, 0.035)), Atlas.rang("hors_piste"), 0.50, 0.66)
				n_panneaux += 1
	var portee: float = PORTEE_CRETE + CASE * 0.71
	var racine: Node3D = Node3D.new()
	racine.name = "Cretes"
	add_child(racine)
	for cle in cases:
		var xs: Array = cases[cle][1]
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = jalon
		mm.instance_count = xs.size()
		for k in range(xs.size()):
			mm.set_instance_transform(k, xs[k])
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.name = "JalonsCrete"
		mi.multimesh = mm
		mi.position = cases[cle][0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = portee
		racine.add_child(mi)
		n_noeuds += 1
		if (cases[cle][2] as RefCounted).triangles() > 0:
			racine.add_child((cases[cle][2] as RefCounted).noeud("CordesCrete", portee))
			n_noeuds += 1
