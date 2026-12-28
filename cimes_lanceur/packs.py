"""Décors haute définition des stations : téléchargés à la demande, rangés hors de l'application.

Un décor (relief au mètre, photo aérienne, arbres : 0,8 à 1,7 Go) vit dans `<données>/packs_hd/<station>/`, sa version
(empreintes de ses parties) dans `<station>.version` à côté : un décor remis en ligne est proposé à la mise à jour. Les
mises à jour de l'application n'y touchent pas ; la désinstallation propose de le garder ou de l'effacer. La liste vient de la version
« packs-hd » du dépôt de distribution : un fichier `cimes-pack-hd-<station>.zip` par station, avec sa taille et son
empreinte SHA-256 annoncées par GitHub. Un décor de plus de 2 Gio (limite d'un fichier sur GitHub) est coupé en
parties `cimes-pack-hd-<station>.zip`, `….2.zip`, `….3.zip`… : chacune est une archive complète de quelques fichiers du
décor, vérifiée à part ; le décor n'est posé qu'une fois toutes vérifiées. (Les lanceurs d'avant les parties
ignorent `….2.zip` : leur nom n'est pas un identifiant de station.)

Rien n'est posé tant que l'empreinte n'est pas vérifiée, et le moteur revérifie ensuite chaque fichier contre le
bordereau signé du décor (`pack_hd.cimes`) : un décor altéré est refusé, le jeu tourne sans lui. Aucune panne n'empêche
de jouer.

Un téléchargement n'est jamais perdu (retour d'utilisateur du 27/12/2026 : « à la fin tu dis que c'est pas le bon ») :
une connexion coupée, même sans erreur, reprend seule où elle en était ; le fichier partiel porte l'empreinte de la
version qu'il contient, il n'est donc jamais complété par une autre ; la liste en ligne est relue avant de commencer et
dès qu'un fichier ne correspond plus ; un seul lanceur télécharge à la fois ; une pose empêchée (fichiers ouverts)
garde les archives vérifiées. Les échecs s'écrivent dans `<données>/decors.log`.
"""
from __future__ import annotations

import contextlib
import errno
import hashlib
import http.client
import json
import re
import shutil
import time
import urllib.error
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


ATTENTES_REPRISE = (1.0, 3.0, 8.0, 20.0, 30.0, 60.0)     # s, entre deux reprises de suite qui n'apportent rien
ATTENTES_POSE = (0.0, 0.5, 1.0, 2.0, 4.0, 8.0)          # s (un antivirus tient parfois les fichiers tout juste écrits)


class DecorChange(ValueError):
    """Le fichier en ligne n'est pas (ou plus) celui que la liste annonçait : la relire et recommencer."""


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
    # (même cascade de certificats que la mise à jour : magasin du système sans ses périmés, puis racines livrées)
    from reporting import ouvrir_url
    reponse = ouvrir_url(requete, timeout=delai)
    if not _url_sure(reponse.geturl()):
        reponse.close()
        raise ValueError("redirection refusée")
    return reponse


PARTIES_MAX = 8


def lire_catalogue(document: dict) -> dict:
    """{identifiant de station: {"url", "taille", "sha256", "parties": [{"url", "taille", "sha256"}, …]}} tiré de la
    réponse de l'API (seuls les décors sûrs et complets) ; « taille » est celle de toutes les parties."""
    parties: dict = {}
    for a in document.get("assets") or []:
        nom = str(a.get("name") or "")
        m = re.fullmatch(re.escape(PREFIXE) + r"(.+?)(?:\.([2-9]))?\.zip", nom)
        if not m:
            continue
        identifiant, rang = m.group(1), int(m.group(2) or 1)
        empreinte = str(a.get("digest") or "")
        taille, url = a.get("size"), str(a.get("browser_download_url") or "")
        if (IDENTIFIANT.fullmatch(identifiant) and re.fullmatch(r"sha256:[0-9a-f]{64}", empreinte)
                and isinstance(taille, int) and 0 < taille <= TAILLE_MAX and _url_sure(url)):
            parties.setdefault(identifiant, {})[rang] = {"url": url, "taille": taille, "sha256": empreinte[7:],
                                                         "date": str(a.get("updated_at") or "")}
    catalogue = {}
    for identifiant, rangs in parties.items():
        # (parties 1 à N sans trou, sinon le décor n'est pas proposé)
        if sorted(rangs) != list(range(1, len(rangs) + 1)) or len(rangs) > PARTIES_MAX:
            continue
        liste = [rangs[k] for k in sorted(rangs)]
        total = sum(p["taille"] for p in liste)
        if total <= TAILLE_MAX:
            catalogue[identifiant] = dict(liste[0], taille=total, parties=liste,
                                          version="+".join(p["sha256"] for p in liste),
                                          date=max(p["date"] for p in liste))
    return catalogue


