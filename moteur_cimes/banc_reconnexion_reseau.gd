## Banc de la reconnexion au salon d'une station : relais local (127.0.0.1, python3 + websockets), un client sans jeu
## (ReseauClient seul) qui crée un salon lié à une station, perd sa connexion et doit y rentrer seul — la reconnexion
## partait sans la station et le relais la refusait (« autre station »). Puis un client d'une autre station est refusé.
##   godot --headless --path moteur -s cimes/banc_reconnexion_reseau.gd
extends SceneTree

var _ok: bool = true
var _pid: int = -1
var _rc: ReseauClient = null
var _rc2: ReseauClient = null
var _etape: int = 0
var _t: float = 0.0
var _code: String = ""
var _id0: int = -1


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _initialize() -> void:
	var port: int = 19600 + (Time.get_ticks_usec() % 300)
	var relais: String = ProjectSettings.globalize_path("res://").path_join("../reseau/relais/relais.py").simplify_path()
	_pid = OS.create_process("python3", [relais, "--hote", "127.0.0.1", "--port", str(port)])
	ReseauClient.station_jeu = "station-essai"
	_rc = ReseauClient.new()
	_rc.url = "ws://127.0.0.1:%d" % port
	_rc.nom = "A"
	get_root().add_child(_rc)
	_rc2 = ReseauClient.new()
	_rc2.url = _rc.url
	_rc2.nom = "B"
	get_root().add_child(_rc2)
	process_frame.connect(_tick)


func _fin() -> void:
	_rc.quitter()
	_rc2.quitter()
	if _pid > 0:
		OS.kill(_pid)
	print("BANC_RECONNEXION " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)


func _tick() -> void:
	_t += get_root().get_process_delta_time()
	match _etape:
		0:
			if _t > 1.5:
				_rc.creer()
				_etape = 1
				_t = 0.0
		1:
			if _rc.connecte:
				_code = _rc.code
				_id0 = _rc.mon_id
				_verif("salon créé, lié à la station", _code.length() == 8)
				# coupure côté client (réseau perdu) : il doit rentrer seul
				_rc._ws.close(4000, "coupure d'essai")
				_etape = 2
				_t = 0.0
			elif _t > 10.0:
				_verif("salon créé", false, _rc.statut)
				_fin()
		2:
			if _rc.connecte and _rc.mon_id != _id0:
				_verif("reconnecté au même salon après une coupure", _rc.code == _code, "en %.1f s" % _t)
				ReseauClient.station_jeu = "autre-station"
				_rc2.rejoindre(_code)
				_etape = 3
				_t = 0.0
			elif _t > 15.0 or _rc.statut.begins_with("Refusé"):
				_verif("reconnecté au même salon après une coupure", false, _rc.statut)
				_fin()
		3:
			if _rc2.connecte or _rc2.statut.begins_with("Refusé") or _t > 10.0:
				_verif("un joueur d'une autre station est refusé", not _rc2.connecte and _rc2.statut.contains("autre station"),
					_rc2.statut)
				_fin()
