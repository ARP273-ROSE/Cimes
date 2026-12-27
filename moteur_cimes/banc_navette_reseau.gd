## Funitel à VA-ET-VIENT à deux joueurs : deux jeux sans écran (banc_reseau_joueur.gd --navette) et, dans ce banc,
## un relais minimal qui redistribue comme reseau/relais/relais.py (sans ses contrôles : il n'est pas l'objet du banc, et
## Python n'est pas requis).
##   godot --headless --path moteur -s cimes/banc_navette_reseau.gd -- --station=X.cimes --lignes=CLÉ [--duree=s]
## A (hôte) monte dans un train à quai et y reste ; B, resté à terre, arrête la ligne au pupitre puis la remet en marche
## (elle est alors tenue à quai : il donne le départ suivant), puis la rend à l'automatique. Compare, au même instant de temps commun : place des
## trains, à quai ou non, portes, sens ; et A dessiné chez B contre sa vraie place.
extends SceneTree

var _port: int = 0
var _dos: String = ""
var _pids: Array = []
var _t0: int = 0
var _etape: int = 0
var _args: Array = []
var _cle: String = ""
var _duree: String = "300"
var _ok: bool = true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_cle = a.trim_prefix("--lignes=")
		elif a.begins_with("--duree="):
			_duree = a.trim_prefix("--duree=")
		else:
			_args.append(a)
	_port = 19500 + (Time.get_ticks_usec() % 300)
	_dos = OS.get_cache_dir().path_join("navette_reseau_%d" % _port)
	DirAccess.make_dir_recursive_absolute(_dos)
	Engine.max_fps = 250
	var err: int = _srv.listen(_port, "127.0.0.1")
	print("RELAIS port %d (erreur %d)" % [_port, err])
	_t0 = Time.get_ticks_msec()
	process_frame.connect(_tick)


# --- relais : un seul salon ---------------------------------------------------------------------------------------

var _srv: TCPServer = TCPServer.new()
var _cli: Array = []                  # [WebSocketPeer, id (−1 : pas entré), nom]
var _n_msg: int = 0


func _dire(i: int, d: Dictionary) -> void:
	if (_cli[i][0] as WebSocketPeer).get_ready_state() == WebSocketPeer.STATE_OPEN:
		(_cli[i][0] as WebSocketPeer).send_text(JSON.stringify(d))


func _relais() -> void:
	while _srv.is_connection_available():
		var ws: WebSocketPeer = WebSocketPeer.new()
		ws.accept_stream(_srv.take_connection())
		_cli.append([ws, -1, ""])
	for i in range(_cli.size()):
		var w: WebSocketPeer = _cli[i][0]
		w.poll()
		while w.get_ready_state() == WebSocketPeer.STATE_OPEN and w.get_available_packet_count() > 0:
			var m: Variant = JSON.parse_string(w.get_packet().get_string_from_utf8())
			if m is Dictionary:
				_n_msg += 1
				_traiter(i, m)


func _traiter(i: int, m: Dictionary) -> void:
	var t: String = String(m.get("t", ""))
	if t in ["creer", "rejoindre"]:
		_cli[i][1] = i + 1
		_cli[i][2] = String(m.get("nom", ""))
		var membres: Array = []
		for c in _cli:
			if int(c[1]) > 0:
				membres.append({"id": c[1], "nom": c[2], "c": [0.8, 0.2, 0.2]})
		var hote: int = int(membres[0]["id"])
		_dire(i, {"t": "bienvenue", "code": "ABCDEFGH", "id": i + 1, "jeton": "", "hote": hote, "membres": membres, "ts": Time.get_unix_time_from_system()})
		for j in range(_cli.size()):
			if j != i and int(_cli[j][1]) > 0:
				_dire(j, {"t": "arrivee", "id": i + 1, "nom": _cli[i][2], "c": [0.8, 0.2, 0.2], "hote": hote})
	elif t == "horloge":
		_dire(i, {"t": "horloge", "c": m["c"], "s": Time.get_unix_time_from_system()})
	elif t in ["etat", "lignes", "cmd", "corde", "pilotes", "file"]:
		if t == "lignes":
			for e in m["d"]:
				e[2] = snappedf(float(e[2]), 0.001)       # (arrondi du relais)
		m["id"] = i + 1
		for j in range(_cli.size()):
			if j != i and int(_cli[j][1]) > 0:
				_dire(j, m)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _lancer(role: String, extra: Array) -> void:
	var a: Array = ["--headless", "--log-file", _dos.path_join(role + ".log"), "--path", ProjectSettings.globalize_path("res://"), "-s", "res://cimes/banc_reseau_joueur.gd", "--",
		"--navette", "--role=" + role, "--url=ws://127.0.0.1:%d" % _port, "--sortie=" + _dos, "--lignes=" + _cle, "--duree=" + _duree]
	a.append_array(_args)
	a.append_array(extra)
	_pids.append(OS.create_process(OS.get_executable_path(), a))
	print("JOUEUR %s pid %d" % [role, _pids[-1]])


