extends RefCounted
## Rame d'un train : automotrice articulée de deux caisses sur trois bogies, dessinée d'après une description
## (annexe trains.json, champ « rame » d'une ligne : dimensions, couleurs, girouette, pantographes). Sans description :
## une rame quelconque, aux mêmes formes. Rien ici n'est propre à un lieu ni à un constructeur.
##
## Une caisse, dans son repère : y vers le haut depuis le dessus du rail, −z vers son nez (la cabine), origine au milieu
## de ses deux appuis (bogie d'extrémité et bogie commun). Les deux caisses d'une rame ont la même forme, dos à dos.
## `f` : abscisse le long de la caisse, de 0 (bout intérieur, côté soufflet) à `lc` (nez).

const F: GDScript = preload("res://cimes/formes.gd")

const JEU: float = 0.24                    # demi-intervalle entre les deux caisses (soufflet)
const RECUL_BOGIE: float = 2.6             # du nez au pivot du bogie d'extrémité
const L_PORTE: float = 1.4
const L_NEZ: float = 1.7                   # longueur du nez effilé
const L_CABINE: float = 2.3


## Description par défaut, complétée par celle de la ligne (déjà contrôlée par trains_donnees.gd).
static func description(d: Dictionary) -> Dictionary:
	var r: Dictionary = {"longueur_caisse": 15.4, "largeur": 2.65, "hauteur": 3.70, "plancher": 0.60, "hauteur_fil": 4.60,
		"ecart_fils": 0.0, "pantographes": 0, "girouette": "",
		"caisse": Color(0.60, 0.12, 0.10), "bas": Color(0.30, 0.31, 0.33), "toit": Color(0.62, 0.64, 0.66),
		"filet": Color(0.80, 0.81, 0.82), "vitrage": Color(0.80, 0.86, 0.90, 0.14), "interieur": Color(0.82, 0.81, 0.78),
		"sieges": Color(0.22, 0.26, 0.34), "sol": Color(0.26, 0.27, 0.29), "barres": Color(0.92, 0.74, 0.10),
		"amenagement": "2+2", "gradins": 0.0, "pente_ligne": 0.0, "allege": 0.82, "sieges_bois": false}
	for k in d:
		r[k] = d[k]
	# (sans valeur donnée : le haut de caisse de la couleur de la caisse, appuie-tête et cloison d'après sièges et parois)
	if not r.has("haut"):
		r["haut"] = r["caisse"]
	if not r.has("appuie_tete"):
		r["appuie_tete"] = (r["sieges"] as Color).lightened(0.30)
	if not r.has("cloison"):
		r["cloison"] = (r["interieur"] as Color).darkened(0.12)
	return r


## Abscisses des appuis d'une caisse et dimensions utiles à qui pose la rame.
static func cotes(r: Dictionary) -> Dictionary:
	var lc: float = r["longueur_caisse"]
	return {"demi_rame": JEU + lc, "appui_dedans": 0.0, "appui_dehors": JEU + lc - RECUL_BOGIE,
		"milieu": (lc - RECUL_BOGIE - JEU) * 0.5, "portes": [lc * 0.24, lc * 0.66]}


static func _matieres(r: Dictionary) -> Dictionary:
	var m: Dictionary = {}
	m["caisse"] = F.matiere(r["caisse"], 0.35, 0.25)
	m["bas"] = F.matiere(r["bas"], 0.6, 0.3)
	m["toit"] = F.matiere(r["toit"], 0.6, 0.3)
	m["filet"] = F.matiere(r["filet"], 0.35, 0.15)
	# (verre clair, presque sans reflet : teinté et métallique à 0,4, il renvoyait le ciel en bleu fumé et l'on ne
	# voyait rien devant depuis la voiture — retour d'essai iPad du 15/12/2026)
	m["vitrage"] = F.matiere(r["vitrage"], 0.05, 0.0)
	# la nuit, lueur de l'intérieur éclairé, comme les vitres des cabines (EclairagesNuit ; 22/12/2026)
	EclairagesNuit.inscrire_vitre(m["vitrage"], 0.30)
	m["haut"] = F.matiere(r["haut"], 0.35, 0.25)
	# aménagement intérieur : une seule surface en couleurs de sommets (parois, sol, sièges, barres, cloison…)
	var dedans: StandardMaterial3D = F.matiere(Color.WHITE, 0.85)
	dedans.vertex_color_use_as_albedo = true
	dedans.vertex_color_is_srgb = true
	m["dedans"] = dedans
	m["plafonnier"] = F.matiere(Color(1.0, 0.97, 0.90), 0.5, 0.0, 1.4)
	m["ecran"] = F.matiere(Color(0.30, 0.55, 0.85), 0.4, 0.0, 0.8)
	m["noir"] = F.matiere(Color(0.05, 0.05, 0.06), 0.6, 0.2)
	m["acier"] = F.matiere(Color(0.33, 0.33, 0.35), 0.5, 0.7)
	m["phare"] = F.matiere(Color(1.0, 0.97, 0.88), 0.3, 0.0, 2.5)
	m["feu"] = F.matiere(Color(0.85, 0.06, 0.04), 0.3, 0.0, 1.2)
	m["affichage"] = F.matiere(Color(0.02, 0.02, 0.02), 0.4)
	# écran d'information voyageurs : fond bleu nuit mat (le texte est posé dessus par trains_domaine.gd)
	m["ipv"] = F.matiere(Color(0.015, 0.03, 0.08), 0.7, 0.0, 0.15)
	return m


## Demi-profil en travers de la caisse (côté droit, de bas en haut) : [points, matière de chaque segment].
static func _profil(r: Dictionary) -> Array:
	var w: float = float(r["largeur"]) * 0.5
	var h: float = r["hauteur"]
	var yp: float = r["plancher"]
	var y_c: float = yp + float(r["allege"])        # appui des baies (allège basse : grandes baies)
	var y_w: float = h - 0.92                       # haut des baies
	var y_e: float = h - 0.40                       # rive du toit
	return [PackedVector2Array([Vector2(w - 0.10, 0.26), Vector2(w, yp), Vector2(w, y_c), Vector2(w, y_w), Vector2(w - 0.07, y_e),
		Vector2(w * 0.80, h - 0.10), Vector2(w * 0.42, h), Vector2(0.0, h + 0.02)]),
		["bas", "caisse", "vitrage", "haut", "toit", "toit", "toit"], y_c, y_w, y_e]


