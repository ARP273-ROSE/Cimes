"""Icônes du lanceur : dessinées ici, au trait, sur une grille de 24, dans la couleur demandée (thème clair ou sombre).

Chaque icône est une suite de traits : « M x y » lève le crayon, « L x y » trace, « C » courbe, « Z » ferme,
« O cx cy r » cercle, « R x y l h r » rectangle arrondi. « * » devant le dessin : formes pleines.
"""
from __future__ import annotations

from PyQt6 import QtCore, QtGui
from PyQt6.QtCore import Qt

DESSINS = {
    "jouer": "*M 8 5.2 L 19 12 L 8 18.8 Z",
    "pause": "M 9 6 L 9 18 M 15 6 L 15 18",
    "etoile": "M 12 3.8 L 14.5 9.1 L 20.3 9.8 L 16 13.8 L 17.2 19.6 L 12 16.7 L 6.8 19.6 L 8 13.8 L 3.7 9.8 L 9.5 9.1 Z",
    "recherche": "O 11 11 6 M 15.5 15.5 L 20 20",
    "telecharger": "M 12 4 L 12 15 M 7.5 10.8 L 12 15.2 L 16.5 10.8 M 5 19.5 L 19 19.5",
    "coche": "M 5.5 12.5 L 10 17 L 18.5 7.5",
    "maj": "M 19 12 C 19 16 16 19 12 19 C 8 19 5 16 5 12 C 5 8 8 5 12 5 C 14.6 5 16.8 6.2 18 8.2 M 18.6 4.4 L 18.4 8.6 L 14.2 8.4",
    "corbeille": "M 5 7 L 19 7 M 9.5 7 L 9.5 4.5 L 14.5 4.5 L 14.5 7 M 7 7 L 7.8 19.5 L 16.2 19.5 L 17 7 M 10.5 10.5 L 10.7 16 M 13.5 10.5 L 13.3 16",
    "plus": "M 12 5.5 L 12 18.5 M 5.5 12 L 18.5 12",
    "alerte": "M 12 4.5 L 20.5 19 L 3.5 19 Z M 12 10 L 12 14 M 12 16.6 L 12 16.7",
    "info": "O 12 12 8.2 M 12 11.2 L 12 16 M 12 8 L 12 8.1",
    "question": "O 12 12 8.2 M 9.7 9.8 C 9.7 6.9 14.3 6.9 14.3 9.8 C 14.3 11.6 12 11.8 12 13.7 M 12 16.3 L 12 16.4",
    "chevron_droit": "M 9.5 6.5 L 15 12 L 9.5 17.5",
    "chevron_bas": "M 6.5 9.5 L 12 15 L 17.5 9.5",
    "relief": "M 3 19 L 9.5 7 L 13 13 L 15.2 10 L 21 19 Z M 7.6 10.6 L 9.6 12 L 11.2 10",
    "remontee": "M 3 7.5 L 21 4 M 12 5.8 L 12 10 R 6.5 10 11 9 2.2 M 6.5 14.5 L 17.5 14.5 M 12 10 L 12 14.5",
    "carte": "M 4 6.5 L 9.5 4.5 L 14.5 6.5 L 20 4.5 L 20 17.5 L 14.5 19.5 L 9.5 17.5 L 4 19.5 Z M 9.5 4.5 L 9.5 17.5 M 14.5 6.5 L 14.5 19.5",
    "siege": "M 5 4 L 19 4 M 12 4 L 12 9 M 7 9 L 17 9 M 7 9 L 7 15.5 L 17 15.5 L 17 9 M 8.5 15.5 L 8.5 19.5 M 15.5 15.5 L 15.5 19.5",
    "ordinateur": "R 4 5 16 11 1.6 M 9 19.5 L 15 19.5 M 12 16 L 12 19.5",
    "message": "R 4 5 16 11.5 2.4 M 8.5 16.5 L 8.5 20 L 12.5 16.5 M 8 9.2 L 16 9.2 M 8 12.4 L 13 12.4",
    "hors_ligne": "M 4 9.6 C 8.6 5.6 15.4 5.6 20 9.6 M 7 13 C 10 10.6 14 10.6 17 13 M 12 17 L 12 17.1 M 5 4.5 L 19 19.5",
    "decor": "R 3.8 5 16.4 14 2 M 4 16 L 9 10.5 L 13 14.6 L 15.6 12.4 L 20 16.4 O 15.8 8.8 1.2",
    "fermer": "M 7 7 L 17 17 M 17 7 L 7 17",
}
_PLEIN = {"etoile"}          # peut aussi se dessiner remplie


def chemin(nom: str) -> QtGui.QPainterPath:
    p = QtGui.QPainterPath()
    mots = DESSINS[nom].lstrip("*").split()
    tailles = {"M": 2, "L": 2, "C": 6, "Z": 0, "O": 3, "R": 5}
    i = 0
    while i < len(mots):
        ordre = mots[i]
        n = tailles[ordre]
        v = [float(x) for x in mots[i + 1:i + 1 + n]]
        i += 1 + n
        if ordre == "M":
            p.moveTo(*v)
        elif ordre == "L":
            p.lineTo(*v)
        elif ordre == "C":
            p.cubicTo(*v)
        elif ordre == "Z":
            p.closeSubpath()
        elif ordre == "O":
            p.addEllipse(QtCore.QPointF(v[0], v[1]), v[2], v[2])
        else:
            p.addRoundedRect(QtCore.QRectF(*v[:4]), v[4], v[4])
    return p


def dessiner(p: QtGui.QPainter, nom: str, cadre: QtCore.QRectF, couleur: str, plein: bool = False, trait: float = 1.7) -> None:
    """Dessine l'icône dans `cadre` avec le peintre donné."""
    p.save()
    p.setRenderHint(QtGui.QPainter.RenderHint.Antialiasing)
    p.translate(cadre.topLeft())
    p.scale(cadre.width() / 24.0, cadre.height() / 24.0)
    c = QtGui.QColor(couleur)
    p.setPen(QtGui.QPen(c, trait, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
    p.setBrush(c if DESSINS[nom].startswith("*") or (plein and nom in _PLEIN) else Qt.BrushStyle.NoBrush)
    p.drawPath(chemin(nom))
    p.restore()


def image(nom: str, cote: int, couleur: str, plein: bool = False) -> QtGui.QPixmap:
    ecran = QtGui.QGuiApplication.primaryScreen()
    dpr = max(1.0, ecran.devicePixelRatio() if ecran else 1.0)
    im = QtGui.QPixmap(round(cote * dpr), round(cote * dpr))
    im.setDevicePixelRatio(dpr)
    im.fill(Qt.GlobalColor.transparent)
    p = QtGui.QPainter(im)
    dessiner(p, nom, QtCore.QRectF(0, 0, cote, cote), couleur, plein)
    p.end()
    return im


def icone(nom: str, couleur: str, eteint: str | None = None, cote: int = 20, plein: bool = False) -> QtGui.QIcon:
    ic = QtGui.QIcon(image(nom, cote, couleur, plein))
    ic.addPixmap(image(nom, cote, eteint or couleur, plein), QtGui.QIcon.Mode.Disabled)
    return ic
