## Banc des mécanismes (chantier « mécanismes réels », étape 0, 16/12/2026), sans écran : pour chaque famille de
## véhicule, dessinée et d'après modèle 3D (s'il est là), balaie chaque commande t = 0 → 1 → 0 (pince, portes,
## garde-corps, bulle) en N_PAS pas (90) et vérifie :
##   continuité : aucune pièce ne saute de plus de 2 cm d'un pas à l'autre (centre de sa boîte) ;
##   retour exact : revenue à t = 0, chaque pièce reprend sa place d'origine (< 0,1 mm) ;
##   triangles du véhicule (relevés).
## Dameuse articulée (si son modèle est là) : lame, fraise, ailes, volets, portes balayés de même ; vérins emmanchés
## (longueur entre 0,55 et 1,6 fois celle de repos) ; crampons sur leur trajet (écart au trajet < 1 mm).
## Garde-corps des sièges (dessiné ou du modèle), passagers à toutes les places : du baissé au relevé par pas de 5°,
## écart le plus court des sommets du garde-corps à ceux des passagers (> 1 cm) et du siège (> 5 mm, hors 0,12 m
## autour de l'axe et hors position baissée, où il repose sur le siège). Famille « F:MODELE » : siège du modèle MODELE
## (siege_fixe_3:siege_goutte_3), ou caisse du modèle MODELE (cabine_ancienne:telecabine_oeuf).
## Famille « F|TEINTE » : véhicule de teinte TEINTE (cabine_tph|…/trapeze : cabine de l'Aiguille du Midi, du modèle s'il est là).
## Portes coulissantes d'une caisse du modèle : une fois déboîtés, vantaux à plus de 5 mm de la caisse (sommets).
##   godot --headless --path moteur -s cimes/banc_mecanismes.gd [-- --familles=a,b] [--sans-modeles]
## Code de sortie 1 au premier écart.
extends SceneTree

const FAMILLES: Array = ["cabine_omega4", "cabine_diamond", "cabine_sigma_diamond", "cabine_ancienne", "siege_leitner_4",
	"siege_doppelmayr_e98", "siege_poma_ocr6", "siege_fixe_3:siege_goutte_3", "siege_fixe_2:siege_goutte_2", "siege_fixe_2:siege_fixe_2_cintre", "siege_fixe_4:siege_fixe_4b", "cabine_ancienne:telecabine_oeuf",
	"cabine_tph|#1b1c20#c8181c#1b1c20/trapeze"]
const COMMANDES: Array = ["pince", "portes", "gc", "bulle"]
## (90 pas : 60 avant le 18/12/2026 ; les vantaux de 0,90 m de course du Midi coulissent de 2,8 cm au pas le plus
## rapide de la loi CommandesGare.coulisse en 60 pas, 1,9 cm en 90 — saut de pas, pas d'à-coup)
const N_PAS: int = 90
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
		_veh.famille = String(q[0]).get_slice(":", 0).get_slice("|", 0)
		if "|" in String(q[0]):
			_veh.teinte = String(q[0]).get_slice("|", 1)
		var mod: String = String(q[0]).get_slice(":", 1) if ":" in String(q[0]) else ""
		if _veh.famille.begins_with("cabine"):
			_veh.modele_cabine = mod
		else:
			_veh.modele_siege = mod
		_veh.cabine = String(q[0]).begins_with("cabine")
		if not _veh.cabine:
			_veh.places = 4
		if _veh.famille.begins_with("siege_fixe_"):
			_veh.places = int(_veh.famille.trim_prefix("siege_fixe_"))
		if _veh.famille == "siege_doppelmayr_e98" or _veh.famille == "siege_poma_ocr6":
			_veh.places = 6
		elif not _veh.cabine and VehiculeRemontee.DESCRIPTIONS.has(_veh.famille) and not _veh.famille.begins_with("siege_fixe_"):
			_veh.places = int((VehiculeRemontee.DESCRIPTIONS[_veh.famille] as Array)[1])     # (e98_8, bartholet_6…)
		if mod == "telecabine_oeuf":
			_veh.places = 4                       # (l'œuf : 4 places au plus, LigneRemontee)
		_veh.set_meta("banc", "%s %s" % [q[0], "dessinée" if q[1] else "modèle"])
		_racine.add_child(_veh)
		_f = 0
		return
	if _f == 5 and not _veh.cabine:
		_veh.poser_passagers(_veh.places, 7)     # (posés quelques images avant la mesure : leurs places se calent ensuite)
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
		# (grande course, coques de l'œuf : 2 m en N_PAS pas ; un saut, c'est plus de 2,5 fois le pas moyen)
		_verif("%s, %s : continu, retour exact" % [nom, cmd], saut <= maxf(SAUT_MAX, 2.5 * course / N_PAS) and retour < 1e-4,
			"saut max %.4f m, retour %.6f m, course %.3f m" % [saut, retour, course])
	if not v.cabine and v._gc != null:
		_traversee_gc(v, nom)
	if v.cabine and (not v.modele_cabine.is_empty() or VehiculeRemontee.caisse_midi_modele(v.teinte)):
		_traversee_portes(v, nom)


