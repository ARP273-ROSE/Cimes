## Banc des places passagers de la dameuse et de la fraise relevée en marche arrière (22/12/2026), sans relais : un
## seul jeu joue les deux rôles, l'autre joueur est simulé dans ReseauClient.pairs (ce que le relais lui transmettrait).
##   1. CONDUCTEUR (nous) : une dameuse garée, le jour ; un passager simulé publie la ligne « dameuse_<notre id> », place 0 :
##      il est posé assis dans NOTRE cabine, au poste on le compte ; elle roule, il suit ; fraise baissée, marche arrière :
##      la fraise se relève d'office au pas de son vérin (lame inchangée), se repose en marche avant ; le passager se
##      déconnecte : plus compté ; on descend.
##   2. PASSAGER (nous) : un conducteur simulé, une place déjà prise par un troisième : E à côté de sa dameuse nous assoit
##      à l'autre place, sans les commandes ; état publié (ligne, place, assis) ; elle roule, on suit ; places pleines :
##      refusé ; REJOINDRE le conducteur : passager ; le conducteur descend : nous aussi, au sol ; il se déconnecte : idem.
##   3. LOCAL : la nuit, E à côté d'une dameuse de nuit en marche : passager, elle continue, on suit ; descente.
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


func _pair_conducteur(avec_dameuse: bool) -> void:
	var o: Vector3 = Transform3D(Basis(Vector3.UP, _yd), _pd) * (DameusePilote.oeil() - Vector3(0.0, DameusePilote.OEIL_ASSIS, 0.0))
	var e: Dictionary = {"t": "etat", "p": [o.x, o.y, o.z], "cap": _yd, "po": 2 if avec_dameuse else 1}
	if avec_dameuse:
		e["dam"] = [_pd.x, _pd.y, _pd.z, _yd, 1.0, 1.0, 1, -1, 1]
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
			_verif("conducteur descendu : le passager descend aussi, au sol", not _pil.passager and not sk.embarque
				and sk.visible and _pil.n_distantes() == 0)
			_pair_conducteur(true)
			_aller(16)
		16:
			_pair_conducteur(true)
			if _f - _t < 20:
				return
			var dd4: Dictionary = _pil._distantes.get(CONDUCTEUR, {})
			_verif("remonté passager", not dd4.is_empty() and _pil.monter_passager(dd4, CONDUCTEUR))
			_rc.pairs.erase(CONDUCTEUR)          # il se déconnecte
			_aller(17)
		17:
			if _f - _t < 10:
				return
			_verif("conducteur déconnecté : le passager descend", not _pil.passager and not sk.embarque)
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
			_main.agir()
			_verif("la nuit : descendu, elle peut rentrer", not _pil.passager and not bool(_nuit.get("a_bord", false)))
			_fin()
