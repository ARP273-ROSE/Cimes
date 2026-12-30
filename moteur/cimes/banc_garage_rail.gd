## Garage à rail continu (GarageRail) de chaque aile de gare d'une station : place de chaque véhicule, sans ligne ni image.
## Contrôle : aucun saut ni angle vif du rail ; à l'arrêt, aucun véhicule dans son voisin, un mur, un poteau ou la cabine d'essai ; nombre.
##   godot --headless --path moteur -s cimes/banc_garage_rail.gd -- --fiche=complements/STATION.json --ligne=CLÉ [--sortie=x.json]
extends SceneTree

const E: Vector2 = Vector2(2.24, 1.90)


func _initialize() -> void:
	var o: Dictionary = {}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var ligne: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(o["fiche"])) as Dictionary)["cables"][o["ligne"]]
	var ok: bool = true
	var tout: Dictionary = {}
	for cote in ["aval", "amont"]:
		for a in ligne["halles"][cote].get("ailes", []):
			if not a.has("garage"):
				continue
			var ch: Dictionary = GareGarage.chemin(a)
			var g: Node3D = load("res://scripts/garage_rail.gd").new()
			g.enc = E
			g._tracer(ch)
			var saut: float = 0.0
			var angle: float = 0.0
			for i in g._t.size() - 1:
				saut = maxf(saut, (g._t[i] as Transform3D).origin.distance_to((g._t[i + 1] as Transform3D).origin))
				angle = maxf(angle, rad_to_deg((g._t[i] as Transform3D).basis.z.angle_to((g._t[i + 1] as Transform3D).basis.z)))
			var defauts: Array = []
			var mur: float = INF
			var pot: float = INF
			var hx: float = float(a["l"]) * 0.5
			var hz: float = float(a["p"]) * 0.5
			var s: float = GareGarage.cote_halle(a)
			var l: Array = Array(g.places).map(func(x: float) -> Transform3D: return g.ici(x))
			for i in l.size():
				var t: Transform3D = l[i]
				for j in range(i + 1, l.size()):
					if g.touchent(t, l[j], E, 0.0):
						defauts.append("%d dans %d" % [i, j])
				var xs: Array = [-0.5, 0.5].map(func(sz: float) -> float: return minf(hx - (t * Vector3(-0.5 * E.y, 0, sz * E.x)).x * s, hx - (t * Vector3(0.5 * E.y, 0, sz * E.x)).x * s))
				var xh: Array = [-0.5, 0.5].map(func(sz: float) -> float: return maxf(hx - (t * Vector3(-0.5 * E.y, 0, sz * E.x)).x * s, hx - (t * Vector3(0.5 * E.y, 0, sz * E.x)).x * s))
				if xs.min() < 0.0 and xh.max() > 0.0:
					defauts.append("%d à cheval sur l'ouverture" % i)
				if not GareGarage.travers(a):
					for tb in GareGarage.poteaux(a):
						var q: Vector3 = t.affine_inverse() * (GareGarage._pt(a, tb[0], tb[1]))
						pot = minf(pot, maxf(absf(q.x) - E.y * 0.5, absf(q.z) - E.x * 0.5) - 0.17)
					if g.touchent(t, GareGarage._essai(a), E, 0.05):
						defauts.append("%d dans la cabine d'essai" % i)
			# (murs : sur tout le parcours, en roulant, pas seulement aux places)
			for t2 in g._t:
				for sx in [-0.5, 0.5]:
					for sz in [-0.5, 0.5]:
						var p2: Vector3 = t2 * Vector3(sx * E.y, 0, sz * E.x)
						mur = minf(mur, minf(p2.x * s + hx, hz - absf(p2.z) if p2.x * s < hx else INF) - 0.15)
			# (véhicules qui passent au brin d'arrivée et au contour, voie de 6 m : jamais touchés par ceux qui attendent)
			for i in l.size():
				for k in 60:
					var u: float = k * 0.3
					var c: Transform3D
					if u < 10.0:
						c = Transform3D(Basis.IDENTITY, GareGarage._halle(a, -s * 3.0, 14.0 + u))
					else:
						var w: float = minf((u - 10.0) / 3.0, PI)
						c = Transform3D(Basis(Vector3.UP, s * w), GareGarage._halle(a, -s * 3.0 * cos(w), 24.0 + 3.0 * sin(w)))
					if g.touchent(l[i], c, E, 0.05):
						defauts.append("%d contre le contour" % i)
						break
			ok = ok and defauts.is_empty() and mur > 0.10 and pot > 0.0 and angle < 12.0 and saut < 0.3
			print("GARAGE %s : rail %.1f m d'un seul tenant (pas max %.2f m, angle max %.1f° par pas), %d places, mur le plus proche %.2f m, poteau %s, contacts %s" % [
				cote, g.longueur, saut, angle, l.size(), mur, "%.2f m" % pot if pot < INF else "aucun", defauts])
			tout[cote] = {"l": a["l"], "p": a["p"], "s": s, "rail": g._t.map(func(t: Transform3D) -> Array: return [t.origin.x, t.origin.z]),
				"places": l.map(func(t: Transform3D) -> Array: return [t.origin.x, t.origin.z, t.basis.z.x, t.basis.z.z]),
				"poteaux": [] if GareGarage.travers(a) else GareGarage.poteaux(a).map(func(q: Array) -> Array: return [GareGarage._pt(a, q[0], q[1]).x, GareGarage._pt(a, q[0], q[1]).z])}
			g.free()
	if o.has("sortie"):
		FileAccess.open(o["sortie"], FileAccess.WRITE).store_string(JSON.stringify(tout))
	print("BANC_GARAGE_RAIL %s" % ("OK" if ok else "ECHEC"))
	quit(0 if ok else 1)
