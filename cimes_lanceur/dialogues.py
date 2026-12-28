"""Boîtes de dialogue du lanceur : toutes sur le même modèle, boutons nommés d'après ce qu'ils font, dans la langue choisie."""
from __future__ import annotations

from pathlib import Path

from PyQt6 import QtCore, QtGui, QtWidgets
from PyQt6.QtCore import Qt

from . import icones, style
from .i18n import tr

RACINE = Path(__file__).resolve().parent.parent
_TONS = {"info": ("info", "sur_doux", "doux"), "question": ("question", "sur_doux", "doux"),
         "alerte": ("alerte", "ocre", "ocre_doux"), "fait": ("coche", "vert", "vert_doux"),
         "message": ("message", "sur_doux", "doux"), "ordinateur": ("ordinateur", "sur_doux", "doux"),
         "maj": ("maj", "sur_doux", "doux")}


def pastille(ton: str, cote: int = 48) -> QtGui.QPixmap:
    """Icône dans un rond de couleur douce."""
    nom, trait, fond = _TONS[ton]
    im = icones.image(nom, cote, style.C[trait])
    rond = QtGui.QPixmap(im.size())
    rond.setDevicePixelRatio(im.devicePixelRatio())
    rond.fill(Qt.GlobalColor.transparent)
    p = QtGui.QPainter(rond)
    p.setRenderHint(QtGui.QPainter.RenderHint.Antialiasing)
    p.setPen(Qt.PenStyle.NoPen)
    p.setBrush(QtGui.QColor(style.C[fond]))
    p.drawEllipse(QtCore.QRectF(0, 0, cote, cote))
    m = cote * 0.22
    icones.dessiner(p, nom, QtCore.QRectF(m, m, cote - 2 * m, cote - 2 * m), style.C[trait])
    p.end()
    return rond


class Boite(QtWidgets.QDialog):
    """Une icône, un titre, un texte, des boutons. `details` : texte technique, replié."""

    def __init__(self, parent, titre: str, texte: str = "", ton: str = "info", details: str = "", image: QtGui.QPixmap | None = None):
        super().__init__(parent)
        self.setWindowTitle(titre)
        self.setMinimumWidth(440)
        self.choix = None
        racine = QtWidgets.QVBoxLayout(self)
        racine.setContentsMargins(24, 22, 24, 20)
        racine.setSpacing(16)
        haut = QtWidgets.QHBoxLayout()
        haut.setSpacing(18)
        dessin = QtWidgets.QLabel()
        dessin.setPixmap(image if image is not None else pastille(ton))
        haut.addWidget(dessin, 0, Qt.AlignmentFlag.AlignTop)
        self.corps = QtWidgets.QVBoxLayout()
        self.corps.setSpacing(8)
        self.titre = QtWidgets.QLabel(titre)
        self.titre.setObjectName("titre_boite")
        self.titre.setWordWrap(True)
        self.corps.addWidget(self.titre)
        self.texte = QtWidgets.QLabel(texte)
        self.texte.setWordWrap(True)
        self.texte.setOpenExternalLinks(True)
        self.texte.setMinimumWidth(350)
        self.texte.setTextInteractionFlags(Qt.TextInteractionFlag.TextBrowserInteraction)
        self.texte.setFocusPolicy(Qt.FocusPolicy.NoFocus)
        self.texte.setVisible(bool(texte))
        self.corps.addWidget(self.texte)
        haut.addLayout(self.corps, 1)
        racine.addLayout(haut)
        if details:
            bouton = QtWidgets.QPushButton(tr("dlg.details"))
            bouton.setObjectName("discret")
            bouton.setCheckable(True)
            bouton.setIcon(icones.icone("chevron_droit", style.C["second"]))
            zone = QtWidgets.QPlainTextEdit(details)
            zone.setReadOnly(True)
            zone.setFixedHeight(120)
            zone.hide()

            def replier(ouvert):
                zone.setVisible(ouvert)
                bouton.setIcon(icones.icone("chevron_bas" if ouvert else "chevron_droit", style.C["second"]))
                self.adjustSize()
            bouton.toggled.connect(replier)
            racine.addWidget(bouton, 0, Qt.AlignmentFlag.AlignLeft)
            racine.addWidget(zone)
        self.boutons = QtWidgets.QHBoxLayout()
        self.boutons.setSpacing(10)
        self.boutons.addStretch(1)
        racine.addStretch(1)
        racine.addLayout(self.boutons)

    def bouton(self, texte: str, choix=None, principal: bool = False) -> QtWidgets.QPushButton:
        """Ajoute un bouton qui ferme la boîte ; `choix` est ce que rend `montrer`. Échap : comme fermer (rend None)."""
        b = QtWidgets.QPushButton(texte)
        b.setAutoDefault(False)
        if principal:
            b.setObjectName("principal")
            b.setDefault(True)
        b.clicked.connect(lambda: self._fermer(choix))
        self.boutons.addWidget(b)
        return b

    def _fermer(self, choix):
        self.choix = choix
        self.accept()

    def montrer(self):
        self.exec()
        choix = self.choix
        self.deleteLater()
        return choix


