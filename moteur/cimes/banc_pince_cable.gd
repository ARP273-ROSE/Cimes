## Pince sur le câble DESSINÉ (retour du 30/12/2026, télécabine de nuit : « pince pas sur le câble, ça arrive ailleurs
## aussi ? »). Dans la vraie station, chaque ligne construite par le jeu, un joueur assis dans un véhicule à mi-ligne : à
## chaque image, distance du centre des mors de tous les véhicules proches à l'axe du câble tel que la carte graphique le
## trace (cable_dessine.gd : maillage + réglages posés sur le nuanceur, sans passer par les fonctions de pose).
##   godot --headless --fixed-fps 30 --path moteur -s cimes/banc_pince_cable.gd -- --mode=normal --meteo=beau
##       --depart=domaine --station=X.cimes [--lignes=clé,clé] [--trajet] [--csv=FICHIER] [--court]
## Situations : marche, petite vitesse, arrêt normal, à l'arrêt, reprise, arrêt d'urgence, reprise après urgence, fermeture
## (véhicules rangés un à un pendant que la ligne tourne), réouverture. --trajet : le joueur monte jusqu'en haut, avec
## arrêt, urgence et reprise en route. --court : ni petite vitesse ni réouverture, deux images de suite sur huit.
## --sans-decor : les lignes seules, sur le profil de leur fiche, sans relief ni joueur (peu de mémoire, toute une station).
## --invite : la ligne comme chez l'invité d'une partie à plusieurs (menée par un autre, temps ajusté de 3 %).
## --capture=DOSSIER : images du véhicule suivi pendant la fermeture (avec écran).
## --sans-noyau : pose en GDScript (chemin de la page web).
## Lieux : ligne, pylône (à moins de 12 m d'un appui), gare (pince encore fermée). Limite 1 cm. Téléphériques et 3S : galets
## du chariot sur les porteurs. « déchiré » : sommets d'un même anneau du câble déplacés différemment (nappe).
extends SceneTree

const CableDessine = preload("res://cimes/cable_dessine.gd")
const LIMITE: float = 0.01               # écart tenu deux images de suite
const LIMITE_ECLAIR: float = 0.03        # écart d'une seule image (pince au milieu exact d'un segment du câble : 2 cm au plus)
const PORTEE: float = 250.0
var _main: Node = null
var _f: int = 0
var _pret: int = 0
var _seules: PackedStringArray = PackedStringArray()
var _lignes: Array = []
var _lg: LigneRemontee = null
var _cd: RefCounted = null
var _cd2: RefCounted = null               # tracteur des téléphériques (déchirure seulement)
var _st: Node = null
var _depuis: int = 0
var _plan: Array = []                    # [situation, durée (s), action]
var _phase: String = ""
var _invite: bool = "--invite" in OS.get_cmdline_user_args()
var _im: int = 0
var _prec: Dictionary = {}               # écart de chaque point à l'image d'avant : [image, écart]
var _eclair: float = 0.0
var _un_sur: int = 8 if "--court" in OS.get_cmdline_user_args() else 1      # (--court : deux images de suite sur huit)
var _t: float = 0.0
var _pire: Dictionary = {}               # situation|lieu → [écart, vecteur, détail]
var _pire_joueur: float = 0.0
var _n: int = 0
var _nl: int = 0
var _mauvais: Array = []
var _sans: Array = []
var _csv: FileAccess = null
var _i: int = -1
var _d_i: float = 0.0
var _fini: bool = false
var _trajet: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			_cap = a.trim_prefix("--capture=")
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--csv="):
			_csv = FileAccess.open(a.trim_prefix("--csv="), FileAccess.WRITE)
		elif a == "--trajet":
			_trajet = true
	OccupationRemontees.heure_forcee = 11.0
	if "--sans-decor" in OS.get_cmdline_user_args():
		_lignes_seules()
		return
	load("res://scripts/rangement_station.gd").autorise = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


## Relief de remplacement : le profil de la fiche, le long de l'axe de la ligne.
class ReliefFiche extends ReliefBuilder:
	var o: Vector2
	var u: Vector2
	var prof: Array = []
	var k: float = 1.0

	func hauteur_ligne(x: float, z: float) -> float:
		var d: float = (Vector2(x, z) - o).dot(u) * k
		if d <= float(prof[0][0]):
			return float(prof[0][1])
		for i in range(1, prof.size()):
			if d <= float(prof[i][0]):
				return lerpf(float(prof[i - 1][1]), float(prof[i][1]), (d - float(prof[i - 1][0])) / maxf(float(prof[i][0]) - float(prof[i - 1][0]), 0.01))
		return float(prof[-1][1])

	func hauteur_sol(x: float, z: float) -> float:
		return hauteur_ligne(x, z)


