"""Pont entre le lanceur et les programmes de Cimes : l'outil `cimes` (cœur Rust) et le moteur 3D.

Le lanceur ne décode jamais un paquet lui-même : il demande à l'outil, qui est le même cœur
que celui du moteur. Un paquet refusé ici le serait aussi là-bas, pour la même raison.

Sécurité des appels : toujours une liste d'arguments (jamais de ligne de commande composée),
un délai, une sortie bornée, et le chemin du paquet passé tel quel après les options.
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from dataclasses import dataclass, field
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
SORTIE_MAX = 4 << 20          # un résumé de paquet tient en quelques kilo-octets
DELAI = 120                   # secondes : ouvrir 2 Gio sur un disque lent


def _exe(nom: str) -> str:
    return nom + (".exe" if sys.platform == "win32" else "")


def cles_publiques() -> list[str]:
    """Clés publiques (Base64) admises pour les paquets de station."""
    try:
        donnees = json.loads((RACINE / "cles_paquets.json").read_text(encoding="utf-8"))
        return [c["base64"] for c in donnees["cles"]]
    except (OSError, ValueError, KeyError, TypeError):
        return []


def trouver_outil() -> Path | None:
    """L'outil `cimes` : variable CIMES_OUTIL, paquet installé, puis compilation locale."""
    candidats = [os.environ.get("CIMES_OUTIL"), RACINE / "bin" / _exe("cimes"),
                 RACINE / "target" / "release" / _exe("cimes")]
    for c in candidats:
        if c and Path(c).is_file():
            return Path(c)
    return None


def trouver_moteur() -> list[str] | None:
    """Commande du moteur 3D : exécutable exporté s'il existe, sinon Godot sur le projet."""
    exporte = os.environ.get("CIMES_MOTEUR")
    if exporte and Path(exporte).is_file():
        return [exporte]
    dossier = RACINE / "moteur_exporte"
    for nom in (_exe("cimes_3d"), "cimes_3d.x86_64", "cimes_3d.arm64",
                "Cimes3D.app/Contents/MacOS/Cimes3D"):
        if (dossier / nom).is_file():
            return [str(dossier / nom)]
    godot = shutil.which("godot") or shutil.which("godot4")
    if godot and (RACINE / "moteur" / "project.godot").is_file():
        return [godot, "--path", str(RACINE / "moteur")]
    return None


def _appeler(arguments: list[str]) -> dict:
    """Lance l'outil et rend son JSON. Toute anomalie devient {"ok": False, "code": …}."""
    outil = trouver_outil()
    if outil is None:
        return {"ok": False, "code": "outil_absent"}
    options = {}
    if sys.platform == "win32":
        options["creationflags"] = 0x08000000      # CREATE_NO_WINDOW : pas de console fugitive
    try:
        fait = subprocess.run([str(outil), *arguments], capture_output=True, timeout=DELAI,
                              check=False, stdin=subprocess.DEVNULL, **options)
    except subprocess.TimeoutExpired:
        return {"ok": False, "code": "delai"}
    except OSError:
        return {"ok": False, "code": "outil_absent"}
    if len(fait.stdout) > SORTIE_MAX:
        return {"ok": False, "code": "format"}
    try:
        resultat = json.loads(fait.stdout.decode("utf-8"))
    except (ValueError, UnicodeDecodeError):
        return {"ok": False, "code": "format"}
    if not isinstance(resultat, dict):
        return {"ok": False, "code": "format"}
    if fait.returncode != 0:
        resultat.setdefault("ok", False)
        resultat.setdefault("code", "format")
    return resultat


def profil_machine() -> dict:
    """Relevé de la machine par le cœur ({} si l'outil manque)."""
    r = _appeler(["hote"])
    if "hote" not in r:
        return {}
    # (le cœur ne lit la mémoire que sous Linux : « mémoire inconnue » sur un PC Windows de 64 Gio, 11/12/2026)
    if isinstance(r["hote"], dict) and not r["hote"].get("memoire_mio"):
        mio = memoire_mio()
        if mio:
            r["hote"]["memoire_mio"] = mio
    return r


