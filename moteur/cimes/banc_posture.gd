## Banc de la posture assise (chantier « bien assis partout », 22/12/2026), sans écran : pour chaque type de siège et
## de cabine (dessiné ou d'après modèle 3D s'il est là), le véhicule est fabriqué seul, garde-corps baissé, bulle
## baissée, portes fermées, passagers dessinés à toutes les places ; puis le JOUEUR (même maillage que
## SkieurJoueur.asseoir, posé comme RemonteesDomaine._suivre_siege) à chaque place. Pour chaque corps, contre les
## triangles du véhicule (rayons, physique) :
##   fesses : dessous du bassin − dessus de l'assise, à la verticale (cm ; + : en l'air, − : enfoncé) ;
##   dos    : dossier (ou paroi) − dos du buste, dans le sens du dos (cm) ;
##   pieds  : semelles − plancher (cabines, debout : cm ; sièges : repose-pieds ou rien sous les pieds) ;
##   dedans : sommets du corps passés à travers une pièce (rayon de l'os le plus proche jusqu'au sommet coupé par un
##            triangle), plus de 1,5 cm sous la face traversée (à angle droit) : nombre, profondeur la plus grande, partie du corps et où (repère du corps) ;
##   recouvrement : sommets d'un passager à plus de 1,5 cm dans le corps d'un autre (même mesure que « dedans ») ;
##   sens : regard (−Z du corps) dans le sens de la marche du véhicule (−Z) — sièges ; banquette avant des cabines : +Z.
## Tolérances (ESTIMÉ, ce qui se voit de près) : fesses au contact −2 à +2 cm (le plus bas des six points) et bord des
## fesses à +6 cm au plus (assises creusées : goutte, coques), dos −3 à +8 cm (au plus près des trois hauteurs du
## dos, s'il y a un dossier à moins de 30 cm), pieds au sol −2 à +3 cm (cabines), dedans 0, recouvrement 0.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_posture.gd [-- --types=a,b] [--sans-modeles]
## Sortie : un tableau « POSTURE | type | qui | … » puis BANC_POSTURE OK / ECHEC (code 1).
extends SceneTree

## [nom, famille, modèle, places de la fiche, options] — options : "pulse" (petite cabine du pulsé), "funitel",
## "teinte=…".
const TYPES: Array = [
	["TSF goutte 2", "siege_fixe_2", "siege_goutte_2", 0, ""],
	["TSF goutte 3", "siege_fixe_3", "siege_goutte_3", 0, ""],
	["TSF 2 dessiné", "siege_fixe_2", "", 0, ""],
	["TSF 2 cintré", "siege_fixe_2", "siege_fixe_2_cintre", 0, ""],
	["TSF 3 dessiné", "siege_fixe_3", "", 0, ""],
	["TSF 4 dessiné (Skirail…)", "siege_fixe_4", "", 0, ""],
	["TSF 4 siège modèle", "siege_fixe_4", "siege_4", 0, ""],
	["TSF 4 à grand arceau", "siege_fixe_4", "siege_fixe_4b", 0, ""],
	["TSD nouveau siège 4", "siege_leitner_4", "", 0, ""],
	["TSD E98 4", "siege_doppelmayr_e98_4", "", 0, ""],
	["TSD E98 4 bulle", "siege_doppelmayr_e98_4_bulle", "", 0, ""],
	["TSD E98 6", "siege_doppelmayr_e98_6", "", 0, ""],
	["TSD E98 8", "siege_doppelmayr_e98_8", "", 0, ""],
	["TSD ancien OCR 6", "siege_poma_ocr6", "", 0, ""],
	["TSD Arceau 4", "siege_poma_arceau4", "", 0, ""],
	["TSD SK6", "siege_garaventa_sk6", "", 0, ""],
	["TSD Bartholet 6", "siege_bartholet_6", "", 0, ""],
	["TCD Omega IV 10", "cabine_omega4", "", 0, ""],
	["TCD Omega IV 8", "cabine_omega4", "", 8, ""],
	["TCD Omega V", "cabine_omega4", "telecabine_omega5", 10, ""],
	["TCD Diamond 10", "cabine_diamond", "", 10, ""],
	["TCD Diamond 8", "cabine_sigma_diamond", "", 8, ""],
	["TCD Diamond 12 dessinée", "cabine_sigma_diamond", "", 12, ""],
	["TCD moderne 10", "cabine_omega4", "cabine_moderne_10", 10, ""],
	["TCD Symphony 6", "cabine_sigma_symphony", "", 6, ""],
	["TC ancienne 6", "cabine_ancienne", "", 6, ""],
	["TC œuf 4", "cabine_ancienne", "telecabine_oeuf", 4, ""],
	["TC pulsée 4", "cabine_omega4", "", 0, "pulse"],
	["3S", "cabine_3s", "", 0, ""],
	["Funitel", "cabine_3s", "", 0, "funitel"],
	["Funitel 20 places", "cabine_3s", "", 0, "funitel20"],        # caisse à pans : 10 assis, 6 debout dessinés (20 places à la fiche)
	["Funitel debout, bandeau", "cabine_3s", "", 0, "teinte=#eef0f2/bandeau"],
	["Funitel debout, anguleux", "cabine_3s", "", 0, "teinte=#8f9499/anguleux"],
	["Funitel debout, bulle haute", "cabine_3s", "", 0, "teinte=#f1f2f3/bulle_haute"],
	["Funitel assis, bulle", "cabine_3s", "", 0, "teinte=#f1f2f3/bulle"],
	["Funitel assis, galbée", "cabine_3s", "", 0, "teinte=#27406f/galbee"],
	["Double monocâble", "cabine_3s", "", 0, "teinte=#1a1b1e/dmc"],
	["Téléphérique", "cabine_tph", "", 0, ""],
	["Téléphérique Midi", "cabine_tph", "", 0, "teinte=#1b1c20#c8181c#1b1c20/trapeze"],
]

