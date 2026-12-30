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
import re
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
    accueil_cimes(pns)
    attendre_ouverture(pns)
    reprise_en_main(pns)
    commandes_en_pause(pns)
    pupitre_lisible(pns)
    bouton_quitter(pns)
    pns.main()


def accueil_cimes(pns) -> None:
    """Arrivée comme dans les autres stations (retour d'utilisateur du 10/12/2026 : « pas l'écran où l'on choisit
    la rame, arriver dehors et prendre le funiculaire ») : plein écran, ni aide ni choix de rame, funiculaire en
    service automatique, skieur posé dehors dès que la vue 3D est là — l'écran de chargement de Cimes couvre
    l'attente. Le pupitre reste à portée (Tab, F9 pour conduire)."""
    from PyQt6.QtCore import QTimer

    init = pns.MainWindow.__init__

    def __init__(self, *a, **k):
        init(self, *a, **k)
        self._demarrer_agrandie = True
        QTimer.singleShot(0, lambda: _demarrer(self))

    def _demarrer(win):
        jeu = win.game
        win.showFullScreen()
        jeu._show_help = False
        ao = jeu.auto_ops
        ao.force_any_hours = True
        if not ao.enabled:
            ao.toggle()                 # (passe la simulation en marche : la rame tourne seule)
        minuterie = QTimer(win)
        debut = [0]

        def _guetter():
            debut[0] += 1
            pont = jeu._godot_bridge
            pret = pont is not None and pont.is_running() and jeu._cabin_view_state == 2
            if pret and not jeu._skieur and jeu.state.mode == pns.MODE_RUN:
                jeu.basculer_skieur()
            if jeu._skieur or debut[0] > 600:          # (5 min au plus)
                minuterie.stop()

        minuterie.timeout.connect(_guetter)
        minuterie.start(500)

    pns.MainWindow.__init__ = __init__


ATTENTE_MAX_S = 660.0        # écran de chargement levé au plus tard à dix minutes (cimes/porte.gd)


def attendre_ouverture(pns) -> None:
    """Tant que l'écran de chargement couvre la vue 3D (message « jeu_ouvert » du moteur), le funiculaire reste à quai et
    aucun son ne sort : l'automate, la simulation et les annonces attendent (retour d'utilisateur : « on entend les sons du
    funi alors qu'on a l'écran de chargement, et quand c'est chargé le funi est déjà parti »)."""
    import time

    etat = {"ouvert": False, "debut": time.monotonic(), "niveau": pns.niveau_volume_general()}
    pns._cimes_ouverture = etat
    regler = pns.regler_volume_general

    def regler_volume_general(niveau):
        """Le niveau demandé est retenu ; rien ne sonne avant l'ouverture."""
        n = regler(niveau)
        if not etat["ouvert"]:
            pns._VOLUME_GENERAL[0] = 0.0
            for sortie in list(pns._SORTIES_AUDIO):
                try:
                    sortie.setVolume(sortie.volume())
                except RuntimeError:          # objet Qt déjà détruit
                    pass
        return n

    pns.regler_volume_general = regler_volume_general
    regler_volume_general(etat["niveau"])

    def ouvrir():
        if not etat["ouvert"]:
            etat["ouvert"] = True
            regler_volume_general(pns.niveau_volume_general())

    etat["ouvrir"] = ouvrir

    def retenu():
        if not etat["ouvert"] and time.monotonic() - etat["debut"] > ATTENTE_MAX_S:
            ouvrir()
        return not etat["ouvert"]

    tick = pns.AutoOps.tick
    pns.AutoOps.tick = lambda self, dt: None if retenu() else tick(self, dt)
    pas = pns.Physics.step
    pns.Physics.step = lambda self, dt, *a, **k: None if retenu() else pas(self, dt, *a, **k)
    jouer = pns.SoundSystem.play
    pns.SoundSystem.play = lambda self, *a, **k: None if retenu() else jouer(self, *a, **k)
    message = pns.GameWidget._message_3d

    def _message_3d(self, m):
        if "jeu_ouvert" in m:
            if m["jeu_ouvert"] is True:
                ouvrir()
            return
        message(self, m)

    pns.GameWidget._message_3d = _message_3d