def informer(parent, titre: str, texte: str = "", ton: str = "info") -> None:
    b = Boite(parent, titre, texte, ton)
    b.bouton(tr("dlg.fermer"), principal=True)
    b.montrer()


def avertir(parent, titre: str, texte: str = "", details: str = "") -> None:
    b = Boite(parent, titre, texte, "alerte", details)
    b.bouton(tr("dlg.fermer"), principal=True)
    b.montrer()


def demander(parent, titre: str, texte: str, oui: str, non: str = "", ton: str = "question", efface: bool = False) -> bool:
    """Vrai si l'utilisateur choisit `oui` (verbe de l'action). Échap ou fermeture : non. `efface` : la touche Entrée
    ne suffit pas à effacer quelque chose, c'est « Annuler » qui a la main."""
    b = Boite(parent, titre, texte, ton)
    renoncer = b.bouton(non or tr("dlg.annuler"), False)
    faire = b.bouton(oui, True, principal=not efface)
    (renoncer if efface else faire).setFocus()
    if efface:
        renoncer.setDefault(True)
    return b.montrer() is True


def a_propos(parent, version: str) -> None:
    logo = QtGui.QPixmap(str(RACINE / "logo_256.png"))
    if not logo.isNull():
        logo.setDevicePixelRatio(logo.width() / 84)
    b = Boite(parent, tr("a_propos.titre", version=version), tr("a_propos.texte"), image=None if logo.isNull() else logo)
    b.setWindowTitle(tr("menu.a_propos").replace("&", ""))
    b.bouton(tr("dlg.fermer"), principal=True)
    b.montrer()


def signaler(parent) -> str:
    """Texte du signalement, ou « » si l'utilisateur renonce. On ne peut pas envoyer un texte vide."""
    b = Boite(parent, tr("signal.titre"), tr("signal.invite"), "message")
    b.setMinimumWidth(580)
    zone = QtWidgets.QPlainTextEdit()
    zone.setPlaceholderText(tr("signal.exemple"))
    zone.setAccessibleName(tr("signal.invite"))
    zone.setTabChangesFocus(True)
    zone.setMinimumHeight(150)
    b.corps.addWidget(zone)
    note = QtWidgets.QLabel(tr("signal.note"))
    note.setObjectName("secondaire")
    note.setWordWrap(True)
    b.corps.addWidget(note)
    b.bouton(tr("dlg.annuler"), "")
    envoyer = b.bouton(tr("signal.envoyer"), True, principal=True)
    envoyer.setEnabled(False)
    zone.textChanged.connect(lambda: envoyer.setEnabled(bool(zone.toPlainText().strip())))
    zone.setFocus()
    b.exec()
    texte = zone.toPlainText().strip() if b.choix is True else ""
    b.deleteLater()
    return texte


class Avancement(QtWidgets.QDialog):
    """Mise à jour de l'application en cours : pas de bouton, elle se ferme seule."""

    def __init__(self, parent, titre: str, texte: str):
        super().__init__(parent)
        self.setWindowTitle(titre)
        self.setWindowModality(Qt.WindowModality.WindowModal)
        self.setMinimumWidth(440)
        boite = QtWidgets.QVBoxLayout(self)
        boite.setContentsMargins(24, 22, 24, 24)
        boite.setSpacing(12)
        t = QtWidgets.QLabel(titre)
        t.setObjectName("titre_boite")
        boite.addWidget(t)
        self.texte = QtWidgets.QLabel(texte)
        self.texte.setWordWrap(True)
        boite.addWidget(self.texte)
        self.barre = QtWidgets.QProgressBar()
        self.barre.setTextVisible(False)
        self.barre.setFixedHeight(8)
        self.barre.setRange(0, 0)
        boite.addWidget(self.barre)
        self._libre = False

    def avancer(self, pourcent: int) -> None:
        self.barre.setRange(0, 100)
        self.barre.setValue(pourcent)

    def finir(self) -> None:
        self._libre = True
        self.close()

    def reject(self):
        pass                                          # (Échap ne doit pas cacher une pose en cours)

    def closeEvent(self, ev):
        ev.accept() if self._libre else ev.ignore()
