class_name PistesDonnees
extends RefCounted
## Pistes de ski de la station ouverte : fichier `pistes.bin` de ses données (entrée moteur/pistes.bin du paquet),
## dans le repère du jeu (x vers l'est, z vers le sud). Rien ici n'est propre à un lieu ; une station sans ce
## fichier n'a pas de pistes tracées. La neige damée est dans son image pistes_masque.png (emprise du relief).

const FICHIER: String = "res://data/station/pistes.bin"
## Largeur damée d'une piste donnée par son axe (valeur du simulateur).
const LARGEUR: float = 30.0
## Couleur : 0 verte, 1 bleue, 2 rouge, 3 noire, −1 inconnue.
const NOMS_COULEURS: Array = ["verte", "bleue", "rouge", "noire"]
static var _pistes: Array = []
static var _lues: bool = false
## [nom, couleur, axe : x0, z0, x1, z1…]. Lues au premier usage : la porte a alors choisi la station.
static var PISTES: Array:
	get:
		if not _lues:
			_lues = true
			_pistes = _lire()
		return _pistes


static func _lire() -> Array:
	var lu: Variant = DonneesStation.variant("pistes.bin", FICHIER)
	var pistes: Array = []
	if lu is Array:
		for p in (lu as Array):
			# (forme contrôlée piste par piste : une piste mal formée est écartée)
			if p is Array and (p as Array).size() == 3 and p[0] is String and p[1] is int and p[2] is Array \
					and (p[2] as Array).size() >= 4 and (p[2] as Array).size() % 2 == 0 and DonneesStation.nombres(p[2]):
				pistes.append(p)
			else:
				push_error("Pistes : une piste mal formée écartée")
	return pistes


## Axe de la piste i en points (x, z).
static func axe(i: int) -> PackedVector2Array:
	var f: Array = PISTES[i][2]
	var out: PackedVector2Array = PackedVector2Array()
	for k in range(0, f.size() - 1, 2):
		out.append(Vector2(f[k], f[k + 1]))
	return out
