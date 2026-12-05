"""Le moteur 3D ne nomme aucune remontée d'une station : ce qui est propre à un lieu vit dans ses
données (`moteur/data/station/`, portées par le paquet signé), pas dans le code."""
import json
import re
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
SCRIPTS = RACINE / "moteur" / "scripts"
# « funival » est aussi le nom d'un TYPE d'appareil (funiculaire à deux rames), employé comme tel.
TYPES = {"funival"}


def test_aucune_cle_de_ligne_dans_le_code():
    cles = set(json.loads((RACINE / "moteur" / "data" / "station" / "fiches_info.json").read_text(encoding="utf-8"))) - TYPES
    assert len(cles) > 50
    motif = re.compile('"(' + "|".join(re.escape(c) for c in sorted(cles)) + ')"')
    trouves = []
    for script in sorted(SCRIPTS.glob("*.gd")):
        for numero, ligne in enumerate(script.read_text(encoding="utf-8").splitlines(), 1):
            if motif.search(ligne.split("#")[0]):
                trouves.append(f"{script.name}:{numero}: {ligne.strip()[:100]}")
    assert not trouves, "clé de ligne d'une station écrite dans le moteur :\n" + "\n".join(trouves)


def test_aucun_bloc_de_donnees_dans_le_code():
    """Pistes, bâtiments, descentes enregistrées… : des tableaux de données d'un lieu n'ont rien à faire dans un
    script du moteur (ils y étaient jusqu'au 05/12/2026 : toute station recevait les pistes d'une autre). Un script
    reste du code : pas de ligne-fleuve, pas de fichier énorme hors de ceux connus pour être du code."""
    gros = {s.name: s.stat().st_size for s in SCRIPTS.glob("*.gd") if s.stat().st_size > 450_000}
    assert not gros, f"script trop gros pour être du code : {gros}"
    fleuves = []
    for script in sorted(SCRIPTS.glob("*.gd")):
        for numero, ligne in enumerate(script.read_text(encoding="utf-8").splitlines(), 1):
            if len(ligne) > 1500:
                fleuves.append(f"{script.name}:{numero} ({len(ligne)} caractères)")
    assert not fleuves, "ligne de données dans un script du moteur :\n" + "\n".join(fleuves[:20])
    for nom in ("pistes_donnees.gd", "bati_donnees.gd", "fantomes_donnees.gd"):
        assert (SCRIPTS / nom).stat().st_size < 4000, f"{nom} doit rester un lecteur"


def test_funiculaire_n_appelle_que_ce_qui_existe_dans_main():
    """`funiculaire.gd` atteint ce qui reste à `main.gd` par `main.X`, appel que Godot ne contrôle qu'à l'exécution :
    chaque X doit y être déclaré (ou être une méthode de nœud). Un nom retiré de main.gd se verrait ici."""
    import re
    scripts = RACINE / "moteur" / "scripts"
    funi = (scripts / "funiculaire.gd").read_text(encoding="utf-8")
    main = (scripts / "main.gd").read_text(encoding="utf-8")
    declares = set(re.findall(r"^(?:static )?(?:var|const|func) (\w+)", main, re.M))
    noeud = set("""add_child remove_child get_tree get_viewport get_node get_node_or_null has_node get_parent find_child
        get_children create_tween set_process is_inside_tree get_world_3d move_child get_process_delta_time
        get_physics_process_delta_time global_position global_transform is_processing to_local to_global
        set_physics_process queue_free get_window""".split())
    code = "\n".join(l.split("#")[0] for l in funi.splitlines())
    inconnus = sorted({x for x in re.findall(r"\bmain\.(\w+)\b", code) if x not in declares and x not in noeud})
    assert not inconnus, inconnus
    # et rien de ce que funiculaire.gd possède n'est demandé à main
    siens = set(re.findall(r"^(?:var|const|func) (\w+)", funi, re.M))
    detours = sorted({x for x in re.findall(r"\bmain\.(\w+)\b", code) if x in siens and x not in declares})
    assert not detours, detours
