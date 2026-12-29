"""Apparence du lanceur : la même sur Windows, macOS et Linux. Le style lui-même (Fusion, palette complète, polices
embarquées) est posé par le module commun du kit ; ce fichier porte les couleurs et la feuille de style de Cimes, en
deux thèmes, clair et sombre. « auto » suit le réglage du système ; le choix se fait dans le menu Réglages.
"""
from __future__ import annotations

from pathlib import Path

POLICES = Path(__file__).resolve().parent / "polices"
CHOIX = ("auto", "clair", "sombre")

THEMES = {
    "clair": {
        "fond": "#F3F6F9", "carte": "#FFFFFF", "creux": "#EAF0F5", "bord": "#D5DEE6", "bord_fort": "#8296A6",
        "texte": "#14202B", "second": "#4F6170", "eteint": "#6A7B89",
        "action": "#0B66A8", "action_vif": "#0A5890", "sur_action": "#FFFFFF", "doux": "#DDECF8", "sur_doux": "#0A4F85",
        "vert": "#1A6E44", "vert_doux": "#DDF1E6", "ocre": "#855200", "ocre_doux": "#FBEFD6", "rouge": "#AE3226", "rouge_doux": "#FBE4E1",
    },
    "sombre": {
        "fond": "#111A23", "carte": "#1A2733", "creux": "#22323F", "bord": "#2E4152", "bord_fort": "#64798B",
        "texte": "#EAF0F5", "second": "#A9B8C5", "eteint": "#8B9CAA",
        "action": "#5AAFE4", "action_vif": "#7CC2EE", "sur_action": "#07131D", "doux": "#1E3D54", "sur_doux": "#BFE2F8",
        "vert": "#6FCF9F", "vert_doux": "#1C3D30", "ocre": "#EBB65A", "ocre_doux": "#40331A", "rouge": "#F39A8F", "rouge_doux": "#472823",
    },
}
C = dict(THEMES["clair"])        # couleurs du thème en place (modifiées sur place : tout le monde lit les mêmes)
_etat = {"theme": "clair"}


def theme() -> str:
    return _etat["theme"]


def du_systeme(app) -> str:
    """Thème annoncé par le système (clair s'il n'en dit rien)."""
    from PyQt6.QtCore import Qt
    try:
        return "sombre" if app.styleHints().colorScheme() == Qt.ColorScheme.Dark else "clair"
    except AttributeError:                     # (Qt < 6.5)
        return "clair"


def couleurs_du_kit(c: dict) -> dict:
    return {
        "fenetre": c["fond"], "texte": c["texte"], "base": c["carte"], "base_alt": c["creux"], "bouton": c["carte"],
        "texte_bouton": c["texte"], "selection": c["action"], "texte_selection": c["sur_action"], "lien": c["action"],
        "infobulle": c["carte"], "texte_infobulle": c["texte"], "desactive": c["eteint"], "clair": c["creux"],
        "moyen": c["bord"], "sombre": c["bord_fort"],
    }


