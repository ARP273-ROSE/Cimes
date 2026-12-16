## Banc des mécanismes (chantier « mécanismes réels », étape 0, 16/12/2026), sans écran : pour chaque famille de
## véhicule, dessinée et d'après modèle 3D (s'il est là), balaie chaque commande t = 0 → 1 → 0 (pince, portes,
## garde-corps, bulle) en 60 pas et vérifie :
##   continuité : aucune pièce ne saute de plus de 2 cm d'un pas à l'autre (centre de sa boîte) ;
##   retour exact : revenue à t = 0, chaque pièce reprend sa place d'origine (< 0,1 mm) ;
##   triangles du véhicule (relevés).
## Dameuse articulée (si son modèle est là) : lame, fraise, ailes, volets, portes balayés de même ; vérins emmanchés
## (longueur entre 0,55 et 1,6 fois celle de repos) ; crampons sur leur trajet (écart au trajet < 1 mm).
##   godot --headless --path moteur -s cimes/banc_mecanismes.gd [-- --familles=a,b] [--sans-modeles]
## Code de sortie 1 au premier écart.
extends SceneTree

const FAMILLES: Array = ["cabine_omega4", "cabine_diamond", "cabine_sigma_diamond", "cabine_ancienne", "siege_leitner_4",
	"siege_doppelmayr_e98", "siege_poma_ocr6"]
const COMMANDES: Array = ["pince", "portes", "gc", "bulle"]
const N_PAS: int = 60
const SAUT_MAX: float = 0.02

var _ok: bool = true
var _f: int = 0
var _file: Array = []                      # [famille, sans_modeles]
var _veh: VehiculeRemontee = null
var _racine: Node3D = null


func _initialize() -> void:
	var fam: Array = FAMILLES
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--familles="):
			fam = Array(a.trim_prefix("--familles=").split(","))
	# (les véhicules d'un type sont fabriqués une fois puis copiés : dessinés ou d'après modèle, un passage par processus)
	var dessin: bool = "--sans-modeles" in OS.get_cmdline_user_args()
	for f in fam:
		_file.append([f, dessin])
	_racine = Node3D.new()
	get_root().add_child(_racine)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _tick() -> void:
	_f += 1
	if _veh == null:
		if _file.is_empty():
			_dameuse()
			print("BANC_MECANISMES " + ("OK" if _ok else "ECHEC"))
			quit(0 if _ok else 1)
			return
		var q: Array = _file.pop_front()
		Modeles3D.sans_modeles = bool(q[1])
		_veh = VehiculeRemontee.new()
		_veh.famille = q[0]
		_veh.cabine = String(q[0]).begins_with("cabine")
		if not _veh.cabine:
			_veh.places = 4
		if _veh.famille == "siege_doppelmayr_e98" or _veh.famille == "siege_poma_ocr6":
			_veh.places = 6
		_veh.set_meta("banc", "%s %s" % [q[0], "dessinée" if q[1] else "modèle"])
		_racine.add_child(_veh)
		_f = 0
		return
	if _f < 40:
		return
	_mesurer(_veh)
	_veh.queue_free()
	_veh = null


## Boîtes (centres) de toutes les pièces dessinées du véhicule, dans son repère.
func _centres(n: Node3D) -> Dictionary:
	var r: Dictionary = {}
	var inv: Transform3D = n.global_transform.affine_inverse()
	var pile: Array = [n]
	while not pile.is_empty():
		var c: Node = pile.pop_back()
		pile.append_array(c.get_children())
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null and (c as MeshInstance3D).is_visible_in_tree():
			var mi: MeshInstance3D = c
			r[mi.get_instance_id()] = inv * (mi.global_transform * mi.get_aabb().get_center())
	return r


func _ecart_max(a: Dictionary, b: Dictionary) -> float:
	var m: float = 0.0
	for k in a:
		if b.has(k):
			m = maxf(m, (a[k] as Vector3).distance_to(b[k]))
	return m


func _mesurer(v: VehiculeRemontee) -> void:
	var nom: String = v.get_meta("banc")
	var tri: int = 0
	for mi in v.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m != null and (mi as MeshInstance3D).is_visible_in_tree():
			tri += m.get_faces().size() / 3
	print("VEHICULE %s : %d triangles" % [nom, tri])
	for cmd in COMMANDES:
		var app: Callable = _commande(v, cmd)
		app.call(0.0)
		var c0: Dictionary = _centres(v)
		var prec: Dictionary = c0
		var saut: float = 0.0
		var course: float = 0.0
		for i in range(1, 2 * N_PAS + 1):
			var t: float = float(i) / N_PAS if i <= N_PAS else float(2 * N_PAS - i) / N_PAS
			app.call(t)
			var c: Dictionary = _centres(v)
			saut = maxf(saut, _ecart_max(prec, c))
			course = maxf(course, _ecart_max(c0, c))
			prec = c
		var retour: float = _ecart_max(c0, prec)
		_verif("%s, %s : continu, retour exact" % [nom, cmd], saut <= SAUT_MAX and retour < 1e-4,
			"saut max %.4f m, retour %.6f m, course %.3f m" % [saut, retour, course])


func _commande(v: VehiculeRemontee, cmd: String) -> Callable:
	match cmd:
		"pince":
			return v.ouvrir_pince
		"portes":
			return v.portes
		"gc":
			return v.garde_corps
	return v.bulle


