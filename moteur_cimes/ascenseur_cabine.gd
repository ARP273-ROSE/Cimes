extends Node3D
## Ascenseur à cabine d'un édifice (pièce « ascenseur » à « cabine » : true, edifices_domaine.gd) : une cabine vitrée qui
## monte et descend dans une gaine verticale, portes coulissantes à la cabine et à chaque palier. On entre, les portes se
## ferment, on monte avec elle, elles s'ouvrent : rien à deviner ni à presser. Un piéton qui attend devant l'autre palier
## la fait venir. Repère : +z vers la sortie, origine au centre de la gaine, au sol du palier bas.
## Cotes de la cabine ESTIMÉES (2,3 × 2,3 × 2,5 m, 6 m/s : vitesse d'un ascenseur de grande hauteur).

const F: GDScript = preload("res://cimes/formes.gd")
const DEMI: float = 1.15                   # demi-côté de la cabine
const H: float = 2.5
const OUV: float = 0.62                    # demi-largeur du passage
const V_MAX: float = 6.0
const ACC: float = 1.6
const T_PORTES: float = 1.1
const T_ENTREE: float = 0.7                # s dans la cabine avant la fermeture
const T_REPART: float = 12.0               # s : resté dedans à l'arrivée, elle repart

var course: float = 10.0
var noms: PackedStringArray = PackedStringArray(["", ""])
var alt0: float = 0.0
var main: Node = null
var cabine: Node3D = null
var niveau: int = 0
var etat: String = "ouverte"               # ouverte, ferme, marche, ouvre
var ouverture: float = 1.0
var trajets: int = 0
var _v: float = 0.0
var _but: int = 0
var _t: float = 0.0
var _libre: bool = true                    # le passager est sorti depuis le dernier trajet
var _ecran: Label3D = null
var _vantaux: Array = []                   # par niveau (0, 1) et cabine (2) : [nœud gauche, nœud droit, forme de collision]