ATTENTES = (0.0, 4.0, 15.0)                 # s avant chaque essai de lecture de la liste en ligne


def catalogue_insistant(arret=lambda: False, attentes=ATTENTES) -> dict | None:
    """Liste des décors, relue si le dépôt ne répond pas ; None après le dernier échec (ou si arret() devient vrai)."""
    for attente in attentes:
        fin = time.monotonic() + attente
        while time.monotonic() < fin:
            if arret():
                return None
            time.sleep(0.1)
        lu = catalogue()
        if lu is not None:
            return lu
    return None


def catalogue() -> dict | None:
    """Décors proposés en ligne (None si le dépôt ne répond pas : ce n'est pas « aucun décor »)."""
    depot = _depot()
    if not depot:
        return {}
    try:
        with _ouvrir(f"https://api.github.com/repos/{depot}/releases/tags/{ETIQUETTE}",
                     {"Accept": "application/vnd.github+json"}, 15.0) as r:
            return lire_catalogue(json.loads(r.read(4 << 20).decode("utf-8")))
    except (OSError, ValueError):
        return None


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


def _fiche(donnees: Path, identifiant: str) -> Path:
    """Version du décor posé, gardée à côté de son dossier (le moteur ne la lit pas)."""
    return dossier(donnees, identifiant).with_name(identifiant + ".version")


def a_jour(donnees: Path, identifiant: str, entree: dict) -> bool:
    """Le décor posé est-il celui que propose le catalogue ? Vrai dans le doute (rien à proposer).

    La fiche de version écrite à l'installation fait foi ; un décor posé par un lanceur plus ancien (sans fiche) est
    jugé à sa date de pose, comparée à la date de mise en ligne du décor."""
    if not installe(donnees, identifiant) or not entree.get("version"):
        return True
    try:
        fiche = json.loads(_fiche(donnees, identifiant).read_text(encoding="utf-8"))
        return fiche.get("version") == entree["version"]
    except (OSError, ValueError, AttributeError):
        pass
    try:
        from datetime import datetime
        en_ligne = datetime.fromisoformat(str(entree.get("date", "")).replace("Z", "+00:00")).timestamp()
        pose = (dossier(donnees, identifiant) / "pack_hd.cimes").stat().st_mtime
    except (OSError, ValueError):
        return True
    return pose >= en_ligne


def perimes(donnees: Path, catalogue: dict) -> list:
    """Identifiants des décors posés dont le catalogue propose une version plus récente."""
    return sorted(i for i, e in catalogue.items() if installe(donnees, i) and not a_jour(donnees, i, e))


def restants(donnees: Path, catalogue: dict) -> list:
    """Décors en ligne absents ou périmés : ceux déjà commencés d'abord, puis du plus petit au plus gros."""
    reste = [i for i, e in catalogue.items() if not installe(donnees, i) or not a_jour(donnees, i, e)]
    return sorted(reste, key=lambda i: (deja_recu(donnees, i, catalogue[i]) <= 0, catalogue[i]["taille"], i))


def place_pour(donnees: Path, catalogue: dict, identifiants: list) -> tuple[int, int]:
    """(octets qu'il faut, octets libres) pour poser ces décors l'un après l'autre : tous, plus le plus gros en double
    (son archive et son dossier sont là ensemble un moment), moins ce qui est déjà reçu."""
    tailles = [int(catalogue[i]["taille"]) for i in identifiants]
    faut = sum(tailles) + max(tailles, default=0) + (200 << 20) \
        - sum(deja_recu(donnees, i, catalogue[i]) for i in identifiants)
    base = racine_packs(donnees)
    while not base.exists() and base != base.parent:
        base = base.parent
    return faut, shutil.disk_usage(base).free