var _rd: RemonteesDomaine = null
var _fiches: Array = []


## --sans-decor : chaque ligne de la station posée et construite par RemonteesDomaine (mêmes réglages qu'en jeu), une à la
## fois, sur le profil de sa fiche ; tronçons enchaînés pris séparément. Le point de vue suit un véhicule.
func _lignes_seules() -> void:
	for D in RemonteesDonnees.LIGNES:
		if (_seules.is_empty() or String(D["cle"]) in _seules) and String(D["famille"]) != "cabine_funi":
			_fiches.append(D)
	if "--sans-noyau" in OS.get_cmdline_user_args():
		LigneRemontee.noyau_desactive = true
	RemonteeKit.preparer_matieres()
	_rd = RemonteesDomaine.new()
	get_root().add_child(_rd)
	_rd.set_process(false)
	process_frame.connect(_tick_seule)


func _poser_fiche() -> void:
	if _lg != null:
		_rd.lignes.clear()
		_lg.queue_free()
		_lg = null
	_cd = null
	_cd2 = null
	if _fiches.is_empty():
		_conclure()
		_fini = true
		quit(0 if _mauvais.is_empty() and _n > 0 else 1)
		return
	var D: Dictionary = _fiches.pop_front()
	var r: ReliefFiche = ReliefFiche.new()
	r.o = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
	var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
	r.u = (b - r.o).normalized()
	r.prof = D["profil"]
	r.k = float(r.prof[-1][0]) / maxf((b - r.o).length(), 1.0)
	_rd.relief = r
	_rd._poser(D)
	_depuis = Time.get_ticks_msec()
	if _rd.lignes.is_empty():
		_sans.append(String(D["cle"]))
		return
	_lg = _rd.lignes[0][0]
	_lg.progressif = false
	_lg.avec_collisions = false
	_lg.construire()
	_tf = 0


var _tf: int = 0
var _range_vu: bool = false


func _tick_seule() -> void:
	if _fini:
		return
	if _lg == null:
		_poser_fiche()
		return
	if _cd == null:
		_tf += 1
		if not _lg.pret or _lg._vehicules.is_empty() or _tf < 5:
			if Time.get_ticks_msec() - _depuis > 180000:
				_sans.append(String(_lg.name))
				_poser_fiche()
			return
		_lg.set_process(true)
		_lg.roule = true
		_relever()
		_choisir()
		if not _lg.vaetvient():
			_lg.rangement = load("res://scripts/rangement_ligne.gd").new(_lg, {} if (DonneesStation.table("RANGEMENT") as Dictionary).has(String(_lg.name)) else
				{String(_lg.name): {"type": "souterrain", "ou": ["amont"], "part": "tout", "nombre": 0}})
			_lg.rangement.preparer()
		if _invite:
			_lg.exploitation().miroir = true
			_lg.facteur_temps = 1.03
		_plan = _plan_complet()
		_t = 0.0
		_agir()
	else:
		_t += _dt()
		_mesurer()
		if _suite_finie():
			_bilan()
			_poser_fiche()
			return
	_lg.vue_active = true
	_lg.point_vue = _lg.vehicule(maxi(_i, 0)).position


## Passe à la situation suivante quand son temps est écoulé ; vrai quand il n'y en a plus.
func _suite_finie() -> bool:
	if _t < float(_plan[0][1]) or _plan[0][0] == "arrêt normal" and _lg.vitesse_reelle > 0.0 and _t < 40.0 \
			or _phase == "fermeture" and not _range_vu and _t < (240.0 if _lg.rangement != null and _lg.rangement.fine else 0.0) \
			or _trajet and _plan[0][0] == "montée" and _zone_joueur() == "ligne" and _t < 1500.0:
		return false
	_plan.pop_front()
	_t = 0.0
	if _plan.is_empty():
		return true
	_agir()
	return false


func _relever() -> void:
	var mats: Array = [_lg._mat_cable]
	if _lg.tricable() or _lg.vaetvient():
		mats = [_lg._mat_porteurs]           # (chariot sur ses porteurs)
	_cd = CableDessine.new(_lg, mats)
	_cd2 = CableDessine.new(_lg, [_lg._mat_cable]) if _lg.vaetvient() else null
	_pire = {}
	_prec = {}
	_eclair = 0.0
	_pire_joueur = 0.0
	_range_vu = false
	OccupationRemontees.heure_forcee = 11.0


