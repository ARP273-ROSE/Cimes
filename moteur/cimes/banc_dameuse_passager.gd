## Banc des places passagers de la dameuse, du changement de conducteur et de la fraise relevée en marche arrière (22/12/2026), sans relais : un
## seul jeu joue les deux rôles, l'autre joueur est simulé dans ReseauClient.pairs (ce que le relais lui transmettrait).
##   1. CONDUCTEUR (nous) : une dameuse garée, le jour ; un passager simulé publie la ligne « dameuse_<notre id> », place 0 :
##      il est posé assis dans NOTRE cabine, au poste on le compte ; elle roule, il suit ; fraise baissée, marche arrière :
##      la fraise se relève d'office au pas de son vérin (lame inchangée), se repose en marche avant ; le passager se
##      déconnecte : plus compté ; on descend.
##   2. PASSAGER (nous) : un conducteur simulé, une place déjà prise par un troisième : E à côté de sa dameuse nous assoit
##      à l'autre place, sans les commandes ; état publié (ligne, place, assis) ; elle roule, on suit ; places pleines :
##      refusé ; REJOINDRE le conducteur : passager ; le conducteur descend : nous aussi, au sol ; il se déconnecte : idem.
##   4. VOLANT : demande, refus, expiration (10 s), volant cédé (nous au poste, la même dameuse sans saut), l'ancien
##      conducteur assis demande à son tour, CÉDER, échange ; conducteur parti : le seul passager prend le poste ;
##      deux au même poste : le plus petit identifiant le garde ; conducteur parti avec un passager avant nous : il le
##      prend, nous restons assis dans sa dameuse.
##   3. LOCAL : la nuit, E à côté d'une dameuse de nuit en marche : passager, elle continue, on suit ; VOLANT : le
##      dameur le laisse, elle garde sa vitesse puis s'arrête en douceur ; descente.
## --capture=BASE (rendu requis) : vue de dehors à deux zooms (conducteur, passager simulé assis), vue du passager.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_dameuse_passager.gd [-- --capture=/chemin/base]
extends SceneTree

const MOI: int = 50
const PASSAGER: int = 61
const TIERS: int = 62
const CONDUCTEUR: int = 70
const Rejoindre = preload("res://scripts/rejoindre_joueur.gd")

var _main: Node = null
var _f: int = 0
var _t: int = 0
var _ok: bool = true
var _etape: int = 0
var _pil: DameusePilote = null
var _rc: ReseauClient = null
var _capture: String = ""
var _garee: Dictionary = {}
var _p0: Vector3 = Vector3.ZERO
var _pd: Vector3 = Vector3.ZERO             # dameuse du conducteur simulé
var _yd: float = 0.3
var _lame0: bool = true
var _ecart_suivi: float = 0.0
var _nuit: Dictionary = {}
var _n_avant: Node3D = null
var _x_avant: Transform3D = Transform3D.IDENTITY
const PETIT: int = 40                       # identifiant plus petit que le nôtre
const GRAND: int = 90


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_DAMEUSE_PASSAGER " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


func _aller(n: int) -> void:
	_etape = n
	_t = _f


func _cap(nom: String) -> void:
	if _capture == "" or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_capture).get_base_dir())
	var img: Image = get_root().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(_capture) + "_" + nom + ".png")
	print("CAPTURE " + _capture + "_" + nom + ".png")


## Un autre joueur simulé : son dernier état (horodaté maintenant).
func _pair(id: int, nom: String, etat: Dictionary) -> void:
	if not _rc.pairs.has(id):
		_rc.pairs[id] = {"nom": nom, "c": Color(0.9, 0.3, 0.1), "snaps": [], "rendu": {}, "choix": ""}
	etat["tc"] = _rc.maintenant()
	if not etat.has("v"):
		etat["v"] = [0.0, 0.0, 0.0]
	_rc.pairs[id]["snaps"] = [etat]


