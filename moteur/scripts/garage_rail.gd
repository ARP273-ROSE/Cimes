extends Node3D
## Garage de véhicules sur UN rail continu : ils quittent la gare par un aiguillage, se suivent sur le rail et en
## ressortent par l'autre bout, toujours en marche avant, comme sur une boucle. Du dessin et de quoi buter dedans : le calcul
## du rangement (RangementCalcul) décide seul de ce qui rentre et de ce qui sort ; ici, on montre où sont ces véhicules.
## Sert à toute remontée qui sait donner son rail :
##   poser(ligne, calcul, garage du calcul, en bas, {"pts": points du rail, repère de la ligne, de l'aiguillage d'entrée à
##     celui de sortie, "debut": m où peut attendre le dernier, "fin": m où attend le premier}, encombrement [long, large])
## Véhicules anonymes : le calcul fait ressortir le dernier rentré, le rail le premier ; aucun numéro n'est porté.

const PORTEE: float = 170.0
const PRES: float = 16.0                   # m : au-delà, véhicules allégés
const V_RAIL: float = 1.0                  # m/s (pneus de contour : 1 m/s, reportage)
const A_RAIL: float = 0.35                 # m/s², arrêt contre le précédent — ESTIMÉ
const JEU: float = 0.03
const PAS: float = 0.25                    # m, table de la courbe
const N_BLOCS: int = 10

var lg: LigneRemontee = null
var c: RefCounted = null
var g: int = 0
var aval: bool = true
var longueur: float = 0.0
var debut: float = 0.0
var fin: float = 0.0
var enc: Vector2 = Vector2(2.24, 1.90)
var _t: Array = []                         # repère du véhicule tous les PAS m
var _ecart: PackedFloat32Array = PackedFloat32Array()   # m de rail à laisser derrière un véhicule arrêté là
var places: PackedFloat32Array = PackedFloat32Array()   # la première est la plus proche de la sortie
var file: Array = []                       # [m parcourus, vitesse] du premier au dernier
var _gros: Array = []                      # MultiMesh des véhicules proches, puis lointains
var _loin: Array = []
var _lots: Node3D = Node3D.new()
var _blocs: Array = []
var _cam: Vector3 = Vector3.INF
var _a_jour: bool = false
var _boite: AABB = AABB()


static func poser(l: LigneRemontee, calcul: RefCounted, garage: int, en_bas: bool, chemin: Dictionary, encombrement: Vector2) -> Node3D:
	var n: Node3D = load("res://scripts/garage_rail.gd").new()
	n.name = "GarageRail%d" % garage
	n.lg = l
	n.c = calcul
	n.g = garage
	n.aval = en_bas
	n.enc = encombrement
	n._tracer(chemin)
	l.add_child(n)
	return n


func _ready() -> void:
	add_child(_lots)
	_modeles()
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	add_child(corps)
	var f: BoxShape3D = BoxShape3D.new()
	f.size = Vector3(enc.y, maxf(_boite.size.y * 0.5, 0.5), enc.x)
	for _i in N_BLOCS:
		var s: CollisionShape3D = CollisionShape3D.new()
		s.shape = f
		s.disabled = true
		corps.add_child(s)
		_blocs.append(s)


# --- rail ------------------------------------------------------------------------------------------------
func _tracer(ch: Dictionary) -> void:
	var cu: Curve3D = Curve3D.new()
	cu.bake_interval = 0.1
	for p in ch["pts"]:
		cu.add_point(p)
	longueur = cu.get_baked_length()
	var n: int = int(longueur / PAS) + 1
	for k in n + 1:
		var s: float = minf(k * PAS, longueur)
		var h: Vector3 = cu.sample_baked(minf(s + 0.35, longueur)) - cu.sample_baked(maxf(s - 0.35, 0.0))
		_t.append(Transform3D(Basis.looking_at(Vector3(h.x, 0.0, h.z).normalized()), cu.sample_baked(s)))
	for k in n + 1:
		var e: float = enc.x + JEU
		while e < enc.x * 2.0 and k * PAS - e > 0.0 and _touche(k * PAS, k * PAS - e):
			e += 0.05
		_ecart.append(e)
	debut = float(ch.get("debut", 0.0))
	fin = minf(float(ch.get("fin", longueur)), longueur)
	var x: float = fin
	while x >= debut:
		# (« vides » : bouts de rail où personne ne s'arrête, l'ouverture d'un mur par exemple)
		var saute: bool = false
		for v in ch.get("vides", []):
			if x > float(v[0]) and x < float(v[1]):
				x = float(v[0])
				saute = true
		if saute:
			continue
		places.append(x)
		x -= ecart(x)


func ici(s: float) -> Transform3D:
	var k: float = clampf(s / PAS, 0.0, _t.size() - 1.001)
	return (_t[int(k)] as Transform3D).interpolate_with(_t[int(k) + 1], k - int(k))


func ecart(s: float) -> float:
	var k: float = clampf(s / PAS, 0.0, _ecart.size() - 1.001)
	return maxf(_ecart[int(k)], _ecart[int(k) + 1])


## Deux véhicules, l'un en a, l'autre en b (m), se touchent-ils (vus de dessus, le jeu compris) ?
func _touche(a: float, b: float) -> bool:
	return touchent(ici(a), ici(b), enc, JEU)


