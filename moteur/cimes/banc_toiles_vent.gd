## Toiles au vent (retour d'essai du 30/12/2026) : tout ce qui est tendu entre deux piquets (banderoles, ruban à chevrons,
## filet et banderole de piste fermée, banderole « FERMÉ » d'une remontée) se gonfle et ondule ; piquets, disques, plaques et
## triangles ne bougent pas. Sans station. Contrôles : toiles tenues aux piquets, souples entre eux, matières rigides fixes.
## Avec écran et `--sorties=dossier` : deux images à une demi-seconde d'écart par vent nul, 3, 8 et 18 m/s, et la part de
## l'image qui a changé (rien par vent nul).
##   godot --headless --path moteur -s res://cimes/banc_toiles_vent.gd
extends SceneTree

const Ambiance: GDScript = preload("res://scripts/ambiance_pistes.gd")
const ToileVent: GDScript = preload("res://scripts/toile_vent.gd")
const Banderole: GDScript = preload("res://scripts/banderole_fermee.gd")
const Atlas: GDScript = preload("res://scripts/panneaux_atlas.gd")


class SolPlat extends RefCounted:
	func _sol(_p: Vector2) -> float:
		return 0.0


var _ok: bool = true
var _sorties: String = ""


func _verif(nom: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ÉCHEC]", nom, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _initialize() -> void:
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--sorties="):
			_sorties = a.trim_prefix("--sorties=")
	_courir()