func _lire(nom: String) -> Variant:
	var p: String = _dos.path_join(nom)
	return JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null


func _fin() -> void:
	for pid in _pids:
		if pid > 0:
			OS.kill(pid)
	print("BANC NAVETTE RESEAU : %s" % ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)


func _tick() -> void:
	_relais()
	var t: float = float(Time.get_ticks_msec() - _t0) / 1000.0
	if t > 1500.0:
		_verif("délai", false, "étape %d, %d connexions, %d messages" % [_etape, _cli.size(), _n_msg])
		for ro in ["A", "B"]:
			var jl: PackedStringArray = FileAccess.get_file_as_string(_dos.path_join(ro + ".log")).split("\n")
			for x in jl.slice(maxi(0, jl.size() - 15)):
				print("  %s| %s" % [ro, x])
		_fin()
		return
	match _etape:
		0:
			if t > 1.5:
				_lancer("A", [])
				_etape = 1
		1:
			var p: String = _dos.path_join("code.txt")
			var c: String = FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else ""
			if c.length() == 8:
				_lancer("B", ["--code=" + c])
				_etape = 2
		2:
			var a: Variant = _lire("A.json")
			var b: Variant = _lire("B.json")
			if a is Dictionary and b is Dictionary:
				_comparer(a, b)
				_fin()


static func _tri(l: Array) -> Array:
	var w: Array = l.duplicate()
	w.sort()
	return w


