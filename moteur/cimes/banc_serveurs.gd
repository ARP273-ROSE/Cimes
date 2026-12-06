## Les adresses de serveurs : lues dans le fichier de réglages seulement, et triées (liaison chiffrée exigée).
##   godot --headless --path moteur -s cimes/banc_serveurs.gd -- [--serveurs=FICHIER]
extends SceneTree


func _initialize() -> void:
	var admises: Array = ["wss://exemple.org/reseau", "https://exemple.org/c.php", "ws://127.0.0.1:19000", "http://localhost/x"]
	var refusees: Array = ["", "ws://exemple.org/reseau", "http://exemple.org/c", "wss://", "https://moi:secret@exemple.org/",
		"https://exemple.org/a b", "https://exemple.org/\"x", "file:///etc/passwd", "ws://127.0.0.1.exemple.org/",
		"javascript:alert(1)", "https://" + "a".repeat(400)]
	var fautes: Array = []
	for u in admises:
		if not Serveurs.admise(u):
			fautes.append("refusée à tort : " + u)
	for u in refusees:
		if Serveurs.admise(u):
			fautes.append("admise à tort : " + u.left(60))
	print("CIMES_SERVEURS ", JSON.stringify({"fautes": fautes, "relais": Serveurs.adresse("relais"),
		"collecte": Serveurs.adresse("collecte"), "source": Serveurs.source.get_file()}))
	quit(0 if fautes.is_empty() else 1)
