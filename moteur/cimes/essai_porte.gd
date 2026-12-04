extends SceneTree
## Essai de la porte seule (tests) : ne charge aucune scène, rend le verdict de CimesPorte.
##   godot --headless --path moteur -s res://cimes/essai_porte.gd -- --station=fichier.cimes


func _process(_duree: float) -> bool:
	var porte: Node = get_root().get_node_or_null("CimesPorte")
	quit(3 if porte == null or not porte.code_refus.is_empty() else 0)
	return true
