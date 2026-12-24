extends RefCounted
## Trains d'une station (annexe `trains.json` du paquet, écrite par outils/releve_trains.py) : lue et contrôlée ici,
## champ par champ, avant que rien n'en soit dessiné. Une ligne mal formée est écartée, pas corrigée.
##   {"trains": [{"cle", "nom", "cremaillere", "ecartement", "trace": [[x, z, y], …],
##                "arrets": [{"nom", "d", "batiment", "desservi" (false : arrêt fermé), "caverne" (trains_caverne.gd)}],
##                "tunnels": [[d0, d1], …], "ponts": [[d0, d1], …], "viaducs": [[d0, d1], …] (ponts de maçonnerie à arches),
##                "rame": {dimensions, couleurs, girouette, pantographes, aménagement}, "catenaire": {fils, hauteur, ecart, portee}}]}
## « rame » et « catenaire » sont facultatifs (outils/completer_station.py) : chaque champ est borné, les autres ignorés.

const FICHIER: String = "trains.json"
const TAILLE_MAX: int = 4 * 1024 * 1024
const LIGNES_MAX: int = 16
const POINTS_MAX: int = 20000
const ARRETS_MAX: int = 64
const OUVRAGES_MAX: int = 512
const BORNE_XZ: float = 100000.0
const BORNE_Y: Vector2 = Vector2(-500.0, 9000.0)
const LONGUEUR_MINI: float = 300.0


static func _nombre(v: Variant, lo: float, hi: float) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and float(v) >= lo and float(v) <= hi


static func _cle_valide(c: String) -> bool:
	if c.is_empty() or c.length() > 60:
		return false
	for k in range(c.length()):
		var o: int = c.unicode_at(k)
		if not ((o >= 97 and o <= 122) or (o >= 48 and o <= 57) or o == 95):
			return false
	return true


## Intervalles [d0, d1] le long de la voie, bornés à sa longueur ; null si la liste est mal formée.
static func _intervalles(v: Variant, longueur: float) -> Variant:
	var out: Array = []
	if v == null:
		return out
	if not (v is Array) or (v as Array).size() > OUVRAGES_MAX:
		return null
	for e in (v as Array):
		if not (e is Array) or (e as Array).size() != 2 or not _nombre(e[0], -1.0, 1e6) or not _nombre(e[1], -1.0, 1e6):
			return null
		var d0: float = clampf(float(e[0]), 0.0, longueur)
		var d1: float = clampf(float(e[1]), 0.0, longueur)
		if d1 > d0:
			out.append(Vector2(d0, d1))
	return out


## Lignes contrôlées : [{cle, nom, cremaillere (bool), ecartement (m), points (PackedVector3Array, monde),
## longueur (m, en plan), arrets [{nom, d}], tunnels [Vector2], ponts [Vector2]}]. [] sans annexe.
static func lire() -> Array:
	var lignes: Array = []
	if DonneesStation.fichiers == null:
		return lignes
	var brut: PackedByteArray = DonneesStation.octets(FICHIER, "")
	if brut.is_empty() or brut.size() > TAILLE_MAX:
		return lignes
	var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not (lu is Dictionary) or not ((lu as Dictionary).get("trains") is Array):
		push_error("Trains : annexe mal formée, ignorée")
		return lignes
	var cles: Dictionary = {}
	for t in ((lu as Dictionary)["trains"] as Array).slice(0, LIGNES_MAX):
		var l: Variant = _ligne(t)
		if l == null or cles.has(l["cle"]):
			push_error("Trains : une ligne mal formée écartée")
			continue
		cles[l["cle"]] = true
		lignes.append(l)
	return lignes


## Points (à plat, x z) des arrêts nommés de chaque ligne : le décor n'y pose pas de bâtiment de la
## carte (la gare du train y est dessinée ; sinon doublon — même règle qu'aux gares des remontées).
static func points_gares() -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for l in lire():
		var pts: PackedVector3Array = l["points"]
		var ds: Array = []
		for a in l["arrets"]:
			ds.append(float(a["d"]))
		for d in ds:
			var cumul: float = 0.0
			for k in range(1, pts.size()):
				var pas: float = Vector2(pts[k].x - pts[k - 1].x, pts[k].z - pts[k - 1].z).length()
				if cumul + pas >= d or k == pts.size() - 1:
					var q: Vector3 = pts[k - 1].lerp(pts[k], clampf((d - cumul) / maxf(pas, 0.001), 0.0, 1.0))
					out.append(Vector2(q.x, q.z))
					break
				cumul += pas
	return out


