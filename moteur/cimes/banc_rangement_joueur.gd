## Joueur du banc de la fermeture à plusieurs (lancé par outils/banc_rangement_reseau.py, pas seul). Rôles :
##   A  crée le salon, ferme la station quand B est là, et tient jusqu'à la fin ;
##   B  suit la fermeture depuis le début, essaie de fermer sans être l'hôte, et part pendant le rangement ;
##   C  arrive pendant le rangement, attend l'arrêt, puis rallume tout ;
##   Avec --trois, les trois jouent en même temps : B reste et rallume tout, C (chargé d'avance) rejoint pendant le rangement.
##   V  version d'avant (sans rangement) : voit la ligne s'arrêter, puis la redémarre à son pupitre.
## Une ligne « SUIVI {json} » par seconde : temps commun, état de la ligne, véhicules sur le câble, en file, au garage.
extends SceneTree

var _main: Node = null
var _role: String = "A"
var _url: String = ""
var _sortie: String = ""
var _code: String = ""
var _cle: String = ""
var _rc: ReseauClient = null
var _lg: LigneRemontee = null
var _st: Node = null
var _phase: String = "charge"
var _t: float = 0.0
var _s: float = 0.0
var _depart: int = 0
var _vu: Dictionary = {}


func _initialize() -> void:
	_depart = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		match kv[0]:
			"--role":
				_role = kv[1]
			"--url":
				_url = a.trim_prefix("--url=")
			"--sortie":
				_sortie = a.trim_prefix("--sortie=")
			"--code":
				_code = kv[1]
			"--ligne":
				_cle = kv[1]
	Engine.max_fps = 30
	OccupationRemontees.heure_forcee = 11.0
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _dit(quoi: String, cond: bool = true) -> void:
	print("RESEAU %s %s %s" % [_role, "[OK]  " if cond else "[ECHEC]", quoi])


func _fin() -> void:
	print("RESEAU %s fini" % _role)
	if _rc != null:
		_rc.quitter()
	process_frame.disconnect(_tick)
	quit(0)


func _etat() -> Array:
	var out: Array = [snappedf(_rc.maintenant(), 0.01), _lg.etat, snappedf(_lg.vitesse_reelle, 0.01), _lg.exploitation().miroir]
	if _st != null:
		var c: RefCounted = _st.de(_lg).c
		out.append_array([c.etat, c.en_ligne(), c.files[0].size(), c.files[1].size(), c.ranges() - c.files[0].size() - c.files[1].size(),
			_st.fermee, c.controle()])
		var ds: Array = []
		for k in c.dents.size():
			if c.sur_dent[k] >= 0:
				ds.append(snappedf(c.dents[k], 0.01))
		out.append(ds)
	return out


func _tick() -> void:
	var dt: float = get_root().get_process_delta_time()
	if Time.get_ticks_msec() - _depart > 3000000:
		_dit("trop long, phase %s" % _phase, false)
		_fin()
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		_lg = _main.remontees._ligne_nommee(_cle)
		if _lg == null:
			_dit("ligne absente", false)
			_fin()
			return
		_main.aller_a_remontee(_lg)
		return
	if _phase == "charge":
		if not (_lg.pret and _lg.is_processing()):
			return
		if ResourceLoader.exists("res://scripts/rangement_station.gd"):
			_st = load("res://scripts/rangement_station.gd").actif
		_dit("station chargée, %d véhicules, rangement %s, clé lue %s" % [_lg._vehicules.size(), _st != null,
			_st.de(_lg).donnees if _st != null else "sans objet"])
		_dit("données de la station", DonneesStation.refus.is_empty())
		_lg.exploitation().hasard = false
		_rc = _main.reseau_client()
		_rc.url = _url
		_rc.nom = "Banc" + _role
		_phase = "entre"
		return
	if _phase == "entre":
		if _role == "A":
			_rc.creer()
		elif _role == "C" and _trois() and not FileAccess.file_exists(_sortie.path_join("range.txt")):
			return
		else:
			_rc.rejoindre(_code)
		_phase = "salon"
		return
	if _phase == "salon":
		if _rc.statut.begins_with("Refusé"):
			_dit(_rc.statut, false)
			_fin()
			return
		if not _rc.connecte:
			return
		if _role == "A" and not _vu.has("code"):
			_vu["code"] = true
			var f := FileAccess.open(_sortie.path_join("code.txt"), FileAccess.WRITE)
			f.store_string(_rc.code)
			f.close()
		if _rc.pairs.is_empty():
			return
		_phase = "jeu"
		_t = 0.0
	_t += dt
	_s += dt
	if _s >= 1.0:
		_s = 0.0
		print("SUIVI " + JSON.stringify([_role, _etat()]))
	call("_role_" + _role.to_lower())


func _trois() -> bool:
	return "--trois" in OS.get_cmdline_user_args()


func _une_fois(cle: String) -> bool:
	if _vu.has(cle):
		return false
	_vu[cle] = _t
	return true


