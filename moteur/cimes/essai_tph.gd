## Porteurs des téléphériques d'une station ouverte par la porte : tension réglée, pylônes relevés, manque restant.
##   godot --headless --path moteur -s res://cimes/essai_tph.gd -- --station=X.cimes
## Écrit « CIMES_ESSAI_TPH {clé: {tension, requise, manque, releves, pylones}} ».
extends SceneTree


func _process(_duree: float) -> bool:
	var porte: Node = get_root().get_node_or_null("CimesPorte")
	print("CIMES_ESSAI_TPH " + JSON.stringify(porte.portees_tph if porte != null else {}))
	quit(0)
	return true
