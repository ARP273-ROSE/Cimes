## Banc des terrains posés par les édifices (pièce « relief » solide : gare du haut du Sancy, Gros Rognon…) : la hauteur du
## sol du jeu (ReliefBuilder.hauteur_sol) y est-elle celle qu'on touche ? Pour chaque emprise percée par un édifice :
##   - verticales tous les 2 m : un sol doit être touché à moins de 0,35 m de hauteur_sol ;
##   - jalons et panneaux du balisage : ReliefBuilder.ecart_sol doit les ramener sur ce sol (hauteur_sol_ref + écart) ;
##   - skieur envoyé en dix endroits plats et à découvert, comme depuis la carte : 3 s après il tient où il est arrivé, et
##     les remontées restent dessinées (RemonteesDomaine._sous_terre) ;
##   - « --vie » : au premier endroit tenu, une téléportation (carte), une réapparition après une chute dans le vide, les
##     skieurs du décor qui passent et une dameuse mise sur chaque piste de l'emprise : tous sur le sol qu'on touche ;
##   - coût d'une lecture de hauteur_sol dans l'emprise et ailleurs.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_sols_edifices.gd -- --mode=normal --depart=domaine --station=X.cimes [--pack-hd=DOSSIER]
extends SceneTree

const TOL: float = 0.35
var _main: Node = null
var _calme: float = 0.0
var _zones: Array = []          # [clé, Rect2, y de base]
var _poses: Array = []          # [clé, Vector3]
var _en: int = -1
var _arrivee: Vector3 = Vector3.ZERO     # où le jeu a posé le skieur
var _t: float = 0.0
var _fautes: int = 0
var _tenu: Vector3 = Vector3.INF
var _vie: int = -1               # épreuve en cours de --vie
var _reperes: Dictionary = {}    # skieurs du décor vus dans une emprise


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
	if _en >= _poses.size() and "--vie" in OS.get_cmdline_user_args() and _vie < 4 and _tenu != Vector3.INF:
		_vivre(delta, relief)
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
		# (par le chemin du jeu, celui de la carte : il cherche le sol praticable. Posé de force au ras du rocher sous une
		# passerelle — Aiguille du Midi, 6 m plus haut —, le skieur glissait dessous sans que le jeu y soit pour rien)
		_main.set("mode_skieur", true)
		_main.call("aller_a_point", p, 0.0, "essai")
		_arrivee = sk.global_position
	_t += delta
	if _t > 3.0:
		var q: Vector3 = sk.global_position
		var st: bool = bool(_main.get("remontees").get("_sous_terre"))
		var h: float = _poses[_en][2]
		var sol: float = _dur(Vector2(q.x, q.z), q.y)
		var bon: bool = not st and not is_nan(sol) and absf(q.y - sol) < 0.6 and absf(q.y - _arrivee.y) < 1.5 \
			and Vector2(q.x - _arrivee.x, q.z - _arrivee.z).length() < 4.0 and Vector2(q.x - p.x, q.z - p.z).length() < 34.0
		if not bon:
			_fautes += 1
		elif _tenu == Vector3.INF and absf(q.y - h) < 1.5 and Vector2(q.x - p.x, q.z - p.z).length() < 4.0 and relief.normale_sol(p.x, p.z).y > 0.97:
			_tenu = p
		print("  pose %s (%.0f, %.0f) sol touché %.1f, arrivé à %.0f m de là à %.1f, 3 s après %.1f, remontées %s : %s" % [_poses[_en][0], p.x, p.z, h,
			Vector2(_arrivee.x - p.x, _arrivee.z - p.z).length(),
			_arrivee.y, q.y, "cachées" if st else "dessinées", "bon" if bon else "FAUTE"])
		_en += 1
		_t = 0.0
	return false


func _juger(nom: String, bon: bool, texte: String) -> void:
	if not bon:
		_fautes += 1
	print("  %s : %s : %s" % [nom, texte, "bon" if bon else "FAUTE"])


## Sol touché à la verticale de q, cherché de 30 m au-dessus à 30 m au-dessous de y (décor et relief ; NAN : rien).
func _dur(q: Vector2, y: float) -> float:
	var t: Dictionary = _touche(Vector3(q.x, y, q.y), 1.5, 30.0)
	return float((t["position"] as Vector3).y) if not t.is_empty() else NAN