static func touchent(a: Transform3D, b: Transform3D, e: Vector2, jeu: float) -> bool:
	var d: Vector3 = b.origin - a.origin
	var hl: float = (e.x + jeu) * 0.5
	var hw: float = (e.y + jeu) * 0.5
	for ax in [a.basis.x, a.basis.z, b.basis.x, b.basis.z]:
		if absf(d.dot(ax)) > hl * (absf(a.basis.z.dot(ax)) + absf(b.basis.z.dot(ax))) + hw * (absf(a.basis.x.dot(ax)) + absf(b.basis.x.dot(ax))):
			return false
	return true


# --- véhicules -------------------------------------------------------------------------------------------
func _modeles() -> void:
	var v0: Node3D = lg._vehicules[0][0]
	for loin in [false, true]:
		var groupes: Dictionary = {}
		for mi in v0.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not LigneRemontee._visible_sous(mi, v0) or mi.has_meta("relais_lod") or mi.has_meta("numero_format") or loin and lg._sous_detail(mi, v0):
				continue
			var k: int = mi.material_override.get_instance_id() if mi.material_override != null else 0
			if not groupes.has(k):
				groupes[k] = [mi.material_override, []]
			groupes[k][1].append([LigneRemontee._maillage_loin(mi.mesh) if loin else mi.mesh, LigneRemontee._relatif(v0, mi)])
		for k in groupes:
			var m: Mesh = LigneRemontee._fondre_pieces(groupes[k][1])
			if not lg.sens_droite:
				m = lg._maillage_miroir(m)
			_boite = m.get_aabb() if _boite.size == Vector3.ZERO else _boite.merge(m.get_aabb())
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = m
			mm.instance_count = maxi(places.size() + 2, 1)
			mm.visible_instance_count = 0
			var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = groupes[k][0]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_lots.add_child(mmi)
			(_loin if loin else _gros).append(mm)


func _process(delta: float) -> void:
	if not is_instance_valid(lg) or not lg.pret:                 # (posé quelques images avant la fin de la construction)
		return
	var change: bool = _suivre(delta)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var p: Vector3 = to_local(cam.global_position) if cam != null else Vector3.INF
	_lots.visible = p.distance_to(ici(fin).origin) < PORTEE and not file.is_empty()
	if not _lots.visible:
		_a_jour = false
	elif change or not _a_jour or p.distance_squared_to(_cam) > 1.0:
		_cam = p
		_dessiner()


## Suit la liste du calcul, puis fait rouler la file. Rend vrai si un véhicule a bougé.
func _suivre(delta: float) -> bool:
	var n: int = mini((c.au_garage[g] as Array).size() if g < c.au_garage.size() else 0, places.size())
	var change: bool = n != file.size()
	var d: int = n - file.size()
	if d > 1 or lg.vitesse_reelle <= 0.0 and d != 0 or d < -1:
		file.clear()                            # (rangée ou rouverte d'un coup, loin de tout joueur)
		for k in n:
			file.append([places[k], 0.0])
	elif d == 1:
		file.append([0.0, float(c.vq[g])])
	elif d == -1:
		file.pop_front()
	var sort_: bool = c.etat == c.REMET and lg.vitesse_reelle > 0.0
	var attente: float = c.attente_sortie(g) / maxf(lg.regime(), 0.05) if sort_ else INF
	var v_q: float = maxf(float(c.vq[g]), 0.3)
	for k in file.size():
		var e: Array = file[k]
		var but: float = places[k]
		if k == 0 and sort_:
			but = longueur
		if k > 0:
			var x: float = file[k - 1][0]
			but = minf(but if not sort_ else fin, x - ecart(x))
		var reste: float = but - float(e[0])
		if reste <= 0.002:
			e[1] = 0.0
			continue
		var v: float = minf(minf(float(e[1]) + A_RAIL * delta, V_RAIL), sqrt(2.0 * A_RAIL * reste))
		if k == 0 and sort_ and longueur - float(e[0]) < v_q * attente:
			v = minf(v, maxf((longueur - float(e[0])) / maxf(attente, 0.05) if float(e[0]) > fin + 0.01 else 0.0, 0.0))
		elif k == 0 and sort_:
			v = v_q
		e[1] = v
		e[0] = minf(float(e[0]) + maxf(v, 0.02 if k > 0 or not sort_ else 0.0) * delta, but)
		change = true
	# (l'aiguillage ne laisse passer une place vide du câble que si le premier de la file est là pour la prendre)
	c.sortie_prete[g] = not sort_ or file.is_empty() or longueur - float(file[0][0]) <= v_q * (attente + 0.7)
	return change


func _dessiner() -> void:
	_a_jour = true
	var np: int = 0
	var nl: int = 0
	var proches: Array = []
	for e in file:
		var t: Transform3D = ici(e[0])
		var d2: float = t.origin.distance_squared_to(_cam)
		if d2 < PRES * PRES:
			for mm in _gros:
				mm.set_instance_transform(np, t)
			np += 1
			proches.append([d2, t])
		else:
			for mm in _loin:
				mm.set_instance_transform(nl, t)
			nl += 1
	for mm in _gros:
		mm.visible_instance_count = np
	for mm in _loin:
		mm.visible_instance_count = nl
	proches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in N_BLOCS:
		var s: CollisionShape3D = _blocs[k]
		s.disabled = k >= proches.size()
		if not s.disabled:
			s.transform = (proches[k][1] as Transform3D).translated_local(Vector3(0, _boite.position.y + _boite.size.y * 0.27, 0))


func montres() -> int:
	return file.size()


func _exit_tree() -> void:
	if c != null and g < c.sortie_prete.size():
		c.sortie_prete[g] = true
