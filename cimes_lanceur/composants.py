"""Pièces visuelles du lanceur : la liste des stations rangée par pays et massif, la grande image, les chiffres clés.

Elles ne savent rien des téléchargements ni du moteur : la fenêtre leur donne ce qu'il faut montrer.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path

from PyQt6 import QtCore, QtGui, QtWidgets
from PyQt6.QtCore import QRectF, Qt

from . import emblemes, icones, style
from .i18n import tr

IMAGES = Path(__file__).resolve().parent / "images"
ROLE_NOM = Qt.ItemDataRole.UserRole                 # nom du fichier de la station ; vide pour un titre
ROLE_LIGNE = Qt.ItemDataRole.UserRole + 1           # Ligne ou Titre
_cache: dict = {}


@dataclass
class Titre:
    """Titre de pays (grand) ou de massif (petit, avec sa région à droite)."""
    texte: str
    droite: str = ""
    pays: bool = False


@dataclass
class Ligne:
    """Une station dans la liste."""
    identifiant: str
    nom: str
    sous: str = ""
    etat: str = ""                 # « », « installe », « propose », « maj », « cours », « pause », « refus », « attente »
    texte_etat: str = ""           # pourcentage
    favori: bool = False
    probleme: bool = False
    donnees: Path | None = field(default=None, compare=False)


def photo(identifiant: str) -> QtGui.QPixmap | None:
    """Capture du jeu livrée pour cette station, si elle existe."""
    if identifiant not in _cache:
        fichier = IMAGES / f"{identifiant}.jpg"
        sur = bool(identifiant) and identifiant.replace("-", "").isalnum()
        im = QtGui.QPixmap(str(fichier)) if sur and fichier.is_file() else QtGui.QPixmap()
        _cache[identifiant] = None if im.isNull() else im
    return _cache[identifiant]


def remplir(source: QtGui.QPixmap, largeur: int, hauteur: int, dpr: float) -> QtGui.QPixmap:
    """Image recadrée au centre pour couvrir exactement largeur × hauteur."""
    l, h = max(1, round(largeur * dpr)), max(1, round(hauteur * dpr))
    g = source.scaled(l, h, Qt.AspectRatioMode.KeepAspectRatioByExpanding, Qt.TransformationMode.SmoothTransformation)
    r = g.copy((g.width() - l) // 2, (g.height() - h) // 2, l, h)
    r.setDevicePixelRatio(dpr)
    return r


def vignette(identifiant: str, largeur: int, hauteur: int, dpr: float, donnees: Path | None) -> QtGui.QPixmap:
    """Petite image : celle que l'utilisateur a posée, sinon la capture du jeu, sinon le paysage dessiné."""
    cle = (identifiant, largeur, hauteur, dpr, str(donnees))
    if cle not in _cache:
        perso = emblemes.personnel(donnees, identifiant)
        if perso is not None:
            _cache[cle] = remplir(perso, largeur, hauteur, dpr)
        else:
            _cache[cle] = remplir(photo(identifiant) or emblemes.paysage(identifiant, 480, 300), largeur, hauteur, dpr)
    return _cache[cle]


def oublier_images() -> None:
    _cache.clear()


