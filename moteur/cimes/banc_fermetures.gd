## Ouvertures et fermetures répétées du jeu avec écran : compte les fins anormales (0xC0000005) et les temps.
##   godot --path moteur -s cimes/banc_fermetures.gd -- --fois=20 --enfant=res://cimes/banc_fluidite.gd [arguments de l'enfant]
## `--alterne=--option` : l'option est donnée une fois sur deux (comparaison dans les mêmes conditions).
## Sortie : une ligne « FERMETURE » par lancement, « FERMETURES » en bilan ; code 0 (le compte est le résultat).
extends SceneTree


func _initialize() -> void:
	var fois: int = 10
	var enfant: String = "res://cimes/banc_fluidite.gd"
	var alterne: String = ""
	var reste: PackedStringArray = PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fois="):
			fois = int(a.trim_prefix("--fois="))
		elif a.begins_with("--enfant="):
			enfant = a.trim_prefix("--enfant=")
		elif a.begins_with("--alterne="):
			alterne = a.trim_prefix("--alterne=")
		else:
			reste.append(a)
	var bilan: Dictionary = {}
	for i in range(fois):
		var plus: String = alterne if i % 2 == 1 else ""
		var args: PackedStringArray = PackedStringArray(["--path", ProjectSettings.globalize_path("res://"), "--script", enfant, "--"])
		args.append_array(reste)
		if plus != "":
			args.append(plus)
		var sortie: Array = []
		var t0: int = Time.get_ticks_msec()
		var code: int = OS.execute(OS.get_executable_path(), args, sortie, true)
		var ms: int = Time.get_ticks_msec() - t0
		var garde: PackedStringArray = PackedStringArray()
		for l in String(sortie[0]).split("\n"):
			if l.begins_with("CHARGEMENT") or l.begins_with("SCENE") or l.begins_with("IMAGES") or (l.begins_with("MATIERES") and i < 2) or l.contains("SCRIPT ERROR"):
				garde.append(l.strip_edges().left(700))
		print("FERMETURE %d %s code %d en %d ms\n  %s" % [i, plus, code, ms, "\n  ".join(garde)])
		var b: Array = bilan.get(plus, [0, 0])
		b[0] += 1
		b[1] += 0 if code == 0 else 1
		bilan[plus] = b
	for k in bilan:
		print("FERMETURES [%s] %d fins anormales sur %d" % [k, bilan[k][1], bilan[k][0]])
	quit(0)
