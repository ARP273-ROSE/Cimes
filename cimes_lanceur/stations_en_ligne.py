"""Stations tenues à jour par le lanceur : la version « stations » du dépôt de distribution porte un paquet signé par
station (`<identifiant>.cimes`) avec son empreinte SHA-256 annoncée par GitHub.

La mise à jour automatique de l'application ne transporte pas les stations (trop lourdes, exclues de l'archive de mise
à jour) : sans ce module, un paquet remis en ligne n'arrivait qu'avec l'installeur complet (retour d'essai du 11/12/2026,
Chamonix 0.2.10 : l'ancien paquet restait en place). Au démarrage, chaque station en ligne est comparée à celle qui
serait lancée (dossier de l'utilisateur d'abord, puis celles livrées avec l'application) ; une station absente ou
différente est téléchargée dans le dossier de l'utilisateur, posée seulement si sa taille et son empreinte sont celles
annoncées. Le lanceur revérifie ensuite sa signature comme celle de tout paquet. Aucune panne n'empêche de jouer.
"""
from __future__ import annotations

import hashlib
import json
import os
import re
from pathlib import Path

from . import packs

ETIQUETTE = "stations"
NOM = re.compile(r"^[a-z0-9][a-z0-9-]{0,62}\.cimes$")
TAILLE_MAX = 1 << 30                       # un paquet annoncé plus gros est ignoré
FICHE = "empreintes.json"                  # empreintes déjà calculées : {chemin: [taille, date ns, sha256]}


def lire_catalogue(document: dict) -> dict:
    """{nom de fichier: {"url", "taille", "sha256"}} tiré de la réponse de l'API (seuls les paquets sûrs)."""
    catalogue = {}
    for a in document.get("assets") or []:
        nom = str(a.get("name") or "")
        empreinte = str(a.get("digest") or "")
        taille, url = a.get("size"), str(a.get("browser_download_url") or "")
        if (NOM.fullmatch(nom) and re.fullmatch(r"sha256:[0-9a-f]{64}", empreinte) and isinstance(taille, int)
                and 0 < taille <= TAILLE_MAX and packs._url_sure(url)):
            catalogue[nom] = {"url": url, "taille": taille, "sha256": empreinte[7:]}
    return catalogue


def catalogue() -> dict:
    """Stations proposées en ligne ({} si le dépôt ne répond pas)."""
    depot = packs._depot()
    if not depot:
        return {}
    try:
        with packs._ouvrir(f"https://api.github.com/repos/{depot}/releases/tags/{ETIQUETTE}",
                           {"Accept": "application/vnd.github+json"}, 15.0) as r:
            return lire_catalogue(json.loads(r.read(4 << 20).decode("utf-8")))
    except (OSError, ValueError):
        return {}


def _sha256(chemin: Path) -> str:
    h = hashlib.sha256()
    with open(chemin, "rb") as f:
        for bloc in iter(lambda: f.read(packs.BLOC), b""):
            h.update(bloc)
    return h.hexdigest()


def empreinte(chemin: Path, fiche: dict) -> str:
    """SHA-256 du fichier, repris de la fiche tant que sa taille et sa date n'ont pas bougé."""
    st = chemin.stat()
    cle = str(chemin.resolve())
    connu = fiche.get(cle)
    if isinstance(connu, list) and len(connu) == 3 and connu[0] == st.st_size and connu[1] == st.st_mtime_ns:
        return str(connu[2])
    somme = _sha256(chemin)
    fiche[cle] = [st.st_size, st.st_mtime_ns, somme]
    return somme


def a_rafraichir(dossiers: list[Path], catalogue: dict, fiche: dict) -> list[str]:
    """Noms des stations en ligne absentes, ou différentes de celle qui serait lancée (premier dossier qui l'a)."""
    resultat = []
    for nom, entree in sorted(catalogue.items()):
        lance = next((Path(d) / nom for d in dossiers if (Path(d) / nom).is_file()), None)
        try:
            if lance is not None and lance.stat().st_size == entree["taille"] and empreinte(lance, fiche) == entree["sha256"]:
                continue
        except OSError:
            continue
        resultat.append(nom)
    return resultat


def telecharger(nom: str, entree: dict, dossier: Path, suivi=None) -> bool:
    """Pose `dossier/nom` si le paquet téléchargé a la taille et l'empreinte annoncées ; faux sinon (rien de posé).
    `suivi(nom, octets reçus, total)` est appelé au fil de l'eau."""
    if not NOM.fullmatch(nom):
        return False
    dossier.mkdir(parents=True, exist_ok=True)
    partiel = dossier / (nom + ".partiel")
    h = hashlib.sha256()
    n = 0
    try:
        with packs._ouvrir(entree["url"], delai=60.0) as r, open(partiel, "wb") as f:
            while True:
                bloc = r.read(packs.BLOC)
                if not bloc:
                    break
                n += len(bloc)
                if n > entree["taille"]:
                    raise ValueError("plus gros qu'annoncé")
                h.update(bloc)
                f.write(bloc)
                if suivi is not None:
                    suivi(nom, n, entree["taille"])
        if n != entree["taille"] or h.hexdigest() != entree["sha256"]:
            raise ValueError("empreinte différente")
        os.replace(partiel, dossier / nom)       # (refusé sous Windows si le moteur a la station ouverte : réessayé au prochain démarrage)
        return True
    except (OSError, ValueError):
        try:
            partiel.unlink()
        except OSError:
            pass
        return False


def rafraichir(dossiers: list[Path], donnees: Path, arret=lambda: False, suivi=None) -> list[str]:
    """Télécharge dans le premier dossier les stations en ligne absentes ou différentes ; noms de celles posées.
    `suivi(nom, reçus, total)` : 0 reçu quand elle est attendue, reçus = total une fois posée, −1 si elle n'est pas venue."""
    cat = catalogue()
    if not cat:
        return []
    chemin_fiche = Path(donnees) / FICHE
    try:
        fiche = json.loads(chemin_fiche.read_text(encoding="utf-8"))
        fiche = fiche if isinstance(fiche, dict) else {}
    except (OSError, ValueError):
        fiche = {}
    poses = []
    attendues = a_rafraichir(dossiers, cat, fiche)
    if suivi is not None:
        for nom in attendues:
            suivi(nom, 0, cat[nom]["taille"])
    for nom in attendues:
        if arret():
            break
        # (connexion coupée : trois essais, sinon au prochain démarrage)
        pose = any(not arret() and telecharger(nom, cat[nom], Path(dossiers[0]), suivi) for _ in range(3))
        if pose:
            poses.append(nom)
        if suivi is not None:
            suivi(nom, cat[nom]["taille"] if pose else -1, cat[nom]["taille"])
    try:
        chemin_fiche.write_text(json.dumps(fiche), encoding="utf-8")
    except OSError:
        pass
    return poses
