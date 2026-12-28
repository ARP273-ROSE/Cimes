"""Fenêtre du lanceur : à gauche les stations rangées par pays et massif, à droite celle qu'on a choisie.

Rien de long ne tourne sur le fil de l'interface : la vérification des paquets (signature,
empreintes, décodage — faite par le cœur) et le relevé de la machine passent par un fil de
travail, et reviennent par un signal Qt. La fenêtre reste donc réactive même avec un paquet
de plusieurs centaines de Mio sur un disque lent.

Voisins : `massifs` (où se range une station), `composants` (liste, image, chiffres), `dialogues` (boîtes),
`style` (thèmes clair et sombre), `icones`.
"""
from __future__ import annotations

import shutil
import threading
import time
from pathlib import Path

from PyQt6 import QtCore, QtGui, QtWidgets
from PyQt6.QtCore import Qt

from . import __version__, coeur, composants, dialogues, icones, massifs, packs, stations_en_ligne, style
from .i18n import LANGUES, definir_langue, langue, tr

import os as _os
import sys as _sys

# Mode « développement » (paquets non signés) : ni dans un lanceur empaqueté, ni sans CIMES_DEV=1.
_DEV_PERMIS = not getattr(_sys, "frozen", False) and _os.environ.get("CIMES_DEV") == "1"

RACINE = Path(__file__).resolve().parent.parent
MANUEL_EN_LIGNE = "https://github.com/ARP273-ROSE/Cimes/blob/main/docs/{nom}"


def _html(t: str) -> str:
    return (t or "").replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\n", "<br>")


# Code de sortie du moteur 3D quand la station, authentique, ne porte pas ses données (moteur/scripts/main.gd).
CODE_STATION_SANS_3D = 4
CODE_RELANCE = 87      # (moteur/scripts/versions_remontees.gd : le jeu demande à être relancé sur la même station)

STATION_ESSAI = "demo.cimes"
TOUTES, FAVORIS = "", "favoris"   # filtres de la liste, en plus des codes de pays


ATTENTE_COUPURE = 60_000          # ms avant de retenter la file des décors après une coupure


class Bandeau(QtWidgets.QFrame):
    """Message en haut de la fenêtre, avec ses boutons ; n'empêche jamais de jouer."""

    def __init__(self, icone: str, parent=None):
        super().__init__(parent)
        self.setObjectName("bandeau")
        self._icone = icone
        self._ligne = QtWidgets.QHBoxLayout(self)
        self._ligne.setContentsMargins(14, 8, 8, 8)
        self._ligne.setSpacing(10)
        self.dessin = QtWidgets.QLabel()
        self.texte = QtWidgets.QLabel()
        self.texte.setWordWrap(True)
        self._ligne.addWidget(self.dessin)
        self._ligne.addWidget(self.texte, 1)
        self.boutons: list[QtWidgets.QPushButton] = []
        self.hide()

    def montrer(self, texte: str, boutons: list) -> None:
        """`boutons` : [(libellé, action, nom de style)]."""
        for b in self.boutons:
            b.hide()
            b.deleteLater()
        self.boutons = []
        for libelle, action, nom in boutons:
            b = QtWidgets.QPushButton(libelle)
            b.setObjectName(nom)
            b.clicked.connect(lambda _=False, a=action: a())
            self._ligne.addWidget(b)
            self.boutons.append(b)
        self.texte.setText(texte)
        self.rhabiller()
        self.show()

    def rhabiller(self) -> None:
        self.dessin.setPixmap(icones.image(self._icone, 22, style.C["sur_doux"]))