def taille_installee(donnees: Path, identifiant: str | None = None) -> int:
    """Octets occupés par un décor, ou par tous (identifiant None)."""
    base = dossier(donnees, identifiant) if identifiant else racine_packs(donnees)
    try:
        return sum(p.stat().st_size for p in base.rglob("*") if p.is_file())
    except OSError:
        return 0


def supprimer(donnees: Path, identifiant: str) -> None:
    cible = dossier(donnees, identifiant)
    for d in (cible, cible.with_name(cible.name + ".tmp"), cible.with_name(cible.name + ".ancien")):
        shutil.rmtree(d, ignore_errors=True)
    _fiche(donnees, identifiant).unlink(missing_ok=True)
    for p in cible.parent.glob(cible.name + ".zip.*"):
        p.unlink(missing_ok=True)


def abandonner(donnees: Path, identifiant: str) -> None:
    """Efface ce qui est déjà reçu d'un décor en pause ; le décor posé reste. OSError(« occupe ») si un autre lanceur télécharge."""
    cible = dossier(donnees, identifiant)
    with _seul(donnees):
        for p in cible.parent.glob(cible.name + ".zip.*"):
            p.unlink(missing_ok=True)


def _extraire(archive: Path, identifiant: str, provisoire: Path, premiere: bool = True, derniere: bool = True) -> None:
    """Pose les fichiers du décor à plat dans `provisoire` ; tout nom inattendu fait refuser l'archive. Les parties
    suivantes s'ajoutent à la première ; la dernière vérifie que le décor est complet."""
    if premiere:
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
            if not premiere and (provisoire / parties[-1]).exists():
                raise ValueError("archive inattendue")          # (une partie ne remplace pas une autre)
            with z.open(m) as source, open(provisoire / parties[-1], "wb") as sortie:
                shutil.copyfileobj(source, sortie, BLOC)
    if derniere and not ((provisoire / "relief.pnhd").is_file() and (provisoire / "pack_hd.cimes").is_file()):
        raise ValueError("décor incomplet")


def partiel(donnees: Path, identifiant: str, partie: dict) -> Path:
    """Fichier partiel d'une partie : son nom porte l'empreinte attendue (une autre version a un autre fichier)."""
    return dossier(donnees, identifiant).with_name(f"{identifiant}.zip.{partie['sha256'][:16]}.part")


def _taille(chemin: Path) -> int:
    try:
        return chemin.stat().st_size
    except OSError:
        return 0


def _anciens_partiels(donnees: Path, identifiant: str, entree: dict) -> list:
    """[(fichier partiel d'un lanceur jusqu'à 0.2.31, son nom d'aujourd'hui)] : ceux commencés après la mise en ligne de la
    version proposée (plus vieux, ils peuvent être d'une autre version : jamais repris)."""
    from datetime import datetime
    base = dossier(donnees, identifiant)
    trouves = []
    for k, p in enumerate(entree.get("parties") or [entree]):
        vieux = base.with_name(identifiant + (".zip.part" if k == 0 else f".zip.part{k + 1}"))
        try:
            st = vieux.stat()
            debut = getattr(st, "st_birthtime", st.st_ctime)
            if 0 < st.st_size <= p["taille"] and debut >= datetime.fromisoformat(p["date"].replace("Z", "+00:00")).timestamp():
                trouves.append((vieux, partiel(donnees, identifiant, p)))
        except (OSError, KeyError, ValueError):
            continue
    return trouves


def deja_recu(donnees: Path, identifiant: str, entree: dict) -> int:
    """Octets déjà reçus d'un décor commencé (0 : rien à reprendre)."""
    liste = entree.get("parties") or [entree]
    vieux = {neuf: _taille(v) for v, neuf in _anciens_partiels(donnees, identifiant, entree)}
    total = 0
    for p in liste:
        chemin = partiel(donnees, identifiant, p)
        total += min(int(p["taille"]), _taille(chemin) or vieux.get(chemin, 0))
    return total


def _patienter(duree: float, arret) -> None:
    fin = time.monotonic() + duree
    while True:
        if arret is not None and arret():
            raise Arret()
        reste = fin - time.monotonic()
        if reste <= 0:
            return
        time.sleep(min(0.1, reste))