## Passager simulé assis à la place k de la dameuse du joueur `cond` (repère xf chez lui).
func _pair_passager(id: int, nom: String, cond: int, k: int, xf: Transform3D) -> void:
	var o: Vector3 = DameusePilote.pieds_passager(k)
	var p: Vector3 = xf * o
	_pair(id, nom, {"t": "etat", "p": [p.x, p.y, p.z], "cap": DameusePilote._yaw_de(xf), "po": 2,
		"l": DameusePilote.PREFIXE_RESEAU + str(cond), "i": k, "s": 0.0, "o": [o.x, o.y, o.z]})


## Un autre joueur simulé au poste d'une dameuse posée en xf.
func _pair_dam(id: int, nom: String, xf: Transform3D) -> void:
	var y: float = DameusePilote._yaw_de(xf)
	var o: Vector3 = xf * (DameusePilote.oeil() - Vector3(0.0, DameusePilote.OEIL_ASSIS, 0.0))
	_pair(id, nom, {"t": "etat", "p": [o.x, o.y, o.z], "cap": y, "po": 2,
		"dam": [xf.origin.x, xf.origin.y, xf.origin.z, y, 1.0, 1.0, 1, -1, 1]})


func _pair_conducteur(avec_dameuse: bool, signal_l: String = "") -> void:
	var o: Vector3 = Transform3D(Basis(Vector3.UP, _yd), _pd) * (DameusePilote.oeil() - Vector3(0.0, DameusePilote.OEIL_ASSIS, 0.0))
	var e: Dictionary = {"t": "etat", "p": [o.x, o.y, o.z], "cap": _yd, "po": 2 if avec_dameuse else 1}
	if avec_dameuse:
		e["dam"] = [_pd.x, _pd.y, _pd.z, _yd, 1.0, 1.0, 1, -1, 1]
	if signal_l != "":
		e.merge({"l": signal_l, "i": 0, "s": 0.0, "o": [0.0, 0.0, 0.0]})
	_pair(CONDUCTEUR, "Conducteur", e)


func _a_cote(racine: Node3D, cote: float) -> Vector3:
	var p: Vector3 = racine.global_transform * Vector3(cote * 3.4, 0.0, -1.0)
	p.y = _main.relief.hauteur_sol(p.x, p.z) + 0.05
	return p