const FESSES_MIN: float = -0.02
const FESSES_MAX: float = 0.02
const FESSES_BORD: float = 0.06         # (assise creusée — goutte, coques : le bord des fesses au-dessus du creux)
const DOS_MIN: float = -0.03
const DOS_MAX: float = 0.08
const SOL_MIN: float = -0.02
const SOL_MAX: float = 0.03
const DEDANS: float = 0.015

var _ok: bool = true
var _f: int = 0
var _file: Array = []
var _veh: VehiculeRemontee = null
var _corps_phys: StaticBody3D = null
var _pax_phys: Dictionary = {}          # « clé:k » → corps statique du passager (calque 2), pour le recouvrement
var _racine: Node3D = null
var _nom: String = ""
var _joueur: Mesh = null
var _skis_joueur: Mesh = null
var _lignes: Array = []


func _initialize() -> void:
	var filtre: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--types="):
			filtre = Array(a.trim_prefix("--types=").split(","))
	Modeles3D.sans_modeles = "--sans-modeles" in OS.get_cmdline_user_args()
	VehiculeRemontee.NUMEROS_FIXES = true
	for t in TYPES:
		if filtre.is_empty() or filtre.any(func(s: String) -> bool: return String(t[0]).to_lower().contains(s.to_lower())):
			_file.append(t)
	_racine = Node3D.new()
	get_root().add_child(_racine)
	_joueur = SkieurMesh.passager("assis", "casque", SkieurMesh.materiau())
	_skis_joueur = SkieurMesh.skis_aux_pieds(SkieurMesh.materiau(), 0.0, false, false, true)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	if _veh == null:
		if _file.is_empty():
			print("POSTURE | type | qui | corps | fesses cm (min…max) | dos cm | pieds cm | dedans (>1,5 cm) | recouvrement | sens")
			for l in _lignes:
				print(l)
			print("BANC_POSTURE " + ("OK" if _ok else "ECHEC"))
			quit(0 if _ok else 1)
			return
		var q: Array = _file.pop_front()
		_nom = q[0]
		_veh = VehiculeRemontee.new()
		_veh.famille = q[1]
		_veh.places_cabine = int(q[3])
		if String(q[1]).begins_with("cabine"):
			_veh.modele_cabine = q[2]
		else:
			_veh.modele_siege = q[2]
		var opt: String = q[4]
		if opt == "pulse":
			_veh.sans_tige = true
		if opt in ["funitel", "funitel20"]:
			_veh.ecart_funitel = LigneRemontee.E_FUNITEL
		if opt == "funitel20":
			_veh.teinte = "#33373b/diamant"
		if opt.begins_with("teinte="):
			_veh.teinte = opt.trim_prefix("teinte=")
		if _veh.ecart_funitel > 0.0 or opt.begins_with("teinte=") and CabineFunitel.forme(_veh.teinte) != "":
			_veh.ecart_funitel = CabineFunitel.ecart(_veh.teinte)
		_racine.add_child(_veh)
		_f = 0
		return
	if _f == 5:
		_veh.poser_passagers(1000, 7)
		if _veh.cabine:
			_veh.portes(0.0)
		else:
			_veh.garde_corps(1.0)
			_veh.bulle(1.0)
	if _f == 30:
		_corps_phys = _physique(_veh)
		_pax_phys = _physique_passagers(_veh)
	if _f < 36:
		return
	_mesurer(_veh)
	_corps_phys.queue_free()
	for b in _pax_phys.values():
		(b as Node).queue_free()
	_pax_phys = {}
	_veh.queue_free()
	_veh = null