# ---------------------------------------------------------------------------------------------- liste des stations
class Delegue(QtWidgets.QStyledItemDelegate):
    """Dessine une ligne de la liste : titre de pays, titre de massif ou station."""

    def sizeHint(self, option, index):
        d = index.data(ROLE_LIGNE)
        h = option.fontMetrics.height()
        if isinstance(d, Titre):
            return QtCore.QSize(100, h + (19 if d.pays else 13))
        return QtCore.QSize(100, max(60, 3 * h + 10))

    def paint(self, p, option, index):
        d = index.data(ROLE_LIGNE)
        if d is None:
            return
        p.save()
        p.setRenderHint(QtGui.QPainter.RenderHint.Antialiasing)
        p.setRenderHint(QtGui.QPainter.RenderHint.SmoothPixmapTransform)
        (self._titre if isinstance(d, Titre) else self._station)(p, option, QRectF(option.rect), d)
        p.restore()

    def _titre(self, p, option, r, d):
        c = style.C
        f = QtGui.QFont(option.font)
        f.setWeight(QtGui.QFont.Weight.Bold if d.pays else QtGui.QFont.Weight.DemiBold)
        f.setPointSizeF(option.font.pointSizeF() + (2.5 if d.pays else 0))
        p.setFont(f)
        p.setPen(QtGui.QColor(c["texte"] if d.pays else c["action"]))
        zone = r.adjusted(10, 0, -12, -4)
        bas = Qt.AlignmentFlag.AlignBottom
        p.drawText(zone, int(bas | Qt.AlignmentFlag.AlignLeft), d.texte)
        if d.droite:
            f.setWeight(QtGui.QFont.Weight.Normal)
            f.setPointSizeF(option.font.pointSizeF() - 0.5)
            p.setFont(f)
            p.setPen(QtGui.QColor(c["second"]))
            p.drawText(zone, int(bas | Qt.AlignmentFlag.AlignRight), d.droite)

    def _station(self, p, option, r, d):
        c = style.C
        choisi = bool(option.state & QtWidgets.QStyle.StateFlag.State_Selected)
        cadre = r.adjusted(2, 1, -2, -1)
        if choisi or option.state & QtWidgets.QStyle.StateFlag.State_MouseOver:
            p.setPen(Qt.PenStyle.NoPen)
            p.setBrush(QtGui.QColor(c["doux"] if choisi else c["creux"]))
            p.drawRoundedRect(cadre, 9, 9)
        if choisi:                                              # (repère qui ne tient pas qu'à la couleur du fond)
            p.setBrush(QtGui.QColor(c["action"]))
            p.drawRoundedRect(QRectF(cadre.left(), cadre.top() + 10, 4, cadre.height() - 20), 2, 2)
        encre, second = c["sur_doux"] if choisi else c["texte"], c["sur_doux"] if choisi else c["second"]
        # vignette
        cote = QRectF(cadre.left() + 11, cadre.center().y() - 22, 68, 44)
        rond = QtGui.QPainterPath()
        rond.addRoundedRect(cote, 7, 7)
        p.save()
        p.setClipPath(rond)
        if d.etat == "attente":
            p.setOpacity(0.45)
        p.drawPixmap(cote.topLeft(), vignette(d.identifiant, 68, 44, p.device().devicePixelRatioF(), d.donnees))
        p.restore()
        # état du décor, à droite
        droite = cadre.right() - 9
        droite = self._etat(p, option, d, droite, cadre.center().y(), second)
        if d.favori:
            icones.dessiner(p, "etoile", QRectF(droite - 16, cadre.center().y() - 8, 16, 16), c["ocre"], plein=True)
            droite -= 20
        # nom sur deux lignes au plus, puis le détail
        texte = QRectF(cote.right() + 11, cadre.top(), droite - cote.right() - 17, cadre.height())
        fn = QtGui.QFont(option.font)
        fn.setWeight(QtGui.QFont.Weight.DemiBold)
        lignes = couper(d.nom, fn, texte.width(), 2)
        mn = QtGui.QFontMetricsF(fn)
        fs = QtGui.QFont(option.font)
        fs.setPointSizeF(option.font.pointSizeF() - 0.75)
        ms = QtGui.QFontMetricsF(fs)
        haut = mn.height() * 0.94
        y = texte.center().y() - (haut * len(lignes) + (ms.height() if d.sous else 0)) / 2
        p.setFont(fn)
        p.setPen(QtGui.QColor(encre))
        for ligne in lignes:
            p.drawText(QtCore.QPointF(texte.left(), y + mn.ascent()), ligne)
            y += haut
        p.setFont(fs)
        p.setPen(QtGui.QColor(c["rouge"] if d.probleme else second))
        p.drawText(QtCore.QPointF(texte.left(), y + ms.ascent() + 1), ms.elidedText(d.sous, Qt.TextElideMode.ElideRight, texte.width()))

    @staticmethod
    def _etat(p, option, d, droite, y, second) -> float:
        """Dessine l'état du décor contre le bord droit ; rend la nouvelle limite droite du texte."""
        c = style.C
        if d.etat == "installe":                                # pastille « HD »
            f = QtGui.QFont(option.font)
            f.setPointSizeF(option.font.pointSizeF() - 1.5)
            f.setWeight(QtGui.QFont.Weight.Bold)
            m = QtGui.QFontMetricsF(f)
            l = m.horizontalAdvance("HD") + 12
            cadre = QRectF(droite - l, y - 9, l, 18)
            p.setPen(Qt.PenStyle.NoPen)
            p.setBrush(QtGui.QColor(c["vert_doux"]))
            p.drawRoundedRect(cadre, 9, 9)
            p.setFont(f)
            p.setPen(QtGui.QColor(c["vert"]))
            p.drawText(cadre, int(Qt.AlignmentFlag.AlignCenter), "HD")
            return droite - l - 4
        nom, couleur = {"propose": ("telecharger", second), "maj": ("maj", c["ocre"]), "cours": ("telecharger", c["action"]),
                        "pause": ("pause", c["ocre"]), "refus": ("alerte", c["rouge"]),
                        "attente": ("telecharger", c["action"])}.get(d.etat, ("", ""))
        if not nom:
            return droite
        if d.texte_etat:
            f = QtGui.QFont(option.font)
            f.setPointSizeF(option.font.pointSizeF() - 1)
            f.setWeight(QtGui.QFont.Weight.DemiBold)
            l = QtGui.QFontMetricsF(f).horizontalAdvance("100 %") + 2      # (largeur fixe : rien ne bouge quand ça avance)
            p.setFont(f)
            p.setPen(QtGui.QColor(couleur))
            p.drawText(QRectF(droite - l, y - 12, l, 24), int(Qt.AlignmentFlag.AlignVCenter | Qt.AlignmentFlag.AlignRight), d.texte_etat)
            return droite - l - 4
        icones.dessiner(p, nom, QRectF(droite - 18, y - 9, 18, 18), couleur)
        return droite - 22


