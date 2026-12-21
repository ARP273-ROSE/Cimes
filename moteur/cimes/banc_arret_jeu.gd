## Bouton d'arrêt d'urgence dans le jeu (21/12/2026) : le skieur est posé devant le panneau en haut du premier téléski
## construit ; touche E, puis doigt sur le bouton STOP de l'écran ; la ligne s'arrête, sa pique s'affiche, elle repart
## seule après la minute. Puis captures du panneau.
##   … -s cimes/banc_arret_jeu.gd -- SORTIE.png --mode=normal --depart=domaine --heure-jeu=2026-02-15T11:00 \
##       --camera=0,2,0 --vise=0,2,-10 [--ligne=nom]
extends "res://cimes/banc_capture.gd"

var _etape: int = 0
var _t0: int = 0                 # image du début de l'étape
var _ms: int = 0
var _bon: bool = true
var _tk: LigneRemontee = null
var _vu: Dictionary = {}


func _verif(quoi: String, ok: bool, detail: String = "") -> void:
	print(("[OK] " if ok else "ÉCART ") + quoi + (" : " + detail if detail != "" else ""))
	_bon = _bon and ok


## Ce que le jeu voulait dire et ce qu'il affiche (journal du contrôle des piques).
func _etat_pique() -> String:
	return "à l'écran « %s », PNQuips.peut() %s, dernière il y a %.1f s, évènements %s, ligne suivie %s" % [_main.commandes_skieur._pique.text,
		PNQuips.peut(), (Time.get_ticks_msec() - PNQuips._ms_derniere) / 1000.0, _evts, _tk.exploitation().suivie]


var _evts: Array = []


func _suivant() -> void:
	_etape += 1
	_t0 = _f


func _pique_de(evts: Array) -> bool:
	var t: String = _main.commandes_skieur._pique.text
	for e in evts:
		for x in PiquesRemontees._liste(e, "tk"):
			if t == x[0] or t == x[1]:
				return true
	return false


