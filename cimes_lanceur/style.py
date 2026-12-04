"""Apparence figée du lanceur : la même sur Windows, macOS et Linux, quel que soit le thème
du système. Le style lui-même (Fusion, palette complète, polices embarquées) est posé par le
module commun du kit ; ce fichier ne porte que les couleurs et la feuille de style de Cimes.
"""
from __future__ import annotations

from pathlib import Path

POLICES = Path(__file__).resolve().parent / "polices"

NUIT = "#14202B"        # fond général : bleu nuit
ARDOISE = "#1C2B38"     # cartes, listes
ARDOISE_2 = "#223544"   # survol, lignes alternées
BORD = "#31475A"
NEIGE = "#E8EEF3"       # texte
BRUME = "#93A5B4"       # texte secondaire
GLACIER = "#4FA3D9"     # action
GLACIER_2 = "#6BB6E6"
VERT = "#5BB98B"        # vérifié
OCRE = "#E0A23A"        # attention
ROUGE = "#E06C5F"       # refus

COULEURS = {
    "fenetre": NUIT, "texte": NEIGE, "base": ARDOISE, "base_alt": ARDOISE_2,
    "bouton": ARDOISE_2, "texte_bouton": NEIGE, "selection": GLACIER, "texte_selection": "#0B1620",
    "lien": GLACIER_2, "infobulle": ARDOISE_2, "texte_infobulle": NEIGE, "desactive": "#5F7283",
    "clair": ARDOISE_2, "moyen": BORD, "sombre": "#0C151D",
}

FEUILLE = f"""
QMainWindow, QDialog {{ background: {NUIT}; }}
QLabel#titre {{ font-size: 26px; font-weight: 700; color: {NEIGE}; }}
QLabel#sous_titre, QLabel#secondaire {{ color: {BRUME}; }}
QLabel#nom_station {{ font-size: 22px; font-weight: 700; }}
QLabel#section {{ color: {BRUME}; font-weight: 600; letter-spacing: 1px; }}
QLabel#verifie {{ color: {VERT}; font-weight: 600; }}
QLabel#attention {{ color: {OCRE}; font-weight: 600; }}
QLabel#refus {{ color: {ROUGE}; font-weight: 600; }}
QFrame#carte {{ background: {ARDOISE}; border: 1px solid {BORD}; border-radius: 10px; }}
QListWidget {{
    background: {ARDOISE}; border: 1px solid {BORD}; border-radius: 10px; padding: 6px; outline: 0;
}}
QListWidget::item {{ padding: 10px 10px; border-radius: 7px; margin: 2px 0; }}
QListWidget::item:hover {{ background: {ARDOISE_2}; }}
QListWidget::item:selected {{ background: {GLACIER}; color: #0B1620; }}
QPushButton {{
    background: {ARDOISE_2}; border: 1px solid {BORD}; border-radius: 7px; padding: 8px 16px;
}}
QPushButton:hover {{ border-color: {GLACIER}; }}
QPushButton:disabled {{ color: #5F7283; }}
QPushButton#principal {{
    background: {GLACIER}; color: #0B1620; border: none; font-weight: 700; font-size: 15px;
    padding: 12px 28px;
}}
QPushButton#principal:hover {{ background: {GLACIER_2}; }}
QPushButton#principal:disabled {{ background: {BORD}; color: #5F7283; }}
QMenuBar {{ background: {NUIT}; border-bottom: 1px solid {BORD}; }}
QMenuBar::item {{ padding: 5px 10px; background: transparent; }}
QMenuBar::item:selected {{ background: {ARDOISE_2}; border-radius: 4px; }}
QMenu {{ background: {ARDOISE}; border: 1px solid {BORD}; padding: 4px; }}
QMenu::item {{ padding: 6px 26px 6px 22px; border-radius: 4px; }}
QMenu::item:selected {{ background: {GLACIER}; color: #0B1620; }}
QMenu::separator {{ height: 1px; background: {BORD}; margin: 4px 8px; }}
QStatusBar {{ background: {NUIT}; color: {BRUME}; border-top: 1px solid {BORD}; }}
QPlainTextEdit, QLineEdit {{
    background: {ARDOISE}; border: 1px solid {BORD}; border-radius: 6px; padding: 5px;
    selection-background-color: {GLACIER}; selection-color: #0B1620;
}}
QScrollBar:vertical {{ background: transparent; width: 11px; margin: 2px; }}
QScrollBar::handle:vertical {{ background: {BORD}; border-radius: 4px; min-height: 30px; }}
QScrollBar::add-line, QScrollBar::sub-line {{ height: 0; width: 0; }}
QToolTip {{ background: {ARDOISE_2}; color: {NEIGE}; border: 1px solid {BORD}; padding: 4px; }}
"""


def appliquer(app) -> None:
    """Fige l'apparence de toute l'application (fenêtre et boîtes de dialogue)."""
    import interface_kit
    interface_kit.appliquer_style(app, COULEURS, polices=POLICES, famille="Source Sans 3",
                                  taille=10.5, feuille=FEUILLE, sombre=True)
    interface_kit.installer_dialogues_fichiers()
