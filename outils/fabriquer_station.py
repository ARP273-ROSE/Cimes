#!/usr/bin/env python3
"""Fabrique une station en enchaînant les outils existants, dans l'ordre de docs/LISTE_NOUVELLE_STATION.md.

    fabriquer_station.py paquet STATION [STATION …] --prefixe P [--cle CLE] [--reference P]     paquet signé d'une station déjà relevée
    fabriquer_station.py station PLAN.json [--cle CLE] [--jusqu-a ETAPE] [--moteur]             station entière, depuis son plan
    fabriquer_station.py sceller STATION [STATION …]                                            à la publication : sommes du relevé gardées
    fabriquer_station.py etapes PLAN.json                                                       ce qui serait fait, sans rien lancer

Communs : --travail DOSSIER (défaut : target/fabrication), --refaire ETAPE, --python EXE (outils qui demandent shapely, scipy…).

REPRISE. Chaque étape laisse son empreinte (commande, fichiers lus, étapes d'avant) dans TRAVAIL/STATION/etat.json et son journal dans
TRAVAIL/STATION/journaux/. Relancer la même commande repart de la première étape pas finie ou dont une entrée a changé. L'étape
repart toujours de l'état d'avant elle (points/) : coupée au milieu, elle ne laisse rien d'à moitié fait.

COPIE. Tout se fait dans TRAVAIL/STATION/releve/STATION ; target/releves n'est que lu. Le dossier porte le nom de la station, et ce n'est pas
un détail : vitesses planchers, garages, tapis et crêtes sont cherchés sous ce nom, et une copie nommée autrement les perd sans rien dire.

PIÈCES (« paquet ») : bâtiments, églises, décor et arbres des pays voisins déjà fabriqués, un dossier par station dans chaque --pieces, posés dans
l'ordre (le dernier l'emporte). Sans --pieces : PIECES ci-dessous.

La clé de signature n'est jamais lue ici : seul son chemin est passé à l'outil `cimes`. Rien n'est publié.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import time
import zipfile
from dataclasses import dataclass, field
from pathlib import Path

OUTILS = Path(__file__).resolve().parent
RACINE = OUTILS.parent
sys.path[:0] = [str(OUTILS), str(RACINE)]

DU_MOTEUR = "tignes-val-disere"          # station rangée dans le moteur : paquet refait par empaqueter_station.py
PIECES = ("build/batiments_publication", "build/eglises_publication", "build/decor_voisins_essai", "build/dameuses_publication")
# pièce → sa place dans le relevé ; tout autre fichier d'un dossier de pièces est refusé
PLACES = {"station.json": "station.json", "decor.bin": "moteur/decor.bin", "batiments.bin": "moteur/batiments.bin",
          "eglises.json": "moteur/eglises.json", "arbres_voisins.pnhd": "moteur/arbres_voisins.pnhd",
          "dameuses.json": "moteur/dameuses.json"}
PARTIE_MAX = 2_000_000_000               # une archive publiée reste sous 2 Gio
IDENT = re.compile(r"[a-z0-9]+(-[a-z0-9]+)*")


class Echec(SystemExit):
    pass


@dataclass
class Etape:
    nom: str
    quoi: str                                       # une phrase, pour le journal et « etapes »
    commandes: list = field(default_factory=list)   # listes d'arguments, dans l'ordre
    entrees: list = field(default_factory=list)     # fichiers et dossiers lus : une modification fait refaire l'étape
    sorties: list = field(default_factory=list)     # fichiers à trouver après, non vides
    faire: object = None                            # fonction Python à la place des commandes
    moteur: bool = False                            # demande Godot : seulement avec --moteur
    releve: bool = True                             # modifie le relevé (un point de retour est gardé avant)


def outil_cimes() -> str:
    from cimes_lanceur import coeur
    o = coeur.trouver_outil()
    if o is None:
        raise Echec("outil cimes non compilé : outils/construire_moteur.sh")
    return str(o)


def empreinte_de(chemin: Path) -> str:
    """Contenu d'un fichier ; pour un dossier, noms, tailles et dates (un relevé pèse des dizaines de Mo)."""
    h = hashlib.sha256()
    if chemin.is_dir():
        for f in sorted(chemin.rglob("*")):
            if f.is_file():
                s = f.stat()
                h.update(f"{f.relative_to(chemin)}|{s.st_size}|{s.st_mtime_ns}\n".encode())
    elif chemin.is_file():
        with open(chemin, "rb") as f:
            h.update(hashlib.file_digest(f, "sha256").digest())
    else:
        h.update(b"absent")
    return h.hexdigest()