## Appelé à chaque image une fois le relief prêt : vrai quand l'essai est fini (le banc de capture prend alors ses vues).
func _annexes_pretes() -> bool:
	if _etape < 9 and not super._annexes_pretes():
		return false
	var sk: SkieurJoueur = _main.skieur
	var cs: CommandesSkieur = _main.commandes_skieur
	var rm: RemonteesDomaine = _main.remontees
	match _etape:
		0:
			for e in rm.lignes:
				var l: LigneRemontee = e[0]
				if l.teleski() and (_nom_ligne() == "" or String(l.name) == _nom_ligne()):
					_tk = l
					break
			_verif("un téléski dans la station", _tk != null)
			rm.pique.connect(func(e: String, _l: LigneRemontee) -> void: _evts.append(e))
			if _tk == null:
				quit(1)
				return false
			_suivant()
		1:
			# (la ligne se construit à l'approche)
			var L: float = _tk.longueur_h()
			if _f % 30 == 0:
				_poser_a(_tk.to_global(Vector3(4.0, _tk.terrain(L), -L + 2.0)))
			if _tk.pret and _tk.roule and _tk.panneaux.size() == 4 and _tk.vitesse_reelle > 0.5:
				_suivant()
			elif _f - _t0 > 20000:
				_verif("la ligne se construit", false, String(_tk.name))
				quit(1)
		2:
			var q: Vector3 = _tk.panneaux[3][0]
			if _f == _t0 + 1:
				_poser_a(_tk.to_global(q + Vector3(0, 0, 1.0)))
			if _f > _t0 + 60:
				couper_piques = false
				cs.pique_coupee = false
				_verif("devant le panneau, le bouton STOP est à l'écran", cs._b_stop.is_visible_in_tree(), "skieur à %.2f m" % sk.global_position.distance_to(_tk.to_global(q)))
				PNQuips._ms_derniere = -1000000
				_touche_e()
				_ms = Time.get_ticks_msec()
				_suivant()
		3:
			if _f > _t0 + 10:
				var ex: ExploitationRemontee = _tk.exploitation()
				_verif("touche E : arrêt d'urgence", _tk.etat == "urgence" and ex.n_appuis == 1, "%s, %d appui" % [_tk.etat, ex.n_appuis])
				_verif("sa pique est affichée", _pique_de(["STOP_ABUS", "STOP_SKIEURS", "STOP_JUSTE"]), cs._pique.text)
				_verif("les skis n'ont pas bougé (E ne fait que le bouton)", sk.chausse == _vu.get("chausse", sk.chausse))
				_suivant()
		4:
			if Time.get_ticks_msec() - _ms > 16000:        # (au-delà du délai entre deux piques)
				var b: Button = cs._b_stop
				var c: Vector2 = b.get_screen_transform() * (b.size * 0.5)
				var t: InputEventScreenTouch = InputEventScreenTouch.new()
				t.position = c
				t.pressed = true
				Input.parse_input_event(t)
				_vu["doigt"] = c
				_suivant()
		5:
			if _f == _t0 + 4:
				var t2: InputEventScreenTouch = InputEventScreenTouch.new()
				t2.position = _vu["doigt"]
				t2.pressed = false
				Input.parse_input_event(t2)
				_ms = Time.get_ticks_msec()
			if _f > _t0 + 14:
				_verif("doigt sur STOP : la minute repart", _tk.exploitation().n_appuis == 2, "%d appuis" % _tk.exploitation().n_appuis)
				_verif("pique du nouvel appui", _pique_de(["STOP_ENCORE", "STOP_JUSTE"]), _etat_pique())
				# troisième appui, tout de suite : sa pique remplace la précédente sans attendre les 15 s
				_touche_e()
				_ms = Time.get_ticks_msec()
				_etape = 7
				_t0 = _f
		7:
			if _f > _t0 + 10:
				_verif("troisième appui aussitôt", _tk.exploitation().n_appuis == 3, "%d appuis" % _tk.exploitation().n_appuis)
				_verif("pique de l'abus à la chaîne, sans délai", _pique_de(["STOP_CHAINE", "STOP_JUSTE"]), _etat_pique())
				_etape = 6
		6:
			var s: float = (Time.get_ticks_msec() - _ms) / 1000.0
			if _pique_de(["STOP_REPRISE"]):
				_vu["reprise"] = cs._pique.text
			if (_tk.vitesse_reelle > 0.05 and s > 58.0 and _tk.etat == "marche") or s > 90.0:
				_verif("la ligne repart seule après la minute", s > 58.0 and s < 64.0, "%.1f s après le dernier appui" % s)
				_verif("pique du redémarrage", _vu.has("reprise"), String(_vu.get("reprise", _etat_pique())))
				print("BANC_ARRET_JEU %s : %s" % [_tk.name, "OK" if _bon else "ÉCHEC"])
				if not _bon:
					quit(1)
					return false
				couper_piques = true
				var p: Vector3 = _tk.to_global(_tk.panneaux[3][0])
				var av: Vector3 = _tk.global_basis.z.normalized()
				var co: Vector3 = _tk.global_basis.x.normalized()
				_suite.append([Vector3(p.x, 0, p.z) + av * 1.6 + Vector3.UP * 1.7, Vector3(p.x, 1.4, p.z)])
				_suite.append([Vector3(p.x, 0, p.z) + av * 9.0 + co * 4.0 + Vector3.UP * 2.6, Vector3(p.x, 1.4, p.z)])
				_etape = 9
		9:
			return true
	return false


func _touche_e() -> void:
	for appui in [true, false]:
		var k: InputEventKey = InputEventKey.new()
		k.keycode = KEY_E
		k.physical_keycode = KEY_E
		k.pressed = appui
		Input.parse_input_event(k)


func _nom_ligne() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			return a.trim_prefix("--ligne=")
	return ""


func _poser_a(p: Vector3) -> void:
	p.y = _main.relief.hauteur_sol(p.x, p.z) + 0.3
	_main.skieur.activer(p, 0.0)
	_main.skieur.dernier_sol = p
	_vu["chausse"] = _main.skieur.chausse
