## Signalisation des remontées (PanneauxRemontees), 21/12/2026.
## Contrôle, sans écran : construit des lignes de la station ouverte, sur leur profil de données (relief exclu), au plus
## --parmi=N (défaut 3) par famille, et vérifie chaque plaque : côté et sens, hauteur des yeux, distance annoncée, gabarit.
##   godot --headless --path moteur -s cimes/banc_panneaux_remontees.gd -- [--station=X.cimes] [--parmi=N]
##   --pentes : recense seulement les téléskis débrayables à passage raide, par seuil de pente
## Images : une ligne d'essai (--famille=F, --constructeur=C, --virage), vues des plaques données par genre.
##   … -s cimes/banc_panneaux_remontees.gd -- SORTIE.png --famille=perche_enrouleur --vues=slalom:4,arrivee:6,lachez:7
##   (genre:recul[:décalage latéral[:hauteur]] ; « mat » : un mât de directions d'essai ; « atlas » : la texture)
## Code 1 et « ÉCART » par défaut trouvé.
extends SceneTree

const Pan: GDScript = preload("res://scripts/panneaux_remontees.gd")
const Atlas: GDScript = preload("res://scripts/panneaux_atlas.gd")
const Matelas: GDScript = preload("res://scripts/matelas_pylone.gd")
var _ecarts: int = 0
var _sortie: String = ""
var _vues: PackedStringArray = PackedStringArray()
var _lg: LigneRemontee = null
var _cam: Camera3D = null
var _f: int = 0
var _k: int = 0
var _mat: RefCounted = null
var _journal: Journal = Journal.new()


## Erreurs du moteur (« caller thread », SCRIPT ERROR) : le banc échoue s'il en passe une, de n'importe quel fil.
class Journal extends Logger:
	var fautes: PackedStringArray = PackedStringArray()
	var verrou: Mutex = Mutex.new()

	func _log_error(_fonction: String, fichier: String, ligne: int, code: String, raison: String, _editeur: bool,
			genre: int, _piles: Array[ScriptBacktrace]) -> void:
		var t: String = raison if raison != "" else code
		if genre == Logger.ERROR_TYPE_SCRIPT or t.contains("caller thread"):
			verrou.lock()
			fautes.append("%s (%s:%d)" % [t, fichier, ligne])
			verrou.unlock()


static func _plaques(lg: LigneRemontee) -> Array:
	return lg.panneaux[0] if lg.panneaux.size() == 4 else []


func _fautes() -> int:
	for t in _journal.fautes:
		print("ÉCART erreur du moteur : ", t)
	return _journal.fautes.size()


func _arg(nom: String, defaut: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % nom):
			return a.trim_prefix("--%s=" % nom)
	return defaut


func _initialize() -> void:
	OS.add_logger(_journal)
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_sortie = a
	if _arg("station", "") != "":
		_porte = (load("res://cimes/porte.gd") as GDScript).new()
		if _porte.code_refus != "":
			print("ÉCART station refusée : ", _porte.code_refus)
			quit(1)
			return
	if "--pentes" in OS.get_cmdline_user_args():
		_pentes()
		return
	if _sortie == "":
		_controle()
	else:
		_images()


var _porte: Object = null


## Recensement, sans rien construire : téléskis à perches débrayables et pylônes qui reçoivent « forte pente », par seuil.
func _pentes() -> void:
	var n: int = 0
	var par: Dictionary = {}
	for D in RemonteesDonnees.LIGNES:
		if String(D["famille"]) != "perche_debrayable":
			continue
		n += 1
		var prof: PackedVector2Array = PackedVector2Array()
		for e in D["profil"]:
			prof.append(Vector2(float(e[0]), float(e[1])))
		var lg: LigneRemontee = LigneRemontee.new()
		lg.profil = prof
		var L: float = prof[-1].x
		var t: String = ""
		for s in [0.35, 0.40, 0.45, 0.50, 0.55]:
			var R: Array = Pan.passages_raides(lg.terrain, L, s)
			var P: Dictionary = Pan.pylones_raides(D["pylones"], R)
			var c: Array = par.get(s, [0, 0, 0])
			par[s] = [c[0] + (1 if not P.is_empty() else 0), c[1] + P.size(), c[2] + R.size() - P.size()]
			if s == Pan.PENTE_RAIDE:
				for i in P:
					t += " · pylône %d à %.0f m : %.0f %% sur %.0f m, à %.0f m" % [i + 1, D["pylones"][i]["d"], P[i][2] * 100.0, P[i][1] - P[i][0], P[i][0]]
		print("PENTE %s : %.0f m, moyenne %.0f %%%s" % [D["nom"], L, (prof[-1].y - prof[0].y) / L * 100.0, t])
		lg.free()
	for s in par:
		print("SEUIL %.0f %% : %d lignes sur %d, %d pylônes, %d passages sans pylône avant" % [s * 100.0, par[s][0], n, par[s][1], par[s][2]])
	quit(_fautes())