## Modèle d'une caisse : {mesh, vantail (un vantail de porte), portes [[position fermée, sens d'ouverture]],
## boites [[taille, centre]] et seuils [[taille, centre]] pour le corps de collision, girouette [Transform3D, texte]}.
## `rang` : 0, la caisse dont le nez regarde vers le bout du tracé ; 1, l'autre. Non donné : 0 puis 1, dans l'ordre des
## appels sur la même description (les deux caisses d'une rame sont construites l'une après l'autre). Il donne le sens
## des gradins du plancher et la couleur de la seconde caisse (« caisse_2 »).
static func caisse(r0: Dictionary, pantographes: int, rang: int = -1) -> Dictionary:
	if rang < 0:
		rang = int(r0.get("_rang_suivant", 0)) % 2
		r0["_rang_suivant"] = rang + 1
	var r: Dictionary = r0
	if rang == 1 and r0.has("caisse_2"):
		r = r0.duplicate()
		r["caisse"] = r0["caisse_2"]
		if r0["haut"] == r0["caisse"]:
			r["haut"] = r0["caisse_2"]
	var mats: Dictionary = _matieres(r)
	var d: Dictionary = {}
	var sd: F.Surf = F.surf(d, "dedans")
	var c_par: Color = r["interieur"]
	var c_sol: Color = r["sol"]
	var c: Dictionary = cotes(r)
	var lc: float = r["longueur_caisse"]
	var w: float = float(r["largeur"]) * 0.5
	var h: float = r["hauteur"]
	var yp: float = r["plancher"]
	var fm: float = c["milieu"]
	var pr: Array = _profil(r)
	var prof: PackedVector2Array = pr[0]
	var mat_seg: Array = pr[1]
	var y_c: float = pr[2]
	var y_w: float = pr[3]
	var y_e: float = pr[4]
	var y_plaf: float = y_w + 0.12
	var f_nez: float = lc - L_NEZ
	var portes_f: Array = c["portes"]
	var ep: float = 0.07

	# --- flancs droits : du bout intérieur au début du nez, portes exceptées ---------------------------------------
	var pleins: Array = []                 # intervalles de f sans porte
	var f0: float = 0.0
	for fp in portes_f:
		pleins.append([f0, float(fp) - L_PORTE * 0.5])
		f0 = float(fp) + L_PORTE * 0.5
	pleins.append([f0, f_nez])
	for cote in [-1.0, 1.0]:
		var dehors: Vector3 = Vector3(cote, 0.0, 0.0)
		for j in range(prof.size() - 1):
			var a: Vector2 = prof[j]
			var b: Vector2 = prof[j + 1]
			var nrm: Vector3 = Vector3(cote * (b.y - a.y), -(b.x - a.x), 0.0)
			var plages: Array = pleins if j == 1 or j == 2 else [[0.0, f_nez]]
			for iv in plages:
				F.quad_vers(F.surf(d, mat_seg[j]), _p(cote * a.x, a.y, iv[0], fm), _p(cote * a.x, a.y, iv[1], fm),
					_p(cote * b.x, b.y, iv[1], fm), _p(cote * b.x, b.y, iv[0], fm), nrm if j != 2 else dehors)
		for iv in pleins:
			# dedans : paroi basse, montants des baies, filets d'encadrement dehors
			F.quad_vers(sd, _p(cote * (w - ep), yp, iv[0], fm), _p(cote * (w - ep), yp, iv[1], fm),
				_p(cote * (w - ep), y_c, iv[1], fm), _p(cote * (w - ep), y_c, iv[0], fm), -dehors)
			F.teindre(sd, c_par)
			_bf(sd, cote * (w - ep), cote * w, y_c - 0.03, y_c, iv[0], iv[1], fm)
			F.teindre(sd, c_par)
			_bf(F.surf(d, "filet"), cote * w, cote * (w + 0.012), y_c - 0.04, y_c, iv[0], iv[1], fm)
			_bf(F.surf(d, "filet"), cote * w, cote * (w + 0.012), y_w, y_w + 0.04, iv[0], iv[1], fm)
			var nb: int = maxi(int(round((float(iv[1]) - float(iv[0])) / 1.9)), 1)
			for k in range(nb + 1):
				var fk: float = clampf(lerpf(iv[0], iv[1], float(k) / nb), float(iv[0]) + 0.05, float(iv[1]) - 0.05)
				# montants entre les baies : noirs, ou de la couleur donnée par la ligne (verts au Tramway du Mont-Blanc)
				if r.has("montants"):
					_bf(sd, cote * (w - ep), cote * (w + 0.005), y_c, y_w, fk - 0.05, fk + 0.05, fm)
					F.teindre(sd, r["montants"])
				else:
					_bf(F.surf(d, "noir"), cote * (w - ep), cote * (w + 0.005), y_c, y_w, fk - 0.05, fk + 0.05, fm)
		# linteau au-dessus des portes : déjà la rive (segment 3) ; montant dedans, du haut des baies au plafond
		F.quad_vers(sd, _p(cote * (w - ep), y_w, 0.0, fm), _p(cote * (w - ep), y_w, f_nez, fm),
			_p(cote * (w - ep), y_plaf, f_nez, fm), _p(cote * (w - ep), y_plaf, 0.0, fm), -dehors)
		F.teindre(sd, c_par)

	# --- nez : sections resserrées, pare-brise incliné ---------------------------------------------------------------
	var sections: Array = [[f_nez, 1.0, 0.0], [f_nez + 0.75, 0.975, 0.10], [f_nez + 1.35, 0.91, 0.34], [lc, 0.80, 0.55]]
	for i in range(sections.size() - 1):
		for cote in [-1.0, 1.0]:
			for j in range(prof.size() - 1):
				var q: Array = []
				for e in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					q.append(_p_nez(prof[e[1]], sections[e[0]], cote, y_c, h, fm))
				var milieu: Vector3 = ((q[0] as Vector3) + (q[2] as Vector3)) * 0.5
				F.quad_vers(F.surf(d, mat_seg[j] if j < 4 else "haut"), q[0], q[1], q[2], q[3], Vector3(cote, 0.0, 0.0) + Vector3(0.0, 0.6 if j >= 4 else 0.0, 0.0)
					+ Vector3(0.0, 0.0, -0.2) + Vector3(milieu.x, 0.0, 0.0) * 0.01)
	var face: Array = sections[sections.size() - 1]
	var mat_face: Array = ["bas", "caisse", "vitrage", "haut", "haut", "haut", "haut"]
	for j in range(prof.size() - 1):
		var a0: Vector3 = _p_nez(prof[j], face, 1.0, y_c, h, fm)
		var a1: Vector3 = _p_nez(prof[j + 1], face, 1.0, y_c, h, fm)
		var b0: Vector3 = _p_nez(prof[j], face, -1.0, y_c, h, fm)
		var b1: Vector3 = _p_nez(prof[j + 1], face, -1.0, y_c, h, fm)
		F.quad_vers(F.surf(d, mat_face[j]), a0, a1, b1, b0, Vector3(0.0, 0.3, -1.0))
	var z_face: float = fm - lc
	var wf: float = w * 0.80
	# encadrement du pare-brise, phares, feux, girouette
	for cote in [-1.0, 1.0]:
		var haut: Vector3 = _p_nez(Vector2(wf / 0.80, y_w), face, cote, y_c, h, fm)
		var bas_v: Vector3 = _p_nez(Vector2(wf / 0.80, y_c), face, cote, y_c, h, fm)
		_poutre(F.surf(d, "filet"), bas_v + Vector3(0.0, 0.0, -0.012), haut + Vector3(0.0, 0.0, -0.012), 0.11, 0.03)
		_bf_z(F.surf(d, "phare"), cote * wf * 0.72 - 0.05, cote * wf * 0.72 + 0.05, y_c - 0.50, y_c - 0.14, z_face - 0.02, z_face)
		_bf_z(F.surf(d, "feu"), cote * wf * 0.72 - 0.05, cote * wf * 0.72 + 0.05, y_c - 0.62, y_c - 0.53, z_face - 0.02, z_face)
	var hg: Vector3 = _p_nez(Vector2(w, y_w), face, -1.0, y_c, h, fm)
	var hd: Vector3 = _p_nez(Vector2(w, y_w), face, 1.0, y_c, h, fm)
	var bg: Vector3 = _p_nez(Vector2(w, y_c), face, -1.0, y_c, h, fm)
	var bd: Vector3 = _p_nez(Vector2(w, y_c), face, 1.0, y_c, h, fm)
	_poutre(F.surf(d, "filet"), hg + Vector3(0.0, 0.0, -0.012), hd + Vector3(0.0, 0.0, -0.012), 0.10, 0.03)
	_poutre(F.surf(d, "filet"), bg + Vector3(0.0, 0.0, -0.012), bd + Vector3(0.0, 0.0, -0.012), 0.10, 0.03)
	var g0: Vector3 = _p_nez(Vector2(0.0, y_w + 0.08), face, 1.0, y_c, h, fm)
	var g1: Vector3 = _p_nez(Vector2(0.0, y_e - 0.04), face, 1.0, y_c, h, fm)
	var incl: float = atan2(g1.z - g0.z, g1.y - g0.y)
	var x_g: Transform3D = Transform3D(Basis(Vector3.RIGHT, incl), (g0 + g1) * 0.5 + Vector3(0.0, 0.0, -0.02))
	F.boite(F.surf(d, "affichage"), Vector3(-wf * 0.78, -(g1 - g0).length() * 0.5, -0.02), Vector3(wf * 0.78, (g1 - g0).length() * 0.5, 0.012), x_g)
	# attelage, chasse-neige
	_bf_z(F.surf(d, "noir"), -0.16, 0.16, 0.48, 0.74, z_face - 0.42, z_face + 0.2)
	_bf_z(F.surf(d, "noir"), -0.26, 0.26, 0.42, 0.80, z_face - 0.60, z_face - 0.42)
	_bf_z(F.surf(d, "bas"), -wf * 0.95, wf * 0.95, 0.14, 0.30, z_face - 0.10, z_face + 0.5)

	# --- bout intérieur : cloison percée du passage, soufflet ---------------------------------------------------------
	var lp: float = 0.72                    # demi-largeur du passage
	var hp: float = yp + 2.08
	for cote in [-1.0, 1.0]:
		_bf(F.surf(d, "bas"), cote * lp, cote * (w - 0.02), 0.30, y_e, 0.0, 0.06, fm)
		_bf(sd, cote * lp, cote * (lp + 0.05), yp, hp, -JEU, 0.02, fm)
		F.teindre(sd, c_par)
		# soufflet : plis sombres de pleine section, autour du passage
		for pli in range(3):
			var fpl: float = -JEU + JEU * pli / 3.0
			_bf(F.surf(d, "noir"), cote * (w - 0.16 - 0.03 * (pli % 2)), cote * (w - 0.10 - 0.03 * (pli % 2)), 0.42, y_e - 0.06, fpl, fpl + JEU / 3.0 + 0.005, fm)
	_bf(F.surf(d, "bas"), -lp, lp, hp, y_e, 0.0, 0.06, fm)
	_bf(sd, -lp - 0.05, lp + 0.05, hp, hp + 0.05, -JEU, 0.02, fm)
	F.teindre(sd, c_par)
	_bf(F.surf(d, "noir"), -w + 0.10, w - 0.10, y_e - 0.12, y_e - 0.06, -JEU, 0.0, fm)
	_bf(F.surf(d, "noir"), -w + 0.10, w - 0.10, 0.42, 0.48, -JEU, 0.0, fm)
	_bf(sd, -lp - 0.05, lp + 0.05, yp - 0.10, yp, -JEU, 0.02, fm)
	F.teindre(sd, c_sol)

	# --- plancher, plafond, châssis, toiture ---------------------------------------------------------------------------
	_bf(F.surf(d, "noir"), -w + 0.30, w - 0.30, 0.34, yp - 0.10, 2.0, lc - RECUL_BOGIE - 1.6, fm)
	_bf(F.surf(d, "toit"), -0.80, 0.80, h, h + 0.20, 1.2, lc - 3.4, fm)
	_bf(F.surf(d, "acier"), -0.62, 0.62, h + 0.20, h + 0.27, 2.0, lc - 4.6, fm)
	# bogies : celui d'extrémité, et la moitié du bogie commun
	var e: float = 0.5                     # demi-écartement : posé par l'appelant dans « ecartement »
	if r.has("ecartement"):
		e = float(r["ecartement"]) * 0.5
	for bogie in [[lc - RECUL_BOGIE, [-0.95, 0.95], 1.30], [0.55, [0.35], 0.95]]:
		var fb: float = bogie[0]
		_bf(F.surf(d, "acier"), -e - 0.22, e + 0.22, 0.18, 0.50, fb - float(bogie[2]), fb + float(bogie[2]), fm)
		for df in bogie[1]:
			for cote in [-1.0, 1.0]:
				F.cylindre(F.surf(d, "acier"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(cote * e - 0.05, 0.36, fm - fb - float(df))),
					0.36, 0.36, 0.0, 0.10, 14)
			# roue dentée (crémaillère), sur l'essieu
			F.cylindre(F.surf(d, "noir"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.05, 0.36, fm - fb - float(df))),
				0.31, 0.31, 0.0, 0.10, 18)

	# --- pantographes ------------------------------------------------------------------------------------------------------
	var y_fil: float = r["hauteur_fil"]
	var ecart: float = r["ecart_fils"]
	for k in range(pantographes):
		var fp2: float = lerpf(3.0, lc - 4.5, (float(k) + 0.5) / pantographes)
		var zb: float = fm - fp2
		_bf_z(F.surf(d, "acier"), -0.55, 0.55, h + 0.27, h + 0.33, zb - 0.45, zb + 0.45)
		var genou: Vector3 = Vector3(0.0, lerpf(h + 0.30, y_fil, 0.5), zb + 0.55)
		for xa in [-0.30, 0.30]:
			_poutre(F.surf(d, "acier"), Vector3(xa, h + 0.33, zb - 0.35), genou + Vector3(xa, 0.0, 0.0), 0.04, 0.04)
			_poutre(F.surf(d, "acier"), genou + Vector3(xa, 0.0, 0.0), Vector3(xa * 0.5, y_fil - 0.06, zb - 0.05), 0.035, 0.035)
		_poutre(F.surf(d, "acier"), genou + Vector3(-0.30, 0.0, 0.0), genou + Vector3(0.30, 0.0, 0.0), 0.03, 0.03)
		if ecart > 0.05:
			_bf_z(F.surf(d, "acier"), -ecart * 0.5 - 0.05, ecart * 0.5 + 0.05, y_fil - 0.09, y_fil - 0.06, zb - 0.08, zb - 0.02)
			for xf in [-ecart * 0.5, ecart * 0.5]:
				_bf_z(F.surf(d, "noir"), xf - 0.22, xf + 0.22, y_fil - 0.035, y_fil - 0.005, zb - 0.09, zb - 0.01)
		else:
			_bf_z(F.surf(d, "noir"), -0.55, 0.55, y_fil - 0.035, y_fil - 0.005, zb - 0.09, zb - 0.01)

	# --- aménagement : plancher (à plat ou en gradins), sièges, barres, porte-skis, plafond, cloison et pupitre -------
	var plancher: Array = _amenagement(sd, d, r, rang, fm, y_c, y_w, y_plaf)

	# --- écrans d'information voyageurs : pendus au plafond, l'un devant la cloison de la cabine (tourné vers la
	# voiture), l'autre au-dessus du passage du bout intérieur (tourné vers le nez). Repère d'un écran : origine au
	# milieu de sa face, +z vers les voyageurs. 0,80 × 0,36 m, bas à 1,88 m du plancher (cotes ESTIMÉES).
	var ecrans: Array = []
	var f_cl: float = lc - L_CABINE - 0.05
	for ec in [[f_cl - 0.07, 0.0], [0.20, PI]]:
		var xe: Transform3D = Transform3D(Basis(Vector3.UP, float(ec[1])), Vector3(0.0, y_plaf - 0.24, fm - float(ec[0])))
		F.boite(F.surf(d, "noir"), Vector3(-0.42, -0.20, -0.03), Vector3(0.42, 0.20, 0.0), xe)
		F.boite(F.surf(d, "ipv"), Vector3(-0.40, -0.18, 0.0), Vector3(0.40, 0.18, 0.004), xe)
		for xt in [-0.30, 0.30]:
			F.boite(F.surf(d, "acier"), Vector3(xt - 0.012, 0.20, -0.027), Vector3(xt + 0.012, 0.24, -0.003), xe)
		ecrans.append(xe * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.006)))

	# --- vantail de porte (repère : bas du vantail, milieu de sa largeur, x vers l'extérieur) --------------------------
	var v: Dictionary = {}
	var lv: float = L_PORTE * 0.5
	F.boite(F.surf(v, "caisse"), Vector3(-0.02, 0.0, -lv * 0.5), Vector3(0.02, y_c - yp, lv * 0.5))
	F.boite(F.surf(v, "vitrage"), Vector3(-0.012, y_c - yp, -lv * 0.5 + 0.03), Vector3(0.012, y_w - yp - 0.03, lv * 0.5 - 0.03))
	F.boite(F.surf(v, "filet"), Vector3(-0.02, y_c - yp - 0.03, -lv * 0.5), Vector3(0.024, y_c - yp, lv * 0.5))
	F.boite(F.surf(v, "noir"), Vector3(-0.02, y_w - yp - 0.03, -lv * 0.5), Vector3(0.02, y_w - yp, lv * 0.5))
	for zb2 in [-lv * 0.5, lv * 0.5 - 0.03]:
		F.boite(F.surf(v, "noir"), Vector3(-0.02, y_c - yp, zb2), Vector3(0.02, y_w - yp, zb2 + 0.03))
	var portes: Array = []
	for fp5 in portes_f:
		for cote in [-1.0, 1.0]:
			for sens in [-1.0, 1.0]:
				portes.append([Vector3(cote * (w + 0.022), yp, fm - float(fp5) + sens * lv * 0.5), sens])

	# --- corps de collision : plancher, toit, parois entre les portes, nez, cloison du bout, seuils --------------------
	var hc: float = y_plaf - yp
	var yc: float = (y_plaf + yp) * 0.5
	var boites: Array = [[Vector3(w * 2.0, 0.10, lc), Vector3(0.0, y_plaf + 0.05, fm - lc * 0.5)],
		[Vector3(w * 1.7, hc, 0.12), Vector3(0.0, yc, fm - lc + 0.62)],
		[Vector3(w * 2.0, hc, 0.10), Vector3(0.0, yc, fm - (lc - L_CABINE - 0.05))]]
	boites.append_array(plancher)        # plancher : à plat, ou marches sous chaque gradin
	for cote in [-1.0, 1.0]:
		for iv in pleins:
			var f1: float = float(iv[1]) if float(iv[1]) < f_nez else lc - 0.55
			boites.append([Vector3(0.12, hc, f1 - float(iv[0])), Vector3(cote * (w - 0.06), yc, fm - (float(iv[0]) + f1) * 0.5)])
		boites.append([Vector3(w - lp, hc, 0.10), Vector3(cote * (w + lp) * 0.5, yc, fm - 0.03)])
		boites.append([Vector3(0.08, hc, JEU + 0.05), Vector3(cote * (lp + 0.04), yc, fm + JEU * 0.5)])
	var seuils: Array = []
	for fp6 in portes_f:
		for cote in [-1.0, 1.0]:
			seuils.append([Vector3(0.12, hc, L_PORTE), Vector3(cote * (w - 0.06), yc, fm - float(fp6))])
	var girouette: Array = []
	if String(r["girouette"]) != "":
		girouette = [Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -incl), (g0 + g1) * 0.5 + Vector3(0.0, 0.0, -0.06)),
			String(r["girouette"]), (g1 - g0).length(), wf * 1.56]
	var assises: Array = d.get("assises", [])
	d.erase("assises")
	return {"assises": assises, "mesh": F.maillage(d, mats), "vantail": F.maillage(v, mats), "portes": portes, "boites": boites, "seuils": seuils,
		"girouette": girouette, "ecrans": ecrans, "triangles": F.triangles(d)}


