#!/usr/bin/env python3
"""Lanceur de Cimes — simulateur de domaines skiables.

    python run.py              ouvre le lanceur (choix de la station, démarrage du moteur 3D)
    python run.py --version    affiche la version
    python run.py --check      vérifie que l'application et ses dépendances se chargent

Branchement du kit des applications : rapports d'incident (plantage Python, crash natif, gel),
accord demandé au premier lancement, vérification silencieuse des mises à jour.
"""
import argparse
import os
import sys
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)) or ".")

NOM = "Cimes"
_fichier_faulthandler = None


def _dossier_donnees() -> Path:
    """Données hors du dossier d'installation : elles survivent aux mises à jour.

    Windows : %LOCALAPPDATA%\\Cimes ; macOS : ~/Library/Application Support/Cimes ;
    Linux : $XDG_STATE_HOME/Cimes (~/.local/state/Cimes). Depuis les sources : le dossier
    `_donnees` du dépôt. CIMES_DONNEES impose un dossier (tests).
    """
    impose = os.environ.get("CIMES_DONNEES")
    ici = Path(__file__).resolve().parent
    python = ici.parent / "python"
    installe = (python / "python.exe").exists() or (python / "bin" / "python3").exists()
    if impose:
        base = Path(impose)
    elif not installe:
        base = ici / "_donnees"
    elif sys.platform == "win32":
        base = Path(os.environ.get("LOCALAPPDATA", Path.home())) / NOM
    elif sys.platform == "darwin":
        base = Path.home() / "Library" / "Application Support" / NOM
    else:
        base = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local" / "state") / NOM
    try:
        base.mkdir(parents=True, exist_ok=True)
    except OSError:
        base = Path.home()
    return base


def _demarrer_rapports() -> None:
    dossier = _dossier_donnees()
    trace_native = dossier / "_crash_natif.log"
    # La trace de la session précédente est relevée AVANT de rouvrir le fichier :
    # l'ouverture en écriture le vide.
    try:
        import reporting
        from cimes_lanceur import __version__
        reporting.init(dossier, application="cimes", version=__version__)
        reporting.relever_crash_natif(trace_native)
        reporting.reprendre_file_en_fond()
    except Exception:
        pass
    try:
        import faulthandler
        global _fichier_faulthandler
        _fichier_faulthandler = open(trace_native, "w", encoding="utf-8")
        faulthandler.enable(file=_fichier_faulthandler, all_threads=True)
    except Exception:
        pass


def _demander_accord(win) -> None:
    try:
        import reporting
        from PyQt6 import QtWidgets
        premier = reporting.consentement() is None
        if premier:
            from cimes_lanceur.i18n import tr
            boite = QtWidgets.QMessageBox(win)
            boite.setWindowTitle(NOM)
            boite.setIcon(QtWidgets.QMessageBox.Icon.Question)
            boite.setText(tr("accord.titre"))
            boite.setInformativeText(tr("accord.texte"))
            oui = boite.addButton(tr("dlg.oui"), QtWidgets.QMessageBox.ButtonRole.AcceptRole)
            boite.addButton(tr("dlg.non"), QtWidgets.QMessageBox.ButtonRole.RejectRole)
            boite.exec()
            reporting.definir_consentement(boite.clickedButton() is oui)
            win.act_autoreport.setChecked(reporting.consentement() is True)
        reporting.signaler_demarrage(premier=premier)
    except Exception:
        pass


def _rapport_crash(exc: BaseException) -> None:
    """Une application fenêtrée n'a pas de console : sans ce filet, une erreur au démarrage
    fermerait le programme sans rien montrer."""
    import datetime
    import traceback
    texte = "".join(traceback.format_exception(type(exc), exc, exc.__traceback__))
    entete = f"{NOM} — erreur au démarrage — {datetime.datetime.now():%Y-%m-%d %H:%M:%S}\n"
    chemin = _dossier_donnees() / "cimes-erreur.log"
    try:
        with open(chemin, "a", encoding="utf-8") as fh:
            fh.write(entete + texte + "\n")
    except OSError:
        chemin = "(journal impossible à écrire)"
    sys.stderr.write(entete + texte)
    try:
        import reporting
        reporting.signaler_plantage(texte)
    except Exception:
        pass
    try:
        from PyQt6 import QtWidgets
        app = QtWidgets.QApplication.instance() or QtWidgets.QApplication([])  # noqa: F841
        from cimes_lanceur.i18n import tr
        QtWidgets.QMessageBox.critical(
            None, NOM, tr("demarrage.echec", erreur=f"{type(exc).__name__}: {exc}", chemin=chemin))
    except Exception:
        pass


def _verifier() -> int:
    """--check : l'application et ses dépendances se chargent (lancé par la construction des
    paquets avec l'interpréteur embarqué ; aucune fenêtre ne reste ouverte)."""
    os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
    try:
        from PyQt6 import QtWidgets
        app = QtWidgets.QApplication.instance() or QtWidgets.QApplication(sys.argv[:1])
        import interface_kit  # noqa: F401
        import reporting  # noqa: F401
        import updater  # noqa: F401
        from cimes_lanceur import coeur, fenetre, i18n, style  # noqa: F401
        style.appliquer(app)
        fen = fenetre.Fenetre(_dossier_donnees())
        # (ses fils de travail finis avant de rendre la main : sinon l'interpréteur plantait parfois à la sortie)
        fen.attendre_fils(30.0)
        fen.close()
        app.processEvents()
    except Exception as exc:  # noqa: BLE001
        print(f"ECHEC {type(exc).__name__}: {exc}", file=sys.stderr)
        return 1
    print("OK")
    return 0


def main() -> int:
    analyseur = argparse.ArgumentParser(prog="cimes", description="Cimes")
    analyseur.add_argument("--version", action="store_true")
    analyseur.add_argument("--check", action="store_true")
    args = analyseur.parse_args()
    from cimes_lanceur import __version__
    if args.version:
        print(f"{NOM} {__version__}")
        return 0
    if args.check:
        return _verifier()
    _demarrer_rapports()
    try:
        from PyQt6 import QtCore, QtWidgets
        from cimes_lanceur import fenetre, i18n, style
        app = QtWidgets.QApplication(sys.argv[:1])
        app.setApplicationName(NOM)
        app.setApplicationVersion(__version__)
        donnees = _dossier_donnees()
        reglages = QtCore.QSettings(str(donnees / "reglages.ini"), QtCore.QSettings.Format.IniFormat)
        choix = reglages.value("langue", "auto")
        i18n.definir_langue(None if choix == "auto" else choix)
        style.appliquer(app)
        # Verrou nommé lu par l'installeur Inno (AppMutex = <nom_fichier>EnCours).
        if sys.platform == "win32":
            try:
                import ctypes
                app._mutex_installeur = ctypes.windll.kernel32.CreateMutexW(None, False, f"{NOM}EnCours")
            except Exception:
                pass
        win = fenetre.Fenetre(donnees)
        win.show()
        QtCore.QTimer.singleShot(400, lambda: _demander_accord(win))
        QtCore.QTimer.singleShot(2500, win._check_update)
        QtCore.QTimer.singleShot(1200, win.charger_catalogue)
        return app.exec()
    except Exception as exc:  # noqa: BLE001
        _rapport_crash(exc)
        return 1


if __name__ == "__main__":
    sys.exit(main())
