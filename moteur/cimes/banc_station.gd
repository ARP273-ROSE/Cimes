## Banc d'une station quelconque (--station=…) : on arrive à ski, puis on prend de bout en bout la première
## remontée de chaque modèle que la station porte — posé au point d'embarquement, emporté, déposé près de la gare
## amont, plus haut qu'au départ. Aucun nom de ligne ici : le banc lit ce que la station contient.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_station.gd -- --mode=normal --station=X.cimes
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _phase: int = 0
var _t: float = 0.0
var _a_faire: Array = []
var _lg: LigneRemontee = null
var _y0: float = 0.0
var _repris: bool = false
var _debut_ligne: int = 0
## Va-et-vient à quai fermé (funiculaire, téléphérique) : on y monte par leurs portes, pas à un point de la ligne.
const NON_COUVERTES: Array = ["cabine_funi", "cabine_tph"]


## `--modeles=a,b` : ces modèles seulement (pour chercher la cause d'un échec sans rejouer toute la station).
var _seuls: PackedStringArray = PackedStringArray()


## Ce qu'on sait de la ligne attendue au moment d'un échec : prête ou non, lancée ou non, laquelle se construit, à
## quelle distance du skieur, à quel cran de qualité.
func _etat() -> String:
	var rm: RemonteesDomaine = _main.remontees
	var ec: LigneRemontee = rm._en_cours
	var pm = _main.get("perf_manager")
	return "prête=%s lancée=%s en cours=%s (%s) à %.0f m ; skieur à %.0f m de la ligne ; cran %s ; traitée=%s ; véhicules=%d" % [
		_lg.pret, _lg.get_meta("lancee", false), ec.name if ec != null else "aucune",
		("%.0f %%" % (100.0 * float(ec.get("avancement")))) if ec != null and ec.get("avancement") != null else "?",
		rm._distance_ligne(ec, _main.skieur.global_position) if ec != null else -1.0,
		rm._distance_ligne(_lg, _main.skieur.global_position), pm.cran if pm != null else "?", _lg.is_processing(),
		_lg.nombre_vehicules() if _lg.pret else -1] + " ; skieur : mode=%s actif=%s embarqué=%s support=%s chaussé=%s physique=%s à %s, vitesse %.1f" % [
		_main.mode_skieur, _main.skieur.actif, _main.skieur.embarque, _main.skieur.support, _main.skieur.chausse,
		_main.skieur.is_physics_processing(), _main.skieur.global_position.snappedf(1.0), _main.skieur.velocity.length()]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modeles="):
			_seuls = a.trim_prefix("--modeles=").split(",", false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_STATION " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


func _suivante() -> void:
	_phase = 1
	_t = 0.0
	_lg = null
	_repris = false
	if _a_faire.is_empty():
		_fin()
		return
	_lg = _a_faire.pop_front()
	_debut_ligne = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)
	_main.collisions.assurer_autour(_lg.global_transform.origin)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		if _f > _t0 + 7200:
			_verif("remontées posées", false, "rien après deux minutes de jeu")
			_fin()
		return
	var sk: SkieurJoueur = _main.skieur
	var rm: RemonteesDomaine = _main.remontees
	_t += 1.0 / 60.0
	match _phase:
		0:
			var vus: Dictionary = {}
			for e in rm.lignes:
				var lg: LigneRemontee = e[0]
				if not vus.has(lg.famille):
					vus[lg.famille] = true
					if not _seuls.is_empty() and not (lg.famille in _seuls):
						continue
					if lg.famille in NON_COUVERTES:
						print("       %s (%s) : non couvert par ce banc (embarquement propre à l'appareil)" % [lg.name, lg.famille])
					else:
						_a_faire.append(lg)
			_verif("la station porte des remontées", not _a_faire.is_empty(), "%d ligne(s), %d modèle(s)" % [rm.lignes.size(), _a_faire.size()])
			_suivante()
		1:
			if not _lg.pret:
				# (délai en temps réel : la construction se fait par tranches de temps réel, le jeu du banc va plus vite)
				if Time.get_ticks_msec() - _debut_ligne > 300000:
					_verif("%s (%s) : construite" % [_lg.name, _lg.famille], false, "pas prête après 300 s réelles — " + _etat())
					_suivante()
				return
			var q: Vector3 = _lg.global_transform * _lg.point_embarquement(true)
			if _lg.famille.begins_with("perche"):
				q = _lg.global_transform * (_lg.point_embarquement(true) + Vector3(0, 0, 2.5))
				q.y = _main.relief.hauteur_sol(q.x, q.z)
			sk.activer(q + Vector3(0, 0.1, 0), 0.0)
			sk.dernier_sol = q
			_phase = 2
			_t = 0.0
		2:
			if not rm.a_bord.is_empty():
				_y0 = sk.global_position.y
				print("       %s : à bord après %.1f s" % [_lg.name, _t])
				_phase = 3
				_t = 0.0
			elif _t > 60.0 and not _repris:
				# (comme un joueur qui a raté le véhicule : on se replace une fois)
				print("       %s : rien en 60 s, replacé au point d'embarquement" % _lg.name)
				_repris = true
				_phase = 1
			elif _t > 60.0:
				_verif("%s (%s) : pris au départ" % [_lg.name, _lg.famille], false, "rien en 60 s, deux fois — " + _etat())
				_suivante()
		3:
			if rm.a_bord.is_empty():
				var L: float = _lg.longueur_h()
				var haut: Vector3 = _lg.global_transform * Vector3(0, _lg.terrain(L), -L)
				var d: float = Vector2(sk.global_position.x - haut.x, sk.global_position.z - haut.z).length()
				var sol: float = _main.relief.hauteur_sol(sk.global_position.x, sk.global_position.z)
				_verif("%s (%s) : pris, emporté, déposé en haut" % [_lg.name, _lg.famille],
					not sk.embarque and d < 45.0 and sk.global_position.y > _y0 + 0.5 * _lg.terrain(L),
					"%.0f s de trajet sur %.0f m, à %.1f m de la gare amont, +%.0f m, %.2f m du sol" % [_t, L, d,
					sk.global_position.y - _y0, sk.global_position.y - sol])
				_suivante()
			elif _t > 900.0:
				_verif("%s (%s) : déposé en haut" % [_lg.name, _lg.famille], false, "toujours à bord après 900 s")
				_suivante()
