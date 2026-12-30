extends RefCounted
## Arrêt de train en caverne : là où un arrêt est sous la voûte d'un tunnel et que les données le disent (« caverne »
## de l'arrêt, annexe trains.json), la voûte s'élargit en une salle creusée dans la roche — voie(s), quai, luminaires —
## et, si les données demandent des « baies », des galeries partent du fond du quai jusqu'à la paroi de la montagne, où
## une baie vitrée donne dehors (le relief de la station est percé devant la vitre). Rien ici n'est propre à un lieu :
## la paroi est cherchée sur le relief affiché, les cotes viennent des données (bornées par trains_donnees.gd).
##   "caverne": {"cote": -1 | 0 | 1 (côté du quai, + à droite vers les abscisses croissantes ; 0 : libre),
##               "largeur_quai": m, "hauteur": m (clé de voûte au-dessus du rail), "voies": 1 | 2 (2 : une voie de
##               garage dessinée de l'autre côté), "issue": [s0, s1] (m le long de la voie, comptés de l'arrêt : le
##               fond du quai y est ouvert sur 2,6 m de haut — départ d'une galerie dessinée en édifice),
##               "baies": {"n", "largeur", "hauteur", "pas", "profondeur": m du fond du quai à la vitre, au nu de la paroi, un nombre ou un par
##               baie (sans elle, la paroi est cherchée sur le relief affiché)}}
## Cotes de la salle ESTIMÉES (naissance de la voûte à 3 m, luminaires tous les 8 m).

const F: GDScript = preload("res://cimes/formes.gd")
const VOUTE_DEMI: float = 2.7              # voûte du tunnel courant (trains_domaine._morceau_voie) : demi-largeur,
const VOUTE_NAISSANCE: float = 1.6         # naissance et flèche
const VOUTE_FLECHE: float = 3.4
const NAISSANCE: float = 3.0
const SOL: float = -0.19
const H_ISSUE: float = 2.6
const PORTEE_BAIE: float = 160.0           # m : paroi cherchée jusque-là
const VUE_BAIE: float = 60.0               # m de relief percé devant la vitre


static func matieres(mats: Dictionary) -> void:
	# (roche et béton éclairés par les luminaires : une part d'émission, le Soleil n'entre pas sous la montagne)
	var roche: StandardMaterial3D = F.matiere(Color(0.36, 0.34, 0.32), 0.95, 0.0, 0.0, true)
	roche.emission_enabled = true
	roche.emission = Color(0.36, 0.33, 0.29)
	roche.emission_energy_multiplier = 0.55
	mats["caverne"] = roche
	var sol: StandardMaterial3D = F.matiere(Color(0.40, 0.39, 0.37), 0.95, 0.0, 0.0, true)
	sol.emission_enabled = true
	sol.emission = Color(0.40, 0.38, 0.35)
	sol.emission_energy_multiplier = 0.35
	mats["caverne_sol"] = sol
	var mur: StandardMaterial3D = F.matiere(Color(0.50, 0.49, 0.46), 0.9, 0.0, 0.0, true)
	mur.emission_enabled = true
	mur.emission = Color(0.50, 0.48, 0.44)
	mur.emission_energy_multiplier = 0.5
	mats["caverne_mur"] = mur
	mats["caverne_lampe"] = F.matiere(Color(1.0, 0.93, 0.80), 0.4, 0.0, 3.0)
	mats["caverne_vitre"] = F.matiere(Color(0.70, 0.84, 0.92, 0.16), 0.05, 0.1)


## Côté du quai (+1 / −1) où la paroi de la montagne est la plus proche de l'arrêt (baies), 0 si elle n'est trouvée
## d'aucun côté.
static func cote_paroi(td: Node, l: Dictionary, s: float, relief: Object) -> float:
	var mieux: float = INF
	var cote: float = 0.0
	for c in [1.0, -1.0]:
		var x: Transform3D = td.call("_repere_gare", l, s, 0.0, c, Vector3.ZERO)
		var p: float = _paroi(x, 3.0, 1.0, relief)
		if p < mieux:
			mieux = p
			cote = c
	return cote


## Distance (m, depuis u0 en travers) où le relief affiché passe sous y (repère x) : la paroi. INF si elle n'est pas
## trouvée avant PORTEE_BAIE.
static func _paroi(x: Transform3D, u0: float, y: float, relief: Object) -> float:
	if relief == null:
		return INF
	var u: float = 0.0
	while u <= PORTEE_BAIE:
		var p: Vector3 = x * Vector3(u0 + u, y, 0.0)
		var sol: float = float(relief.call("hauteur_relief", p.x, p.z))
		if is_finite(sol) and sol < p.y:
			return u
		u += 1.0
	return INF