## Vantaux du modèle (nœuds de VehiculeRemontee._portes) contre le reste de la caisse, du déboîtement à l'ouverture.
func _traversee_portes(v: VehiculeRemontee, nom: String) -> void:
	if v._portes.is_empty():
		return
	var vantaux: Array = v._portes.map(func(e: Array) -> Node: return e[0])
	var mobiles: int = 0
	for e in v._portes:
		if (e[2] as Vector3).length() > 0.0 or (e[0] as Node).has_meta("oeuf_sz"):     # (œuf : coques pivotantes)
			mobiles += 1
	# (caisse fusionnée dans le véhicule : tout le véhicule sauf vantaux, commandes et passagers)
	var fixe: PackedVector3Array = PackedVector3Array()
	var fixe_nrm: PackedVector3Array = PackedVector3Array()
	_sommets(v, v, vantaux + v._commandes + v.find_children("Passagers", "Node3D", true, false), fixe, fixe_nrm, true)
	var pire_in: int = 0
	var pire: float = 1.0
	var ligne: String = ""
	var n_v: int = 0
	for i in range(0, 21):
		var t: float = CommandesGare.T_DEBOITE + (1.0 - CommandesGare.T_DEBOITE) * i / 20.0
		v.portes(t)
		var pts: PackedVector3Array = PackedVector3Array()
		for n in vantaux:
			_sommets(v, n, [], pts)
		n_v = pts.size()
		var r: Array = _dedans(pts, fixe, fixe_nrm) if not pts.is_empty() else [1.0, 0]
		var e: float = r[0]
		pire = minf(pire, e)
		pire_in = maxi(pire_in, r[1])
		if i % 5 == 0:
			ligne += " t=%.2f:%.3f(%d)" % [t, e, r[1]]
	v.portes(0.0)
	print("PORTES %s (%d vantaux mobiles, %d sommets, caisse %d) : écart vantaux-caisse (sommets dedans)%s" % [nom, mobiles, n_v, fixe.size(), ligne])
	# (vantaux taillés dans la coque : leurs bords restent au ras des bords de la découpe ; on compte les sommets entrés)
	_verif("%s, portes : vantaux mobiles, caisse non traversée" % nom, mobiles > 0 and pire_in == 0 and not fixe.is_empty() and n_v > 0,
		"%d vantaux mobiles, écart %.3f m, sommets dans la caisse : %d au pire" % [mobiles, pire, pire_in])