def reprise_en_main(pns) -> None:
    """En service AUTO, un bouton de conduite du funiculaire agit : la conduite passe en manuel, comme au pupitre des
    remontées. Le programme les ignorait sans rien dire, et Cimes met AUTO en marche d'office : ARRÊT, FREIN, URGENCE,
    PORTES étaient morts depuis la 0.2.10 (retour d'utilisateur : « les boutons arrêt sont figés »)."""
    from PyQt6.QtCore import Qt

    Jeu = pns.GameWidget
    # (au clavier, seulement ce qui arrête : une lettre au hasard ne coupe pas le service)
    ARRETS = {int(k) for k in (Qt.Key.Key_Space, Qt.Key.Key_3, Qt.Key.Key_4)}

    def reprendre(jeu) -> None:
        jeu.auto_ops.toggle()
        pns.add_event(jeu.state, "ops", "Manual driving: automatic service off (X to resume it)",
                      "Conduite en manuel : service auto coupé (X pour le remettre)", "warn")

    def tenue(jeu, qk) -> bool:
        return jeu.auto_ops.enabled and int(qk) not in jeu.AUTO_OPS_META_KEYS

    clic = Jeu._clic_hud

    def _clic_hud(self, pos):
        if not any(r.contains(pos) for r, _a in self._zones_remontee):
            for rect, qk, _tenu in reversed(self._hit_zones):
                if rect.contains(pos):
                    if tenue(self, qk):
                        reprendre(self)
                    break
        return clic(self, pos)

    Jeu._clic_hud = _clic_hud
    cabine = Jeu._pupitre_3d
    arrets_cabine = {"rouge_1", "rouge_2"}

    def _pupitre_3d(self, nom, enfonce):
        if enfonce and self.auto_ops.enabled and (nom in arrets_cabine or nom in self._PUPITRE_TENUS
                                                  and tenue(self, self._PUPITRE_TENUS[nom])):
            reprendre(self)
        return cabine(self, nom, enfonce)

    Jeu._pupitre_3d = _pupitre_3d
    touche = Jeu.keyPressEvent

    def keyPressEvent(self, ev):                          # noqa: N802
        if (int(ev.key()) in ARRETS and not ev.isAutoRepeat() and self.auto_ops.enabled and not self._skieur
                and not self._show_annmenu and self.state.mode == pns.MODE_RUN):
            reprendre(self)
        touche(self, ev)

    Jeu.keyPressEvent = keyPressEvent


def commandes_en_pause(pns) -> None:
    """En PAUSE du funiculaire, la station continue de vivre : les boutons du pupitre d'une remontée partent quand même (ils
    n'étaient envoyés que simulation en marche)."""
    Jeu = pns.GameWidget
    commande = Jeu._commande_remontee

    def _commande_remontee(self, cmd, arg=None):
        commande(self, cmd, arg)
        pont = self._godot_bridge
        if self.state.mode != pns.MODE_RUN and pont is not None and pont.is_running():
            attente = self._remontee.a_envoyer()
            if attente:
                pont.send_state({"hb": 1, "remontee_cmd": attente})

    Jeu._commande_remontee = _commande_remontee


