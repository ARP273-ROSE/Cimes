"""Emblème de chaque station dans le lanceur : un médaillon dessiné ici, à partir de son sommet le plus connu.

Ce ne sont pas les logos officiels des stations : ce sont des marques déposées, qui ne peuvent pas être redistribuées
avec un logiciel public. Chacun peut en revanche poser le sien sur sa machine : une image `<identifiant>.png` (ou
.jpg, .svg) dans le dossier `logos` de ses données remplace le médaillon de cette station.
"""
from __future__ import annotations

from pathlib import Path

from PyQt6 import QtCore, QtGui
from PyQt6.QtCore import QPointF, Qt

# identifiant → (ciel haut, ciel bas, silhouettes [(couleur, [(x, y) en 0–100])], neige [[(x, y)]], soleil (x, y, r) ou None)
NEIGE = "#F4F7FC"
DESSINS = {
    # le Cervin : pyramide à l'épaule gauche, sommet légèrement penché
    "zermatt-cervinia": ("#1D3B6F", "#E8A56B", [
        ("#3A4A6B", [(0, 78), (18, 66), (30, 72), (46, 60), (60, 70), (80, 58), (100, 70), (100, 100), (0, 100)]),
        ("#1B2540", [(22, 100), (38, 62), (44, 56), (50, 30), (55, 16), (58, 15), (60, 24), (66, 44), (74, 60), (86, 100)])],
        [[(55, 16), (58, 15), (60, 24), (64, 38), (60, 34), (57, 42), (54, 33), (51, 38), (52, 27)]], None),
    # le mont Blanc en dôme, l'aiguille du Midi et sa flèche
    "vallee-de-chamonix": ("#234B7A", "#C7DCF0", [
        ("#DCE6F4", [(0, 62), (14, 50), (30, 40), (46, 34), (60, 36), (74, 46), (88, 56), (100, 62), (100, 100), (0, 100)]),
        ("#22304E", [(40, 100), (58, 62), (64, 48), (67, 50), (70, 34), (71.2, 22), (72.4, 34), (76, 50), (80, 46), (88, 66), (100, 84), (100, 100)]),
        ("#182238", [(0, 84), (12, 70), (20, 76), (30, 64), (40, 78), (52, 100), (0, 100)])],
        [[(30, 40), (46, 34), (60, 36), (54, 41), (46, 39), (38, 44)]], None),
    # trois vallées : trois sommets, trois creux
    "les-3-vallees": ("#2A5C8F", "#BFE0F2", [
        ("#6F86A8", [(0, 70), (20, 34), (36, 62), (50, 26), (64, 62), (80, 34), (100, 70), (100, 100), (0, 100)]),
        ("#26395A", [(0, 100), (0, 86), (18, 72), (34, 90), (50, 70), (66, 90), (82, 72), (100, 86), (100, 100)])],
        [[(20, 34), (27, 46), (22, 44), (18, 50), (14, 44)], [(50, 26), (58, 42), (52, 39), (48, 46), (43, 39)],
         [(80, 34), (86, 44), (82, 42), (78, 49), (73, 46)]], None),
    # les portes du soleil : le soleil entre deux versants, crête dentelée
    "portes-du-soleil": ("#F2A541", "#FCE2A6", [
        ("#7A5C6E", [(0, 60), (8, 44), (14, 52), (20, 38), (27, 50), (34, 62), (42, 78), (50, 86), (58, 78), (66, 60), (73, 46), (80, 54),
                     (87, 40), (94, 50), (100, 44), (100, 100), (0, 100)]),
        ("#3B2C45", [(0, 100), (0, 84), (20, 74), (40, 90), (50, 94), (62, 88), (82, 74), (100, 84), (100, 100)])],
        [[(20, 38), (27, 50), (22, 47), (18, 52), (14, 52)], [(87, 40), (94, 50), (89, 48), (85, 53), (80, 54)]], (50, 58, 15)),
    # la Grande Motte : dôme glaciaire, arête à droite
    "tignes-val-disere": ("#1F4E86", "#BBD9F0", [
        ("#5E7AA0", [(0, 72), (16, 58), (30, 66), (44, 52), (100, 76), (100, 100), (0, 100)]),
        ("#EEF3FA", [(8, 100), (24, 70), (38, 46), (50, 32), (60, 27), (68, 30), (76, 42), (88, 70), (96, 100)]),
        ("#22355A", [(60, 27), (68, 30), (76, 42), (88, 70), (96, 100), (70, 100), (72, 70), (66, 48)])],
        [], None),
    # alpages et sapins sous un sommet arrondi
    "praz-de-lys-sommand": ("#2F6F9F", "#CDE7F3", [
        ("#8FA7C2", [(0, 64), (22, 44), (40, 56), (58, 36), (80, 54), (100, 46), (100, 100), (0, 100)]),
        ("#F1F5FA", [(0, 100), (0, 80), (24, 68), (50, 76), (76, 66), (100, 78), (100, 100)]),
        ("#1E4034", [(14, 84), (20, 62), (26, 84)]), ("#1E4034", [(26, 88), (33, 60), (40, 88)]),
        ("#1E4034", [(66, 82), (72, 58), (78, 82)])],
        [[(58, 36), (66, 44), (60, 43), (55, 48), (50, 44)]], None),
}
DEFAUT = ("#274C77", "#A9CCE3", [
    ("#5C7696", [(0, 74), (24, 50), (40, 64), (60, 34), (82, 62), (100, 52), (100, 100), (0, 100)]),
    ("#243754", [(0, 100), (0, 88), (30, 76), (56, 90), (80, 78), (100, 88), (100, 100)])],
    [[(60, 34), (68, 46), (62, 44), (58, 50), (52, 44)]], None)