def _taille_annoncee(reponse) -> int | None:
    """Taille du fichier entier d'après la réponse (Content-Range d'une reprise, sinon Content-Length)."""
    entetes = getattr(reponse, "headers", None) or {}
    if reponse.status == 206:
        m = re.search(r"/(\d+)\s*$", str(entetes.get("Content-Range") or ""))
        return int(m.group(1)) if m else None
    brut = str(entetes.get("Content-Length") or "")
    return int(brut) if brut.isdigit() else None


def _telecharger(partie: dict, chemin: Path, progres=None, arret=None) -> None:
    """Amène `chemin` à la taille annoncée, en reprenant autant de fois qu'il faut. Une connexion fermée trop tôt ne lève
    pas d'erreur (lecture vide) : seule la taille atteinte dit que c'est fini."""
    taille = int(partie["taille"])
    sans_progres = 0
    while True:
        avant = _taille(chemin)
        if avant > taille:
            chemin.unlink()
            avant = 0
        if avant == taille:
            return
        fait = avant
        try:
            with _ouvrir(partie["url"], {"Range": f"bytes={fait}-"} if fait else None, 60.0) as r:
                if fait and r.status != 206:                  # (le serveur renvoie tout : on repart de zéro)
                    fait = 0
                annonce = _taille_annoncee(r)
                if annonce is not None and annonce != taille:
                    raise DecorChange("empreinte")            # (remplacé en ligne : vu tout de suite, pas à la fin)
                with open(chemin, "ab" if fait else "wb") as sortie:
                    while fait <= taille:
                        if arret is not None and arret():
                            raise Arret()
                        bloc = r.read(BLOC)
                        if not bloc:
                            break
                        sortie.write(bloc)
                        fait += len(bloc)
                        if progres is not None:
                            progres(min(fait, taille))
        except urllib.error.HTTPError as e:
            if e.code in (404, 410):
                raise DecorChange("empreinte") from e
            if e.code == 416:
                chemin.unlink(missing_ok=True)
        except (OSError, http.client.HTTPException) as e:
            if getattr(e, "errno", None) == errno.ENOSPC:
                raise OSError("place") from e
        if _taille(chemin) > avant:
            sans_progres = 0
        else:
            sans_progres += 1
            if sans_progres > len(ATTENTES_REPRISE):
                raise OSError("reseau")
        if _taille(chemin) != taille:
            _patienter(ATTENTES_REPRISE[max(0, sans_progres - 1)], arret)


def _empreinte(chemin: Path) -> str:
    somme = hashlib.sha256()
    with open(chemin, "rb") as f:
        for bloc in iter(lambda: f.read(BLOC), b""):
            somme.update(bloc)
    return somme.hexdigest()


