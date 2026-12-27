## Coût d'un véhicule de remontée, sans écran : triangles, surfaces et nœuds dessinés, mailles à part et MultiMesh compris.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_cout_vehicule.gd -- --vehicules=FAMILLE:PLACES[:MODELE],… [--allege]
##       (MODELE commençant par « # » : livrée d'une cabine de funitel)
extends SceneTree


func _initialize() -> void:
	var l: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vehicules="):
			l = a.trim_prefix("--vehicules=").split(",")
		elif a == "--allege":
			PerfManager.allege = true
	for e in l:
		var v: VehiculeRemontee = VehiculeRemontee.new()
		v.famille = e.get_slice(":", 0)
		v.cabine = v.famille.begins_with("cabine")
		v.places_cabine = int(e.get_slice(":", 1))
		v.h_susp_cabine = VehiculeRemontee.h_susp_cabine_ligne("", v.famille, v.places_cabine)
		if e.get_slice(":", 2).begins_with("#"):
			v.teinte = e.get_slice(":", 2)
			v.ecart_funitel = CabineFunitel.ecart(v.teinte)
		elif e.count(":") > 1:
			v.modele_cabine = e.get_slice(":", 2)
		get_root().add_child(v)
		for k in range(30):
			await process_frame
		var t: int = 0
		var s: int = 0
		var n: int = 0
		for g in v.find_children("*", "GeometryInstance3D", true, false):
			var m: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D else null)
			if m == null or not (g as GeometryInstance3D).is_visible_in_tree():
				continue
			n += 1
			s += m.get_surface_count()
			for k in range(m.get_surface_count()):
				var a2: Array = m.surface_get_arrays(k)
				t += ((a2[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a2[Mesh.ARRAY_INDEX] != null else (a2[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		print("COUT %-60s %s : %d triangles, %d surfaces, %d pièces dessinées, %d nœuds" % [e, "allégé" if PerfManager.allege else "plein", t, s, n,
			v.find_children("*", "", true, false).size()])
		v.queue_free()
	quit(0)