func _role_a() -> void:
	var c: RefCounted = _st.de(_lg).c
	if "--auto" in OS.get_cmdline_user_args():
		# (fermeture automatique : l'heure du salon passe 16 h 45 chez l'hôte)
		if _t > 5.0 and _une_fois("regle"):
			_st.fermeture_auto = true
			_st.heure_auto = 16.75
			OccupationRemontees.heure_forcee = 16.7
		if _t > 15.0 and _une_fois("ferme"):
			OccupationRemontees.heure_forcee = 16.76
		if _t > 17.0 and _une_fois("ferme2"):
			_dit("16 h 45 : la station ferme toute seule", _st.fermee)
	elif _t > 15.0 and _une_fois("ferme"):
		_dit("ferme la station", _st.fermer_station())
	if c.etat == 1 and _une_fois("court"):
		c.t_etat = 100.0                      # (annonce de deux minutes écourtée)
	if c.etat == 4 and _lg.vitesse_reelle <= 0.0 and _une_fois("arret"):
		_dit("ligne arrêtée, %d en file, %d au garage" % [c.files[0].size() + c.files[1].size(), c.ranges() - c.files[0].size() - c.files[1].size()])
	if _vu.has("arret") and c.etat in [0, 6]:
		_une_fois("rouvre")
	if _vu.has("rouvre") and _t > float(_vu["rouvre"]) + 10.0 and _une_fois("tourne"):
		_dit("rallumée par un autre joueur", _lg.etat == "marche")
	if _vu.has("rouvre") and _t > float(_vu["rouvre"]) + 90.0:
		# (une version d'avant ne rallume que sa ligne : le reste de la station demeure fermé)
		_dit("station encore fermée : %s" % _st.fermee, _st.fermee == ("--avec-ancien" in OS.get_cmdline_user_args()))
		_fin()


func _role_b() -> void:
	var c: RefCounted = _st.de(_lg).c
	if "--auto" in OS.get_cmdline_user_args() and _une_fois("regle"):
		# (l'invité a le réglage aussi, à une heure plus tôt : il ne doit rien fermer)
		_st.fermeture_auto = true
		_st.heure_auto = 15.0
		OccupationRemontees.heure_forcee = 14.9
	if "--auto" in OS.get_cmdline_user_args() and _t > 2.0 and _une_fois("passe"):
		OccupationRemontees.heure_forcee = 15.1
	if "--auto" in OS.get_cmdline_user_args() and _t > 4.0 and _une_fois("invite"):
		_dit("le réglage d'un invité ne ferme rien", not _st.fermee)
	if _t > 5.0 and _une_fois("essai"):
		_dit("ne peut pas fermer (il n'est pas l'hôte)", not _st.fermer_station() and not _st.fermer(_lg))
	if c.etat in [2, 3] and c.ranges() > 0 and _une_fois("range"):
		_dit("voit le rangement commencer")
		_dit("les skieurs du décor n'y viennent plus", OccupationRemontees.taux(_lg, true) <= 0.0)
	if _trois() and c.ranges() >= 8 and _une_fois("entre_c"):
		FileAccess.open(_sortie.path_join("range.txt"), FileAccess.WRITE).store_string("oui")
	if _trois():
		_rallume_et_finit(c)
		return
	if _vu.has("range") and _t > float(_vu["range"]) + 60.0:
		_dit("part pendant le rangement, %d véhicules rangés" % c.ranges(), c.ranges() > 0)
		_fin()


func _role_c() -> void:
	var c: RefCounted = _st.de(_lg).c
	if _t > 6.0 and _une_fois("arrive"):
		_dit("arrivé en cours de route : état %d, %d véhicules rangés" % [c.etat, c.ranges()], c.etat in [2, 3] and c.ranges() > 0 and _st.fermee)
	if not _trois():
		_rallume_et_finit(c)
		return
	if c.etat == 4 and _lg.vitesse_reelle <= 0.0 and _une_fois("arret"):
		_dit("voit la ligne arrêtée")
	if _vu.has("arret") and c.etat in [0, 6]:
		_une_fois("rallume")
	if _vu.has("rallume") and _t > float(_vu["rallume"]) + 60.0:
		_dit("rallumée par un autre : la ligne tourne, %d véhicules ressortis sur %d" % [c.en_ligne(), c.nombre()], _lg.etat == "marche" and c.en_ligne() > 0)
		_fin()


func _rallume_et_finit(c: RefCounted) -> void:
	if c.etat == 4 and _lg.vitesse_reelle <= 0.0 and _une_fois("arret"):
		_dit("voit la ligne arrêtée")
	if _vu.has("arret") and _t > float(_vu["arret"]) + 15.0 and _une_fois("rallume"):
		_st.rallumer_tout()
		_dit("rallume tout")
	if _vu.has("rallume") and _t > float(_vu["rallume"]) + 60.0:
		_dit("la ligne tourne, %d véhicules ressortis sur %d" % [c.en_ligne(), c.nombre()], _lg.etat == "marche" and c.etat in [0, 6])
		_fin()


func _role_v() -> void:
	if _t > 60.0 and _lg.etat != "marche" and _lg.vitesse_reelle <= 0.0 and _une_fois("arret"):
		_dit("voit la ligne arrêtée")
	if _vu.has("arret") and _t > float(_vu["arret"]) + 15.0 and _une_fois("rallume"):
		_lg.exploitation().commande("demarrer")
		_dit("démarre la ligne au pupitre")
	if _vu.has("rallume") and _t > float(_vu["rallume"]) + 60.0:
		_dit("la ligne tourne", _lg.etat == "marche" and _lg.vitesse_reelle > 0.5)
		_fin()