class Fenetre(QtWidgets.QMainWindow):
    """Fenêtre principale du lanceur."""

    _verifiee = QtCore.pyqtSignal(int, object)        # (numéro de passe, coeur.Station)
    _machine = QtCore.pyqtSignal(object)              # dict du relevé
    _maj_signal = QtCore.pyqtSignal(object, bool)
    _catalogue_signal = QtCore.pyqtSignal(object)     # décors proposés en ligne
    _decor_fini = QtCore.pyqtSignal(str, str)         # (station, code d'erreur ou « »)
    _stations_signal = QtCore.pyqtSignal(object)      # stations remises à jour depuis la version « stations »
    _arrivee_signal = QtCore.pyqtSignal(str, object, object)   # (fichier, octets reçus, total) d'une station qui se télécharge

    def __init__(self, donnees: Path):
        super().__init__()
        self.donnees = Path(donnees)
        self.dossier_stations = self.donnees / "stations"
        try:
            self.dossier_stations.mkdir(parents=True, exist_ok=True)
        except OSError:
            pass
        self.reglages = QtCore.QSettings(str(self.donnees / "reglages.ini"), QtCore.QSettings.Format.IniFormat)
        self.stations: dict[str, coeur.Station] = {}       # nom de fichier → verdict
        self._verdicts: dict = {}                    # chemin → ((taille, date, dev), Station) : déjà vérifiées cette fois-ci
        self._arrivees: dict[str, tuple] = {}        # stations qui se téléchargent : fichier → (reçu, total)
        self._choisi = str(self.reglages.value("stations/choisie", "") or "")
        self._favoris = {n for n in str(self.reglages.value("stations/favoris", "") or "").split("|") if n}
        self._filtre = TOUTES
        self._passe = 0
        self._moteur: QtCore.QProcess | None = None
        self._maj_info: dict | None = None
        self.setWindowTitle("Cimes")
        logo = RACINE / "logo_256.png"
        if logo.exists():
            self.setWindowIcon(QtGui.QIcon(str(logo)))
        self._catalogue: dict = {}
        self._catalogue_etat = "recherche"           # « recherche », « lu » ou « injoignable »
        self._tous = str(self.reglages.value("decors/tous", "") or "")   # « oui », « pause » ou « » (rien demandé)
        self._premier = ""                           # station à faire passer devant les autres
        self._jouee = ""                             # station de la partie en cours
        self._debits: list = []                      # [instant, station, octets] : temps restant
        self._decor: dict = {}              # téléchargement en cours : station, fait, total, phase, arret
        self._profil: dict = {}
        self._icone_decor: tuple = ()
        self.setMinimumSize(860, 540)
        self._taille_de_depart()
        self._traducteur_qt = QtCore.QTranslator(self)
        self._traduire_qt()
        self._construire()
        self._construire_menus()
        self._traduire()
        self._verifiee.connect(self._recevoir_station)
        self._machine.connect(self._recevoir_machine)
        self._maj_signal.connect(self._update_result)
        self._catalogue_signal.connect(self._recevoir_catalogue)
        self._decor_fini.connect(self._decor_termine)
        self._stations_signal.connect(self._stations_rafraichies)
        self._arrivee_signal.connect(self._station_avance)
        self.liste.setFocus()                        # (flèches pour choisir, Entrée pour jouer)
        self._minuteur_decor = QtCore.QTimer(self)
        self._minuteur_decor.setInterval(400)
        self._minuteur_decor.timeout.connect(self._afficher_decor)
        self._pose_theme = False
        try:
            QtWidgets.QApplication.styleHints().colorSchemeChanged.connect(self._theme_du_systeme)
        except AttributeError:
            pass                                     # (Qt < 6.5 : le thème du système n'est lu qu'au démarrage)
        self.actualiser()
        self._fil(lambda: self._emettre(self._machine, coeur.profil_machine()), "cimes-machine")

    # ------------------------------------------------------------------ fils de travail
    # Un fil qui émet un signal vers une fenêtre en cours de destruction fait planter l'interpréteur à la sortie
    # (2 arrêts sur 40 de « run.py --check », relevés le 05/12/2026) : les fils sont suivis, n'émettent plus rien
    # une fois la fenêtre fermée, et la fermeture les attend un court instant.
    def _fil(self, travail, nom: str):
        fil = threading.Thread(target=travail, daemon=True, name=nom)
        self._fils = [f for f in getattr(self, "_fils", []) if f.is_alive()] + [fil]
        fil.start()

    def _emettre(self, signal, *valeurs):
        if not getattr(self, "_fermee", False):
            signal.emit(*valeurs)

    def attendre_fils(self, delai: float = 5.0):
        """Ferme le robinet des signaux, puis attend la fin des fils de travail (au plus `delai` secondes)."""
        self._fermee = True
        for fil in getattr(self, "_fils", []):
            fil.join(delai)

    # ------------------------------------------------------------------ construction
    def _taille_de_depart(self):
        ecran = QtGui.QGuiApplication.primaryScreen()
        libre = ecran.availableGeometry() if ecran else QtCore.QRect(0, 0, 1280, 800)
        self.resize(min(1240, max(860, libre.width() - 40)), min(820, max(540, libre.height() - 60)))
        gardee = self.reglages.value("fenetre/geometrie")
        if isinstance(gardee, QtCore.QByteArray):
            self.restoreGeometry(gardee)

    def _construire(self):
        centre = QtWidgets.QWidget()
        centre.setObjectName("fond")
        self.setCentralWidget(centre)
        racine = QtWidgets.QVBoxLayout(centre)
        racine.setContentsMargins(20, 12, 20, 4)
        racine.setSpacing(12)
        racine.addLayout(self._construire_entete())
        self.bandeau_maj = Bandeau("maj")
        self.bandeau_incident = Bandeau("alerte")
        racine.addWidget(self.bandeau_maj)
        racine.addWidget(self.bandeau_incident)
        corps = QtWidgets.QHBoxLayout()
        corps.setSpacing(18)
        corps.addWidget(self._construire_gauche())
        corps.addWidget(self._construire_fiche(), 1)
        racine.addLayout(corps, 1)
        self.statusBar().setSizeGripEnabled(False)
        self.version = QtWidgets.QLabel()
        self.statusBar().addPermanentWidget(self.version)

    def _construire_entete(self):
        entete = QtWidgets.QHBoxLayout()
        entete.setSpacing(12)
        logo = QtGui.QPixmap(str(RACINE / "logo_128.png"))
        if not logo.isNull():
            logo.setDevicePixelRatio(logo.width() / 38)
            image = QtWidgets.QLabel()
            image.setPixmap(logo)
            entete.addWidget(image)
        titre = QtWidgets.QLabel("Cimes")
        titre.setObjectName("titre")
        entete.addWidget(titre)
        self.sous_titre = QtWidgets.QLabel()
        self.sous_titre.setObjectName("sous_titre")
        entete.addWidget(self.sous_titre, 0, Qt.AlignmentFlag.AlignVCenter)
        entete.addStretch(1)
        self.barre_menus = QtWidgets.QMenuBar()
        self.barre_menus.setNativeMenuBar(False)       # (dans l'en-tête, pareil sur les trois systèmes)
        self.barre_menus.setSizePolicy(QtWidgets.QSizePolicy.Policy.Minimum, QtWidgets.QSizePolicy.Policy.Preferred)
        entete.addWidget(self.barre_menus, 0, Qt.AlignmentFlag.AlignVCenter)
        return entete

    def _construire_gauche(self):
        cote = QtWidgets.QWidget()
        cote.setFixedWidth(368)
        gauche = QtWidgets.QVBoxLayout(cote)
        gauche.setContentsMargins(0, 0, 0, 0)
        gauche.setSpacing(9)
        self.recherche = QtWidgets.QLineEdit()
        self.recherche.setClearButtonEnabled(True)
        self._loupe = self.recherche.addAction(QtGui.QIcon(), QtWidgets.QLineEdit.ActionPosition.LeadingPosition)
        self.recherche.textChanged.connect(lambda *_: self._remplir_liste())
        self.recherche.returnPressed.connect(self._premier_resultat)
        self.recherche.installEventFilter(self)
        gauche.addWidget(self.recherche)
        self._ligne_puces = QtWidgets.QHBoxLayout()
        self._ligne_puces.setSpacing(6)
        self._ligne_puces.addStretch(1)
        gauche.addLayout(self._ligne_puces)
        self._puces: dict[str, QtWidgets.QPushButton] = {}
        self._groupe_puces = QtWidgets.QButtonGroup(self)
        self.liste = composants.ListeStations()
        self.liste.currentItemChanged.connect(lambda item, _=None: self._choix_dans_la_liste(item))
        self.liste.itemDoubleClicked.connect(lambda *_: self.lancer())
        for touche in (Qt.Key.Key_Return, Qt.Key.Key_Enter):
            r = QtGui.QShortcut(QtGui.QKeySequence(touche), self.liste, context=Qt.ShortcutContext.WidgetShortcut)
            r.activated.connect(self.lancer)
        gauche.addWidget(self.liste, 1)

        self.carte_tous = QtWidgets.QFrame()
        self.carte_tous.setObjectName("carte")
        boite = QtWidgets.QVBoxLayout(self.carte_tous)
        boite.setContentsMargins(14, 11, 14, 12)
        boite.setSpacing(8)
        self.titre_tous = QtWidgets.QLabel()
        self.titre_tous.setObjectName("titre_carte")
        haut = QtWidgets.QHBoxLayout()
        haut.addWidget(self.titre_tous, 1)
        self.btn_tous = QtWidgets.QPushButton()
        self.btn_tous.clicked.connect(self._action_carte_tous)
        haut.addWidget(self.btn_tous)
        boite.addLayout(haut)
        self.etat_tous = QtWidgets.QLabel()
        self.etat_tous.setObjectName("secondaire")
        self.etat_tous.setWordWrap(True)
        boite.addWidget(self.etat_tous)
        self.barre_tous = self._barre()
        self.barre_tous.setRange(0, 1000)
        boite.addWidget(self.barre_tous)
        gauche.addWidget(self.carte_tous)
        return cote

    @staticmethod
    def _barre() -> QtWidgets.QProgressBar:
        b = QtWidgets.QProgressBar()
        b.setTextVisible(False)
        b.setFixedHeight(8)
        b.hide()
        return b

    def _construire_fiche(self):
        self.defile = QtWidgets.QScrollArea()                  # (la fiche défile si la fenêtre est petite)
        self.defile.setWidgetResizable(True)
        self.defile.setFrameShape(QtWidgets.QFrame.Shape.NoFrame)
        self.defile.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        self.defile.setFocusPolicy(Qt.FocusPolicy.NoFocus)
        page = QtWidgets.QWidget()
        page.setObjectName("defile")
        self.defile.setWidget(page)
        self.defile.viewport().setAutoFillBackground(False)
        fiche = QtWidgets.QVBoxLayout(page)
        fiche.setContentsMargins(0, 0, 6, 8)
        fiche.setSpacing(12)
        self.image = composants.GrandeImage()
        fiche.addWidget(self.image)

        tete = QtWidgets.QHBoxLayout()
        tete.setSpacing(14)
        noms = QtWidgets.QVBoxLayout()
        noms.setSpacing(2)
        self.fil_lieu = QtWidgets.QLabel()
        self.fil_lieu.setObjectName("fil")
        self.nom = QtWidgets.QLabel()
        self.nom.setObjectName("nom_station")
        self.nom.setWordWrap(True)
        self.etat = QtWidgets.QLabel()
        self.etat.setWordWrap(True)
        for w in (self.fil_lieu, self.nom, self.etat):
            noms.addWidget(w)
        tete.addLayout(noms, 1)
        self.btn_favori = QtWidgets.QPushButton()
        self.btn_favori.setObjectName("discret")
        self.btn_favori.setIconSize(QtCore.QSize(24, 24))
        self.btn_favori.clicked.connect(self.basculer_favori)
        tete.addWidget(self.btn_favori, 0, Qt.AlignmentFlag.AlignVCenter)
        self.btn_lancer = QtWidgets.QPushButton()
        self.btn_lancer.setObjectName("jouer")
        self.btn_lancer.setMinimumWidth(190)
        self.btn_lancer.setIconSize(QtCore.QSize(22, 22))
        self.btn_lancer.clicked.connect(self.lancer)
        tete.addWidget(self.btn_lancer, 0, Qt.AlignmentFlag.AlignVCenter)
        fiche.addLayout(tete)

        self.probleme = QtWidgets.QFrame()                     # station refusée, ou aucune station
        self.probleme.setObjectName("probleme")
        boite = QtWidgets.QVBoxLayout(self.probleme)
        boite.setContentsMargins(18, 14, 18, 14)
        boite.setSpacing(10)
        self.texte_probleme = QtWidgets.QLabel()
        self.texte_probleme.setWordWrap(True)
        self.texte_probleme.setTextInteractionFlags(Qt.TextInteractionFlag.TextSelectableByMouse)
        boite.addWidget(self.texte_probleme)
        self.btn_probleme = QtWidgets.QPushButton()
        self.btn_probleme.clicked.connect(lambda: self.ajouter_station() if not self.stations else self._ouvrir_dossier())
        boite.addWidget(self.btn_probleme, 0, Qt.AlignmentFlag.AlignLeft)
        fiche.addWidget(self.probleme)

        self.chiffres = QtWidgets.QWidget()
        ligne = QtWidgets.QHBoxLayout(self.chiffres)
        ligne.setContentsMargins(0, 0, 0, 0)
        ligne.setSpacing(12)
        self.c_remontees, self.c_altitudes, self.c_etendue = (composants.Chiffre(i) for i in ("remontee", "relief", "carte"))
        for c in (self.c_remontees, self.c_altitudes, self.c_etendue):
            ligne.addWidget(c, 1)
        fiche.addWidget(self.chiffres)
        fiche.addWidget(self._construire_carte_decor())

        self.btn_details = QtWidgets.QPushButton()
        self.btn_details.setObjectName("discret")
        self.btn_details.setCheckable(True)
        self.btn_details.toggled.connect(self._replier_details)
        fiche.addWidget(self.btn_details, 0, Qt.AlignmentFlag.AlignLeft)
        self.details = QtWidgets.QLabel()
        self.details.setWordWrap(True)
        self.details.setTextFormat(Qt.TextFormat.RichText)
        self.details.setTextInteractionFlags(Qt.TextInteractionFlag.TextSelectableByMouse)
        self.details.setContentsMargins(10, 0, 10, 0)
        self.details.hide()
        fiche.addWidget(self.details)
        fiche.addStretch(1)
        return self.defile

    def _construire_carte_decor(self):
        self.carte_decor = QtWidgets.QFrame()
        self.carte_decor.setObjectName("carte")
        boite = QtWidgets.QVBoxLayout(self.carte_decor)
        boite.setContentsMargins(16, 13, 16, 14)
        boite.setSpacing(10)
        ligne = QtWidgets.QHBoxLayout()
        ligne.setSpacing(12)
        self.dessin_decor = QtWidgets.QLabel()
        ligne.addWidget(self.dessin_decor, 0, Qt.AlignmentFlag.AlignTop)
        textes = QtWidgets.QVBoxLayout()
        textes.setSpacing(3)
        self.titre_decor = QtWidgets.QLabel()
        self.titre_decor.setObjectName("titre_carte")
        self.etat_decor = QtWidgets.QLabel()
        self.etat_decor.setWordWrap(True)
        self.role_decor = QtWidgets.QLabel()
        self.role_decor.setObjectName("secondaire")
        self.role_decor.setWordWrap(True)
        for w in (self.titre_decor, self.role_decor, self.etat_decor):
            textes.addWidget(w)
        ligne.addLayout(textes, 1)
        boutons = QtWidgets.QVBoxLayout()
        boutons.setSpacing(4)
        self.btn_decor = QtWidgets.QPushButton()
        self.btn_decor.setMinimumWidth(190)
        self.btn_decor.clicked.connect(self._action_decor)
        self.btn_abandon = QtWidgets.QPushButton()
        self.btn_abandon.setObjectName("discret")
        self.btn_abandon.clicked.connect(self._abandonner_decor)
        boutons.addWidget(self.btn_decor)
        boutons.addWidget(self.btn_abandon)
        boutons.addStretch(1)
        ligne.addLayout(boutons)
        boite.addLayout(ligne)
        self.barre_decor = self._barre()
        boite.addWidget(self.barre_decor)
        return self.carte_decor

    def _construire_menus(self):
        barre = self.barre_menus
        for m in barre.findChildren(QtWidgets.QMenu, options=Qt.FindChildOption.FindDirectChildrenOnly):
            m.deleteLater()                                    # (sinon ses raccourcis resteraient en double)
        barre.clear()

        def entree(menu, cle, action, touche=""):
            a = menu.addAction(tr(cle), action)
            if touche:
                a.setShortcut(QtGui.QKeySequence(touche))
            return a

        jouer = barre.addMenu(tr("menu.jouer"))
        self.act_lancer = entree(jouer, "menu.lancer", self.lancer, "Ctrl+Return")
        jouer.addSeparator()
        entree(jouer, "menu.quitter", self.close, "Ctrl+Q")

        mes = barre.addMenu(tr("menu.stations"))
        entree(mes, "menu.rechercher", lambda: (self.recherche.setFocus(), self.recherche.selectAll()), "Ctrl+F")
        self.act_favori = entree(mes, "menu.favori", self.basculer_favori, "Ctrl+D")
        mes.addSeparator()
        self.act_tous = entree(mes, "menu.tous", self._action_tous)
        mes.addSeparator()
        entree(mes, "menu.ajouter", self.ajouter_station, "Ctrl+O")
        entree(mes, "menu.dossier", self._ouvrir_dossier)
        entree(mes, "menu.actualiser", self._tout_actualiser, "F5")

        regler = barre.addMenu(tr("menu.reglages"))
        self._menu_a_choix(regler, "menu.langue", ("auto", *LANGUES), "langue", self._changer_langue)
        self._menu_a_choix(regler, "menu.apparence", style.CHOIX, "apparence", self.changer_apparence)
        regler.addSeparator()
        self.act_autoreport = regler.addAction(tr("menu.rapports"))
        self.act_autoreport.setCheckable(True)
        try:
            import reporting
            self.act_autoreport.setChecked(reporting.consentement() is True)
        except Exception:
            self.act_autoreport.setEnabled(False)
        self.act_autoreport.toggled.connect(self._basculer_rapports)
        entree(regler, "menu.ordinateur", self._mon_ordinateur)
        # paquets non signés : jamais dans le lanceur publié, seulement depuis les sources avec CIMES_DEV=1
        # (audit du 14/12/2026, I8)
        if _DEV_PERMIS:
            regler.addSeparator()
            self.act_dev = regler.addMenu(tr("menu.developpeurs")).addAction(tr("menu.developpement"))
            self.act_dev.setCheckable(True)
            self.act_dev.setChecked(self.developpement)
            self.act_dev.toggled.connect(self._basculer_developpement)

        aide = barre.addMenu(tr("menu.aide"))
        entree(aide, "menu.manuel", self._ouvrir_manuel, "F1")
        entree(aide, "menu.signaler", self._signaler_probleme)
        aide.addSeparator()
        entree(aide, "menu.maj", lambda: self._check_update(manual=True))
        entree(aide, "menu.a_propos", self._a_propos)

    def _menu_a_choix(self, menu, cle: str, codes, reglage: str, action):
        sous = menu.addMenu(tr(cle))
        groupe = QtGui.QActionGroup(sous)
        choix = self.reglages.value(reglage, "auto")
        for code in codes:
            a = sous.addAction(tr(f"{cle}.{code}"))
            a.setCheckable(True)
            a.setChecked(choix == code)
            a.triggered.connect(lambda _=False, c=code: action(c))
            groupe.addAction(a)

    def _traduire(self):
        self.sous_titre.setText(tr("app.sous_titre"))
        self.recherche.setPlaceholderText(tr("liste.rechercher"))
        self.recherche.setAccessibleName(tr("liste.rechercher"))
        self.liste.setAccessibleName(tr("stations.titre"))
        self.titre_tous.setText(tr("tous.titre"))
        self.titre_decor.setText(tr("decor.titre"))
        self.role_decor.setText(tr("decor.role"))
        self.btn_abandon.setText(tr("decor.abandonner"))
        self.btn_details.setText(tr("detail.titre"))
        self.version.setText(tr("app.version", version=__version__))
        for code, puce in self._puces.items():
            self._nommer_puce(code, puce)
        if self._maj_info is not None:
            self._montrer_maj()
        self.bandeau_incident.hide()
        self._rhabiller()

    def _traduire_qt(self):
        """Textes de Qt lui-même (boîte de choix d'un fichier, menus des champs de saisie)."""
        app = QtWidgets.QApplication.instance()
        app.removeTranslator(self._traducteur_qt)
        dossier = QtCore.QLibraryInfo.path(QtCore.QLibraryInfo.LibraryPath.TranslationsPath)
        if langue() != "en" and self._traducteur_qt.load(f"qtbase_{langue()}", dossier):
            app.installTranslator(self._traducteur_qt)

    def _rhabiller(self):
        """Redessine tout ce qui porte une couleur du thème."""
        c = style.C
        self._loupe.setIcon(icones.icone("recherche", c["second"]))
        self.btn_lancer.setIcon(icones.icone("jouer", c["sur_action"], c["eteint"], 24))
        self.dessin_decor.setPixmap(icones.image("decor", 26, c["action"]))
        self.btn_abandon.setIcon(icones.icone("corbeille", c["second"], c["eteint"]))
        for b in (self.bandeau_maj, self.bandeau_incident):
            b.rhabiller()
        if FAVORIS in self._puces:
            self._puces[FAVORIS].setIcon(icones.icone("etoile", c["ocre"], plein=True, cote=16))
        self._replier_details(self.btn_details.isChecked())
        self._remplir_liste()

    def eventFilter(self, objet, ev):
        if objet is self.recherche and ev.type() == QtCore.QEvent.Type.KeyPress:
            if ev.key() == Qt.Key.Key_Down:
                self._premier_resultat()
                return True
            if ev.key() == Qt.Key.Key_Escape and self.recherche.text():
                self.recherche.clear()
                return True
        return super().eventFilter(objet, ev)

    def resizeEvent(self, ev):
        super().resizeEvent(ev)
        self.image.ajuster(self.width() - 368 - 64, self.height())

    # ------------------------------------------------------------------ réglages
    @property
    def developpement(self) -> bool:
        return _DEV_PERMIS and self.reglages.value("developpement", "false") == "true"

    def _basculer_developpement(self, coche: bool):
        self.reglages.setValue("developpement", "true" if coche else "false")
        self._tout_verifier()

    def _changer_langue(self, code: str):
        self.reglages.setValue("langue", code)
        definir_langue(None if code == "auto" else code)
        self._traduire_qt()
        self._construire_menus()
        self._traduire()

    def changer_apparence(self, code: str):
        """« auto » (comme le système), « clair » ou « sombre » : tout de suite, sans redémarrer."""
        self.reglages.setValue("apparence", code)
        self._pose_theme = True
        try:
            style.appliquer(QtWidgets.QApplication.instance(), code)
        finally:
            self._pose_theme = False
        self._rhabiller()

    def _theme_du_systeme(self, *_):
        app = QtWidgets.QApplication.instance()
        if (not self._pose_theme and not getattr(self, "_fermee", False) and self.reglages.value("apparence", "auto") == "auto"
                and style.du_systeme(app) != style.theme()):
            self.changer_apparence("auto")

    # ------------------------------------------------------------------ stations
    def dossiers(self) -> list[Path]:
        """Dossier de l'utilisateur d'abord, puis stations livrées avec l'application."""
        return [self.dossier_stations, RACINE / "stations"]

    def _tout_verifier(self):
        self._verdicts = {}
        self.actualiser()

    @staticmethod
    def _trace(chemin: Path, dev: bool) -> tuple | None:
        try:
            st = chemin.stat()
            return st.st_size, st.st_mtime_ns, dev
        except OSError:
            return None

    def actualiser(self):
        """Relit les dossiers et vérifie, sur un fil de travail, les paquets pas encore vérifiés depuis l'ouverture (ou
        changés depuis). La station choisie passe la première : c'est elle qu'on va lancer."""
        self._passe += 1
        passe, dev = self._passe, self.developpement
        chemins = coeur.lister(self.dossiers())
        # (la station d'essai des bancs n'est pas proposée au joueur dès qu'il a une vraie station)
        if not dev and any(p.name != STATION_ESSAI for p in chemins):
            chemins = [p for p in chemins if p.name != STATION_ESSAI]
        connues = coeur.lire_connues(self.donnees)
        self.stations, a_verifier = {}, []
        for p in chemins:
            trace, garde = self._trace(p, dev), self._verdicts.get(p)
            if garde is not None and trace is not None and garde[0] == trace:
                self.stations[p.name] = garde[1]
            else:
                self.stations[p.name] = coeur.en_attente(p, connues)
                a_verifier.append(p)
        self._remplir_liste()                         # (choisit une station s'il n'y en avait pas encore)
        a_verifier.sort(key=lambda p: p.name != self._choisi)

        def travail():
            for p in a_verifier:
                if getattr(self, "_fermee", False) or passe != self._passe:
                    return
                self._emettre(self._verifiee, passe, coeur.verifier(p, developpement=dev))

        if a_verifier:
            self._fil(travail, "cimes-verification")

    def _recevoir_station(self, passe: int, station: coeur.Station):
        if passe != self._passe:
            return                                    # résultat d'une passe périmée
        self.stations[station.chemin.name] = station
        self._verdicts[station.chemin] = (self._trace(station.chemin, self.developpement), station)
        if all(s.code != "verification" for s in self.stations.values()):
            coeur.ecrire_connues(self.donnees, self.stations.values())
        self._remplir_liste()

    def _nom_station(self, ident: str) -> str:
        """Nom affiché d'une station d'après son identifiant."""
        return next((s.nom_affiche(langue()) for s in self.stations.values() if s.identifiant == ident and s.nom),
                    massifs.nom_provisoire(ident))

    def _fiches(self) -> list[tuple]:
        """[(fichier, identifiant, nom, Lieu, Station ou None)] de tout ce que la liste peut montrer, rangé."""
        fiches = []
        for nom, s in self.stations.items():
            ident = s.identifiant or Path(nom).stem
            affiche = s.nom_affiche(langue()) if s.nom else (
                massifs.nom_provisoire(ident) if s.code == "verification" else massifs.nom_de_fichier(ident, Path(nom).stem))
            fiches.append((nom, ident, affiche, massifs.situer(ident, s.pays, s.origine), s))
        for nom in self._arrivees:
            if nom not in self.stations:
                ident = Path(nom).stem
                fiches.append((nom, ident, massifs.nom_provisoire(ident), massifs.situer(ident), None))
        return sorted(fiches, key=lambda f: (*f[3].cle_tri(), massifs.simplifier(f[2])))

    @staticmethod
    def _noms_pays(lieu: massifs.Lieu) -> str:
        noms = [tr("pays." + p) if p in massifs.PAYS else p for p in lieu.pays]
        return tr("pays.et", un=noms[0], autre=noms[1]) if len(noms) == 2 else ", ".join(noms)

    def _remplir_liste(self):
        fiches = self._fiches()
        self._mettre_les_puces(fiches)
        noms = [f[0] for f in fiches]
        if self._choisi not in noms:
            # (la station choisie peut arriver plus tard, par le réseau : le réglage n'est pas effacé pour autant)
            self._choisi = noms[0] if noms else self._choisi
        lignes, dernier_pays, dernier_massif = [], None, None
        cherche = self.recherche.text()
        for nom, ident, affiche, lieu, s in fiches:
            if self._filtre == FAVORIS and nom not in self._favoris:
                continue
            if self._filtre not in (TOUTES, FAVORIS) and self._filtre not in lieu.pays:
                continue
            massif, region = tr("massif." + lieu.massif), tr("region." + lieu.region) if lieu.region else ""
            if cherche and not massifs.correspond(cherche, affiche, *(s.nom.values() if s else ()), massif, region,
                                                  self._noms_pays(lieu), massifs.LIEUX.get(ident, "")):
                continue
            # (un filtre par pays montre aussi les domaines à cheval : le titre de pays dirait alors le contraire)
            if self._filtre in (TOUTES, FAVORIS) and lieu.principal != dernier_pays:
                dernier_pays, dernier_massif = lieu.principal, None
                titre = tr("pays." + lieu.principal) if lieu.principal in massifs.PAYS else lieu.principal or tr("pays.autre")
                lignes.append(composants.Titre(titre, pays=True))
            if (lieu.principal, lieu.massif) != dernier_massif:
                dernier_massif = (lieu.principal, lieu.massif)
                lignes.append(composants.Titre(massif, region))
            lignes.append(self._ligne(nom, ident, affiche, lieu, s))
        if fiches and not lignes:
            lignes.append(composants.Titre(tr("liste.pas_de_favori" if self._filtre == FAVORIS and not cherche else "liste.rien")))
        self.liste.remplir(lignes, self._choisi)
        self._afficher_fiche()

    def _ligne(self, nom, ident, affiche, lieu, s) -> tuple:
        etat, avance = self._etat_de(nom, ident, s)
        if s is None or (nom in self._arrivees and not s.ok):
            sous = tr("station.arrive")
        elif s.code == "verification" and not s.lignes:
            sous = tr("stations.verification")
        elif not s.ok and s.code != "verification":
            sous = tr("station.refusee")
        else:
            sous = tr("station.resume", lignes=composants.nombre(s.lignes, langue()))
            if len(lieu.pays) > 1:
                sous += " · " + self._noms_pays(lieu)
        dit = tr("liste.etat." + etat) if etat else ""
        bulle = "\n".join(t for t in (affiche, sous, dit) if t)
        favori = nom in self._favoris
        lu = ", ".join(t for t in (affiche, sous, tr("liste.favori") if favori else "", dit) if t)
        ligne = composants.Ligne(ident, affiche, sous, etat, avance, favori, etat == "refus", self.donnees)
        return nom, ligne, bulle, lu

    def _etat_de(self, nom: str, ident: str, s) -> tuple[str, str]:
        """(état, pourcentage) à montrer à droite d'une station dans la liste."""
        def part(fait, total):
            return f"{int(100 * fait / max(total, 1))} %"
        if nom in self._arrivees:
            fait, total = self._arrivees[nom]
            return "attente", part(fait, total)
        if s is None or (not s.ok and s.code != "verification"):
            return "refus", ""
        entree = self._catalogue.get(ident)
        if self._decor.get("station") == ident:
            return "cours", part(self._decor.get("fait", 0), self._decor.get("total", 0))
        if packs.installe(self.donnees, ident):
            return ("maj" if entree is not None and not packs.a_jour(self.donnees, ident, entree) else "installe"), ""
        if entree is None:
            return "", ""
        recu = packs.deja_recu(self.donnees, ident, entree)
        return ("pause", part(recu, entree["taille"])) if recu > 0 else ("propose", "")

    def _rafraichir_etats(self):
        """Met à jour les lignes dont l'état a changé, sans refaire la liste (elle ne bouge pas sous la souris)."""
        for nom, ident, affiche, lieu, s in self._fiches():
            item = self.liste.item_de(nom)
            if item is None:
                continue
            _, ligne, bulle, lu = self._ligne(nom, ident, affiche, lieu, s)
            if item.data(composants.ROLE_LIGNE) != ligne:
                item.setData(composants.ROLE_LIGNE, ligne)
                item.setToolTip(bulle)
                item.setData(Qt.ItemDataRole.AccessibleTextRole, lu)

    # --- filtres
    def _mettre_les_puces(self, fiches):
        presents = {p for f in fiches for p in f[3].pays}
        codes = [TOUTES, *(p for p in massifs.PAYS if p in presents), *sorted(presents - set(massifs.PAYS)), FAVORIS]
        if len(presents) < 2 and not self._favoris:
            codes = []                                         # (rien à filtrer)
        if self._filtre not in codes:
            self._filtre = TOUTES
        if codes != list(self._puces):
            for b in self._puces.values():
                self._groupe_puces.removeButton(b)
                b.hide()
                b.deleteLater()
            self._puces = {}
            for i, code in enumerate(codes):
                b = QtWidgets.QPushButton()
                b.setObjectName("puce")
                b.setCheckable(True)
                b.clicked.connect(lambda _=False, c=code: self.filtrer(c))
                self._nommer_puce(code, b)
                self._groupe_puces.addButton(b)
                self._ligne_puces.insertWidget(i, b)
                self._puces[code] = b
            if FAVORIS in self._puces:
                self._puces[FAVORIS].setIcon(icones.icone("etoile", style.C["ocre"], plein=True, cote=16))
        for code, b in self._puces.items():
            b.setChecked(code == self._filtre)

    @staticmethod
    def _nommer_puce(code: str, puce) -> None:
        if code == FAVORIS:
            puce.setToolTip(tr("liste.favoris"))
            puce.setAccessibleName(tr("liste.favoris"))
        else:
            puce.setText(tr("liste.toutes") if code == TOUTES else tr("pays." + code) if code in massifs.PAYS else code)

    def filtrer(self, code: str):
        """« » (toutes), un code de pays ou « favoris »."""
        self._filtre = code
        self._remplir_liste()

    def basculer_favori(self):
        if not self._choisi:
            return
        self._favoris ^= {self._choisi}
        self.reglages.setValue("stations/favoris", "|".join(sorted(self._favoris)))
        self._remplir_liste()

    # --- choix
    def _premier_resultat(self):
        noms = self.liste.noms()
        if noms:
            self.choisir(self._choisi if self._choisi in noms else noms[0])
            self.liste.setFocus()

    def choisir(self, nom: str):
        """Choisit une station par le nom de son fichier."""
        item = self.liste.item_de(nom)
        if item is not None:
            self.liste.setCurrentItem(item)
            self.liste.scrollToItem(item)

    def _choix_dans_la_liste(self, item):
        nom = item.data(composants.ROLE_NOM) if item is not None else None
        if nom and nom != self._choisi:
            self._choisi = nom
            self.reglages.setValue("stations/choisie", nom)
            self.defile.verticalScrollBar().setValue(0)
            self._afficher_fiche()

    def station_choisie(self) -> coeur.Station | None:
        return self.stations.get(self._choisi)

    # ------------------------------------------------------------------ fiche de la station choisie
    def _afficher_fiche(self):
        s = self.station_choisie()
        arrive = s is None and self._choisi in self._arrivees
        ok, attend = bool(s and s.ok), bool(s and s.code == "verification")
        ident = (s.identifiant if s else "") or Path(self._choisi).stem
        vide = s is None and not arrive
        self._afficher_decor()
        # --- le gros bouton
        self.btn_lancer.setEnabled(ok and self._moteur is None)
        self.act_lancer.setEnabled(ok and self._moteur is None)
        self.btn_lancer.setText(tr("bouton.en_partie" if self._moteur is not None else "bouton.verification" if attend
                                   else "bouton.arrive" if arrive else "bouton.lancer"))
        self.btn_favori.setVisible(not vide)
        favori = self._choisi in self._favoris
        self.btn_favori.setIcon(icones.icone("etoile", style.C["ocre" if favori else "second"], plein=favori, cote=24))
        aide = tr("favori.retirer" if favori else "favori.ajouter")
        self.btn_favori.setToolTip(aide)
        self.btn_favori.setAccessibleName(aide)
        self.act_favori.setText(tr("menu.favori_retirer" if favori else "menu.favori"))
        self.act_favori.setEnabled(not vide)
        # --- qui, où, dans quel état
        self.image.montrer("" if vide else ident)
        self.chiffres.setVisible(ok)
        self.carte_decor.setVisible(ok)
        self.btn_details.setVisible(ok)
        self.details.setVisible(ok and self.btn_details.isChecked())
        self.probleme.setVisible((vide and not self._arrivees) or bool(s and not ok and not attend))
        self._habiller(self.probleme, "carte" if vide else "probleme")
        if vide:
            self.fil_lieu.setText("")
            self.nom.setText(tr("vide.titre"))
            self._dire_etat("secondaire", tr("stations.aucune"))
            self.texte_probleme.setText(tr("vide.que_faire"))
            self.btn_probleme.setText(tr("vide.ajouter"))
            return
        lieu = massifs.situer(ident, s.pays if s else "", s.origine if s else None)
        refuse = not arrive and not ok and not attend
        morceaux = [self._noms_pays(lieu), tr("region." + lieu.region) if lieu.region else "",
                    tr("massif." + lieu.massif) if lieu.massif != massifs.AUTRE else ""]
        self.fil_lieu.setText("" if refuse else "  ›  ".join(m for m in morceaux if m))
        self.nom.setText(s.nom_affiche(langue()) if s and s.nom else massifs.nom_de_fichier(ident, ident) if refuse
                         else massifs.nom_provisoire(ident))
        if arrive:
            fait, total = self._arrivees[self._choisi]
            self._dire_etat("secondaire", tr("station.arrive_detail", pourcent=int(100 * fait / max(total, 1)), taille=f"{total / 1e6:.0f}"))
        elif attend:
            self._dire_etat("secondaire", tr("stations.verification_detail"))
        elif refuse:
            self._dire_etat("refus", tr("station.refusee_detail"))
            self.texte_probleme.setText(tr("erreur." + s.code) + "\n\n" + tr("detail.fichier", chemin=str(s.chemin)))
            self.btn_probleme.setText(tr("vide.dossier"))
        else:
            if self._moteur is not None and self._jouee == ident:
                self._dire_etat("verifie", tr("station.en_partie"))
            else:
                self._dire_etat("verifie" if s.signe else "attention", tr("station.prete") if s.signe else tr("detail.non_signe"))
            self._chiffrer(s)
            self.details.setText(self._tableau(s))

    def _dire_etat(self, nom_style: str, texte: str):
        self.etat.setText(texte)
        self._habiller(self.etat, nom_style)

    @staticmethod
    def _habiller(widget, nom_style: str):
        """Change le style d'un élément déjà affiché."""
        if widget.objectName() != nom_style:
            widget.setObjectName(nom_style)
            widget.style().unpolish(widget)
            widget.style().polish(widget)

    def _chiffrer(self, s: coeur.Station):
        """Chiffres clés, tous lus dans le paquet vérifié."""
        self.c_remontees.poser(composants.nombre(s.lignes, langue()), tr("detail.lignes"))
        r = s.relief
        for c in (self.c_altitudes, self.c_etendue):
            c.setVisible(bool(r))
        if not r:
            return
        self.c_altitudes.poser(tr("chiffre.altitudes", mini=composants.nombre(int(r["altitude_min"] + 0.5), langue()),
                                  maxi=composants.nombre(int(r["altitude_max"] + 0.5), langue())), tr("chiffre.altitudes.legende"))
        self.c_etendue.poser(tr("chiffre.etendue", l=round((r["nx"] - 1) * r["pas"] / 1000), h=round((r["nz"] - 1) * r["pas"] / 1000)),
                             tr("chiffre.etendue.legende"))

    def _replier_details(self, ouvert: bool):
        self.btn_details.setIcon(icones.icone("chevron_bas" if ouvert else "chevron_droit", style.C["second"]))
        s = self.station_choisie()
        self.details.setVisible(ouvert and bool(s and s.ok))
        if ouvert and self.isVisible():
            QtCore.QTimer.singleShot(0, lambda: self.defile.ensureWidgetVisible(self.details, 0, 0))

    def _tableau(self, s: coeur.Station) -> str:
        second = style.C["second"]
        lignes = [
            (tr("detail.signature"), tr("detail.signe") if s.signe else tr("detail.non_signe")),
            (tr("detail.version"), s.version),
            (tr("detail.pylones"), composants.nombre(s.pylones, langue())),
            (tr("detail.vehicules"), composants.nombre(s.vehicules, langue())),
        ]
        if s.relief:
            lignes.append((tr("detail.relief"), tr("detail.relief.valeur", nx=s.relief["nx"], nz=s.relief["nz"], pas=f"{s.relief['pas']:g}")))
        lignes.append((tr("detail.taille"), tr("unite.mo", n=f"{s.taille / 1e6:.0f}")))
        if s.refusees:
            lignes.append((tr("detail.refusees"), str(len(s.refusees))))
        if s.credits:
            lignes.append((tr("detail.sources"), "\n".join(f"{c.get('source', '')} — {c.get('licence', '')}" for c in s.credits)))
        return "<table cellspacing='0'>" + "".join(
            f"<tr><td style='color:{second};padding:3px 18px 3px 0;white-space:nowrap'>{_html(k)}</td>"
            f"<td style='padding:3px 0'>{_html(v)}</td></tr>" for k, v in lignes) + "</table>"

    # ------------------------------------------------------------------ mon ordinateur
    def _recevoir_machine(self, profil: dict):
        self._profil = profil or {}

    def texte_machine(self) -> str:
        """L'ordinateur en clair : ce que Cimes en fera, puis le relevé exact."""
        if not self._profil:
            return tr("machine.inconnue")
        h, r = self._profil["hote"], self._profil["reglage"]
        memoire = (tr("machine.memoire", n=round(h["memoire_mio"] / 1024)) if h.get("memoire_mio")
                   else tr("machine.memoire.inconnue"))
        return (tr(f"machine.classe.{r['classe']}") + "\n\n"
                + tr("machine.resume", systeme=f"{h['systeme']} {h['architecture']}", fils=h["fils_disponibles"], memoire=memoire,
                     niveau=h["niveau"], calcul=r["fils_calcul"]))

    def _mon_ordinateur(self):
        dialogues.informer(self, tr("machine.titre"), self.texte_machine(), "ordinateur")

    # ------------------------------------------------------------------ actions
    def ajouter_station(self):
        chemin, _ = QtWidgets.QFileDialog.getOpenFileName(self, tr("ajouter.titre"), str(Path.home()), tr("ajouter.filtre"))
        if not chemin:
            return
        self.installer_paquet(Path(chemin))

    def installer_paquet(self, source: Path) -> bool:
        """Vérifie le paquet AVANT de le copier : rien de refusé n'entre dans le dossier."""
        verdict = coeur.verifier(source, developpement=self.developpement)
        if not verdict.ok:
            dialogues.avertir(self, tr("ajouter.refuse"), tr("erreur." + verdict.code))
            return False
        # le nom du fichier installé vient de l'identifiant validé par le cœur, pas du nom reçu
        cible = self.dossier_stations / f"{verdict.identifiant}.cimes"
        provisoire = cible.with_suffix(".partiel")
        try:
            shutil.copyfile(source, provisoire)
            provisoire.replace(cible)
        except OSError as erreur:
            try:
                provisoire.unlink(missing_ok=True)
            except OSError:
                pass
            dialogues.avertir(self, tr("ajouter.refuse"), tr("ajouter.echec"), details=str(erreur))
            return False
        self.statusBar().showMessage(tr("ajouter.fait", nom=verdict.nom_affiche(langue())), 8000)
        self._choisi = cible.name                             # (on vient de l'ajouter : c'est elle qu'on veut voir)
        self.reglages.setValue("stations/choisie", cible.name)
        self.actualiser()
        return True

    def _ouvrir_dossier(self):
        QtGui.QDesktopServices.openUrl(QtCore.QUrl.fromLocalFile(str(self.dossier_stations)))

    # ------------------------------------------------------------------ stations qui arrivent par le réseau
    def charger_catalogue(self):
        """Demande en ligne la liste des décors proposés (appelé par run.py une fois la fenêtre montrée)."""
        self._lire_catalogue()
        # stations remises en ligne : la mise à jour de l'application ne les transporte pas
        self._fil(lambda: self._emettre(self._stations_signal, stations_en_ligne.rafraichir(
            self.dossiers(), self.donnees, lambda: getattr(self, "_fermee", False),
            lambda nom, fait, total: self._emettre(self._arrivee_signal, nom, fait, total))), "cimes-stations")

    def _station_avance(self, nom: str, fait: int, total: int):
        """Une station se télécharge : elle est dans la liste dès le début, avec son avancement."""
        if 0 <= fait < total:
            nouvelle = nom not in self._arrivees
            self._arrivees[nom] = (fait, total)
            if nouvelle:
                self._remplir_liste()
            else:
                self._rafraichir_etats()
                if self._choisi == nom:
                    self._afficher_fiche()
            return
        self._arrivees.pop(nom, None)
        if fait < 0:
            self.statusBar().showMessage(tr("stations.echec", nom=self._nom_station(Path(nom).stem)), 20000)
            self._remplir_liste()
        else:
            self.actualiser()

    def _stations_rafraichies(self, poses: list):
        self._arrivees = {}
        self.actualiser()
        if poses:
            noms = ", ".join(self._nom_station(n.removesuffix(".cimes")) for n in poses)
            self.statusBar().showMessage(tr("stations.mises_a_jour", noms=noms), 20000)

    # ------------------------------------------------------------------ décors haute définition
    @staticmethod
    def _go(octets: int) -> str:
        return ("%.1f" % (octets / 1e9)).replace(".", "," if langue() == "fr" else ".")

    def _lire_catalogue(self):
        self._catalogue_etat = "recherche"
        self._afficher_decor()
        self._fil(lambda: self._emettre(self._catalogue_signal, packs.catalogue_insistant(
            lambda: getattr(self, "_fermee", False))), "cimes-catalogue")

    def _relire_pour_tous(self):
        if self._tous == "oui" and self._catalogue_etat == "injoignable" and not getattr(self, "_fermee", False):
            self._lire_catalogue()

    def _tout_actualiser(self):
        """Menu « Actualiser » : les paquets du disque, et la liste des décors en ligne."""
        self._tout_verifier()
        if self._catalogue_etat != "recherche":
            self._lire_catalogue()

    def _recevoir_catalogue(self, catalogue: dict | None):
        """None : liste illisible — on garde celle qu'on avait, et on le dit au lieu de « pas encore proposé »."""
        self._catalogue_etat = "injoignable" if catalogue is None else "lu"
        if catalogue is not None:
            self._catalogue = catalogue
        elif self._tous == "oui":                             # (hors ligne au démarrage : la file attend le retour)
            QtCore.QTimer.singleShot(ATTENTE_COUPURE, self._relire_pour_tous)
        self._afficher_decor()
        self._maj_decors_auto()

    def _maj_decors_auto(self):
        """Décor déjà posé et remis en ligne : mis à jour sans qu'on le demande (retour d'utilisateur du 11/12/2026 :
        « il faut que la mise à jour auto mette tout à jour »), un à la fois, jamais pendant une partie. Un décor qui a
        échoué n'est pas retenté avant le prochain démarrage. « Télécharger tous les décors » demandé : la file."""
        if self._tous == "oui":
            self._suivant_tous()
            return
        if self._moteur is not None or self._decor or getattr(self, "_fermee", False):
            return
        echecs = getattr(self, "_decor_echecs", set())
        perimes = [i for i in packs.perimes(self.donnees, self._catalogue) if i not in echecs]
        if perimes:
            self.statusBar().showMessage(tr("decor.maj_auto", noms=self._nom_station(perimes[0])), 20000)
            self._demarrer_decor(perimes[0], self._catalogue[perimes[0]], auto=True)

    # --- tous les décors (demande d'utilisateur du 27/12/2026 : « la je dois attendre un par un ») -------------------
    # Une file : un décor à la fois (deux ensemble n'iraient pas plus vite sur la même connexion), les commencés puis les
    # plus petits d'abord. Le souhait est gardé dans les réglages : lanceur fermé, PC éteint, coupure — la file repart.
    def _regler_tous(self, valeur: str):
        self._tous = valeur
        self.reglages.setValue("decors/tous", valeur)
        self.reglages.sync()

    def _action_tous(self):
        if self._tous == "oui":                               # tout mettre en pause : les partiels restent
            self._regler_tous("pause")
            if self._decor:
                self._decor["arret"] = True
                self._decor_echecs = getattr(self, "_decor_echecs", set()) | {self._decor["station"]}
            self._afficher_decor()
            return
        reste = packs.restants(self.donnees, self._catalogue)
        if not reste:
            return
        faut, libre = packs.place_pour(self.donnees, self._catalogue, reste)
        if faut > libre:
            dialogues.avertir(self, tr("decor.place"), tr("tous.place", faut=self._go(faut), libre=self._go(libre)))
            return
        if self._tous != "pause":
            a_recevoir = sum(self._catalogue[i]["taille"] - packs.deja_recu(self.donnees, i, self._catalogue[i]) for i in reste)
            if not dialogues.demander(self, tr("tous.confirmer.titre", nombre=len(reste)), tr("tous.confirmer", taille=self._go(a_recevoir)),
                                      tr("tous.confirmer.oui")):
                return
        self._decor_echecs = set()
        self._regler_tous("oui")
        self._suivant_tous()
        self._afficher_decor()

    def _suivant_tous(self):
        """Lance le décor suivant de la file ; celui de la partie en cours attend la fin de la partie."""
        if self._tous != "oui" or self._decor or getattr(self, "_fermee", False) or not self._catalogue:
            return
        reste = packs.restants(self.donnees, self._catalogue)
        echecs = getattr(self, "_decor_echecs", set())
        jouee = self._jouee if self._moteur is not None else ""
        prets = [i for i in reste if i not in echecs and i != jouee]
        if prets:
            ident = self._premier if self._premier in prets else prets[0]
            self._premier = ""
            self._demarrer_decor(ident, self._catalogue[ident])
        elif not reste:
            self._regler_tous("")
            self.statusBar().showMessage(tr("tous.fini"), 20000)
            self._afficher_decor()
        elif jouee not in reste:                              # (il ne reste que des décors refusés)
            self._regler_tous("pause")
            self.statusBar().showMessage(tr("tous.echecs", nombre=len(reste)), 20000)
            self._afficher_decor()

    def _action_carte_tous(self):
        """Bouton de la carte « Tous les décors » : relire la liste si elle manque, sinon la file."""
        if not self._catalogue:
            self._lire_catalogue()
        else:
            self._action_tous()

    def _afficher_tous(self):
        self.carte_tous.setVisible(bool(self.stations or self._catalogue))
        if not self._catalogue:
            # (la carte est là dès l'ouverture : elle ne pousse pas la liste quand la réponse arrive)
            injoignable = self._catalogue_etat == "injoignable"
            self.etat_tous.setText(tr("tous.injoignable" if injoignable else "tous.recherche" if self._catalogue_etat == "recherche"
                                      else "tous.aucun"))
            self.btn_tous.setVisible(self._catalogue_etat != "lu")
            self.btn_tous.setEnabled(injoignable)
            self.btn_tous.setText(tr("decor.reessayer" if injoignable else "tous.telecharger"))
            self.act_tous.setEnabled(False)
            self.barre_tous.hide()
            return
        reste = packs.restants(self.donnees, self._catalogue)
        total = sum(e["taille"] for e in self._catalogue.values())
        a_recevoir = 0
        for i in reste:
            fait = self._decor["fait"] if self._decor.get("station") == i \
                else packs.deja_recu(self.donnees, i, self._catalogue[i])
            a_recevoir += max(0, self._catalogue[i]["taille"] - fait)
        poses = len(self._catalogue) - len(reste)
        self.btn_tous.setVisible(bool(reste))
        self.btn_tous.setEnabled(True)
        self.act_tous.setEnabled(bool(reste))
        self.barre_tous.setVisible(bool(reste) and self._tous != "")
        self.barre_tous.setValue(int(1000 * (total - a_recevoir) / max(total, 1)))
        if not reste:
            self.etat_tous.setText(tr("tous.installes", nombre=poses))
            return
        texte = tr("tous.etat", poses=poses, nombre=len(self._catalogue), reste=self._go(a_recevoir))
        if self._tous == "oui":
            if self._decor:
                texte += "\n" + tr("tous.en_cours", nom=self._nom_station(self._decor["station"])) + self._temps_restant(a_recevoir)
            elif self._moteur is None:
                texte += "\n" + tr("tous.attente")
        self.btn_tous.setText(tr({"oui": "tous.pause", "pause": "tous.reprendre"}.get(self._tous, "tous.telecharger")))
        self.act_tous.setText(tr({"oui": "menu.tous_pause", "pause": "menu.tous_reprendre"}.get(self._tous, "menu.tous")))
        self.etat_tous.setText(texte)

    def _temps_restant(self, octets: int) -> str:
        """« Encore 1 h 20 environ pour tout. » d'après le débit de la dernière minute ; vide tant qu'il n'est pas connu."""
        if self._decor.get("phase", "telechargement") != "telechargement":
            return ""
        t, ident, fait = time.monotonic(), self._decor["station"], self._decor["fait"]
        self._debits = [d for d in self._debits if d[1] == ident and t - d[0] <= 60.0] + [(t, ident, fait)]
        t0, _, fait0 = self._debits[0]
        if t - t0 < 5.0 or fait <= fait0:
            return ""
        minutes = max(1, round(octets * (t - t0) / (fait - fait0) / 60.0))
        duree = f"{minutes} min" if minutes < 60 else f"{minutes // 60} h {minutes % 60:02d}"
        return tr("tous.temps", duree=duree)

    def _afficher_decor(self):
        """État du décor haute définition de la station choisie : absent, proposé, en cours, en pause, installé."""
        self._afficher_tous()
        self._rafraichir_etats()
        s = self.station_choisie()
        ident = s.identifiant if s is not None and s.ok else ""
        en_cours = self._decor.get("station", "")
        self.barre_decor.setVisible(bool(en_cours) and en_cours == ident)
        self.btn_abandon.hide()
        self.role_decor.show()
        if not ident:
            self.etat_decor.setText("")
            self.btn_decor.hide()
            return
        self.btn_decor.show()
        self.btn_decor.setEnabled(True)
        icone = "telecharger"
        if en_cours == ident:
            d = self._decor
            phase = d.get("phase", "telechargement")
            if phase == "telechargement":
                total = max(int(d.get("total", 0)), 1)
                self.barre_decor.setRange(0, 1000)
                self.barre_decor.setValue(int(1000 * d.get("fait", 0) / total))
                self.etat_decor.setText(tr("decor.telechargement", pourcent=int(100 * d.get("fait", 0) / total),
                                           fait=self._go(d.get("fait", 0)), total=self._go(total)))
            else:
                self.barre_decor.setRange(0, 0)
                self.etat_decor.setText(tr("decor.verification" if phase == "verification" else "decor.pose"))
            self.btn_decor.setText(tr("decor.annuler"))
            self.btn_decor.setEnabled(phase == "telechargement")
            icone = "pause"
        elif ident in self._catalogue and not packs.a_jour(self.donnees, ident, self._catalogue[ident]):
            if not self._montrer_reprise(ident):
                self.etat_decor.setText(tr("decor.perime", taille=self._go(self._catalogue[ident]["taille"])))
                self.btn_decor.setText(tr("decor.mettre_a_jour"))
                icone = "maj"
            self.btn_decor.setEnabled(self._moteur is None)
        elif packs.installe(self.donnees, ident):
            self.role_decor.hide()
            self.etat_decor.setText(tr("decor.installe", taille=self._go(packs.taille_installee(self.donnees, ident))))
            self.btn_decor.setText(tr("decor.supprimer"))
            self.btn_decor.setEnabled(self._moteur is None)
            icone = "corbeille"
        elif ident in self._catalogue:
            if not self._montrer_reprise(ident):
                self.etat_decor.setText(tr("decor.propose", taille=self._go(self._catalogue[ident]["taille"])))
                self.btn_decor.setText(tr("decor.telecharger"))
            self.btn_decor.setEnabled(not en_cours or self._tous == "oui")
            if self._tous == "oui":
                self.btn_decor.setText(tr("tous.premier"))
        elif self._catalogue_etat == "injoignable":
            self.etat_decor.setText(tr("decor.injoignable"))
            self.btn_decor.setText(tr("decor.reessayer"))
            icone = "maj"
        else:
            self.etat_decor.setText(tr("decor.recherche" if self._catalogue_etat == "recherche" else "decor.aucun"))
            self.btn_decor.hide()
        if self._icone_decor != (icone, style.theme()):
            self._icone_decor = (icone, style.theme())
            self.btn_decor.setIcon(icones.icone(icone, style.C["texte"], style.C["eteint"]))

    def _montrer_reprise(self, ident: str) -> bool:
        """Décor commencé puis interrompu (pause, coupure, lanceur fermé) : ce qui est déjà reçu, et « Reprendre »."""
        entree = self._catalogue[ident]
        recu = packs.deja_recu(self.donnees, ident, entree)
        if recu <= 0:
            return False
        self.etat_decor.setText(tr("decor.commence", pourcent=int(100 * recu / entree["taille"]), fait=self._go(recu),
                                   total=self._go(entree["taille"])))
        self.btn_decor.setText(tr("decor.reprendre"))
        self.barre_decor.setRange(0, 1000)
        self.barre_decor.setValue(int(1000 * recu / entree["taille"]))
        self.barre_decor.show()
        self.btn_abandon.setVisible(self._tous != "oui" and not self._decor)
        return True

    def _abandonner_decor(self):
        """Efface ce qui est déjà reçu d'un décor en pause (un décor posé, lui, reste)."""
        s = self.station_choisie()
        if s is None or not s.ok or self._decor.get("station") == s.identifiant:
            return
        ident = s.identifiant
        recu = packs.deja_recu(self.donnees, ident, self._catalogue[ident]) if ident in self._catalogue else 0
        if dialogues.demander(self, tr("decor.abandon.titre"), tr("decor.abandon.texte", nom=s.nom_affiche(langue()), taille=self._go(recu)),
                              tr("decor.abandon.oui"), efface=True):
            try:
                packs.abandonner(self.donnees, ident)
            except OSError:
                dialogues.avertir(self, tr("decor.probleme"), tr("decor.erreur.occupe"))
        self._afficher_decor()

    def _action_decor(self):
        s = self.station_choisie()
        if s is None or not s.ok:
            return
        ident = s.identifiant
        if self._decor.get("station") == ident:
            if self._tous == "oui":
                self._action_tous()                           # (sinon la file repartirait aussitôt)
                return
            self._decor["arret"] = True                       # annuler : le fichier partiel reste pour la reprise
            self._decor_echecs = getattr(self, "_decor_echecs", set()) | {ident}   # (pas relancé tout seul aussitôt)
            return
        entree = self._catalogue.get(ident)
        perime = entree is not None and not packs.a_jour(self.donnees, ident, entree)
        if packs.installe(self.donnees, ident) and not perime:
            texte = tr("decor.confirmer_suppression", taille=self._go(packs.taille_installee(self.donnees, ident)))
            if self._tous:
                texte += "\n\n" + tr("decor.suppression_file")
            if dialogues.demander(self, tr("decor.supprimer.titre", nom=s.nom_affiche(langue())), texte, tr("decor.supprimer.oui"),
                                  efface=True):
                packs.supprimer(self.donnees, ident)
                if self._tous:                                # (la file le retéléchargerait)
                    self._regler_tous("")
                    if self._decor:
                        self._decor["arret"] = True
            self._afficher_decor()
            return
        if entree is None and self._catalogue_etat == "injoignable":
            self._lire_catalogue()
            return
        if entree is None:
            return
        if self._tous == "oui":                               # passe devant ; celui en cours reprendra ensuite
            self._premier = ident
            if self._decor:
                self._decor["arret"] = True
            else:
                self._suivant_tous()
            return
        if self._decor:
            return
        self._demarrer_decor(ident, entree)

    def _demarrer_decor(self, ident: str, entree: dict, auto: bool = False):
        etat = {"station": ident, "fait": packs.deja_recu(self.donnees, ident, entree), "total": entree["taille"], "phase": "telechargement", "arret": False,
                "auto": auto}
        self._decor = etat

        def progres(fait, total, phase):
            etat["fait"], etat["total"], etat["phase"] = fait, total, phase

        def travail():
            code = ""
            try:
                packs.installer(self.donnees, ident, entree, progres, lambda: etat["arret"] or getattr(self, "_fermee", False),
                                relire=packs.catalogue)
            except packs.Arret:
                code = "arret"
            except OSError as e:
                code = str(e) if str(e) in ("place", "occupe", "pose") else "reseau"
            except ValueError as e:
                code = "archive" if str(e) == "archive" else "empreinte"
            except Exception:                                 # noqa: BLE001 — une panne ne doit jamais fermer le lanceur
                code = "reseau"
            self._emettre(self._decor_fini, ident, code)

        self._minuteur_decor.start()
        self._fil(travail, "cimes-decor")
        self._afficher_decor()

    def _decor_termine(self, ident: str, code: str):
        auto = bool(self._decor.get("auto"))
        self._minuteur_decor.stop()
        self._decor = {}
        self._afficher_decor()
        if self._tous == "oui":
            if code in ("place", "occupe"):                   # (insister ne servirait à rien)
                self._regler_tous("pause")
                self._afficher_decor()
                dialogues.avertir(self, tr("decor.probleme"), tr("decor.erreur." + code))
            elif code == "reseau":
                self.statusBar().showMessage(tr("tous.coupure"), ATTENTE_COUPURE)
                QtCore.QTimer.singleShot(ATTENTE_COUPURE, self._maj_decors_auto)
            else:
                if code and code != "arret":
                    self._decor_echecs = getattr(self, "_decor_echecs", set()) | {ident}
                    self.statusBar().showMessage(tr("decor.erreur." + code), 20000)
                QtCore.QTimer.singleShot(0, self._maj_decors_auto)
            return
        if code and code != "arret":
            if auto:
                self._decor_echecs = getattr(self, "_decor_echecs", set()) | {ident}
                self.statusBar().showMessage(tr("decor.erreur." + code), 20000)
            else:
                dialogues.avertir(self, tr("decor.probleme"), tr("decor.erreur." + code))
        elif code == "arret":
            self.statusBar().showMessage(tr("decor.en_pause"), 20000)
        else:
            self.statusBar().showMessage(tr("decor.pret"), 8000)
        if code != "arret" or auto:
            QtCore.QTimer.singleShot(0, self._maj_decors_auto)

    def lancer(self):
        s = self.station_choisie()
        if s is None or not s.ok or self._moteur is not None:
            return
        if self._decor:
            # (un décor qu'on pose pendant que le moteur le lit : fichiers verrouillés sous Windows, décor à moitié neuf)
            meme = self._decor["station"] == s.identifiant    # (le moteur ne lit que le décor de sa station)
            if meme and self._decor.get("phase", "telechargement") != "telechargement":
                self.statusBar().showMessage(tr("decor.pose_en_cours"), 8000)
                return
            if self._decor.get("auto") or (meme and self._tous == "oui"):
                self._decor["arret"] = True          # (le fichier partiel reste : reprise après la partie)
        commande = coeur.commande_moteur(s.chemin, langue(), developpement=self.developpement and not s.signe,
                                         packs=packs.racine_packs(self.donnees))
        if commande is None:
            dialogues.avertir(self, tr("erreur.jeu"), tr("erreur.moteur_absent"))
            return
        self._commande = commande
        self._demarrer_moteur(commande)
        self._jouee = s.identifiant
        self.reglages.setValue("stations/choisie", s.chemin.name)
        self.bandeau_incident.hide()
        self._afficher_fiche()
        self.statusBar().showMessage(tr("etat.moteur_lance", nom=s.nom_affiche(langue())))

    def _demarrer_moteur(self, commande):
        processus = QtCore.QProcess(self)
        # (le jeu qui change la version d'une remontée se ferme avec CODE_RELANCE : on relance la même station)
        environnement = QtCore.QProcessEnvironment.systemEnvironment()
        environnement.insert("CIMES_RELANCE", "1")
        processus.setProcessEnvironment(environnement)
        processus.setProgram(commande[0])
        processus.setArguments(commande[1:])
        # sortie du moteur gardée dans un fichier (le lanceur tourne sans console) : en cas de plantage, la fin
        # du journal — pile des scripts comprise — part avec le rapport (10/12/2026 : on n'avait que le code)
        self._journal_moteur = self._preparer_journal_moteur()
        if self._journal_moteur is not None:
            processus.setProcessChannelMode(QtCore.QProcess.ProcessChannelMode.MergedChannels)
            processus.setStandardOutputFile(str(self._journal_moteur))
        else:
            processus.setProcessChannelMode(QtCore.QProcess.ProcessChannelMode.ForwardedChannels)
        processus.finished.connect(self._moteur_fini)
        processus.errorOccurred.connect(self._moteur_erreur)
        self._moteur = processus
        processus.start()

    def _moteur_fini(self, code: int, etat):
        normal = etat == QtCore.QProcess.ExitStatus.NormalExit and code == 0
        self._moteur = None
        if getattr(self, "_commande", None) and (code == CODE_RELANCE or (
                not normal and "\nCIMES_RELANCE" in "\n" + self._fin_journal_moteur(400))):
            self._demarrer_moteur(self._commande)
            return
        QtCore.QTimer.singleShot(1500, self._maj_decors_auto)
        if etat == QtCore.QProcess.ExitStatus.NormalExit and code == CODE_STATION_SANS_3D:
            # refus voulu du moteur, pas un plantage : on l'explique, sans rapport d'incident
            self.statusBar().showMessage(tr("etat.moteur_fini"), 10000)
            self._afficher_fiche()
            dialogues.informer(self, tr("erreur.jeu"), tr("erreur.station_sans_3d"))
            return
        self.statusBar().showMessage(tr("etat.moteur_fini") if normal else tr("etat.moteur_plante", code=code), 10000)
        if not normal:
            self.bandeau_incident.montrer(tr("incident.texte", code=code), [
                (tr("incident.signaler"), self._signaler_probleme, ""), (tr("dlg.fermer"), self.bandeau_incident.hide, "discret")])
            try:
                import reporting
                reporting.envoyer("moteur", description=f"moteur 3D arrêté, code {code}", version=__version__,
                                  journal=self._fin_journal_moteur())
            except Exception:
                pass
        self._afficher_fiche()

    def _preparer_journal_moteur(self) -> Path | None:
        """moteur.log du dossier de données (le précédent devient moteur.precedent.log)."""
        try:
            j = Path(self.donnees) / "moteur.log"
            if j.exists():
                j.replace(j.with_name("moteur.precedent.log"))
            return j
        except OSError:
            return None

    def _fin_journal_moteur(self, lignes: int = 120) -> str:
        """Les dernières lignes du journal du moteur (pile des scripts en cas de plantage)."""
        j = getattr(self, "_journal_moteur", None)
        try:
            texte = Path(j).read_text(encoding="utf-8", errors="replace") if j else ""
        except OSError:
            return ""
        return "\n".join(texte.splitlines()[-lignes:])

    def _moteur_erreur(self, erreur):
        if erreur == QtCore.QProcess.ProcessError.FailedToStart:
            self._moteur = None
            self._afficher_fiche()
            dialogues.avertir(self, tr("erreur.jeu"), tr("erreur.moteur_echec"))

    def closeEvent(self, ev):
        self.reglages.setValue("fenetre/geometrie", self.saveGeometry())
        self.attendre_fils(3.0)
        super().closeEvent(ev)

    # ------------------------------------------------------------------ aide
    def _ouvrir_manuel(self):
        try:
            import interface_kit
            if interface_kit.ouvrir_manuel([RACINE / "docs"], langue()):
                return
        except Exception:
            pass
        # pas de PDF dans l'installation : le manuel en ligne, toujours celui de la dernière version
        adresse = MANUEL_EN_LIGNE.format(nom="MANUEL.md" if langue() == "fr" else "MANUAL.en.md")
        if not QtGui.QDesktopServices.openUrl(QtCore.QUrl(adresse)):
            dialogues.informer(self, tr("manuel.titre"), tr("manuel.absent", adresse=adresse))

    def _a_propos(self):
        dialogues.a_propos(self, __version__)

    def _basculer_rapports(self, coche: bool):
        try:
            import reporting
            reporting.definir_consentement(bool(coche))
        except Exception:
            pass

    # ------------------------------------------------------------------ mise à jour (kit commun)
    def _check_update(self, manual: bool = False):
        if manual:
            self.statusBar().showMessage(tr("maj.recherche"))

        def worker():
            try:
                import updater
                info = updater.check(__version__)
                if not info and updater.DERNIERE_ERREUR:
                    info = {"erreur": updater.DERNIERE_ERREUR}
            except Exception as e:
                info = {"erreur": str(e) or type(e).__name__}
            self._emettre(self._maj_signal, info, manual)

        self._fil(worker, "cimes-maj")

    def _maj_non_verifiee(self, erreur: str):
        """« Impossible de vérifier » n'est pas « à jour » : le lanceur annonçait une vieille version comme la dernière
        quand le certificat du site était refusé (28/12/2026)."""
        import updater
        b = dialogues.Boite(self, tr("maj.non_verifiee.titre"), tr("maj.non_verifiee", version=__version__), "alerte", details=erreur)
        b.bouton(tr("dlg.fermer"))
        b.bouton(tr("maj.page"), "page", principal=True)
        if b.montrer() == "page":
            QtGui.QDesktopServices.openUrl(QtCore.QUrl(f"https://github.com/{updater.REPO}/releases/latest"))

    def _update_result(self, info, manual: bool):
        self.statusBar().clearMessage()
        if info and "erreur" in info:
            if manual:
                self._maj_non_verifiee(info["erreur"])
            return
        if not info:
            if manual:
                dialogues.informer(self, tr("maj.a_jour.titre"), tr("maj.a_jour", version=__version__), "fait")
            return
        self._maj_info = info
        self._montrer_maj()

    def _montrer_maj(self):
        """La mise à jour s'annonce dans la fenêtre, sans boîte : ni passée derrière, ni bloquante (une boîte séparée
        fermait le lanceur au clic en 12/2026, et rendait MountMonitor inutilisable en 11/2026)."""
        info = self._maj_info
        try:
            import updater
            installe = bool(updater.is_packaged())
            notes = updater.notes_dans_la_langue((info.get("notes") or "").strip(), langue())
        except Exception:
            installe, notes = False, (info.get("notes") or "").strip()
        boutons = [(tr("maj.installer") if installe else tr("maj.page"), self._installer_maj, "principal"),
                   (tr("maj.plus_tard"), self._reporter_maj, "discret")]
        if notes:
            boutons.insert(0, (tr("maj.nouveautes"), lambda: self._nouveautes(notes[:4000]), ""))
        self.bandeau_maj.montrer(tr("maj.dispo", nouvelle=info["version"], version=__version__), boutons)

    def _nouveautes(self, notes: str):
        b = dialogues.Boite(self, tr("maj.nouveautes.titre", version=self._maj_info["version"]), ton="maj")
        b.setMinimumWidth(620)
        zone = QtWidgets.QTextBrowser()
        zone.setMarkdown(notes)
        zone.setOpenExternalLinks(True)
        zone.setMinimumHeight(300)
        b.corps.addWidget(zone)
        b.bouton(tr("dlg.fermer"), principal=True)
        b.montrer()

    def _reporter_maj(self):
        self._maj_info = None
        self.bandeau_maj.hide()

    def _installer_maj(self):
        info = self._maj_info
        try:
            import updater
            if updater.is_packaged():
                self._telecharger_maj(info)
            else:
                QtGui.QDesktopServices.openUrl(QtCore.QUrl(f"https://github.com/{updater.REPO}/releases/latest"))
        except ImportError:
            pass

    def _telecharger_maj(self, info: dict):
        import updater
        if self._moteur is not None:
            dialogues.avertir(self, tr("maj.titre"), tr("maj.verrou"))
            return
        dlg = dialogues.Avancement(self, tr("maj.titre"), tr("maj.telechargement"))
        dlg.show()
        etat = {"fait": 0, "total": 0, "fini": False, "erreur": None, "pose": False}

        def _prog(done, total):
            etat["fait"], etat["total"] = done, total

        def worker():
            try:
                etat["pose"] = bool(updater.download_and_apply(info, progress=_prog))
            except Exception as exc:
                etat["erreur"] = exc
            finally:
                etat["fini"] = True

        threading.Thread(target=worker, daemon=True, name="cimes-maj-pose").start()
        poll = QtCore.QTimer(self)
        poll.setInterval(100)

        def tick():
            if not etat["fini"]:
                if etat["total"] > 0:
                    dlg.avancer(min(99, etat["fait"] * 100 // etat["total"]))
                return
            poll.stop()
            dlg.finir()
            dlg.deleteLater()
            if etat["erreur"] is not None or not etat["pose"]:
                texte = str(etat["erreur"] or "archive")
                verrou = ("WinError 32" in texte or "used by another process" in texte
                          or isinstance(etat["erreur"], PermissionError))
                dialogues.avertir(self, tr("maj.echec.titre"), tr("maj.verrou") if verrou else tr("maj.echec"), details=texte)
                return
            dialogues.informer(self, tr("maj.redemarre.titre"), tr("maj.redemarre"), "fait")
            try:
                updater.restart()
            finally:
                QtWidgets.QApplication.quit()

        poll.timeout.connect(tick)
        poll.start()
        self._maj_poll = poll

    # ------------------------------------------------------------------ rapports
    def _signaler_probleme(self):
        try:
            import reporting
        except Exception:
            return
        description = dialogues.signaler(self)
        if not description:
            return
        liste = "\n".join(f"{s.identifiant or nom} · {s.version} · {'ok' if s.ok else s.code}"
                          for nom, s in sorted(self.stations.items()))
        accord = reporting.consentement()
        if accord is not True:
            reporting.definir_consentement(True)
        rapport = reporting.envoyer("manuel", description=description + "\n\n" + liste, version=__version__)
        if accord is not True:
            reporting.definir_consentement(bool(accord))
        chemin = None
        try:
            chemin = reporting.paquet_local(rapport, None)
        except Exception:
            pass
        msg = (tr("signal.parti") if rapport.get("transmis", True) and not chemin else tr("signal.local", chemin=chemin))
        dialogues.informer(self, tr("signal.merci"), msg, "fait")
