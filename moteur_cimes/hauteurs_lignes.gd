extends SceneTree
## Outil : met les hauteurs de geometrie_z_….json (lignes données) dans data/station/lignes.bin. --lignes=a,b ;
## rien d'autre n'est touché (geometrie_fin.json, en texte, se corrige à la main).
func _initialize() -> void:
	var cles: PackedStringArray = PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="): cles = a.get_slice("=", 1).split(",")
	var z: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/remontees/geometrie_z_%s.json" % "_".join(cles)))
	var brut: PackedByteArray = FileAccess.get_file_as_bytes("res://data/station/lignes.bin")
	var v: Variant = bytes_to_var(brut.slice(4).decompress(brut.decode_u32(0), FileAccess.COMPRESSION_ZSTD))
	var liste: Array = v if v is Array else v[v.keys()[0]]
	print("HL type ", typeof(v), " ", v.keys() if v is Dictionary else "", " ", liste.size())
	for D in liste:
		if D is Dictionary and String(D.get("cle", "")) in cles:
			for q in z[D["cle"]]:
				if q.has("k"):
					var p: Dictionary = D["pylones"][int(q["k"])]
					if absf(float(p.get("h", 0.0)) - float(q["h"])) > 0.05: print("HL ", D["cle"], " P", int(q["k"]) + 1, " ", p.get("h"), " → ", q["h"])
					p["h"] = float(q["h"])
	if not "--essai" in OS.get_cmdline_user_args():
		var clair: PackedByteArray = var_to_bytes(v)
		var o: PackedByteArray = PackedByteArray([0, 0, 0, 0])
		o.encode_u32(0, clair.size())
		o.append_array(clair.compress(FileAccess.COMPRESSION_ZSTD))
		FileAccess.open("res://data/station/lignes.bin", FileAccess.WRITE).store_buffer(o)
	quit(0)