@contextlib.contextmanager
def _seul(donnees: Path):
    """Un seul lanceur pose des décors à la fois (deux écrivaient dans le même fichier). Le verrou tombe avec le
    programme, même tué."""
    Path(donnees).mkdir(parents=True, exist_ok=True)
    with open(Path(donnees) / "decors.verrou", "a+b") as f:
        try:
            try:
                import msvcrt
                f.seek(0)
                msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
            except ImportError:
                import fcntl
                fcntl.flock(f.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError as e:
            raise OSError("occupe") from e
        yield


def _mettre_en_place(provisoire: Path, cible: Path) -> None:
    """Remplace le décor posé par le nouveau ; l'ancien n'est effacé qu'une fois le nouveau en place."""
    ancien = cible.with_name(cible.name + ".ancien")
    for k, attente in enumerate(ATTENTES_POSE):
        time.sleep(attente)
        try:
            shutil.rmtree(ancien, ignore_errors=True)
            if cible.exists():
                cible.replace(ancien)
            try:
                provisoire.replace(cible)
            except OSError:
                if ancien.exists() and not cible.exists():
                    ancien.replace(cible)
                raise
            shutil.rmtree(ancien, ignore_errors=True)
            return
        except OSError as e:
            if k == len(ATTENTES_POSE) - 1:
                raise OSError("pose") from e


def _noter(donnees: Path, texte: str) -> None:
    """Journal des échecs (100 derniers Kio), pour comprendre une panne après coup."""
    try:
        journal = Path(donnees) / "decors.log"
        ancien = journal.read_text(encoding="utf-8")[-100_000:] if journal.is_file() else ""
        journal.write_text(ancien + time.strftime("%Y-%m-%d %H:%M:%S ") + texte + "\n", encoding="utf-8")
    except (OSError, ValueError):
        pass


def installer(donnees: Path, identifiant: str, entree: dict, progres=None, arret=None, relire=None) -> None:
    """Télécharge (reprises comprises), vérifie l'empreinte, décompresse et met en place. Lève une exception sinon.

    progres(octets_faits, octets_total, phase) avec phase « telechargement », « verification » ou « pose » ;
    arret() rendant vrai interrompt le téléchargement (Arret), le fichier partiel restant pour la reprise ;
    relire() rend la liste en ligne du moment (ou None) : consultée avant de commencer, puis si un fichier ne
    correspond pas, auquel cas le décor est repris une fois avec la liste fraîche.
    OSError : « place », « occupe », « pose » ou « reseau » ; ValueError : « empreinte » ou « archive ».
    """
    def fraiche(e):
        lu = relire() if relire is not None else None
        return (lu or {}).get(identifiant, e)

    dossier(donnees, identifiant)                       # (identifiant contrôlé avant tout)
    with _seul(donnees):
        entree = fraiche(entree)
        repris = False
        while True:
            try:
                return _installer(donnees, identifiant, entree, progres, arret)
            except DecorChange as e:
                nouvelle = fraiche(entree)
                change = nouvelle.get("version", nouvelle.get("sha256")) != entree.get("version", entree.get("sha256"))
                _noter(donnees, f"{identifiant} : {e.__cause__ or 'empreinte différente'} ; liste changée : {change}")
                if relire is None or repris:
                    raise
                entree, repris = nouvelle, True
            except (OSError, ValueError) as e:
                _noter(donnees, f"{identifiant} : {e} ({e.__cause__!r})")
                raise


def _installer(donnees: Path, identifiant: str, entree: dict, progres, arret) -> None:
    cible = dossier(donnees, identifiant)
    cible.parent.mkdir(parents=True, exist_ok=True)
    liste = entree.get("parties") or [entree]
    total = sum(int(p["taille"]) for p in liste)
    archives = [partiel(donnees, identifiant, p) for p in liste]
    for vieux, neuf in _anciens_partiels(donnees, identifiant, entree):
        if not neuf.exists():
            with contextlib.suppress(OSError):
                vieux.replace(neuf)
    for p in cible.parent.glob(identifiant + ".zip.*"):          # (restes d'une autre version)
        if p not in archives:
            p.unlink(missing_ok=True)
    if shutil.disk_usage(cible.parent).free + sum(map(_taille, archives)) < 2 * total + (200 << 20):
        raise OSError("place")
    avant = 0                                           # octets des parties déjà prêtes (barre de progression)
    for partie, archive in zip(liste, archives):
        taille = int(partie["taille"])
        _telecharger(partie, archive, None if progres is None else
                     (lambda fait, avant=avant: progres(avant + fait, total, "telechargement")), arret)
        if progres is not None:
            progres(avant + taille, total, "verification")
        if _empreinte(archive) != partie["sha256"]:
            archive.unlink(missing_ok=True)
            raise DecorChange("empreinte")
        avant += taille
    if progres is not None:
        progres(total, total, "pose")
    provisoire = cible.with_name(cible.name + ".tmp")
    try:
        try:
            for k, archive in enumerate(archives):
                _extraire(archive, identifiant, provisoire, premiere=k == 0, derniere=k == len(archives) - 1)
        except (ValueError, zipfile.BadZipFile) as e:   # (bonne empreinte, mauvais contenu : publication fautive)
            for archive in archives:
                archive.unlink(missing_ok=True)
            raise ValueError("archive") from e
        except OSError as e:                            # (les archives vérifiées restent : rien à retélécharger)
            raise OSError("place" if e.errno == errno.ENOSPC else "pose") from e
        _mettre_en_place(provisoire, cible)
    finally:
        shutil.rmtree(provisoire, ignore_errors=True)
    if entree.get("version"):
        with contextlib.suppress(OSError):              # (sans fiche, la date de pose fait foi)
            _fiche(donnees, identifiant).write_text(json.dumps({"version": entree["version"]}), encoding="utf-8")
    for archive in archives:
        with contextlib.suppress(OSError):
            archive.unlink(missing_ok=True)
