"""Image d'une station pour le lanceur : recadre et allège une capture du jeu (banc `banc_images_lanceur.gd`).

  images_lanceur.py CAPTURE.png IDENTIFIANT [--centre=0.5]     → cimes_lanceur/images/IDENTIFIANT.jpg

Capture du jeu seulement : jamais de photo. `--centre` : hauteur du milieu du cadre dans la capture (0 en haut, 1 en bas).
"""
import argparse
from pathlib import Path

from PIL import Image

TAILLE = (1280, 540)
IMAGES = Path(__file__).resolve().parent.parent / "cimes_lanceur" / "images"


def recadrer(source: Path, centre: float) -> Image.Image:
    im = Image.open(source).convert("RGB")
    h = round(im.width * TAILLE[1] / TAILLE[0])
    haut = min(max(round(im.height * centre - h / 2), 0), im.height - h)
    return im.crop((0, haut, im.width, haut + h)).resize(TAILLE, Image.LANCZOS)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("capture", type=Path)
    p.add_argument("identifiant")
    p.add_argument("--centre", type=float, default=0.5)
    a = p.parse_args()
    IMAGES.mkdir(exist_ok=True)
    sortie = IMAGES / f"{a.identifiant}.jpg"
    image = recadrer(a.capture, a.centre)
    for qualite in range(84, 50, -4):                 # (forêts et rochers pèsent plus lourd)
        image.save(sortie, quality=qualite, optimize=True, progressive=True)      # (sans métadonnées)
        if sortie.stat().st_size < 190_000:
            break
    print(sortie, sortie.stat().st_size)
