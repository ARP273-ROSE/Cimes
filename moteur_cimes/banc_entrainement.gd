## Banc de la brique d'entraînement vue du moteur : la classe du cœur répond, donne la période relevée du
## funiculaire, ne dépend pas de la cadence, et le câble de retour raidit l'attelage. Le rebond réel à quai du
## Funival est contrôlé par bench_funival_3d (loi de marche complète).
##   godot --headless --path moteur -s cimes/banc_entrainement.gd
extends SceneTree

var _ok: bool = true


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _initialize() -> void:
	_verif("classe du cœur présente", ClassDB.class_exists(&"CimesEntrainement"))
	if not _ok:
		quit(1)
		return
	var e: RefCounted = ClassDB.instantiate(&"CimesEntrainement")
	_verif("réglage refusé : rigidité nulle", not e.regler(0.0, 0.15, 0.0, 2))
	_verif("réglage refusé : amortissement 1", not e.regler(7.0e7, 1.0, 0.0, 2))
	_verif("sans réglage, écart nul", e.avancer(0, 1000.0, 100.0, 1.0, 1.0, 0.1) == 0.0)
	_verif("réglage du funiculaire", e.regler(7.0e7, 0.15, 0.0, 2))
	var T: float = e.periode(39800.0, 3400.0)
	_verif("période en gare basse 8,7 s", absf(T - 8.74) < 0.05, "%.2f s" % T)
	_verif("véhicule hors liste : écart nul", e.avancer(7, 1000.0, 100.0, 1.0, 1.0, 0.1) == 0.0)
	_verif("valeur non finie : écart inchangé", e.avancer(0, NAN, 100.0, 1.0, 1.0, 0.1) == 0.0)
	# même résultat à 10 et à 144 images par seconde
	var fins: Array = []
	for fps in [10.0, 144.0]:
		e.reposer()
		var x: float = 0.0
		for _k in range(int(4.0 * fps + 0.5)):
			x = e.avancer(0, 39800.0, 3400.0, 1.0, 0.3, 1.0 / fps)
		fins.append(x)
	_verif("indépendant de la cadence", absf(float(fins[0]) - float(fins[1])) < 1e-6, "%.6f / %.6f m" % fins)
	# câble de retour : le véhicule est tenu des deux côtés, son retard établi sous accélération diminue d'autant
	# (rigidités de funival.gd, ESTIMÉES ; brin et retour de 2,3 km, 39 t, 0,18 m/s²)
	var retards: Array = []
	for ea_retour in [0.0, 2.5e7]:
		_verif("réglage, retour %.0f MN" % (ea_retour / 1.0e6), e.regler(1.2e8, 0.15, ea_retour, 2))
		var x: float = 0.0
		for _k in range(3600):
			x = e.avancer(0, 39000.0, 2300.0, 2300.0, 0.18, 1.0 / 60.0)
		retards.append(-x)
	var attendu: float = 39000.0 * 0.18 / ((1.2e8 + 2.5e7) / 2300.0)
	_verif("retard établi m·a/k avec retour", absf(float(retards[1]) - attendu) < 1e-4, "%.1f cm (%.1f sans retour)" % [float(retards[1]) * 100.0, float(retards[0]) * 100.0])
	_verif("le retour raidit", float(retards[1]) < float(retards[0]))
	print("BANC_ENTRAINEMENT " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)
