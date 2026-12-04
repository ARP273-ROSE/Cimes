#!/usr/bin/env python3
"""Convertit un relief en image (altitude = base + (256·R + V) × échelle, rangée 0 au nord)
en grille carrée de flottants 32 bits, lue par `cimes importer-pn --relief`.

  relief_png_vers_f32.py IMAGE SORTIE.f32 --ouest X --est X --nord Z --sud Z [--base 1300] [--echelle 0.1] [--pas 25]

L'image d'origine n'a pas forcément des mailles carrées : elle est rééchantillonnée
(bilinéaire) sur une grille au pas demandé, calée sur le coin nord-ouest.
Affiche sur la sortie standard l'argument à donner à `--relief`.
"""
import argparse

import numpy as np
from PIL import Image

p = argparse.ArgumentParser()
p.add_argument("image")
p.add_argument("sortie")
for nom in ("ouest", "est", "nord", "sud"):
    p.add_argument("--" + nom, type=float, required=True)
p.add_argument("--base", type=float, default=1300.0)
p.add_argument("--echelle", type=float, default=0.1)
p.add_argument("--pas", type=float, default=25.0)
a = p.parse_args()

rvb = np.asarray(Image.open(a.image).convert("RGB"), dtype=np.float64)
h = a.base + (256.0 * rvb[:, :, 0] + rvb[:, :, 1]) * a.echelle
nz0, nx0 = h.shape
nx = int((a.est - a.ouest) // a.pas) + 1
nz = int((a.sud - a.nord) // a.pas) + 1
# position de chaque nœud de la grille de sortie, en mailles de l'image
fx = np.arange(nx) * a.pas / ((a.est - a.ouest) / (nx0 - 1))
fz = np.arange(nz) * a.pas / ((a.sud - a.nord) / (nz0 - 1))
i = np.clip(fx.astype(int), 0, nx0 - 2)
j = np.clip(fz.astype(int), 0, nz0 - 2)
u = (fx - i)[None, :]
v = (fz - j)[:, None]
haut = h[j][:, i] * (1 - u) + h[j][:, i + 1] * u
bas = h[j + 1][:, i] * (1 - u) + h[j + 1][:, i + 1] * u
(haut * (1 - v) + bas * v).astype("<f4").tofile(a.sortie)
print(f"{a.sortie},{nx},{nz},{a.ouest},{a.nord},{a.pas}")