func _ecart(t: String) -> void:
	_ecarts += 1
	print("ÉCART ", t)


func _controle() -> void:
	var par: Dictionary = {}
	var t0: int = Time.get_ticks_msec()
	for D in RemonteesDonnees.LIGNES:
		var f: String = String(D["famille"])
		# (--teleskis : tous les téléskis de la station, une fois par dessin de gare et par voie)
		if "--teleskis" in OS.get_cmdline_user_args():
			if not f.begins_with("perche"):
				continue
			f = "%s|%s|%.1f|%s" % [f, String(D.get("constructeur", "")), float(D["voie"]), String(D["cle"]) in DonneesStation.table("LIGNES_LSP")]
		if f in ["cabine_funi", "cabine_tph", "cabine_3s"] or int(par.get(f, 0)) >= int(_arg("parmi", "3")):
			continue
		par[f] = int(par.get(f, 0)) + 1
		var lg: LigneRemontee = _ligne_de(D)
		root.add_child(lg)
		lg.construire()
		_donnees = D
		_verifier(lg)
		lg.free()
	_ecarts += _fautes()
	print("GARES ", par.keys())
	print("BANC_PANNEAUX_REMONTEES %d lignes, %d écarts, %.1f s" % [par.values().reduce(func(a, b): return a + b, 0), _ecarts, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if _ecarts > 0 else 0)


## Ligne des données, à construire.
func _ligne_de(D: Dictionary) -> LigneRemontee:
	var lg: LigneRemontee = LigneRemontee.new()
	var prof: PackedVector2Array = PackedVector2Array()
	var y0: float = float(D["profil"][0][1])
	for e in D["profil"]:
		prof.append(Vector2(float(e[0]), float(e[1]) - y0))
	lg.profil = prof
	lg.pylones = (D["pylones"] as Array).duplicate(true)
	lg.name = String(D["cle"])
	lg.famille = String(D["famille"])
	lg.constructeur = String(D.get("constructeur", ""))
	lg.axe_coude = bool(D.get("axe_coude", false))
	lg.voie = float(D["voie"])
	lg.vitesse = float(D["vitesse"])
	lg.espacement = float(D["espacement"])
	lg.sens_droite = bool(D["sens_droite"])
	lg.nom_ligne = String(D["nom"])
	return lg


func _verifier(lg: LigneRemontee) -> void:
	var L: float = lg.longueur_h()
	var nom: String = "%s (%s)" % [lg.nom_ligne, lg.famille]
	var P: Array = _plaques(lg)
	var cout: Array = lg.panneaux.slice(1, 3) if lg.panneaux.size() == 4 else [0, 0]
	var tk: bool = lg.teleski()
	# point où le jeu lâche ou fait descendre : première abscisse où LigneRemontee.arrivee répond
	var xd: float = lg.x_debarquement(false)
	var d_fin: float = -(lg._point_cable(lg.s_gare(false, xd - 1.0))[0] as Vector3).z - RemonteesDomaine.RECUL_PERCHE if tk else L + xd
	var demi: float = 0.25 * lg.places_vehicule() + 0.10
	var genres: Dictionary = {}
	# forte pente : recomptée ici, au pas de 1 m, sans passer par le module
	var raide_vu: Dictionary = {}
	for e in P:
		if e["genre"] != "forte_pente":
			continue
		var dp: float = -(e["p"] as Vector3).z
		raide_vu[roundi(dp)] = true
		if lg.famille != "perche_debrayable":
			_ecart("%s : forte pente hors d'un téléski débrayable" % nom)
		# sur les 160 m qui suivent, un tronçon de la longueur annoncée monte à plus de 50 % (à l'arrondi près)
		var lo: float = float(e["longueur"])
		var pmax: float = 0.0
		for a in range(int(dp) - 6, int(dp) + 160):
			pmax = maxf(pmax, (lg.terrain(a + lo) - lg.terrain(a)) / lo * 100.0)
		if pmax < float(e["valeur"]) - 2.5:
			_ecart("%s : forte pente sur %.0f m à d %.0f, %.0f %% au mieux" % [nom, lo, dp, pmax])
		_jalon_degage(lg, nom, e, pmax)
	if lg.famille == "perche_debrayable":
		for a in range(0, int(d_fin) - 40):
			if (lg.terrain(a + 40.0) - lg.terrain(a)) / 40.0 < Pan.PENTE_RAIDE + 0.03:
				continue
			# (le raide commence plus loin que a : on y viendra)
			if (lg.terrain(a + 20.0) - lg.terrain(a)) / 20.0 < Pan.PENTE_RAIDE:
				continue
			# dernier pylône avant ce point : lui, ou un précédent s'ils sont dans le même passage
			var bon: bool = raide_vu.keys().any(func(q: int) -> bool: return q <= maxi(a + 3, 16))
			if not bon:
				_ecart("%s : plus de %.0f %% à d %d sans panneau avant" % [nom, Pan.PENTE_RAIDE * 100.0, a])
				break
	for e in P:
		var g: String = e["genre"]
		genres[g] = int(genres.get(g, 0)) + 1
		var p: Vector3 = e["p"]
		var d: float = -p.z
		# (ligne à virage : face au tronçon par lequel on arrive, pas à l'axe des gares)
		var face: float = (e["n"] as Vector3).z
		if lg.axe_coude and tk and d > 2.0 and d < L:
			var tr: Vector3 = lg._point_brin(d, true) - lg._point_brin(maxf(d - 8.0, 0.0), true)
			face = -(e["n"] as Vector3).dot(Vector3(tr.x, 0, tr.z).normalized())
		# (perches débrayables : panneaux du magasin sur le tube de guidage, tournés vers la file qui longe la gare — photos)
		if lg.famille == "perche_debrayable" and g in ["file", "difficile", "batons", "prise", "go"]:
			face = (e["n"] as Vector3).x * signf(lg._x_brin(true))
		if g != "sens_interdit" and face < (0.70 if g == "stop" else 0.85):
			_ecart("%s : %s ne regarde pas le passager qui monte (%s, à %.0f° du tronçon d'arrivée)" % [nom, g, e["n"], rad_to_deg(acos(clampf(face, -1.0, 1.0)))])
		elif lg.axe_coude and tk and (e["n"] as Vector3).z < 0.85:
			print("  COUDE %s : %s à d %.0f, à %.1f° du tronçon d'arrivée, %.0f° de l'axe des gares" % [nom, g, d, rad_to_deg(acos(clampf(face, -1.0, 1.0))), rad_to_deg(acos(clampf((e["n"] as Vector3).z, -1.0, 1.0)))])
		if d > -0.5 and d < L + 0.5:
			for m in [true, false]:
				var c: Vector3 = lg._point_brin(clampf(d, 0.0, L), m)
				var libre: float = absf(p.x - c.x) - float(e["w"]) * 0.5
				var mini_: float = (0.50 if m else 0.30) if tk else (1.0 if lg.famille.begins_with("cabine") else demi + 0.20)
				# (numéro de téléski : au-dessus du bras, plus haut que les perches et les galets)
				if g == "numero" and tk and p.y > c.y + 0.3:
					continue
				if libre < mini_:
					_ecart("%s : %s à d %.0f, %.2f m du brin %s (gabarit %.2f)" % [nom, g, d, libre, "montée" if m else "descente", mini_])
		if g == "numero" or (bool(e["gare"]) and g != "forte_pente"):
			continue
		if tk:
			var h: float = p.y - lg._sol(lg._point_brin(clampf(d, 0.0, L), true).x, p.z)
			if h < (1.05 if g == "forte_pente" else 1.2) or h > (1.8 if g == "forte_pente" else 3.4):
				_ecart("%s : %s à d %.0f, %.2f m au-dessus de la trace" % [nom, g, d, h])
		else:
			var yeux: float = p.y - lg.y_cable(clampf(d, 0.0, L)) + 2.7
			if absf(yeux) > 1.9:
				_ecart("%s : %s à d %.0f, %.2f m des yeux du passager" % [nom, g, d, yeux])
		if g == "arrivee":
			var vrai: float = d_fin - d
			if vrai > 151.0:
				_ecart("%s : arrivée annoncée de trop loin (%.0f m)" % [nom, vrai])
			if absf(float(e["valeur"]) - vrai) > (2.6 if vrai < 50.0 else 5.1):
				_ecart("%s : annonce %.0f m, %.1f m en vrai" % [nom, e["valeur"], vrai])
			else:
				print("  %s : arrivée à %.0f m, %.1f m en vrai" % [nom, e["valeur"], vrai])
		if g == "relever" and d > L + Pan_x_releve(lg):
			_ecart("%s : « relevez » après l'endroit où le garde-corps se relève" % nom)
	# arrêt d'urgence : en haut des téléskis seulement, à portée du skieur qui vient de lâcher, hors de sa trace
	var S: PackedVector3Array = lg.panneaux[3]
	if S.size() != (1 if tk else 0):
		_ecart("%s : %d arrêts d'urgence" % [nom, S.size()])
	for q in S:
		var ap: float = INF
		for k in range(11):
			var pl: float = d_fin + k * 0.25
			ap = minf(ap, Vector2(q.x - lg._point_brin(minf(pl, L), true).x, -q.z - pl).length())
		if ap > 1.5 or ap < 0.6:
			_ecart("%s : arrêt d'urgence à %.2f m du skieur qui vient de lâcher" % [nom, ap])
	if tk:
		_gare_degagee(lg, nom, d_fin)
	if lg.famille == "perche_debrayable":
		_pylones_tkd(lg, nom, P)
	_faces_libres(lg, nom, P)
	var numeros: int = int(genres.get("numero", 0))
	if numeros < lg.pylones.size():
		_ecart("%s : %d numéros pour %d pylônes" % [nom, numeros, lg.pylones.size()])
	for g in (["lachez", "stop", "batons", "arrivee"] if tk else (["arrivee", "debarquez", "abaisser", "relever", "spatules"] if lg.famille.begins_with("siege") else [])):
		# (aucun pylône à 12 m au moins du lâcher, tapis de quelques dizaines de mètres : rien à annoncer)
		if g == "arrivee" and tk and not lg.pylones.any(func(q: Dictionary) -> bool: return d_fin - float(q["d"]) >= 12.0):
			continue
		if not genres.has(g):
			_ecart("%s : pas de « %s »" % [nom, g])
	print("LIGNE %s : %d pylônes, %d appels, %d triangles, %s" % [nom, lg.pylones.size(), cout[0], cout[1], genres])


## Rien (patte, collier, poteau) ne traverse la face d'une plaque : aucun sommet des panneaux de 16 à 80 mm devant elle.
func _faces_libres(lg: LigneRemontee, nom: String, P: Array) -> void:
	for mi in lg.find_children("Panneaux_*", "MeshInstance3D", true, false):
		var arr: Array = MeshMerge.tableaux((mi as MeshInstance3D).mesh, 0)
		var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var boite: AABB = AABB(mi.position, Vector3.ZERO)
		for v in V:
			boite = boite.expand(mi.position + v)
		for e in P:
			if e["genre"] in ["numero", "stop"] or not boite.grow(0.1).has_point(e["p"]):
				continue
			var n: Vector3 = e["n"]
			var t: Vector3 = Vector3.UP.cross(n).normalized()
			for v in V:
				var q: Vector3 = mi.position + v - (e["p"] as Vector3)
				if q.dot(n) > 0.016 and q.dot(n) < 0.08 and absf(q.dot(t)) < float(e["w"]) * 0.47 and absf(q.y) < float(e["h"]) * 0.47:
					_ecart("%s : %s à d %.0f, face traversée par une pièce" % [nom, e["genre"], -(e["p"] as Vector3).z])
					break


var _donnees: Dictionary = {}


## Jalon de forte pente : contre le fût (hors de lui, à l'opposé de la trace, à moins de 0,6 m : la dameuse contourne déjà
## le pylône), ou seul au bord de la trace, hors de la bande damée des pistes (écart d'axe et demi-machine de Dameuses).
func _jalon_degage(lg: LigneRemontee, nom: String, e: Dictionary, pmax: float) -> void:
	var p: Vector3 = e["p"]
	var pres: float = INF
	var haut: float = 0.0
	for q in lg._pyl:
		var f: Vector3 = (q[0] as PyloneRemontee).transform * Vector3((q[0] as PyloneRemontee).x_fut, 0, 0)
		var dq: float = Vector2(f.x - p.x, f.z - p.z).length()
		if dq < pres:
			pres = dq
			haut = absf(f.x - lg._point_brin(-f.z, true).x) - absf(p.x - lg._point_brin(-p.z, true).x)
	if pres < 1.0:
		if pres < 0.25 or pres > 0.6 or haut > 0.0:
			_ecart("%s : jalon à %.2f m du fût, %.2f m plus près de la trace" % [nom, pres, haut])
		print("  JALON %s : %.0f m à plus de 50 %% (%.0f %%), contre le pylône à d %.0f" % [nom, e["longueur"], pmax, -p.z])
		return
	var A: Vector2 = RemonteesDomaine.monde(float(_donnees["aval"][0]), float(_donnees["aval"][1]))
	var u: Vector2 = (RemonteesDomaine.monde(float(_donnees["amont"][0]), float(_donnees["amont"][1])) - A).normalized()
	var m: Vector2 = A + u * -p.z + Vector2(-u.y, u.x) * p.x
	var piste: float = INF
	for i in range(PistesDonnees.PISTES.size()):
		var ax: PackedVector2Array = PistesDonnees.axe(i)
		for k in range(ax.size() - 1):
			piste = minf(piste, m.distance_to(Geometry2D.get_closest_point_to_segment(m, ax[k], ax[k + 1])))
	var bande: float = 0.32 * PistesDonnees.LARGEUR + Dameuses.DEMI_LARG
	print("  JALON %s : %.0f m à plus de 50 %% (%.0f %%), seul à d %.0f, axe de piste à %.0f m" % [nom, e["longueur"], pmax, -p.z, piste])
	if piste < bande + 0.3:
		_ecart("%s : jalon seul dans la bande damée (axe de piste à %.1f m, bande %.1f)" % [nom, piste, bande])


## Téléskis à perches débrayables : numéro sous la passerelle, aucune plaque dessus ; matelas hors du gabarit des skieurs.
func _pylones_tkd(lg: LigneRemontee, nom: String, P: Array) -> void:
	for q in lg._pyl:
		var py: PyloneRemontee = q[0]
		if not py.visible:
			continue
		for m in [true, false]:
			if py.cote != 0 and m != (py.cote == 1):
				continue
			var libre: float = absf(py._x_brin(m) - py.x_fut) - Matelas.LARGE_LACE * 0.5 - 0.08
			if libre < (0.50 if m else 0.30):
				_ecart("%s : %s, matelas à %.2f m du brin %s" % [nom, py.name, libre, "montée" if m else "descente"])
		for e in P:
			var fut: Vector3 = py.transform * Vector3(py.x_fut, 0, 0)
			if e["genre"] != "numero" or Vector2((e["p"] as Vector3).x - fut.x, (e["p"] as Vector3).z - fut.z).length() > 0.6:
				continue
			var y: float = (e["p"] as Vector3).y - py.position.y
			for m in [true, false]:
				if (py.cote == 0 or m == (py.cote == 1)) and py.genre_poulie_tkd(m) != "" and y + 0.11 > py._y_centre_poulie_tkd(m) - 1.10:
					# (au-dessus d'une passerelle trop basse : compté)
					if y - 0.11 > py._y_centre_poulie_tkd(m) - 0.85:
						print("  NUMERO_TETE %s %s : passerelle à %.2f m" % [nom, py.name, py._y_centre_poulie_tkd(m) - 1.0])
						continue
					_ecart("%s : %s, numéro à la hauteur de la passerelle" % [nom, py.name])
			for f in P:
				if f["genre"] != "numero" and Vector2((f["p"] as Vector3).x - (e["p"] as Vector3).x, (f["p"] as Vector3).z - (e["p"] as Vector3).z).length() < 0.6 \
						and absf((f["p"] as Vector3).y - (e["p"] as Vector3).y) < 0.11 + float(f["h"]) * 0.5:
					_ecart("%s : %s, numéro couvert par « %s »" % [nom, py.name, f["genre"]])


## Aucune pièce (gare, câble, autres plaques) dans le volume du panneau d'arrêt d'urgence, ni entre le bouton et le joueur
## debout devant, ni entre la plaque et l'œil du skieur qui arrive (8, 5 et 3 m avant le lâcher) ou qui vient de lâcher.
func _gare_degagee(lg: LigneRemontee, nom: String, d_fin: float) -> void:
	var st: Dictionary = {}
	for e in _plaques(lg):
		if e["genre"] == "stop":
			st = e
	if st.is_empty():
		return
	var n: Vector3 = st["n"]
	var b: Transform3D = Transform3D(Basis(Vector3.UP.cross(n).normalized(), Vector3.UP, n), st["p"])
	var bouton: Vector3 = b * Vector3(0, -0.196, 0.06)
	# boîtes : [repère au centre, demi-tailles, quoi]
	var boites: Array = [[b.translated_local(Vector3(0, 0, 0.02)), Vector3(0.26, 0.40, 0.05), "dans la plaque"]]
	var joueur: Vector3 = b * Vector3(0, 0, 0.95)
	boites.append([b.translated_local(Vector3(0, -0.196, 0.50)), Vector3(0.12, 0.12, 0.42), "entre le joueur et le bouton"])
	joueur.y = lg._sol(joueur.x, joueur.z)
	boites.append([Transform3D(b.basis, joueur + Vector3(0, 1.0, 0)), Vector3(0.25, 0.75, 0.2), "là où se tient le joueur"])
	for d in [d_fin - 8.0, d_fin - 5.0, d_fin - 3.0, d_fin + 0.6]:
		var xo: float = lg._point_brin(clampf(d, 0.0, lg.longueur_h()), true).x
		var oeil: Vector3 = Vector3(xo, lg._sol(xo, -d) + 1.6, -d)
		for q in [[bouton, "le bouton"], [b * Vector3(-0.2, 0.3, 0.05), "la plaque"], [b * Vector3(0.2, 0.3, 0.05), "la plaque"]]:
			var v: Vector3 = (q[0] as Vector3) - oeil
			var z: Vector3 = v.normalized()
			var x: Vector3 = Vector3.UP.cross(z).normalized()
			boites.append([Transform3D(Basis(x, z.cross(x), z), oeil + v * 0.5), Vector3(0.01, 0.01, v.length() * 0.5 - 0.02), "entre %s et l'œil à %.0f m" % [q[1], d - d_fin]])
	var tout: AABB = AABB(bouton, Vector3.ZERO)
	for e in boites:
		tout = tout.merge((e[0] as Transform3D) * AABB(-(e[1] as Vector3), (e[1] as Vector3) * 2.0))
	var vus: Dictionary = {}
	var n_tri: int = 0
	for mi in lg.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("Panneaux_stop") or String(mi.name) == "PanneauxLoin" or mi.mesh == null:
			continue
		# (perches et skieurs passent ; repère de la ligne par la chaîne des parents : l'arbre n'est pas encore actif ici)
		var par: Node = mi
		var mobile: bool = false
		var x: Transform3D = Transform3D.IDENTITY
		while par != lg:
			mobile = mobile or par is VehiculeRemontee or (par is Node3D and not (par as Node3D).visible)
			if par is Node3D:
				x = (par as Node3D).transform * x
			par = par.get_parent()
		if mobile:
			continue
		if not (x * mi.mesh.get_aabb()).intersects(tout):
			continue
		for t in _triangles(mi.mesh):
			n_tri += 1
			var A: Vector3 = x * (t[0] as Vector3)
			var B: Vector3 = x * (t[1] as Vector3)
			var C: Vector3 = x * (t[2] as Vector3)
			if not AABB(A, Vector3.ZERO).expand(B).expand(C).intersects(tout):
				continue
			for e in boites:
				if vus.has(e[2]):
					continue
				var xi: Transform3D = (e[0] as Transform3D).affine_inverse()
				var pts: PackedVector3Array = PackedVector3Array([xi * A, xi * B, xi * C])
				var h: Vector3 = e[1]
				for a in range(3):
					for sg in [-1.0, 1.0]:
						if pts.size() >= 3:
							var no: Vector3 = Vector3.ZERO
							no[a] = sg
							pts = Geometry3D.clip_polygon(pts, Plane(no, h[a]))
				if pts.size() >= 3:
					vus[e[2]] = String(mi.name)
	for k in vus:
		_ecart("%s [%s] voie %.1f : arrêt d'urgence, pièce « %s » %s" % [nom, lg.constructeur, lg.voie, vus[k], k])
	if n_tri < 200:
		_ecart("%s : géométrie de la gare illisible (%d triangles)" % [nom, n_tri])


static func _triangles(m: Mesh) -> Array:
	var r: Array = []
	for s in range(m.get_surface_count()):
		var a: Array = m.surface_get_arrays(s)
		if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
			continue
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var n: int = I.size() if not I.is_empty() else V.size()
		for k in range(0, n - 2, 3):
			r.append([V[I[k]], V[I[k + 1]], V[I[k + 2]]] if not I.is_empty() else [V[k], V[k + 1], V[k + 2]])
	return r


func Pan_x_releve(lg: LigneRemontee) -> float:
	var p: RefCounted = Pan.new()
	p.lg = lg
	return p.x_releve()


# --- images ----------------------------------------------------------------------------------------------------------

func _images() -> void:
	_vues = _arg("vues", "atlas").split(",")
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.74, 0.88)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.environment.ambient_light_energy = 0.7
	root.add_child(env)
	var so: DirectionalLight3D = DirectionalLight3D.new()
	so.rotation = Vector3(-0.8, 0.6, 0.0)
	root.add_child(so)
	_cam = Camera3D.new()
	_cam.fov = 45.0
	root.add_child(_cam)
	_cam.make_current()
	Atlas.matiere()
	if _arg("famille", "") != "":
		var reelle: String = _arg("ligne", "")       # (nom d'une ligne de la station : elle remplace la ligne d'essai)
		if reelle != "":
			for D in RemonteesDonnees.LIGNES:
				if String(D["nom"]) == reelle and String(D["famille"]) == _arg("famille", ""):
					_lg = _ligne_de(D)
		else:
			_lg = LigneRemontee.new()
			var prof: PackedVector2Array = PackedVector2Array()
			for k in range(41):
				prof.append(Vector2(k * 9.0, _alt_essai(k * 9.0)))
			_lg.profil = prof
			_lg.famille = _arg("famille", "")
			_lg.constructeur = _arg("constructeur", "")
			var perche: bool = _lg.famille.begins_with("perche")
			_lg.pylones = [{"d": 45.0}, {"d": 130.0}, {"d": 215.0}, {"d": 290.0}, {"d": 335.0}]
			if "--virage" in OS.get_cmdline_user_args():
				_lg.axe_coude = true
				for q in [[0, 0.0], [1, 6.0], [2, 10.0], [3, 5.0], [4, 1.5]]:
					_lg.pylones[q[0]]["x"] = q[1]
			_lg.voie = 3.0 if perche else 5.6
			_lg.vitesse = 3.0 if perche else 2.3
			_lg.espacement = 12.0
			_lg.sens_droite = true
			_lg.nom_ligne = _arg("nom", "Essai")
			_lg.diametre_cable = 16.0 if perche else 34.0
		root.add_child(_lg)
		_lg.construire()
		# neige : le profil, en long ruban
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in range(-6, int(_lg.longueur_h() / 9.0) + 7):
			for q in [Vector2(-60, k), Vector2(60, k), Vector2(60, k + 1), Vector2(-60, k), Vector2(60, k + 1), Vector2(-60, k + 1)]:
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(q.x, _lg.terrain(clampf(q.y * 9.0, 0.0, _lg.longueur_h())) - 0.02, -q.y * 9.0))
		var sol: MeshInstance3D = MeshInstance3D.new()
		sol.mesh = st.commit()
		var ms: StandardMaterial3D = StandardMaterial3D.new()
		ms.albedo_color = Color(0.93, 0.95, 0.98)
		ms.cull_mode = BaseMaterial3D.CULL_DISABLED
		sol.material_override = ms
		root.add_child(sol)
	else:
		var Dir: GDScript = load("res://scripts/panneaux_directions.gd")
		_mat = Dir.new(null)
		_mat._mat_faces = Atlas.matiere_vide("essai")
		var fl: Array = []
		for e in [["piste", "Le Grand Plan", "siege", "Chamois", 1, 1.0], ["piste", "Col du Midi", "perche", "Aigle", 3, 1.0],
				["secteur", "Les Trois Combes", "", "", 0, 1.0], ["piste", "Retour village", "cabine", "Gentiane", 2, -1.0], ["piste", "La Combe", "", "", 0, -1.0]]:
			fl.append([_mat._bande(e.slice(0, 5)), Vector2(e[5], 0.12).normalized(), -1])
		var ch: int = _mat._bande(["chapeau", "Combe Verte", "", "", 0])
		_mat._preparer_atlas()
		var n: Node3D = Node3D.new()
		root.add_child(n)
		_mat._poteau(n, Vector3.ZERO, fl, ch)
		var sol2: MeshInstance3D = MeshInstance3D.new()
		var pm: PlaneMesh = PlaneMesh.new()
		pm.size = Vector2(60, 60)
		sol2.mesh = pm
		root.add_child(sol2)
	process_frame.connect(_vue)


