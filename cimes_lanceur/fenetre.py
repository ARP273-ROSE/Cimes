"""Fenêtre du lanceur : la liste des stations, la fiche de celle qu'on choisit, la machine.

Rien de long ne tourne sur le fil de l'interface : la vérification des paquets (signature,
empreintes, décodage — faite par le cœur) et le relevé de la machine passent par un fil de
travail, et reviennent par un signal Qt. La fenêtre reste donc réactive même avec un paquet
de plusieurs centaines de Mio sur un disque lent.
"""
from __future__ import annotations

import shutil
import threading
import time
from pathlib import Path

from PyQt6 import QtCore, QtGui, QtWidgets
from PyQt6.QtCore import Qt

from . import __version__, coeur, emblemes, packs, stations_en_ligne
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


ATTENTE_COUPURE = 60_000          # ms avant de retenter la file des décors après une coupure


class Fenetre(QtWidgets.QMainWindow):
    """Fenêtre principale du lanceur."""

    _verifiee = QtCore.pyqtSignal(int, object)        # (numéro de passe, coeur.Station)
    _machine = QtCore.pyqtSignal(object)              # dict du relevé
    _maj_signal = QtCore.pyqtSignal(object, bool)
    _catalogue_signal = QtCore.pyqtSignal(object)     # décors proposés en ligne
    _decor_fini = QtCore.pyqtSignal(str, str)         # (station, code d'erreur ou « »)
    _stations_signal = QtCore.pyqtSignal(object)      # stations remises à jour depuis la version « stations »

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
        self._passe = 0
        self._moteur: QtCore.QProcess | None = None
        self._boite_maj = None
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
        self.resize(1080, 740)
        self.setMinimumSize(860, 560)
        self._construire()
        self._construire_menus()
        self._verifiee.connect(self._recevoir_station)
        self._machine.connect(self._recevoir_machine)
        self._maj_signal.connect(self._update_result)
        self._catalogue_signal.connect(self._recevoir_catalogue)
        self._decor_fini.connect(self._decor_termine)
        self._stations_signal.connect(self._stations_rafraichies)
        self._minuteur_decor = QtCore.QTimer(self)
        self._minuteur_decor.setInterval(400)
        self._minuteur_decor.timeout.connect(self._afficher_decor)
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
    def _construire(self):
        centre = QtWidgets.QWidget()
        self.setCentralWidget(centre)
        racine = QtWidgets.QVBoxLayout(centre)
        racine.setContentsMargins(22, 18, 22, 14)
        racine.setSpacing(14)

        entete = QtWidgets.QHBoxLayout()
        logo = RACINE / "logo_64.png"
        if logo.exists():
            image = QtWidgets.QLabel()
            image.setPixmap(QtGui.QPixmap(str(logo)))
            entete.addWidget(image)
        titres = QtWidgets.QVBoxLayout()
        titres.setSpacing(0)
        titre = QtWidgets.QLabel("Cimes")
        titre.setObjectName("titre")
        self.sous_titre = QtWidgets.QLabel()
        self.sous_titre.setObjectName("sous_titre")
        titres.addWidget(titre)
        titres.addWidget(self.sous_titre)
        entete.addLayout(titres)
        entete.addStretch(1)
        racine.addLayout(entete)

        corps = QtWidgets.QHBoxLayout()
        corps.setSpacing(16)
        racine.addLayout(corps, 1)

        gauche = QtWidgets.QVBoxLayout()
        self.titre_liste = QtWidgets.QLabel()
        self.titre_liste.setObjectName("section")
        gauche.addWidget(self.titre_liste)
        self.liste = QtWidgets.QListWidget()
        self.liste.setMinimumWidth(300)
        self.liste.setMaximumWidth(380)
        self.liste.setIconSize(QtCore.QSize(44, 44))
        self.liste.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        self.liste.setTextElideMode(Qt.TextElideMode.ElideRight)
        self.liste.setVerticalScrollMode(QtWidgets.QAbstractItemView.ScrollMode.ScrollPerPixel)
        self.liste.currentItemChanged.connect(lambda *_: self._afficher_fiche())
        self.liste.itemDoubleClicked.connect(lambda *_: self.lancer())
        gauche.addWidget(self.liste, 1)
        self.btn_actualiser = QtWidgets.QPushButton()
        self.btn_actualiser.clicked.connect(self._tout_actualiser)
        gauche.addWidget(self.btn_actualiser)
        corps.addLayout(gauche)

        droite = QtWidgets.QVBoxLayout()
        droite.setSpacing(12)
        carte = QtWidgets.QFrame()
        carte.setObjectName("carte")
        fiche = QtWidgets.QVBoxLayout(carte)
        fiche.setContentsMargins(22, 18, 22, 18)
        tete = QtWidgets.QHBoxLayout()
        tete.setSpacing(16)
        self.embleme = QtWidgets.QLabel()
        self.embleme.setFixedSize(72, 72)
        tete.addWidget(self.embleme)
        self.nom = QtWidgets.QLabel()
        self.nom.setObjectName("nom_station")
        self.nom.setWordWrap(True)
        tete.addWidget(self.nom, 1)
        fiche.addLayout(tete)
        self.etat = QtWidgets.QLabel()
        self.etat.setWordWrap(True)
        fiche.addWidget(self.etat)
        self.details = QtWidgets.QLabel()
        self.details.setWordWrap(True)
        self.details.setTextFormat(Qt.TextFormat.RichText)
        self.details.setTextInteractionFlags(Qt.TextInteractionFlag.TextSelectableByMouse)
        self.details.setAlignment(Qt.AlignmentFlag.AlignTop | Qt.AlignmentFlag.AlignLeft)
        defile = QtWidgets.QScrollArea()                    # (la fiche défile si la fenêtre est petite)
        defile.setWidgetResizable(True)
        defile.setFrameShape(QtWidgets.QFrame.Shape.NoFrame)
        defile.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        defile.setWidget(self.details)
        defile.viewport().setAutoFillBackground(False)
        self.details.setAutoFillBackground(False)
        fiche.addWidget(defile, 1)
        ligne_decor = QtWidgets.QHBoxLayout()
        self.etat_decor = QtWidgets.QLabel()
        self.etat_decor.setObjectName("secondaire")
        self.etat_decor.setWordWrap(True)
        ligne_decor.addWidget(self.etat_decor, 1)
        self.btn_decor = QtWidgets.QPushButton()
        self.btn_decor.clicked.connect(self._action_decor)
        self.btn_decor.setMinimumWidth(210)
        ligne_decor.addWidget(self.btn_decor)
        fiche.addLayout(ligne_decor)
        self.barre_decor = QtWidgets.QProgressBar()
        self.barre_decor.setTextVisible(False)
        self.barre_decor.setFixedHeight(6)
        self.barre_decor.hide()
        fiche.addWidget(self.barre_decor)
        droite.addWidget(carte, 1)

        self.carte_tous = QtWidgets.QFrame()
        self.carte_tous.setObjectName("carte")
        boite_tous = QtWidgets.QVBoxLayout(self.carte_tous)
        boite_tous.setContentsMargins(22, 10, 22, 10)
        ligne_tous = QtWidgets.QHBoxLayout()
        self.etat_tous = QtWidgets.QLabel()
        self.etat_tous.setObjectName("secondaire")
        self.etat_tous.setWordWrap(True)
        ligne_tous.addWidget(self.etat_tous, 1)
        self.btn_tous = QtWidgets.QPushButton()
        self.btn_tous.setMinimumWidth(210)
        self.btn_tous.clicked.connect(self._action_tous)
        ligne_tous.addWidget(self.btn_tous)
        boite_tous.addLayout(ligne_tous)
        self.barre_tous = QtWidgets.QProgressBar()
        self.barre_tous.setTextVisible(False)
        self.barre_tous.setFixedHeight(6)
        self.barre_tous.setRange(0, 1000)
        boite_tous.addWidget(self.barre_tous)
        self.carte_tous.hide()
        droite.addWidget(self.carte_tous)

        carte_machine = QtWidgets.QFrame()
        carte_machine.setObjectName("carte")
        boite = QtWidgets.QVBoxLayout(carte_machine)
        boite.setContentsMargins(22, 12, 22, 12)
        self.titre_machine = QtWidgets.QLabel()
        self.titre_machine.setObjectName("section")
        self.machine = QtWidgets.QLabel("…")
        self.machine.setWordWrap(True)
        self.machine.setObjectName("secondaire")
        boite.addWidget(self.titre_machine)
        boite.addWidget(self.machine)
        droite.addWidget(carte_machine)

        bas = QtWidgets.QHBoxLayout()
        bas.addStretch(1)
        self.btn_lancer = QtWidgets.QPushButton()
        self.btn_lancer.setObjectName("principal")
        self.btn_lancer.setDefault(True)
        self.btn_lancer.clicked.connect(self.lancer)
        bas.addWidget(self.btn_lancer)
        droite.addLayout(bas)
        corps.addLayout(droite, 1)
        self.statusBar().setSizeGripEnabled(False)
        self._profil: dict = {}
        self._traduire()

    def _construire_menus(self):
        barre = self.menuBar()
        barre.clear()
        fichier = barre.addMenu(tr("menu.fichier"))
        fichier.addAction(tr("menu.ajouter"), self.ajouter_station)
        fichier.addAction(tr("menu.dossier"), self._ouvrir_dossier)
        fichier.addSeparator()
        fichier.addAction(tr("menu.quitter"), self.close)

        menu_langue = barre.addMenu(tr("menu.langue"))
        groupe = QtGui.QActionGroup(self)
        choix = self.reglages.value("langue", "auto")
        for code in ("auto", *LANGUES):
            action = menu_langue.addAction(tr(f"menu.langue.{code}"))
            action.setCheckable(True)
            action.setChecked(choix == code)
            action.triggered.connect(lambda _=False, c=code: self._changer_langue(c))
            groupe.addAction(action)

        aide = barre.addMenu(tr("menu.aide"))
        aide.addAction(tr("menu.manuel"), self._ouvrir_manuel)
        aide.addAction(tr("menu.signaler"), self._signaler_probleme)
        aide.addAction(tr("menu.maj"), lambda: self._check_update(manual=True))
        aide.addSeparator()
        self.act_autoreport = aide.addAction(tr("menu.rapports"))
        self.act_autoreport.setCheckable(True)
        try:
            import reporting
            self.act_autoreport.setChecked(reporting.consentement() is True)
        except Exception:
            self.act_autoreport.setEnabled(False)
        self.act_autoreport.toggled.connect(self._basculer_rapports)
        # paquets non signés : jamais dans le lanceur publié, seulement depuis les sources avec CIMES_DEV=1
        # (audit du 14/12/2026, I8)
        if _DEV_PERMIS:
            self.act_dev = aide.addAction(tr("menu.developpement"))
            self.act_dev.setCheckable(True)
            self.act_dev.setChecked(self.developpement)
            self.act_dev.toggled.connect(self._basculer_developpement)
        aide.addSeparator()
        aide.addAction(tr("menu.a_propos"), self._a_propos)

    def _traduire(self):
        self.sous_titre.setText(tr("app.sous_titre"))
        self.titre_liste.setText(tr("stations.titre").upper())
        self.titre_machine.setText(tr("machine.titre").upper())
        self.btn_actualiser.setText(tr("bouton.actualiser"))
        self.btn_lancer.setText(tr("bouton.lancer"))
        self._afficher_machine()
        self._remplir_liste()

    # ------------------------------------------------------------------ réglages
    @property
    def developpement(self) -> bool:
        return _DEV_PERMIS and self.reglages.value("developpement", "false") == "true"

    def _basculer_developpement(self, coche: bool):
        self.reglages.setValue("developpement", "true" if coche else "false")
        self.actualiser()

    def _changer_langue(self, code: str):
        self.reglages.setValue("langue", code)
        definir_langue(None if code == "auto" else code)
        self._construire_menus()
        self._traduire()

    # ------------------------------------------------------------------ stations
    def dossiers(self) -> list[Path]:
        """Dossier de l'utilisateur d'abord, puis stations livrées avec l'application."""
        return [self.dossier_stations, RACINE / "stations"]

    def actualiser(self):
        """Relance la vérification de tous les paquets, sur un fil de travail."""
        self._passe += 1
        passe, dev = self._passe, self.developpement
        chemins = coeur.lister(self.dossiers())
        # (la station d'essai des bancs n'est pas proposée au joueur dès qu'il a une vraie station)
        if not dev and any(p.name != STATION_ESSAI for p in chemins):
            chemins = [p for p in chemins if p.name != STATION_ESSAI]
        self.stations = {p.name: coeur.Station(chemin=p, code="verification") for p in chemins}
        self._remplir_liste()

        def travail():
            for p in chemins:
                if getattr(self, "_fermee", False):
                    return
                self._emettre(self._verifiee, passe, coeur.verifier(p, developpement=dev))

        self._fil(travail, "cimes-verification")

    def _recevoir_station(self, passe: int, station: coeur.Station):
        if passe != self._passe:
            return                                    # résultat d'une passe périmée
        self.stations[station.chemin.name] = station
        self._remplir_liste()

    def _remplir_liste(self):
        choisi = self._nom_choisi()
        self.liste.blockSignals(True)
        self.liste.clear()
        for nom, s in sorted(self.stations.items(), key=lambda kv: kv[1].nom_affiche(langue()).lower()):
            if s.ok:
                ligne2 = tr("station.resume", lignes=s.lignes, version=s.version)
            elif s.code == "verification":
                ligne2 = tr("stations.verification")
            else:
                ligne2 = tr("station.refusee")
            element = QtWidgets.QListWidgetItem(f"{s.nom_affiche(langue())}\n{ligne2}")
            element.setData(Qt.ItemDataRole.UserRole, nom)
            element.setIcon(QtGui.QIcon(emblemes.embleme(s.identifiant or Path(nom).stem, 88, self.donnees)))
            self.liste.addItem(element)
            if nom == choisi:
                self.liste.setCurrentItem(element)
        self.liste.blockSignals(False)
        if self.liste.currentItem() is None and self.liste.count():
            self.liste.setCurrentRow(0)
        self._afficher_fiche()

    def _nom_choisi(self) -> str | None:
        element = self.liste.currentItem()
        return element.data(Qt.ItemDataRole.UserRole) if element else None

    def station_choisie(self) -> coeur.Station | None:
        return self.stations.get(self._nom_choisi() or "")

    def _afficher_fiche(self):
        s = self.station_choisie()
        self._afficher_decor()
        self.btn_lancer.setEnabled(bool(s and s.ok and self._moteur is None))
        self.embleme.setPixmap(emblemes.embleme(s.identifiant or s.chemin.stem, 72, self.donnees) if s is not None
                               else QtGui.QPixmap())
        if s is None:
            self.nom.setText("")
            self.etat.setObjectName("secondaire")
            self.etat.setText(tr("stations.aucune") if not self.stations else tr("detail.choisir"))
            self.details.setText("")
            self._restyler(self.etat)
            return
        self.nom.setText(s.nom_affiche(langue()))
        if s.code == "verification":
            self.etat.setObjectName("secondaire")
            self.etat.setText(tr("stations.verification"))
            self.details.setText("")
        elif not s.ok:
            self.etat.setObjectName("refus")
            self.etat.setText(tr("station.refusee"))
            self.details.setText(f"{_html(tr('erreur.' + s.code))}<br><br>"
                                 f"<span style='color:#93A5B4'>{_html(tr('detail.fichier'))} : {_html(str(s.chemin))}</span>")
        else:
            self.etat.setObjectName("verifie" if s.signe else "attention")
            self.etat.setText(tr("detail.signe") if s.signe else tr("detail.non_signe"))
            self.details.setText(self._tableau(s))
        self._restyler(self.etat)

    @staticmethod
    def _restyler(widget):
        widget.style().unpolish(widget)
        widget.style().polish(widget)

    def _tableau(self, s: coeur.Station) -> str:
        if s.relief:
            r = s.relief
            relief = tr("detail.relief.valeur", nx=r["nx"], nz=r["nz"], pas=f"{r['pas']:g}",
                        mini=round(r["altitude_min"]), maxi=round(r["altitude_max"]))
        else:
            relief = tr("detail.relief.absent")
        lignes = [
            (tr("detail.pays"), s.pays),
            (tr("detail.version"), s.version),
            (tr("detail.lignes"), str(s.lignes)),
            (tr("detail.pylones"), str(s.pylones)),
            (tr("detail.vehicules"), str(s.vehicules)),
            (tr("detail.relief"), relief),
            (tr("detail.taille"), tr("unite.mio", n=f"{s.taille / 1048576:.1f}")),
        ]
        if s.credits:
            sources = "<br>".join(f"{_html(c.get('source', ''))} — {_html(c.get('licence', ''))}" for c in s.credits)
            lignes.append((tr("detail.sources"), sources))
        html = "".join(f"<tr><td style='color:#93A5B4;padding:4px 18px 4px 0;white-space:nowrap'>{_html(k)}</td>"
                       f"<td style='padding:4px 0'>{v if '<br>' in v else _html(v)}</td></tr>" for k, v in lignes)
        if s.refusees:
            html += f"<tr><td colspan='2' style='color:#E0A23A;padding-top:8px'>{_html(tr('detail.refusees', n=len(s.refusees)))}</td></tr>"
        return f"<table cellspacing='0'>{html}</table>"

    # ------------------------------------------------------------------ machine
    def _recevoir_machine(self, profil: dict):
        self._profil = profil or {}
        self._afficher_machine()

    def _afficher_machine(self):
        p = self._profil
        if not p:
            self.machine.setText(tr("machine.inconnue") if coeur.trouver_outil() is None else "…")
            return
        h, r = p["hote"], p["reglage"]
        memoire = (tr("machine.memoire", n=round(h["memoire_mio"] / 1024)) if h.get("memoire_mio")
                   else tr("machine.memoire.inconnue"))
        self.machine.setText(
            f"{h['systeme']} {h['architecture']} · "
            + tr("machine.resume", fils=h["fils_disponibles"], memoire=memoire, niveau=h["niveau"]) + "\n"
            + tr("machine.reglage", fils=r["fils_calcul"], classe=tr(f"machine.classe.{r['classe']}")))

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
            QtWidgets.QMessageBox.warning(self, tr("ajouter.titre"), tr("ajouter.refuse", raison=tr("erreur." + verdict.code)))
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
            QtWidgets.QMessageBox.warning(self, tr("ajouter.titre"), tr("ajouter.echec", erreur=str(erreur)))
            return False
        self.statusBar().showMessage(tr("ajouter.fait", nom=verdict.nom_affiche(langue())), 8000)
        self.actualiser()
        return True

    def _ouvrir_dossier(self):
        QtGui.QDesktopServices.openUrl(QtCore.QUrl.fromLocalFile(str(self.dossier_stations)))

    # ------------------------------------------------------------------ décors haute définition
    @staticmethod
    def _go(octets: int) -> str:
        return ("%.1f" % (octets / 1e9)).replace(".", "," if langue() == "fr" else ".")

    def charger_catalogue(self):
        """Demande en ligne la liste des décors proposés (appelé par run.py une fois la fenêtre montrée)."""
        self._lire_catalogue()
        # stations remises en ligne : la mise à jour de l'application ne les transporte pas
        self._fil(lambda: self._emettre(self._stations_signal, stations_en_ligne.rafraichir(
            self.dossiers(), self.donnees, lambda: getattr(self, "_fermee", False))), "cimes-stations")

    def _lire_catalogue(self):
        self._catalogue_etat = "recherche"
        self._afficher_decor()
        self._fil(lambda: self._emettre(self._catalogue_signal, packs.catalogue_insistant(
            lambda: getattr(self, "_fermee", False))), "cimes-catalogue")

    def _relire_pour_tous(self):
        if self._tous == "oui" and self._catalogue_etat == "injoignable" and not getattr(self, "_fermee", False):
            self._lire_catalogue()

    def _tout_actualiser(self):
        """Bouton « Actualiser » : les paquets du disque, et la liste des décors en ligne."""
        self.actualiser()
        if self._catalogue_etat != "recherche":
            self._lire_catalogue()

    def _stations_rafraichies(self, poses: list):
        if poses:
            self.actualiser()
            self.statusBar().showMessage(tr("stations.mises_a_jour", noms=", ".join(n.removesuffix(".cimes") for n in poses)), 20000)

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
            noms = {s.identifiant: s.nom_affiche(langue()) for s in self.stations.values() if s.ok}
            self.statusBar().showMessage(tr("decor.maj_auto", noms=noms.get(perimes[0], perimes[0])), 20000)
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
            QtWidgets.QMessageBox.warning(self, tr("app.nom"), tr("tous.place", faut=self._go(faut), libre=self._go(libre)))
            return
        if self._tous != "pause":
            a_recevoir = sum(self._catalogue[i]["taille"] - packs.deja_recu(self.donnees, i, self._catalogue[i]) for i in reste)
            if QtWidgets.QMessageBox.question(self, tr("app.nom"), tr("tous.confirmer", nombre=len(reste),
                                                                      taille=self._go(a_recevoir))) \
                    != QtWidgets.QMessageBox.StandardButton.Yes:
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

    def _afficher_tous(self):
        self.carte_tous.setVisible(bool(self._catalogue))
        if not self._catalogue:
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
        self.barre_tous.setVisible(bool(reste) and self._tous != "")
        self.barre_tous.setValue(int(1000 * (total - a_recevoir) / max(total, 1)))
        if not reste:
            self.etat_tous.setText(tr("tous.installes", nombre=poses))
            return
        texte = tr("tous.etat", poses=poses, nombre=len(self._catalogue), reste=self._go(a_recevoir))
        if self._tous == "oui":
            if self._decor:
                noms = {s.identifiant: s.nom_affiche(langue()) for s in self.stations.values() if s.ok}
                ident = self._decor["station"]
                texte += " " + tr("tous.en_cours", nom=noms.get(ident, ident)) + self._temps_restant(a_recevoir)
            elif self._moteur is None:
                texte += " " + tr("tous.attente")
            self.btn_tous.setText(tr("tous.pause"))
        else:
            self.btn_tous.setText(tr("tous.reprendre" if self._tous == "pause" else "tous.telecharger"))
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
        """État du décor haute définition de la station choisie : absent, proposé, en cours, installé."""
        self._afficher_tous()
        s = self.station_choisie()
        ident = s.identifiant if s is not None and s.ok else ""
        en_cours = self._decor.get("station", "")
        self.barre_decor.setVisible(bool(en_cours) and en_cours == ident)
        if not ident:
            self.etat_decor.setText("")
            self.btn_decor.hide()
            return
        self.btn_decor.show()
        self.btn_decor.setEnabled(True)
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
        elif ident in self._catalogue and not packs.a_jour(self.donnees, ident, self._catalogue[ident]):
            if not self._montrer_reprise(ident):
                self.etat_decor.setText(tr("decor.perime", taille=self._go(self._catalogue[ident]["taille"])))
                self.btn_decor.setText(tr("decor.mettre_a_jour"))
            self.btn_decor.setEnabled(self._moteur is None)
        elif packs.installe(self.donnees, ident):
            self.etat_decor.setText(tr("decor.installe", taille=self._go(packs.taille_installee(self.donnees, ident))))
            self.btn_decor.setText(tr("decor.supprimer"))
            self.btn_decor.setEnabled(self._moteur is None)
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
        else:
            self.etat_decor.setText(tr("decor.recherche" if self._catalogue_etat == "recherche" else "decor.aucun"))
            self.btn_decor.hide()

    def _montrer_reprise(self, ident: str) -> bool:
        """Décor commencé puis interrompu (pause, coupure, lanceur fermé) : ce qui est déjà reçu, et « Reprendre »."""
        entree = self._catalogue[ident]
        recu = packs.deja_recu(self.donnees, ident, entree)
        if recu <= 0:
            return False
        self.etat_decor.setText(tr("decor.commence", pourcent=int(100 * recu / entree["taille"]), fait=self._go(recu),
                                   total=self._go(entree["taille"])))
        self.btn_decor.setText(tr("decor.reprendre"))
        return True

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
            if QtWidgets.QMessageBox.question(self, tr("app.nom"), tr("decor.confirmer_suppression",
                                                                      nom=s.nom_affiche(langue()))) \
                    == QtWidgets.QMessageBox.StandardButton.Yes:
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
                QtWidgets.QMessageBox.warning(self, tr("app.nom"), tr("decor.erreur." + code))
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
                QtWidgets.QMessageBox.warning(self, tr("app.nom"), tr("decor.erreur." + code))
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
            QtWidgets.QMessageBox.warning(self, "Cimes", tr("erreur.moteur_absent"))
            return
        self._commande = commande
        self._demarrer_moteur(commande)
        self._jouee = s.identifiant
        self.btn_lancer.setEnabled(False)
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
            QtWidgets.QMessageBox.information(self, "Cimes", tr("erreur.station_sans_3d"))
            return
        self.statusBar().showMessage(tr("etat.moteur_fini") if normal else tr("etat.moteur_plante", code=code), 10000)
        if not normal:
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
            QtWidgets.QMessageBox.warning(self, "Cimes", tr("erreur.moteur_echec"))

    def closeEvent(self, ev):
        if self._boite_maj is not None:
            try:
                self._boite_maj.close()
            except RuntimeError:
                pass                # (déjà détruite par deleteLater)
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
            QtWidgets.QMessageBox.information(self, "Cimes", tr("manuel.absent", adresse=adresse))

    def _a_propos(self):
        boite = QtWidgets.QMessageBox(self)
        boite.setWindowTitle(tr("menu.a_propos").replace("&", ""))
        logo = RACINE / "logo_128.png"
        if logo.exists():
            boite.setIconPixmap(QtGui.QPixmap(str(logo)))
        boite.setText(tr("a_propos.texte", version=__version__))
        boite.exec()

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
            self._maj_signal.emit(info, manual)

        threading.Thread(target=worker, daemon=True, name="cimes-maj").start()

    def _maj_non_verifiee(self, erreur: str):
        """« Impossible de vérifier » n'est pas « à jour » : le lanceur annonçait une vieille version comme la dernière
        quand le certificat du site était refusé (28/12/2026)."""
        import updater
        box = QtWidgets.QMessageBox(QtWidgets.QMessageBox.Icon.Warning, tr("maj.titre"), tr("maj.non_verifiee", version=__version__), parent=self)
        box.setDetailedText(erreur)
        page = box.addButton(tr("maj.page"), QtWidgets.QMessageBox.ButtonRole.AcceptRole)
        box.addButton(QtWidgets.QMessageBox.StandardButton.Close)
        box.exec()
        if box.clickedButton() is page:
            QtGui.QDesktopServices.openUrl(QtCore.QUrl(f"https://github.com/{updater.REPO}/releases/latest"))

    def _update_result(self, info, manual: bool):
        self.statusBar().clearMessage()
        if info and "erreur" in info:
            if manual:
                self._maj_non_verifiee(info["erreur"])
            return
        if not info:
            if manual:
                QtWidgets.QMessageBox.information(self, tr("maj.titre"), tr("maj.a_jour", version=__version__))
            return
        try:
            import updater
            installe = bool(updater.is_packaged())
            page = f"https://github.com/{updater.REPO}/releases/latest"
        except Exception:
            installe, page = False, ""
        # Boîte NON modale et sans propriétaire : une boîte modale rattachée à une fenêtre
        # encore cachée au démarrage rendait l'application inutilisable (MountMonitor 4.5.6).
        box = QtWidgets.QMessageBox()
        box.setWindowTitle(tr("maj.titre"))
        box.setText(tr("maj.dispo", nouvelle=info["version"], version=__version__))
        notes = (info.get("notes") or "").strip()
        try:
            import updater
            notes = updater.notes_dans_la_langue(notes, langue())
        except Exception:
            pass
        if notes:
            box.setDetailedText(notes[:4000])
        oui = box.addButton(tr("maj.installer") if installe else tr("maj.page"), QtWidgets.QMessageBox.ButtonRole.AcceptRole)
        box.addButton(tr("maj.plus_tard"), QtWidgets.QMessageBox.ButtonRole.RejectRole)
        box.setModal(False)

        def choisi(bouton):
            # Lâcher la boîte APRÈS le clic : sans propriétaire, sa dernière référence Python la détruisait pendant
            # que Qt traitait encore le clic — le lanceur se fermait d'un coup (faute de segmentation) sur
            # « Installer » comme sur « Plus tard » (retour d'utilisateur du 10/12/2026, reproduit hors écran).
            box.deleteLater()
            QtCore.QTimer.singleShot(0, lambda: setattr(self, "_boite_maj", None))
            if bouton is not oui:
                return
            if not installe:
                if page:
                    QtGui.QDesktopServices.openUrl(QtCore.QUrl(page))
                return
            self._telecharger_maj(info)

        box.buttonClicked.connect(choisi)
        self._boite_maj = box
        box.show()

    def _telecharger_maj(self, info: dict):
        import updater
        if self._moteur is not None:
            QtWidgets.QMessageBox.warning(self, tr("maj.titre"), tr("maj.verrou"))
            return
        dlg = QtWidgets.QProgressDialog(tr("maj.telechargement"), None, 0, 100, self)
        dlg.setWindowTitle(tr("maj.titre"))
        dlg.setWindowModality(Qt.WindowModality.WindowModal)
        dlg.setCancelButton(None)
        dlg.setMinimumDuration(0)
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
                    dlg.setValue(min(99, etat["fait"] * 100 // etat["total"]))
                return
            poll.stop()
            dlg.close()
            if etat["erreur"] is not None or not etat["pose"]:
                texte = str(etat["erreur"] or "archive")
                verrou = ("WinError 32" in texte or "used by another process" in texte
                          or isinstance(etat["erreur"], PermissionError))
                QtWidgets.QMessageBox.warning(self, tr("maj.titre"),
                                              tr("maj.verrou") if verrou else tr("maj.echec", erreur=texte))
                return
            QtWidgets.QMessageBox.information(self, tr("maj.titre"), tr("maj.redemarre"))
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
        dlg = QtWidgets.QDialog(self)
        dlg.setWindowTitle(tr("signal.titre"))
        dlg.resize(560, 360)
        lo = QtWidgets.QVBoxLayout(dlg)
        lo.addWidget(QtWidgets.QLabel(tr("signal.invite")))
        texte = QtWidgets.QPlainTextEdit()
        texte.setPlaceholderText(tr("signal.exemple"))
        lo.addWidget(texte)
        note = QtWidgets.QLabel(tr("signal.note"))
        note.setWordWrap(True)
        lo.addWidget(note)
        btns = QtWidgets.QDialogButtonBox(QtWidgets.QDialogButtonBox.StandardButton.Ok
                                          | QtWidgets.QDialogButtonBox.StandardButton.Cancel)
        btns.button(QtWidgets.QDialogButtonBox.StandardButton.Ok).setText(tr("signal.envoyer"))
        btns.accepted.connect(dlg.accept)
        btns.rejected.connect(dlg.reject)
        lo.addWidget(btns)
        if dlg.exec() != QtWidgets.QDialog.DialogCode.Accepted:
            return
        description = texte.toPlainText().strip()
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
        QtWidgets.QMessageBox.information(self, tr("signal.merci"), msg)