static func _plafond(u: float, ua: float, ub: float, h: float) -> float:
	var t: float = (u - (ua + ub) * 0.5) / ((ub - ua) * 0.5)
	return NAISSANCE + (h - NAISSANCE) * sqrt(maxf(1.0 - t * t, 0.0))


static func _dalle(corps: StaticBody3D, x: Transform3D, lo: Vector3, hi: Vector3) -> void:
	var forme: BoxShape3D = BoxShape3D.new()
	forme.size = hi - lo
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = forme
	cs.transform = Transform3D(x.basis.orthonormalized(), x * ((lo + hi) * 0.5))
	corps.add_child(cs)


## La salle, dans les surfaces `d` et le corps `corps` de l'arrêt (coordonnées comptées depuis `origine`).
## `u0` : bord du quai (m de l'axe), `larg` : sa largeur, `h_quai` : son dessus, `demi` : demi-longueur de la salle,
## `ecart` : entraxe des deux voies, `e` : demi-écartement des rails, `larg_evite` : largeur du quai de la voie
## d'évitement. Rend le journal (une ligne).
static func construire(td: Node, l: Dictionary, st: Dictionary, cote: float, larg: float, u0: float, h_quai: float, demi: float,
		ecart: float, e: float, croisement: bool, larg_evite: float, d: Dictionary, corps: StaticBody3D, origine: Vector3, relief: Object) -> String:
	var cav: Dictionary = st["caverne"]
	var s: float = st["s"]
	var h: float = cav["hauteur"]
	# (`croisement` : les rames se croisent à cet arrêt — la voie d'évitement et son quai, dessinés par ailleurs, sont de
	# l'autre côté ; la salle les couvre, et la voie de garage n'a pas lieu d'être)
	var deux: bool = int(cav["voies"]) == 2 and not croisement
	var ua: float = -(ecart + u0 + larg_evite + 0.4) if croisement else (-(ecart + 2.4) if deux else -3.3)
	var ub: float = u0 + larg + 0.25
	var decal: Vector3 = corps.position - origine
	# ouvertures du fond du quai : [s0, s1, hauteur]
	var trous: Array = []
	if cav.has("issue"):
		trous.append([(cav["issue"] as Vector2).x, (cav["issue"] as Vector2).y, H_ISSUE])
	var baies: Array = []
	if cav.has("baies"):
		var b: Dictionary = cav["baies"]
		for k in range(int(b["n"])):
			var zc: float = (k - (int(b["n"]) - 1) * 0.5) * float(b["pas"])
			if absf(zc) + float(b["largeur"]) * 0.5 < demi - 8.0:
				baies.append(zc)
				trous.append([zc - float(b["largeur"]) * 0.5, zc + float(b["largeur"]) * 0.5, float(b["hauteur"])])
	# tranches de 2 m le long de la voie, recalées sur les bords des ouvertures
	var bords: Array = []
	for t in trous:
		bords.append(clampf(float(t[0]), -demi + 1.0, demi - 1.0))
		bords.append(clampf(float(t[1]), -demi + 1.0, demi - 1.0))
	var n0: int = maxi(int(ceil(demi)), 2)
	var coupes: Array = bords.duplicate()
	for k in range(n0 + 1):
		var z0: float = -demi + 2.0 * demi * k / n0
		var libre: bool = true
		for bz in bords:
			libre = libre and absf(float(bz) - z0) > 0.6
		if libre:
			coupes.append(z0)
	coupes.sort()
	var n: int = coupes.size() - 1
	var xs: Array = []
	for z1 in coupes:
		xs.append(td.call("_repere_gare", l, s, float(z1), cote, origine))
	var lampe_a: float = -demi + 4.0
	var lampes: int = 0
	var roche: F.Surf = F.surf(d, "caverne")
	var sol: F.Surf = F.surf(d, "caverne_sol")
	const ARCS: int = 10
	for k in range(n):
		var a: Transform3D = xs[k]
		var b2: Transform3D = xs[k + 1]
		var ds: float = (float(coupes[k]) + float(coupes[k + 1])) * 0.5
		var dedans: Vector3 = (a * Vector3((ua + ub) * 0.5, 2.0, 0.0) + b2 * Vector3((ua + ub) * 0.5, 2.0, 0.0)) * 0.5
		var profil: PackedVector2Array = PackedVector2Array([Vector2(ua, SOL)])
		for j in range(ARCS + 1):
			var ang: float = PI * j / ARCS
			profil.append(Vector2((ua + ub) * 0.5 - (ub - ua) * 0.5 * cos(ang), NAISSANCE + (h - NAISSANCE) * sin(ang)))
		var bas_fond: float = h_quai
		for t in trous:
			if ds > float(t[0]) and ds < float(t[1]) and absf(ds) < demi - 1.0:
				bas_fond = h_quai + float(t[2])
		profil.append(Vector2(ub, minf(bas_fond, NAISSANCE)))
		for j in range(profil.size() - 1):
			var q0: Vector3 = a * Vector3(profil[j].x, profil[j].y, 0.0)
			var q1: Vector3 = b2 * Vector3(profil[j].x, profil[j].y, 0.0)
			var q2: Vector3 = b2 * Vector3(profil[j + 1].x, profil[j + 1].y, 0.0)
			var q3: Vector3 = a * Vector3(profil[j + 1].x, profil[j + 1].y, 0.0)
			# (fond du quai : mur de moellons jusqu'à la naissance de la voûte)
			F.quad_vers(F.surf(d, "caverne_mur") if j == profil.size() - 2 else roche, q0, q1, q2, q3, dedans - (q0 + q2) * 0.5)
		# sol de la salle (sous la voie courante, le ballast de la voie le recouvre), fond du quai
		F.quad_vers(sol, a * Vector3(ua, SOL, 0.0), b2 * Vector3(ua, SOL, 0.0), b2 * Vector3(u0, SOL, 0.0), a * Vector3(u0, SOL, 0.0), Vector3.UP)
		F.quad_vers(sol, a * Vector3(u0 + larg - 0.02, h_quai, 0.0), b2 * Vector3(u0 + larg - 0.02, h_quai, 0.0), b2 * Vector3(ub, h_quai, 0.0),
			a * Vector3(ub, h_quai, 0.0), Vector3.UP)
		var xm: Transform3D = (a as Transform3D).interpolate_with(b2, 0.5)
		xm.origin -= decal
		var lz: float = (float(coupes[k + 1]) - float(coupes[k])) * 0.5 + 0.03
		_dalle(corps, xm, Vector3(ua, SOL - 0.3, -lz), Vector3(u0, SOL - 0.02, lz))
		_dalle(corps, xm, Vector3(u0 + larg - 0.05, h_quai - 0.3, -lz), Vector3(ub + 0.3, h_quai, lz))
		_dalle(corps, xm, Vector3(ua - 0.3, SOL, -lz), Vector3(ua, NAISSANCE, lz))
		if bas_fond <= h_quai + 0.01:
			_dalle(corps, xm, Vector3(ub, h_quai, -lz), Vector3(ub + 0.3, NAISSANCE, lz))
		# voie de garage : deux rails et leurs traverses
		if deux:
			for ur in [-ecart - e - 0.0275, -ecart + e + 0.0275]:
				for face in [[Vector3(ur - 0.03, 0.0, 0.0), Vector3(ur + 0.03, 0.0, 0.0), Vector3.UP],
						[Vector3(ur - 0.03, -0.13, 0.0), Vector3(ur - 0.03, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0)],
						[Vector3(ur + 0.03, -0.13, 0.0), Vector3(ur + 0.03, 0.0, 0.0), Vector3(1.0, 0.0, 0.0)]]:
					F.quad_vers(F.surf(d, "rail_dessus" if (face[2] as Vector3).y > 0.5 else "rail"), a * (face[0] as Vector3), b2 * (face[0] as Vector3),
						b2 * (face[1] as Vector3), a * (face[1] as Vector3), a.basis * (face[2] as Vector3))
			for kt in range(3):
				F.boite(F.surf(d, "traverse"), Vector3(-ecart - e - 0.42, -0.18, -0.11), Vector3(-ecart + e + 0.42, -0.13, 0.11),
					(a as Transform3D).interpolate_with(b2, (kt + 0.5) / 3.0), 59)
		# luminaires : une réglette sous la voûte tous les 8 m, une lampe ponctuelle tous les 16 m
		if ds >= lampe_a:
			lampe_a += 8.0
			lampes += 1
			var uq: float = u0 + larg * 0.5
			var yq: float = _plafond(uq, ua, ub, h) - 0.12
			F.boite(F.surf(d, "caverne_lampe"), Vector3(uq - 0.12, yq, -0.9), Vector3(uq + 0.12, yq + 0.05, 0.9), a)
			F.boite(F.surf(d, "galva"), Vector3(uq - 0.16, yq + 0.05, -0.95), Vector3(uq + 0.16, yq + 0.09, 0.95), a)
			if lampes % 2 == 1:
				var lampe: OmniLight3D = OmniLight3D.new()
				lampe.position = a * Vector3(uq, yq - 0.5, 0.0) - decal
				lampe.light_color = Color(1.0, 0.93, 0.82)
				lampe.light_energy = 1.4
				lampe.omni_range = 18.0
				lampe.shadow_enabled = false
				lampe.distance_fade_enabled = true
				lampe.distance_fade_begin = 180.0
				lampe.distance_fade_length = 40.0
				corps.add_child(lampe)
	# murs de bout : la roche autour de la bouche du tunnel
	for bout in [0, n]:
		var x: Transform3D = xs[bout]
		var vers: Vector3 = ((xs[1] as Transform3D).origin - (xs[0] as Transform3D).origin).normalized() * (1.0 if bout == 0 else -1.0)
		var us: Array = [ua, ub]
		for j in range(1, 16):
			us.append(lerpf(ua, ub, j / 16.0))
		for uv in [-VOUTE_DEMI, VOUTE_DEMI]:
			if uv > ua and uv < ub:
				us.append(uv)
		us.sort()
		for j in range(us.size() - 1):
			var ug: float = us[j]
			var ud: float = us[j + 1]
			var dans: bool = absf((ug + ud) * 0.5) < VOUTE_DEMI
			var bg: float = VOUTE_NAISSANCE + VOUTE_FLECHE * sqrt(maxf(1.0 - pow(ug / VOUTE_DEMI, 2.0), 0.0)) if dans else (h_quai if ug >= u0 else SOL)
			var bd: float = VOUTE_NAISSANCE + VOUTE_FLECHE * sqrt(maxf(1.0 - pow(ud / VOUTE_DEMI, 2.0), 0.0)) if dans else (h_quai if ug >= u0 else SOL)
			var hg: float = _plafond(ug, ua, ub, h)
			var hd: float = _plafond(ud, ua, ub, h)
			if hg <= bg and hd <= bd:
				continue
			F.quad_vers(roche, x * Vector3(ug, bg, 0.0), x * Vector3(ud, bd, 0.0), x * Vector3(ud, maxf(hd, bd), 0.0), x * Vector3(ug, maxf(hg, bg), 0.0), vers)
	# baies : une galerie du fond du quai à la paroi, vitrée au bout
	var vues: int = 0
	var paroi_vue: float = INF
	var boites: Array = []
	if not baies.is_empty():
		var b3: Dictionary = cav["baies"]
		var lb: float = float(b3["largeur"]) * 0.5
		var hb: float = b3["hauteur"]
		for zc in baies:
			var x2: Transform3D = td.call("_repere_gare", l, s, float(zc), cote, origine)
			var monde: Transform3D = x2
			monde.origin += origine
			# (profondeur donnée : la paroi est celle d'un rocher de la station, que le relief affiché ne connaît pas)
			var kb: int = roundi(float(zc) / float(b3["pas"]) + (int(b3["n"]) - 1) * 0.5)
			var p: float = float((b3["profondeur"] as Array)[kb]) if b3.has("profondeur") else _paroi(monde, ub, h_quai + hb * 0.5, relief)
			paroi_vue = minf(paroi_vue, p)
			if not is_finite(p) or p < 2.0:
				continue
			vues += 1
			# (la vitre 1 m en retrait de la paroi ; sol, deux parois, plafond)
			var donnee: bool = b3.has("profondeur")
			var uv2: float = ub + p - (0.0 if donnee else 1.0)
			var dedans2: Vector3 = x2 * Vector3((ub + uv2) * 0.5, h_quai + hb * 0.5, 0.0)
			for f4 in [[Vector3(ub, h_quai, -lb), Vector3(uv2, h_quai, -lb), Vector3(uv2, h_quai, lb), Vector3(ub, h_quai, lb), sol],
					[Vector3(ub, h_quai + hb, -lb), Vector3(uv2, h_quai + hb, -lb), Vector3(uv2, h_quai + hb, lb), Vector3(ub, h_quai + hb, lb), roche],
					[Vector3(ub, h_quai, -lb), Vector3(uv2, h_quai, -lb), Vector3(uv2, h_quai + hb, -lb), Vector3(ub, h_quai + hb, -lb), roche],
					[Vector3(ub, h_quai, lb), Vector3(uv2, h_quai, lb), Vector3(uv2, h_quai + hb, lb), Vector3(ub, h_quai + hb, lb), roche]]:
				var c4: Vector3 = x2 * (((f4[0] as Vector3) + (f4[2] as Vector3)) * 0.5)
				F.quad_vers(f4[4], x2 * (f4[0] as Vector3), x2 * (f4[1] as Vector3), x2 * (f4[2] as Vector3), x2 * (f4[3] as Vector3), dedans2 - c4)
			var x3: Transform3D = x2
			x3.origin -= decal
			_dalle(corps, x3, Vector3(ub, h_quai - 0.3, -lb), Vector3(uv2 + 0.2, h_quai, lb))
			_dalle(corps, x3, Vector3(ub, h_quai, -lb - 0.3), Vector3(uv2, h_quai + hb, -lb))
			_dalle(corps, x3, Vector3(ub, h_quai, lb), Vector3(uv2, h_quai + hb, lb + 0.3))
			_dalle(corps, x3, Vector3(uv2, h_quai, -lb), Vector3(uv2 + 0.2, h_quai + hb, lb))
			# vitre, cadre, meneau, allège et main courante
			F.quad_vers(F.surf(d, "caverne_vitre"), x2 * Vector3(uv2, h_quai + 0.5, -lb), x2 * Vector3(uv2, h_quai + 0.5, lb),
				x2 * Vector3(uv2, h_quai + hb, lb), x2 * Vector3(uv2, h_quai + hb, -lb), -x2.basis.x)
			F.boite(F.surf(d, "beton"), Vector3(uv2 - 0.15, h_quai, -lb), Vector3(uv2 + 0.15, h_quai + 0.5, lb), x2)
			if donnee:
				# (profondeur donnée : la vitre est au nu de la paroi ; encadrement de béton, vu du dehors)
				var ep: float = 0.45
				for e4 in [[Vector3(uv2 - 3.0, h_quai - ep, -lb - ep), Vector3(uv2 + 0.25, h_quai, lb + ep)],
						[Vector3(uv2 - 3.0, h_quai + hb, -lb - ep), Vector3(uv2 + 0.25, h_quai + hb + ep, lb + ep)],
						[Vector3(uv2 - 3.0, h_quai, -lb - ep), Vector3(uv2 + 0.25, h_quai + hb, -lb)],
						[Vector3(uv2 - 3.0, h_quai, lb), Vector3(uv2 + 0.25, h_quai + hb, lb + ep)]]:
					F.boite(F.surf(d, "beton"), e4[0], e4[1], x2)
			for zm in [-lb + 0.06, 0.0, lb - 0.06]:
				F.boite(F.surf(d, "acier"), Vector3(uv2 - 0.05, h_quai + 0.5, zm - 0.05), Vector3(uv2 + 0.05, h_quai + hb, zm + 0.05), x2)
			F.boite(F.surf(d, "acier"), Vector3(uv2 - 0.05, h_quai + hb - 0.1, -lb), Vector3(uv2 + 0.05, h_quai + hb, lb), x2)
			F.boite(F.surf(d, "galva"), Vector3(uv2 - 0.45, h_quai + 1.02, -lb), Vector3(uv2 - 0.40, h_quai + 1.07, lb), x2)
			var yl: float = h_quai + hb - 0.06
			F.boite(F.surf(d, "caverne_lampe"), Vector3(ub + 1.0, yl, -0.1), Vector3(uv2 - 3.0, yl + 0.04, 0.1), x2)
			# relief percé devant la vitre (il porte toujours)
			var centre: Vector3 = monde * Vector3(uv2 + VUE_BAIE * 0.5 - 1.5, h_quai + hb * 0.5 + 0.2, 0.0)
			boites.append(Transform3D(Basis(monde.basis.x * (VUE_BAIE * 0.5 + 1.5), Vector3.UP * (hb * 0.5 + 0.5), monde.basis.z * (lb + 0.4)), centre))
		if not boites.is_empty() and relief != null and relief.has_method("percer_volume"):
			relief.call("percer_volume", "caverne_%s_%d" % [l["cle"], int(round(s))], boites, false)
	return "%s %s : caverne de %.0f m, %d voie(s), quai %s de %.1f m%s%s" % [l["cle"], st["nom"], 2.0 * demi, 2 if deux or croisement else 1,
		"à droite" if cote > 0.0 else "à gauche", larg, (", %d baie(s) sur la paroi (à %.0f m du fond du quai)" % [vues, paroi_vue]) if cav.has("baies") else "",
		", issue ouverte" if cav.has("issue") else ""]