class Chaine:
    """Suite d'étapes reprise là où elle s'était arrêtée."""

    def __init__(self, station: str, travail: Path, moteur: bool = False):
        if not IDENT.fullmatch(station):
            raise Echec("identifiant de station refusé : " + station)
        self.station, self.base, self.moteur = station, Path(travail).resolve() / station, moteur
        self.releve = self.base / "releve" / station
        self.etat_f = self.base / "etat.json"
        self.base.mkdir(parents=True, exist_ok=True)
        (self.base / "journaux").mkdir(exist_ok=True)
        try:
            self.etat = json.loads(self.etat_f.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            self.etat = {}

    def _noter(self) -> None:
        tmp = self.etat_f.with_suffix(".tmp")
        tmp.write_text(json.dumps(self.etat, ensure_ascii=False, indent=1), encoding="utf-8")
        os.replace(tmp, self.etat_f)

    def _point(self, nom: str) -> Path:
        return self.base / "points" / nom

    def _garder(self, nom: str) -> None:
        """État du relevé avant l'étape."""
        p, tmp = self._point(nom), self._point(nom + ".tmp")
        shutil.rmtree(p, ignore_errors=True)
        shutil.rmtree(tmp, ignore_errors=True)
        if self.releve.is_dir():
            shutil.copytree(self.releve, tmp)
        else:
            tmp.mkdir(parents=True)
        os.replace(tmp, p)

    def _revenir(self, nom: str) -> None:
        shutil.rmtree(self.releve, ignore_errors=True)
        p = self._point(nom)
        if any(p.iterdir()):
            shutil.copytree(p, self.releve)

    def empreintes(self, etapes: list) -> list:
        out, avant = [], ""
        for e in etapes:
            h = hashlib.sha256((avant + e.nom + json.dumps([[str(a) for a in c] for c in e.commandes], ensure_ascii=False)).encode())
            for f in e.entrees:
                h.update(empreinte_de(Path(f)).encode())
            avant = h.hexdigest()
            out.append(avant)
        return out

    def lancer(self, etapes: list, refaire: str = "", jusqu_a: str = "") -> bool:
        """Vrai si toute la chaîne demandée est faite. Lève Echec à la première étape ratée."""
        noms = [e.nom for e in etapes]
        for n in (refaire, jusqu_a):
            if n and n not in noms:
                raise Echec("étape inconnue : %s (%s)" % (n, ", ".join(noms)))
        voulues, reprise = self.empreintes(etapes), False
        if not refaire and self.etat.get("_fini") == voulues[-1] and all(self._la(s) for e in etapes if not e.releve for s in e.sorties):
            print("  déjà fait, rien n'a changé", flush=True)
            return True
        if self.etat.pop("_fini", None):          # (fini puis rangé : plus de point de retour, on repart du début)
            refaire = noms[0]
        for e, voulue in zip(etapes, voulues):
            fait = self.etat.get(e.nom, {})
            if not reprise and e.nom != refaire and fait.get("empreinte") == voulue and all(self._la(s) for s in e.sorties):
                print("  déjà fait   %s" % e.nom, flush=True)
            else:
                if e.moteur and not self.moteur:
                    print("  à lancer    %s : demande le moteur (--moteur) — %s" % (e.nom, e.quoi))
                    return False
                if not reprise:                              # (première étape à refaire : tout ce qui suit l'est aussi)
                    for n in noms[noms.index(e.nom):]:
                        self.etat.pop(n, None)
                    self._noter()
                    if e.releve and self._point(e.nom).is_dir():
                        self._revenir(e.nom)
                    reprise = True
                self._faire(e, voulue)
            if e.nom == jusqu_a:
                return False
        return True

    def _la(self, f) -> bool:
        return Path(f).is_file() and Path(f).stat().st_size > 0

    def _faire(self, e: Etape, empreinte: str) -> None:
        if e.releve:
            self._garder(e.nom)
        journal, t0 = self.base / "journaux" / (e.nom + ".log"), time.time()
        print("  en cours    %s — %s" % (e.nom, e.quoi), flush=True)
        with open(journal, "w", encoding="utf-8") as j:
            try:
                if e.faire is not None:
                    j.write(str(e.faire() or "") + "\n")
                for c in e.commandes:
                    c = [str(a) for a in c]
                    j.write("$ " + " ".join(c) + "\n")
                    j.flush()
                    r = subprocess.run(c, stdout=j, stderr=subprocess.STDOUT, cwd=self.base, check=False)
                    if r.returncode:
                        raise Echec("code %d" % r.returncode)
                absentes = [str(s) for s in e.sorties if not self._la(s)]
                if absentes:
                    raise Echec("rien d'écrit dans " + ", ".join(absentes))
            except (Echec, OSError, ValueError, KeyError) as err:
                j.write("ÉCHEC : %s\n" % err)
                j.flush()
                fin = journal.read_text(encoding="utf-8", errors="replace").strip().splitlines()[-4:]
                raise Echec("%s, étape « %s » : %s\n    %s\n  journal : %s" % (self.station, e.nom, err, "\n    ".join(q[:300] for q in fin), journal)) from None
        self.etat[e.nom] = {"empreinte": empreinte, "fini": time.strftime("%Y-%m-%d %H:%M:%S"), "duree_s": round(time.time() - t0, 1)}
        self._noter()
        print("  fait        %s (%.0f s)" % (e.nom, time.time() - t0), flush=True)

    def ranger(self, etapes: list) -> None:
        """Paquet fini : copie du relevé et points de retour effacés, journaux gardés."""
        self.etat = {"_fini": self.empreintes(etapes)[-1]}
        self._noter()
        for d in ("releve", "points"):
            shutil.rmtree(self.base / d, ignore_errors=True)


# --- morceaux communs ---------------------------------------------------------------------------------------------------------

def grille(releve: Path) -> str:
    g = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    return ",".join(str(g.get(k, g.get("noeuds"))) for k in ("nx", "nz", "x0", "z0", "pas"))


def tables_du_complement() -> list:
    """Ce que completer_station.py lit ou exécute, en plus du relevé et du complément."""
    outils = ("completer_station", "vitesses_remontees", "tapis_remontees", "cretes_remontees", "rangement_vehicules", "axes_remontees",
              "fiches_info_station", "haute_montagne")
    tables = ("remontees_actuelles", "tapis_embarquement", "cretes_remontees", "rangement_vehicules")
    return [OUTILS / (o + ".py") for o in outils] + [OUTILS / (t + ".json") for t in tables]


def importer(releve: Path, sortie: Path, cle: str, journal: Path) -> None:
    """`cimes importer` : relevé → paquet signé, écrit à côté puis renommé (jamais un paquet à moitié écrit à la bonne place)."""
    tmp = sortie.with_name(sortie.name + ".tmp")
    c = [outil_cimes(), "importer", str(releve), str(tmp), "--relief", "%s,%s" % (releve / "relief.f32", grille(releve)), "--moteur", str(releve / "moteur")]
    r = subprocess.run(c + (["--cle", cle] if cle else []), capture_output=True, text=True, check=False)
    journal.write_text(r.stdout + r.stderr, encoding="utf-8")
    if r.returncode:
        tmp.unlink(missing_ok=True)
        raise Echec("cimes importer : " + (r.stderr or r.stdout).strip()[-300:])
    ecartes = json.loads(r.stdout).get("import", {}).get("ecartes", [])
    if ecartes:
        tmp.unlink(missing_ok=True)
        raise Echec("remontées écartées à l'import : %s" % ecartes[:5])
    os.replace(tmp, sortie)
    donner(sortie)


def donner(f: Path) -> None:
    """Le paquet appartient à qui possède son dossier (fabriqué par l'administrateur, il resterait illisible aux autres)."""
    if hasattr(os, "geteuid") and os.geteuid() == 0:
        d = f.parent.stat()
        os.chown(f, d.st_uid, d.st_gid)


def comparer(paquet: Path, reference: Path) -> list:
    """Écarts entre deux paquets : [« nom : ce qui diffère »], vide si les fichiers sont identiques."""
    import controler_station as K
    if hashlib.sha256(paquet.read_bytes()).digest() == hashlib.sha256(reference.read_bytes()).digest():
        return []
    (fa, a), (fb, b) = K.lire_paquet(paquet), K.lire_paquet(reference)
    out = ["fiche de la station : " + ", ".join(k for k in sorted({*fa, *fb}) if fa.get(k) != fb.get(k))] if fa != fb else []
    out += ["%s : %s" % (n, "en plus" if n not in b else "absent" if n not in a else "%d → %d octets" % (len(b[n]), len(a[n]))) for n in sorted({*a, *b}) if a.get(n) != b.get(n)]
    la, lb = K.lire_lignes(a["lignes.bin"]), K.lire_lignes(b["lignes.bin"])
    out += ["remontée %s : %s" % (k, "en plus" if k not in lb else "perdue") for k in sorted(set(la) ^ set(lb))]
    out += ["remontée %s : %s" % (k, ", ".join("%s %s → %s" % (c, _court(lb[k][c]), _court(la[k][c])) for c in la[k] if la[k][c] != lb[k][c])) for k in sorted(set(la) & set(lb)) if la[k] != lb[k]]
    return out or ["mêmes données, signature différente"]


def _court(v) -> str:
    return "%d valeurs" % len(v) if isinstance(v, (list, tuple)) else "%g" % v if isinstance(v, float) else str(v)


def verifier(paquet: Path, reference: Path | None, admises=()) -> str:
    """Relu par le cœur avec la clé publique du dépôt ; aucune remontée perdue ni ralentie face à la référence."""
    import controler_station as K
    from cimes_lanceur import coeur
    donner(paquet)
    c = [outil_cimes(), "paquet", "verifier", str(paquet)]
    for k in coeur.cles_publiques():
        c += ["--cle-publique", k]
    r = subprocess.run(c, capture_output=True, text=True, check=False)
    if r.returncode:
        raise Echec("paquet refusé par le cœur : " + (r.stderr or r.stdout).strip()[:200])
    if reference is None:
        return "relu, sans référence"
    a, b = (K.lire_lignes(K.lire_paquet(p)[1]["lignes.bin"]) for p in (paquet, reference))
    perdues, baissees = sorted(set(b) - set(a) - set(admises)), [k for k in b if k in a and k not in admises and a[k]["vitesse"] < b[k]["vitesse"] - 0.005]
    if perdues or baissees:
        raise Echec("face à %s : remontées perdues %s, vitesses baissées %s" % (reference.name, perdues[:8], baissees[:8]))
    return "relu ; %d remontées, aucune perdue ni ralentie" % len(a)


def archiver(pack: Path, station: str, sortie: Path, partie_max: int = PARTIE_MAX) -> list:
    """Archives du décor haute définition, telles que le lanceur les ouvre : « pack_hd/<fichier> », coupées sous `partie_max`."""
    from cimes_lanceur import packs
    fichiers = sorted((f for f in Path(pack).iterdir() if f.is_file() and packs.FICHIER_ADMIS.fullmatch(f.name)), key=lambda f: (f.suffix != ".cimes", -f.stat().st_size, f.name))
    if not any(f.name == "pack_hd.cimes" for f in fichiers):
        raise ValueError("décor sans bordereau signé")
    parties: list = []
    for f in fichiers:
        t = f.stat().st_size
        if t > partie_max:
            raise ValueError("%s dépasse à lui seul la taille d'une archive" % f.name)
        p = next((q for q in parties if q[0] + t <= partie_max), None)
        if p is None:
            parties.append(p := [0, []])
        p[0] += t
        p[1].append(f)
    if len(parties) > packs.PARTIES_MAX:
        raise ValueError("décor en trop de parties")
    out = []
    for k, (_, l) in enumerate(parties):
        z = Path(sortie) / ("%s%s%s.zip" % (packs.PREFIXE, station, "" if k == 0 else ".%d" % (k + 1)))
        with zipfile.ZipFile(z, "w", zipfile.ZIP_STORED) as a:
            for f in l:
                a.write(f, "pack_hd/" + f.name)
        out.append(z)
    return out


# --- paquet d'une station déjà relevée ----------------------------------------------------------------------------------------

def poser_pieces(dossiers: list, station: str, releve: Path) -> str:
    dit = []
    for d in dossiers:
        for f in sorted((d / station).iterdir()) if (d / station).is_dir() else []:
            if f.name not in PLACES:
                raise Echec("pièce inattendue : %s" % f)
            if f.name == "station.json" and json.loads(f.read_text(encoding="utf-8")).get("id") != station:
                raise Echec("%s est la fiche d'une autre station" % f)
            (releve / PLACES[f.name]).parent.mkdir(exist_ok=True)
            shutil.copyfile(f, releve / PLACES[f.name])
            dit.append("%s ← %s" % (PLACES[f.name], d.name))
    return "\n".join(dit) or "aucune pièce"


CREDITS_FR = tuple({"source": "IGN — " + n, "licence": "Licence Ouverte Etalab 2.0"} for n in ("BD TOPO", "BD ORTHO", "LiDAR HD"))
CREDIT_OFAC = {"source": "OFAC — registre des obstacles à la navigation aérienne", "licence": "Données ouvertes de la Confédération suisse, source à citer"}


def completer_credits(releve: Path) -> str:
    """Sources que le relevé ne connaissait pas : bâtiments, toits et lignes ajoutés après lui (contrôle « crédits »)."""
    f = releve / "station.json"
    fiche = json.loads(f.read_text(encoding="utf-8"))
    dit = " | ".join(str(c.get("source", "")) for c in fiche.setdefault("credits", []))
    voulu = [c for c in (CREDITS_FR if fiche.get("pays") == "FR" else ()) if c["source"].removeprefix("IGN — ") not in dit]
    if "OFAC" not in dit and any("OFAC" in g.read_text(encoding="utf-8", errors="replace") for g in releve.glob("*.json") if g != f):
        voulu.append(CREDIT_OFAC)
    fiche["credits"] += [dict(c) for c in voulu]
    f.write_text(json.dumps(fiche, ensure_ascii=False, indent=1), encoding="utf-8")
    return "crédits ajoutés : " + (", ".join(c["source"] for c in voulu) or "aucun")


def etapes_paquet(ch: Chaine, a, sortie: Path, reference: Path | None) -> list:
    st, r, py = ch.station, ch.releve, a.python
    fin = Etape("verifier", "paquet relu, rien de perdu ni de ralenti", faire=lambda: verifier(sortie, reference, a.admettre), releve=False,
                entrees=[reference] if reference else [])
    if st == DU_MOTEUR:
        base = reference or RACINE / "stations" / (st + ".cimes")
        c = [py, OUTILS / "empaqueter_station.py", base, "--sortie", sortie] + (["--cle", a.cle] if a.cle else [])
        return [Etape("paquet", "données du moteur jointes au paquet", [c], [base, RACINE / "moteur" / "data" / "station", OUTILS / "empaqueter_station.py"], [sortie], releve=False), fin]
    source = Path(a.releves) / st
    if not (source / "station.json").is_file():
        raise Echec("relevé absent : %s" % source)
    pieces = [Path(p).resolve() for p in (a.pieces or [RACINE / q for q in PIECES])]
    compl = Path(a.complements).resolve() / (st + ".json")

    def copie():
        shutil.rmtree(r, ignore_errors=True)
        avant = empreinte_de(source)
        shutil.copytree(source, r)          # (liens suivis : l'import les ignorerait)
        if empreinte_de(source) != avant:
            raise Echec("relevé modifié pendant la copie par un autre outil : relancer")

    return [
        Etape("copie", "copie de travail du relevé", faire=copie, entrees=[source], sorties=[r / "station.json", r / "relief.f32"]),
        Etape("pieces", "bâtiments, églises, décor et arbres des pays voisins", faire=lambda: poser_pieces(pieces, st, r), entrees=[p / st for p in pieces]),
        Etape("credits", "sources des bâtiments et des lignes ajoutés au relevé", faire=lambda: completer_credits(r)),
        Etape("complement", "compléments, vitesses, garages, tapis, virages, fiches", [[py, OUTILS / "completer_station.py", r, compl]],
              [compl, compl.parent / "donnees", *tables_du_complement()], [r / "moteur" / "fiches_info.json", r / "moteur" / "livrees.json"]),
        Etape("paquet", "paquet signé", faire=lambda: importer(r, sortie, a.cle, ch.base / "journaux" / "import.json"), sorties=[sortie], releve=False, commandes=[], entrees=[Path(outil_cimes())]),
        fin]


# --- station entière ----------------------------------------------------------------------------------------------------------

PLAN = {"id": str, "nom": str, "pays": str, "emprise": list, "domaines": list}
PLAN_LIBRE = {"nom_en": str, "sources_hd": list, "vda": str, "trains": bool, "fiches": str, "fuseau": str, "tlm": str, "note": str, "hors_domaine": str}


def lire_plan(f: Path) -> dict:
    p = json.loads(Path(f).read_text(encoding="utf-8"))
    for c, t in PLAN.items():
        if not isinstance(p.get(c), t):
            raise Echec("plan : « %s » manque ou est mal formé" % c)
    for c in p:
        if c not in PLAN and not (c in PLAN_LIBRE and isinstance(p[c], PLAN_LIBRE[c])):
            raise Echec("plan : « %s » inconnu ou mal formé" % c)
    if len(p["emprise"]) != 4 or not (p["emprise"][0] < p["emprise"][2] and p["emprise"][1] < p["emprise"][3]):
        raise Echec("plan : emprise = [sud, ouest, nord, est]")
    return p


def prealables(plan: dict) -> list:
    """Ce qui s'écrit à la main ou se cherche avant la chaîne : [(fait ?, quoi)]."""
    st, c = plan["id"], OUTILS / "complements"
    import frontieres
    import rangement_vehicules
    classiques = json.loads((c / "donnees" / "classiques_haute_montagne.json").read_text(encoding="utf-8"))
    rang = json.loads((OUTILS / "rangement_vehicules.json").read_text(encoding="utf-8"))["lignes"]
    return [((c / (st + ".json")).is_file(), "compléments écrits : outils/complements/%s.json" % st),
            (st in classiques, "classiques de haute montagne cherchées : outils/complements/donnees/classiques_haute_montagne.json"),
            ((c / "eglises" / (st + ".json")).is_file(), "églises recensées et regardées : outils/eglises.py recenser"),
            ((c / "batiments" / (st + ".json")).is_file(), "zones et familles des villages : outils/complements/batiments/%s.json" % st),
            (st in frontieres.lire_table(), "pays de l'emprise : outils/frontieres.py"),
            (st in rangement_vehicules.DOMAINES and st in rang, "garages : station dans DOMAINES, puis rapprocher, batiments, calculer (outils/rangement_vehicules.py)"),
            (bool(plan.get("fiches")) and Path(plan["fiches"]).is_file(), "fiches des reportages extraites : outils/fiches_remontees.py extraire, puis fiches (« fiches » du plan)")]


def exiger(plan: dict) -> str:
    manque = [q for ok, q in prealables(plan) if not ok]
    if manque:
        raise Echec("à préparer d'abord :\n    - " + "\n    - ".join(manque))
    return "tout est prêt"


def etapes_station(ch: Chaine, plan: dict, a, sortie: Path) -> list:
    st, r, py, o = ch.station, ch.releve, a.python, OUTILS
    hd, cache, osm = ch.base / "pack", ch.base / "cache", ch.base / "osm.json"
    hd.mkdir(exist_ok=True)
    cache.mkdir(exist_ok=True)
    m, compl = r / "moteur", o / "complements" / (st + ".json")
    sources = plan.get("sources_hd") or {"FR": ["ign"], "CH": ["swisstopo"]}.get(plan["pays"], [])
    suisse, aoste, france = "swisstopo" in sources, "vda" in sources, "ign" in sources
    if suisse or aoste:
        if not plan.get("tlm") or (aoste and not plan.get("vda")):
            raise Echec("plan : domaine suisse ou italien → « tlm » (swissTLM3D) et, en Vallée d'Aoste, « vda »")
    relever = [py, o / "releve_station.py", r, "--id", st, "--nom", plan["nom"], "--nom-en", plan.get("nom_en", plan["nom"]), "--pays", plan["pays"],
               "--emprise", ",".join("%.5f" % v for v in plan["emprise"]), "--fuseau", plan.get("fuseau", "Europe/Paris")]

    def pack(nom, quoi, *mots, entrees=(), sorties=(), releve=False):
        c = [[py, o / "pack_hd_station.py", r, x, hd, "--sources=" + ",".join(sources)] + (["--vda=" + plan["vda"]] if aoste else []) for x in mots]
        return Etape(nom, quoi, c, list(entrees), list(sorties), releve=releve)

    def cuisson():
        import pack_hd_station as P
        P.SOURCES[:] = sources
        P.regler(str(r))
        godot = shutil.which("godot") or shutil.which("godot4")
        if not godot:
            raise Echec("godot introuvable")
        subprocess.run([godot, "--headless", "--path", str(RACINE / "moteur"), "-s", "cuisson_ortho_hd.gd", "--", "--ortho=%s" % (hd / "ortho"),
                        "--sortie=%s" % (hd / "ortho.pnhd"), "--ni=%d" % P.NI, "--nj=%d" % P.NJ], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def bordereau():
        d = ch.base / "pack_signe"
        shutil.rmtree(d, ignore_errors=True)
        d.mkdir()
        for n in ("relief.pnhd", "arbres.pnhd", "ortho.pnhd"):
            if (hd / n).is_file():
                os.link(hd / n, d / n)
        from cimes_lanceur import coeur
        c = [outil_cimes(), "pack", "signer", str(d), str(d / "pack_hd.cimes"), "--station", str(sortie)]
        c += ["--cle", a.cle, *[x for k in coeur.cles_publiques() for x in ("--cle-publique", k)]] if a.cle else ["--dev"]
        q = subprocess.run(c, capture_output=True, text=True, check=False)
        if q.returncode:
            raise Echec("cimes pack signer : " + (q.stderr or q.stdout).strip()[-300:])

    def archives():
        d = ch.base / "archives"
        shutil.rmtree(d, ignore_errors=True)
        d.mkdir()
        return "\n".join(str(f) for f in archiver(ch.base / "pack_signe", st, d))

    e = [Etape("releve", "remontées, pistes, bâtiments de la carte, relief à 25 m (réseau)", [[*relever, "--garder-osm", osm]], [o / "releve_station.py"], [r / "station.json", osm]),
         pack("telechargement", "relief, végétation et photo au mètre (réseau, long, reprend les tuiles déjà là)",
              *(["telecharger", "lambert"] if france else []), *(["suisse", "mnh_suisse"] if suisse else []), *(["aoste"] if aoste else []), *(["ortho_secours"] if suisse or aoste else [])),
         Etape("recalage", "relevé refait sur le sol au mètre", [[*relever, "--osm", osm, "--relief-hd", hd]], [], [r / "relief.f32"]),
         pack("relief", "pyramide du relief et sol à 5 m du paquet", "relief", "relief_fin", sorties=[hd / "relief.pnhd", m / "relief_fin.bin"], releve=True),
         Etape("horizon", "relief lointain et silhouettes", [[py, o / "relief_lointain.py", r], [py, o / "relief_lointain.py", r, "--horizon"]], [], [m / "relief_lointain.json", m / "relief_horizon.json"]),
         Etape("prealables", "ce qui s'écrit à la main est là", faire=lambda: exiger(plan), releve=False),
         Etape("corrections", "genres, vitesses et places incohérents", [[py, o / "corriger_remontees.py", r, "--ecrire"]], [o / "corriger_remontees.py"]),
         Etape("fiches", "valeurs des reportages", [[py, o / "fiches_remontees.py", "poser", plan.get("fiches", "absent"), r, *[x for d in plan["domaines"] for x in ("--domaine", d)]]],
               [plan.get("fiches", "absent")])]
    if plan.get("trains"):
        e.append(Etape("trains", "voies relevées sur le sol au mètre", [[py, o / "releve_trains.py", r, "--relief-hd", hd, "--complement", compl]], [compl], [m / "trains.json"]))
    e.append(Etape("complement", "compléments, vitesses, garages, tapis, crêtes, virages, fiches affichées", [[py, o / "completer_station.py", r, compl]],
                   [compl, *tables_du_complement()], [m / "fiches_info.json", m / "livrees.json"]))
    if plan["pays"] == "CH" or suisse:
        e.append(Etape("pylones", "pylônes du registre suisse", [[py, o / "pylones_suisse.py", r, "--ecrire"]]))
    # décor APRÈS le complément : un édifice écarte le chalet générique de sa place
    if france:
        e.append(pack("decor", "bâtiments en 3D, routes, barrages", "decor", sorties=[m / "decor.bin"], releve=True))
    if suisse or aoste:
        e.append(Etape("voisins", "bâtiments et routes des pays voisins", [[py, o / "lieux_voisins.py", "decor", r, cache, plan["tlm"]]], [], [m / "decor.bin"]))
    e.append(pack("arbres", "arbres mesurés, retirés des toits et des lignes", "arbres", *(["batiments"] if france else []), *(["batiments_osm"] if suisse else []), sorties=[hd / "arbres.pnhd"]))
    if suisse or aoste:
        e.append(Etape("arbres_voisins", "forêt des versants sans arbres", [[py, o / "arbres_voisins.py", r, cache, plan["tlm"], "--pack=%s" % hd]], [], [m / "arbres_voisins.pnhd"]))
    zones, egl = o / "complements" / "batiments" / (st + ".json"), o / "complements" / "eglises" / (st + ".json")
    return e + [
        Etape("batiments", "villages relevés", [[py, o / "batiments_releves.py", r, cache]], [zones], [m / "batiments.bin"]),
        Etape("eglises", "églises et chapelles", [[py, o / "eglises.py", "ecrire", r]], [egl], [m / "eglises.json"]),
        Etape("paquet", "paquet signé", faire=lambda: importer(r, sortie, a.cle, ch.base / "journaux" / "import.json"), sorties=[sortie], releve=False),
        Etape("verifier", "paquet relu par le cœur", faire=lambda: verifier(sortie, None), releve=False),
        Etape("photo", "photo aérienne cuite par le moteur", faire=cuisson, sorties=[hd / "ortho.pnhd"], moteur=True, releve=False),
        Etape("bordereau", "décor haute définition signé", faire=bordereau, sorties=[ch.base / "pack_signe" / "pack_hd.cimes"], releve=False),
        Etape("archives", "décor en archives pour le lanceur", faire=archives, releve=False)]


def sceller(releve: Path) -> Path:
    """Garde les sommes du relevé publié, à côté de target/releves : le contrôle signalera toute modification faite ensuite."""
    import controler_station as K
    if not (releve / "station.json").is_file():
        raise Echec("relevé absent : %s" % releve)
    d = releve.parent.with_name(K.SOMMES)
    d.mkdir(exist_ok=True)
    f = d / (releve.name + ".json")
    f.write_text(json.dumps({"date": time.strftime("%Y-%m-%d %H:%M"), "version": (RACINE / "VERSION").read_text(encoding="utf-8").strip(),
                             "fichiers": K.sommes_releve(releve)}, indent=1), encoding="utf-8")
    return f


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("quoi", choices=("paquet", "station", "etapes", "sceller"))
    p.add_argument("cibles", nargs="+")
    p.add_argument("--travail", type=Path, default=RACINE / "target" / "fabrication")
    p.add_argument("--sortie", type=Path, default=RACINE / "build", help="dossier des paquets")
    p.add_argument("--prefixe", default="essai", help="paquet écrit dans SORTIE/<préfixe>-<station>.cimes")
    p.add_argument("--reference", default="", help="préfixe des paquets auxquels comparer (rien perdu, rien ralenti)")
    p.add_argument("--releves", type=Path, default=RACINE / "target" / "releves")
    p.add_argument("--complements", type=Path, default=OUTILS / "complements", help="« paquet » : compléments d'une autre version (comparaison à un paquet publié)")
    p.add_argument("--pieces", action="append", default=[])
    p.add_argument("--cle", default="", help="chemin de la clé de signature ; sans elle le paquet ne s'ouvre qu'en essai")
    p.add_argument("--python", default=sys.executable)
    p.add_argument("--refaire", default="")
    p.add_argument("--jusqu-a", default="")
    p.add_argument("--moteur", action="store_true", help="autorise les étapes qui lancent Godot")
    p.add_argument("--admettre", action="append", default=[], metavar="CLE", help="remontée dont la perte ou la baisse de vitesse a été DÉCIDÉE")
    p.add_argument("--ecraser", action="store_true", help="remplace un paquet fait ailleurs")
    p.add_argument("--garder", action="store_true", help="garde la copie du relevé après un paquet")
    a = p.parse_args()
    if a.cle and not Path(a.cle).is_file():
        p.error("clé absente")
    if a.quoi == "sceller":
        for st in a.cibles:
            print(sceller(a.releves.resolve() / st))
        return 0
    a.sortie.mkdir(parents=True, exist_ok=True)
    rates = 0
    for cible in a.cibles:
        plan = None if a.quoi == "paquet" else lire_plan(Path(cible))
        st = plan["id"] if plan else cible
        sortie = (a.sortie / ("%s-%s.cimes" % (a.prefixe, st))).resolve()
        ref = (a.sortie / ("%s-%s.cimes" % (a.reference, st))).resolve() if a.reference else None
        print("== %s" % st, flush=True)
        try:
            ch = Chaine(st, a.travail, a.moteur)
            if ref and not ref.is_file():
                raise Echec("référence absente : %s" % ref)
            if a.quoi != "etapes" and sortie.exists() and not ch.etat and not a.ecraser:
                raise Echec("%s existe déjà et ne vient pas d'ici : autre --prefixe, ou --ecraser" % sortie)
            etapes = etapes_station(ch, plan, a, sortie) if plan else etapes_paquet(ch, a, sortie, ref)
            if a.quoi == "etapes":
                for e, v in zip(etapes, ch.empreintes(etapes)):
                    print("  %-9s %-15s %s%s" % ("fait" if ch.etat.get(e.nom, {}).get("empreinte") == v else "à faire", e.nom, e.quoi, " [moteur]" if e.moteur else ""))
                for ok, q in prealables(plan):
                    print("  %-9s préalable : %s" % ("prêt" if ok else "À ÉCRIRE", q))
                continue
            fini = ch.lancer(etapes, a.refaire, a.jusqu_a)
            if fini and sortie.is_file():
                print("  PAQUET %s, %d octets" % (sortie, sortie.stat().st_size))
                for q in comparer(sortie, ref) if ref else []:
                    print("    écart : " + q)
                if not plan and not a.garder:
                    ch.ranger(etapes)
        except Echec as err:
            print("  ÉCHEC : %s" % err)
            rates += 1
    return 1 if rates else 0


if __name__ == "__main__":
    sys.exit(main())
