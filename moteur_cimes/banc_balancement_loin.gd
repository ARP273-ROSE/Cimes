## Panne « balancement » : la ligne passe à 40 %, puis doit reprendre sa vitesse quand on s'éloigne de la cabine qui balançait.
## Au-delà de 250 m de la vue le noyau ne calcule plus le pendule : l'angle y reste figé, et tenait la ligne à 40 % par beau temps.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_balancement_loin.gd -- --mode=normal --meteo=beau --station=X --ligne=CLÉ
## Sortie : « BAL [OK] / [ECHEC] », puis BANC_BALANCEMENT_LOIN OK / ECHEC (code 1).
extends SceneTree
var _main: Node = null
var _f: int = 0
var _t: float = 0.0
var _cle: String = ""
var _lg: LigneRemontee = null
var _etape: int = 0
var _v0: float = 0.0
var _ok: bool = true
var _essais: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(l: String, c: bool, d: String) -> void:
	print("BAL %s %s — %s" % ["[OK]  " if c else "[ECHEC]", l, d])
	_ok = _ok and c


func _aller(d: float) -> void:
	var p: Vector3 = _lg.global_transform * Vector3(12.0, 0.0, -d)
	p.y = _main.relief.hauteur_sol(p.x, p.z) + 0.2
	_main.skieur.activer(p, 0.0)
	_main.skieur.position = p


func _tick() -> void:
	_f += 1
	if _main.get("relief") == null or not _main.relief.pret or _f < 60:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		_lg = _main.remontees._ligne_nommee(_cle)
		_main.aller_a_remontee(_lg)
		return
	if not _lg.pret:
		return
	_t += 1.0 / 60.0
	var ex: ExploitationRemontee = _lg.exploitation()
	ex.hasard = false
	match _etape:
		0:
			if _t > 5.0:
				_aller(_lg.longueur_h() * 0.3)
				_etape = 1
				_t = 0.0
		1:
			if _t > 40.0:
				_v0 = _lg.vitesse_reelle
				_verif("beau temps : pas de panne", ex.pannes.is_empty(), "%.2f m/s, rafales %.1f m/s, seuils %s" % [_v0, ex.phys.rafales(), ex.seuils_vent()])
				_etape = 2
				_t = 0.0
		2:
			# (cabine que ses passagers font balancer : cause posée comme par le hasard du jeu)
			if ex.phys.causes.is_empty() and int(_t * 60.0) % 60 == 0:
				_essais += 1
				ex.declencher("balancement", false, false)
			if ex.a_panne("balancement"):
				_etape = 3
				_t = 0.0
			elif _t > 400.0:
				_verif("balancement déclaré", false, "%d essais, causes %s" % [_essais, ex.phys.causes])
				_fin()
		3:
			if _t > 2.0:
				_verif("balancement déclaré", true, "%s" % str(ex.phys.valeurs))
				_aller(_lg.longueur_h() * 0.3 + 700.0)
				_etape = 4
				_t = 0.0
		4:
			if not ex.a_panne("balancement") or _t > 120.0:
				_verif("on s'éloigne : panne levée en moins de 90 s", _t < 90.0, "%.0f s, %.2f m/s" % [_t, _lg.vitesse_reelle])
				_etape = 5
				_t = 0.0
		5:
			if _t > 60.0:
				_verif("vitesse d'avant retrouvée et gardée", _lg.vitesse_reelle > 0.95 * _v0, "%.2f m/s pour %.2f, pannes %d" % [_lg.vitesse_reelle, _v0, ex.pannes.size()])
				_fin()


func _fin() -> void:
	_etape = 9
	print("BANC_BALANCEMENT_LOIN %s" % ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)
