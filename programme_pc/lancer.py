"""Programme PC des stations à funiculaire : le pupitre Qt du Simulateur Perce-Neige (boutons, mise en page,
physique dans son propre processus) qui pilote le moteur 3D de Cimes, avec toute la station et son décor HD.

Le lanceur de Cimes l'appelle à la place du moteur seul :
    python programme_pc/lancer.py --station=X.cimes [--pack-hd=DOSSIER] [--langue=fr]
La commande du moteur arrive par la variable CIMES_PP_MOTEUR (liste JSON : exécutable exporté, ou Godot et le
projet en développement). Le programme garde ses données à part de celles du Simulateur Perce-Neige installé, et
ne cherche aucune mise à jour de son côté : c'est Cimes qui se met à jour.
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ICI = Path(__file__).resolve().parent
# (posé à la fabrication ; en développement, CIMES_PP_SOURCES désigne une copie faite par outils/vendre_programme_pc.sh)
PN = Path(os.environ["CIMES_PP_SOURCES"]) if os.environ.get("CIMES_PP_SOURCES") else ICI / "perce_neige"
ARGS_CIMES = ("--station=", "--pack-hd=", "--langue=", "--depart=", "--dev")


def dossier_donnees() -> Path:
    """Données propres au programme PC de Cimes (base d'exploitation, réglages, rapports)."""
    if sys.platform == "win32":
        base = Path(os.environ.get("LOCALAPPDATA") or Path.home() / "AppData" / "Local") / "Cimes"
    elif sys.platform == "darwin":
        base = Path.home() / "Library" / "Application Support" / "Cimes"
    else:
        base = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local" / "share") / "Cimes"
    d = base / "programme_pc"
    d.mkdir(parents=True, exist_ok=True)
    return d


def separer(argv: list[str]) -> tuple[list[str], list[str]]:
    """(arguments pour le moteur de Cimes, arguments laissés au programme PC)."""
    cimes = [a for a in argv if a.startswith(ARGS_CIMES)]
    return cimes, [a for a in argv if a not in cimes]


def commande_moteur() -> list[str]:
    try:
        cmd = json.loads(os.environ.get("CIMES_PP_MOTEUR", "[]"))
    except ValueError:
        cmd = []
    if not isinstance(cmd, list) or not cmd or not all(isinstance(c, str) for c in cmd):
        raise SystemExit("CIMES_PP_MOTEUR absent : le programme PC se lance depuis le lanceur de Cimes")
    return cmd


def brancher(args_cimes: list[str], moteur: list[str]) -> None:
    """Le pont du programme PC lance le moteur de Cimes, en mode client, sur la station choisie."""
    import godot_bridge

    G = godot_bridge.GodotBridge
    args_utilisateur = G._args_utilisateur

    def _resolve_command(self, engine_args=None):
        eng = [*self._platform_engine_args(), *(engine_args or [])]
        # (le pack HD du Simulateur Perce-Neige ne couvre que son domaine : celui de Cimes le remplace)
        propres = [a for a in args_utilisateur(self) if not a.startswith("--pack-hd=")]
        self.pack_en_service = any(a.startswith("--pack-hd=") for a in args_cimes)
        return [*moteur[:1], *eng, *moteur[1:], "--", "--client", f"--port={self.port}",
                f"--quality={self.qualite_effective()}", f"--jeton={self.jeton}", *propres, *args_cimes]

    G._resolve_command = _resolve_command
    # pas de dossier de pack pour le pont : le pack HD de Cimes passe par --pack-hd ; celui du Simulateur
    # Perce-Neige (820 Mo, son seul domaine) n'est ni proposé, ni téléchargé (essai du 10/12/2026 : il doublait)
    G.donnees = property(lambda self: None, lambda self, v: None)
    if sys.platform == "win32":
        # le pont n'embarque qu'une fenêtre titrée « Perce-Neige » : celle du moteur de Cimes s'appelle « Cimes »
        # (essai du 10/12/2026 : vue 3D restée à part)
        godot_bridge._enum_hwnd_for_pid = _fenetre_du_moteur


def _fenetre_du_moteur(pid: int) -> int | None:
    """Fenêtre visible de premier niveau du processus `pid` titrée « Cimes » ou « Perce-Neige » (la dernière)."""
    import ctypes
    import ctypes.wintypes as wt

    user32 = ctypes.windll.user32
    rappel = ctypes.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)
    trouvees: list[int] = []

    def _cb(hwnd, _l):
        if not user32.IsWindowVisible(hwnd):
            return True
        p = wt.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(p))
        if p.value == pid:
            n = user32.GetWindowTextLengthW(hwnd)
            if n > 0:
                buf = ctypes.create_unicode_buffer(n + 1)
                user32.GetWindowTextW(hwnd, buf, n + 1)
                if "Cimes" in buf.value or "Perce-Neige" in buf.value:
                    trouvees.append(hwnd)
        return True

    user32.EnumWindows(rappel(_cb), 0)
    return trouvees[-1] if trouvees else None


def main() -> None:
    args_cimes, reste = separer(sys.argv[1:])
    moteur = commande_moteur()
    sys.argv = [str(PN / "perce_neige_sim.py"), *reste]
    sys.path.insert(0, str(PN))
    brancher(args_cimes, moteur)
    import perce_neige_sim as pns

    donnees = dossier_donnees()
    pns._persistent_data_dir = lambda: donnees
    pns._writable_dir = lambda: donnees
    # mises à jour : celles de Cimes seulement (le programme embarqué ne se remplace pas lui-même)
    pns.MainWindow._bg_check_update = lambda self: None
    pns.GameWidget._offer_viewer_download = lambda self: None
    # rapports d'incident : l'accord se donne dans le lanceur de Cimes, pas une seconde fois ici
    pns._demander_accord_rapports = lambda *a, **k: None
    pns.main()


if __name__ == "__main__":
    main()