## `paliers` : noms affichés ; `altitude` : celle du palier bas.
func preparer(p_main: Node, h: float, paliers: PackedStringArray, altitude: float, mats: Dictionary) -> void:
	main = p_main
	course = h
	noms = paliers
	alt0 = altitude
	var m: Dictionary = mats.duplicate()
	m["asc_inox"] = F.matiere(Color(0.70, 0.72, 0.74), 0.35, 0.6)
	m["asc_verre"] = F.matiere(Color(0.62, 0.78, 0.86, 0.28), 0.05, 0.2)
	m["asc_sol"] = F.matiere(Color(0.17, 0.17, 0.18), 0.8)
	m["asc_lum"] = F.matiere(Color(1.0, 0.95, 0.85), 0.5, 0.0, 2.2)
	m["asc_vert"] = F.matiere(Color(0.15, 0.85, 0.35), 0.5, 0.0, 2.5)
	m["asc_fond"] = F.matiere(Color(0.36, 0.36, 0.37), 0.9)
	# --- fixe : rails, éclairage de la gaine, portail et seuil de chaque palier
	var s: Dictionary = {}
	var fixe: StaticBody3D = StaticBody3D.new()
	fixe.collision_layer = CollisionsJeu.COUCHE_DECOR
	fixe.collision_mask = 0
	for x in [-1.32, 1.32]:
		F.boite(F.surf(s, "asc_inox"), Vector3(x - 0.05, -0.2, -0.08), Vector3(x + 0.05, course + H + 0.2, 0.08))
	var y: float = 3.0
	while y < course - 1.0:
		F.boite(F.surf(s, "asc_lum"), Vector3(-0.7, y, -1.50), Vector3(0.7, y + 0.10, -1.42))
		y += 4.0
	for n in range(2):
		var y0: float = course * n
		var z: float = DEMI + 0.18
		_bloc(s, fixe, "asc_sol", Vector3(-1.5, y0 - 0.25, DEMI + 0.03), Vector3(1.5, y0, DEMI + 0.75))
		for c in [-1.0, 1.0]:
			_bloc(s, fixe, "asc_inox", Vector3(minf(c * OUV, c * 1.55), y0, z), Vector3(maxf(c * OUV, c * 1.55), y0 + 2.9, z + 0.14))
		_bloc(s, fixe, "asc_inox", Vector3(-OUV, y0 + 2.15, z), Vector3(OUV, y0 + 2.9, z + 0.14))
		F.boite(F.surf(s, "asc_lum"), Vector3(-1.3, y0 + 2.70, z), Vector3(1.3, y0 + 2.76, z + 0.22))
		F.boite(F.surf(s, "asc_vert"), Vector3(-0.12, y0 + 2.20, z + 0.14), Vector3(0.12, y0 + 2.27, z + 0.17))
		_texte(self, "ASCENSEUR", 0.15, Vector3(0.0, y0 + 2.45, z + 0.16), 0.0)
		_texte(self, noms[1 - n], 0.10, Vector3(0.0, y0 + 2.31, z + 0.16), 0.0)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.layers = 1 | Cabin.LAYER_VOIE
	mi.mesh = F.maillage(s, m)
	mi.visibility_range_end = 900.0
	add_child(mi)
	add_child(fixe)
	# --- cabine
	cabine = Node3D.new()
	cabine.name = "CabineAscenseur"
	add_child(cabine)
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_VEHICULE
	corps.collision_mask = 0
	corps.set_meta("vehicule", cabine)
	var k: Dictionary = {}
	_bloc(k, corps, "asc_sol", Vector3(-DEMI, -0.14, -DEMI), Vector3(DEMI, 0.0, DEMI))
	_bloc(k, corps, "asc_inox", Vector3(-DEMI, H, -DEMI), Vector3(DEMI, H + 0.12, DEMI))
	for c in [-1.0, 1.0]:
		var a: float = minf(c * DEMI, c * (DEMI - 0.06))
		_bloc(k, corps, "asc_inox", Vector3(a, 0.0, -DEMI), Vector3(a + 0.06, 1.0, DEMI))
		_bloc(k, corps, "asc_verre", Vector3(a + 0.02, 1.0, -DEMI), Vector3(a + 0.04, H, DEMI))
		F.boite(F.surf(k, "asc_inox"), Vector3(a - 0.02, 0.95, -DEMI + 0.1), Vector3(a + 0.08, 1.02, DEMI - 0.1))
		_bloc(k, corps, "asc_inox", Vector3(minf(c * OUV, c * DEMI), 0.0, DEMI - 0.05), Vector3(maxf(c * OUV, c * DEMI), H, DEMI))
	_bloc(k, corps, "asc_verre", Vector3(-DEMI, 0.0, -DEMI), Vector3(DEMI, H, -DEMI + 0.03))
	F.boite(F.surf(k, "asc_inox"), Vector3(-DEMI, 0.0, -DEMI), Vector3(DEMI, 0.12, -DEMI + 0.05))
	F.boite(F.surf(k, "asc_inox"), Vector3(-OUV, 2.12, DEMI - 0.05), Vector3(OUV, H, DEMI))
	F.boite(F.surf(k, "asc_lum"), Vector3(-0.7, H - 0.03, -0.7), Vector3(0.7, H - 0.01, 0.7))
	var mc: MeshInstance3D = MeshInstance3D.new()
	mc.layers = 1 | Cabin.LAYER_VOIE
	mc.mesh = F.maillage(k, m)
	mc.visibility_range_end = 900.0
	cabine.add_child(mc)
	cabine.add_child(corps)
	if not PerfManager.allege:
		var lampe: OmniLight3D = OmniLight3D.new()
		lampe.position = Vector3(0.0, H - 0.3, 0.0)
		lampe.omni_range = 4.0
		lampe.light_energy = 0.8
		lampe.distance_fade_enabled = true
		lampe.distance_fade_begin = 60.0
		cabine.add_child(lampe)
	_ecran = _texte(cabine, "", 0.16, Vector3(0.0, 2.28, DEMI - 0.08), PI)
	for n in range(3):
		_vantaux.append(_portes(m, self if n < 2 else cabine, course * n if n < 2 else 0.0, DEMI + 0.12 if n < 2 else DEMI - 0.09))
	_poser_portes()
	_afficher()


func _bloc(s: Dictionary, corps: StaticBody3D, mat: String, lo: Vector3, hi: Vector3) -> void:
	F.boite(F.surf(s, mat), lo, hi)
	var b: BoxShape3D = BoxShape3D.new()
	b.size = hi - lo
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = b
	cs.position = (lo + hi) * 0.5
	corps.add_child(cs)


func _texte(parent: Node3D, t: String, h: float, p: Vector3, tour: float) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = t
	l.font_size = 64
	l.pixel_size = h / 64.0
	l.modulate = Color(0.06, 0.07, 0.09) if tour == 0.0 else Color(1.0, 0.75, 0.25)
	l.outline_size = 0
	l.double_sided = false
	l.position = p
	l.rotation.y = tour
	l.visibility_range_end = 120.0
	parent.add_child(l)
	return l


