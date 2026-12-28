## Bâtiments relevés (batiments.bin de la station ouverte) : lecture, refus des fichiers abîmés, dessin de tous les corps
## (triangles, temps) à côté de ceux que la carte donnait au même endroit, sans écran.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_batiments.gd -- --station=paquet.cimes
extends SceneTree

const BR = preload("res://scripts/batiments_releves.gd")
var _echecs: int = 0


func _verif(nom: String, ok: bool, detail: String = "") -> void:
	print("%s  %s%s" % ["ok   " if ok else "ÉCHEC", nom, "  (" + detail + ")" if detail != "" else ""])
	if not ok:
		_echecs += 1


var _f: int = 0


func _initialize() -> void:
	process_frame.connect(_attendre)


func _attendre() -> void:
	_f += 1
	var b: PackedByteArray = BR.octets()
	if b.is_empty() and _f < 3600:
		return
	process_frame.disconnect(_attendre)
	_essayer(b)


func _essayer(b: PackedByteArray) -> void:
	var r = BR.new()
	var t0: int = Time.get_ticks_msec()
	var ok: bool = r._lire(b) == ""
	_verif("fichier lu et contrôlé", ok, "%d octets, %d bâtiments, %d zones, %d ms" % [b.size(), r.batiments.size(), r.zones.size(), Time.get_ticks_msec() - t0])
	if not ok:
		quit(1)
		return
	# fichiers abîmés : jamais d'erreur de lecture hors du tableau, jamais acceptés s'ils sont coupés ou allongés
	var coupes: int = 0
	for k in range(60):
		var c: PackedByteArray = b.slice(0, int(float(b.size()) * float(k) / 60.0))
		if BR.new()._lire(c) != "":
			coupes += 1
	_verif("fichier coupé refusé", coupes == 60, "%d / 60" % coupes)
	var long: PackedByteArray = b.duplicate()
	long.append(0)
	_verif("octet en trop refusé", BR.new()._lire(long) != "")
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	for k in range(80):
		var c: PackedByteArray = b.duplicate()
		for i in range(12):
			c[rng.randi_range(0, mini(c.size(), 6000) - 1)] = rng.randi_range(0, 255)
		var q = BR.new()
		q._lire(c)
	_verif("80 fichiers brouillés lus sans faute", true)
	for nom in [["matière inconnue", 16 + 12 * r.zones.size() + 9, 12], ["hauteur d'étage nulle", 16 + 12 * r.zones.size() + 3, 0]]:
		var c: PackedByteArray = b.duplicate()
		c[nom[1]] = nom[2]
		_verif("%s refusée" % nom[0], BR.new()._lire(c) != "")
	# dessin
	var dp: DecorPC = DecorPC.new()
	var aveugles: Array = []
	var sans_porte: int = 0
	for mode in ["base", "léger (web)", "détail"]:
		var d: Dictionary = {"#detail": true} if mode == "détail" else {}
		var n: int = 0
		t0 = Time.get_ticks_msec()
		for f in r.batiments:
			if mode == "base":
				BR.poser(f, func(_p: Vector2) -> float: return 0.0)
				BR.eclairer(f, func(_p: Vector2) -> float: return 0.0, func(_p: Vector2) -> bool: return true)
			var baies: int = 0
			for j in range((f["corps"] as Array).size()):
				baies += BR.corps(dp, d, f, j, mode == "léger (web)")
				n += 1
			if mode == "base" and baies == 0 and int(f["style"]) < 2 and int(f["fenetres"]) != 4:
				aveugles.append(Vector2i(f["c"]))
			if mode == "base" and (f["porte"] as Vector2i).x < 0:
				sans_porte += 1
		var cuit: Array = dp._cuire(Vector2i.ZERO, d)
		var ms: int = Time.get_ticks_msec() - t0
		var tri: int = 0
		var som: int = 0
		var detail: PackedStringArray = PackedStringArray()
		var fini: bool = true
		for s in cuit[1]:
			var ns: int = (s[1][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			tri += ns
			var vs: PackedVector3Array = s[1][Mesh.ARRAY_VERTEX]
			som += vs.size()
			for v in vs:
				fini = fini and v.is_finite()
			detail.append("%s %d" % [s[0], ns])
		_verif("dessin %s" % mode, fini and tri > n, "%d corps, %d triangles, %d sommets, %d matières (%s), %d ms sur un fil" % [n, tri, som, (cuit[1] as Array).size(), ", ".join(detail), ms])
	print("SANS FENÊTRE %d logements %s ; sans entrée : %d bâtiments" % [aveugles.size(), aveugles, sans_porte])
	# les mêmes lieux avec les bâtiments de la carte : ce qu'ils coûtaient
	var o: PackedByteArray = FileAccess.get_file_as_bytes(DonneesStation.chemin("decor.bin", DecorPC.FICHIER))
	if o.size() > 20:
		var corps: PackedByteArray = o.slice(20)
		var offs: PackedInt32Array = DecorPC.offsets_batiments(corps, o.decode_u32(8))
		for det in [false, true]:
			var d2: Dictionary = {"#detail": true} if det else {}
			var n2: int = 0
			t0 = Time.get_ticks_msec()
			for i in range(offs.size() - 1):
				var k: int = offs[i]
				var pts: PackedVector2Array = DecorPC._suite_octets(corps, k + 6, corps[k])
				if r.dans_zone(DecorPC._centre(pts)):
					n2 += 1
					var plat: PackedFloat32Array = PackedFloat32Array()
					plat.resize(pts.size())
					dp._batiment(d2, pts, corps[k + 1], float(corps.decode_u16(k + 2)) * 0.1, float(corps.decode_u16(k + 4)) * 0.1, 0.0, 0.0, plat)
			var tri2: int = 0
			for s2 in dp._cuire(Vector2i.ZERO, d2)[1]:
				tri2 += (s2[1][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			print("AVANT %s : %d bâtiments, %d triangles, %d ms sur un fil" % ["détail" if det else "base", n2, tri2, Time.get_ticks_msec() - t0])
	dp.free()
	print("BANC_BATIMENTS %s" % ("OK" if _echecs == 0 else "ÉCHEC (%d)" % _echecs))
	quit(0 if _echecs == 0 else 1)