## Aménagement intérieur d'une caisse, dans la surface `sd` (couleurs de sommets) ; vitres et plafonnier dans leurs
## matières. Rend les boîtes de collision du plancher [[taille, centre]] : une seule boîte à plat, ou, sous des gradins,
## des marches de 0,35 m qui suivent chaque gradin (le piéton y monte : marches bien plus basses que sa marche maxi).
## Toutes les cotes d'aménagement sont ESTIMÉES (aucune source ne les donne) : pas des sièges, hauteurs d'assise, de
## dossier et d'appuie-tête, barres, porte-skis, porte-bagages, cloison et pupitre.
static func _amenagement(sd: F.Surf, d: Dictionary, r: Dictionary, rang: int, fm: float, y_c: float, y_w: float,
		y_plaf: float) -> Array:
	var c: Dictionary = cotes(r)
	var lc: float = r["longueur_caisse"]
	var w: float = float(r["largeur"]) * 0.5
	var yp: float = r["plancher"]
	var ep: float = 0.07
	var mur: float = w - ep - 0.02                  # dos des sièges côté baie
	var portes_f: Array = c["portes"]
	var c_par: Color = r["interieur"]
	var c_sol: Color = r["sol"]
	var c_sie: Color = r["sieges"]
	var c_at: Color = r["appuie_tete"]
	var bois: bool = bool(r["sieges_bois"])
	var c_bar: Color = r["barres"]
	var c_clo: Color = r["cloison"]
	var c_pied: Color = Color(0.20, 0.21, 0.23)
	var c_nez: Color = c_sol.lightened(0.45)       # nez de marche, clair
	var c_rack: Color = Color(0.68, 0.70, 0.72)
	var f_cl: float = lc - L_CABINE - 0.05          # cloison de la cabine de conduite
	# gradins : chaque carré de sièges sur un palier horizontal quand la voie monte de `gradins` (par mètre) vers le nez ;
	# le sens vient de la rampe moyenne du tracé et du rang de la caisse (nez vers le bout du tracé ou vers son début)
	var p: float = 0.0
	var pl: float = float(r["pente_ligne"]) * (1.0 if rang == 0 else -1.0)
	if float(r["gradins"]) > 0.0 and absf(pl) > 0.01:
		p = signf(pl) * float(r["gradins"])
	var y_bas: float = yp - 0.12 - absf(p) * 1.4     # dessous des gradins (sous le plancher)
	# couloir : bords [gauche, droite] ; places assises d'un côté [[x0, x1], …]
	var deux_un: bool = String(r["amenagement"]) == "2+1"
	var couloir: Array = [-0.22, 0.70] if deux_un else [-0.30, 0.30]
	var places: Array = []
	if deux_un:
		var xm: float = (-mur + float(couloir[0])) * 0.5
		places = [[-mur, xm], [xm, float(couloir[0])], [float(couloir[1]), mur]]
	else:
		for cote in [-1.0, 1.0]:
			var xa: float = cote * float(couloir[1])
			var xb: float = cote * mur
			var xmil: float = (xa + xb) * 0.5
			places.append([minf(xa, xmil), maxf(xa, xmil)])
			places.append([minf(xmil, xb), maxf(xmil, xb)])
	# salles : entre les plates-formes des portes, et jusqu'à la cloison de la cabine
	var salles: Array = []
	var fs: float = 0.45
	for fp in portes_f:
		salles.append([fs, float(fp) - L_PORTE * 0.5 - 0.25])
		fs = float(fp) + L_PORTE * 0.5 + 0.25
	salles.append([fs, f_cl - 0.10])
	var paliers: Array = []                          # [f0, f1, f de référence (palier à yp)]
	var y_rampe: float = y_plaf - 0.20                # main courante du plafond
	for sa in salles:
		var f0s: float = sa[0]
		var f1s: float = sa[1]
		var nb: int = int(floor((f1s - f0s) / 1.62))
		if nb < 1:
			continue
		var pas: float = (f1s - f0s) / nb
		for k in range(nb):
			var fa: float = f0s + k * pas
			var fb: float = fa + pas
			# (palier horizontal par yp en fr : son milieu, ou, pour celui du milieu de la caisse où se tient le piéton
			# monté à bord, au plus près de ses pieds — à moins de 0,1 m de yp, la tolérance du banc est de 0,3 m)
			var fr: float = clampf(fm, fa + pas * 0.25, fb - pas * 0.25) if fm > fa and fm < fb else (fa + fb) * 0.5
			paliers.append([fa, fb, fr])
			var ya: float = yp - p * (fa - fr)
			var yb: float = yp - p * (fb - fr)
			# (gradin un peu plus étroit que la caisse : son dessous reste caché derrière la jupe ; plinthe le long des parois)
			_coin(sd, c_sol, -w + 0.11, w - 0.11, fa, fb, ya, yb, y_bas, fm)
			if absf(p) > 0.0:
				for cp in [-1.0, 1.0]:
					_bf(sd, cp * (w - 0.12), cp * (w - ep), yp - 0.10, maxf(ya, yb) + 0.06, fa, fb, fm)
					F.teindre(sd, c_sol.darkened(0.3))
			if absf(p) > 0.0:
				# nez de marche, au bord haut du palier
				var fe: float = fa if p > 0.0 else fb
				_bf(sd, -w + ep, w - ep, maxf(ya, yb) - 0.02, maxf(ya, yb) + 0.006, fe, fe + (0.05 if p > 0.0 else -0.05), fm)
				F.teindre(sd, c_nez)
			# repère du palier : horizontal quand la caisse penche de la rampe nominale
			var xp: Transform3D = Transform3D(Basis(Vector3.RIGHT, -atan(p)), Vector3(0.0, yp, fm - fr))
			for rangee in [[fa, 1.0], [fb, -1.0]]:
				for pl2 in places:          # (places assises : SkieurJoueur._places_support)
					var se: float = float(rangee[1])
					(d.get_or_add("assises", []) as Array).append(xp * Transform3D(Basis(Vector3.UP, 0.0 if se > 0.0 else PI),
						Vector3((float(pl2[0]) + float(pl2[1])) * 0.5, 0.0, -(float(rangee[0]) - fr + se * 0.30))))
				_rangee(sd, xp, places, couloir, float(rangee[0]) - fr, float(rangee[1]), mur, c_sie, c_at, c_bar, c_pied, bois)
			# tablette sous la baie, entre les deux rangées
			for cote in [-1.0, 1.0]:
				_bt(sd, c_clo.darkened(0.25), xp, cote * mur, cote * (mur - 0.28), 0.70, 0.73, (fa + fb) * 0.5 - fr - 0.20, (fa + fb) * 0.5 - fr + 0.20)
			# barres verticales au bord du couloir, entre deux carrés
			if k > 0:
				for xc in couloir:
					F.cylindre(sd, Transform3D(Basis.IDENTITY, Vector3(float(xc), 0.0, fm - fa)), 0.018, 0.018, ya + 0.02, y_rampe, 8, 0)
					F.teindre(sd, c_bar)
		# main courante au plafond, au-dessus des bords du couloir ; plafonnier lumineux ; porte-bagages au-dessus des baies
		for xc2 in couloir:
			F.cylindre(sd, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(float(xc2), y_rampe, fm - f1s)), 0.016, 0.016, 0.0, f1s - f0s, 8, 0)
			F.teindre(sd, c_bar)
			for fq in [f0s + 0.3, (f0s + f1s) * 0.5, f1s - 0.3]:
				_bf(sd, float(xc2) - 0.012, float(xc2) + 0.012, y_rampe, y_plaf, fq - 0.012, fq + 0.012, fm)
				F.teindre(sd, c_bar)
		_bf(F.surf(d, "plafonnier"), -0.17, 0.17, y_plaf - 0.015, y_plaf, f0s + 0.15, f1s - 0.15, fm)
		for cote2 in [-1.0, 1.0]:
			_bf(sd, cote2 * (w - ep), cote2 * (w - ep - 0.34), y_w - 0.02, y_w + 0.005, f0s + 0.1, f1s - 0.1, fm)
			F.teindre(sd, c_rack)
			_bf(sd, cote2 * (w - ep - 0.34), cote2 * (w - ep - 0.36), y_w - 0.02, y_w + 0.06, f0s + 0.1, f1s - 0.1, fm)
			F.teindre(sd, c_rack)
	# plafond, d'un bout à l'autre
	_bf(sd, -w + ep, w - ep, y_plaf, y_plaf + 0.03, 0.0, lc - 0.45, fm)
	F.teindre(sd, c_par.lightened(0.25))
	# plancher à plat hors des gradins (plates-formes des portes, bouts, cabine)
	var plats: Array = []
	var f_p: float = -JEU - 0.05
	for pa in paliers:
		if float(pa[0]) > f_p + 0.001:
			plats.append([f_p, float(pa[0])])
		f_p = pa[1]
	plats.append([f_p, lc])
	for iv in plats:
		_bf(sd, -w + 0.02, w - 0.02, yp - 0.10, yp, maxf(float(iv[0]), 0.0), minf(float(iv[1]), lc - 0.30), fm)
		F.teindre(sd, c_sol)
		if absf(p) > 0.0:
			# (sous des gradins : la marche jusqu'au dessous des gradins, cachée derrière la jupe)
			_bf(sd, -w + 0.11, w - 0.11, y_bas, yp - 0.10, maxf(float(iv[0]), 0.0), minf(float(iv[1]), lc - L_NEZ), fm)
			F.teindre(sd, c_sol)
	# plates-formes : barre au milieu, barres près des portes, paravents vitrés et porte-skis contre eux
	for fp2 in portes_f:
		F.cylindre(sd, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, fm - float(fp2))), 0.020, 0.020, yp, y_plaf, 8, 0)
		F.teindre(sd, c_bar)
		for cote3 in [-1.0, 1.0]:
			for sens in [-1.0, 1.0]:
				var fbord: float = float(fp2) + sens * (L_PORTE * 0.5 + 0.25)
				F.cylindre(sd, Transform3D(Basis.IDENTITY, Vector3(cote3 * (mur - 0.60), 0.0, fm - (fbord - sens * 0.12))), 0.018, 0.018, yp, y_plaf, 8, 0)
				F.teindre(sd, c_bar)
				# paravent : vitre encadrée, de la paroi vers le couloir
				_bf(F.surf(d, "vitrage"), cote3 * mur, cote3 * (mur - 0.52), yp + 0.20, yp + 1.55, fbord - 0.012, fbord + 0.012, fm)
				_bf(sd, cote3 * mur, cote3 * (mur - 0.54), yp + 1.55, yp + 1.59, fbord - 0.02, fbord + 0.02, fm)
				F.teindre(sd, c_bar)
				_bf(sd, cote3 * (mur - 0.52), cote3 * (mur - 0.55), yp + 0.20, yp + 1.59, fbord - 0.02, fbord + 0.02, fm)
				F.teindre(sd, c_bar)
				# porte-skis côté plate-forme : deux traverses à encoches, des montants
				var fr2: float = fbord - sens * 0.16
				for yr in [yp + 0.30, yp + 1.30]:
					_bf(sd, cote3 * mur, cote3 * (mur - 0.46), yr, yr + 0.05, fr2 - 0.04, fr2 + 0.04, fm)
					F.teindre(sd, c_rack)
				for kx in range(5):
					var xr: float = cote3 * (mur - 0.04 - kx * 0.105)
					_bf(sd, xr - 0.008, xr + 0.008, yp + 0.30, yp + 1.35, fr2 - 0.05, fr2 + 0.05, fm)
					F.teindre(sd, c_rack.darkened(0.2))
	# cloison de la cabine : bas plein, haut vitré à meneaux, porte au milieu
	var y_v: float = yp + 1.05
	_bf(sd, -w + ep, w - ep, yp, y_v, f_cl - 0.03, f_cl + 0.03, fm)
	F.teindre(sd, c_clo)
	_bf(F.surf(d, "vitrage"), -w + ep, w - ep, y_v, y_plaf, f_cl - 0.01, f_cl + 0.01, fm)
	for xm2 in [-w + ep + 0.03, -0.40, 0.40, w - ep - 0.03]:
		_bf(sd, xm2 - 0.03, xm2 + 0.03, y_v, y_plaf, f_cl - 0.035, f_cl + 0.035, fm)
		F.teindre(sd, c_clo.darkened(0.2))
	_bf(sd, -w + ep, w - ep, y_v - 0.03, y_v + 0.02, f_cl - 0.04, f_cl + 0.04, fm)
	F.teindre(sd, c_clo.darkened(0.2))
	for xd in [-0.40, 0.40]:
		_bf(sd, xd - 0.02, xd + 0.02, yp, y_v, f_cl - 0.045, f_cl + 0.045, fm)
		F.teindre(sd, c_clo.darkened(0.35))
	_bf(sd, 0.25, 0.32, yp + 0.95, yp + 0.98, f_cl - 0.08, f_cl - 0.03, fm)
	F.teindre(sd, c_bar)
	# pupitre : meuble, plan incliné, deux écrans ; siège du conducteur
	_bf(sd, -w * 0.66, w * 0.66, yp, yp + 0.86, lc - 1.45, lc - 1.00, fm)
	F.teindre(sd, Color(0.17, 0.18, 0.20))
	var xpu: Transform3D = Transform3D(Basis(Vector3.RIGHT, -0.45), _p(0.0, yp + 0.86, lc - 1.45, fm))
	F.boite(sd, Vector3(-w * 0.66, 0.0, -0.50), Vector3(w * 0.66, 0.05, 0.0), xpu)
	F.teindre(sd, Color(0.12, 0.12, 0.13))
	for xe in [-0.30, 0.30]:
		F.boite(F.surf(d, "ecran"), Vector3(xe - 0.18, 0.052, -0.42), Vector3(xe + 0.18, 0.06, -0.14), xpu)
	var xsg: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, yp, fm - (lc - 1.95)))
	_rangee(sd, xsg, [[-0.25, 0.25]], [-0.25, 0.25], -0.25, 1.0, 0.25, c_sie.darkened(0.2), c_at.darkened(0.2), c_bar, c_pied)
	# collision du plancher
	var boites: Array = []
	if absf(p) <= 0.0:
		boites.append([Vector3(w * 2.0, 0.16, lc + JEU + 0.05), Vector3(0.0, yp - 0.08, fm - (lc - JEU - 0.05) * 0.5)])
		return boites
	for iv2 in plats:
		boites.append([Vector3(w * 2.0, 0.16, float(iv2[1]) - float(iv2[0])), Vector3(0.0, yp - 0.08, fm - (float(iv2[0]) + float(iv2[1])) * 0.5)])
	for pa2 in paliers:
		var n: int = int(ceil((float(pa2[1]) - float(pa2[0])) / 0.35))
		var lm: float = (float(pa2[1]) - float(pa2[0])) / n
		for km in range(n):
			var fc: float = float(pa2[0]) + (km + 0.5) * lm
			var yt: float = yp - p * (fc - float(pa2[2]))
			boites.append([Vector3(w * 2.0, 0.16, lm), Vector3(0.0, yt - 0.08, fm - fc)])
	return boites