## Souplesse des sommets d'un maillage : [la plus grande, la plus grande à moins de 2 cm d'un piquet].
func _souplesse(mi: MeshInstance3D, piquets: Array) -> Array:
	var arr: Array = mi.mesh.surface_get_arrays(0)
	var r: Array = [0.0, 0.0]
	if arr.size() < Mesh.ARRAY_MAX or arr[Mesh.ARRAY_TEX_UV2] == null:
		return r
	for i in range((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()):
		var p: Vector3 = mi.global_transform * (arr[Mesh.ARRAY_VERTEX][i] as Vector3)
		var w: float = absf(arr[Mesh.ARRAY_TEX_UV2][i].x)
		r[0] = maxf(r[0], w)
		for q in piquets:
			if Vector2(p.x - q.x, p.z - q.z).length() < 0.045:
				r[1] = maxf(r[1], w)
	return r


func _courir() -> void:
	await process_frame
	PistesDonnees.PISTES = [["Essai", 2, []]]
	var am: Node3D = Ambiance.new()
	am.dir = SolPlat.new()
	am.set_process(false)
	root.add_child(am)
	am.set_process(false)
	am.entrees[0] = [Vector2(0, 0), Vector2(0, -1)]
	var barriere: Node3D = am._barriere(0)
	var demi: float = PistesDonnees.LARGEUR * 0.5 + 2.0
	var nb: int = ceili(demi * 2.0 / am.PAS_PIQUET)
	var piquets: Array = []
	for i in range(nb + 1):
		piquets.append(Vector3(-demi + i * demi * 2.0 / nb, 0, 0))
	var filet: MeshInstance3D = barriere.get_node("Filet")
	var toile: MeshInstance3D = barriere.get_node("Toile")
	var s: Array = _souplesse(filet, piquets)
	_verif("filet souple entre les piquets, tenu aux piquets", s[0] > 2.0 and s[1] < 0.01, str(s))
	s = _souplesse(toile, piquets)
	_verif("banderoles et ruban souples, tenus aux piquets", s[0] > 2.0 and s[1] < 0.25, str(s))
	_verif("piquets, plaque et poteau fixes", (barriere.get_node("Barriere") as MeshInstance3D).mesh.surface_get_material(0) is StandardMaterial3D)
	# banderole « ralentir » et disque de piste, à côté l'un de l'autre
	var l: RefCounted = Atlas.Lot.new()
	var t: RefCounted = ToileVent.Lot.new()
	l.o = Vector3(4.2, 0, 3.0)
	for x in [-0.53, 0.53]:
		l.barre(l.o + Vector3(x, -0.5, 0), l.o + Vector3(x, 2.15, 0), 0.035, 0.035, 2)
	t.pan(Transform3D(Basis.IDENTITY, l.o + Vector3(0, 1.34, 0)), Atlas.Lot, Atlas.rang("ralentir_haut"), Rect2(0.5, 0.5, 95, 127), Atlas.RANG_UNIS2, Rect2(58, 8, 24, 16), 0.96, 1.28)
	l.barre(l.o + Vector3(1.5, -0.5, 0), l.o + Vector3(1.5, 1.6, 0), 0.05, 0.05, 5)
	l.triangle(Transform3D(Basis.IDENTITY, l.o + Vector3(1.5, 1.5, 0.03)), Atlas.rang("avalanche"), 0.7)
	root.add_child(l.noeud("Rigides", 200.0))
	root.add_child(t.noeud("Ralentir", 200.0, ToileVent.matiere_toile()))
	# banderole d'une remontée fermée
	var f: Node3D = Banderole.new()
	f.largeur = 4.4
	root.add_child(f)
	f.position = Vector3(-3.0, 0, 3.0)
	f._dessiner(func(_x: float) -> float: return 0.0)
	await process_frame
	var tf: MeshInstance3D = f.find_child("Toile", true, false)
	_verif("banderole « FERMÉ » en un maillage souple", tf != null and tf.mesh.get_surface_count() == 1)
	if tf != null and tf.mesh.get_surface_count() == 1:
		s = _souplesse(tf, [Vector3(-5.2, 0, 3.0), Vector3(-3.0, 0, 3.0), Vector3(-0.8, 0, 3.0)])
		_verif("banderole « FERMÉ » tenue aux piquets", s[0] > 1.8 and s[1] < 0.2, str(s))
	if _sorties != "" and DisplayServer.get_name() != "headless":
		await _images()
	print("BANC_TOILES_VENT %s" % ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)


func _images() -> void:
	DirAccess.make_dir_recursive_absolute(_sorties)
	var sol: MeshInstance3D = MeshInstance3D.new()
	sol.mesh = PlaneMesh.new()
	(sol.mesh as PlaneMesh).size = Vector2(80, 80)
	root.add_child(sol)
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.45, 0.62, 0.85)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.75, 0.82, 0.95)
	we.environment.ambient_light_energy = 0.5
	root.add_child(we)
	var so: DirectionalLight3D = DirectionalLight3D.new()
	so.rotation = Vector3(-0.6, 0.9, 0)
	root.add_child(so)
	var cam: Camera3D = Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(Vector3(4.5, 2.3, 9.0), Vector3(-0.2, 0.9, 1.0), Vector3.UP)
	cam.make_current()
	RenderingServer.global_shader_parameter_set("pn_jour", Vector3.ONE)
	for _i in range(20):
		await process_frame
	ToileVent.suivre_atlas()
	for u in [0.0, 3.0, 8.0, 18.0]:
		var im: Array = []
		for k in range(2):
			RenderingServer.global_shader_parameter_set("pn_vent", Vector4(0.25, 0.968, u, 100.0 + u * 0.5 * k))
			for _i in range(4):
				await process_frame
			im.append(root.get_texture().get_image())
			(im[k] as Image).save_png("%s/vent%02d_%d.png" % [_sorties, int(u), k])
		var n: int = 0
		var tot: int = 0
		for y in range(0, (im[0] as Image).get_height(), 4):
			for x in range(0, (im[0] as Image).get_width(), 4):
				var a: Color = im[0].get_pixel(x, y)
				var b: Color = im[1].get_pixel(x, y)
				tot += 1
				n += 1 if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.10 else 0
		var part: float = 100.0 * n / tot
		_verif("vent de %.0f m/s : %.2f %% de l'image a bougé" % [u, part], part < 0.02 if u == 0.0 else part > 0.05)
