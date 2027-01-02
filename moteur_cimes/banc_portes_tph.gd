## Portes des cabines de téléphérique : fermées, chaque dessin ou texte du flanc est en place ; OUVERTES, rien (ni texte,
## ni pièce, ni morceau de vantail) ne reste dans le passage (retour d'utilisateur du 30/12/2026 : « ouverte, on traverse
## des écritures »). Toutes les livrées des onze stations, avec et sans modèles 3D. Sortie 1 au premier défaut.
##   godot --headless --path moteur -s cimes/banc_portes_tph.gd -- [--sans-modeles] [--seule=TEXTE]
extends SceneTree

## [nom, livrée, réglages du véhicule] ; livrées de outils/complements/*.json (« cabines ») au 30/12/2026.
const CABINES: Array = [
	["Grande Motte", "", {"inscription_tph": true}],
	["Fornet", "", {"inscription_tph": true, "style_tph": "fornet"}],
	["sans livrée", "", {}],
	["sans livrée, un porteur", "", {"porteur_unique": true}],
	["Plomb du Cantal", "#8f979b#4a5157#a3aaae/lames", {"porteur_unique": true}],
	["Cime Caron", "#c71a1f#404247#404247", {}],
	["Saulire", "#141417#ededf0#141417", {}],
	["Preyerand", "#e66114#404247#404247", {}],
	["Aiguille Rouge (Les Arcs)", "#cc1a1f#ededf0#9ea3a8/arcs70", {}],
	["Aiguille Rouge, Bellevue, Champéry", "#cc1a1f#ededf0#9ea3a8", {}],
	["Marmottes 3", "#f1f2f3#e4e6e8#f1f2f3#8d9296/bulle_haute", {}],
	["Vanoise Express", "", {"deux_etages": true}],
	["Sancy 2", "#8f1420#e8e6e0#b4b7ba/courte", {"porteur_unique": true, "mono_altitudes": [1325, 1780]}],
	["Sancy 2, autre voie", "#8f1420#e8e6e0#b4b7ba/courte", {"porteur_unique": true, "mono_altitudes": [1325, 1780], "cote_tph": -1.0}],
	["Sancy 1", "#f2b705#17181a#f2b705/rivetee", {"porteur_unique": true, "mono_altitudes": [1325, 1780]}],
	["Sancy 1, autre voie", "#f2b705#17181a#f2b705/rivetee", {"porteur_unique": true, "mono_altitudes": [1325, 1780], "cote_tph": -1.0}],
	["Skyway", "#d9dbde#2b2d31#d9dbde/ronde", {}],
	["Brévent", "#cccfd1#cc1f1a#9ea3a8", {}],
	["Aiguille du Midi", "#1b1c20#c8181c#1b1c20/trapeze", {"porteur_unique": true, "style_chariot": "gris", "midi_altitudes": ["2317 m", "3842 m"]}],
	["Plan de l'Aiguille", "#1b1c20#c8181c#1b1c20/trapeze", {"porteur_unique": true, "style_chariot": "rouge", "midi_altitudes": ["1030 m", "3842 m"]}],
	["Panoramic", "#26272b#b8161a#26272b/bas", {}],
	["Zermatt", "#5c8fc2#1f385c#5c8fc2", {}],
]
var _defauts: int = 0


func _initialize() -> void:
	Modeles3D.sans_modeles = "--sans-modeles" in OS.get_cmdline_user_args()
	var seule: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seule="):
			seule = a.trim_prefix("--seule=")
	_passer(seule)


func _passer(seule: String) -> void:
	await process_frame
	for c in CABINES:
		if seule != "" and not String(c[0]).contains(seule):
			continue
		var v: VehiculeRemontee = VehiculeRemontee.new()
		v.famille = "cabine_tph"
		v.teinte = c[1]
		v.inscription_tph = false
		for k in (c[2] as Dictionary):
			if k == "midi_altitudes":
				v.midi_altitudes = PackedStringArray(c[2][k])
			else:
				v.set(k, c[2][k])
		get_root().add_child(v)
		await process_frame
		_controler(String(c[0]), v)
		v.queue_free()
		await process_frame
	print("PORTES_TPH : %d défaut(s)" % _defauts)
	quit(1 if _defauts > 0 else 0)


func _tris(n: Node, inv: Transform3D, out: Array) -> void:
	if n is Node3D and not (n as Node3D).visible:
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi: MeshInstance3D = n
		var x: Transform3D = inv * mi.global_transform
		for s in range(mi.mesh.get_surface_count()):
			var a: Array = mi.mesh.surface_get_arrays(s)
			var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var id: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(p.size()))
			var m: Material = mi.get_active_material(s)
			var q: PackedVector3Array = PackedVector3Array()
			q.resize(id.size())
			for k in range(id.size()):
				q[k] = x * p[id[k]]
			out.append([q, m.resource_name if m != null else "?", String(mi.name)])
	for e in n.get_children():
		_tris(e, inv, out)