## Une rangée de sièges dans le repère `x` d'un palier (y = 0 : le palier ; z = −(f − f de référence)) : dossier à
## `u` (f relatif), assise vers +f si `sens` > 0 ; une place par intervalle de `places`. Pied, assise, dossier
## incliné, appuie-tête, poignée au bord du couloir.
## `bois` : banquette à lattes de bois vernis (assise et dossier à claire-voie, sans appuie-tête), réservée aux voitures
## anciennes (Tramway du Mont-Blanc, Montenvers — retour d'essai du 16/12/2026) ; sinon siège rembourré moderne.
static func _rangee(sd: F.Surf, x: Transform3D, places: Array, couloir: Array, u: float, sens: float, mur: float,
		c_sie: Color, c_at: Color, c_bar: Color, c_pied: Color, bois: bool = false) -> void:
	var ua: float = u + sens * 0.04            # pied du dossier
	var xd: Transform3D = x * Transform3D(Basis(Vector3.RIGHT, sens * 0.17), Vector3(0.0, 0.44, -(ua + sens * 0.04)))
	for pl in places:
		var x0: float = float(pl[0]) + 0.015
		var x1: float = float(pl[1]) - 0.015
		if bois:
			# assise : cinq lattes le long de la rangée, jours de 2 cm ; dossier : cinq lattes, main courante de bois sombre
			for kl in range(5):
				var ul: float = ua + sens * (0.06 + kl * 0.088)
				_bt(sd, c_sie if kl % 2 == 0 else c_sie.darkened(0.08), x, x0, x1, 0.42, 0.45, ul, ul + sens * 0.068)
			_bt(sd, c_at, x, x0 + 0.03, x1 - 0.03, 0.36, 0.42, ua + sens * 0.10, ua + sens * 0.14)
			_bt(sd, c_at, x, x0 + 0.03, x1 - 0.03, 0.36, 0.42, ua + sens * 0.42, ua + sens * 0.46)
			for kd in range(5):
				var yl: float = 0.06 + kd * 0.12
				F.boite(sd, Vector3(x0, yl, -0.015), Vector3(x1, yl + 0.085, 0.015), xd)
				F.teindre(sd, c_sie if kd % 2 == 0 else c_sie.darkened(0.08))
			for xm in [x0, x1 - 0.04]:
				F.boite(sd, Vector3(xm, 0.0, 0.015), Vector3(xm + 0.04, 0.70, 0.045), xd)
				F.teindre(sd, c_at)
			F.boite(sd, Vector3(x0, 0.66, -0.025), Vector3(x1, 0.72, 0.035), xd)
			F.teindre(sd, c_at)
			continue
		_bt(sd, c_sie, x, x0, x1, 0.38, 0.47, ua + sens * 0.06, ua + sens * 0.50)
		_bt(sd, c_sie.darkened(0.15), x, x0 + 0.02, x1 - 0.02, 0.36, 0.38, ua + sens * 0.10, ua + sens * 0.46)
		F.boite(sd, Vector3(x0, 0.0, -0.045), Vector3(x1, 0.60, 0.045), xd)
		F.teindre(sd, c_sie)
		F.boite(sd, Vector3(x0 + 0.06, 0.60, -0.05), Vector3(x1 - 0.06, 0.82, 0.05), xd)
		F.teindre(sd, c_at)
		# poignée en haut du dossier, côté couloir
		for xc in couloir:
			if absf(float(pl[0]) - float(xc)) < 0.05 or absf(float(pl[1]) - float(xc)) < 0.05:
				var xg: float = clampf(float(xc), x0 + 0.05, x1 - 0.05)
				F.boite(sd, Vector3(xg - 0.10, 0.82, -0.02), Vector3(xg + 0.10, 0.85, 0.02), xd)
				F.teindre(sd, c_bar)
	# pied, pour chaque groupe contigu de places
	var g0: float = INF
	var g1: float = -INF
	var groupes: Array = []
	for pl2 in places:
		if float(pl2[0]) > g1 + 0.05 and g1 > -INF:
			groupes.append([g0, g1])
			g0 = INF
		g0 = minf(g0, float(pl2[0]))
		g1 = maxf(g1, float(pl2[1]))
	groupes.append([g0, g1])
	for g in groupes:
		_bt(sd, c_pied, x, float(g[0]) + 0.12, float(g[1]) - 0.12, 0.0, 0.37, ua + sens * 0.18, ua + sens * 0.36)


