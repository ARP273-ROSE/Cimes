class_name Chariot3S
extends RefCounted
## Chariot, pince et suspente de la cabine 3S d'après le modèle acheté (hors dépôt, Cimes-modeles : chariot_3s.glb,
## outils/m14_chariot_3s.py), pièce par pièce, posées sur le gabarit du chariot du moteur (étape 5 du chantier
## « mécanismes réels »). Sans le modèle : le chariot dessiné de VehiculeRemontee._zeta_chariot.
##
## Repère : celui du nœud « Pince » du véhicule (x en travers, porteurs à ±E_PORTEURS_3S/2 et y = 0, z le long de la
## voie). La voie du modèle (1,50 m) n'est pas celle du jeu (0,80 m) et son tracteur passe à l'extérieur des porteurs :
##   - balanciers (4) à l'échelle 1 et galets (8) agrandis à la gorge du moteur (ECH_GALET), sur les porteurs du jeu ; galets au contact du porteur (fond de
##     gorge R_GORGE × ECH_GALET), tournant à v / R_GALET_CHARIOT (VehiculeRemontee.rouler) ;
##   - les deux balanciers d'un bout et la traverse qui les relie sont dans le demi-chariot de ce bout : ils suivent le
##     porteur dessiné en ligne (pylônes compris) et la courbe du demi-tour en gare (poses de
##     LigneRemontee._articuler_chariot_3s, inchangées) ;
##   - cadre en V et traverses ramenés en travers à la voie du jeu (ECH_TRAVERS), en long à l'échelle 1 ;
##   - pinces tandem (deux, à ±Z_PINCES) : corps et mors du modèle au droit du tracteur du jeu, levier à galets
##     d'ouverture sous le rail d'ouverture de la gare (LigneRemontee._rail_ouverture_3s, inchangé), ressort du modèle
##     entre le levier et le porte-galets, comprimé à l'ouverture ;
##   - articulation de la suspente (moyeux du modèle) au pivot du jeu, suspente du modèle aux échelles de la caisse
##     (cabine_3s.glb), cisaillée de quelques centimètres pour que son articulation tombe sur le pivot.
## Cotes d'adaptation (voie, levier, course, angle des mors) : ESTIMÉES.

const MODELE: String = "chariot_3s"
## Galet : rayon au fond de la gorge (mesuré sur le modèle : 0,163 m ; flasques 0,218 m).
const R_GORGE: float = 0.163
## Galet du modèle (gorge 0,163 m) agrandi à la gorge des galets du moteur (VehiculeRemontee.R_GALET_CHARIOT, 0,19 m) :
## axe à R_GALET_CHARIOT + rayon du porteur au-dessus du porteur dessiné, comme le chariot dessiné (bancs des galets
## du 3S : contact au porteur dessiné à 2 cm près, à vide et sous charge).
const ECH_GALET: float = VehiculeRemontee.R_GALET_CHARIOT / R_GORGE
const Y_GALET: float = VehiculeRemontee.R_GALET_CHARIOT + 0.0285
## Ramené en travers (voie du jeu / voie du modèle) pour le cadre et les traverses.
const ECH_TRAVERS: float = 0.80 / 1.50
## Écart des galets d'un balancier dans le modèle (0,6025 m) : balancier étiré à l'entraxe du jeu.
const ENTRAXE_MODELE: float = 0.6025
## Traverse d'extrémité : du milieu du balancier vers le bout du chariot (modèle : 1,0175 − 0,8694 m).
const Z_TRAVERSE: float = 0.148
## Traverse d'extrémité (en V, 0,70 m sous les axes des galets dans le modèle) : ramenée en hauteur pour passer au-dessus
## du tracteur soulevé par la pince (VehiculeRemontee.Y_PINCE_3S) et loin des galets du tracteur aux pylônes.
const ECH_TRAVERSE_H: float = 0.40
## Cadre : son origine (axes des galets du modèle) posée à Y_CADRE, échelle ECH_TRAVERS en travers et en hauteur
## (le V descend jusqu'au-dessus des mors, il ne passe pas sous le tracteur).
const Y_CADRE: float = 0.33
## Pinces tandem (modèle : x = ±0,192 m).
const Z_PINCES: float = 0.192
## Corps de pince à l'échelle ECH_PINCE, tourné d'un demi-tour (mors en bas, sur le tracteur ; corps vers le haut).
const ECH_PINCE: float = 0.45
## Levier d'ouverture : articulation, pied du ressort (levier fermé), axe du ressort, longueur libre, compression.
const PIVOT_LEVIER: Vector2 = Vector2(-0.12, -0.094)
const PIED: Vector2 = Vector2(-0.60, -0.10)
const DIR_RESSORT: Vector2 = Vector2(-0.7222, 0.6917)
const L_RESSORT: float = 0.30
const COMPRESSION: float = 0.03
## Galets d'ouverture : au bout du porte-galets (0,04 m au-delà du ressort), décalés comme le dessin du moteur.
const DECALAGE_GALETS: Vector2 = Vector2(-0.07, 0.02)
## Galet d'ouverture du modèle (rayon 0,111 m) ramené au rayon des galets dessinés (0,09 m) : rail inchangé.
const ECH_GALET_OUV: float = 0.80
const R_GALET_OUV: float = 0.111 * ECH_GALET_OUV
## Rail d'ouverture de la gare (LigneRemontee._rail_ouverture_3s) : dessous du fer à 0,245 + 0,06·(1 − t) ; le galet
## (R_GALET_OUV) y reste au contact sur toute la longueur du rail.
const Y_RAIL_BAS: float = 0.245
const COURSE_RAIL: float = 0.06
## Mors : rotation à l'ouverture autour d'une charnière au-dessus du tracteur (≈ 1,5 cm au droit du câble). ESTIMÉ.
const ANGLE_MORS: float = 0.15
const CHARNIERE_MORS: Vector2 = Vector2(-0.10, 0.06)
## Ressort du modèle : longueur et rayon (m14_chariot_3s.py) ; posé à L_RESSORT, rayon ramené à R_RESSORT.
const MOD_L_RESSORT: float = 0.7914
const MOD_R_RESSORT: float = 0.1132
const R_RESSORT: float = 0.08
## Suspente : articulation dans le repère de la pièce (toit de la caisse à y = 0).
const SUSP_ARTIC: Vector2 = Vector2(0.7645, 2.9046)