func _tick() -> void:
	if _fini:
		return
	_f += 1
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret or _main.remontees == null or not _main.remontees.pret:
		if Time.get_ticks_msec() > 900000 and _pret == 0:
			print("BANC_PINCE_CABLE ECHEC station pas chargée")
			_quitter(1)
		return
	if _pret == 0:
		_pret = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _pret + 60 or not _main.mode_skieur:
		return
	if _st == null:
		_st = load("res://scripts/rangement_station.gd").actif
		for e in _main.remontees.lignes:
			if _seules.is_empty() or String(e[0].name) in _seules:
				_lignes.append(e[0])
		if _st == null:
			print("PINCE (pas de fermeture dans cet essai)")
		_suivante()
		return
	if _lg == null:
		return
	if _cd == null:
		if not bool(_lg.get("pret")) or _lg._vehicules.is_empty() or not _lg.roule:
			if Time.get_ticks_msec() - _depuis > 240000:
				print("PINCE %s : pas prête après 240 s" % _lg.name)
				_sans.append(String(_lg.name))
				_suivante()
			return
		_commencer()
		return
	_t += _dt()
	_mesurer()
	if _suite_finie():
		_bilan()
		_suivante()


func _dt() -> float:
	return get_root().get_process_delta_time()


func _zone_joueur() -> String:
	return "" if _main.remontees.a_bord.is_empty() else String(_lg.zone(_lg._vehicules[_i][1])[0])


func _suivante() -> void:
	_cd = null
	_main.remontees.quitter()
	if _lignes.is_empty():
		_conclure()
		_quitter(0 if _mauvais.is_empty() and _n > 0 else 1)
		return
	_lg = _lignes.pop_front()
	_depuis = Time.get_ticks_msec()
	if String(_lg.famille) == "cabine_funi":
		_sans.append(String(_lg.name))
		_lg = null
		_suivante()
		return
	_main.aller_a_remontee(_lg)


func _commencer() -> void:
	_relever()
	_choisir()
	_monter()
	_plan = _plan_complet()
	if _st == null:
		_plan = _plan.filter(func(q: Array) -> bool: return not q[2] in ["fermer", "rallumer"])
	_t = 0.0
	_agir()


func _choisir() -> void:
	# joueur assis dans le véhicule montant le plus près du pylône du milieu (--trajet : le premier après la gare)
	var L: float = _lg.longueur_h()
	var but: float = 40.0 if _trajet else L * 0.5
	if not _trajet:
		for p in _lg.pylones:
			if absf(float(p["d"]) - L * 0.5) < absf(but - L * 0.5) or but == L * 0.5:
				but = float(p["d"])
	_i = 0 if _lg.vaetvient() else -1
	if _lg.vaetvient():
		return
	var mieux: float = INF
	for i in range(_lg._vehicules.size()):
		var p: Vector3 = _lg.point(_lg._vehicules[i][1])[0]
		if _lg.zone(_lg._vehicules[i][1])[0] == "ligne" and _lg._cote(p) == signf(_lg._x_brin(true)) and absf(-p.z - but) < mieux:
			mieux = absf(-p.z - but)
			_i = i


func _monter() -> void:
	if _i >= 0:
		var rm: Node = _main.remontees
		if _lg.vehicule(_i).cabine:
			rm._asseoir_cabine(_lg, _i, 0, "gare_aval", false)
		elif not _lg.teleski():
			rm._asseoir_siege(_lg, _i, 0, true)
		else:
			_main.skieur.embarque = true
			_main.skieur.global_position = _lg.vehicule(_i).global_position - Vector3(0, 6, 0)


func _plan_complet() -> Array:
	if _trajet:
		return [["marche", 20.0, ""], ["petite vitesse", 25.0, "petite"], ["reprise", 15.0, "grande"], ["arrêt normal", 12.0, "arret"],
			["reprise", 45.0, "marche"], ["urgence", 14.0, "urgence"], ["reprise après urgence", 45.0, "rearmer"], ["fermeture", 90.0, "fermer"],
			["montée", 20.0, ""]]
	if "--court" in OS.get_cmdline_user_args():
		return [["marche", 3.0, ""], ["arrêt normal", 4.0, "arret"], ["reprise", 12.0, "marche"], ["urgence", 9.0, "urgence"],
			["reprise après urgence", 20.0, "rearmer"], ["fermeture", 25.0, "fermer"]]
	return [["marche", 5.0, ""], ["petite vitesse", 10.0, "petite"], ["reprise", 8.0, "grande"], ["arrêt normal", 8.0, "arret"],
		["reprise", 20.0, "marche"], ["urgence", 12.0, "urgence"], ["reprise après urgence", 30.0, "rearmer"],
			["fermeture", 40.0, "fermer"], ["réouverture", 20.0, "rallumer"]]


