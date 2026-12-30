#!/usr/bin/env python3
"""Contrôle d'une station avant publication : refuse (code 1) une station incomplète et dit ce qui manque.

    controler_station.py PAQUET.cimes [PAQUET …] [--releve DOSSIER] [--pack-hd DOSSIER | --archive ZIP …] [--reference PAQUET]
                         [--essais DOSSIER] [--json FICHIER] [--tableau]
    controler_station.py PAQUET.cimes --travaux DOSSIER --prefixe P      écrit les travaux du moteur à passer, sans rien contrôler

Suit docs/LISTE_NOUVELLE_STATION.md. Chaque point est « bon », « MANQUE » (la station est refusée), ou « à regarder » : ce que la
machine ne peut pas juger (une allure, un son, une valeur ESTIMÉE) n'est jamais dit bon.

Le paquet fait foi : c'est lui qui est lu, pas le dossier de fabrication. Le relevé (défaut : target/releves/<station>, seulement
lu) ne sert qu'à savoir d'où vient chaque valeur.
--pack-hd / --archive : décor haute définition ; mis en archives comme à la publication puis ouvert par l'extraction du lanceur.
--essais : journaux des bancs du moteur. Sans cette option, les points du moteur sont « à regarder » ; avec elle, un essai absent,
d'un autre paquet ou plus vieux que le paquet est un MANQUE.
Relevé modifié depuis la dernière publication : signalé, d'après les sommes laissées par « fabriquer_station.py sceller ».
Rien n'est écrit dans la station, rien ne passe par le réseau.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
import struct
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path

OUTILS = Path(__file__).resolve().parent
RACINE = OUTILS.parent
sys.path[:0] = [str(OUTILS), str(RACINE)]
import frontieres  # noqa: E402

DU_MOTEUR = "tignes-val-disere"          # station rangée dans le moteur
BON, MANQUE, REGARDER = "bon", "MANQUE", "à regarder"
FAMILLES = ("telesiege_debrayable", "telesiege_fixe", "telecabine", "teleski", "telepherique", "trois_s", "funitel", "funiculaire",
            "cremaillere", "tapis", "autre")          # ordre de Famille::TOUTES (crates/cimes-coeur/src/ligne.rs)
DEBRAYABLES = ("telesiege_debrayable", "telecabine", "trois_s", "funitel")
MANIFESTE_MAX = 4 << 20
PAQUET_MAX = 2 << 30
# villages : cases de 500 m d'au moins 25 bâtiments sur la carte, à moins de 2,5 km d'une gare, avec moins de 15 % de bâtiments en 3D
CASE, SERREE, PRES, PART = 500.0, 25, 2500.0, 0.15
FORET = (900.0, 1900.0)                  # altitudes où une vallée alpine est boisée, m
PRESQUE_VIDE = 0.1                       # densité d'arbres d'un pays face à celle du mieux fourni


# --- lecture des fichiers -----------------------------------------------------------------------------------------------------

def lire_paquet(chemin: Path) -> tuple[dict, dict]:
    """(descripteur de la station, {nom d'entrée: octets}) ; chaque entrée est vérifiée contre son empreinte."""
    if Path(chemin).stat().st_size > PAQUET_MAX:
        raise ValueError("paquet trop gros")
    b = Path(chemin).read_bytes()
    if b[:8] != b"CIMESPK\0" or len(b) < 80:
        raise ValueError("ce n'est pas un paquet Cimes")
    n = struct.unpack_from("<I", b, 12)[0]
    if n > MANIFESTE_MAX:
        raise ValueError("manifeste trop gros")
    m = json.loads(b[16:16 + n])
    o, entrees = 16 + n + 64, {}
    for e in m["entrees"]:
        c = b[o:o + e["taille"]]
        if len(c) != e["taille"] or hashlib.sha256(c).hexdigest() != e["sha256"]:
            raise ValueError("entrée abîmée : " + e["nom"])
        entrees[e["nom"]] = c
        o += e["taille"]
    return m["station"], entrees


def lire_lignes(b: bytes) -> dict:
    """{clé: remontée} de lignes.bin (cimes-coeur, ligne.rs : decoder)."""
    if b[:4] != b"CIML" or struct.unpack_from("<H", b, 4)[0] != 1:
        raise ValueError("lignes.bin : version inconnue")
    n, o, lignes = struct.unpack_from("<I", b, 6)[0], 10, {}
    for _ in range(n):
        d = {}
        for champ in ("cle", "nom", "type", "constructeur", "station", "quartier"):
            t = struct.unpack_from("<H", b, o)[0]
            d[champ] = b[o + 2:o + 2 + t].decode()
            o += 2 + t
        f, d["annee"], d["vitesse"], d["places"], d["debit"], d["espacement"], d["voie"], d["cable"], droite = struct.unpack_from("<BHfHffffB", b, o)
        o += 26
        d["famille"], d["sens_droite"] = FAMILLES[f], bool(droite)
        v = struct.unpack_from("<4dfI", b, o)
        o += 40
        d["aval"], d["amont"], d["altitude_aval"] = v[:2], v[2:4], v[4]
        p = struct.unpack_from("<%df" % (2 * v[5]), b, o)
        o += 8 * v[5]
        d["profil"] = list(zip(p[::2], p[1::2]))
        np, d["pylones"] = struct.unpack_from("<I", b, o)[0], []
        o += 4
        for _ in range(np):
            pd, ph, pe = struct.unpack_from("<ffB", b, o)
            o += 9
            for _ in range(2):
                o += 1 + 2 * b[o]
            d["pylones"].append((pd, ph, bool(pe)))
        lignes[d["cle"]] = d
    if o != len(b):
        raise ValueError("lignes.bin : octets en trop")
    return lignes


class Relief:
    """Relief à 25 m du paquet (relief/principal.bin)."""

    def __init__(self, b: bytes):
        if b[:4] != b"CIMR":
            raise ValueError("relief illisible")
        self.nx, self.nz, self.x0, self.z0, self.pas, self.base, self.quantum = struct.unpack_from("<IIddfff", b, 6)
        self.b, self.debut = b, 6 + 36

    def alt(self, x: float, z: float) -> float | None:
        j, i = round((x - self.x0) / self.pas), round((z - self.z0) / self.pas)
        if not (0 <= j < self.nx and 0 <= i < self.nz):
            return None
        return self.base + self.quantum * struct.unpack_from("<H", self.b, self.debut + 2 * (i * self.nx + j))[0]


SANS_EFFET = {"axe_carte", "source_dessin"}       # clés de service des outils, que le moteur n'a pas à lire


def bornes_batiments(source: Path = RACINE / "moteur" / "scripts" / "batiments_releves.gd") -> dict:
    """Les limites écrites dans le lecteur du moteur : lues là-bas, jamais recopiées."""
    t = source.read_text(encoding="utf-8")
    b = {n: eval(v, {"__builtins__": {}}) for n, v in re.findall(r"^const (TAILLE_MAX|BATIMENTS_MAX|ZONES_MAX|HORIZON_DM|TETE_BATI): int = ([0-9 *]+)", t, re.M)}
    pente = re.search(r"absi\(sa\) > (\d+) or absi\(sb\) > (\d+)", t)
    if len(b) != 5 or not pente or pente.group(1) != pente.group(2):
        raise SystemExit("batiments_releves.gd a changé : limites à relire dans outils/controler_station.py")
    return {**b, "PENTE": int(pente.group(1))}


def cles_cables(source: Path = RACINE / "moteur" / "cimes" / "porte.gd") -> set:
    """Les réglages de ligne que la porte du moteur sait lire (« cables ») : lus là-bas, jamais recopiés."""
    t = source.read_text(encoding="utf-8")
    debut = t.find("static func _cables(")
    fin = t.find("\n\n\n", debut)
    if debut < 0 or fin < 0:
        raise SystemExit("porte.gd a changé : lecture des réglages à revoir dans outils/controler_station.py")
    return set(re.findall(r'"([a-z0-9_]+)"', t[debut:fin])) | SANS_EFFET


def lire_batiments(b: bytes, lim: dict | None = None) -> tuple[list, list]:
    """(zones, centres) de batiments.bin ; ValueError avec la raison, là où le moteur refuserait TOUT le fichier (mêmes règles que
    BatimentsReleves._lire)."""
    lim = lim or bornes_batiments()
    fin = len(b)
    if fin < 16 or fin > lim["TAILLE_MAX"] or b[:4] != b"PNBR" or struct.unpack_from("<I", b, 4)[0] != 1:
        raise ValueError("en-tête")
    nz, nb = struct.unpack_from("<II", b, 8)
    if nz < 1 or nz > lim["ZONES_MAX"] or nb > lim["BATIMENTS_MAX"] or 16 + 12 * nz + lim["TETE_BATI"] * nb > fin:
        raise ValueError("nombres")
    o, zones, centres = 16, [], []
    for _ in range(nz):
        x, z, r = struct.unpack_from("<iiI", b, o)
        if abs(x) > lim["HORIZON_DM"] or abs(z) > lim["HORIZON_DM"] or r > 200000:
            raise ValueError("zone")
        zones.append((x / 10, z / 10, r / 10))
        o += 12
    for i in range(nb):
        if o + lim["TETE_BATI"] > fin:
            raise ValueError("fin prématurée")
        t = b[o:o + 40]
        x0, z0, fleche = struct.unpack_from("<iiH", t, 30)
        if t[0] < 1 or t[1] > 4 or not 100 <= t[3] <= 200 or t[6] > 3 or t[8] > 4 or fleche > 400 or abs(x0) > lim["HORIZON_DM"] or abs(z0) > lim["HORIZON_DM"]:
            raise ValueError("bâtiment %d" % i)
        if any(t[k] > 9 or t[k] in (4, 7) for k in (9, 10, 11)):
            raise ValueError("matière du bâtiment %d" % i)
        o += lim["TETE_BATI"]
        for j in range(t[0]):
            if o + 8 > fin:
                raise ValueError("fin prématurée")
            n, tour, _, sa, sb = struct.unpack_from("<BBhhh", b, o)
            if n < 3 or tour > 1 or o + 8 + 5 * n > fin or max(abs(sa), abs(sb)) > lim["PENTE"]:
                raise ValueError("corps %d du bâtiment %d (pente %.2f)" % (j, i, max(abs(sa), abs(sb)) / 1000))
            o += 8 + 5 * n
        centres.append((x0 / 10, z0 / 10))
    if o != fin:
        raise ValueError("octets en trop")
    return zones, centres


def lire_decor(b: bytes) -> list:
    """Premier point de chaque bâtiment de decor.bin (pack_hd_station.py, étape « decor »)."""
    magie, _, nb, _, _ = struct.unpack_from("<4sIIII", b)
    if magie != b"PNDC":
        raise ValueError("decor.bin illisible")
    o, centres = 20, []
    for _ in range(nb):
        x, z = struct.unpack_from("<ii", b, o + 6)
        centres.append((x / 10, z / 10))
        o += 14 + 4 * (b[o] - 1)
    return centres


def cases_arbres(b: bytes) -> list:
    """[(x, z du milieu de la case, nombre d'arbres)] d'un fichier d'arbres, sans le décompresser (pack_hd_station.FORMAT_ARBRES)."""
    magie, _, x0, z0, c, n = struct.unpack_from("<4sIddfI", b)
    if magie != b"PNAB" or 32 + 20 * n > len(b):
        raise ValueError("fichier d'arbres illisible")
    out = []
    for k in range(n):
        cx, cz, nb = struct.unpack_from("<HHI", b, 32 + 20 * k)
        out.append((x0 + (cx + 0.5) * c, z0 + (cz + 0.5) * c, nb))
    return out


def lire_json(chemin: Path, defaut=None):
    try:
        return json.loads(Path(chemin).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return defaut


SOMMES = "releves_sommes"          # à côté de target/releves : une fiche par station, écrite à chaque publication


def sommes_releve(releve: Path) -> dict:
    """{fichier: SHA-256} de tout le relevé."""
    out = {}
    for f in sorted(Path(releve).rglob("*")):
        if f.is_file():
            with open(f, "rb") as g:
                out[f.relative_to(releve).as_posix()] = hashlib.file_digest(g, "sha256").hexdigest()
    return out


def changes_depuis(releve: Path) -> list | None:
    """Fichiers du relevé changés, ajoutés ou retirés depuis sa dernière publication ; None si elle n'a pas laissé de sommes."""
    garde = lire_json(Path(releve).parent.with_name(SOMMES) / (Path(releve).name + ".json"))
    if not garde:
        return None
    avant, ici = garde["fichiers"], sommes_releve(releve)
    return sorted(n for n in {*avant, *ici} if avant.get(n) != ici.get(n))


def quelques(liste, n: int = 6) -> str:
    liste = [str(v) for v in liste]
    return ", ".join(liste[:n]) + (" … (%d)" % len(liste) if len(liste) > n else "")


# --- la station contrôlée -----------------------------------------------------------------------------------------------------

class Station:
    def __init__(self, paquet: Path, releve: Path | None = None):
        self.paquet = Path(paquet)
        self.fiche, self.e = lire_paquet(self.paquet)
        self.id = self.fiche["id"]
        self.lignes = lire_lignes(self.e["lignes.bin"])
        self.relief = Relief(self.e["relief/principal.bin"])
        self.releve = Path(releve) if releve else RACINE / "target" / "releves" / self.id
        self.lat, self.lon = float(self.fiche["origine"]["lat"]), float(self.fiche["origine"]["lon"])
        self.m_lon = 111320.0 * math.cos(math.radians(self.lat))
        self.complement = lire_json(OUTILS / "complements" / (self.id + ".json"), {})
        self.livrees = self.json("livrees.json", {})
        self.frontieres = frontieres.lire_table().get(self.id)
        self.points: list = []
        self.sources = self._sources()

    def _sources(self) -> dict:
        """{clé: fiche du relevé} (source et valeurs estimées de chaque remontée)."""
        dossier = RACINE / "moteur" / "data" / "remontees" if self.id == DU_MOTEUR else self.releve
        out = {}
        for f in sorted(dossier.glob("*.json")) if dossier.is_dir() else []:
            d = lire_json(f)
            if isinstance(d, dict) and "aval" in d and "amont" in d:
                out[str(d.get("cle", f.stem))] = d
        return out

    def json(self, nom: str, defaut=None):
        b = self.e.get("moteur/" + nom)
        return json.loads(b) if b else defaut

    def local(self, lat: float, lon: float) -> tuple[float, float]:
        return (lon - self.lon) * self.m_lon, (self.lat - lat) * 111320.0

    def geo(self, x: float, z: float) -> tuple[float, float]:
        return self.lat - z / 111320.0, self.lon + x / self.m_lon

    def pays(self, x: float, z: float) -> str:
        return frontieres.pays_en(self.frontieres, *self.geo(x, z)) if self.frontieres else self.fiche["pays"]

    def gares(self) -> list:
        return [self.local(*l[bout]) for l in self.lignes.values() for bout in ("aval", "amont")]

    def dit(self, theme: str, etat: str, detail: str) -> None:
        self.points.append((theme, etat, detail))

    def si(self, theme: str, fautes, bon: str, manque: str, etat: str = MANQUE) -> None:
        """Un point : « bon » si la liste des fautes est vide, sinon le manque et ses premiers cas."""
        fautes = list(fautes)
        self.dit(theme, etat if fautes else BON, "%s : %s" % (manque, quelques(fautes)) if fautes else bon)


# --- les points vérifiables sans le moteur ------------------------------------------------------------------------------------

def controle_paquet(s: Station) -> None:
    from cimes_lanceur import coeur
    outil = coeur.trouver_outil()
    if outil is None:
        s.dit("paquet", REGARDER, "signature non vérifiée : outil cimes non compilé")
    else:
        cmd = [str(outil), "paquet", "verifier", str(s.paquet)]
        for c in coeur.cles_publiques():
            cmd += ["--cle-publique", c]
        r = subprocess.run(cmd, capture_output=True, text=True, check=False, timeout=300)
        s.si("paquet", [] if r.returncode == 0 else [(r.stderr or r.stdout).strip()[:120]], "signé et relu par le cœur", "refusé par le cœur")
    attendus = {"fiches_info.json", "eglises.json", "batiments.bin", "decor.bin", "relief_fin.bin", "pistes_masque.png"}
    attendus |= set() if s.id == DU_MOTEUR else {"livrees.json", "pistes.json", "bati.bin"}
    if s.complement.get("trains"):
        attendus.add("trains.json")
    if s.complement.get("edifices"):
        attendus.add("edifices.json")
    s.si("paquet", sorted(n for n in attendus if not s.e.get("moteur/" + n)), "toutes les données attendues y sont", "données absentes")
    texte = re.compile(rb"/(?:root|home|workspace)/|[A-Z]:\\\\Users|[\w.]+@(?:gmail|proton|outlook|hotmail)")
    s.si("paquet", [n for n, b in s.e.items() if n.endswith(".json") and texte.search(b)], "aucun chemin ni adresse personnels", "chemin ou adresse personnels")


def controle_remontees(s: Station, reference: Path | None) -> None:
    if not s.sources:
        s.dit("remontées", REGARDER, "relevé absent : sources et valeurs estimées non vérifiées")
    else:
        from cretes_remontees import TABLE as cretes
        retirees = {d["autre"] for d in lire_json(cretes, {}).get(s.id, {}).values() if isinstance(d, dict) and "autre" in d}
        retirees |= set(s.complement.get("doublons", {})) | set(s.complement.get("decoupes", {}))
        retirees |= set(lire_json(OUTILS / "tapis_embarquement.json", {}).get("remplacements", {}).get(s.id, {}))
        s.si("remontées", sorted(set(s.sources) - set(s.lignes) - retirees), "%d remontées, toutes celles du relevé" % len(s.lignes), "relevées mais pas dans le paquet")
        s.si("remontées", sorted(k for k, d in s.sources.items() if k in s.lignes and not (d.get("source") or d.get("sources") or s.id == DU_MOTEUR)),
             "chaque remontée cite sa source", "sans source")
        s.si("remontées", sorted(retirees & set(s.lignes)), "aucun doublon ni ligne remplacée", "doublons ou lignes remplacées encore là")
        for champ, nom in (("vitesse", "vitesse"), ("position des pylônes", "position des pylônes"), ("hauteur des pylônes", "hauteur des pylônes")):
            e = [k for k, d in s.sources.items() if k in s.lignes and champ in (d.get("estime") or [])]
            if e:
                s.dit("remontées", REGARDER, "%s ESTIMÉE sur %d remontées" % (nom, len(e)))
    if reference:
        avant = lire_lignes(lire_paquet(reference)[1]["lignes.bin"])
        s.si("remontées", sorted(set(avant) - set(s.lignes)), "aucune remontée perdue", "perdues depuis le paquet de référence")
        s.si("vitesses", ["%s %.2f → %.2f" % (k, l["vitesse"], s.lignes[k]["vitesse"]) for k, l in avant.items() if k in s.lignes and s.lignes[k]["vitesse"] < l["vitesse"] - 0.005],
             "aucune vitesse baissée", "vitesses baissées depuis le paquet de référence")
    s.si("remontées", sorted(k for k, l in s.lignes.items() if not l["quartier"]), "secteur connu partout", "sans secteur", REGARDER)


def controle_reglages(s: Station) -> None:
    """Un réglage que la porte du moteur ne connaît pas est refusé et n'agit pas (« porteurs_ancres », 30/12/2026)."""
    connus = cles_cables()
    s.si("réglages", sorted("%s.%s" % (k, c) for k, v in s.livrees.get("cables", {}).items() if isinstance(v, dict) for c in v if c not in connus),
         "tous les réglages des lignes sont lus par le moteur", "réglages inconnus du moteur, sans effet")


def controle_releve(s: Station) -> None:
    if s.id == DU_MOTEUR or not s.releve.is_dir():
        return
    c = changes_depuis(s.releve)
    if c is None:
        s.dit("relevé", REGARDER, "aucune somme gardée à la dernière publication (outils/fabriquer_station.py sceller)")
    else:
        s.si("relevé", c, "inchangé depuis la dernière publication", "%d fichiers modifiés depuis la dernière publication" % len(c), REGARDER)


def controle_vitesses(s: Station) -> None:
    t = lire_json(OUTILS / "remontees_actuelles.json", {})
    planchers, actuelles = t.get("planchers", {}).get(s.id, {}), t.get("remontees", {}).get(s.id, {})
    s.si("vitesses", ["%s %.2f < %.2f" % (k, s.lignes[k]["vitesse"], v) for k, v in planchers.items() if k in s.lignes and s.lignes[k]["vitesse"] < float(v) - 0.005],
         "aucune sous sa vitesse plancher", "sous leur vitesse plancher")
    ecarts = []
    for k, r in actuelles.items():
        for champ in ("vitesse", "debit", "places"):
            if k in s.lignes and champ in r and s.lignes[k][champ] < float(r[champ]) - 0.005 or (k in s.lignes and champ != "vitesse" and champ in r and abs(s.lignes[k][champ] - float(r[champ])) > 0.5):
                ecarts.append("%s %s %g au lieu de %g" % (k, champ, s.lignes[k][champ], float(r[champ])))
    s.si("vitesses", ecarts, "valeurs sourcées de l'appareil actuel posées", "valeurs sourcées absentes du paquet")
    nulles = [k for k, l in s.lignes.items() if not 0.3 <= l["vitesse"] <= 14.0]
    s.si("vitesses", nulles, "toutes plausibles (0,3 à 14 m/s)", "hors de 0,3 à 14 m/s")
    genre = [k for k, l in s.lignes.items() if l["famille"] == "telesiege_fixe" and l["vitesse"] > 3.0 or l["famille"] == "telesiege_debrayable" and l["vitesse"] < 3.3]
    s.si("vitesses", genre, "vitesse conforme au genre (pinces fixes ou débrayables)", "vitesse étrange pour le genre", REGARDER)


def controle_fiches(s: Station) -> None:
    f = s.json("fiches_info.json", {})
    s.si("fiches", sorted(set(s.lignes) - set(f)), "une fiche par remontée (%d)" % len(f), "remontées sans fiche au poste de conduite")
    s.si("fiches", sorted(k for k in s.lignes if k in f and not (f[k].get("nom") and f[k].get("type") and f[k].get("longueur"))), "nom, type et longueur partout", "fiches vides")
    sans = [k for k, l in s.lignes.items() if k in f and l["famille"] != "tapis" and not (f[k].get("constructeur") and f[k].get("annee"))]
    if sans:
        s.dit("fiches", REGARDER, "%d remontées sans constructeur ou année : reportage à chercher" % len(sans))


def controle_rangement(s: Station) -> None:
    table = lire_json(OUTILS / "rangement_vehicules.json", {}).get("lignes", {})
    if s.id not in table:
        s.dit("rangement", MANQUE, "station absente de outils/rangement_vehicules.json")
        return
    t = table[s.id]
    s.si("rangement", sorted(k for k, l in s.lignes.items() if l["famille"] in DEBRAYABLES and k not in t), "chaque débrayable est renseignée (%d)" % len(t),
         "débrayables sans rangement renseigné", REGARDER if s.id == DU_MOTEUR else MANQUE)
    pose = (s.json("domaine.json", {}).get("tables", {}).get("RANGEMENT", {}) if s.id == DU_MOTEUR
            else {k: v["rangement"] for k, v in s.livrees.get("cables", {}).items() if "rangement" in v})
    s.si("rangement", sorted(k for k, x in t.items() if x["type"] != "aucun" and k not in pose and (k in s.lignes or s.id == DU_MOTEUR)), "garages portés par le paquet (%d)" % len(pose),
         "garages connus mais absents du paquet")
    est = sum(x.get("certitude") == "ESTIMÉ" for x in t.values())
    if est:
        s.dit("rangement", REGARDER, "rangement ESTIMÉ sur %d débrayables" % est)
    ecarts = ["%s %d au lieu de %d" % (k, x["vehicules_jeu"], x["nombre"]) for k, x in t.items()
              if x.get("part") == "tout" and x.get("nombre") and not 0.75 <= x["vehicules_jeu"] / x["nombre"] <= 1.25]
    s.si("rangement", ecarts, "nombre de véhicules proche des reportages", "plus de 25 % d'écart avec le reportage", REGARDER)
    tapis = lire_json(OUTILS / "tapis_embarquement.json", {}).get("tapis", {}).get(s.id, {})
    if tapis:
        s.si("remontées", sorted(k for k in tapis if k in s.lignes and not s.livrees.get("cables", {}).get(k, {}).get("tapis_embarquement")),
             "tapis d'embarquement posés (%d)" % len(tapis), "tapis d'embarquement connus mais absents du paquet")


def controle_montagne(s: Station) -> None:
    bilan = lire_json(OUTILS / "haute_montagne_bilans.json", {}).get(s.id)
    pistes = s.json("pistes_plus.json" if s.id == DU_MOTEUR else "pistes.json", [])
    hautes = [p for p in pistes if p[1] == 5]
    if not bilan or bilan.get("cherche") is not True:
        s.dit("haute montagne", MANQUE, "étape pas faite (outils/haute_montagne.py)")
    elif not hautes and bilan.get("resultat") != "cherché, rien trouvé":
        s.dit("haute montagne", MANQUE, "aucun itinéraire dans le paquet")
    else:
        s.si("haute montagne", [] if len(hautes) == bilan["traces"] else ["%d dans le paquet, %d au bilan" % (len(hautes), bilan["traces"])],
             "%d itinéraires" % len(hautes), "paquet et bilan différents")
        if bilan.get("sans_raccord"):
            s.dit("haute montagne", REGARDER, "%d itinéraires finissent sans rejoindre piste, route ni refuge" % bilan["sans_raccord"])
        if bilan.get("km_estimes"):
            s.dit("haute montagne", REGARDER, "%.0f km de tracé ESTIMÉS sur %.0f" % (bilan["km_estimes"], bilan["km"]))
    classiques = lire_json(OUTILS / "complements" / "donnees" / "classiques_haute_montagne.json", {})
    if s.id not in classiques:
        s.dit("haute montagne", MANQUE, "classiques pas cherchées")
        return
    noms = {p[0] for p in hautes}
    s.si("haute montagne", [c["nom"] for c in classiques[s.id] if "trace" in c and not str(c.get("essai", "")).startswith("skiée de bout en bout")],
         "classiques tracées toutes skiées de bout en bout", "classiques jamais skiées")
    s.si("haute montagne", [c["nom"] for c in classiques[s.id] if "trace" in c and not any(n.startswith(c["nom"]) for n in noms)],
         "classiques tracées toutes dans le paquet", "classiques absentes du paquet")
    imp = [c["nom"] for c in classiques[s.id] if "trace" not in c]
    s.si("haute montagne", [c["nom"] for c in classiques[s.id] if "trace" not in c and not c.get("impossible")], "raison notée pour les %d impossibles" % len(imp),
         "classiques écartées sans raison")


def controle_pistes(s: Station) -> None:
    if s.id == DU_MOTEUR:
        s.si("pistes", [] if s.e.get("moteur/pistes.bin") else ["pistes.bin"], "pistes de la station présentes", "absentes")
        return
    pistes = s.json("pistes.json", [])
    balisees = [p for p in pistes if 0 <= p[1] <= 3]
    s.si("pistes", [] if balisees else ["aucune piste balisée"], "%d pistes balisées" % len(balisees), "manque")
    r = s.relief
    hors = [p[0] or "sans nom" for p in pistes if any(r.alt(x, z) is None for x, z in zip(p[2][::2], p[2][1::2]))]
    s.si("pistes", hors, "toutes dans le relief de la station", "sortent du relief", REGARDER)
    inconnues = sum(p[1] == -1 for p in pistes)
    if inconnues:
        s.dit("pistes", REGARDER, "%d pistes sans couleur" % inconnues)
    # une remontée (hors tapis) dont aucun bout ne touche une piste : sans doute une piste manquante
    axes = [(x, z) for p in pistes for x, z in zip(p[2][::2], p[2][1::2])]
    grille = {(int(x // 200), int(z // 200)) for x, z in axes}
    seules = [k for k, l in s.lignes.items() if l["famille"] not in ("tapis", "funiculaire", "cremaillere", "telepherique")
              and not any((int(x // 200) + a, int(z // 200) + b) in grille for x, z in [s.local(*l["amont"])] for a in (-1, 0, 1) for b in (-1, 0, 1))]
    s.si("pistes", seules, "une piste part près de chaque arrivée de remontée", "aucune piste à moins de 200 m de l'arrivée", REGARDER)


def controle_eglises(s: Station) -> None:
    f = OUTILS / "complements" / "eglises" / (s.id + ".json")
    if not f.is_file():
        s.dit("églises", MANQUE, "pas recensées (outils/eglises.py recenser)")
        return
    import eglises
    fiches = eglises.lire_fiches(s.id)["eglises"]
    dans = s.json("eglises.json", {"eglises": []})
    voulu = eglises.assembler(s.id, (s.lat, s.lon))
    s.si("églises", [] if len(dans["eglises"]) == len(voulu["eglises"]) else ["%d dans le paquet, %d attendues" % (len(dans["eglises"]), len(voulu["eglises"]))],
         "%d églises et chapelles" % len(dans["eglises"]), "manque")
    if len(dans["eglises"]) == len(voulu["eglises"]) and json.dumps(dans, sort_keys=True) != json.dumps(json.loads(json.dumps(voulu)), sort_keys=True):
        s.dit("églises", MANQUE, "le paquet porte une version ancienne des fiches (outils/eglises.py ecrire)")
    sans = sum(not e.get("vu") for e in fiches)
    if sans:
        s.dit("églises", REGARDER, "%d sur %d sans photo regardée (style ESTIMÉ)" % (sans, len(fiches)))


def controle_batiments(s: Station) -> None:
    zones, releves = [], []
    brut = s.e.get("moteur/batiments.bin")
    if brut:
        try:
            zones, releves = lire_batiments(brut)
            s.dit("bâtiments", BON, "batiments.bin accepté par les règles du moteur : %d bâtiments, %d zones" % (len(releves), len(zones)))
        except (ValueError, struct.error, IndexError) as e:
            s.dit("bâtiments", MANQUE, "batiments.bin serait refusé EN BLOC par le moteur : %s" % e)
    c = lire_json(OUTILS / "complements" / "batiments" / (s.id + ".json"))
    if c is None:
        s.dit("bâtiments", MANQUE, "aucune zone de village (outils/complements/batiments/%s.json)" % s.id)
    elif zones:
        absentes, vides = [], []
        for z in c["zones"]:
            x, y = s.local(z[0], z[1])
            if not any(math.dist((x, y), q[:2]) < 30.0 for q in zones):
                absentes.append(z[3])
            elif not any(math.dist((x, y), q) < z[2] for q in releves):
                vides.append(z[3])
        s.si("bâtiments", absentes, "tous les villages décrits sont dans le paquet", "villages décrits mais absents du paquet")
        s.si("bâtiments", vides, "aucune zone vide", "zones sans un bâtiment")
    tous = releves + (lire_decor(s.e["moteur/decor.bin"]) if s.e.get("moteur/decor.bin") else [])
    controle_villages(s, tous)
    if s.frontieres and tous:
        s.dit("bâtiments", BON, "en 3D par pays : " + ", ".join("%s %d" % q for q in sorted(Counter(s.pays(*q) or "?" for q in tous).items())))


def controle_villages(s: Station, en_3d: list) -> None:
    """Villages de la carte (bati.bin, tous pays) sans bâtiment en 3D : le versant d'à côté est resté vide."""
    b = s.e.get("moteur/bati.bin")
    if not b:
        return
    carte = [struct.unpack_from("<hh", b, k) for k in range(0, len(b), 6)]
    case = lambda q: (math.floor(q[0] / CASE), math.floor(q[1] / CASE))          # noqa: E731
    la, ici, gares = Counter(map(case, carte)), Counter(map(case, en_3d)), s.gares()
    vides: dict = {}
    for (i, j), n in la.items():
        m = ((i + 0.5) * CASE, (j + 0.5) * CASE)
        if n < SERREE or ici[(i, j)] >= PART * n or min(math.dist(m, g) for g in gares) > PRES:
            continue
        vides.setdefault(s.pays(*m) or "?", []).append((n, m))
    if not vides:
        s.dit("bâtiments", BON, "aucun village de la carte laissé vide près des remontées")
    for p, l in sorted(vides.items()):
        n, m = max(l)
        s.dit("bâtiments", MANQUE, "%s : %d cases de 500 m bâties sur la carte et vides en 3D (%d bâtiments ; la plus grosse en %.4f, %.4f)" % (p, len(l), sum(q[0] for q in l), *s.geo(*m)))


def controle_arbres(s: Station, pack: Path | None) -> None:
    sources = [("paquet", s.e["moteur/arbres_voisins.pnhd"])] if s.e.get("moteur/arbres_voisins.pnhd") else []
    if pack and (pack / "arbres.pnhd").is_file():
        sources.append(("pack", (pack / "arbres.pnhd").read_bytes()))
    if s.frontieres is None:
        s.dit("arbres", MANQUE, "pays de l'emprise inconnus (outils/frontieres.py)")
        return
    if pack is None:
        s.dit("arbres", REGARDER, "non comptés : décor haute définition non donné")
        return
    r, aire, arbres = s.relief, Counter(), Counter()
    for i in range(0, r.nz, 10):
        for j in range(0, r.nx, 10):
            x, z = r.x0 + j * r.pas, r.z0 + i * r.pas
            if FORET[0] <= (r.alt(x, z) or 0.0) <= FORET[1]:
                aire[s.pays(x, z)] += (10 * r.pas / 1000.0) ** 2
    for _, b in sources:
        for x, z, n in cases_arbres(b):
            arbres[s.pays(x, z)] += n
    densite = {p: arbres[p] / a for p, a in aire.items() if p and a > 5.0}
    haut = max(densite.values(), default=0.0)
    s.si("arbres", sorted("%s (%d arbres pour %.0f km² boisables)" % (p, arbres[p], aire[p]) for p, d in densite.items() if d < PRESQUE_VIDE * haut or not haut),
         "par pays : " + ", ".join("%s %d" % (p, arbres[p]) for p in sorted(densite)), "versant sans forêt")


def controle_credits(s: Station) -> None:
    credits = s.fiche.get("credits", [])
    dit = " | ".join(str(c.get("source", "")) for c in credits)
    s.si("crédits", [c.get("source", "?") for c in credits if not c.get("licence")], "licence dite pour chaque source (%d)" % len(credits), "sans licence")
    pays = {c for c, _ in s.frontieres} if s.frontieres else {s.fiche["pays"]}
    bati = Counter(s.pays(*q) for nom, lire in (("decor.bin", lire_decor), ("batiments.bin", lambda b: lire_batiments(b)[1]))
                   if s.e.get("moteur/" + nom) for q in _sans_erreur(lire, s.e["moteur/" + nom]))
    bois = Counter()
    for x, z, n in cases_arbres(s.e["moteur/arbres_voisins.pnhd"]) if s.e.get("moteur/arbres_voisins.pnhd") else []:
        bois[s.pays(x, z)] += n
    voulu = {"OpenStreetMap": True, "IGN": "FR" in pays, "BD TOPO": bati["FR"] > 0, "LiDAR HD": "FR" in pays and bool(s.e.get("moteur/batiments.bin")),
             "BD ORTHO": bati["FR"] > 0 and bool(s.e.get("moteur/batiments.bin")), "swisstopo": "CH" in pays and (bati["CH"] + bois["CH"] > 0 or s.fiche["pays"] == "CH"),
             "Registre des bâtiments": bati["CH"] > 0, "Valle d'Aosta|Piemonte": bati["IT"] + bois["IT"] > 0,
             "OFAC": any("OFAC" in str(d.get("source", "")) for d in s.sources.values())}
    s.si("crédits", [m.replace("|", " ou ") for m, oui in voulu.items() if oui and not re.search(m, dit)], "chaque source utilisée est créditée", "sources utilisées mais pas créditées dans la station")


def _sans_erreur(lire, b: bytes) -> list:
    try:
        return lire(b)
    except (ValueError, struct.error, IndexError):
        return []


def controle_pack(s: Station, pack: Path | None, archives: list) -> None:
    """Met le décor en archives comme à la publication (ou prend celles données), puis l'ouvre par l'extraction du lanceur."""
    if pack is None and not archives:
        s.dit("décor HD", MANQUE, "aucun décor haute définition donné (--pack-hd ou --archive)")
        return
    from cimes_lanceur import packs
    from fabriquer_station import archiver
    with tempfile.TemporaryDirectory(prefix="controle-", dir=pack.parent if pack else Path(archives[0]).parent) as tmp:
        try:
            liste = [Path(a) for a in archives] or archiver(pack, s.id, Path(tmp))
            for k, a in enumerate(liste):
                packs._extraire(a, s.id, Path(tmp) / "pose", k == 0, k == len(liste) - 1)
            pose = Path(tmp) / "pose"
            fiche, entrees = lire_paquet(pose / "pack_hd.cimes")
            bordereau = json.loads(next(iter(entrees.values())))["fichiers"]
        except (ValueError, OSError, KeyError, StopIteration) as e:
            s.dit("décor HD", MANQUE, "le lanceur ne sait pas l'ouvrir : %s" % e)
            return
        fautes = [] if fiche["id"] == s.id else ["signé pour " + fiche["id"]]
        for f in bordereau:
            p = pose / f["nom"]
            with open(p, "rb") if p.is_file() else open("/dev/null", "rb") as g:
                if hashlib.file_digest(g, "sha256").hexdigest() != f["sha256"]:
                    fautes.append(f["nom"] + " ne correspond pas au bordereau")
        fautes += [n + " absent" for n in ("relief.pnhd", "ortho.pnhd") if n not in {f["nom"] for f in bordereau}]
        s.si("décor HD", fautes, "ouvert par le lanceur : %d archive(s), %.2f Go, fichiers conformes au bordereau" % (
            len(liste), sum(f["taille"] for f in bordereau) / 1e9), "refusé")


def controle_lanceur(s: Station) -> None:
    from cimes_lanceur import massifs
    manques = [n for n, t in (("CONNUES", massifs.CONNUES), ("LIEUX", massifs.LIEUX)) if s.id not in t]
    autres = sorted({s.pays(*s.local(*l[b])) for l in s.lignes.values() for b in ("aval", "amont")} - {s.fiche["pays"], ""})
    manques += ["AUSSI (%s)" % p for p in autres if p not in massifs.AUSSI.get(s.id, ())]
    if massifs.situer(s.id, s.fiche["pays"], s.fiche["origine"]).massif == massifs.AUTRE:
        manques.append("massif")
    if not (RACINE / "cimes_lanceur" / "images" / (s.id + ".jpg")).is_file():
        manques.append("image")
    s.si("lanceur", manques, "rangée, nommée et illustrée", "absent du lanceur")


# --- ce qui demande le moteur : journaux des bancs ----------------------------------------------------------------------------

# banc → (thème, ce qu'il prouve, ligne de réussite, ligne d'échec, arguments)
BANCS = {
    "banc_altitude_gares": ("gares", "gares à leur altitude, sans chevauchement", r"BANC_ALTITUDE_GARES fini : \d+ gare\(s\), 0 ", r"BANC_ALTITUDE_GARES fini", []),
    "banc_sols_gares": ("gares", "sols de gare sans plaques confondues", r"BANC_SOLS_GARES \d+ gare\(s\), 0 paire", r"BANC_SOLS_GARES", ["--depart=domaine", "--vus"]),
    "banc_depart": ("départ", "départ dégagé, tous les points d'arrivée", r"DEPARTS OK", r"DEPARTS ECHEC|DEPART_DOMAINE ECHEC", ["--depart=domaine", "--tous"]),
    "banc_degagement": ("passage", "aucun arbre ni bâtiment dans le passage des véhicules", r"BANC_DEGAGEMENT OK .* 0 bâtiment", r"BANC_DEGAGEMENT", ["--foret"]),
    "banc_batiments": ("bâtiments", "batiments.bin lu et dessiné par le moteur", r"^ok ", r"ÉCHEC", []),
}


def lire_essais(dossier: Path, paquet: Path) -> list:
    """[(banc, lignes demandées ou None, texte)] des journaux faits sur CE paquet, après sa fabrication."""
    out, age = [], paquet.stat().st_mtime
    for f in sorted(Path(dossier).glob("*.log")):
        if f.stat().st_mtime < age or f.stat().st_size > 64 << 20:
            continue
        t = f.read_text(encoding="utf-8", errors="replace")
        m = re.search(r"cimes/(banc_\w+)\.gd -- (.*)", t)
        st = re.search(r"--station=(\S+)", m.group(2)) if m else None
        if not st or re.split(r"[/\\]", st.group(1))[-1] != paquet.name:
            continue
        l = re.search(r"--lignes=(\S+)", m.group(2))
        out.append((m.group(1), l.group(1).split(",") if l else None, t))
    return out


def controle_moteur(s: Station, dossier: Path | None) -> None:
    if dossier is None:
        s.dit("moteur", REGARDER, "essais non donnés : altitudes et chevauchements des gares, sols, départ dégagé, passage des véhicules, montée de chaque remontée")
        return
    essais = lire_essais(dossier, s.paquet)
    for banc, (theme, quoi, bon, echec, _) in BANCS.items():
        faits = [(l, t) for b, l, t in essais if b == banc]
        if not faits:
            s.dit(theme, MANQUE, "%s : jamais essayé sur ce paquet (%s)" % (quoi, banc))
            continue
        rates = [m.group(0)[:150] for _, t in faits for m in [re.search(r"^.*(?:%s).*$" % echec, t, re.M)] if not re.search(bon, t, re.M) or banc == "banc_batiments" and m]
        muets = [1 for _, t in faits if not re.search(bon, t, re.M) and not re.search(echec, t, re.M)]
        s.si(theme, rates + ["essai sans résultat"] * len(muets), quoi, quoi + " : NON")
        if banc == "banc_altitude_gares":
            controle_chevauchements(s, faits[-1][1])
    montees = {k for b, l, t in essais if b == "banc_station" and l and re.search(r"^BANC_STATION OK", t, re.M) for k in l}
    a_faire = [k for k, l in s.lignes.items() if l["famille"] not in ("tapis", "cremaillere")]
    s.si("remontées", sorted(set(a_faire) - montees), "toutes montées au banc (%d)" % len(a_faire), "%d remontées sur %d jamais montées sur ce paquet" % (len(set(a_faire) - montees), len(a_faire)))


def controle_chevauchements(s: Station, journal: str) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        (Path(tmp) / "releve" / "moteur").mkdir(parents=True)
        for k, l in s.lignes.items():
            (Path(tmp) / "releve" / (k + ".json")).write_text(json.dumps({"voie": l["voie"]}), encoding="utf-8")
        (Path(tmp) / "releve" / "moteur" / "gares.json").write_bytes(s.e.get("moteur/gares.json", b"{}"))
        (Path(tmp) / "j.log").write_text(journal, encoding="utf-8")
        r = subprocess.run([sys.executable, str(OUTILS / "chevauchement_gares.py"), str(Path(tmp) / "j.log"), str(Path(tmp) / "releve"), "4"],
                           capture_output=True, text=True, check=False)
    n = re.search(r"CHEVAUCHEMENTS : (\d+) paire\(s\) sur (\d+)", r.stdout)
    if not n or n.group(2) == "0":
        s.dit("gares", MANQUE, "chevauchements : journal illisible")
    else:
        s.si("gares", [l.strip() for l in r.stdout.splitlines() if " × " in l], "aucun chevauchement sur %s gares" % n.group(2), "gares qui se chevauchent")


def travaux(s: Station, prefixe: str, pack: str = "", par_travail: int = 3) -> list:
    """[(nom, travail)] : tout ce que le moteur doit essayer, au format de la file de travaux."""
    sans_ecran, commun = ["--headless", "--fixed-fps", "60"], ["--mode=normal", "--station=../build/" + s.paquet.name]
    out = [(b.removeprefix("banc_"), b, a + (["--pack-hd=" + pack] if pack and b == "banc_degagement" else [])) for b, (_, _, _, _, a) in BANCS.items()]
    cles = sorted(k for k, l in s.lignes.items() if l["famille"] not in ("tapis", "cremaillere"))
    out += [("montee%02d" % (k // par_travail), "banc_station", ["--lignes=" + ",".join(cles[k:k + par_travail])]) for k in range(0, len(cles), par_travail)]
    return [("%s%s_%s" % (prefixe, s.id, n), {"id": "%s%s_%s" % (prefixe, s.id, n), "script": "res://cimes/%s.gd" % b, "args": commun + a,
                                              "godot_args": sans_ecran, "delai_s": 5400 if b == "banc_station" else 3600}) for n, b, a in out]


A_REGARDER = ("images de chaque gare, église et village, de jour et de nuit", "sons et annonces", "allure des gares et des véhicules face aux reportages",
              "chargement et fluidité à l'écran, page web, partie à plusieurs", "bilan écrit de ce qui est ESTIMÉ ou pas vu")


def controler(paquet: Path, releve=None, pack=None, archives=(), reference=None, essais=None) -> Station:
    s = Station(paquet, releve)
    controle_paquet(s)
    controle_releve(s)
    controle_remontees(s, reference)
    controle_reglages(s)
    controle_vitesses(s)
    controle_fiches(s)
    controle_rangement(s)
    controle_montagne(s)
    controle_pistes(s)
    controle_eglises(s)
    controle_batiments(s)
    controle_arbres(s, Path(pack) if pack else None)
    controle_credits(s)
    controle_pack(s, Path(pack) if pack else None, list(archives))
    controle_lanceur(s)
    controle_moteur(s, Path(essais) if essais else None)
    for q in A_REGARDER:
        s.dit("à l'œil", REGARDER, q)
    return s


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("paquets", nargs="+", type=Path)
    p.add_argument("--releve", type=Path)
    p.add_argument("--pack-hd", type=Path, help="dossier du décor ; plusieurs paquets : dossier qui contient un dossier par station")
    p.add_argument("--archive", action="append", default=[])
    p.add_argument("--reference", type=Path)
    p.add_argument("--essais", type=Path)
    p.add_argument("--json", type=Path)
    p.add_argument("--tableau", action="store_true", help="une ligne par manque, sans les points bons")
    p.add_argument("--travaux", type=Path)
    p.add_argument("--prefixe", default="controle_")
    a = p.parse_args()
    if len(a.paquets) > 1 and (a.releve or a.archive or a.reference):
        p.error("--releve, --archive et --reference : un seul paquet à la fois")
    refus, bilan = 0, {}
    for f in a.paquets:
        if a.travaux:
            for nom, t in travaux(Station(f, a.releve), a.prefixe, str(a.pack_hd or "")):
                (a.travaux / (nom + ".json")).write_text(json.dumps(t, ensure_ascii=False), encoding="utf-8")
            continue
        ident = lire_paquet(f)[0]["id"]
        pack = a.pack_hd
        if pack and not (pack / "relief.pnhd").is_file():
            pack = pack / ident if (pack / ident / "relief.pnhd").is_file() else None
        s = controler(f, a.releve, pack, a.archive, a.reference, a.essais)
        c = Counter(e for _, e, _ in s.points)
        refus += c[MANQUE] > 0
        bilan[s.id] = [{"theme": t, "etat": e, "detail": d} for t, e, d in s.points]
        print("\n=== %s : %s — %d manques, %d à regarder, %d bons" % (s.id, "REFUSÉE" if c[MANQUE] else "rien ne manque", c[MANQUE], c[REGARDER], c[BON]))
        for t, e, d in s.points:
            if e == MANQUE or not a.tableau:
                print("  %-11s %-15s %s" % (e, t, d))
    if a.json:
        a.json.write_text(json.dumps(bilan, ensure_ascii=False, indent=1), encoding="utf-8")
    return 1 if refus else 0


if __name__ == "__main__":
    sys.exit(main())