static var _mailles: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


static func existe() -> bool:
	return Modeles3D.existe(MODELE)


## Maillages habillés (matières du moteur), partagés.
static func mailles() -> Dictionary:
	_verrou.lock()
	var deja: Dictionary = _mailles
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	var res: Dictionary = {}
	var src: Dictionary = Modeles3D.maillages(MODELE)
	var habit: Callable = func(n: String) -> Material:
		var m: StandardMaterial3D = RemonteeKit.mat({"ressort": "ressort_gris"}.get(n, n if not n.is_empty() else "noir_mat"))
		return m
	for k in src:
		res[k] = Modeles3D.habiller(src[k], habit)
	_verrou.lock()
	if _mailles.is_empty():
		_mailles = res
	res = _mailles
	_verrou.unlock()
	return res


static func _piece(parent: Node3D, m: Dictionary, nom: String, xf: Transform3D) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nom.capitalize().replace(" ", "")
	mi.mesh = m.get(nom)
	mi.transform = xf
	parent.add_child(mi)
	return mi


## Chariot du modèle : galets et balanciers dans les demi-chariots ({-1 : avant, +1 : arrière}), cadre, pinces et
## articulation sur `ch` (« Pince »). Rend les galets (à faire tourner) et les pièces animées des pinces
## ([levier, ressort, porte-galets, mors] par pince).
static func construire(ch: Node3D, demis: Dictionary, x_porteur: float, z_balancier: float, entraxe: float,
		pivot: Vector3) -> Array:
	var m: Dictionary = mailles()
	var galets: Array = []
	var anim: Array = []
	var ez: float = entraxe / ENTRAXE_MODELE
	for bz in [-1.0, 1.0]:
		var dc: Node3D = demis[bz]
		for sx in [-1.0, 1.0]:
			# (pièce du modèle : côté x < 0, bout z < 0 — miroirs pour les autres)
			var b: Basis = Basis.from_scale(Vector3(-sx, 1.0, -bz * ez))
			_piece(dc, m, "balancier", Transform3D(b, Vector3(sx * x_porteur, Y_GALET, 0)))
			for gz in [-0.5, 0.5]:
				var g: Node3D = Node3D.new()
				g.name = "GaletChariot"
				g.position = Vector3(sx * x_porteur, Y_GALET, gz * entraxe)
				g.set_meta("r", VehiculeRemontee.R_GALET_CHARIOT)
				dc.add_child(g)
				_piece(g, m, "galet", Transform3D(Basis.from_scale(Vector3.ONE * ECH_GALET), Vector3.ZERO))
				galets.append(g)
		_piece(dc, m, "traverse", Transform3D(Basis.from_scale(Vector3(ECH_TRAVERS, ECH_TRAVERSE_H, -bz)), Vector3(0, Y_GALET, bz * Z_TRAVERSE)))
	_piece(ch, m, "cadre", Transform3D(Basis.from_scale(Vector3(ECH_TRAVERS, ECH_TRAVERS, 1.0)), Vector3(0, Y_CADRE, 0)))
	var y_t: float = VehiculeRemontee.Y_PINCE_3S
	for sz in [-1.0, 1.0]:
		var zp: float = sz * Z_PINCES
		# corps : demi-tour autour du câble (mors en bas), à l'échelle de la pince
		var bc: Basis = Basis(Vector3.BACK, PI).scaled(Vector3(ECH_PINCE, ECH_PINCE, ECH_PINCE * -sz))
		_piece(ch, m, "pince_corps", Transform3D(bc, Vector3(0, y_t, zp)))
		var mors: Node3D = Node3D.new()
		mors.name = "MorsPince3S"
		mors.position = Vector3(CHARNIERE_MORS.x, y_t + CHARNIERE_MORS.y, zp)
		ch.add_child(mors)
		_piece(mors, m, "pince_mors", Transform3D(bc, Vector3(-CHARNIERE_MORS.x, -CHARNIERE_MORS.y, 0)))
		# levier : barre de l'articulation au pied du ressort (dessinée), ressort du modèle, porte-galets
		var lev: Node3D = Node3D.new()
		lev.name = "LevierPince3S"
		lev.position = Vector3(PIVOT_LEVIER.x, PIVOT_LEVIER.y, zp)
		ch.add_child(lev)
		var pied: Vector3 = Vector3(PIED.x - PIVOT_LEVIER.x, PIED.y - PIVOT_LEVIER.y, 0)
		RemonteeKit.poutre(lev, Vector3.ZERO, pied, 0.05, 0.10, "alu_pince", Vector3.BACK)
		RemonteeKit.cylindre(lev, 0.045, 0.045, 0.16, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), "acier", 12)
		var res: Node3D = Node3D.new()
		res.name = "RessortPince3S"
		res.position = pied
		lev.add_child(res)
		_piece(res, m, "ressort", Transform3D.IDENTITY)
		var pg: Node3D = Node3D.new()
		pg.name = "GaletsPince3S"
		lev.add_child(pg)
		var d3: Vector3 = Vector3(DIR_RESSORT.x, DIR_RESSORT.y, 0)
		RemonteeKit.boite_en(pg, Vector3(0.07, 0.07, 0.30), -d3 * 0.02, "alu_pince")
		for dz in [-0.11, 0.11]:
			_piece(pg, m, "galet_ouv", Transform3D(Basis.from_scale(Vector3.ONE * ECH_GALET_OUV), Vector3(DECALAGE_GALETS.x, DECALAGE_GALETS.y, dz)))
		anim.append([lev, res, pg, mors])
	# articulation de la suspente : moyeux du modèle, axe le long de la voie (comme le dessin du moteur)
	_piece(ch, m, "articulation", Transform3D(Basis(Vector3.UP, PI * 0.5), pivot))
	for a in anim:
		poser(a, 0.0)
	return [galets, anim]


