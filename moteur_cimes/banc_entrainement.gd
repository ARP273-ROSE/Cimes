## Banc de la brique d'entraînement vue du moteur : la classe du cœur (CimesEntrainement, module Rust) et sa copie en
## GDScript (EntrainementCable, page web et moteur sans module) répondent, donnent la période relevée du funiculaire,
## ne dépendent pas de la cadence, et le câble de retour raidit l'attelage ; avec le module, les deux donnent le même
## écart (comparés sur plusieurs cas, écart maximal en mm). Le rebond réel à quai du Funival est contrôlé par
## bench_funival_3d (loi de marche complète).
##   godot --headless --path moteur -s cimes/banc_entrainement.gd
extends SceneTree

var _ok: bool = true


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _initialize() -> void:
	var module: bool = ClassDB.class_exists(&"CimesEntrainement")
	print("module du cœur : %s" % ("présent" if module else "absent (copie GDScript seule)"))
	var impls: Array = [["GDScript", EntrainementCable.new()]]
	if module:
		impls.push_front(["module", ClassDB.instantiate(&"CimesEntrainement")])
	for im in impls:
		_controler(String(im[0]), im[1])
	if module:
		_comparer(impls[0][1], impls[1][1])
	print("BANC_ENTRAINEMENT " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)


func _controler(nom: String, e: RefCounted) -> void:
	_verif(nom + " : réglage refusé : rigidité nulle", not e.regler(0.0, 0.15, 0.0, 2))
	_verif(nom + " : réglage refusé : amortissement 1", not e.regler(7.0e7, 1.0, 0.0, 2))
	_verif(nom + " : sans réglage, écart nul", e.avancer(0, 1000.0, 100.0, 1.0, 1.0, 0.1) == 0.0)
	_verif(nom + " : réglage du funiculaire", e.regler(7.0e7, 0.15, 0.0, 2))
	var T: float = e.periode(39800.0, 3400.0)
	_verif(nom + " : période en gare basse 8,7 s", absf(T - 8.74) < 0.05, "%.2f s" % T)
	_verif(nom + " : véhicule hors liste : écart nul", e.avancer(7, 1000.0, 100.0, 1.0, 1.0, 0.1) == 0.0)
	_verif(nom + " : valeur non finie : écart inchangé", e.avancer(0, NAN, 100.0, 1.0, 1.0, 0.1) == 0.0)
	# même résultat à 10 et à 144 images par seconde
	var fins: Array = []
	for fps in [10.0, 144.0]:
		e.reposer()
		var x: float = 0.0
		for _k in range(int(4.0 * fps + 0.5)):
			x = e.avancer(0, 39800.0, 3400.0, 1.0, 0.3, 1.0 / fps)
		fins.append(x)
	_verif(nom + " : indépendant de la cadence", absf(float(fins[0]) - float(fins[1])) < 1e-6, "%.6f / %.6f m" % fins)
	# câble de retour : le véhicule est tenu des deux côtés, son retard établi sous accélération diminue d'autant
	# (rigidités de funival.gd, ESTIMÉES ; brin et retour de 2,3 km, 39 t, 0,18 m/s²)
	var retards: Array = []
	for ea_retour in [0.0, 2.5e7]:
		_verif(nom + " : réglage, retour %.0f MN" % (ea_retour / 1.0e6), e.regler(1.2e8, 0.15, ea_retour, 2))
		var x: float = 0.0
		for _k in range(3600):
			x = e.avancer(0, 39000.0, 2300.0, 2300.0, 0.18, 1.0 / 60.0)
		retards.append(-x)
	var attendu: float = 39000.0 * 0.18 / ((1.2e8 + 2.5e7) / 2300.0)
	_verif(nom + " : retard établi m·a/k avec retour", absf(float(retards[1]) - attendu) < 1e-4, "%.1f cm (%.1f sans retour)" % [float(retards[1]) * 100.0, float(retards[0]) * 100.0])
	_verif(nom + " : le retour raidit", float(retards[1]) < float(retards[0]))


## Module et copie GDScript sur les mêmes cas (funiculaire, téléphérique, Funival avec retour, cadence variable,
## accélération qui change de signe) : écart maximal en mm, à 0,001 mm près.
func _comparer(a: RefCounted, b: RefCounted) -> void:
	var cas: Array = [
		[7.0e7, 0.15, 0.0, 39800.0, 3400.0, 1.0],
		[1.5e8, 0.08, 0.0, 12000.0, 3600.0, 1.0],
		[1.2e8, 0.6, 2.5e7, 39000.0, 2300.0, 2300.0],
		[3.0e7, 0.3, 1.0e7, 5000.0, 50.0, 800.0],
	]
	var pire: float = 0.0
	for c in cas:
		a.regler(c[0], c[1], c[2], 2)
		b.regler(c[0], c[1], c[2], 2)
		for k in range(2000):
			var dt: float = [1.0 / 60.0, 1.0 / 144.0, 0.1, 1.0 / 30.0][k % 4]
			var acc: float = 1.5 * sin(k * 0.013) - (0.4 if k % 700 < 50 else 0.0)
			var l: float = float(c[4]) * (1.0 - 0.4 * float(k) / 2000.0)
			for i in range(2):
				var xa: float = a.avancer(i, c[3], l, c[5], acc if i == 0 else -acc, dt)
				var xb: float = b.avancer(i, c[3], l, c[5], acc if i == 0 else -acc, dt)
				pire = maxf(pire, absf(xa - xb))
	_verif("module et GDScript : même écart", pire < 1e-6, "écart maximal %.6f mm" % (pire * 1000.0))