## Un corps statique par passager dessiné (calque 2 ; ses triangles, repère du véhicule) : recouvrement mesuré comme
## « dedans », de ses os à ses sommets à travers le corps d'un autre.
func _physique_passagers(v: VehiculeRemontee) -> Dictionary:
	var out: Dictionary = {}
	var inv: Transform3D = v.global_transform.affine_inverse()
	for cle in v._pax_mmi:
		if not String(cle).begins_with("p:"):
			continue
		var mi: MultiMeshInstance3D = v._pax_mmi[cle]
		var faces0: PackedVector3Array = mi.multimesh.mesh.get_faces()
		var base: Transform3D = inv * mi.global_transform
		for k in range(mini(int((v._pax_pre[cle] as Array)[v._pax_n]), 14)):
			var x: Transform3D = base * (v._pax_xf[cle][k] as Transform3D)
			var faces: PackedVector3Array = PackedVector3Array()
			faces.resize(faces0.size())
			for i in range(faces0.size()):
				faces[i] = x * faces0[i]
			var sh: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(faces)
			var cs: CollisionShape3D = CollisionShape3D.new()
			cs.shape = sh
			var b: StaticBody3D = StaticBody3D.new()
			b.collision_layer = 2
			b.collision_mask = 0
			b.add_child(cs)
			_racine.add_child(b)
			b.global_transform = v.global_transform
			out["%s:%d" % [cle, k]] = b
	return out


## Recouvrement d'un passager par les autres : ses sommets à plus de DEDANS sous la surface d'un autre corps (rayons de
## ses os à ses sommets, son propre corps exclu) : [nombre, profondeur la plus grande].
func _recouvrement(m: Mesh, pose: String, x: Transform3D, soi: StaticBody3D) -> Array:
	var os: Array = _os(_squelette(pose))
	var n: int = 0
	var pmax: float = 0.0
	var ou: String = ""
	var sauf: Array[RID] = [soi.get_rid()]
	for p2 in _sommets_corps(m):
		var best: float = INF
		var q0: Vector3 = Vector3.ZERO
		var part: String = ""
		for o in os:
			var c: Vector3 = Geometry3D.get_closest_point_to_segment(p2, o[1], o[2])
			var d: float = c.distance_squared_to(p2)
			if d < best:
				best = d
				q0 = c
				part = o[0]
		var a: Vector3 = x * q0
		var b2: Vector3 = x * p2
		if a.distance_to(b2) < 0.005:
			continue
		var h: Dictionary = _rayon(a, b2, 2, sauf)
		if h.is_empty():
			continue
		var prof: float = (h["position"] as Vector3).distance_to(b2)
		var nf: Vector3 = h["normal"]
		if nf.length_squared() > 0.5:
			prof = minf(prof, absf(nf.dot(b2 - (h["position"] as Vector3))))
		if prof > DEDANS:
			n += 1
			if prof > pmax:
				pmax = prof
				ou = "%s au corps (%.2f, %.2f, %.2f)" % [part, p2.x, p2.y, p2.z]
	return [n, pmax, ou]