def feuille(c: dict) -> str:
    return f"""
QMainWindow, QDialog, QWidget#fond {{ background: {c['fond']}; }}
QLabel {{ background: transparent; }}
QLabel#titre {{ font-size: 21px; font-weight: 700; }}
QLabel#sous_titre, QLabel#secondaire {{ color: {c['second']}; }}
QLabel#nom_station {{ font-size: 25px; font-weight: 700; }}
QLabel#titre_boite {{ font-size: 18px; font-weight: 700; }}
QLabel#fil {{ color: {c['second']}; font-weight: 600; }}
QLabel#titre_carte {{ font-weight: 700; font-size: 15px; }}
QLabel#chiffre {{ font-size: 19px; font-weight: 700; }}
QLabel#verifie {{ color: {c['vert']}; font-weight: 600; }}
QLabel#attention {{ color: {c['ocre']}; font-weight: 600; }}
QLabel#refus {{ color: {c['rouge']}; font-weight: 600; }}
QFrame#carte {{ background: {c['carte']}; border: 1px solid {c['bord']}; border-radius: 12px; }}
QFrame#bandeau {{ background: {c['doux']}; border-radius: 10px; }}
QFrame#bandeau QLabel {{ color: {c['sur_doux']}; font-weight: 600; }}
QFrame#probleme {{ background: {c['rouge_doux']}; border-radius: 12px; }}
QScrollArea, QScrollArea > QWidget > QWidget#defile {{ background: transparent; border: none; }}
QListWidget#stations {{ background: {c['carte']}; border: 1px solid {c['bord']}; border-radius: 12px; padding: 5px; outline: 0; }}
QListWidget#stations:focus {{ border-color: {c['action']}; }}
QPushButton {{
    background: {c['carte']}; color: {c['texte']}; border: 1px solid {c['bord_fort']}; border-radius: 8px;
    padding: 7px 15px; font-weight: 600;
}}
QPushButton:hover {{ background: {c['creux']}; border-color: {c['action']}; }}
QPushButton:pressed {{ background: {c['doux']}; }}
QPushButton:focus {{ border: 2px solid {c['action']}; padding: 6px 14px; }}
QPushButton:disabled {{ color: {c['eteint']}; border-color: {c['bord']}; background: {c['creux']}; }}
QPushButton#principal {{ background: {c['action']}; color: {c['sur_action']}; border: 2px solid {c['action']}; font-weight: 700; }}
QPushButton#principal:hover {{ background: {c['action_vif']}; border-color: {c['action_vif']}; }}
QPushButton#principal:focus {{ border-color: {c['texte']}; }}
QPushButton#principal:disabled {{ background: {c['creux']}; border-color: {c['bord']}; color: {c['eteint']}; }}
QPushButton#jouer {{
    background: {c['action']}; color: {c['sur_action']}; border: 2px solid {c['action']}; border-radius: 11px;
    font-size: 19px; font-weight: 700; padding: 10px 30px;
}}
QPushButton#jouer:hover {{ background: {c['action_vif']}; border-color: {c['action_vif']}; }}
QPushButton#jouer:focus {{ border-color: {c['texte']}; }}
QPushButton#jouer:disabled {{ background: {c['creux']}; border-color: {c['bord']}; color: {c['eteint']}; font-size: 16px; padding: 10px 16px; }}
QPushButton#discret {{ background: transparent; border: 1px solid transparent; color: {c['second']}; padding: 6px 9px; }}
QPushButton#discret:hover {{ background: {c['creux']}; color: {c['texte']}; }}
QPushButton#discret:focus {{ border: 1px solid {c['action']}; }}
QPushButton#discret:disabled {{ color: {c['eteint']}; }}
QPushButton#puce {{
    background: transparent; border: 1px solid {c['bord_fort']}; border-radius: 14px; padding: 3px 10px;
    color: {c['texte']}; min-height: 20px;
}}
QPushButton#puce:hover {{ background: {c['creux']}; }}
QPushButton#puce:checked {{ background: {c['doux']}; border-color: {c['action']}; color: {c['sur_doux']}; }}
QPushButton#puce:focus {{ border: 2px solid {c['action']}; padding: 2px 9px; }}
QMenuBar {{ background: transparent; border: none; }}
QMenuBar::item {{ padding: 7px 12px; background: transparent; border-radius: 7px; }}
QMenuBar::item:selected {{ background: {c['creux']}; }}
QMenu {{ background: {c['carte']}; border: 1px solid {c['bord_fort']}; padding: 5px; }}
QMenu::item {{ padding: 7px 28px 7px 26px; border-radius: 5px; }}
QMenu::item:selected {{ background: {c['doux']}; color: {c['sur_doux']}; }}
QMenu::item:disabled {{ color: {c['eteint']}; }}
QMenu::separator {{ height: 1px; background: {c['bord']}; margin: 5px 8px; }}
QMenu::indicator {{ width: 13px; height: 13px; margin-left: 7px; }}
QStatusBar {{ background: transparent; color: {c['second']}; }}
QStatusBar::item {{ border: none; }}
QStatusBar QLabel {{ color: {c['second']}; padding: 0 8px; }}
QPlainTextEdit, QLineEdit {{
    background: {c['carte']}; border: 1px solid {c['bord_fort']}; border-radius: 8px; padding: 6px 8px;
    selection-background-color: {c['action']}; selection-color: {c['sur_action']};
}}
QPlainTextEdit:focus, QLineEdit:focus {{ border: 2px solid {c['action']}; padding: 5px 7px; }}
QProgressBar {{ background: {c['creux']}; border: none; border-radius: 4px; }}
QProgressBar::chunk {{ background: {c['action']}; border-radius: 4px; }}
QScrollBar:vertical {{ background: transparent; width: 11px; margin: 2px; }}
QScrollBar::handle:vertical {{ background: {c['bord_fort']}; border-radius: 3px; min-height: 30px; }}
QScrollBar::add-line, QScrollBar::sub-line {{ height: 0; width: 0; }}
QScrollBar::add-page, QScrollBar::sub-page {{ background: transparent; }}
QToolTip {{ background: {c['carte']}; color: {c['texte']}; border: 1px solid {c['bord_fort']}; padding: 5px; }}
"""


def appliquer(app, choix: str = "auto") -> str:
    """Pose le thème choisi sur toute l'application (fenêtre et boîtes de dialogue) ; rend « clair » ou « sombre »."""
    import interface_kit
    hints = app.styleHints()
    if choix not in THEMES:
        if hasattr(hints, "unsetColorScheme"):        # (Qt 6.8 : sinon on relirait notre propre choix d'avant)
            hints.unsetColorScheme()
        nom = du_systeme(app)
    else:
        nom = choix
    C.clear()
    C.update(THEMES[nom])
    _etat["theme"] = nom
    interface_kit.appliquer_style(app, couleurs_du_kit(C), polices=None if app.property("cimes_polices") else POLICES,
                                  famille="Source Sans 3", taille=10.5, feuille=feuille(C), sombre=nom == "sombre")
    app.setProperty("cimes_polices", True)            # (chargées une fois : inutile à chaque changement de thème)
    if app.property("cimes_police") is None:
        app.setProperty("cimes_police", app.font())
    if choix not in THEMES and hasattr(hints, "unsetColorScheme"):
        hints.unsetColorScheme()                      # (rendre la main au système : il annoncera ses changements)
    interface_kit.installer_dialogues_fichiers()
    # Windows remet ses polices aux listes et aux menus quand le thème change : la nôtre, tout de suite puis une fois
    # l'annonce du système passée
    from PyQt6 import QtCore
    app.setFont(app.property("cimes_police"))
    QtCore.QTimer.singleShot(0, lambda: app.setFont(app.property("cimes_police")))
    return nom