## Sommets (dédoublonnés au mm) des maillages visibles sous `n`, dans le repère de `v` ; `sauf` : branches écartées.
func _sommets(v: Node3D, n: Node, sauf: Array, dst: PackedVector3Array, nrm: PackedVector3Array = PackedVector3Array(),
		avec_normales: bool = false) -> void:
	var inv: Transform3D = v.global_transform.affine_inverse()
	var pile: Array = [n]
	while not pile.is_empty():
		var c: Node = pile.pop_back()
		if c in sauf:
			continue
		pile.append_array(c.get_children())
		var xfs: Array = []
		var m: Mesh = null
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null and (c as Node3D).is_visible_in_tree():
			m = (c as MeshInstance3D).mesh
			xfs.append(Transform3D.IDENTITY)
		elif c is MultiMeshInstance3D and (c as MultiMeshInstance3D).multimesh != null:
			var mm: MultiMesh = (c as MultiMeshInstance3D).multimesh
			m = mm.mesh
			for k in range(mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count):
				xfs.append(mm.get_instance_transform(k))
		if m == null:
			continue
		var base: Transform3D = inv * (c as Node3D).global_transform
		var vus: Dictionary = {}
		# (sommets des surfaces ; à défaut, ceux des triangles : maillages importés sans tableaux lisibles sans écran)
		var src: PackedVector3Array = PackedVector3Array()
		var sn: PackedVector3Array = PackedVector3Array()
		for s in range(m.get_surface_count()):
			var ar: Array = m.surface_get_arrays(s)
			src.append_array(ar[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			if avec_normales:
				var nn: Variant = ar[Mesh.ARRAY_NORMAL]
				sn.append_array(nn if nn != null and (nn as PackedVector3Array).size() == (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() \
					else PackedVector3Array(range((ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()).map(func(_i: int) -> Vector3: return Vector3.ZERO)))
		if src.is_empty():
			src = m.get_faces()
			sn.clear()
		for i in range(src.size()):
			var p: Vector3 = src[i]
			var cle: Vector3i = Vector3i((p * 1000.0).round())
			if vus.has(cle):
				continue
			vus[cle] = true
			for x in xfs:
				dst.append(base * ((x as Transform3D) * p))
				if avec_normales:
					nrm.append(((base.basis * (x as Transform3D).basis) * (sn[i] if i < sn.size() else Vector3.ZERO)).normalized())


const CASE: float = 0.05


func _grille(pts: PackedVector3Array) -> Dictionary:
	var g: Dictionary = {}
	for p in pts:
		var k: Vector3i = Vector3i((p / CASE).floor())
		var l: PackedVector3Array = g.get(k, PackedVector3Array())
		l.append(p)
		g[k] = l                                   # (tableau compact : copié à la lecture, remis en place)
	return g


## Écart le plus court de `pts` aux points de la grille (au-delà d'une case : 1 m, rien de proche).
func _ecart(pts: PackedVector3Array, g: Dictionary) -> float:
	var m2: float = 1.0
	for p in pts:
		var k: Vector3i = Vector3i((p / CASE).floor())
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					var l: Variant = g.get(k + Vector3i(dx, dy, dz))
					if l == null:
						continue
					for q in (l as PackedVector3Array):
						m2 = minf(m2, p.distance_squared_to(q))
	return sqrt(m2)


## Sommets de `pts` DANS une surface (passagers, caisse) : plus proche sommet de la surface à moins de 3 cm, de l'autre
## côté de sa normale de plus d'1 cm (surface fermée, normales vers l'extérieur ; au-delà de 3 cm, le sommet le plus proche peut être
## sur une autre face d'une petite pièce) ; et l'écart le plus court (8 cm au plus). [écart, nombre dedans]
func _dedans(pts: PackedVector3Array, pos: PackedVector3Array, nrm: PackedVector3Array) -> Array:
	var g: Dictionary = {}
	for i in range(pos.size()):
		var k: Vector3i = Vector3i((pos[i] / 0.08).floor())
		var l: PackedInt32Array = g.get(k, PackedInt32Array())
		l.append(i)
		g[k] = l
	var m2: float = 1.0
	var n_in: int = 0
	for p in pts:
		var k: Vector3i = Vector3i((p / 0.08).floor())
		var best: float = 0.0064
		var bi: int = -1
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					var l: Variant = g.get(k + Vector3i(dx, dy, dz))
					if l == null:
						continue
					for i in (l as PackedInt32Array):
						var d2: float = p.distance_squared_to(pos[i])
						if d2 < best:
							best = d2
							bi = i
		if bi >= 0:
			m2 = minf(m2, best)
			if best < 0.0009 and nrm[bi] != Vector3.ZERO and (p - pos[bi]).dot(nrm[bi]) < -0.01:
				if n_in < 3:
					print("  DEDANS %s (pièce fixe : %s, normale %s)" % [p, pos[bi], nrm[bi]])
				n_in += 1
	return [sqrt(m2), n_in]


## Sommets et normales des passagers dessinés, repère du véhicule : places tenues par le véhicule (_pax_xf), pas lues
## dans les MultiMesh (sans écran, leurs transformées ne se relisent pas).
func _passagers(v: VehiculeRemontee, dst: PackedVector3Array, nrm: PackedVector3Array) -> void:
	var inv: Transform3D = v.global_transform.affine_inverse()
	for cle in v._pax_mmi:
		var mi: MultiMeshInstance3D = v._pax_mmi[cle]
		var m: Mesh = mi.multimesh.mesh
		var n: int = int((v._pax_pre[cle] as Array)[v._pax_n])
		var base: Transform3D = inv * mi.global_transform
		var vus: Dictionary = {}
		for s in range(m.get_surface_count()):
			var ar: Array = m.surface_get_arrays(s)
			var pv: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var pn: Variant = ar[Mesh.ARRAY_NORMAL]
			for i in range(pv.size()):
				var cle2: Vector3i = Vector3i((pv[i] * 1000.0).round())
				if vus.has(cle2):
					continue
				vus[cle2] = true
				for k in range(mini(n, (v._pax_xf[cle] as Array).size())):
					var x: Transform3D = base * (v._pax_xf[cle][k] as Transform3D)
					dst.append(x * pv[i])
					nrm.append((x.basis * ((pn as PackedVector3Array)[i] if pn != null and i < (pn as PackedVector3Array).size() else Vector3.ZERO)).normalized())


func _traversee_gc(v: VehiculeRemontee, nom: String) -> void:
	v.poser_passagers(v.places, 7)
	# (les pièces fixes du siège sont fusionnées dans le véhicule : tout le véhicule sauf garde-corps et passagers)
	var pax_n: Array = v.find_children("Passagers", "Node3D", true, false)
	var pax: PackedVector3Array = PackedVector3Array()
	var pax_nrm: PackedVector3Array = PackedVector3Array()
	_passagers(v, pax, pax_nrm)
	var sg: PackedVector3Array = PackedVector3Array()
	_sommets(v, v, [v._gc] + pax_n, sg)
	v.garde_corps(1.0)
	var axe: Vector3 = v.global_transform.affine_inverse() * v._gc.global_position
	var sg2: PackedVector3Array = PackedVector3Array()
	for p in sg:
		if Vector2(p.y - axe.y, p.z - axe.z).length() > 0.12:
			sg2.append(p)
	var g_sg: Dictionary = _grille(sg2)
	var releve: float = rad_to_deg(v._gc_releve)
	var pire_pax: float = 1.0
	var pire_sg: float = 1.0
	var ligne: String = ""
	var deg: float = 0.0
	var gc_n: int = 0
	var pire_in: int = 0
	while deg <= releve + 0.01:
		v.garde_corps(1.0 - deg / releve)
		var gc: PackedVector3Array = PackedVector3Array()
		_sommets(v, v._gc, [], gc)
		gc_n = gc.size()
		var r_pax: Array = _dedans(gc, pax, pax_nrm)
		var e_pax: float = r_pax[0]
		pire_in = maxi(pire_in, r_pax[1])
		var e_sg: float = _ecart(gc, g_sg) if deg > 0.0 else 1.0
		pire_pax = minf(pire_pax, e_pax)
		pire_sg = minf(pire_sg, e_sg)
		ligne += " %d°:%.3f(%d)/%.3f" % [int(deg), e_pax, r_pax[1], e_sg]
		deg += 5.0
	print("GC %s (garde-corps %d sommets, passagers %d, siège %d ; écart passagers (sommets dedans)/siège par angle de relevage, m ; 1,000 : rien à moins de 5 à 8 cm) :%s" % [nom, gc_n, pax.size(), sg2.size(), ligne])
	_verif("%s, garde-corps : ni passagers ni siège traversés (relevé %.0f°)" % [nom, releve],
		# (barre relevée posée contre le dossier : 3 mm admis)
		pire_in == 0 and pire_pax > 0.01 and pire_sg > 0.003 and not pax.is_empty() and not sg2.is_empty() and gc_n > 0,
		"écart passagers %.3f m (sommets dedans : %d au pire), siège %.3f m" % [pire_pax, pire_in, pire_sg])
	v.garde_corps(1.0)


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