## Boîte dans le repère `x` d'un palier : x, y, et u = f − f de référence (z = −u).
static func _bt(sd: F.Surf, col: Color, x: Transform3D, x0: float, x1: float, y0: float, y1: float, u0: float, u1: float) -> void:
	F.boite(sd, Vector3(minf(x0, x1), y0, -maxf(u0, u1)), Vector3(maxf(x0, x1), y1, -minf(u0, u1)), x)
	F.teindre(sd, col)


## Gradin : dessus incliné (y0 en f0, y1 en f1), dessous plat à y_bas ; faces du dessus, des côtés et des bouts.
static func _coin(sd: F.Surf, col: Color, x0: float, x1: float, f0: float, f1: float, y0: float, y1: float, y_bas: float,
		fm: float) -> void:
	var a0: Vector3 = _p(x0, y0, f0, fm)
	var a1: Vector3 = _p(x0, y1, f1, fm)
	var b0: Vector3 = _p(x1, y0, f0, fm)
	var b1: Vector3 = _p(x1, y1, f1, fm)
	F.quad_vers(sd, a0, a1, b1, b0, Vector3.UP)
	F.quad_vers(sd, a0, b0, _p(x1, y_bas, f0, fm), _p(x0, y_bas, f0, fm), Vector3.BACK)
	F.quad_vers(sd, a1, b1, _p(x1, y_bas, f1, fm), _p(x0, y_bas, f1, fm), Vector3.FORWARD)
	F.quad_vers(sd, a0, a1, _p(x0, y_bas, f1, fm), _p(x0, y_bas, f0, fm), Vector3.LEFT)
	F.quad_vers(sd, b0, b1, _p(x1, y_bas, f1, fm), _p(x1, y_bas, f0, fm), Vector3.RIGHT)
	F.teindre(sd, col)


