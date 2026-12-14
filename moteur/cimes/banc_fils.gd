## Construction des remontées SUR LES FILS (construction_en_fond), qu'aucun banc sans écran n'exécute : sans écran,
## LigneRemontee._fil_possible() coupe le fil et la ligne se bâtit par tranches sur le fil principal. Sous un écran
## virtuel (Xvfb, rendu logiciel), le jeu s'ouvre à ski, toutes les remontées de la station (ou les N premières) sont
## demandées (RemonteesDomaine.forcees) et le domaine les bâtit l'une après l'autre comme en jeu, chacune sur un fil.
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 320x240 --fixed-fps 60 --path moteur \
##       -s cimes/banc_fils.gd -- --mode=normal --depart=domaine --station=X.cimes [--lignes=N] [--attente=S]
## Sortie : « BANC_FILS OK|ECHEC lignes a/b, sur un fil c, en t s ». ECHEC (code 1) : le fil n'est pas possible (pas
## d'écran), aucune ligne n'est passée par un fil, ou toutes ne sont pas prêtes en S secondes (900 par défaut). Les
## erreurs de script et les plantages ne se voient que dans la sortie : la relancer plusieurs fois et y chercher
## « SCRIPT ERROR », « ERROR: », « handle_crash » (voir outils/banc_fils.sh).
## Sans image : la vue 3D n'est pas dessinée (le rendu logiciel mettait 1 à 3 minutes par image sur une grande station) ;
## le serveur de rendu est bien là et reçoit les maillages créés sur les fils, ce qui manque aux bancs sans écran.
## `--avec-rendu` : la vue est dessinée quand même.
extends SceneTree
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _attente: int = 900
var _n: int = 0
var _cibles: Array = []
var _sur_fil: Dictionary = {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_n = int(a.trim_prefix("--lignes="))
		elif a.begins_with("--attente="):
			_attente = int(a.trim_prefix("--attente="))
	if not "--avec-rendu" in OS.get_cmdline_user_args():
		get_root().disable_3d = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _fin(ok: bool, quoi: String) -> void:
	var prets: int = 0
	for lg in _cibles:
		if is_instance_valid(lg) and lg.pret:
			prets += 1
	print("BANC_FILS %s lignes %d/%d, sur un fil %d, en %.0f s%s" % ["OK" if ok else "ECHEC", prets, _cibles.size(),
			_sur_fil.size(), (Time.get_ticks_msec() - _t0) / 1000.0, (" : " + quoi) if quoi != "" else ""])
	quit(0 if ok else 1)


func _tick() -> void:
	_f += 1
	if _cibles.is_empty():
		if _f > 60 * 600:
			_fin(false, "jeu non ouvert à ski")
			return
		if not _main.mode_skieur or _main.skieur == null or not _main.skieur.actif or _main.remontees == null:
			return
		if not LigneRemontee._fil_possible():
			_fin(false, "construction en fil impossible ici (affichage %s)" % DisplayServer.get_name())
			return
		var noms: PackedStringArray = PackedStringArray()
		for e in _main.remontees.lignes:
			if _n > 0 and _cibles.size() >= _n:
				break
			_cibles.append(e[0])
			noms.append(String((e[0] as Node).name))
		RemonteesDomaine.forcees = noms
		_t0 = Time.get_ticks_msec()
		print("BANC_FILS affichage %s, %d lignes demandées" % [DisplayServer.get_name(), _cibles.size()])
		return
	var prets: int = 0
	for lg in _cibles:
		if not is_instance_valid(lg):
			continue
		if lg._tache >= 0:
			_sur_fil[lg] = true
		if lg.pret:
			prets += 1
	if prets == _cibles.size():
		_fin(not _sur_fil.is_empty(), "" if not _sur_fil.is_empty() else "aucune ligne sur un fil")
	elif Time.get_ticks_msec() - _t0 > _attente * 1000:
		_fin(false, "délai dépassé")
