"""Décors haute définition des stations : téléchargés à la demande, rangés hors de l'application.

Un décor (relief au mètre, photo aérienne, arbres : 0,8 à 1,7 Go) vit dans `<données>/packs_hd/<station>/`. Les mises
à jour n'y touchent pas ; la désinstallation propose de le garder ou de l'effacer. La liste vient de la version
« packs-hd » du dépôt de distribution : un fichier `cimes-pack-hd-<station>.zip` par station, avec sa taille et son
empreinte SHA-256 annoncées par GitHub.

Rien n'est posé tant que l'empreinte n'est pas vérifiée, et le moteur revérifie ensuite chaque fichier contre le
bordereau signé du décor (`pack_hd.cimes`) : un décor altéré est refusé, le jeu tourne sans lui. Un téléchargement
coupé reprend où il en était. Aucune panne n'empêche de jouer.
"""
from __future__ import annotations

import hashlib
import json
import re
import shutil
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
ETIQUETTE = "packs-hd"
PREFIXE = "cimes-pack-hd-"
HOTES = ("github.com", "api.github.com", "objects.githubusercontent.com", "release-assets.githubusercontent.com")
TAILLE_MAX = 8 << 30                       # un décor annoncé plus gros est ignoré
FICHIER_ADMIS = re.compile(r"^[a-z0-9_]{1,40}\.(pnhd|cimes|txt)$")
IDENTIFIANT = re.compile(r"^[a-z0-9][a-z0-9-]{0,62}$")
BLOC = 1 << 20


class Arret(Exception):
    """Téléchargement arrêté à la demande (le fichier partiel est gardé pour la reprise)."""


def _depot() -> str:
    try:
        depot = json.loads((RACINE / "kit.json").read_text(encoding="utf-8")).get("depot_distribution", "")
    except (OSError, ValueError):
        depot = ""
    return depot if re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", depot or "") else ""


def _url_sure(url: str) -> bool:
    u = urllib.parse.urlsplit(url)
    hote = (u.hostname or "").lower()
    return u.scheme == "https" and (hote in HOTES or hote.endswith(".githubusercontent.com"))


def _ouvrir(url: str, entetes: dict | None = None, delai: float = 30.0):
    if not _url_sure(url):
        raise ValueError("adresse refusée")
    requete = urllib.request.Request(url, headers={"User-Agent": "Cimes", **(entetes or {})})
    reponse = urllib.request.urlopen(requete, timeout=delai)
    if not _url_sure(reponse.geturl()):
        reponse.close()
        raise ValueError("redirection refusée")
    return reponse


def lire_catalogue(document: dict) -> dict:
    """{identifiant de station: {"url", "taille", "sha256"}} tiré de la réponse de l'API (seuls les décors sûrs)."""
    catalogue = {}
    for a in document.get("assets") or []:
        nom = str(a.get("name") or "")
        if not (nom.startswith(PREFIXE) and nom.endswith(".zip")):
            continue
        identifiant = nom[len(PREFIXE):-4]
        empreinte = str(a.get("digest") or "")
        taille, url = a.get("size"), str(a.get("browser_download_url") or "")
        if (IDENTIFIANT.fullmatch(identifiant) and re.fullmatch(r"sha256:[0-9a-f]{64}", empreinte)
                and isinstance(taille, int) and 0 < taille <= TAILLE_MAX and _url_sure(url)):
            catalogue[identifiant] = {"url": url, "taille": taille, "sha256": empreinte[7:]}
    return catalogue


def catalogue() -> dict:
    """Décors proposés en ligne ({} si le dépôt ne répond pas)."""
    depot = _depot()
    if not depot:
        return {}
    try:
        with _ouvrir(f"https://api.github.com/repos/{depot}/releases/tags/{ETIQUETTE}",
                     {"Accept": "application/vnd.github+json"}, 15.0) as r:
            return lire_catalogue(json.loads(r.read(4 << 20).decode("utf-8")))
    except (OSError, ValueError):
        return {}


def racine_packs(donnees: Path) -> Path:
    return Path(donnees) / "packs_hd"


def dossier(donnees: Path, identifiant: str) -> Path:
    if not IDENTIFIANT.fullmatch(identifiant or ""):
        raise ValueError("identifiant de station refusé")
    return racine_packs(donnees) / identifiant