## Corps statique fait des triangles visibles du véhicule (passagers exclus), dans le repère du véhicule (= monde ici) :
## une forme par maillage, nommée (pièce touchée par un rayon : _rayon()["piece"]).
func _physique(v: VehiculeRemontee) -> StaticBody3D:
	var pax: Array = v.find_children("Passagers", "Node3D", true, false)
	var inv: Transform3D = v.global_transform.affine_inverse()
	var b: StaticBody3D = StaticBody3D.new()
	var n_tri: int = 0
	var pile: Array = [v]
	while not pile.is_empty():
		var c: Node = pile.pop_back()
		if c in pax:
			continue
		pile.append_array(c.get_children())
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null and (c as Node3D).is_visible_in_tree():
			var x: Transform3D = inv * (c as Node3D).global_transform
			var faces: PackedVector3Array = PackedVector3Array()
			for p in (c as MeshInstance3D).mesh.get_faces():
				faces.append(x * p)
			if faces.is_empty():
				continue
			n_tri += faces.size() / 3
			var sh: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(faces)
			var cs: CollisionShape3D = CollisionShape3D.new()
			cs.shape = sh
			cs.set_meta("piece", String(v.get_path_to(c)))
			b.add_child(cs)
	_racine.add_child(b)
	b.global_transform = v.global_transform
	b.set_meta("tri", n_tri)
	return b


func _rayon(a: Vector3, b: Vector3, masque: int = 1, sauf: Array[RID] = []) -> Dictionary:
	var g: Transform3D = _veh.global_transform
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(g * a, g * b, masque, sauf)
	q.hit_back_faces = true
	q.hit_from_inside = true
	var r: Dictionary = get_root().find_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		r["position"] = g.affine_inverse() * (r["position"] as Vector3)
		r["normal"] = (g.basis.inverse() * (r["normal"] as Vector3)).normalized()
		var piece: String = "?"
		if r.get("collider") == _corps_phys:
			var own: int = _corps_phys.shape_find_owner(int(r["shape"]))
			var cs: Object = _corps_phys.shape_owner_get_owner(own)
			if cs != null:
				piece = String(cs.get_meta("piece", "?"))
		r["piece"] = piece
	return r


## Squelette de la pose d'une clé de maillage de passager (« p:assis_g:casque_f » → squelette de la goutte).
func _squelette(pose: String) -> Dictionary:
	if pose.begins_with("assis"):
		return VehiculeRemontee.squelette_assis(pose)
	return SkieurMesh.squelette("skis")


static func _os(s: Dictionary) -> Array:
	var o: Array = []
	var ep: Vector3 = ((s["epaule_g"] as Vector3) + (s["epaule_d"] as Vector3)) * 0.5
	o.append(["tronc", s.bassin, ep])
	o.append(["tete", ep, s.tete])
	o.append(["tronc", s["hanche_g"], s["hanche_d"]])
	o.append(["tronc", s["epaule_g"], s["epaule_d"]])
	for c in ["g", "d"]:
		o.append(["cuisse", s["hanche_" + c], s["genou_" + c]])
		o.append(["jambe", s["genou_" + c], s["cheville_" + c]])
		o.append(["pied", s["cheville_" + c], (s["cheville_" + c] as Vector3) + Vector3(0.0, -0.08, -0.12)])
		o.append(["bras", s["epaule_" + c], s["coude_" + c]])
		o.append(["bras", s["coude_" + c], s["poignet_" + c]])
		o.append(["main", s["poignet_" + c], s["main_" + c]])
	return o