func _agir() -> void:
	_phase = _plan[0][0]
	match String(_plan[0][2]):
		"petite":
			_lg.cran = 0
		"grande":
			_lg.cran = 2
		"arret":
			_lg.arreter()
		"marche":
			_lg.demarrer()
		"urgence":
			_lg.arret_urgence()
		"rearmer":
			_lg.rearmer()
			_lg.demarrer()
		"fermer":
			if _st != null:
				_st.fermer(_lg)
			elif _lg.rangement != null and _invite:
				_lg.rangement.recevoir([_lg.rangement.Calcul.SE_VIDE], _lg.regime(), 0.1)
				_lg.rangement.c.t_charges = 0.0
			elif _lg.rangement != null:
				_lg.rangement.fermer()
				_lg.rangement.c.t_charges = 0.0
				_lg.rangement.c.aller(_lg.rangement.Calcul.SE_VIDE)     # (sans attendre la « dernière montée »)
				OccupationRemontees.heure_forcee = 5.0      # (plus personne : le rangement commence à la gare suivante)
		"rallumer":
			OccupationRemontees.heure_forcee = 11.0
			if _st != null:
				_st.rallumer(_lg)
			elif _lg.rangement != null:
				_lg.rangement.ordre_demarrer(false)


## Points du véhicule qui doivent être sur l'axe d'un câble dessiné (monde).
func _points(v: VehiculeRemontee) -> Array:
	if _lg.tricable():
		var e: float = VehiculeRemontee.E_PORTEURS_3S * 0.5
		return [v.global_transform * Vector3(e, 0, 0), v.global_transform * Vector3(-e, 0, 0)]
	if _lg.vaetvient():
		var q: Array = []
		for n in v._paires_tph:
			q.append((n as Node3D).global_position)
		if q.is_empty():
			q.append(_lg.global_transform * Vector3(_lg._x_porteur(v == _lg._vehicules[0][0]), v.position.y, v.position.z))
		return q
	if _lg.funitel():
		var o: Array = []
		for m in v._machoires:
			o.append(((m as Node3D).get_parent() as Node3D).global_position)
		return o
	if v._pince != null:
		return [v._pince.global_position]
	return [v.global_position]


## --capture=DOSSIER (avec écran) : pendant la fermeture, toutes les 4 s, la pince du véhicule suivi et sa cabine.
var _cap: String = ""
var _cam: Camera3D = null
var _cap_n: int = 0


func _capturer() -> void:
	var p: Vector3 = _lg.vehicule(_i).global_position
	var b: Basis = _lg.vehicule(_i).global_basis.orthonormalized()
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 40.0
		get_root().add_child(_cam)
		var so: DirectionalLight3D = DirectionalLight3D.new()
		so.rotation = Vector3(-0.9, 0.7, 0)
		get_root().add_child(so)
		var en: WorldEnvironment = WorldEnvironment.new()
		en.environment = Environment.new()
		en.environment.background_mode = Environment.BG_COLOR
		en.environment.background_color = Color(0.62, 0.74, 0.88)
		en.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		en.environment.ambient_light_color = Color(0.7, 0.75, 0.8)
		get_root().add_child(en)
	_cam.look_at_from_position(p + b * Vector3(7.0, -0.3, 5.0), p + Vector3(0, -1.6, 0))
	_cam.make_current()
	if _phase == "fermeture" and _range_vu and _t > 4.0 * _cap_n + 2.0 and _cap_n < 5:
		# (l'image de l'écran est celle de la pose d'avant : caméra et ligne de la même image)
		_cap_n += 1
		get_root().get_texture().get_image().save_png("%s/%s_%d.png" % [_cap, _lg.name, _cap_n])


