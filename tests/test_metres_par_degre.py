"""Une seule longueur du degré de latitude : celle du jeu. Avec une autre (111 195 m, rayon moyen de la Terre), un édifice
posé à la main tombe à côté de sa ligne : 0,3 à 0,8 m au Sancy, 6,3 m à Charlannes (30/12/2026)."""
import json
import math
import re
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
JEU = 111320.0
DEGRE = re.compile(r"(?<![\w.])11[01][_ ]?\d{3}(?:\.\d+)?(?![\w.]*\w)")
ORIGINES = {"sancy": (45.535, 2.81)}


def autres_degres(texte: str) -> set:
    """Valeurs de 110 500 à 111 700 employées avec une multiplication, une division ou une affectation, hors celle du jeu."""
    vus = set()
    for ligne in texte.splitlines():
        for m in DEGRE.finditer(ligne.split("#")[0]):
            v = float(m.group().replace("_", "").replace(" ", ""))
            autour = ligne[:m.start()].rstrip()[-1:] + ligne[m.end():].lstrip()[:1]
            if 110500.0 <= v <= 111700.0 and v != JEU and re.search(r"[*/=]", autour):
                vus.add(v)
    return vus


def test_une_seule_longueur_du_degre():
    assert autres_degres("z = (la0 - la) * 111195.0") == {111195.0} and not autres_degres("M_LAT = 111_320.0")
    fautes = {}
    for dossier, motif in (("outils", "*.py"), ("moteur", "*.gd"), ("moteur_cimes", "*.gd"), ("crates", "*.rs")):
        for f in (RACINE / dossier).rglob(motif):
            nom = f.relative_to(RACINE).as_posix()
            if "/target/" in nom:
                continue
            v = autres_degres(f.read_text(encoding="utf-8", errors="replace"))
            if v:
                fautes[nom] = sorted(v)
    assert not fautes, f"longueur du degré autre que {JEU:.0f} m : {fautes}"


def test_gares_baties_sous_les_bouts_de_leur_ligne():
    """Ligne ajoutée dont l'édifice porte les quais (« quai_bati ») : un édifice a son nez au bout de la ligne, à 0,2 m près."""
    vues = 0
    for station, (la0, lo0) in ORIGINES.items():
        d = json.loads((RACINE / "outils" / "complements" / f"{station}.json").read_text(encoding="utf-8"))
        m_lon = JEU * math.cos(math.radians(la0))
        for cle, ligne in d["lignes_ajoutees"].items():
            bati = d["cables"].get(cle, {}).get("quai_bati")
            for bout in ("aval", "amont"):
                if bati not in ("les_deux", bout):
                    continue
                x, z = (ligne[bout][1] - lo0) * m_lon, (la0 - ligne[bout][0]) * JEU
                ecart, nom = min((math.hypot(e["x"] - x, e["z"] - z), e["cle"]) for e in d["edifices"])
                assert ecart < 0.2, f"{cle}, gare {bout} : {nom} à {ecart:.2f} m du bout de la ligne"
                vues += 1
    assert vues >= 2
