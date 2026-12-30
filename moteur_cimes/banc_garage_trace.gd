extends SceneTree
## Faisabilité des garages : --gares=fichier.json (emprises dans le plan de la gare) → --sortie=fichier.json. Géométrie seule.
const Trace = preload("res://scripts/garage_trace.gd")
func _initialize() -> void:
	var a: Dictionary = {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var o: Array = []
	for g in JSON.parse_string(FileAccess.get_file_as_string(a["--gares"])):
		var c: PackedVector2Array = PackedVector2Array()
		for p in g["contour"]: c.append(Vector2(p[0], p[1]))
		var v: float = float(g["voie"]) * 0.5 * (1.0 if g["droite"] else -1.0)
		var rail: Array = []
		var x: float = 0.0
		for d in range(12, 25):
			rail.append([Vector2(v, d), Vector2(0, 1), float(d)])
		for k in range(1, 12):
			var an: float = PI * k / 12.0
			rail.append([Vector2(cos(an) * v, 24.0 + sin(an) * absf(v)), Vector2(-sin(an) * signf(v), cos(an)), 24.0 + an * absf(v)])
		for d in range(24, 11, -1):
			rail.append([Vector2(-v, d), Vector2(0, -1), 48.0 - d + PI * absf(v)])
		var r: Dictionary = Trace.tracer(c, rail, Vector2(g["enc"][0], g["enc"][1]), int(g["n"])) if not g["grand"] else {"refus": "bâtiment trop grand pour conclure"}
		var e: Dictionary = {"station": g["station"], "cle": g["cle"], "gare": g["gare"], "n": g["n"]}
		for k in r:
			e[k] = Array(r[k]).map(func(q: Vector2) -> Array: return [snappedf(q.x, 0.01), snappedf(q.y, 0.01)]) if k == "plan" else (r[k].map(func(q: Array) -> Array: return [q[0].x, q[0].y]) if k == "portes" else r[k])
		o.append(e)
	FileAccess.open(a["--sortie"], FileAccess.WRITE).store_string(JSON.stringify(o))
	print("TRACE fini ", o.size())
	quit(0)