static func _ligne(t: Variant) -> Variant:
	if not (t is Dictionary):
		return null
	var d: Dictionary = t
	if not (d.get("cle") is String) or not _cle_valide(d["cle"]) or not (d.get("trace") is Array):
		return null
	var trace: Array = d["trace"]
	if trace.size() < 2 or trace.size() > POINTS_MAX:
		return null
	var pts: PackedVector3Array = PackedVector3Array()
	var longueur: float = 0.0
	for q in trace:
		if not (q is Array) or (q as Array).size() != 3 or not _nombre(q[0], -BORNE_XZ, BORNE_XZ) \
				or not _nombre(q[1], -BORNE_XZ, BORNE_XZ) or not _nombre(q[2], BORNE_Y.x, BORNE_Y.y):
			return null
		var p: Vector3 = Vector3(float(q[0]), float(q[2]), float(q[1]))
		if not pts.is_empty():
			var pas: float = Vector2(p.x - pts[pts.size() - 1].x, p.z - pts[pts.size() - 1].z).length()
			if pas < 0.01:
				continue
			longueur += pas
		pts.append(p)
	if pts.size() < 2 or longueur < LONGUEUR_MINI:
		return null
	var arrets: Array = []
	if d.get("arrets") is Array:
		for a in (d["arrets"] as Array).slice(0, ARRETS_MAX):
			if a is Dictionary and (a as Dictionary).get("nom") is String and _nombre((a as Dictionary).get("d"), -1.0, 1e6):
				# (« batiment » : false — la gare est dessinée à part, en édifice : pas de bâtiment générique ; « pavillon » :
				# petit pavillon de bois peint à la place du bâtiment ou de l'abri, trains_domaine._pavillon)
				arrets.append({"nom": String(a["nom"]).left(60), "d": clampf(float(a["d"]), 0.0, longueur),
					"batiment": "pavillon" if str((a as Dictionary).get("batiment")) == "pavillon" else str((a as Dictionary).get("batiment", true)) != "false"})
				# (« desservi » : false — arrêt fermé, gardé pour mémoire : les rames n'y marquent plus l'arrêt ;
				# « caverne » : salle creusée autour d'un arrêt en tunnel, trains_caverne.gd)
				if str((a as Dictionary).get("desservi", true)) == "false":
					arrets[arrets.size() - 1]["desservi"] = false
				var cav: Dictionary = _caverne((a as Dictionary).get("caverne"))
				if not cav.is_empty():
					arrets[arrets.size() - 1]["caverne"] = cav
	var tunnels: Variant = _intervalles(d.get("tunnels"), longueur)
	var ponts: Variant = _intervalles(d.get("ponts"), longueur)
	if tunnels == null or ponts == null:
		return null
	# (facultatif : mal formé, il est oublié — les ponts restent dessinés comme tels)
	var viaducs: Variant = _intervalles(d.get("viaducs"), longueur)
	if viaducs == null:
		viaducs = []
	var ecartement: float = 1.0
	if _nombre(d.get("ecartement"), 500.0, 1700.0):
		ecartement = float(d["ecartement"]) / 1000.0
	var catenaire: Dictionary = _catenaire(d.get("catenaire"))
	var rame: Dictionary = _rame(d.get("rame"))
	rame["ecartement"] = ecartement
	# rampe moyenne du tracé, signée (montée par mètre en allant vers son bout) : le sens des gradins du plancher
	rame["pente_ligne"] = clampf((pts[pts.size() - 1].y - pts[0].y) / longueur, -0.5, 0.5)
	if not catenaire.is_empty():
		rame["hauteur_fil"] = catenaire["hauteur"]
		rame["ecart_fils"] = catenaire["ecart"] if int(catenaire["fils"]) == 2 else 0.0
	return {"rame": rame, "catenaire": catenaire,
		"cle": String(d["cle"]), "nom": String(d.get("nom", "Train")).left(80) if d.get("nom") is String else "Train",
		"cremaillere": d.get("cremaillere") is String and not String(d["cremaillere"]).is_empty(),
		"ecartement": ecartement, "points": pts, "longueur": longueur, "arrets": arrets, "tunnels": tunnels, "ponts": ponts, "viaducs": viaducs}


