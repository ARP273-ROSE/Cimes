extends SceneTree
## Essai des livrées de cabines : annexe contrôlée par la porte, couleur rendue pièce par pièce (tests/test_livrees.py).
##   godot --headless --path moteur -s res://cimes/essai_livrees.gd -- --annexe=FICHIER
## Écrit « CIMES_ESSAI_LIVREES {clé: {teinte, caisse, lisere, toit}} » (couleurs en hexadécimal, "" : celle de la famille),
## puis « CIMES_ESSAI_RONDE [angle, angle] » : caisse ronde tournée de 1 rad, véhicule fabriqué puis véhicule copié du modèle.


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
	# caisse ronde : le premier véhicule fabrique le modèle, le second en est une copie ; les deux doivent tourner
	var tours: Array = []
	for k in range(2):
		var v: VehiculeRemontee = VehiculeRemontee.new()
		v.famille = "cabine_tph"
		v.teinte = "#d9dbde#2b2d31/ronde"
		v.inscription_tph = false
		v.construit_par_la_ligne = true
		get_root().add_child(v)
		v.construire()
		v.tourner_caisse(1.0)
		var caisse: Node3D = v.find_child("Caisse", true, false) as Node3D
		tours.append(snappedf(caisse.rotation.y, 0.001) if caisse != null else -1.0)
		v.free()
	print("CIMES_ESSAI_RONDE " + JSON.stringify(tours))
	VehiculeRemontee.vider_modeles()
	quit(0)
