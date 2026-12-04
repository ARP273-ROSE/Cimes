#!/usr/bin/env python3
"""Logo de Cimes : UNE source SVG (logo.svg), tout le reste en est rendu.

    QT_QPA_PLATFORM=offscreen python make_logo.py      (PyQt6 + Pillow)

Trois cimes enneigées sur un ciel de nuit, un câble tendu d'un bord à l'autre et une cabine
suspendue. Sorties : logo.svg (la source), logo_{16,32,64,128,256,512,1024}.png,
logo.png (= 256), logo.ico (Windows, multi-tailles) et logo.icns (macOS).
"""
import sys
from pathlib import Path

ICI = Path(__file__).resolve().parent
NUIT, NUIT_BAS, ROCHE, ROCHE_2, NEIGE, GLACIER, CABINE = "#1B3A57", "#0F2233", "#2E4A63", "#3B5C79", "#F2F6FA", "#4FA3D9", "#E0A23A"


def construire_svg() -> str:
    n = 512
    return f'''<?xml version="1.0" encoding="UTF-8"?>
<svg width="{n}" height="{n}" viewBox="0 0 {n} {n}" xmlns="http://www.w3.org/2000/svg">
  <defs>
    <linearGradient id="ciel" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="{NUIT}"/>
      <stop offset="100%" stop-color="{NUIT_BAS}"/>
    </linearGradient>
  </defs>
  <rect x="16" y="16" width="480" height="480" rx="96" fill="url(#ciel)"/>
  <polygon points="264,404 392,214 492,404" fill="{ROCHE}"/>
  <polygon points="392,214 352,294 380,280 398,306 420,282 440,310" fill="{NEIGE}"/>
  <polygon points="27,404 132,236 244,404" fill="{ROCHE}"/>
  <polygon points="132,236 96,294 120,284 138,306 156,286 176,306" fill="{NEIGE}"/>
  <polygon points="134,404 256,150 384,404" fill="{ROCHE_2}"/>
  <polygon points="256,150 206,254 236,238 258,270 282,240 312,266" fill="{NEIGE}"/>
  <path d="M16 402 L496 402 L496 400 A96 96 0 0 1 400 496 L112 496 A96 96 0 0 1 16 400 Z" fill="{ROCHE_2}"/>
  <path d="M20 150 Q 256 232 492 96" fill="none" stroke="{GLACIER}" stroke-width="9" stroke-linecap="round"/>
  <line x1="318" y1="174" x2="318" y2="208" stroke="{GLACIER}" stroke-width="8" stroke-linecap="round"/>
  <rect x="284" y="206" width="68" height="56" rx="14" fill="{CABINE}"/>
  <rect x="294" y="216" width="48" height="20" rx="6" fill="{NUIT_BAS}"/>
</svg>
'''


def rendre(svg: Path, sortie: Path, taille: int) -> None:
    from PyQt6.QtCore import QRectF
    from PyQt6.QtGui import QImage, QPainter
    from PyQt6.QtSvg import QSvgRenderer
    img = QImage(taille, taille, QImage.Format.Format_ARGB32)
    img.fill(0)
    p = QPainter(img)
    p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
    p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform, True)
    QSvgRenderer(str(svg)).render(p, QRectF(0, 0, taille, taille))
    p.end()
    img.save(str(sortie), "PNG")


def main():
    from PyQt6.QtWidgets import QApplication
    app = QApplication(sys.argv)  # noqa: F841 — requis pour le rendu
    svg = ICI / "logo.svg"
    svg.write_text(construire_svg(), encoding="utf-8")
    for taille in (16, 32, 64, 128, 256, 512, 1024):
        rendre(svg, ICI / f"logo_{taille}.png", taille)
    (ICI / "logo.png").write_bytes((ICI / "logo_256.png").read_bytes())
    from PIL import Image
    img = Image.open(ICI / "logo_1024.png").convert("RGBA")
    img.save(ICI / "logo.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48),
                                      (64, 64), (128, 128), (256, 256)])
    img.save(ICI / "logo.icns")
    print("logo.svg -> logo_*.png, logo.png, logo.ico, logo.icns")


if __name__ == "__main__":
    main()