func _mesurer() -> void:
	if _cap != "" and _i >= 0:
		_capturer()
	if _phase == "fermeture" and _lg.rangement != null and _lg.rangement.masque() and not _range_vu:
		_range_vu = true
		_t = 0.0                              # (à partir du premier véhicule rangé : toute la durée prévue)
	_im += 1
	if _un_sur > 1 and _im % _un_sur > 1:
		return
	_cd.relire()
	if _cd2 != null:
		_cd2.relire()
	var L: float = _lg.longueur_h()
	var ici: Vector3 = _lg.point_vue
	var portee: float = 120.0 if _rd != null else PORTEE
	for i in range(_lg._vehicules.size()):
		var v: VehiculeRemontee = _lg._vehicules[i][0]
		if not v.is_visible_in_tree() or v.position.y < -1500.0 or Vector2(v.position.x - ici.x, v.position.z - ici.z).length() > portee:
			continue
		if _lg.vaetvient() and _lg.voie_unique() and i == 1:
			continue
		var z: Array = _lg.zone(_lg._vehicules[i][1])
		if i < _lg._au_magasin.size() and _lg._au_magasin[i] >= 0.0:
			continue                              # (perche au magasin : décrochée)
		if _cd2 != null:
			_cd2.ecart(_lg.global_transform * (v.position - Vector3(0, 0.4, 0)))
		if z[0] != "ligne" and not _lg.vaetvient() and not _lg.fixe() and (_lg.teleski() or _lg.ouverture_pince(z[1], z[2]) > 0.0
				or minf(z[1], float(z[2]) - float(z[1])) > 1.0):
			continue                              # (pince ouverte : le câble la quitte)
		if _lg.rangement != null and _lg.rangement.tient(_lg, i) and z[0] != "ligne":
			continue
		var d: float = -v.position.z
		var lieu: String = "gare" if z[0] != "ligne" else "ligne"
		if lieu == "ligne":
			for a in _lg._appuis:
				if absf(a - d) < 12.0:
					lieu = "pylône"
		var ipt: int = 0
		for m in _points(v):
			ipt += 1
			var e: Vector3 = _cd.ecart(m)
			if e == Vector3.INF:
				e = Vector3(0, 9.99, 0)
			_n += 1
			var l: float = e.length()
			_eclair = maxf(_eclair, l)
			var pr: Array = _prec.get(i * 8 + ipt, [-9, 0.0])
			_prec[i * 8 + ipt] = [_im, l]
			if int(pr[0]) != _im - 1:
				continue
			l = minf(l, float(pr[1]))
			var cle: String = _phase + "|" + lieu
			if not _pire.has(cle) or l > float(_pire[cle][0]):
				_pire[cle] = [l, e, "d=%.0f/%.0f véh. %d%s %.1f m/s, brin %s" % [d, L, i, " (joueur)" if i == _i else "", _lg.vitesse_reelle,
					("montée" if _lg._cote(v.position) == signf(_lg._x_brin(true)) else "descente") + ", à %.0f m, t=%.1f" % [
						Vector2(v.position.x - ici.x, v.position.z - ici.z).length(), _t]]]
			if i == _i:
				_pire_joueur = maxf(_pire_joueur, l)
				if _csv != null:
					_csv.store_line("%s;%d;%s;%.2f;%.1f;%.3f;%.4f;%.4f" % [_lg.name, _f, _phase, _lg.vitesse_reelle, d, _lg._el[0], e.y, l])


func _bilan() -> void:
	_nl += 1
	_cap_n = 0
	var t: float = 0.0
	for k in _pire:
		t = maxf(t, float(_pire[k][0]))
	var dech: float = maxf(_cd.dechirure, _cd2.dechirure if _cd2 != null else 0.0)
	if not _range_vu and _pire.has("fermeture|ligne"):
		print("  (aucun véhicule rangé pendant la fermeture, état %d)" % (_lg.rangement.c.etat if _lg.rangement != null else -1))
	print("PINCE %s (%s) %s : pire %.1f cm ; véhicule du joueur %.1f cm ; déchiré %.1f cm ; une seule image %.1f cm" % [_lg.name, _lg.famille, "bon" if t <= LIMITE and dech <= LIMITE and _eclair <= LIMITE_ECLAIR else "HORS LIMITE", t * 100.0, _pire_joueur * 100.0, dech * 100.0, _eclair * 100.0])
	for k in _pire:
		var e: Array = _pire[k]
		print("  %-32s %6.1f cm  (dx %.1f dy %.1f dz %.1f) %s" % [k, float(e[0]) * 100.0, e[1].x * 100.0, e[1].y * 100.0, e[1].z * 100.0, e[2]])
	if maxf(t, dech) > LIMITE or _eclair > LIMITE_ECLAIR:
		_mauvais.append("%s %.1f cm" % [_lg.name, maxf(_eclair, dech) * 100.0])


func _quitter(c: int) -> void:
	_fini = true
	if _csv != null:
		_csv.close()
	FinBanc.quitter(self, _main, c)


func _conclure() -> void:
	print("BANC_PINCE_CABLE %s : %d ligne(s), %d relevés, limite %.0f cm ; hors limite : %s%s" % ["OK" if _mauvais.is_empty() and _n > 0 else "ECHEC",
		_nl, _n, LIMITE * 100.0, ", ".join(_mauvais) if not _mauvais.is_empty() else "aucune", "" if _sans.is_empty() else " ; sans mesure : " + ", ".join(_sans)])
