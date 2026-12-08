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
		"filet": Color(0.80, 0.81, 0.82), "vitrage": Color(0.06, 0.08, 0.10, 0.55), "interieur": Color(0.82, 0.81, 0.78),
		"sieges": Color(0.22, 0.26, 0.34), "sol": Color(0.26, 0.27, 0.29)}
	for k in d:
		r[k] = d[k]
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
	m["vitrage"] = F.matiere(r["vitrage"], 0.05, 0.4)
	m["interieur"] = F.matiere(r["interieur"], 0.85)
	m["sieges"] = F.matiere(r["sieges"], 0.9)
	m["sol"] = F.matiere(r["sol"], 0.9)
	m["noir"] = F.matiere(Color(0.05, 0.05, 0.06), 0.6, 0.2)
	m["acier"] = F.matiere(Color(0.33, 0.33, 0.35), 0.5, 0.7)
	m["barre"] = F.matiere(Color(0.92, 0.74, 0.10), 0.4, 0.3)
	m["phare"] = F.matiere(Color(1.0, 0.97, 0.88), 0.3, 0.0, 2.5)
	m["feu"] = F.matiere(Color(0.85, 0.06, 0.04), 0.3, 0.0, 1.2)
	m["affichage"] = F.matiere(Color(0.02, 0.02, 0.02), 0.4)
	return m


## Demi-profil en travers de la caisse (côté droit, de bas en haut) : [points, matière de chaque segment].
static func _profil(r: Dictionary) -> Array:
	var w: float = float(r["largeur"]) * 0.5
	var h: float = r["hauteur"]
	var yp: float = r["plancher"]
	var y_c: float = yp + 0.82                      # appui des baies
	var y_w: float = h - 0.92                       # haut des baies
	var y_e: float = h - 0.40                       # rive du toit
	return [PackedVector2Array([Vector2(w - 0.10, 0.26), Vector2(w, yp), Vector2(w, y_c), Vector2(w, y_w), Vector2(w - 0.07, y_e),
		Vector2(w * 0.80, h - 0.10), Vector2(w * 0.42, h), Vector2(0.0, h + 0.02)]),
		["bas", "caisse", "vitrage", "caisse", "toit", "toit", "toit"], y_c, y_w, y_e]