def pupitre_lisible(pns) -> None:
    """Pupitre : textes entiers (crans de vitesse, trajet), boutons au repos en clair et non en gris (on les croyait
    éteints), bouton indisponible qui dit pourquoi quand on le presse."""
    from PyQt6.QtCore import QRectF, Qt
    from PyQt6.QtGui import QColor, QFont, QFontMetricsF

    Jeu = pns.GameWidget
    REPOS = QColor(240, 245, 252)
    REPOS_CORPS = QColor(62, 84, 116)
    REPOS_URGENCE = QColor(150, 28, 28)
    dessin = Jeu._draw_button_direct

    def police(famille, corps, graisse, texte, largeur):
        """La police demandée, réduite s'il le faut pour que le texte tienne."""
        f = QFont(pns._cached_font(famille, corps, graisse))
        while corps > 6 and QFontMetricsF(f).horizontalAdvance(texte) > largeur:
            corps -= 0.5
            f.setPointSizeF(corps)
        return f

    def _draw_button_direct(self, p, x, y, w, h, label, on, on_color, dark_color, mushroom=False):
        # (au repos : un vrai bouton bleu-gris, l'arrêt d'urgence en rouge sombre ; allumé : sa couleur vive)
        dessin(self, p, x, y, w, h, "", True, on_color if on else (REPOS_URGENCE if mushroom else REPOS_CORPS),
               dark_color, mushroom)
        p.setFont(police("Segoe UI", 9, QFont.Weight.Bold, label, w - 6))
        p.setPen(pns._cached_pen(dark_color if on else REPOS))
        rt = QRectF(x, y + (h - 14) - 6, w, 16) if mushroom else QRectF(x, y, w, h)
        p.drawText(rt, int(Qt.AlignmentFlag.AlignCenter | Qt.TextFlag.TextDontClip), label)

    Jeu._draw_button_direct = _draw_button_direct
    bouton = Jeu._draw_button

    def _draw_button(self, p, x, y, w, h, label, *a, **k):
        poses = getattr(self, "_cimes_poses", None)
        if poses is not None:
            poses.append((QRectF(x, y, w, h), label))
        bouton(self, p, x, y, w, h, label, *a, **k)

    Jeu._draw_button = _draw_button
    hud = Jeu._draw_hud_remontee

    def _draw_hud_remontee(self, p, rect, compact=False):
        self._cimes_poses = []
        try:
            hud(self, p, rect, compact)
        finally:
            poses, self._cimes_poses = self._cimes_poses, None
        # boutons éteints (secours sans coupure, portes hors quai) : la commande part, le moteur la refuse et dit pourquoi
        eteints = {pns.T("BACKUP", "SECOURS"): ("cmd", "secours", None),
                   pns.T("OPEN DOORS", "OUVRIR PORTES"): ("cmd", "portes", "ouvrir"),
                   pns.T("CLOSE DOORS", "FERMER PORTES"): ("cmd", "portes", "fermer")}
        for r, label in poses:
            if label in eteints and not any(z.contains(r.center()) for z, _a in self._zones_remontee):
                self._zone_remontee(r, eteints[label])

    Jeu._draw_hud_remontee = _draw_hud_remontee
    import pupitre_remontee

    Modele = pupitre_remontee.ModeleRemontee
    affiche = Modele.d_affiche

    def d_affiche(self, maintenant=None):
        d = affiche(self, maintenant)
        if d and d.get("trajet"):
            # (une ligne de 358 px en chasse fixe : au-delà, la fin était coupée)
            t = str(d["trajet"])
            if len(t) > TRAJET_MAX:
                t = re.sub(r" \(sur [^)]*\)", "", t)          # (la longueur totale, d'abord)
                t = t.replace("Parcouru ", "Fait ").replace("arrivée dans ", "arrivée ")
            d["trajet"] = t if len(t) <= TRAJET_MAX else t[:TRAJET_MAX - 1] + "…"
        return d

    Modele.d_affiche = d_affiche
    recevoir = Jeu._recevoir_remontee

    def _recevoir_remontee(self, d, octets=0):
        avant = dict(self._remontee._evts_vus)
        recevoir(self, d, octets)
        if not isinstance(d, dict) or str(d.get("id")) not in avant:
            return
        import time
        vu = avant[str(d["id"])]
        for e in d.get("evts") or []:
            if isinstance(e, (list, tuple)) and len(e) >= 4 and int(e[0]) > vu and str(e[2]) == "alerte":
                # (le refus s'affiche au bas du pupitre, pas seulement dans le journal)
                self._remontee.pique = (None, str(e[3]), str(e[3]), str(d.get("nom", "")), time.monotonic())
                self._remontee.version += 1

    Jeu._recevoir_remontee = _recevoir_remontee


TRAJET_MAX = 52              # caractères


def bouton_quitter(pns) -> None:
    """QUITTER sur la barre de la vue 3D : ferme le programme et rend la main au lanceur de Cimes, comme le
    bouton QUITTER des autres stations."""
    Barre = pns.BarrePleinCadre
    Barre.CLES = (*Barre.CLES, "quitter")
    maj = Barre.maj

    def _maj(self, etat):
        neuf = etat != self._vu
        maj(self, etat)
        if neuf and "quitter" in self._boutons:
            self._boutons["quitter"].regler(pns.T("QUIT", "QUITTER"), "",
                                            pns.T("Back to the Cimes launcher", "Retour au lanceur de Cimes"))

    Barre.maj = _maj
    bouton = pns.GameWidget._bouton_plein_cadre

    def _bouton(self, cle):
        if cle == "quitter":
            self.window().close()
            return
        bouton(self, cle)

    pns.GameWidget._bouton_plein_cadre = _bouton


if __name__ == "__main__":
    main()
