#!/usr/bin/env python3
"""Range les logos redessinés (dessins.py) dans une image par station et une image commune, avec leur table.

  fabriquer.py DOSSIER_DU_MOTEUR     écrit DOSSIER/logos/*.png et DOSSIER/logos/logos.json

Lit outils/logos_remontees.json (relevé des emplacements). Un logo vu dans plusieurs stations va dans l'image commune ;
sa définition suit sa plus grande taille dans le jeu. Rien n'est téléchargé, aucune photo n'est lue.
"""
import json
import sys
from pathlib import Path

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))
from PIL import Image  # noqa: E402

from dessins import LOGOS  # noqa: E402
from plume import Plume  # noqa: E402

COTE, MARGE = 1024, 8
PX_CABINE, PX_GARE, PX_MAXI = 330.0, 120.0, 508      # points par mètre, largeur maximale


def usages(releve: dict) -> dict:
    """logo → {"stations": …, "px": largeur voulue}."""
    u: dict = {}
    for s, v in releve["stations"].items():
        for bloc in list(v["secteurs"].values()) + list(v["lignes"].values()):
            for genre in ("cabine", "siege", "gare", "panneau"):
                if genre in bloc.get("douteux", []):
                    continue                      # (relevé sans photo qui le montre : jamais posé)
                for p in bloc.get(genre, []):
                    e = u.setdefault(p["logo"], {"stations": set(), "px": 96.0})
                    e["stations"].add(s)
                    e["px"] = max(e["px"], p["largeur"] * (PX_GARE if genre == "gare" else PX_CABINE))
                    for q in variantes(p["logo"]) if genre == "gare" else []:
                        f = u.setdefault(q, {"stations": set(), "px": 96.0})
                        f["stations"].add(s)
                        f["px"] = max(f["px"], e["px"])
    return u


def dessiner(cle: str, px: float) -> Image.Image:
    l, f, reglages = LOGOS[cle]
    h = max(24, min(300, round(min(px, PX_MAXI) * 100.0 / l)))
    p = Plume(l, h)
    f(p, **reglages)
    return p.fini()


def encre(image: Image.Image) -> list:
    """Couleur moyenne de l'encre (0 à 1) : comparée à celle de la tôle, pour ne pas poser un logo qui ne s'y lirait pas."""
    somme, poids = [0.0, 0.0, 0.0], 0.0
    for *rvb, a in image.convert("RGBA").getdata():
        somme = [x + a * y / 255 for x, y in zip(somme, rvb)]
        poids += a
    return [round(x / max(poids, 1.0), 2) for x in somme]


def variantes(cle: str) -> list:
    """Les autres tirages du même logo (sombre, gris, blanc), pour une gare dont la tôle du jeu n'a pas la teinte de la vraie."""
    base = cle
    for fin in ("_blanc", "_noir", "_gris"):
        base = base.removesuffix(fin)
    return [k for k in (base, base + "_noir", base + "_gris", base + "_blanc") if k in LOGOS and k != cle]


def ranger(images: dict) -> tuple:
    """Étagères, du plus haut au plus bas : image finale et rectangles."""
    x = y = MARGE
    etage, places = 0, {}
    for cle, im in sorted(images.items(), key=lambda e: (-e[1].height, e[0])):
        if x + im.width + MARGE > COTE:
            x, y, etage = MARGE, y + etage + MARGE, 0
        places[cle] = (x, y)
        x += im.width + MARGE
        etage = max(etage, im.height)
    haut = (y + etage + MARGE + 3) // 4 * 4
    feuille = Image.new("RGBA", (COTE, haut), (255, 255, 255, 0))
    for cle, (px, py) in places.items():
        feuille.paste(images[cle], (px, py))
    return feuille, {c: [*places[c], images[c].width, images[c].height] for c in places}


def principal(moteur: Path) -> None:
    releve = json.loads((ICI.parent / "logos_remontees.json").read_text(encoding="utf-8"))
    u = usages(releve)
    feuilles: dict = {}
    for cle, e in u.items():
        s = next(iter(e["stations"])) if len(e["stations"]) == 1 else "commun"
        feuilles.setdefault(s, {})[cle] = dessiner(cle, e["px"])
    sortie = moteur / "logos"
    sortie.mkdir(exist_ok=True)
    table: dict = {"images": {}, "logos": {}, "encres": {}, "variantes": {}, "stations": {}}
    for s, images in sorted(feuilles.items()):
        feuille, rects = ranger(images)
        feuille.save(sortie / f"{s}.png", optimize=True)
        table["images"][s] = list(feuille.size)
        for cle, r in rects.items():
            table["logos"][cle] = [s, *r]
            table["encres"][cle] = encre(images[cle])
        print(f"{s} : {len(images)} logos, {feuille.width} x {feuille.height}, {(sortie / (s + '.png')).stat().st_size // 1024} Ko")
    for s, v in releve["stations"].items():
        def court(bloc):
            return {g: [[p["logo"], p["ou"], p["largeur"]] for p in bloc[g]] for g in ("cabine", "siege", "gare", "panneau")
                    if g in bloc and g not in bloc.get("douteux", [])}
        table["stations"][s] = {"secteurs": {k: court(b) for k, b in v["secteurs"].items()}, "lignes": {k: court(b) for k, b in v["lignes"].items()}}
    table["variantes"] = {k: variantes(k) for k in u if variantes(k)}
    table["a_part"] = sorted({k for v in releve["stations"].values() for k, b in v["lignes"].items() if b.get("a_part")})
    table["caisses"] = {k: b["caisse"] for v in releve["stations"].values() for k, b in v["lignes"].items() if "caisse" in b}
    (sortie / "logos.json").write_text(json.dumps(table, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    principal(Path(sys.argv[1]))