## Dameuse articulée : commandes balayées, vérins emmanchés, crampons sur le trajet.
func _dameuse() -> void:
	Modeles3D.sans_modeles = false
	Dameuses.modele()
	if not DameuseArticulee.disponible():
		print("DAMEUSE articulée absente (modèle hors dépôt) : non testée")
		return
	var r := Node3D.new()
	_racine.add_child(r)
	var mi := MeshInstance3D.new()
	r.add_child(mi)
	var art: Dictionary = DameuseArticulee.construire(r, mi)
	print("DAMEUSE articulée : %d pièces, %d triangles (crampons comptés)" % [(art["n"] as Dictionary).size(), DameuseArticulee.triangles(art)])
	var base: Dictionary = {"lame_h": 1.0, "fraise_h": 1.0, "porte": 0.0, "dt": 0.0}
	DameuseArticulee.animer(art, base)
	var c0: Dictionary = _centres(r)
	var allong: Array = [INF, -INF]
	for cle in ["lame_h", "fraise_h", "porte", "lacet", "lame_devers", "fraise_devers", "lame_sol", "fraise_sol"]:
		var et: Dictionary = base.duplicate()
		var bornes: Array = {"lame_h": [1.0, 0.0], "fraise_h": [1.0, 0.0], "porte": [0.0, 1.0], "lacet": [0.0, 0.6],
			"lame_devers": [0.0, 0.2], "fraise_devers": [0.0, 0.2], "lame_sol": [0.0, 0.4], "fraise_sol": [0.0, 0.4]}[cle]
		if cle.ends_with("devers") or cle.ends_with("sol") or cle == "lacet":
			et["lame_h"] = 0.0
			et["fraise_h"] = 0.0
		var prec: Dictionary = {}
		var saut: float = 0.0
		for i in range(0, 2 * N_PAS + 1):
			var t: float = float(i) / N_PAS if i <= N_PAS else float(2 * N_PAS - i) / N_PAS
			et[cle] = lerpf(bornes[0], bornes[1], t)
			DameuseArticulee.animer(art, et)
			var c: Dictionary = _centres(r)
			if not prec.is_empty():
				saut = maxf(saut, _ecart_max(prec, c))
			prec = c
			var al: Array = _verins(art)
			allong[0] = minf(allong[0], al[0])
			allong[1] = maxf(allong[1], al[1])
		DameuseArticulee.animer(art, base)
		var retour: float = _ecart_max(c0, _centres(r))
		_verif("dameuse, %s : continu, retour exact" % cle, saut <= 0.05 and retour < 1e-3, "saut max %.4f m, retour %.6f m" % [saut, retour])
	_verif("dameuse : vérins emmanchés (longueur / repos dans [0,55 ; 1,6])", allong[0] >= 0.55 and allong[1] <= 1.6,
		"%.3f … %.3f" % [allong[0], allong[1]])
	# crampons : sur le trajet, à la vitesse vraie (pas apparent plafonné au-delà de 0,4 pas par image)
	var ch: Dictionary = art["crampon_g"]
	var pas: float = ch["pas"]
	var et2: Dictionary = base.duplicate()
	var av: float = 0.0
	var ecart: float = 0.0
	var vis0: float = float(art["vis"][0])
	for i in range(120):
		av += 0.05
		et2["av_g"] = av
		et2["av_d"] = av
		et2["dt"] = 1.0 / 60.0
		DameuseArticulee.animer(art, et2)
		var xf: Transform3D = (ch["xf"] as Array)[i % 33]     # (sans écran, le MultiMesh ne garde rien)
		var dmin: float = INF
		var pts: PackedVector2Array = ch["pts"]
		for k in range(pts.size()):
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[(k + 1) % pts.size()]
			var q := Vector2(xf.origin.y, xf.origin.z)
			var tt: float = clampf((q - a).dot(b - a) / maxf((b - a).length_squared(), 1e-9), 0.0, 1.0)
			dmin = minf(dmin, q.distance_to(a.lerp(b, tt)))
		ecart = maxf(ecart, dmin)
	var suivi: float = float(art["vis"][0]) - vis0
	_verif("dameuse : crampons sur leur trajet, avance vraie à 3 m/s (0,05 m par image)", ecart < 0.001 and absf(suivi - av) < 1e-3,
		"écart au trajet %.5f m, avance %.3f m pour %.3f m" % [ecart, suivi, av])
	# au-delà de la limite : pas apparent plafonné, flou
	var vis1: float = float(art["vis"][0])
	et2["av_g"] = av + 0.25
	et2["av_d"] = av + 0.25
	DameuseArticulee.animer(art, et2)
	_verif("dameuse : 0,25 m en une image (54 km/h à 60 i/s) : pas apparent plafonné, crampons flous",
		float(art["vis"][0]) - vis1 <= 0.4 * pas + 1e-6 and float(art["flou"]) > 0.99,
		"pas apparent %.3f m (pas %.3f), flou %.2f" % [float(art["vis"][0]) - vis1, pas, float(art["flou"])])


## [min, max] du rapport longueur / longueur de repos des vérins.
func _verins(art: Dictionary) -> Array:
	var r: Array = [INF, -INF]
	var n: Dictionary = art["n"]
	for k in art["verins"]:
		var ex: Dictionary = art["ex"][k]
		var vise: String = String(ex.get("vise", "")).validate_node_name()
		if not n.has(vise):
			continue
		var a: Vector3 = DameuseArticulee._dans_modele(art, n[k]).origin
		var b: Vector3 = DameuseArticulee._dans_modele(art, n[vise]).origin
		var q: Array = ex["queue"]
		var l0: float = Vector3(float(q[0]), float(q[1]), float(q[2])).length()
		if l0 > 0.05:
			r[0] = minf(r[0], a.distance_to(b) / l0)
			r[1] = maxf(r[1], a.distance_to(b) / l0)
	return r
