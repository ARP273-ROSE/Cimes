## Banc de la forme des messages du jeu à plusieurs (ReseauClient.forme_ok) : les messages tels que le jeu les
## émet passent, les messages tronqués ou faussés sont ignorés au lieu de lever une erreur de script.
##   godot --headless --path moteur -s cimes/banc_formes_reseau.gd
extends SceneTree

var _ok: bool = true


func _verif(label: String, cond: bool) -> void:
	print("%s %s" % ["[OK]  " if cond else "[ECHEC]", label])
	_ok = _ok and cond


func _aller_retour(d: Dictionary) -> Dictionary:
	# (comme sur le fil : texte JSON, donc nombres décimaux)
	return JSON.parse_string(JSON.stringify(d))


func _initialize() -> void:
	var bons: Array = [
		{"t": "bienvenue", "code": "ABCD1234", "id": 3, "hote": 1, "ts": 12.5, "membres": [{"id": 1, "nom": "A", "c": [0.1, 0.2, 0.3]}]},
		{"t": "bienvenue", "id": 1, "hote": 1},
		{"t": "arrivee", "id": 4, "nom": "B", "hote": 1},
		{"t": "depart", "id": 4},
		{"t": "etat", "id": 4, "p": [1.0, 2100.0, -3.0], "cap": 0.5, "v": [0.0, 0.0, 0.0], "po": 0, "tc": 10.0},
		{"t": "horloge", "c": 1.0, "s": 2.0},
		{"t": "corde", "id": 4, "l": "tkd_x", "s": 12.0, "ph": 0, "tc": 3.0},
		{"t": "corde", "id": 4, "l": "tkd_x", "s": 12.0, "ph": 1, "tc": 3.0, "psi": 0.1, "a": [0, 1, 2], "p": [3, 4, 5]},
		{"t": "lignes", "id": 1}, {"t": "pilotes", "id": 1, "d": []}, {"t": "inconnu"},
	]
	var tous_bons: bool = true
	for m in bons:
		if not ReseauClient.forme_ok(_aller_retour(m)):
			tous_bons = false
			print("  refusé à tort : ", m)
	_verif("messages bien formés acceptés (%d)" % bons.size(), tous_bons)
	var mauvais: Array = [
		{}, {"t": 5}, {"t": ["etat"]},
		{"t": "arrivee"}, {"t": "arrivee", "id": "4"}, {"t": "depart", "id": null},
		{"t": "etat", "id": 4, "p": [1.0, 2.0], "tc": 1.0}, {"t": "etat", "id": 4, "p": "ici", "tc": 1.0},
		{"t": "etat", "id": 4, "p": [1.0, 2.0, 3.0]}, {"t": "etat", "p": [1.0, "x", 3.0], "tc": 1.0},
		{"t": "horloge", "c": 1.0}, {"t": "horloge", "c": "1", "s": 2.0},
		{"t": "corde", "id": 4, "l": 12, "s": 1.0, "ph": 0}, {"t": "corde", "id": 4, "l": "x", "s": 1.0},
		{"t": "corde", "id": 4, "l": "x", "s": 1.0, "ph": 1, "tc": 1.0}, {"t": "corde", "id": 4, "l": "x", "s": 1.0, "ph": 1, "tc": 1.0, "psi": 0.0, "a": [1, 2], "p": [1, 2, 3]},
		{"t": "bienvenue", "membres": "tous"}, {"t": "bienvenue", "membres": [{"id": 1}]}, {"t": "bienvenue", "membres": [7]},
		{"t": "corde", "id": 4, "l": "x".repeat(300), "s": 1.0, "ph": 0},
	]
	var tous_refuses: bool = true
	for m in mauvais:
		if ReseauClient.forme_ok(_aller_retour(m)):
			tous_refuses = false
			print("  accepté à tort : ", m)
	_verif("messages mal formés ignorés (%d)" % mauvais.size(), tous_refuses)
	_verif("nombre non fini refusé", not ReseauClient.forme_ok({"t": "horloge", "c": INF, "s": 0.0}) and not ReseauClient.forme_ok({"t": "etat", "tc": NAN, "p": [0.0, 0.0, 0.0]}))
	print("BANC_FORMES_RESEAU " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)