## Deux vantaux vitrés et leur barrage (collision portes fermées).
func _portes(m: Dictionary, parent: Node3D, y: float, z: float) -> Array:
	var l: Array = []
	for c in [-1.0, 1.0]:
		var s: Dictionary = {}
		var x0: float = minf(0.0, c * OUV)
		F.boite(F.surf(s, "asc_verre"), Vector3(x0, 0.10, -0.012), Vector3(x0 + OUV, 2.05, 0.012))
		F.boite(F.surf(s, "asc_inox"), Vector3(x0, 0.01, -0.02), Vector3(x0 + OUV, 0.12, 0.02))
		F.boite(F.surf(s, "asc_inox"), Vector3(x0, 2.03, -0.02), Vector3(x0 + OUV, 2.14, 0.02))
		F.boite(F.surf(s, "asc_inox"), Vector3(-0.03 if c > 0.0 else -0.02, 0.01, -0.02) + Vector3(0.03 if c > 0.0 else -0.03, 0, 0), Vector3(0.05 if c > 0.0 else 0.0, 2.14, 0.02))
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.layers = 1 | Cabin.LAYER_VOIE
		mi.mesh = F.maillage(s, m)
		mi.position = Vector3(0.0, y, z)
		mi.visibility_range_end = 300.0
		parent.add_child(mi)
		l.append(mi)
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_VEHICULE if parent == cabine else CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	if parent == cabine:
		corps.set_meta("vehicule", cabine)
	var b: BoxShape3D = BoxShape3D.new()
	b.size = Vector3(2.0 * OUV, 2.1, 0.04)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = b
	cs.position = Vector3(0.0, y + 1.05, z)
	corps.add_child(cs)
	parent.add_child(corps)
	l.append(cs)
	return l


func _poser_portes() -> void:
	for n in range(3):
		var o: float = ouverture if n == 2 or (n == niveau and etat != "marche") else 0.0
		var e: float = o * o * (3.0 - 2.0 * o) * (OUV - 0.03)
		(_vantaux[n][0] as Node3D).position.x = -e
		(_vantaux[n][1] as Node3D).position.x = e
		(_vantaux[n][2] as CollisionShape3D).disabled = o > 0.6


func _afficher() -> void:
	if _ecran != null:
		var fl: String = "" if etat != "marche" else (" ▲" if _but == 1 else " ▼")
		_ecran.text = "%d m%s" % [roundi(alt0 + cabine.position.y), fl]


func _message(t: String) -> void:
	var cs: Variant = main.get("commandes_skieur") if main != null else null
	if cs != null and (cs as Object).has_method("message"):
		cs.call("message", t, 4.0)


func _partir(but: int) -> void:
	_but = but
	etat = "ferme"
	_t = 0.0


func _physics_process(delta: float) -> void:
	if cabine == null:
		return
	var sk: Variant = main.get("skieur") if main != null else null
	var la: bool = sk != null and sk is Node3D and bool(sk.get("actif")) and not bool(sk.get("embarque"))
	var p: Vector3 = Vector3(1e6, 0, 0)
	if la:
		p = global_transform.affine_inverse() * (sk as Node3D).global_position
		if absf(p.x) > 60.0 or absf(p.z) > 60.0:
			la = false
	if not la and etat == "ouverte":
		return
	var yr: float = p.y - cabine.position.y
	var dedans: bool = la and absf(p.x) < DEMI and absf(p.z) < DEMI - 0.12 and yr > -0.4 and yr < 2.2
	var seuil: bool = la and absf(p.x) < 0.9 and p.z >= DEMI - 0.12 and p.z < DEMI + 0.45 and yr > -0.4 and yr < 2.2
	match etat:
		"ouverte":
			if dedans:
				_t += delta
				if (_libre and _t > T_ENTREE) or _t > T_REPART:
					_message("Ascenseur : %s vers « %s »" % ["montée" if niveau == 0 else "descente", noms[1 - niveau]])
					_partir(1 - niveau)
			else:
				_t = 0.0
				if not seuil:
					_libre = true
				var autre: float = course * (1 - niveau)
				if la and absf(p.x) < 2.0 and p.z > DEMI and p.z < 5.0 and absf(p.y - autre) < 1.5:
					_message("Ascenseur : la cabine arrive")
					_partir(1 - niveau)
		"ferme":
			if seuil and ouverture > 0.3:
				etat = "ouvre"          # (quelqu'un dans la porte : elle se rouvre)
			else:
				ouverture = maxf(0.0, ouverture - delta / T_PORTES)
				if ouverture == 0.0:
					etat = "marche"
					_v = 0.0
		"marche":
			var but: float = course * _but
			var reste: float = absf(but - cabine.position.y)
			_v = minf(minf(_v + ACC * delta, V_MAX), sqrt(2.0 * ACC * reste) + 0.05)
			cabine.position.y = move_toward(cabine.position.y, but, _v * delta)
			if absf(but - cabine.position.y) < 1e-4:
				cabine.position.y = but
				niveau = _but
				etat = "ouvre"
				trajets += 1
				_libre = false
				_t = 0.0
				if dedans:
					_message(noms[niveau])
			_afficher()
		"ouvre":
			ouverture = minf(1.0, ouverture + delta / T_PORTES)
			if ouverture == 1.0:
				etat = "ouverte"
				_t = 0.0
	_poser_portes()