def couper(texte: str, police: QtGui.QFont, largeur: float, maxi: int) -> list[str]:
    """Texte réparti sur `maxi` lignes au plus, la dernière abrégée par « … » si besoin."""
    m = QtGui.QFontMetricsF(police)
    lignes, mots = [], texte.split(" ")
    while mots and len(lignes) < maxi - 1:
        n = 1
        while n < len(mots) and m.horizontalAdvance(" ".join(mots[:n + 1])) <= largeur:
            n += 1
        lignes.append(m.elidedText(" ".join(mots[:n]), Qt.TextElideMode.ElideRight, largeur))
        mots = mots[n:]
    if mots:
        lignes.append(m.elidedText(" ".join(mots), Qt.TextElideMode.ElideRight, largeur))
    return lignes


class ListeStations(QtWidgets.QListWidget):
    """Stations rangées sous leur pays et leur massif. Flèches du clavier et premières lettres : d'une station à l'autre."""

    def __init__(self, parent=None):
        super().__init__(parent)
        self.setObjectName("stations")
        self.setItemDelegate(Delegue(self))
        self.setMouseTracking(True)
        self.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        self.setVerticalScrollMode(QtWidgets.QAbstractItemView.ScrollMode.ScrollPerPixel)

    def remplir(self, lignes: list, choisi: str | None) -> None:
        """`lignes` : Titre, ou (nom de fichier, Ligne, bulle d'aide, texte pour lecteur d'écran)."""
        self.blockSignals(True)
        place = self.verticalScrollBar().value()
        self.clear()
        for e in lignes:
            if isinstance(e, Titre):
                item = QtWidgets.QListWidgetItem(e.texte)
                item.setFlags(Qt.ItemFlag.NoItemFlags)
                item.setData(ROLE_LIGNE, e)
            else:
                nom, ligne, bulle, dit = e
                item = QtWidgets.QListWidgetItem(ligne.nom)
                item.setData(ROLE_NOM, nom)
                item.setData(ROLE_LIGNE, ligne)
                item.setToolTip(bulle)
                item.setData(Qt.ItemDataRole.AccessibleTextRole, dit)
            self.addItem(item)
            if item.data(ROLE_NOM) and item.data(ROLE_NOM) == choisi:
                self.setCurrentItem(item)
        self.verticalScrollBar().setValue(place)
        self.blockSignals(False)

    def paintEvent(self, ev):
        super().paintEvent(ev)
        if self.count() == 0:                         # (sinon : un grand cadre blanc, sans explication)
            p = QtGui.QPainter(self.viewport())
            p.setPen(QtGui.QColor(style.C["second"]))
            p.drawText(self.viewport().rect().adjusted(24, 24, -24, -24),
                       QtCore.Qt.AlignmentFlag.AlignHCenter | QtCore.Qt.AlignmentFlag.AlignTop | QtCore.Qt.TextFlag.TextWordWrap,
                       tr("vide.liste"))

    def resizeEvent(self, ev):
        super().resizeEvent(ev)
        if self.currentItem() is not None:
            self.scrollToItem(self.currentItem())

    def item_de(self, nom: str) -> QtWidgets.QListWidgetItem | None:
        return next((self.item(i) for i in range(self.count()) if self.item(i).data(ROLE_NOM) == nom), None)

    def noms(self) -> list[str]:
        """Fichiers des stations montrées, dans l'ordre."""
        return [n for n in (self.item(i).data(ROLE_NOM) for i in range(self.count())) if n]

    def titres(self) -> list[str]:
        return [self.item(i).text() for i in range(self.count()) if not self.item(i).data(ROLE_NOM)]