func _vivre(delta: float, relief: ReliefBuilder) -> void:
	var sk: SkieurJoueur = _main.get("skieur")
	if _t == 0.0:
		_vie += 1
		match _vie:
			0:
				_main.set("mode_skieur", true)
				_main.call("aller_a_point", _tenu + Vector3(0.0, 2.0, 0.0), 0.0, "essai")
			1:
				sk.global_position = _tenu - Vector3(0.0, 60.0, 0.0)          # (sous le terrain, dans le vide)
				sk.velocity = Vector3.ZERO
	_t += delta
	match _vie:
		0, 1:
			if _t > (3.0 if _vie == 0 else 9.0):
				var q: Vector3 = sk.global_position
				_juger("téléportation" if _vie == 0 else "réapparition après une chute dans le vide", absf(q.y - _tenu.y) < 1.0 and Vector2(q.x - _tenu.x, q.z - _tenu.z).length() < 6.0
					and not bool(_main.get("remontees").get("_sous_terre")), "à %.1f m pour un sol à %.1f" % [q.y, _tenu.y])
				_t = 0.0
		2:
			var sp: Object = _main.get("domaine").find_children("*", "SkieursPistes", true, false).front()
			if sp != null:
				for ag in sp.get("_agents"):
					if not (ag as Dictionary).has("i") or not (ag as Dictionary).has("s"):
						continue
					var q2: Vector2 = sp.call("_point", ag["i"], ag["s"])
					for z in _zones:
						if (z[1] as Rect2).has_point(q2) and not is_nan(relief.sol_edifices(q2.x, q2.y) if relief.has_method("sol_edifices") else 0.0):
							var h: float = sp.call("_hauteur", q2)
							var d: float = _dur(q2, h)
							if not is_nan(d):
								_reperes[Vector2i(q2)] = maxf(float(_reperes.get(Vector2i(q2), 0.0)), absf(h - d))
							else:
								_reperes[Vector2i(q2)] = 99.0
			if _t > 40.0:
				var pire: float = 0.0
				for v in _reperes.values():
					pire = maxf(pire, float(v))
				_juger("skieurs du décor", sp != null and pire < TOL and not _reperes.is_empty(), "%d places relevées dans l'emprise, écart au sol touché %.2f m au pire" % [_reperes.size(), pire])
				_t = 0.0
		3:
			var dm: Object = _main.get("dameuses")
			if dm == null or not bool(dm.get("_prete")):
				_juger("dameuses", false, "absentes")
			else:
				var n: int = 0
				var ecart: float = 0.0
				var centre: float = 0.0
				for i in range((dm.get("_axes") as Array).size()):
					var l: float = dm.call("_long", i)
					var s: float = 5.0
					while s < l - 5.0:
						var q3: Vector2 = dm.call("_point", i, s)
						if (_zones[0][1] as Rect2).grow(-6.0).has_point(q3):
							var e: Dictionary = dm.call("forcer", i, s, 1.0)
							var o: Vector3 = (e["noeud"] as Node3D).global_position
							# (la machine est posée sur la moyenne de ses quatre appuis, dameuses.gd : c'est elle qu'on juge ; l'écart
							# sous son milieu, sur une bosse ou dans un creux, est imprimé à côté)
							var bz: Basis = (e["noeud"] as Node3D).global_transform.basis.orthonormalized()
							var av: Vector2 = Vector2(-bz.z.x, -bz.z.z).normalized() * 2.2
							var co: Vector2 = Vector2(-av.y, av.x).normalized() * 1.6
							var moy: float = 0.0
							for a in [av, -av, co, -co]:
								var qa: Vector2 = Vector2(o.x, o.z) + a
								moy += _dur(qa, relief.hauteur_sol(qa.x, qa.y)) * 0.25
							ecart = maxf(ecart, absf(o.y - moy) if not is_nan(moy) else 99.0)
							var d3: float = _dur(Vector2(o.x, o.z), relief.hauteur_sol(o.x, o.z))
							centre = maxf(centre, absf(o.y - d3) if not is_nan(d3) else 99.0)
							n += 1
							break
						s += 5.0
				_juger("dameuses", n > 0 and ecart < TOL, "%d posée(s) sur les pistes de l'emprise, écart au sol touché %.2f m au pire sous les appuis (%.2f m sous le milieu)" % [n, ecart, centre])
			_vie = 4
			_t = 0.0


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