## Pente d'essai : 22 %, et 60 % de 153 à 225 m avec --raide.
static func _alt_essai(d: float) -> float:
	return d * 0.22 + (clampf(d - 153.0, 0.0, 72.0) * 0.38 if "--raide" in OS.get_cmdline_user_args() else 0.0)


func _viser() -> void:
	var v: PackedStringArray = _vues[_k].split(":")
	var r: float = float(v[1]) if v.size() > 1 else 5.0
	var dx: float = float(v[2]) if v.size() > 2 else 0.0
	var dy: float = float(v[3]) if v.size() > 3 else 0.0
	if v[0] == "atlas":
		var q: Sprite2D = Sprite2D.new()
		q.name = "Atlas"
		q.centered = false
		q.texture = Atlas.matiere().albedo_texture
		q.scale = Vector2.ONE * minf(root.size.x / q.texture.get_size().x, root.size.y / q.texture.get_size().y)
		root.add_child(q)
		return
	var p: Vector3 = Vector3(0, 2.4, 0)
	var nv: Vector3 = Vector3.BACK
	if _lg != null:
		for e in _plaques(_lg):
			if e["genre"] == v[0]:
				p = _lg.global_transform * (e["p"] as Vector3)
				nv = e["n"]
				if not "--premier" in OS.get_cmdline_user_args():
					break
	# (plaque tournée vers le côté : la caméra recule en face d'elle)
	_cam.look_at_from_position(p + (Vector3(nv.x * r, dy, dx) if absf(nv.x) > 0.7 else Vector3(dx, dy, r)), p)


func _vue() -> void:
	_f += 1
	if _f < 150:
		return
	if (_f - 150) % 12 == 0:
		_viser()
	elif (_f - 150) % 12 == 10:
		var img: Image = root.get_texture().get_image()
		img.save_png(_sortie.get_basename() + "_%d_%s.png" % [_k, _vues[_k].split(":")[0]])
		if root.has_node("Atlas"):
			root.get_node("Atlas").free()
		_k += 1
		if _k >= _vues.size():
			if _lg != null:
				print("COUT ", _lg.panneaux.slice(1, 3))
			var n: int = _fautes()
			print("BANC_PANNEAUX_REMONTEES images %s" % ("ok" if n == 0 else "ÉCHEC"))
			quit(0 if n == 0 else 1)