## Caverne d'un arrêt en tunnel (trains_caverne.gd) : champs bornés, valeurs par défaut ESTIMÉES ; {} si ce n'en est pas une.
static func _caverne(v: Variant) -> Dictionary:
	if not (v is Dictionary):
		return {}
	var c: Dictionary = v
	var out: Dictionary = {"cote": 0.0, "largeur_quai": 5.0, "hauteur": 6.5, "voies": 1}
	if _nombre(c.get("cote"), -1.0, 1.0):
		out["cote"] = signf(float(c["cote"]))
	if _nombre(c.get("largeur_quai"), 2.6, 12.0):
		out["largeur_quai"] = float(c["largeur_quai"])
	if _nombre(c.get("hauteur"), 5.6, 14.0):
		out["hauteur"] = float(c["hauteur"])
	if _nombre(c.get("voies"), 1.0, 2.0):
		out["voies"] = int(c["voies"])
	var issue: Variant = c.get("issue")
	if issue is Array and (issue as Array).size() == 2 and _nombre(issue[0], -60.0, 60.0) and _nombre(issue[1], -60.0, 60.0) \
			and float(issue[1]) - float(issue[0]) >= 1.2:
		out["issue"] = Vector2(float(issue[0]), float(issue[1]))
	var b: Variant = c.get("baies")
	if b is Dictionary and _nombre((b as Dictionary).get("n"), 1.0, 6.0):
		var baies: Dictionary = {"n": int(b["n"]), "largeur": 4.0, "hauteur": 2.8, "pas": 7.0}
		for champ in [["largeur", 1.5, 8.0], ["hauteur", 2.2, 4.0], ["pas", 3.0, 20.0]]:
			if _nombre((b as Dictionary).get(champ[0]), float(champ[1]), float(champ[2])):
				baies[champ[0]] = float(b[champ[0]])
		baies["pas"] = maxf(float(baies["pas"]), float(baies["largeur"]) + 1.0)
		var pr: Variant = (b as Dictionary).get("profondeur")
		if _nombre(pr, 2.0, 60.0):
			var tous: Array = []
			tous.resize(int(baies["n"]))
			tous.fill(float(pr))
			baies["profondeur"] = tous
		elif pr is Array and (pr as Array).size() == int(baies["n"]):
			var bon: bool = true
			for vp in (pr as Array):
				bon = bon and _nombre(vp, 2.0, 60.0)
			if bon:
				baies["profondeur"] = (pr as Array).duplicate()
		out["baies"] = baies
	return out


const BORNES_RAME: Dictionary = {"longueur_caisse": Vector2(9.0, 26.0), "largeur": Vector2(2.2, 3.2), "hauteur": Vector2(3.0, 4.3),
	"plancher": Vector2(0.3, 1.3), "pantographes": Vector2(0.0, 4.0), "vitesse_kmh": Vector2(5.0, 120.0),
	"allege": Vector2(0.45, 1.0), "gradins": Vector2(0.0, 0.30)}
const COULEURS_RAME: Array = ["caisse", "bas", "toit", "filet", "vitrage", "interieur", "sieges", "sol",
	"haut", "caisse_2", "appuie_tete", "barres", "cloison", "montants"]
const AMENAGEMENTS: Array = ["2+2", "2+1"]


## Description d'une rame : seuls les champs connus, bornés ; une valeur hors bornes est ignorée (valeur par défaut).
static func _rame(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not (v is Dictionary):
		return out
	var d: Dictionary = v
	for k in BORNES_RAME:
		if _nombre(d.get(k), (BORNES_RAME[k] as Vector2).x, (BORNES_RAME[k] as Vector2).y):
			out[k] = int(d[k]) if k == "pantographes" else float(d[k])
	for k in COULEURS_RAME:
		var c: Variant = _couleur(d.get(k))
		if c != null:
			out[k] = c
	if d.get("sieges_bois") is bool:
		out["sieges_bois"] = bool(d["sieges_bois"])
	if d.get("amenagement") in AMENAGEMENTS:
		out["amenagement"] = String(d["amenagement"])
	if d.get("girouette") is String:
		var txt: String = ""
		for i in range(mini(String(d["girouette"]).length(), 24)):
			var o: int = String(d["girouette"]).unicode_at(i)
			if (o >= 65 and o <= 90) or (o >= 97 and o <= 122) or (o >= 48 and o <= 57) or o == 32 or o == 45:
				txt += char(o)
		out["girouette"] = txt
	# terminus hors du relevé, par sens (« vers_debut », « vers_fin ») : le nom du lieu où va le train quand le bout de
	# la ligne relevée n'est pas une gare (affichage des départs, affichage_gares.gd) ; texte simple, 40 caractères
	for k2 in ["vers_debut", "vers_fin"]:
		if d.get(k2) is String:
			out[k2] = String(d[k2]).strip_edges().left(40)
	return out


## Couleur [r, v, b] ou [r, v, b, a], composantes de 0 à 1 ; null sinon.
static func _couleur(v: Variant) -> Variant:
	if not (v is Array) or (v as Array).size() < 3 or (v as Array).size() > 4:
		return null
	for x in (v as Array):
		if not _nombre(x, 0.0, 1.0):
			return null
	return Color(float(v[0]), float(v[1]), float(v[2]), float(v[3]) if (v as Array).size() == 4 else 1.0)


## Ligne de contact : {fils (1 ou 2), hauteur, ecart, portee, poteaux_bois (« poteaux » : « bois »)}, ou {} sans ligne de contact.
static func _catenaire(v: Variant) -> Dictionary:
	if not (v is Dictionary) or not _nombre((v as Dictionary).get("fils"), 1.0, 2.0):
		return {}
	var d: Dictionary = v
	return {"fils": int(d["fils"]), "poteaux_bois": str(d.get("poteaux")) == "bois",
		"hauteur": float(d["hauteur"]) if _nombre(d.get("hauteur"), 3.8, 7.0) else 4.6,
		"ecart": float(d["ecart"]) if _nombre(d.get("ecart"), 0.2, 1.6) else 0.9,
		"portee": float(d["portee"]) if _nombre(d.get("portee"), 15.0, 80.0) else 35.0}
