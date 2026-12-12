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
## `--lignes=clé,clé` : ces lignes-là (quel que soit leur modèle). Tronçon bas d'une ligne à plusieurs tronçons : on
## doit rester à bord à la gare intermédiaire et être déposé en haut du tronçon haut.
var _lignes: PackedStringArray = PackedStringArray()
var _relaye: bool = false
## `--descendre-inter` : avec --lignes, on demande la descente (bouton DESCENDRE ICI) : déposé à la 1re intermédiaire.
var _descendre: bool = false
var _lg_bord: LigneRemontee = null
var _saut: float = 0.0
var _p_prec: Vector3 = Vector3.ZERO
## Gare d'angle (Grand Paradis) : vitesse du skieur à bord (m/s, d'une image à l'autre) dans la zone de la gare d'angle —
## [plus basse, plus haute, temps passé (s), nombre d'images].
var _angle: Array = []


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


## Debout dans la cabine arrêtée à une gare intermédiaire à arrêt réel (Jardin Alpin) : resté immobile, on y est
## rassis quand elle repart, dans le même sens.
var _arrets_vus: Dictionary = {}


func _arret_inter(rm: RemonteesDomaine) -> bool:
	if rm._reste_cabine.is_empty() or not is_instance_valid(rm._reste_cabine[0]):
		return false
	var lg: LigneRemontee = rm._reste_cabine[0]
	var zn: String = lg.zone_vehicule(int(rm._reste_cabine[1]))
	if not lg.arret_inter(zn):
		return false
	var cle: String = "%s:%s" % [lg.name, zn]
	if not _arrets_vus.has(cle):
		_arrets_vus[cle] = true
		print("       %s : arrêt à la gare intermédiaire (%s), portes ouvertes, resté à bord après %.0f s" % [_lg.name, cle, _t])
	return true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modeles="):
			_seuls = a.trim_prefix("--modeles=").split(",", false)
		elif a.begins_with("--lignes="):
			_lignes = a.trim_prefix("--lignes=").split(",", false)
		elif a == "--descendre-inter":
			_descendre = true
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
	_relaye = false
	_saut = 0.0
	_angle = []
	_arrets_vus = {}
	_lg_bord = null
	if _a_faire.is_empty():
		_fin()
		return
	_lg = _a_faire.pop_front()
	_lg_bord = _lg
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
				if not _lignes.is_empty():
					if String(lg.name) in _lignes:
						_a_faire.append(lg)
					continue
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
			if _descendre and not rm.descente_inter and rm.descente_inter_possible():
				rm.basculer_descente_inter()
			if not rm.a_bord.is_empty() and rm.a_bord[0] != _lg_bord and rm.a_bord[0] in _lg.chaine():
				_relaye = true
				_lg_bord = rm.a_bord[0]
				print("       %s : passé sur %s à la gare intermédiaire après %.0f s" % [_lg.name, _lg_bord.name, _t])
			# (saut du skieur d'une image à l'autre : au relais, l'autre véhicule doit être au même endroit)
			if _t > 1.0 and not rm.a_bord.is_empty():
				var dj: float = sk.global_position.distance_to(_p_prec)
				if dj > 5.0:
					var ab: LigneRemontee = rm.a_bord[0]
					print("       saut de %.1f m à %.1f s sur %s, véhicule %d, zone %s, de %s à %s" % [dj, _t, ab.name, rm.a_bord[1],
						str(ab.zone(ab._vehicules[rm.a_bord[1]][1])), _p_prec.snappedf(0.1), sk.global_position.snappedf(0.1)])
				_saut = maxf(_saut, dj)
				var ab2: LigneRemontee = rm.a_bord[0]
				if ab2.angle_inter(ab2.zone_vehicule(rm.a_bord[1])):
					if _angle.is_empty():
						_angle = [INF, 0.0, 0.0, 0]
					if _angle[3] % 30 == 0:
						print("       gare d'angle : %.2f m/s à %.1f s, %s, zone %s" % [dj * 60.0, _t, ab2.name,
							str(ab2.zone(ab2._vehicules[rm.a_bord[1]][1]))])
					if dj * 60.0 > 8.0:
						print("       pointe dans la gare d'angle : %.2f m en une image, %.1f s, %s véhicule %d, zone %s" % [dj, _t,
							ab2.name, rm.a_bord[1], str(ab2.zone(ab2._vehicules[rm.a_bord[1]][1]))])
					_angle[0] = minf(_angle[0], dj * 60.0)
					_angle[1] = maxf(_angle[1], dj * 60.0)
					_angle[2] += 1.0 / 60.0
					_angle[3] += 1
			_p_prec = sk.global_position
			if rm.a_bord.is_empty() and _arret_inter(rm):
				pass               # (gare intermédiaire à arrêt réel : debout, immobile, il reste dans la cabine)
			elif rm.a_bord.is_empty():
				var dest: LigneRemontee = _lg
				if _descendre and _lg.continu and _lg.lien(false) != null:
					_verif("%s : descendu à la gare intermédiaire, sans relais" % _lg.name, not _relaye and _saut < 1.0,
						"plus grand déplacement d'une image à l'autre : %.2f m" % _saut)
				elif _lg.continu and _lg.lien(false) != null:
					dest = _lg.chaine()[-1]
					if _lg.angle_amont:
						_verif("%s : gare d'angle passée sans arrêt" % _lg.name, not _angle.is_empty() and _angle[0] > 1.0,
							"vitesse du skieur dans la gare d'angle : %.2f à %.2f m/s, %.1f s" % [_angle[0], _angle[1], _angle[2]]
							if not _angle.is_empty() else "jamais vu dans la gare d'angle")
					_verif("%s : resté à bord à la gare intermédiaire, sans saut" % _lg.name, _relaye and _saut < 1.0,
						"plus grand déplacement d'une image à l'autre : %.2f m" % _saut)
				var L: float = dest.longueur_h()
				var haut: Vector3 = dest.global_transform * Vector3(0, dest.terrain(L), -L)
				var d: float = Vector2(sk.global_position.x - haut.x, sk.global_position.z - haut.z).length()
				var sol: float = _main.relief.hauteur_sol(sk.global_position.x, sk.global_position.z)
				_verif("%s (%s) : pris, emporté, déposé en haut" % [_lg.name, _lg.famille],
					not sk.embarque and d < 45.0 and sk.global_position.y > _y0 + 0.5 * (haut.y - _y0),
					"%.0f s de trajet sur %.0f m, à %.1f m de la gare amont, +%.0f m, %.2f m du sol" % [_t, L, d,
					sk.global_position.y - _y0, sk.global_position.y - sol])
				_suivante()
			elif _t > maxf(900.0, _lg.chaine().reduce(func(acc: float, l2: LigneRemontee) -> float: return acc + 1.6 * l2.longueur_h() / maxf(l2.vitesse, 0.5) + 120.0, 0.0)):
				_verif("%s (%s) : déposé en haut" % [_lg.name, _lg.famille], false, "toujours à bord après 900 s")
				_suivante()
