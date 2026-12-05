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
