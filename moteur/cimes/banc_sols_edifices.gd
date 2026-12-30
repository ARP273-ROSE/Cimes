## Banc des terrains posés par les édifices (pièce « relief » solide : gare du haut du Sancy, Gros Rognon…) : la hauteur du
## sol du jeu (ReliefBuilder.hauteur_sol) y est-elle celle qu'on touche ? Pour chaque emprise percée par un édifice :
##   - verticales tous les 2 m : un sol doit être touché à moins de 0,35 m de hauteur_sol ;
##   - jalons et panneaux du balisage : ReliefBuilder.ecart_sol doit les ramener sur ce sol (hauteur_sol_ref + écart) ;
##   - skieur posé en dix endroits plats et à découvert, comme une dépose ou une réapparition : 3 s après il tient, et
##     les remontées restent dessinées (RemonteesDomaine._sous_terre) ;
##   - coût d'une lecture de hauteur_sol dans l'emprise et ailleurs.
## Une pièce « rocher » (Aiguille du Midi, Jungfraujoch : maillage libre, avec galeries) n'est PAS déclarée au jeu : le banc
## la compte en faute, à juste titre — on n'y dépose personne ; on y arrive à pied, par la gare.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_sols_edifices.gd -- --mode=normal --depart=domaine --station=X.cimes [--pack-hd=DOSSIER]
extends SceneTree

const TOL: float = 0.35
var _main: Node = null
var _calme: float = 0.0
var _zones: Array = []          # [clé, Rect2, y de base]
var _poses: Array = []          # [clé, Vector3]
var _en: int = -1
var _t: float = 0.0
var _fautes: int = 0


func _initialize() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(_main)


func _touche(p: Vector3, d0: float, d1: float) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p + Vector3.UP * d0, p - Vector3.UP * d1)
	q.hit_back_faces = false
	var sk: CollisionObject3D = _main.get("skieur") as CollisionObject3D
	if sk != null:
		q.exclude = [sk.get_rid()]
	return _main.get_viewport().world_3d.direct_space_state.intersect_ray(q)


func _physics_process(delta: float) -> bool:
	var relief: ReliefBuilder = _main.get("relief")
	for n in ["relief", "decor", "domaine", "remontees"]:
		var o: Object = _main.get(n)
		if o == null or not bool(o.get("pret")):
			return false
	var ed: Node = _main.get_node_or_null("Edifices")
	if ed == null or not bool(ed.get("pret")):
		return false
	_calme += delta
	if _calme < 3.0:
		return false
	if _en < 0:
		_mesurer(relief)
		_en = 0
		_t = 0.0
		return false
	if _en >= _poses.size():
		print("BANC_SOLS_ED %s : %d faute(s)" % ["OK" if _fautes == 0 and not _zones.is_empty() else ("AUCUN TERRAIN" if _zones.is_empty() else "ECHEC"), _fautes])
		quit(0 if _fautes == 0 else 1)
		return true
	var sk: SkieurJoueur = _main.get("skieur")
	var p: Vector3 = _poses[_en][1]
	if _t == 0.0:
		p.y = relief.hauteur_sol(p.x, p.z) + 0.1
		(_main.get("collisions") as Object).call("assurer_autour", p)
		sk.activer(p, 0.0)
		sk.support = null
		sk.refuge = p
		sk.dernier_sol = p
		if sk.chausse:
			sk.basculer_ski()
	_t += delta
	if _t > 3.0:
		var q: Vector3 = sk.global_position
		var st: bool = bool(_main.get("remontees").get("_sous_terre"))
		var h: float = _poses[_en][2]
		var bon: bool = not st and absf(q.y - h) < 1.5 and Vector2(q.x - p.x, q.z - p.z).length() < 4.0
		if not bon:
			_fautes += 1
		print("  pose %s (%.0f, %.0f) sol touché %.1f, posé à %.1f, 3 s après %.1f, remontées %s : %s" % [_poses[_en][0], p.x, p.z, h,
			relief.hauteur_sol(p.x, p.z), q.y, "cachées" if st else "dessinées", "bon" if bon else "FAUTE"])
		_en += 1
		_t = 0.0
	return false