## Point (x, y) à l'abscisse f de la caisse, dans son repère.
static func _p(x: float, y: float, f: float, fm: float) -> Vector3:
	return Vector3(x, y, fm - f)


## Point du profil sur une section du nez [f, resserrement en x, recul du haut] : le haut recule (pare-brise incliné).
static func _p_nez(q: Vector2, section: Array, cote: float, y_c: float, h: float, fm: float) -> Vector3:
	var recul: float = float(section[2]) * clampf((q.y - y_c + 0.15) / maxf(h - y_c, 0.1), 0.0, 1.0)
	var serre: float = lerpf(1.0, float(section[1]), clampf(1.0 - (q.y - h) * 0.0, 0.0, 1.0))
	return Vector3(cote * q.x * serre, q.y, fm - (float(section[0]) - recul))


## Boîte entre deux abscisses de la caisse.
static func _bf(s: RefCounted, x0: float, x1: float, y0: float, y1: float, f0: float, f1: float, fm: float) -> void:
	F.boite(s, Vector3(minf(x0, x1), y0, fm - maxf(f0, f1)), Vector3(maxf(x0, x1), y1, fm - minf(f0, f1)))


## Boîte donnée en z du repère de la caisse.
static func _bf_z(s: RefCounted, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	F.boite(s, Vector3(minf(x0, x1), y0, minf(z0, z1)), Vector3(maxf(x0, x1), y1, maxf(z0, z1)))


## Barre de section l × e entre deux points.
static func _poutre(s: RefCounted, a: Vector3, b: Vector3, l: float, e: float) -> void:
	var axe: Vector3 = b - a
	var lg: float = axe.length()
	if lg < 1e-4:
		return
	var ay: Vector3 = axe / lg
	var ax: Vector3 = ay.cross(Vector3.BACK if absf(ay.z) < 0.9 else Vector3.RIGHT).normalized()
	var az: Vector3 = ax.cross(ay)
	F.boite(s, Vector3(-l * 0.5, 0.0, -e * 0.5), Vector3(l * 0.5, lg, e * 0.5), Transform3D(Basis(ax, ay, az), a))
