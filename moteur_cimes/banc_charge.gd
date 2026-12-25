## Tous les scripts du moteur se chargent (une erreur de syntaxe dans un seul empêche le jeu de démarrer).
##   godot --headless --path moteur -s cimes/banc_charge.gd
extends SceneTree


func _initialize() -> void:
	var n: int = 0
	var defauts: Array = []
	for d in ["res://scripts", "res://cimes"]:
		for x in DirAccess.get_files_at(d):
			if x.ends_with(".gd"):
				n += 1
				var s: Script = load(d + "/" + x)
				if s == null or (not s.can_instantiate() and not s.is_abstract()):
					defauts.append(x)
	print("BANC_CHARGE %s : %d scripts, en défaut : %s" % ["OK" if defauts.is_empty() and n > 100 else "ECHEC", n, defauts])
	quit(0 if defauts.is_empty() and n > 100 else 1)