func _mesurer(relief: ReliefBuilder) -> void:
	for cle in relief._volumes_sans_sol:
		if not String(cle).begins_with("edifice_"):
			continue
		for xf in relief._volumes[cle]:
			var r: Rect2 = ReliefBuilder._emprise_boites([xf])
			var n: int = 0
			var faux: int = 0
			var pire: float = 0.0
			var somme: float = 0.0
			var plats: Array = []
			var bal: float = 0.0
			var inv: Transform3D = (xf as Transform3D).affine_inverse()
			var x: float = r.position.x + 1.0
			while x < r.end.x:
				var z: float = r.position.y + 1.0
				while z < r.end.y:
					var l: Vector3 = inv * Vector3(x, (xf as Transform3D).origin.y, z)
					if absf(l.x) < 0.97 and absf(l.z) < 0.97:
						var h: float = relief.hauteur_sol(x, z)
						var t: Dictionary = _touche(Vector3(x, h, z), 0.6, 1.2)
						n += 1
						var ec: float = absf(float((t["position"] as Vector3).y) - h) if not t.is_empty() else 99.0
						somme += ec if ec < 90.0 else 0.0
						if ec > TOL:
							faux += 1
						pire = maxf(pire, ec)
						bal = maxf(bal, absf(relief.hauteur_sol_ref(x, z) + relief.ecart_sol(x, z) - h))
						# (ce qu'on touche en venant du ciel, plat : place de dépose)
						var c: Dictionary = _touche(Vector3(x, h, z), 60.0, 40.0)
						if not c.is_empty() and (c["normal"] as Vector3).y > 0.93 and (t.is_empty() or absf((c["position"] as Vector3).y - h) < TOL):
							plats.append([String(cle), Vector3(x, h, z), (c["position"] as Vector3).y])
					z += 2.0
				x += 2.0
			# panneaux du balisage déjà posés : à la même hauteur au-dessus du sol qu'à leur calcul
			var n_pan: int = 0
			for liste in (_main.get("domaine").get("_pan_cases") as Dictionary).values():
				for e in liste:
					var xp: Transform3D = e[1]
					if relief.has_method("sol_edifices") and r.has_point(Vector2(xp.origin.x, xp.origin.z)):
						var y0: float = ((e[2] if (e as Array).size() > 2 else e[1]) as Transform3D).origin.y - relief.hauteur_sol_ref(xp.origin.x, xp.origin.z)
						bal = maxf(bal, absf(xp.origin.y - relief.hauteur_sol(xp.origin.x, xp.origin.z) - y0))
						n_pan += 1
			var fautif: bool = n == 0 or faux > n * 0.04 or bal > 0.05
			if fautif:
				_fautes += 1
			_zones.append([cle, r])
			var t0: int = Time.get_ticks_usec()
			for k in range(20000):
				relief.hauteur_sol(r.get_center().x + (k % 100) * 0.05, r.get_center().y)
			var t1: int = Time.get_ticks_usec()
			for k in range(20000):
				relief.hauteur_sol(r.end.x + 200.0 + (k % 100) * 0.05, r.end.y + 200.0)
			var t2: int = Time.get_ticks_usec()
			print("BANC_SOLS_ED %s : %d verticales, %d à plus de %.2f m du sol touché (pire %s), balisage (%d panneaux) à %.2f m ; lecture %.2f us dedans, %.2f us ailleurs%s" % [
				cle, n, faux, TOL, "aucun sol" if pire > 90.0 else "%.2f m" % pire, n_pan, bal, (t1 - t0) / 20000.0, (t2 - t1) / 20000.0, " : FAUTE" if fautif else ""])
			for k in range(mini(10, plats.size())):
				_poses.append(plats[k * plats.size() / mini(10, plats.size())])
