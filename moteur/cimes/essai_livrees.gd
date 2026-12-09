extends SceneTree
## Essai des livrées de cabines : annexe contrôlée par la porte, couleur rendue pièce par pièce (tests/test_livrees.py).
##   godot --headless --path moteur -s res://cimes/essai_livrees.gd -- --annexe=FICHIER
## Écrit « CIMES_ESSAI_LIVREES {clé: {teinte, caisse, lisere, toit}} » (couleurs en hexadécimal, "" : celle de la famille).


func _initialize() -> void:
	var porte: GDScript = load("res://cimes/porte.gd")
	var brut: PackedByteArray = PackedByteArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--annexe="):
			brut = FileAccess.get_file_as_bytes(a.trim_prefix("--annexe="))
	var teintes: Dictionary = porte._livrees(brut)
	var out: Dictionary = {}
	for cle in teintes:
		var e: Dictionary = {"teinte": teintes[cle]}
		for piece in [["caisse", "caisse"], ["lisere", "liseré"], ["toit", "toit"], ["vitre", "vitre"]]:
			var c: Variant = VehiculeRemontee.couleur_livree(teintes[cle], piece[1])
			e[piece[0]] = (c as Color).to_html(false) if c != null else ""
		out[cle] = e
	print("CIMES_ESSAI_LIVREES " + JSON.stringify(out))
	quit(0)