## Suspente du modèle sous le pivot, toit de la caisse en `y_toit` (repère du véhicule).
static func suspente(v: Node3D, pivot: Vector3, y_toit: float) -> void:
	var cible: Vector2 = Vector2(pivot.x, pivot.y - y_toit)
	var sh: float = (cible.x - SUSP_ARTIC.x) / SUSP_ARTIC.y
	var b: Basis = Basis(Vector3.RIGHT, Vector3(sh, cible.y / SUSP_ARTIC.y, 0), Vector3.BACK)
	_piece(v, mailles(), "suspente", Transform3D(b, Vector3(0, y_toit, 0)))


static func _tourne(v: Vector2, a: float) -> Vector2:
	return Vector2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))


## Longueur du ressort pour une consigne t (0 serrée, 1 ouverte).
static func longueur_ressort(t: float) -> float:
	return L_RESSORT - COMPRESSION * clampf(t, 0.0, 1.0)


## Centre des galets d'ouverture (repère de la pince), levier tourné de `a`, ressort de longueur `l`.
static func _galet(a: float, l: float) -> Vector2:
	var loc: Vector2 = (PIED - PIVOT_LEVIER) + DIR_RESSORT * (l + 0.04) + DECALAGE_GALETS
	return PIVOT_LEVIER + _tourne(loc, a)


## Rotation du levier pour une consigne t : le galet au contact du dessous du rail (dichotomie).
static func angle_levier(t: float) -> float:
	var l: float = longueur_ressort(t)
	var cible: float = Y_RAIL_BAS + COURSE_RAIL * (1.0 - clampf(t, 0.0, 1.0)) - R_GALET_OUV
	var a0: float = -0.5
	var a1: float = 0.5
	for _k in range(32):
		var am: float = (a0 + a1) * 0.5
		# (le galet monte quand le levier tourne dans le sens horaire : a négatif)
		if _galet(am, l).y > cible:
			a0 = am
		else:
			a1 = am
	return (a0 + a1) * 0.5


## Centre des galets d'ouverture pour une consigne t.
static func galet(t: float) -> Vector2:
	return _galet(angle_levier(t), longueur_ressort(t))


## Pose des pièces d'une pince : [levier, ressort, porte-galets, mors].
static func poser(a: Array, t: float) -> void:
	var l: float = longueur_ressort(t)
	(a[0] as Node3D).rotation.z = angle_levier(t)
	var d: Vector2 = DIR_RESSORT
	var k: float = R_RESSORT / MOD_R_RESSORT
	(a[1] as Node3D).basis = Basis(Vector3(d.y, -d.x, 0) * k, Vector3(d.x, d.y, 0) * (l / MOD_L_RESSORT), Vector3.BACK * k)
	(a[2] as Node3D).position = Vector3(PIED.x - PIVOT_LEVIER.x, PIED.y - PIVOT_LEVIER.y, 0) + Vector3(d.x, d.y, 0) * (l + 0.04)
	(a[3] as Node3D).rotation.z = ANGLE_MORS * clampf(t, 0.0, 1.0)