# ---------------------------------------------------------------------------------------------- fiche de la station
class GrandeImage(QtWidgets.QWidget):
    """La station en grand, coins arrondis, recadrée à la largeur de la fiche."""

    def __init__(self, parent=None):
        super().__init__(parent)
        self._id = ""
        self._pret: tuple = ()
        self.setSizePolicy(QtWidgets.QSizePolicy.Policy.Expanding, QtWidgets.QSizePolicy.Policy.Fixed)
        self.setFixedHeight(200)

    def montrer(self, identifiant: str) -> None:
        if identifiant != self._id:
            self._id = identifiant
            self.update()

    def ajuster(self, largeur: int, hauteur_fenetre: int) -> None:
        self.setFixedHeight(max(130, min(round(largeur * 0.42), round(hauteur_fenetre * 0.36))))

    def paintEvent(self, _ev):
        p = QtGui.QPainter(self)
        p.setRenderHint(QtGui.QPainter.RenderHint.Antialiasing)
        cle = (self._id, self.width(), self.height(), self.devicePixelRatioF())
        if self._pret[:1] != (cle,):
            source = photo(self._id) or emblemes.paysage(self._id, 1280, 540)
            self._pret = (cle, remplir(source, self.width(), self.height(), cle[3]))
        rond = QtGui.QPainterPath()
        rond.addRoundedRect(QRectF(self.rect()), 12, 12)
        p.setClipPath(rond)
        p.drawPixmap(0, 0, self._pret[1])
        p.end()


class Chiffre(QtWidgets.QFrame):
    """Un chiffre clé : icône, valeur, ce qu'elle compte."""

    def __init__(self, icone: str, parent=None):
        super().__init__(parent)
        self.setObjectName("carte")
        self._icone = icone
        boite = QtWidgets.QHBoxLayout(self)
        boite.setContentsMargins(12, 9, 8, 9)
        boite.setSpacing(10)
        self.dessin = QtWidgets.QLabel()
        boite.addWidget(self.dessin)
        colonne = QtWidgets.QVBoxLayout()
        colonne.setSpacing(0)
        self.valeur = QtWidgets.QLabel()
        self.valeur.setObjectName("chiffre")
        self.legende = QtWidgets.QLabel()
        self.legende.setObjectName("secondaire")
        colonne.addWidget(self.valeur)
        colonne.addWidget(self.legende)
        boite.addLayout(colonne, 1)

    def poser(self, valeur: str, legende: str) -> None:
        self.valeur.setText(valeur)
        self.legende.setText(legende)
        self.dessin.setPixmap(icones.image(self._icone, 26, style.C["action"]))


def nombre(n: int, langue: str) -> str:
    """11893 → « 11 893 » (espace fine insécable) ou « 11,893 »."""
    return f"{n:,}".replace(",", "\u202f" if langue == "fr" else ",")