func _comparer(a: Dictionary, b: Dictionary) -> void:
	_verif("les deux joueurs vont au bout", bool(a["ok"]) and bool(b["ok"]) and String(b["refus"]) == "", String(b["refus"]))
	var ea: Dictionary = a["evts"]
	var eb: Dictionary = b["evts"]
	print("  A : %s ; B : %s" % [str(ea), str(eb)])
	_verif("scénario joué en entier", ea.has("assis") and eb.has("arret_B") and eb.has("marche_B") and eb.has("depart_B") and eb.has("auto_B"))
	var rb: Dictionary = {}
	for x in b["releves"]:
		rb[int(x[0])] = x[1]
	var ec: Array = []
	var pire: Array = [0.0, 0]
	var quai: int = 0
	var portes: int = 0
	var sens: int = 0
	var arrets: int = 0
	var quais: int = 0
	var routes: int = 0
	var k0: int = -1
	var prec: bool = true
	var long_quai: int = 0            # plus long arrêt à quai, la ligne rendue à l'automatique (½ s)
	var ici_quai: int = 0
	var serie: Array = []
	for y in a["releves"]:
		var k: int = int(y[0])
		if not rb.has(k) or not (y[1] as Dictionary).has(_cle) or not (rb[k] as Dictionary).has(_cle):
			continue
		if k0 < 0:
			k0 = k
		if k < k0 + 10:
			continue                    # (5 s : B arrive, se cale)
		var ra: Dictionary = y[1][_cle]
		var r2: Dictionary = rb[k][_cle]
		var d: float = absf(float(ra["u"]) - float(r2["u"]))
		ec.append(d)
		if d > float(pire[0]):
			pire = [d, k - k0]
		var qa: bool = ra["quai"]
		quais += 1 if qa else 0
		routes += 0 if qa else 1
		quai += 1 if qa != bool(r2["quai"]) else 0
		portes += 1 if absf(float(ra["porte"]) - float(r2["porte"])) > 0.5 else 0
		sens += 1 if not qa and not bool(r2["quai"]) and float(ra["sens"]) != float(r2["sens"]) else 0
		if qa and not prec:
			arrets += 1
		prec = qa
		ici_quai = ici_quai + 1 if qa and float(k) * 0.5 > float(eb.get("auto_B", INF)) + 60.0 else 0
		long_quai = maxi(long_quai, ici_quai)
		if (k - k0) % 10 == 0:
			serie.append("%d:%.1f/%.1f%s%s" % [(k - k0) / 2, float(ra["u"]), float(r2["u"]), "Q" if qa else "-", "Q" if bool(r2["quai"]) else "-"])
			if (k - k0) % 40 == 0:
				for rr in [ra, r2]:
					serie.append("{p%d %s %s att %.1f ten %.1f v%d}" % [rr["pilote"], rr["mode"], rr["etat"], rr["attente"], rr["tenu"], rr["bord"]])
	print("  suite (s : place chez A / chez B, Q à quai) : " + " ".join(PackedStringArray(serie)))
	if ec.is_empty():
		_verif("relevés communs", false)
		return
	var w: Array = _tri(ec)
	_verif("place des trains", float(w[w.size() / 2]) < 0.5 and float(w[int(w.size() * 0.95)]) < 3.0, "%d relevés ; écart médian %.2f m, 95 %% %.2f m, pire %.2f m à %.0f s" % [
		w.size(), w[w.size() / 2], w[int(w.size() * 0.95)], pire[0], float(pire[1]) * 0.5])
	_verif("vu à quai et en route", quais > 20 and routes > 100 and arrets >= 1, "%d / %d relevés, %d arrivées" % [quais, routes, arrets])
	# (½ s de publication, réseau : au plus 2 s de désaccord par mouvement de portes)
	var mv: int = 2 * arrets + 2
	_verif("à quai en même temps", quai <= mv * 5, "%d relevés de désaccord sur %d" % [quai, w.size()])
	_verif("portes ensemble", portes <= mv * 5, "%d relevés de désaccord" % portes)
	_verif("rendue à l'automatique, la ligne repart de chaque quai", long_quai > 0 and long_quai < 110, "au plus %.0f s à quai" % (long_quai * 0.5))
	_verif("même sens de marche", sens <= 4, "%d relevés de désaccord" % sens)
	var vr: Array = a["vrai"]
	var ev: Array = []
	var a_bord: int = 0
	var j: int = 0
	for q in b["vu"]:
		if vr.is_empty() or float(q[0]) < float(vr[0][0]) + 3.0 or float(q[0]) > float(vr[-1][0]) - 0.5:
			continue
		while j < vr.size() - 1 and absf(float(vr[j + 1][0]) - float(q[0])) <= absf(float(vr[j][0]) - float(q[0])):
			j += 1
		if absf(float(vr[j][0]) - float(q[0])) > 0.1:
			continue
		if ev.size() % 700 == 0:
			print("  A vu par B : u %.1f / %.1f, écart %s, Δt %.3f" % [vr[j][5], q[5], str((Vector3(q[1], q[2], q[3]) - Vector3(vr[j][1], vr[j][2], vr[j][3])).snapped(Vector3.ONE * 0.01)), float(q[0]) - float(vr[j][0])])
		ev.append(Vector3(vr[j][1], vr[j][2], vr[j][3]).distance_to(Vector3(q[1], q[2], q[3])))
		a_bord += 1 if bool(q[4]) else 0
	if ev.is_empty():
		_verif("A vu par B", false, "rien")
		return
	var w2: Array = _tri(ev)
	# (écart absolu : le retard d'un train sur l'autre compris ; dans la cabine, voir « à bord »)
	_verif("A à bord, dessiné chez B", float(w2[int(w2.size() * 0.95)]) < 1.0 and a_bord > ev.size() * 9 / 10, "%d images ; écart médian %.2f m, 95 %% %.2f m ; « à bord » %d" % [
		w2.size(), w2[w2.size() / 2], w2[int(w2.size() * 0.95)], a_bord])