## Sommets du maillage, dédoublonnés à 1,5 cm (repère du corps).
static func _sommets_corps(m: Mesh) -> PackedVector3Array:
	var vus: Dictionary = {}
	var out: PackedVector3Array = PackedVector3Array()
	for s in range(m.get_surface_count()):
		for p in (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			var k: Vector3i = Vector3i((p / 0.015).round())
			if not vus.has(k):
				vus[k] = true
				out.append(p)
	return out


## Mesures d'un corps posé en `x` (repère du véhicule) : [fesses, dos, pieds, n dedans, profondeur, partie, sommets].
func _corps(m: Mesh, pose: String, x: Transform3D) -> Dictionary:
	var s: Dictionary = _squelette(pose)
	var assis: bool = pose.begins_with("assis")
	var loc: PackedVector3Array = _sommets_corps(m)
	var r: Dictionary = {"fesses": [], "dos": NAN, "pieds": NAN, "n_in": 0, "prof": 0.0, "partie": ""}
	var monde: PackedVector3Array = PackedVector3Array()
	var bas: Vector3 = Vector3(0, 0, -1)
	var dos_b: Array = [Vector3(0, 0, -1), Vector3(0, 0, -1), Vector3(0, 0, -1)]      # (dos à trois hauteurs : reins, milieu, omoplates)
	var pied: Vector3 = Vector3(0, 99, 0)
	var bz: Vector3 = s.bassin
	var fes: Array = []
	for p in loc:
		monde.append(x * p)
		if assis and p.y < bz.y and absf(p.x) < 0.15 and p.z > bz.z - 0.08 and p.z < bz.z + 0.12:
			fes.append(p)
		for b in range(3):
			var y0: float = (0.62 + 0.13 * b) * (1.0 if assis else 1.36)
			if p.y > y0 and p.y < y0 + 0.10 and absf(p.x) < 0.10 and p.z > (dos_b[b] as Vector3).z:
				dos_b[b] = p
		if p.y < pied.y:
			pied = p
	r["monde"] = monde
	# fesses : les 6 sommets les plus bas du bassin, chacun à la verticale
	fes.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	var up: Vector3 = (x.basis * Vector3.UP).normalized()
	for p in fes.slice(0, 6):
		var w: Vector3 = x * p
		var h: Dictionary = _rayon(w + up * 0.25, w - up * 0.5)
		if not h.is_empty():
			(r["fesses"] as Array).append(up.dot(w - (h["position"] as Vector3)))
			r["assise"] = h["piece"]
	# dos : du milieu du buste vers l'arrière
	var arr: Vector3 = (x.basis * Vector3.BACK).normalized()
	# (le plus proche des trois : un dossier incliné ne touche le dos droit qu'aux reins)
	for dos_p in dos_b:
		if (dos_p as Vector3).z <= -1.0:
			continue
		var w2: Vector3 = x * (dos_p as Vector3)
		var h2: Dictionary = _rayon(w2 - arr * 0.25, w2 + arr * 0.30)
		if not h2.is_empty():
			var g2: float = arr.dot((h2["position"] as Vector3) - w2)
			if is_nan(float(r["dos"])) or g2 < float(r["dos"]):
				r["dos"] = g2
				r["dossier"] = h2["piece"]
	var w3: Vector3 = x * pied
	var h3: Dictionary = _rayon(w3 + up * 0.10, w3 - up * 0.40)
	if not h3.is_empty():
		r["pieds"] = up.dot(w3 - (h3["position"] as Vector3))
		r["sol"] = h3["piece"]
	# dedans : de l'os le plus proche au sommet
	var os: Array = _os(s)
	for p2 in loc:
		var best: float = INF
		var q0: Vector3 = Vector3.ZERO
		var part: String = ""
		for o in os:
			var c: Vector3 = Geometry3D.get_closest_point_to_segment(p2, o[1], o[2])
			var d: float = c.distance_squared_to(p2)
			if d < best:
				best = d
				q0 = c
				part = o[0]
		var a: Vector3 = x * q0
		var b2: Vector3 = x * p2
		if a.distance_to(b2) < 0.005:
			continue
		var h4: Dictionary = _rayon(a, b2)
		if h4.is_empty():
			continue
		# (profondeur sous la face traversée, à angle droit : le long d'un rayon rasant — orteil sous un plancher à
		# 1 cm —, la distance au point d'entrée la grossissait jusqu'à 6 fois)
		var prof: float = (h4["position"] as Vector3).distance_to(b2)
		var nf: Vector3 = h4["normal"]
		if nf.length_squared() > 0.5:
			prof = minf(prof, absf(nf.dot(b2 - (h4["position"] as Vector3))))
		if prof > DEDANS:
			var pc: Dictionary = r.get_or_add("pieces", {})
			pc[h4["piece"]] = int(pc.get(h4["piece"], 0)) + 1
			r["n_in"] = int(r["n_in"]) + 1
			if prof > float(r["prof"]):
				r["prof"] = prof
				r["partie"] = part
				r["ou"] = p2
				r["ou_v"] = b2
	return r


func _fmt(r: Dictionary) -> String:
	var f: Array = r["fesses"]
	var fs: String = "—"
	if not f.is_empty():
		fs = "%+.1f…%+.1f" % [100.0 * f.min(), 100.0 * f.max()]
	var ds: String = "—" if is_nan(float(r["dos"])) else "%+.1f" % (100.0 * float(r["dos"]))
	var ps: String = "—" if is_nan(float(r["pieds"])) else "%+.1f" % (100.0 * float(r["pieds"]))
	var di: String = "0" if int(r["n_in"]) == 0 else "%d (%.1f cm, %s au corps (%.2f, %.2f, %.2f))" % [r["n_in"],
			100.0 * float(r["prof"]), r["partie"], (r["ou"] as Vector3).x, (r["ou"] as Vector3).y, (r["ou"] as Vector3).z]
	if r.has("ou_v") and int(r["n_in"]) > 0:
		di += " véhicule %s" % [(r["ou_v"] as Vector3).snapped(Vector3.ONE * 0.01)]
	if r.has("pieces"):
		di += " dans %s" % str(r["pieces"])
	if r.has("assise") or r.has("dossier") or r.has("sol"):
		di += " [assise %s, dossier %s, sol %s]" % [r.get("assise", "—"), r.get("dossier", "—"), r.get("sol", "—")]
	if r.has("skis"):
		di += ", skis traversants : %d" % int(r["skis"])
	return "%s | %s | %s | %s" % [fs, ds, ps, di]


func _conforme(r: Dictionary, assis: bool, cabine: bool) -> bool:
	var ok: bool = int(r["n_in"]) == 0 and int(r.get("skis", 0)) == 0
	if assis:
		var f: Array = r["fesses"]
		ok = ok and not f.is_empty() and float(f.min()) >= FESSES_MIN and float(f.min()) <= FESSES_MAX \
				and float(f.max()) <= FESSES_BORD
		if not is_nan(float(r["dos"])):
			ok = ok and float(r["dos"]) >= DOS_MIN and float(r["dos"]) <= DOS_MAX
	if cabine:
		ok = ok and not is_nan(float(r["pieds"])) and float(r["pieds"]) >= SOL_MIN and float(r["pieds"]) <= SOL_MAX
	return ok


func _mesurer(v: VehiculeRemontee) -> void:
	var inv: Transform3D = v.global_transform.affine_inverse()
	var tri: int = int(_corps_phys.get_meta("tri"))
	var modele: String = ("caisse " + v._glb_caisse()) if v.cabine and not v._glb_caisse().is_empty() else (
		("siège " + v.modele_siege) if v.est_goutte() or (v.modele_siege == "siege_4" or v.famille == "siege_leitner_4") and Modeles3D.existe("siege_4") else "dessiné")
	print("VEHICULE %s : %s, %d places, %d triangles" % [_nom, modele, v.places, tri])
	_profil(v)
	# --- passagers dessinés
	var corps: Array = []            # [pose, monde, x]
	var recouv: int = 0              # sommets d'un passager à plus de DEDANS dans un autre
	var pire: Dictionary = {}
	var skis_n: int = 0
	var skis_tot: int = 0
	for cle in v._pax_mmi:
		if String(cle).begins_with("g:"):
			var mi0: MultiMeshInstance3D = v._pax_mmi[cle]
			var b0: Transform3D = inv * mi0.global_transform
			for k0 in range(mini(int((v._pax_pre[cle] as Array)[v._pax_n]), 14)):
				skis_n += _skis(mi0.multimesh.mesh, b0 * (v._pax_xf[cle][k0] as Transform3D), cle == "g:skis_pieds")
				skis_tot += 2 if cle == "g:skis_pieds" else 1
			continue
		if not String(cle).begins_with("p:"):
			continue
		var mi: MultiMeshInstance3D = v._pax_mmi[cle]
		var n: int = mini(int((v._pax_pre[cle] as Array)[v._pax_n]), 14)
		var base: Transform3D = inv * mi.global_transform
		var pose: String = String(cle).get_slice(":", 1)
		for k in range(n):
			var x: Transform3D = base * (v._pax_xf[cle][k] as Transform3D)
			var r: Dictionary = _corps(mi.multimesh.mesh, pose, x)
			corps.append([pose, r["monde"], x])
			var rc: Array = _recouvrement(mi.multimesh.mesh, pose, x, _pax_phys["%s:%d" % [cle, k]])
			if int(rc[0]) > 0:
				recouv += int(rc[0])
				print("  RECOUVREMENT %s %s à %s : %d sommets dans un voisin, jusqu'à %.1f cm (%s)" % [_nom, pose, x.origin, rc[0],
						100.0 * float(rc[1]), rc[2]])
			var cabine: bool = v.cabine
			var ok: bool = _conforme(r, pose.begins_with("assis"), cabine)
			# sens : sièges, face à −Z ; cabines, face à ±Z (banquettes face à face)
			var fz: float = (x.basis * Vector3.FORWARD).normalized().dot(Vector3.FORWARD)
			var sens_ok: bool = (fz > 0.95) if not cabine else (absf(fz) > 0.95 or not pose.begins_with("assis"))
			ok = ok and sens_ok
			var cle_p: String = "pax:" + pose
			if not pire.has(cle_p) or not ok:
				pire[cle_p] = [r, ok, sens_ok, 0]
			pire[cle_p][3] = int(pire[cle_p][3]) + 1
			if not ok:
				print("  PASSAGER %s %s à %s : %s, sens %.2f" % [_nom, pose, x.origin, _fmt(r), fz])
			_ok = _ok and ok
	for cle_p in pire:
		var e: Array = pire[cle_p]
		_lignes.append("POSTURE | %s | passagers (%d) | %s | %s | %d | %s%s" % [_nom, e[3], cle_p.trim_prefix("pax:"), _fmt(e[0]),
			recouv, "ok" if e[2] else "À REBOURS", "" if e[1] else "  ← HORS TOLÉRANCE"])
	_lignes.append("POSTURE | %s | skis des passagers | — | — | — | — | %d traversent une pièce sur %d | — | —%s" % [_nom, skis_n, skis_tot,
		"" if skis_n == 0 else "  ← HORS TOLÉRANCE"])
	_ok = _ok and skis_n == 0
	if recouv > 0:
		print("  RECOUVREMENT %s : %d sommets" % [_nom, recouv])
		_ok = false
	# --- le joueur, à chaque place (corps de SkieurJoueur.asseoir, sans ajustement)
	var places_j: Array = []
	if v.famille == "cabine_tph":
		for i in range(5):
			places_j.append([i, false])
	elif v.cabine:
		for av in [false, true]:
			for i in range(v.places_banquette()):
				places_j.append([i, av])
	else:
		for i in range(v.places):
			places_j.append([i, false])
	var pire_j: Dictionary = {}
	var n_j: int = 0
	var ok_j: bool = true
	for pl in places_j:
		var tph: bool = v.famille == "cabine_tph" or v.debout()
		var b: Basis = Basis(Vector3.UP, PI) if pl[1] else Basis.IDENTITY
		var p0: Vector3 = v.place_assise(pl[0], pl[1])
		var x2: Transform3D = Transform3D(b, p0 + (Vector3.ZERO if tph else b * Vector3(0, 0, SkieurJoueur.RECUL_ASSIS)))
		var m: Mesh = _joueur if not tph else SkieurMesh.passager("skis", "casque", SkieurMesh.materiau())
		var pose_j: String = String(v.call("pose_assise")) if not tph and v.has_method("pose_assise") else ("skis" if tph else "assis")
		if not tph and pose_j != "assis":
			m = SkieurMesh.passager_squelette(_squelette(pose_j), "assis", "casque", SkieurMesh.materiau())
		if not tph:
			x2 = x2 * v.xf_assise()            # (comme SkieurJoueur.asseoir : échelle et inclinaison du siège)
		var r2: Dictionary = _corps(m, pose_j, x2)
		if not v.cabine:
			var xs: Transform3D = v.call("skis_assis") if v.has_method("skis_assis") else Transform3D(Basis.IDENTITY, Vector3(0, 0, -SkieurJoueur.RECUL_ASSIS))
			r2["skis"] = _skis(_skis_joueur, x2 * xs, true)
		var ok2: bool = _conforme(r2, not tph, v.cabine)
		n_j += 1
		if pire_j.is_empty() or not ok2:
			pire_j = r2
		if not ok2:
			print("  JOUEUR %s place %s : %s" % [_nom, pl, _fmt(r2)])
		ok_j = ok_j and ok2
	_lignes.append("POSTURE | %s | joueur (%d places) | %s | %s | — | ok%s" % [_nom, n_j, "debout" if v.famille == "cabine_tph" or v.debout() else "assis",
		_fmt(pire_j), "" if ok_j else "  ← HORS TOLÉRANCE"])
	_ok = _ok and ok_j


## Skis (paire aux pieds : un par côté ; tenus : un seul faisceau) qui traversent une pièce du véhicule : rayon d'un bout
## à l'autre de chaque ski, le long de sa plus grande dimension, à mi-épaisseur.
func _skis(m: Mesh, x: Transform3D, paire: bool) -> int:
	var pts: PackedVector3Array = _sommets_corps(m)
	if pts.is_empty():
		return 0
	var groupes: Array = [pts]
	if paire:
		var g0: PackedVector3Array = PackedVector3Array()
		var g1: PackedVector3Array = PackedVector3Array()
		for p in pts:
			if p.x < 0.0:
				g0.append(p)
			else:
				g1.append(p)
		groupes = [g0, g1]
	var n: int = 0
	for g in groupes:
		if (g as PackedVector3Array).is_empty():
			continue
		var bb: AABB = AABB(g[0], Vector3.ZERO)
		for p in g:
			bb = bb.expand(p)
		var c: Vector3 = bb.get_center()
		var sz: Vector3 = bb.size
		var ax: int = 0 if sz.x >= sz.y and sz.x >= sz.z else (1 if sz.y >= sz.z else 2)
		var a: Vector3 = c
		var b: Vector3 = c
		a[ax] = bb.position[ax] + 0.05
		b[ax] = bb.end[ax] - 0.05
		var h: Dictionary = _rayon(x * a, x * b)
		if h.is_empty():
			h = _rayon(x * b, x * a)
		if not h.is_empty():
			n += 1
			print("  SKIS %s : traversent %s en %s (skis de %s à %s)" % [_nom, h["piece"], h["position"], x * a, x * b])
	return n


## Plancher libre de la cabine (où poser des passagers debout) : carte tous les 10 cm, « . » si un rayon vertical de
## 1,80 m à 6 cm au-dessus du plancher ne touche rien, « # » sinon ; plancher : les pieds de la place 0 (TPH : debout).
func _plancher_libre(v: VehiculeRemontee) -> void:
	var y0: float = v.place_assise(0).y
	var ex: float = 3.2 if v.famille == "cabine_tph" else 1.6
	print("  PLANCHER %s (x de %.1f à %.1f en colonnes, z en lignes) :" % [_nom, -1.6, 1.6])
	for iz in range(-int(ex * 10.0), int(ex * 10.0) + 1):
		var l: String = ""
		for ix in range(-16, 17):
			var q: Vector3 = Vector3(ix * 0.1, y0, iz * 0.1)
			l += "." if _rayon(q + Vector3(0, 1.80, 0), q + Vector3(0, 0.06, 0)).is_empty() else "#"
		print("  PL %+.1f %s" % [iz * 0.1, l])


## Profil du siège sous la place 1 (repère du corps qui s'y assoit : origine sous le bassin, avant −Z) : pour z de −0,70 à
## +0,50, hauteur du premier dessus rencontré en descendant de 0,75 m ; puis, à hauteur de buste (y 0,7 à 1,0), distance du
## premier obstacle vers l'arrière depuis z = 0. Pour régler les places d'après la géométrie.
func _profil(v: VehiculeRemontee) -> void:
	if v.cabine or v.famille == "cabine_3s" or v.famille == "cabine_tph":
		_plancher_libre(v)
	if v.famille == "cabine_tph":
		return
	var k: int = mini(1, (v.places_banquette() if v.cabine else v.places) - 1)
	var o: Vector3 = v.place_assise(k) + Vector3(0, 0, SkieurJoueur.RECUL_ASSIS)
	var l: String = ""
	for iz in range(-14, 11):
		var z: float = iz * 0.05
		var h: Dictionary = _rayon(o + Vector3(0, 0.75, z), o + Vector3(0, -0.3, z))
		l += " %+.2f:%s" % [z, "%+.2f" % ((h["position"] as Vector3).y - o.y) if not h.is_empty() else "—"]
	var av: String = ""
	for y in [0.03, 0.12, 0.25, 0.38]:
		var h3: Dictionary = _rayon(o + Vector3(0, y, -0.30), o + Vector3(0, y, -1.6))
		av += " y%.2f:%s" % [y, "%.2f" % ((h3["position"] as Vector3).z - o.z) if not h3.is_empty() else "—"]
	l += " ; devant, depuis 0,30 m (z du premier obstacle) :" + av
	var d: String = ""
	for y in [0.55, 0.70, 0.85, 1.00]:
		var h2: Dictionary = _rayon(o + Vector3(0, y, 0), o + Vector3(0, y, 0.6))
		d += " y%.2f:%s" % [y, "%.2f" % ((h2["position"] as Vector3).z - o.z) if not h2.is_empty() else "—"]
	print("  PROFIL %s place %d (z:dessus, cm près ; bassin à z +0,03, fesses à y 0,45) :%s ; dossier :%s" % [_nom, k, l, d])