## Un triangle touche-t-il la boîte ? (découpe par les six plans)
static func _touche(b: AABB, p: Vector3, q: Vector3, r: Vector3) -> bool:
	var poly: PackedVector3Array = PackedVector3Array([p, q, r])
	for ax in range(3):
		for sg in [-1.0, 1.0]:
			var lim: float = b.end[ax] if sg > 0.0 else -b.position[ax]
			var out: PackedVector3Array = PackedVector3Array()
			for i in range(poly.size()):
				var u: Vector3 = poly[i]
				var w: Vector3 = poly[(i + 1) % poly.size()]
				var du: float = lim - sg * u[ax]
				var dw: float = lim - sg * w[ax]
				if du >= 0.0:
					out.append(u)
				if (du >= 0.0) != (dw >= 0.0):
					out.append(u.lerp(w, du / (du - dw)))
			poly = out
			if poly.is_empty():
				return false
	return true


func _controler(nom: String, v: VehiculeRemontee) -> void:
	var portes: Array = v.get("_portes")
	var inv: Transform3D = v.global_transform.affine_inverse()
	v.portes(0.0)
	var baies: Dictionary = {}
	for p in portes:
		var l: Array = []
		_tris(p[0], inv, l)
		var b: AABB = AABB()
		var deb: bool = true
		for t in l:
			for q in (t[0] as PackedVector3Array):
				b = AABB(q, Vector3.ZERO) if deb else b.expand(q)
				deb = false
		if deb:
			continue
		# (deux étages : une baie par niveau, clé ±1 en bas, ±2 en haut)
		var c: float = signf(b.get_center().x) * (1.0 + CabineDeuxEtages.niveau_de(b.position.y + 0.3) if v._a_deux_etages() else 1.0)
		baies[c] = (baies[c] as AABB).merge(b) if baies.has(c) else b
	v.portes(1.0)
	var tout: Array = []
	_tris(v, inv, tout)
	var n: int = 0
	for t in tout:
		n += (t[0] as PackedVector3Array).size() / 3
	for cle_b in baies:
		var b: AABB = baies[cle_b]
		var c: float = signf(cle_b)
		var xm: float = absf(b.position.x if c < 0.0 else b.end.x)
		# (plancher : celui de formes_collision ; à 1,85 m : les barres du plafond sont plus haut)
		var yp: float = CabineDeuxEtages.y_plancher(int(absf(cle_b)) - 1) if v._a_deux_etages() else -v.h_susp_tph() - 0.08 - 2.58
		var y0: float = maxf(yp + 0.24, b.position.y + 0.06)      # (au-dessus de la barre de seuil)
		# passage libre : demi-largeur la plus grande où rien ne touche, au milieu de la baie
		var demi: float = b.size.z * 0.5
		var intrus: Dictionary = {}
		for t in tout:
			var q: PackedVector3Array = t[0]
			for k in range(0, q.size(), 3):
				var u: float = demi
				while u > 0.0 and _touche(AABB(Vector3(minf(c * (xm - 0.50), c * (xm + 0.12)), y0, b.get_center().z - u),
						Vector3(0.62, minf(yp + 1.85, b.end.y - 0.06) - y0, 2.0 * u)), q[k], q[k + 1], q[k + 2]):
					u -= 0.02
				if u < demi:
					demi = maxf(u, 0.0)
					var cle: String = "%s (%s)" % [t[1], t[2]]
					intrus[cle] = [snappedf(2.0 * demi, 0.01), ((q[k] + q[k + 1] + q[k + 2]) / 3.0 - Vector3(0, yp, 0)).snappedf(0.01)]
		# (vantaux du modèle 3D de l'Aiguille du Midi : bien plus larges que la baie, 1,63 m libres)
		var mauvais: bool = 2.0 * demi < minf(0.72 * b.size.z, 1.5)
		print("%s %s, face %s : baie %.2f m de large, libre %.2f ; seuil %.0f cm, haut %.2f m%s" % ["DEFAUT" if mauvais else "ok    ", nom, "x+" if c > 0.0 else "x−",
			b.size.z, 2.0 * demi, 100.0 * maxf(b.position.y - yp, 0.0), b.end.y - yp, " ; gêne : " + str(intrus) if mauvais else ""])
		if mauvais:
			_defauts += 1
	print("       %s : %d triangles, %d surfaces" % [nom, n, tout.size()])