## Modèle d'une caisse : {mesh, vantail (un vantail de porte), portes [[position fermée, sens d'ouverture]],
## boites [[taille, centre]] et seuils [[taille, centre]] pour le corps de collision, girouette [Transform3D, texte]}.
static func caisse(r: Dictionary, pantographes: int) -> Dictionary:
	var mats: Dictionary = _matieres(r)
	var d: Dictionary = {}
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
			F.quad_vers(F.surf(d, "interieur"), _p(cote * (w - ep), yp, iv[0], fm), _p(cote * (w - ep), yp, iv[1], fm),
				_p(cote * (w - ep), y_c, iv[1], fm), _p(cote * (w - ep), y_c, iv[0], fm), -dehors)
			_bf(F.surf(d, "interieur"), cote * (w - ep), cote * w, y_c - 0.03, y_c, iv[0], iv[1], fm)
			_bf(F.surf(d, "filet"), cote * w, cote * (w + 0.012), y_c - 0.04, y_c, iv[0], iv[1], fm)
			_bf(F.surf(d, "filet"), cote * w, cote * (w + 0.012), y_w, y_w + 0.04, iv[0], iv[1], fm)
			var nb: int = maxi(int(round((float(iv[1]) - float(iv[0])) / 1.9)), 1)
			for k in range(nb + 1):
				var fk: float = clampf(lerpf(iv[0], iv[1], float(k) / nb), float(iv[0]) + 0.05, float(iv[1]) - 0.05)
				_bf(F.surf(d, "noir"), cote * (w - ep), cote * (w + 0.005), y_c, y_w, fk - 0.05, fk + 0.05, fm)
		# linteau au-dessus des portes : déjà la rive (segment 3) ; montant dedans, du haut des baies au plafond
		F.quad_vers(F.surf(d, "interieur"), _p(cote * (w - ep), y_w, 0.0, fm), _p(cote * (w - ep), y_w, f_nez, fm),
			_p(cote * (w - ep), y_plaf, f_nez, fm), _p(cote * (w - ep), y_plaf, 0.0, fm), -dehors)

	# --- nez : sections resserrées, pare-brise incliné ---------------------------------------------------------------
	var sections: Array = [[f_nez, 1.0, 0.0], [f_nez + 0.75, 0.975, 0.10], [f_nez + 1.35, 0.91, 0.34], [lc, 0.80, 0.55]]
	for i in range(sections.size() - 1):
		for cote in [-1.0, 1.0]:
			for j in range(prof.size() - 1):
				var q: Array = []
				for e in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					q.append(_p_nez(prof[e[1]], sections[e[0]], cote, y_c, h, fm))
				var milieu: Vector3 = ((q[0] as Vector3) + (q[2] as Vector3)) * 0.5
				F.quad_vers(F.surf(d, mat_seg[j] if j < 4 else "caisse"), q[0], q[1], q[2], q[3], Vector3(cote, 0.0, 0.0) + Vector3(0.0, 0.6 if j >= 4 else 0.0, 0.0)
					+ Vector3(0.0, 0.0, -0.2) + Vector3(milieu.x, 0.0, 0.0) * 0.01)
	var face: Array = sections[sections.size() - 1]
	var mat_face: Array = ["bas", "caisse", "vitrage", "caisse", "caisse", "caisse", "caisse"]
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
		_bf(F.surf(d, "interieur"), cote * lp, cote * (lp + 0.05), yp, hp, -JEU, 0.02, fm)
		# soufflet : plis sombres de pleine section, autour du passage
		for pli in range(3):
			var fpl: float = -JEU + JEU * pli / 3.0
			_bf(F.surf(d, "noir"), cote * (w - 0.16 - 0.03 * (pli % 2)), cote * (w - 0.10 - 0.03 * (pli % 2)), 0.42, y_e - 0.06, fpl, fpl + JEU / 3.0 + 0.005, fm)
	_bf(F.surf(d, "bas"), -lp, lp, hp, y_e, 0.0, 0.06, fm)
	_bf(F.surf(d, "interieur"), -lp - 0.05, lp + 0.05, hp, hp + 0.05, -JEU, 0.02, fm)
	_bf(F.surf(d, "noir"), -w + 0.10, w - 0.10, y_e - 0.12, y_e - 0.06, -JEU, 0.0, fm)
	_bf(F.surf(d, "noir"), -w + 0.10, w - 0.10, 0.42, 0.48, -JEU, 0.0, fm)
	_bf(F.surf(d, "sol"), -lp - 0.05, lp + 0.05, yp - 0.10, yp, -JEU, 0.02, fm)

	# --- plancher, plafond, châssis, toiture ---------------------------------------------------------------------------
	_bf(F.surf(d, "sol"), -w + 0.02, w - 0.02, yp - 0.10, yp, 0.0, lc - 0.30, fm)
	_bf(F.surf(d, "interieur"), -w + ep, w - ep, y_plaf, y_plaf + 0.03, 0.0, lc - 0.45, fm)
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

	# --- aménagement : banquettes en vis-à-vis de part et d'autre du couloir, barres aux portes, pupitre ---------------
	var salles: Array = []
	var fs: float = 0.45
	for fp3 in portes_f:
		salles.append([fs, float(fp3) - L_PORTE * 0.5 - 0.25])
		fs = float(fp3) + L_PORTE * 0.5 + 0.25
	salles.append([fs, lc - L_CABINE - 0.15])
	for sa in salles:
		var lg: float = float(sa[1]) - float(sa[0])
		var nbaies: int = int(floor(lg / 1.65))
		if nbaies < 1:
			continue
		var pas_b: float = lg / nbaies
		for kb in range(nbaies):
			var fa: float = float(sa[0]) + kb * pas_b
			for cote in [-1.0, 1.0]:
				var x0: float = cote * 0.34
				var x1: float = cote * (w - ep - 0.02)
				for dos in [[fa + 0.04, fa + 0.12, fa + 0.12, fa + 0.56], [fa + pas_b - 0.12, fa + pas_b - 0.04, fa + pas_b - 0.56, fa + pas_b - 0.12]]:
					_bf(F.surf(d, "sieges"), x0, x1, yp + 0.44, yp + 1.16, dos[0], dos[1], fm)
					_bf(F.surf(d, "sieges"), x0, x1, yp + 0.36, yp + 0.46, dos[2], dos[3], fm)
					_bf(F.surf(d, "acier"), cote * (w - ep - 0.30), cote * (w - ep - 0.10), yp, yp + 0.36, minf(dos[2], dos[3]) + 0.10, maxf(dos[2], dos[3]) - 0.10, fm)
	for fp4 in portes_f:
		for cote in [-1.0, 1.0]:
			for df2 in [-L_PORTE * 0.5 - 0.10, L_PORTE * 0.5 + 0.10]:
				F.cylindre(F.surf(d, "barre"), Transform3D(Basis.IDENTITY, Vector3(cote * (w - 0.42), 0.0, fm - float(fp4) - df2)),
					0.018, 0.018, yp, y_plaf, 8, 0)
	_bf(F.surf(d, "noir"), -w * 0.62, w * 0.62, yp + 0.72, yp + 0.98, lc - 1.50, lc - 1.02, fm)
	_bf(F.surf(d, "sieges"), -0.24, 0.24, yp + 0.42, yp + 0.52, lc - 2.15, lc - 1.70, fm)
	_bf(F.surf(d, "sieges"), -0.24, 0.24, yp + 0.50, yp + 1.20, lc - 2.22, lc - 2.14, fm)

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
	var boites: Array = [[Vector3(w * 2.0, 0.16, lc + JEU + 0.05), Vector3(0.0, yp - 0.08, fm - (lc - JEU - 0.05) * 0.5)],
		[Vector3(w * 2.0, 0.10, lc), Vector3(0.0, y_plaf + 0.05, fm - lc * 0.5)],
		[Vector3(w * 1.7, hc, 0.12), Vector3(0.0, yc, fm - lc + 0.62)]]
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
			String(r["girouette"]), (g1 - g0).length()]
	return {"mesh": F.maillage(d, mats), "vantail": F.maillage(v, mats), "portes": portes, "boites": boites, "seuils": seuils,
		"girouette": girouette, "triangles": F.triangles(d)}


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