func _tick() -> void:
	_f += 1
	if _f > 60 * 600:
		_verif("délai", false, "étape %d" % _etape)
		_fin()
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if _f > 60 * 90 and _etape == 0:
			_verif("station chargée en une minute", false)
			_fin()
		return
	var dm: Dameuses = _main.dameuses
	var sk: SkieurJoueur = _main.skieur
	if _rc != null:
		_rc._dessiner()                          # (hors salon, ReseauClient ne dessine pas les autres : à la main)
	match _etape:
		0:
			HeureJeu.regler(2026, 2, 15, 11, 0, 1.0, false)
			_main.basculer_skieur()
			_aller(1)
		1:
			if _main.remontees == null or not _main.remontees.pret or not _main.mode_skieur or _f - _t < 120:
				return
			_pil = _main.dameuse_pilote
			_rc = _main.reseau_client()
			_rc.mon_id = MOI
			if _pil == null or _pil.n_places() == 0:
				_verif("dameuses garées le jour", false)
				_fin()
				return
			var c0: Vector3 = sk.global_position
			var kb: int = 0
			for k in range(_pil.n_places()):
				if _pil.place(k).distance_to(c0) < _pil.place(kb).distance_to(c0):
					kb = k
			sk.global_position = _pil.place(kb) + Vector3(0.0, 1.0, 12.0)
			_aller(2)
		2:
			if _f - _t < 150:
				return
			if dm.garees.is_empty():
				_verif("dameuse garée près du skieur", false)
				_fin()
				return
			_garee = dm.garees[0]
			sk.global_position = _a_cote(_garee["noeud"], -1.0)
			_aller(3)
		# --- 1. conducteur ---
		3:
			if _f - _t < 5:
				return
			_main.agir()
			_verif("conducteur : au poste", _pil.a_bord and not _pil.passager)
			_pair_passager(PASSAGER, "Passager", MOI, 0, (_pil.e["noeud"] as Node3D).global_transform)
			_pil.commande_banc = Vector2(0.0, 0.6)
			_p0 = (_pil.e["noeud"] as Node3D).global_position
			_aller(4)
		4:
			_pair_passager(PASSAGER, "Passager", MOI, 0, (_pil.e["noeud"] as Node3D).global_transform)
			if _f - _t < 180:
				return
			var xf: Transform3D = (_pil.e["noeud"] as Node3D).global_transform
			_verif("conducteur : elle roule", xf.origin.distance_to(_p0) > 5.0, "%.1f m" % xf.origin.distance_to(_p0))
			var pr: Dictionary = _pil.places_prises(MOI)
			_verif("conducteur : place 0 prise par le passager", pr.size() == 1 and int(pr.get(0, -1)) == PASSAGER, str(pr))
			_verif("conducteur : passager compté au poste", _pil._passagers_vus.has(PASSAGER))
			var ep: Dictionary = _rc.etat_pair(PASSAGER, _rc.maintenant())
			var lp: Vector3 = xf.affine_inverse() * (ep.get("p", Vector3.INF) as Vector3)
			_verif("conducteur : le passager dessiné assis dans notre cabine, à sa place",
				int(ep.get("po", -1)) == 2 and bool(ep.get("bord", false)) and lp.distance_to(DameusePilote.pieds_passager(0)) < 0.05,
				"(%.2f, %.2f, %.2f)" % [lp.x, lp.y, lp.z])
			_verif("conducteur : tourné comme la dameuse", absf(wrapf(float(ep.get("cap", 99.0)) - _pil._yaw, -PI, PI)) < 0.02)
			var el: Dictionary = _rc.etat_local()
			_verif("conducteur : état publié (dameuse, assis au poste)", el.has("dam") and int(el["po"]) == 2 and not el.has("l"))
			_pil.commande_banc = Vector2(0.0, 0.0)
			_lame0 = _pil.lame_levee
			_aller(5)
		5:
			if _f - _t < 60:
				return
			_pil.commande("fraise")
			_aller(6)
		6:
			if _f - _t < 150:
				return
			_verif("fraise baissée à l'arrêt", not _pil.fraise_levee and _pil._fraise_h < 0.01, "%.2f" % _pil._fraise_h)
			_pil.commande_banc = Vector2(0.0, -0.6)
			_aller(7)
		7:
			if _f - _t == 30:
				_verif("marche arrière : fraise relevée d'office aussitôt", _pil.fraise_levee and _pil.fraise_relevee_auto == 1,
					"%d relevage(s)" % _pil.fraise_relevee_auto)
				_verif("marche arrière : au pas du vérin (pas d'un coup)", _pil._fraise_h > 0.1 and _pil._fraise_h < 0.6,
					"%.2f après 0,5 s" % _pil._fraise_h)
			if _f - _t < 150:
				return
			_verif("marche arrière : fraise en haut en 1,8 s, elle recule", _pil._fraise_h > 0.99 and _pil.vitesse < -0.3,
				"%.2f, %.1f km/h" % [_pil._fraise_h, _pil.vitesse * 3.6])
			_verif("marche arrière : lame inchangée", _pil.lame_levee == _lame0)
			_pil.commande("fraise")
			_verif("marche arrière : F ne la baisse pas", _pil.fraise_levee)
			_pil.commande_banc = Vector2(0.0, 0.6)
			_aller(8)
		8:
			if _f - _t < 180:
				return
			_verif("marche avant : la fraise se repose d'elle-même", not _pil.fraise_levee and _pil._fraise_h < 0.01 and _pil.vitesse > 0.3,
				"%.2f" % _pil._fraise_h)
			_pil.commande_banc = Vector2(0.0, 0.0)
			_pil.commande("fraise")
			if _capture != "":
				sk.premiere_personne = false
			_aller(9)
		9:
			_pair_passager(PASSAGER, "Passager", MOI, 0, (_pil.e["noeud"] as Node3D).global_transform)
			if _capture != "":
				if _f - _t == 3:
					# (vue de dehors : de trois quarts avant droit, côté du passager simulé)
					sk.cam_dist = 2.5
					sk.cam_yaw = _pil._yaw + 2.3
					sk.cam_pitch = -0.30
				if _f - _t == 60:
					_cap("dehors_pres")
					sk.cam_dist = 9.0
				if _f - _t == 120:
					_cap("dehors_loin")
					sk.premiere_personne = true
				if _f - _t < 150:
					return
			_rc.pairs.erase(PASSAGER)            # le passager se déconnecte
			_aller(10)
		10:
			if _f - _t < 60:
				return
			_verif("conducteur : passager déconnecté, plus compté", _pil._passagers_vus.is_empty() and _pil.places_prises(MOI).is_empty())
			_main.agir()
			_verif("conducteur : descendu", not _pil.a_bord and not sk.embarque)
			_pd = _a_cote(_garee["noeud"], 1.0) + (_garee["noeud"] as Node3D).global_basis.x * 25.0
			_pd.y = relief.hauteur_sol(_pd.x, _pd.z)
			_pair_conducteur(true)
			_pair_passager(TIERS, "Tiers", CONDUCTEUR, 0, Transform3D(Basis(Vector3.UP, _yd), _pd))
			_aller(11)
		# --- 2. passager ---
		11:
			_pair_conducteur(true)
			if _f - _t < 30:
				return
			var dd: Dictionary = _pil._distantes.get(CONDUCTEUR, {})
			if dd.is_empty():
				_verif("passager : la dameuse du conducteur dessinée", false)
				_fin()
				return
			sk.global_position = _a_cote(dd["noeud"], 1.0)
			_aller(12)
		12:
			_pair_conducteur(true)
			_pair_passager(TIERS, "Tiers", CONDUCTEUR, 0, Transform3D(Basis(Vector3.UP, _yd), _pd))
			if _f - _t < 5:
				return
			_verif("passager : DAMEUSE proposé à côté", _pil.peut_monter())
			_main.agir()
			_verif("passager : assis, sans les commandes", _pil.passager and not _pil.a_bord and sk.embarque)
			_verif("passager : place 0 prise, on a la 1", _pil._p_place == 1)
			var el: Dictionary = _rc.etat_local()
			_verif("passager : état publié (ligne, place, assis)", String(el.get("l", "")) == "dameuse_%d" % CONDUCTEUR
				and int(el.get("i", -1)) == 1 and int(el.get("po", -1)) == 2 and not el.has("dam"),
				"%s %s %s" % [el.get("l"), el.get("i"), el.get("po")])
			_verif("passager : les touches de conduite ne font rien", not _pil.touche(KEY_L))
			_ecart_suivi = 0.0
			_aller(13)
		13:
			# il roule à 5 m/s
			_pd += Vector3(-sin(_yd), 0.0, -cos(_yd)) * 5.0 / 60.0
			_pd.y = relief.hauteur_sol(_pd.x, _pd.z)
			_pair_conducteur(true)
			_pair_passager(TIERS, "Tiers", CONDUCTEUR, 0, Transform3D(Basis(Vector3.UP, _yd), _pd))
			var dd2: Dictionary = _pil._distantes.get(CONDUCTEUR, {})
			if not dd2.is_empty() and _pil.passager:
				var q: Vector3 = (dd2["noeud"] as Node3D).global_transform * DameusePilote.pieds_passager(1)
				_ecart_suivi = maxf(_ecart_suivi, q.distance_to(sk.global_position))
			if _f - _t == 90 and _capture != "":
				sk.cam_pitch = -0.15
			if _f - _t == 150:
				_cap("passager_cabine")
			if _f - _t < 180:
				return
			_verif("passager : on suit la dameuse, à sa place", _pil.passager and _ecart_suivi < 0.30, "écart max %.2f m" % _ecart_suivi)
			_verif("passager : sa vitesse affichée", _pil.vitesse_passager > 3.0, "%.1f km/h" % (_pil.vitesse_passager * 3.6))
			_main.agir()
			var d_sol: float = absf(sk.global_position.y - relief.hauteur_sol(sk.global_position.x, sk.global_position.z))
			_verif("passager : E fait descendre, au sol, de son côté", not _pil.passager and not sk.embarque and d_sol < 0.3)
			_aller(14)
		14:
			_pair_conducteur(true)
			var xf2: Transform3D = Transform3D(Basis(Vector3.UP, _yd), _pd)
			_pair_passager(TIERS, "Tiers", CONDUCTEUR, 0, xf2)
			_pair_passager(PASSAGER, "Passager", CONDUCTEUR, 1, xf2)
			if _f - _t < 20:
				return
			var dd3: Dictionary = _pil._distantes.get(CONDUCTEUR, {})
			_verif("passager : places pleines, refusé", not dd3.is_empty() and not _pil.monter(dd3) and not _pil.passager)
			_rc.pairs.erase(PASSAGER)
			_rc.pairs.erase(TIERS)
			var m: String = Rejoindre.rejoindre(_main, _rc, CONDUCTEUR)
			_verif("REJOINDRE le conducteur : passager de sa dameuse", _pil.passager and _pil._p_cond == CONDUCTEUR, m)
			_aller(15)
		15:
			if _f - _t < 30:
				_pair_conducteur(true)
				return
			_pair_conducteur(false)              # il descend
			if _f - _t < 40:
				return
			_verif("conducteur descendu : le passager (seul) prend le poste, sans descendre", _pil.a_bord and not _pil.passager
				and _pil.n_distantes() == 0 and _pil.volant_pris == 1)
			_main.agir()
			_verif("descendu du poste repris", not _pil.a_bord and not sk.embarque)
			# il remonte au poste de la dameuse que nous venons de laisser : la même (pas de double chez nous)
			var r15: Node3D = _pil.e["noeud"]
			_n_avant = r15
			_pd = r15.global_position
			_yd = DameusePilote._yaw_de(r15.global_transform)
			_pair_conducteur(true)
			_aller(16)
		16:
			_pair_conducteur(true)
			if _f - _t < 20:
				return
			_verif("la dameuse laissée, reprise par l'autre : une seule, la même", _pil.n_distantes() == 1 and _pil.e.is_empty()
				and is_same((_pil._distantes[CONDUCTEUR] as Dictionary)["noeud"], _n_avant), "%d dessinée(s)" % _pil.n_distantes())
			var dd4: Dictionary = _pil._distantes.get(CONDUCTEUR, {})
			_verif("remonté passager", not dd4.is_empty() and _pil.monter_passager(dd4, CONDUCTEUR))
			_rc.pairs.erase(CONDUCTEUR)          # il se déconnecte
			_aller(17)
		17:
			if _f - _t < 10:
				return
			_verif("conducteur déconnecté : le passager prend le poste", _pil.a_bord and not _pil.passager and _pil.volant_pris == 2)
			_main.agir()
			_aller(30)
		# --- 4. changer de conducteur ---
		30:
			if _f - _t < 20:
				return
			_pd = _a_cote(_garee["noeud"], 1.0) + (_garee["noeud"] as Node3D).global_basis.x * 40.0
			_pd.y = relief.hauteur_sol(_pd.x, _pd.z)
			_yd = 0.3
			_pair_conducteur(true)
			_aller(31)
		31:
			_pair_conducteur(true)
			if _f - _t < 20:
				return
			var dd: Dictionary = _pil._distantes.get(CONDUCTEUR, {})
			_verif("volant : passager du conducteur", not dd.is_empty() and _pil.monter_passager(dd, CONDUCTEUR))
			_pil.demander_volant()
			_verif("volant : demande publiée (s = 1)", float(_rc.etat_local().get("s", 0.0)) == 1.0)
			_aller(32)
		32:
			_pair_conducteur(true, "garde_%d" % MOI)     # il refuse
			if _f - _t < 10:
				return
			_verif("volant : refus reçu, toujours passager", _pil._demande_t < 0.0 and _pil.passager
				and float(_rc.etat_local().get("s", 0.0)) == 0.0)
			_pil.demander_volant()
			_aller(33)
		33:
			_pair_conducteur(true)                        # il ne répond pas
			if _f - _t < 60 * 10 + 30:
				return
			_verif("volant : sans réponse en 10 s, demande expirée", _pil._demande_t < 0.0 and _pil.passager)
			_pil.demander_volant()
			_n_avant = (_pil._p_en["noeud"] as Node3D)
			_x_avant = _n_avant.global_transform
			_aller(34)
		34:
			_pair_conducteur(true, "volant_%d" % MOI)    # il cède
			if _f - _t < 5:
				return
			_verif("volant cédé : nous au poste, sans descendre", _pil.a_bord and not _pil.passager and sk.embarque
				and _pil.volant_pris == 3)
			var rn: Node3D = _pil.e.get("noeud")
			_verif("volant cédé : la même dameuse, ni saut ni recul", is_same(rn, _n_avant)
				and rn.global_position.distance_to(_x_avant.origin) < 0.05, "%.3f m" % rn.global_position.distance_to(_x_avant.origin))
			_verif("volant cédé : sa dameuse pas dessinée en double", _pil.n_distantes() == 0)
			var el: Dictionary = _rc.etat_local()
			_verif("volant cédé : nous publions la dameuse", el.has("dam"))
			_aller(35)
		35:
			# l'ancien conducteur s'assied à la place libérée, et demande le volant
			_pair_passager(CONDUCTEUR, "Conducteur", MOI, 0, (_pil.e["noeud"] as Node3D).global_transform)
			_rc.pairs[CONDUCTEUR]["snaps"][0]["s"] = 1.0
			if _f - _t < 20:
				return
			_verif("conducteur : l'ancien conducteur assis, sa demande vue", _pil._passagers_vus.has(CONDUCTEUR)
				and _pil._demandes_vues.has(CONDUCTEUR) and (_pil._b_refuser == null or _pil._b_refuser.visible))
			_pil.ceder()
			_verif("conducteur : CÉDER au demandeur", _pil._offre_a == CONDUCTEUR)
			_aller(36)
		36:
			_pair_passager(CONDUCTEUR, "Conducteur", MOI, 0, (_pil.e["noeud"] as Node3D).global_transform)
			if _f - _t < 30:
				return
			var el2: Dictionary = _rc.etat_local()
			_verif("conducteur : offre publiée, dameuse arrêtée", String(el2.get("l", "")) == "volant_%d" % CONDUCTEUR
				and absf(_pil.vitesse) < 0.3, String(el2.get("l", "")))
			_n_avant = _pil.e["noeud"]
			_x_avant = _n_avant.global_transform
			_pd = _x_avant.origin
			_yd = DameusePilote._yaw_de(_x_avant)
			_aller(37)
		37:
			_pair_conducteur(true)                        # il prend le poste
			if _f - _t < 5:
				return
			_verif("échange : nous passager de l'autre, à la place qu'il a libérée", _pil.passager and not _pil.a_bord
				and _pil._p_cond == CONDUCTEUR and _pil._p_place == 0 and _pil.volant_cede == 1)
			_verif("échange : la même dameuse, une seule", _pil.n_distantes() == 1
				and is_same((_pil._distantes[CONDUCTEUR] as Dictionary)["noeud"], _n_avant))
			_aller(38)
		38:
			# demandes croisées : deux autres publient la même dameuse ; le plus petit identifiant garde le volant
			if _f - _t == 1:
				_pair_conducteur(false)               # il descend : nous (seul passager) prenons le poste
			if _f - _t < 10:
				return
			_verif("conducteur descendu : nous au poste", _pil.a_bord and _pil.volant_pris == 4)
			var x: Transform3D = (_pil.e["noeud"] as Node3D).global_transform
			_pair_dam(GRAND, "Grand", x)
			_aller(39)
		39:
			_pair_dam(GRAND, "Grand", (_pil.e["noeud"] as Node3D).global_transform if not _pil.e.is_empty() else _x_avant)
			if _f - _t < 10:
				return
			_verif("deux au poste, identifiant plus grand que le nôtre : nous gardons le volant", _pil.a_bord)
			_rc.pairs.erase(GRAND)
			_x_avant = (_pil.e["noeud"] as Node3D).global_transform
			_aller(40)
		40:
			_pair_dam(PETIT, "Petit", _x_avant)
			if _f - _t < 10:
				return
			_verif("deux au poste, identifiant plus petit : il garde le volant, nous passager", _pil.passager and _pil._p_cond == PETIT
				and not _pil.a_bord)
			# un autre passager, plus petit que nous, et le conducteur part : il prend le poste, nous restons assis
			_pair_passager(GRAND - 50 + 1, "Avant", PETIT, 1 - _pil._p_place, _x_avant)
			_aller(41)
		41:
			_pair_passager(GRAND - 50 + 1, "Avant", PETIT, 1 - _pil._p_place, _x_avant)
			if _f - _t < 10:
				_pair_dam(PETIT, "Petit", _x_avant)
				return
			if _f - _t == 10:
				_rc.pairs.erase(PETIT)                # il se déconnecte
			if _f - _t < 20:
				return
			_verif("conducteur parti, un passager avant nous : nous restons assis, sans prendre le poste",
				_pil.passager and not _pil.a_bord)
			_rc.pairs.erase(GRAND - 50 + 1)
			_pair_dam(41, "Avant", _x_avant)            # il prend le poste
			_aller(42)
		42:
			_pair_dam(41, "Avant", _x_avant)
			if _f - _t < 10:
				return
			_verif("son successeur au poste : nous dans SA dameuse", _pil.passager and _pil._p_cond == 41)
			_rc.pairs.erase(41)
			_aller(43)
		43:
			if _f - _t < 10:
				return
			if _pil.a_bord:
				_main.agir()
			_verif("fin des échanges : à pied", not _pil.a_bord and not _pil.passager)
			HeureJeu.regler(2026, 2, 15, 22, 0, 1.0, false)
			_main._t_jour = 0.0
			_aller(18)
		# --- 3. local : dameuse de nuit ---
		18:
			if _f - _t < 120:
				return
			for en in dm.engins:
				if not bool(en.get("pilote", false)) and not Dameuses.arretee(en) and not bool(en.get("treuil", false)):
					_nuit = en
					break
			if _nuit.is_empty():
				if _f - _t > 60 * 120:
					_verif("la nuit : une dameuse en marche", false, "%d engins" % dm.engins.size())
					_fin()
				return
			sk.global_position = _a_cote(_nuit["noeud"], 1.0)
			_main.agir()
			_verif("la nuit : passager d'une dameuse de nuit en marche", _pil.passager and _pil._p_cond == -1 and not _pil.a_bord)
			_p0 = (_nuit["noeud"] as Node3D).global_position
			_aller(19)
		19:
			if _f - _t < 240:
				return
			var dn: float = (_nuit["noeud"] as Node3D).global_position.distance_to(_p0)
			var q2: Vector3 = (_nuit["noeud"] as Node3D).global_transform * DameusePilote.pieds_passager(_pil._p_place)
			_verif("la nuit : elle continue, on suit", _pil.passager and dn > 3.0 and q2.distance_to(sk.global_position) < 0.05,
				"%.1f m, écart %.3f m" % [dn, q2.distance_to(sk.global_position)])
			if Frontale.lumiere_reelle():
				_verif("la nuit : plafonnier de la cabine allumé", _pil._lum != null and _pil._lum.visible)
			else:
				print("       (rendu sans lumière réelle : plafonnier non vérifié)")
			var x0: Vector3 = (_nuit["noeud"] as Node3D).global_position
			_pil.demander_volant()
			_verif("la nuit : VOLANT, le dameur vous le laisse ; la même, sans saut", _pil.a_bord and is_same(_pil.e, _nuit)
				and (_nuit["noeud"] as Node3D).global_position.distance_to(x0) < 0.05 and _pil.vitesse > 1.0,
				"%.1f km/h" % (_pil.vitesse * 3.6))
			_aller(20)
		20:
			if _f - _t < 180:
				return
			_verif("la nuit : leviers au neutre, elle s'arrête en douceur", absf(_pil.vitesse) < 0.05)
			_main.agir()
			_verif("la nuit : descendu", not _pil.a_bord and not _pil.passager)
			_fin()