def _personnel(donnees: Path | None, identifiant: str) -> QtGui.QPixmap | None:
    if donnees is None or not identifiant or "/" in identifiant or "\\" in identifiant or identifiant.startswith("."):
        return None
    for extension in ("png", "jpg", "svg"):
        chemin = Path(donnees) / "logos" / f"{identifiant}.{extension}"
        try:
            if chemin.is_file() and chemin.stat().st_size <= 4 << 20:
                image = QtGui.QPixmap(str(chemin))
                if not image.isNull():
                    return image
        except OSError:
            continue
    return None


def embleme(identifiant: str, cote: int, donnees: Path | None = None) -> QtGui.QPixmap:
    """Médaillon carré de `cote` pixels pour cette station (image personnelle si elle existe)."""
    image = QtGui.QPixmap(cote, cote)
    image.fill(Qt.GlobalColor.transparent)
    p = QtGui.QPainter(image)
    p.setRenderHint(QtGui.QPainter.RenderHint.Antialiasing)
    p.setRenderHint(QtGui.QPainter.RenderHint.SmoothPixmapTransform)
    perso = _personnel(donnees, identifiant)
    if perso is not None:
        reduit = perso.scaled(cote, cote, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation)
        p.drawPixmap((cote - reduit.width()) // 2, (cote - reduit.height()) // 2, reduit)
        p.end()
        return image
    haut, bas, silhouettes, neiges, soleil = DESSINS.get(identifiant, DEFAUT)
    e = cote / 100.0
    rond = QtGui.QPainterPath()
    rond.addEllipse(QtCore.QRectF(2 * e, 2 * e, 96 * e, 96 * e))
    p.setClipPath(rond)
    ciel = QtGui.QLinearGradient(0, 0, 0, cote)
    ciel.setColorAt(0.0, QtGui.QColor(haut))
    ciel.setColorAt(1.0, QtGui.QColor(bas))
    p.fillRect(0, 0, cote, cote, ciel)
    p.setPen(Qt.PenStyle.NoPen)
    if soleil is not None:
        p.setBrush(QtGui.QColor(255, 244, 200, 90))
        p.drawEllipse(QPointF(soleil[0] * e, soleil[1] * e), soleil[2] * 1.6 * e, soleil[2] * 1.6 * e)
        p.setBrush(QtGui.QColor("#FFF3C4"))
        p.drawEllipse(QPointF(soleil[0] * e, soleil[1] * e), soleil[2] * e, soleil[2] * e)

    def polygone(points, couleur):
        p.setBrush(QtGui.QColor(couleur))
        p.drawPolygon(QtGui.QPolygonF([QPointF(x * e, y * e) for x, y in points]))

    for couleur, points in silhouettes:
        polygone(points, couleur)
    for points in neiges:
        polygone(points, NEIGE)
    p.setClipping(False)
    p.setBrush(Qt.BrushStyle.NoBrush)
    p.setPen(QtGui.QPen(QtGui.QColor(255, 255, 255, 230), max(1.5, 2.2 * e)))
    p.drawEllipse(QtCore.QRectF(2 * e, 2 * e, 96 * e, 96 * e))
    p.end()
    return image