def installe(donnees: Path, identifiant: str) -> bool:
    try:
        d = dossier(donnees, identifiant)
    except ValueError:
        return False
    return (d / "relief.pnhd").is_file() and (d / "pack_hd.cimes").is_file()


def taille_installee(donnees: Path, identifiant: str | None = None) -> int:
    """Octets occupés par un décor, ou par tous (identifiant None)."""
    base = dossier(donnees, identifiant) if identifiant else racine_packs(donnees)
    try:
        return sum(p.stat().st_size for p in base.rglob("*") if p.is_file())
    except OSError:
        return 0


def supprimer(donnees: Path, identifiant: str) -> None:
    cible = dossier(donnees, identifiant)
    for d in (cible, cible.with_name(cible.name + ".tmp")):
        shutil.rmtree(d, ignore_errors=True)
    cible.with_name(cible.name + ".zip.part").unlink(missing_ok=True)


def _extraire(archive: Path, identifiant: str, provisoire: Path) -> None:
    """Pose les fichiers du décor à plat dans `provisoire` ; tout nom inattendu fait refuser l'archive."""
    shutil.rmtree(provisoire, ignore_errors=True)
    provisoire.mkdir(parents=True)
    with zipfile.ZipFile(archive) as z:
        membres = [m for m in z.infolist() if not m.is_dir()]
        if not membres or len(membres) > 16 or sum(m.file_size for m in membres) > 2 * TAILLE_MAX:
            raise ValueError("archive inattendue")
        for m in membres:
            parties = m.filename.split("/")
            # « pack_hd/fichier » ou « pack_hd/<station>/fichier », rien d'autre
            if parties[0] != "pack_hd" or len(parties) not in (2, 3) or (len(parties) == 3 and parties[1] != identifiant) \
                    or not FICHIER_ADMIS.fullmatch(parties[-1]):
                raise ValueError("archive inattendue")
            with z.open(m) as source, open(provisoire / parties[-1], "wb") as sortie:
                shutil.copyfileobj(source, sortie, BLOC)
    if not ((provisoire / "relief.pnhd").is_file() and (provisoire / "pack_hd.cimes").is_file()):
        raise ValueError("décor incomplet")


def installer(donnees: Path, identifiant: str, entree: dict, progres=None, arret=None) -> None:
    """Télécharge (reprise comprise), vérifie l'empreinte, décompresse et met en place. Lève une exception sinon.

    progres(octets_faits, octets_total, phase) avec phase « telechargement », « verification » ou « pose » ;
    arret() rendant vrai interrompt le téléchargement (Arret), le fichier partiel restant pour la reprise.
    """
    cible = dossier(donnees, identifiant)
    cible.parent.mkdir(parents=True, exist_ok=True)
    partiel = cible.with_name(cible.name + ".zip.part")
    taille = int(entree["taille"])
    if shutil.disk_usage(cible.parent).free < 2 * taille + (200 << 20):
        raise OSError("place")
    fait = partiel.stat().st_size if partiel.is_file() else 0
    if fait > taille:
        partiel.unlink()
        fait = 0
    if fait < taille:
        with _ouvrir(entree["url"], {"Range": f"bytes={fait}-"} if fait else None, 60.0) as r:
            if fait and r.status != 206:                  # le serveur renvoie tout : on repart de zéro
                fait = 0
            with open(partiel, "ab" if fait else "wb") as sortie:
                while True:
                    if arret is not None and arret():
                        raise Arret()
                    bloc = r.read(BLOC)
                    if not bloc:
                        break
                    sortie.write(bloc)
                    fait += len(bloc)
                    if fait > taille:
                        break
                    if progres is not None:
                        progres(fait, taille, "telechargement")
    if progres is not None:
        progres(taille, taille, "verification")
    somme = hashlib.sha256()
    with open(partiel, "rb") as f:
        for bloc in iter(lambda: f.read(BLOC), b""):
            somme.update(bloc)
    if partiel.stat().st_size != taille or somme.hexdigest() != entree["sha256"]:
        partiel.unlink(missing_ok=True)
        raise ValueError("empreinte")
    if progres is not None:
        progres(taille, taille, "pose")
    provisoire = cible.with_name(cible.name + ".tmp")
    try:
        _extraire(partiel, identifiant, provisoire)
        shutil.rmtree(cible, ignore_errors=True)
        provisoire.replace(cible)
    finally:
        shutil.rmtree(provisoire, ignore_errors=True)
        partiel.unlink(missing_ok=True)
