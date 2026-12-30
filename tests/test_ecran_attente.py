"""Écran de chargement : le décor (outils/dessin_attente.py) et le mouvement (attente_voie.gd) parlent du même téléphérique."""
import base64
import json
import re
import sys
import zlib
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RACINE / "outils"))


def _gd(nom):
    return (RACINE / "moteur_cimes" / nom).read_text(encoding="utf-8")


def _constantes(texte):
    c = {}
    for nom, valeur in re.findall(r"(?m)^const (\w+): \w+ = (.+?)(?:\s+#.*)?$", texte):
        nombres = [float(x) for x in re.findall(r"-?\d+(?:\.\d+)?(?:e-?\d+)?", valeur.replace("Vector2", ""))]
        c[nom] = nombres
    return c


def test_meme_geometrie_que_le_dessin():
    # (lu comme du texte : le dessin demande numpy, absent de certaines machines d'essai)
    objets = (RACINE / "outils" / "attente_objets.py").read_text(encoding="utf-8")
    py = {}
    for noms, valeurs in re.findall(r"(?m)^([A-Z_]+(?:, [A-Z_]+)*) = ([-()\d., ]+?)(?:\s+#.*)?$", objets):
        n = [float(x) for x in re.findall(r"-?\d+(?:\.\d+)?", valeurs)]
        noms = noms.split(", ")
        py.update({noms[0]: n} if len(noms) == 1 else dict(zip(noms, ([x] for x in n))))
    gd = _constantes(_gd("attente_voie.gd"))
    for nom in ("ANCRE", "PYLONE", "SABOT_HAUT", "RAIL_FIN", "RAYON_PYLONE", "RAYON_HAUT", "GALETS", "CAISSE", "SUSPENTE", "SOL_BAS", "SOL_HAUT",
                "LOIN", "POULIE", "DEVIATION", "MOTRICE", "TENDEUR", "DEV_BAS", "DEV_HAUT", "SOUS_SABOT", "R_GALET", "R_SUPPORT", "DEMI_TRACTEUR", "GALETS_PYLONE", "GALETS_HAUT"):
        assert gd[nom] == py[nom], nom
    # les brins verticaux tombent juste sur les deux bords des grandes poulies : le câble y est tangent
    (bx, _), (hx, _), (dx, _) = gd["MOTRICE"], gd["TENDEUR"], gd["LOIN"]
    r, q = gd["POULIE"][0], gd["DEVIATION"][0]
    assert gd["DEV_BAS"][0] - q == bx + r and gd["DEV_BAS"][2] + dx - q == bx - r
    assert gd["DEV_HAUT"][0] + q == hx - r and gd["DEV_HAUT"][2] + dx + q == hx + r


def test_une_seule_grandeur_et_jamais_d_attente():
    ecran, voie, porte = _gd("ecran_attente.gd"), _gd("attente_voie.gd"), _gd("porte.gd")
    assert re.findall(r"(?m)^\s+_montre = (.+)$", ecran) == ["_voies[0].part"]        # barre, pourcentage, cabines, poulies
    assert "s = part * long_totale" in voie
    gd = _constantes(voie)
    levees = [int(x) / 1000.0 for x in re.findall(r"maintenant - _fini_depuis > (\d+)", porte)]
    assert levees and all(x == gd["LEVEE"][0] for x in levees) and gd["ARRIVEE"][0] < gd["LEVEE"][0]


def test_dessin_lisible_et_pose():
    texte = _gd("attente_dessin.tres")
    assert texte == (RACINE / "moteur" / "cimes" / "attente_dessin.tres").read_text(encoding="utf-8")
    brut = zlib.decompress(base64.b64decode(re.search(r'PackedByteArray\("([^"]+)"\)', texte)[1]))
    assert len(brut) == int(re.search(r"metadata/taille = (\d+)", texte)[1])
    debut = 4 + int.from_bytes(brut[:4], "little")
    tete = json.loads(brut[4:debut])
    for nom, c in tete["couches"].items():
        n, ni = c["n"], c["ni"]
        assert c["tailles"] == [8 * n, 12 * n, (2 if n <= 65535 else 4) * ni], nom
        assert ni % 3 == 0 and debut + c["debut"] + sum(c["tailles"]) <= len(brut), nom
    code = _gd("ecran_attente.gd")
    for nom in ("ciel", "relief", "fond_gares", "milieu", "milieu_pres", "facades", "avant", "noel", "noel_gares", "cabine", "paire", "balancier", "chassis", "galet", "poulie", "deviation"):
        assert nom in tete["couches"] and f'"{nom}"' in code
    for nom in ("galet_bras", "poulie_bras", "deviation_bras"):
        assert nom in tete["couches"]


def test_matieres_sur_le_fil_principal():
    code = _gd("ecran_attente.gd")
    assert "Thread" not in code and "WorkerThreadPool" not in code