def memoire_mio() -> int:
    """Mémoire vive installée, en Mio, lue par le système (0 si on ne sait pas)."""
    try:
        if sys.platform == "win32":
            import ctypes

            class _Etat(ctypes.Structure):
                _fields_ = [("dwLength", ctypes.c_ulong), ("dwMemoryLoad", ctypes.c_ulong),
                            ("ullTotalPhys", ctypes.c_ulonglong), ("ullAvailPhys", ctypes.c_ulonglong),
                            ("ullTotalPageFile", ctypes.c_ulonglong), ("ullAvailPageFile", ctypes.c_ulonglong),
                            ("ullTotalVirtual", ctypes.c_ulonglong), ("ullAvailVirtual", ctypes.c_ulonglong),
                            ("ullAvailExtendedVirtual", ctypes.c_ulonglong)]

            etat = _Etat()
            etat.dwLength = ctypes.sizeof(_Etat)
            if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(etat)):
                return int(etat.ullTotalPhys // (1024 * 1024))
            return 0
        if sys.platform == "darwin":
            sortie = subprocess.run(["sysctl", "-n", "hw.memsize"], capture_output=True, text=True, timeout=5)
            return int(sortie.stdout.strip()) // (1024 * 1024)
        with open("/proc/meminfo", encoding="utf-8") as f:
            for ligne in f:
                if ligne.startswith("MemTotal:"):
                    return int(ligne.split()[1]) // 1024
    except (OSError, ValueError, AttributeError, subprocess.SubprocessError):
        return 0
    return 0


@dataclass
class Station:
    """Un paquet de station trouvé sur le disque, avec le verdict du cœur."""
    chemin: Path
    ok: bool = False
    code: str = ""                 # code d'erreur stable si ok est faux
    signe: bool = False
    identifiant: str = ""
    nom: dict = field(default_factory=dict)
    version: str = ""
    pays: str = ""
    lignes: int = 0
    vehicules: int = 0
    pylones: int = 0
    taille: int = 0
    relief: dict | None = None
    origine: dict | None = None    # latitude et longitude du repère : sert à trouver le massif
    credits: list = field(default_factory=list)
    refusees: list = field(default_factory=list)

    def nom_affiche(self, langue: str) -> str:
        return self.nom.get(langue) or self.nom.get("en") or self.chemin.stem


def verifier(chemin: Path, developpement: bool = False) -> Station:
    """Fait ouvrir le paquet par le cœur : structure, signature, empreintes, puis décodage."""
    arguments = ["paquet", "verifier"]
    for cle in cles_publiques():
        arguments += ["--cle-publique", cle]
    if developpement:
        arguments.append("--dev")
    # « -- » n'existe pas dans l'outil : le chemin est rendu absolu, il ne peut donc pas
    # commencer par un tiret et être pris pour une option.
    r = _appeler([*arguments, str(Path(chemin).resolve())])
    s = Station(chemin=Path(chemin))
    if not r.get("ok"):
        s.code = str(r.get("code") or "format")
        return s
    try:
        d = r["station"]
        s.ok, s.signe = True, bool(r["signe"])
        s.identifiant, s.nom = str(d["id"]), dict(d["nom"])
        s.version, s.pays = str(d["version"]), str(d["pays"])
        s.credits = list(d.get("credits") or [])
        s.origine = d.get("origine") if isinstance(d.get("origine"), dict) else None
        s.lignes, s.vehicules, s.pylones = int(r["lignes"]), int(r["vehicules"]), int(r["pylones"])
        s.taille, s.relief = int(r["taille"]), r.get("relief")
        s.refusees = list(r.get("refusees") or [])
    except (KeyError, TypeError, ValueError):
        return Station(chemin=Path(chemin), code="format")
    return s


FICHE_CONNUES = "stations_connues.json"      # ce que l'on affichait la dernière fois, le temps de tout revérifier


def lire_connues(donnees: Path) -> dict:
    """{nom de fichier: {"id", "nom", "pays", "origine", "lignes"}} d'après la dernière vérification.

    Sert SEULEMENT à afficher la liste tout de suite, déjà rangée : une station n'est lançable qu'une fois son paquet
    revérifié par le cœur, à chaque ouverture."""
    try:
        d = json.loads((Path(donnees) / FICHE_CONNUES).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return {str(k): v for k, v in d.items() if isinstance(v, dict) and isinstance(v.get("nom"), dict)} if isinstance(d, dict) else {}


def ecrire_connues(donnees: Path, stations) -> None:
    fiche = {s.chemin.name: {"id": s.identifiant, "nom": s.nom, "pays": s.pays, "origine": s.origine, "lignes": s.lignes}
             for s in stations if s.ok}
    try:
        (Path(donnees) / FICHE_CONNUES).write_text(json.dumps(fiche, ensure_ascii=False), encoding="utf-8")
    except OSError:
        pass


def en_attente(chemin: Path, connues: dict) -> Station:
    """Station pas encore vérifiée, avec le nom et le rangement connus de la fois précédente."""
    s = Station(chemin=Path(chemin), code="verification")
    c = connues.get(s.chemin.name)
    if c:
        try:
            s.identifiant, s.nom, s.pays = str(c["id"]), {str(k): str(v) for k, v in c["nom"].items()}, str(c["pays"])
            s.origine, s.lignes = c.get("origine"), int(c.get("lignes") or 0)
        except (KeyError, TypeError, ValueError):
            return Station(chemin=Path(chemin), code="verification")
    return s


def lister(dossiers: list[Path]) -> list[Path]:
    """Paquets `.cimes` des dossiers donnés, sans doublon de nom (le premier dossier l'emporte)."""
    vus: dict[str, Path] = {}
    for dossier in dossiers:
        try:
            fichiers = sorted(p for p in Path(dossier).glob("*.cimes") if p.is_file())
        except OSError:
            continue
        for p in fichiers:
            vus.setdefault(p.name, p)
    return list(vus.values())


def commande_moteur(station: Path, langue: str, developpement: bool = False,
                    packs: Path | None = None) -> list[str] | None:
    """Ligne de commande complète du moteur pour cette station (None si le moteur manque)."""
    moteur = trouver_moteur()
    if moteur is None:
        return None
    # plein écran d'entrée, comme un jeu (F11 pour revenir en fenêtre)
    arguments = [f"--station={Path(station).resolve()}", f"--langue={langue}", "--depart=domaine"]
    if developpement:
        arguments.append("--dev")
    if packs is not None and Path(packs).is_dir():
        # décors haute définition : le moteur y cherche le dossier au nom de la station
        arguments.append(f"--pack-hd={Path(packs).resolve()}")
    programme = programme_pc(station)
    if programme is not None:
        # station à funiculaire : le programme PC (pupitre, boutons, physique à part) pilote le moteur
        os.environ["CIMES_PP_MOTEUR"] = json.dumps(moteur)
        return [*programme, *arguments]
    return [*moteur, "--fullscreen", "--", *arguments]


## Stations conduites d'office depuis le programme PC du Simulateur Perce-Neige : aucune, Tignes se joue comme les autres
## (le pupitre du funiculaire est dans le moteur, scripts/pupitre_funiculaire.gd).
STATIONS_PROGRAMME_PC: frozenset[str] = frozenset()
## Stations où ce programme reste disponible avec CIMES_PROGRAMME_PC=1.
STATIONS_FUNICULAIRE = frozenset({"tignes-val-disere"})


def programme_pc(station: Path) -> list[str] | None:
    """Commande du programme PC pour cette station, None si elle se joue dans le moteur seul.

    CIMES_PROGRAMME_PC=1 garde l'ancien chemin pour une station à funiculaire, 0 le coupe partout."""
    choix = os.environ.get("CIMES_PROGRAMME_PC")
    if choix == "0" or Path(station).stem not in (STATIONS_FUNICULAIRE if choix == "1" else STATIONS_PROGRAMME_PC):
        return None
    lanceur = RACINE / "programme_pc" / "lancer.py"
    sources = Path(os.environ.get("CIMES_PP_SOURCES") or RACINE / "programme_pc" / "perce_neige")
    if not (lanceur.is_file() and (sources / "perce_neige_sim.py").is_file()):
        return None
    return [sys.executable, str(lanceur)]
