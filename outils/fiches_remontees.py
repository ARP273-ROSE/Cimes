#!/usr/bin/env python3
"""Fiches chiffrées des remontées, tirées d'une copie locale de reportages (pages HTML à « champ : valeur »).

  fiches_remontees.py extraire SORTIE.json COPIE [COPIE …]   lit chaque copie (_manifest.json + reportages/*.html)
  fiches_remontees.py fiches BRUT.json SORTIE.json           une fiche chiffrée par reportage
  fiches_remontees.py poser FICHES.json RELEVE --domaine MOT [--domaine MOT …]
                                                             rapproche les fiches des remontées d'un relevé par le
                                                             nom et le genre, et écrit les valeurs dans leurs fichiers

La copie n'est que lue ; rien n'est téléchargé. Les sorties restent hors du dépôt : seules des valeurs numériques
(longueur, dénivelé, vitesse, débit, nombre de pylônes, année…) et des noms de remontées passent dans un paquet,
jamais un texte ni une image de la source.
"""
import argparse
import html
import json
import math
import re
import sys
import unicodedata
from pathlib import Path

# nom de champ de la source (sans accents, minuscules) → clé de la fiche
CHAMPS = {
    "longueur developpee": "longueur", "longueur": "longueur", "longueur suivant la pente": "longueur",
    "longueur horizontale": "longueur_h",
    "altitude inferieure": "alt_aval", "altitude superieure": "alt_amont", "altitude de depart": "alt_aval", "altitude d'arrivee": "alt_amont",
    "vitesse d'exploitation theorique": "vitesse", "vitesse en ligne": "vitesse", "vitesse nominale": "vitesse",
    "debit montee theorique": "debit", "debit theorique": "debit", "debit horaire": "debit", "debit montee": "debit",
    "temps de montee": "trajet_s", "nombre de sieges": "vehicules", "nombre de cabines": "vehicules", "nombre d'agres": "vehicules",
    "nombre de perches": "vehicules", "puissance installee": "puissance_kw", "puissance du moteur": "puissance_kw",
    "puissance moteur": "puissance_kw", "nombre de places": "places",
    "denivelee": "denivele", "denivele": "denivele",
    "altitude aval": "alt_aval", "altitude gare aval": "alt_aval", "altitude amont": "alt_amont", "altitude gare amont": "alt_amont",
    "vitesse d'exploitation": "vitesse", "vitesse maximale": "vitesse_max", "vitesse": "vitesse",
    "debit": "debit", "debit a la montee": "debit", "debit maximum": "debit",
    "nombre de pylones": "pylones", "nb pylones": "pylones",
    "annee de construction": "annee", "annee de mise en service": "annee",
    "vitesse d'exploitation maximale": "vitesse", "duree du parcours": "trajet_s", "duree du trajet": "trajet_s",
    "debit a la montee et a la descente": "debit", "debit de lancement": "debit", "longueur inclinee": "longueur",
    "puissance du moteur principal": "puissance_kw",
    "capacite": "places", "nombre de vehicules": "vehicules", "espacement": "espacement",
    "diametre du cable": "cable_mm", "puissance developpee": "puissance_kw", "puissance": "puissance_kw",
    "pente maximale": "pente_max", "pente maxi": "pente_max", "pente moyenne": "pente_moy",
    "temps de trajet": "trajet_s", "duree du parcours": "trajet_s",
}
POSITIONS = {"gare motrice": "motrice", "emplacement motrice": "motrice", "motrice": "motrice",
             "gare tension": "tension", "emplacement tension": "tension", "tension": "tension"}
SENS = {"sens de montee": "sens", "sens de la montee": "sens", "sens de la ligne": "sens"}
# code du titre → famille du relevé
GENRES = (("TSD", "telesiege_debrayable"), ("TSF", "telesiege_fixe"), ("TCD", "telecabine"), ("TMX", "telemixte"),
          ("TKD", "teleski"), ("TKE", "teleski"), ("TKF", "teleski"), ("TK", "teleski"), ("TPH", "telepherique"),
          ("FUNI", "funiculaire"), ("FUN", "funitel"), ("DMC", "telecabine"), ("3S", "telecabine"), ("TC", "telecabine"),
          ("TS", "telesiege_fixe"), ("TR", "tapis"))
BORNES = {"longueur": (20, 12000), "longueur_h": (20, 12000), "denivele": (0, 3500), "alt_aval": (0, 4500), "alt_amont": (0, 4500),
          "vitesse": (0.2, 15), "vitesse_max": (0.2, 15), "debit": (50, 6000), "pylones": (0, 80), "annee": (1900, 2100),
          "places": (1, 250), "vehicules": (1, 600), "espacement": (2, 3000), "cable_mm": (8, 90), "puissance_kw": (2, 5000),
          "pente_max": (0, 120), "pente_moy": (0, 120), "trajet_s": (10, 3600)}


def sans_accent(t: str) -> str:
    t = unicodedata.normalize("NFKD", t.replace("’", "'").replace("œ", "oe"))
    return "".join(c for c in t if not unicodedata.combining(c)).lower().strip()


def nombre(t: str):
    """Premier nombre d'une valeur (« 1 234,5 m » → 1234.5), ou None."""
    m = re.search(r"-?\d[\d  ]*(?:[.,]\d+)?", t)
    if not m:
        return None
    try:
        return float(m.group(0).replace(" ", "").replace(" ", "").replace(",", "."))
    except ValueError:
        return None


def duree(t: str):
    """« 6 min 30 s », « 6'30 », « 390 s » → secondes."""
    t = sans_accent(t)
    m = re.search(r"(\d+)\s*(?:min|mn|')\s*(\d+)?", t)
    if m:
        return float(m.group(1)) * 60 + float(m.group(2) or 0)
    v = nombre(t)
    return v if v is not None and "s" in t else (v * 60 if v is not None else None)


# champs qui décrivent l'appareil lui-même (et non ses véhicules ou son câble)
CHAMPS_APPAREIL = {n for n, c in CHAMPS.items() if c in ("longueur", "longueur_h", "alt_aval", "alt_amont", "vitesse",
                                                          "vitesse_max", "debit", "trajet_s", "denivele", "annee",
                                                          "pente_max", "pente_moy", "pylones", "puissance_kw")}


# Constructeur de la remontée d'après l'adresse du reportage (« reportage-tcd10-d-orelle-doppelmayr-8285.html ») : le
# site y classe chaque appareil par son constructeur. Prime sur le champ « Constructeur » de la page, qui est parfois
# celui du câble (Fatzer, Arcelor Mittal, Trefileurope…) ou des cabines (CWA, Sigma…) — audit du 11/12/2026.
CONSTRUCTEURS_ADRESSE = {
    "poma": "Poma", "pomagalski": "Poma", "mautino": "Montaz Mautino", "leitner": "Leitner",
    "doppelmayr": "Doppelmayr", "garaventa": "Garaventa", "montagner": "Montagner", "roll": "Von Roll",
    "gmm": "GMM", "skirail": "Skirail", "agamatic": "Agamatic", "bartholet": "Bartholet", "bmf": "Bartholet",
    "habegger": "Habegger", "ingelo": "Ingélo", "buhler": "Bühler", "agudio": "Agudio", "muller": "GMD Müller",
    "finotello": "Finotello", "montaval": "Montaval", "graffer": "Graffer", "baco": "Baco", "nascivera": "Nascivera",
    "duport": "Duport", "giovanola": "Giovanola", "lst": "LST", "kupfer": "Kupfer", "applevage": "Applevage",
    "weber": "Weber", "transcable": "Transcâble", "idm": "IDM", "oehler": "Oehler", "marchisio": "Marchisio",
    "mecalift": "Mecalift", "holzl": "Hölzl", "borer": "Borer", "gimar": "Gimar", "neyrpic": "Neyrpic", "axet": "Axet",
}
# fabricants de câbles et de véhicules : jamais pris pour le constructeur d'une remontée
COMPOSANTS = ("arcelor", "fatzer", "trefileurope", "teufelberger", "redaelli", "casar", "brugg", "cwa", "sigma",
              "carvatech", "gangloff", "frey", "tissage")


def constructeur_adresse(nom_page: str) -> str:
    m = re.match(r"reportage-(.+)-\d+\.html$", nom_page or "")
    return CONSTRUCTEURS_ADRESSE.get(m.group(1).rsplit("-", 1)[-1], "") if m else ""


def fiche_actuelle(paires: list, titre: str) -> dict:
    """Une page décrit souvent les appareils d'avant (remplacés) puis l'actuel, chacun avec sa fiche : les champs
    sont découpés en fiches (une fiche commence quand un champ déjà vu revient), et l'on garde celle de l'appareil
    du titre — même nombre de places, sinon la dernière des plus fournies. Les balanciers « P1 », « P2 »… sont
    toujours ceux de l'appareil actuel."""
    blocs, courant = [], {}
    rubrique = ""
    for nom, valeur in paires:
        if re.fullmatch(r"P ?\d{1,2}\s*[A-Za-z]?", nom):
            continue
        # (« * Caractéristiques du câble », « * Caractéristiques des véhicules » : leur constructeur n'est pas celui
        # de la remontée — Fatzer, CWA…)
        if nom.startswith("*"):
            rubrique = sans_accent(nom)
            continue
        if sans_accent(nom) == "constructeur" and ("cable" in rubrique or "vehicule" in rubrique):
            nom = "Constructeur (%s)" % ("câble" if "cable" in rubrique else "véhicules")
        if nom in courant:
            blocs.append(courant)
            courant = {}
        courant[nom] = valeur
    blocs.append(courant)
    # sous-sections d'un appareil (véhicules, câble : chacune a son « Constructeur », qui ouvrait un bloc) : un bloc
    # sans aucune caractéristique de l'appareil est rattaché au précédent, sans rien y écraser. Le bloc des cabines
    # l'emportait sinon (sa capacité est celle du titre) : constructeur des cabines ou du câble pris pour celui de la
    # remontée, vitesse et année perdues (TCD10 d'Orelle : CWA au lieu de Doppelmayr, retour d'utilisateur du 11/12/2026)
    fusion = []
    for bloc in blocs:
        if fusion and not any(sans_accent(nom) in CHAMPS_APPAREIL for nom in bloc):
            for nom, valeur in bloc.items():
                fusion[-1].setdefault(nom, valeur)
        else:
            fusion.append(bloc)
    # (en-tête répété avant la fiche — « Année de construction » puis exploitant, constructeur… — : rattaché à la suite)
    if len(fusion) > 1 and not any(sans_accent(nom) in CHAMPS_APPAREIL - {"annee de construction"} for nom in fusion[0]):
        for nom, valeur in fusion[0].items():
            # (le constructeur de l'en-tête est celui de la remontée ; celui de la suite peut être le câblier)
            if sans_accent(nom) == "constructeur":
                fusion[1][nom] = valeur
            else:
                fusion[1].setdefault(nom, valeur)
        fusion.pop(0)
    blocs = fusion
    code = re.search(r"\(([A-Z]+)\s*(\d+)?", titre)
    places = int(code.group(2)) if code and code.group(2) else None

    def note(k):
        bloc = blocs[k]
        cap = next((nombre(val) for nom, val in bloc.items() if sans_accent(nom) in ("capacite", "nombre de places")), None)
        utiles = sum(1 for nom in bloc if sans_accent(nom) in CHAMPS)
        return (1 if places is not None and cap == places else 0, min(utiles, 6), k)

    choisi = dict(blocs[max(range(len(blocs)), key=note)]) if blocs else {}
    for nom, valeur in paires:
        if re.fullmatch(r"P ?\d{1,2}\s*[A-Za-z]?", nom):
            choisi.setdefault(nom, valeur)
    return choisi


def extraire(copies, sortie):
    out = {}
    for copie in copies:
        racine = Path(copie)
        manifeste = json.loads((racine / "_manifest.json").read_text(encoding="utf-8"))
        for ident, v in manifeste.items():
            if not isinstance(v, dict) or not v.get("ok") or not v.get("nom"):
                continue
            page = racine / "reportages" / Path(str(v["nom"])).name
            try:
                t = page.read_text(encoding="utf-8", errors="replace")
            except OSError:
                continue
            x = re.sub(r"<script.*?</script>|<style.*?</style>", "", t, flags=re.S)
            x = html.unescape(re.sub(r"<[^>]+>", "\n", x))
            x = re.sub(r"\n\s*\n+", "\n", re.sub(r"[ \t\xa0]+", " ", x))
            # deux mises en page selon l'âge du reportage : « champ ⏎ : valeur » et « champ : ⏎ valeur »
            paires = {}
            for motif in (r"\n([^\n:]{2,60})\n ?:([^\n]{1,90})", r"\n([^\n:]{2,60}) ?:\n ?([^\n:]{1,90})(?=\n)"):
                for m in re.finditer(motif, x):
                    paires.setdefault(m.start(), (m.group(1).strip(), m.group(2).strip()))
            champs = fiche_actuelle([paires[k] for k in sorted(paires)], str(v.get("titre", "")))
            out["%s:%s" % (racine.name, ident)] = {"titre": v.get("titre", ""), "ariane": v.get("ariane") or [], "champs": champs,
                                                   "constructeur": constructeur_adresse(str(v["nom"]))}
    Path(sortie).write_text(json.dumps(out, ensure_ascii=False), encoding="utf-8")
    print(len(out), "reportages lus")


def fiche(brut: dict) -> dict:
    titre = str(brut.get("titre", ""))
    f = {"nom": titre, "domaine": [str(a) for a in brut.get("ariane", [])[:-1]]}
    code = re.search(r"\(([A-Z0-9]+)[ )x]", titre) or re.search(r"\(([A-Z0-9]+)", titre)
    if code:
        f["code"] = code.group(1)
        for prefixe, famille in GENRES:
            if code.group(1).startswith(prefixe):
                f["famille"] = famille
                break
        p = re.search(r"(\d+)$", code.group(1))
        if p and f.get("famille") != "teleski":
            f["places"] = float(p.group(1))
    if "famille" not in f and sans_accent(titre).startswith("funiculaire"):
        f["famille"] = "funiculaire"
    # (le nom propre : ce qui suit le code entre parenthèses)
    f["nom_court"] = re.sub(r"^\s*(?:du|de la|de l'|des|de|d'|le|la|les)\s+", "", re.sub(r"^.*?\)\s*", "", titre.replace("’", "'")), flags=re.I).strip()
    for nom, valeur in brut.get("champs", {}).items():
        n = sans_accent(nom)
        if n in CHAMPS:
            cle = CHAMPS[n]
            v = duree(valeur) if cle == "trajet_s" else nombre(valeur)
            if cle == "espacement" and v is not None and re.search(r"\d\s*(?:s|sec|secondes?)\b", sans_accent(valeur)):
                # (donné en secondes sur certaines fiches : gardé à part, converti avec la vitesse au moment de poser)
                if 2.0 <= v <= 600.0:
                    f.setdefault("espacement_s", v)
                continue
            if v is not None and BORNES[cle][0] <= v <= BORNES[cle][1]:
                f.setdefault(cle, v)
        elif n in POSITIONS:
            v = sans_accent(valeur)
            if v.startswith("aval") or v.startswith("amont"):
                f.setdefault(POSITIONS[n], "aval" if v.startswith("aval") else "amont")
        elif n in SENS:
            v = sans_accent(valeur)
            if "gauche" in v or "droite" in v:
                f.setdefault("sens", "gauche" if "gauche" in v else "droite")
        elif n == "constructeur" and not any(c in sans_accent(valeur) for c in COMPOSANTS):
            f.setdefault("constructeur", re.sub(r"[^\w .&/()'-]", "", valeur)[:60].strip())
    if brut.get("constructeur"):
        f["constructeur"] = str(brut["constructeur"])
    # (« vitesse maximale » seule : c'est la vitesse d'exploitation de la fiche)
    if "vitesse" not in f and "vitesse_max" in f:
        f["vitesse"] = f["vitesse_max"]
    return f


def balanciers(valeur: str):
    """« 8S/6S », « 4S + 8S / 4S + 8S », « 12C/12C », « 4S/C - 4S/C », « Support/Compression » → (montée, descente),
    chacun une liste [nombre de galets ou 0, « S » | « C » | « SC »] ; None si la valeur n'est pas un balancier."""
    v = sans_accent(valeur).upper()
    mots_seuls = not re.search(r"\d", v) and ("SUPPORT" in v or "COMPRESSION" in v)
    v = v.replace("SUPPORT", "S").replace("COMPRESSION", "C")
    v = re.sub(r"S\s*-\s*C", "SC", v)
    if " - " in v:
        cotes = [c.replace("S/C", "SC") for c in v.split(" - ")]
    elif mots_seuls and re.fullmatch(r"\s*S\s*/\s*C\s*", v):
        cotes = ["SC"]
    else:
        cotes = re.split(r"[/|]", v)
    sortie = []
    for cote in cotes[:2]:
        if re.search(r"[^0-9SC+ ,.()ET]", cote):
            return None
        liste = [[min(int(n or 0), 40), t] for n, t in re.findall(r"(\d+)?\s*(SC|S|C)", cote)][:4]
        if not liste:
            return None
        sortie.append(liste)
    if not sortie:
        return None
    return sortie[0], sortie[-1]


def pylones_de(champs: dict) -> list:
    """Balanciers pylône par pylône, de l'aval vers l'amont, d'après les champs « P1 », « P2 »…"""
    vus = {}
    for nom, valeur in champs.items():
        m = re.fullmatch(r"P ?(\d{1,2})\s*[A-Za-z]?", nom.strip())
        b = balanciers(valeur) if m else None
        if b:
            vus.setdefault(int(m.group(1)), b)
    return [{"n": n, "montee": vus[n][0], "descente": vus[n][1]} for n in sorted(vus)][:80]


def hauteur_profil(profil, d):
    for (d0, h0), (d1, h1) in zip(profil, profil[1:]):
        if d <= d1:
            return h0 + (h1 - h0) * (d - d0) / max(d1 - d0, 1e-6)
    return profil[-1][1]


def completer_pylones(profil, ds, manquants: int, hauteur: float = 10.0, garde: float = 6.5, h_gare: float = 4.0,
                      ecart: float = 40.0, besoin: float = 0.5):
    """Pylônes relevés (abscisses `ds`) moins nombreux que ceux de la fiche : chacun des `manquants` est posé dans la
    portée où un câble tendu en ligne droite (têtes à `hauteur` m, câble à `h_gare` m en gare, garde réduite à
    l'approche des gares comme dans le jeu) passe le plus sous la garde, au point le plus bas, à `ecart` m au moins de
    ses appuis — et seulement si la ligne en manque d'au moins `besoin` m : sinon rien n'est inventé (une fiche peut
    compter un pylône de gare, ou être celle d'un autre appareil). ESTIMÉ."""
    longueur = profil[-1][0]
    ds = sorted(float(d) for d in ds)

    def garde_en(x):
        u = min(max(min(x, longueur - x) / 40.0, 0.0), 1.0)
        return (h_gare - 0.5) + (garde - h_gare + 0.5) * u * u * (3.0 - 2.0 * u)

    for _ in range(manquants):
        pts = ([(0.0, hauteur_profil(profil, 0.0) + h_gare)] + [(d, hauteur_profil(profil, d) + hauteur) for d in ds]
               + [(longueur, hauteur_profil(profil, longueur) + h_gare)])
        meilleur, lieu = besoin, None
        for k in range(len(pts) - 1):
            (xa, ya), (xb, yb) = pts[k], pts[k + 1]
            x = xa + ecart
            while x <= xb - ecart:
                manque = hauteur_profil(profil, x) + garde_en(x) - (ya + (yb - ya) * (x - xa) / (xb - xa))
                if manque > meilleur:
                    meilleur, lieu = manque, x
                x += 2.0
        if lieu is None:
            break
        ds = sorted(ds + [round(lieu, 2)])
    return ds


def placer_pylones(profil, natures, marge: float = 18.0, pas: float = 10.0):
    """Abscisses de `len(natures)` pylônes le long du profil [[d, h], …], de l'aval vers l'amont, quand leurs
    positions ne sont pas relevées. Règle : portées régulières, corrigées par le terrain — un pylône support va
    sur une bosse (rupture convexe), un pylône de compression dans un creux ; l'ordre des natures est celui de la
    fiche. Choix par programmation dynamique sur des positions candidates tous les `pas` mètres."""
    n = len(natures)
    longueur = profil[-1][0]
    if n == 0 or longueur < 2 * marge + pas:
        return []
    cand = [marge + k * pas for k in range(int((longueur - 2 * marge) / pas) + 1)]
    if len(cand) < n:
        return [round(longueur * (k + 1) / (n + 1), 2) for k in range(n)]
    # courbure du terrain sur 60 m : positive sur une bosse (le terrain passe au-dessus de sa corde)
    bosse = [hauteur_profil(profil, d) - 0.5 * (hauteur_profil(profil, max(d - 30.0, 0.0)) + hauteur_profil(profil, min(d + 30.0, longueur)))
             for d in cand]
    ideale = longueur / (n + 1)

    def cout_lieu(i, nature):
        signe = -1.0 if nature == "C" else (0.0 if nature == "SC" else 1.0)
        return -signe * max(-6.0, min(6.0, bosse[i])) * 0.5

    def cout_portee(l):
        return ((l - ideale) / ideale) ** 2 * 4.0 + (1e6 if l < 12.0 else 0.0)

    inf = float("inf")
    cout = [cout_portee(cand[i]) + cout_lieu(i, natures[0]) for i in range(len(cand))]
    traces = []
    for k in range(1, n):
        nouveau, trace = [inf] * len(cand), [-1] * len(cand)
        for i in range(k, len(cand)):
            lieu = cout_lieu(i, natures[k])
            for j in range(k - 1, i):
                c = cout[j] + cout_portee(cand[i] - cand[j]) + lieu
                if c < nouveau[i]:
                    nouveau[i], trace[i] = c, j
        cout = nouveau
        traces.append(trace)
    fin = min(range(len(cand)), key=lambda i: cout[i] + cout_portee(longueur - cand[i]))
    if cout[fin] == inf:
        return [round(longueur * (k + 1) / (n + 1), 2) for k in range(n)]
    lieux = [fin]
    for trace in reversed(traces):
        lieux.append(trace[lieux[-1]])
    return [round(cand[i], 2) for i in reversed(lieux)]


def nature_de(b: dict) -> str:
    types = {t for _, t in b["montee"]}
    return "C" if types == {"C"} else ("S" if types == {"S"} else "SC")


def fiches(brut_json, sortie):
    brut = json.loads(Path(brut_json).read_text(encoding="utf-8"))
    out = {}
    for k, v in brut.items():
        out[k] = fiche(v)
        detail = pylones_de(v.get("champs", {}))
        if detail:
            out[k]["pylones_detail"] = detail
    Path(sortie).write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
    pleines = sum(1 for f in out.values() if "longueur" in f)
    print("%d fiches, %d avec leur longueur, %d avec leur nombre de pylônes, %d avec leurs balanciers pylône par pylône"
          % (len(out), pleines, sum(1 for f in out.values() if "pylones" in f), sum(1 for f in out.values() if "pylones_detail" in f)))


MOTS_VIDES = {"du", "de", "la", "le", "les", "des", "d", "l", "et", "a", "au", "aux", "express", "telesiege", "teleski", "telecabine",
              "tk", "ts", "tc", "tsd", "tsf", "tkd", "tke", "tcd", "tph", "i", "ii", "1", "2"}


def mots(t: str) -> set:
    return {m for m in re.split(r"[^a-z0-9]+", sans_accent(t)) if m and m not in MOTS_VIDES}


def familles_proches(a: str, b: str) -> bool:
    sieges = {"telesiege_debrayable", "telesiege_fixe", "telemixte"}
    return a == b or (a in sieges and b in sieges) or {a, b} <= {"telecabine", "telemixte", "funitel"} or (
        "trois_s" in (a, b) and {a, b} <= {"trois_s", "telecabine", "telepherique"})


def poser(fiches_json, releve, domaines):
    toutes = json.loads(Path(fiches_json).read_text(encoding="utf-8"))
    cherche = [sans_accent(d) for d in domaines]
    candidates = {k: f for k, f in toutes.items() if any(c in sans_accent(" ".join(f.get("domaine", []))) for c in cherche)}
    dossier = Path(releve)
    bilan = {"fiches_du_domaine": len(candidates), "posees": [], "pylones": [], "sans_fiche": [], "douteuses": []}
    prises = set()
    for chemin in sorted(dossier.glob("*.json")):
        if chemin.stem == "station":
            continue
        ligne = json.loads(chemin.read_text(encoding="utf-8"))
        nom_l, mots_l = str(ligne.get("nom", chemin.stem)), mots(str(ligne.get("nom", chemin.stem)))
        long_l = float(ligne["profil"][-1][0]) if ligne.get("profil") else 0.0
        meilleur, note_m = None, 0.0
        for k, f in candidates.items():
            if k in prises or not mots_l or ("famille" in f and not familles_proches(str(ligne.get("famille", "")), f["famille"])):
                continue
            commun = mots_l & mots(f.get("nom_court", ""))
            if not commun:
                continue
            note = len(commun) / max(len(mots_l | mots(f.get("nom_court", ""))), 1)
            if long_l > 0 and "longueur" in f:
                ecart = abs(f["longueur"] - long_l) / max(long_l, 1.0)
                note += 0.5 if ecart < 0.08 else (0.2 if ecart < 0.2 else -0.4)
            if note > note_m:
                meilleur, note_m = k, note
        if meilleur is None or note_m < 0.5:
            bilan["sans_fiche"].append(nom_l)
            continue
        f = candidates[meilleur]
        prises.add(meilleur)
        estime = [e for e in ligne.get("estime", [])]
        ligne.pop("fiche", None)

        def sur(champ, valeur, marque=None):
            ligne[champ] = valeur
            if marque in estime:
                estime.remove(marque)

        if "vitesse" in f:
            sur("vitesse", f["vitesse"], "vitesse")
        if "debit" in f:
            sur("debit", f["debit"])
        if "annee" in f:
            sur("annee", int(f["annee"]))
        if "constructeur" in f:
            sur("constructeur", f["constructeur"])
        if "cable_mm" in f:
            sur("diametre_cable", f["cable_mm"], "diametre_cable")
        if "sens" in f:
            sur("sens_droite", f["sens"] == "droite")
        if "places" in f and f.get("famille") != "teleski" and ligne.get("famille") not in ("telepherique", "funiculaire"):
            sur("places", int(f["places"]), "places")
        # espacement : celui de la fiche, sinon déduit du débit et de la vitesse (sièges et cabines en boucle)
        if ligne.get("famille") not in ("telepherique", "funiculaire", "tapis"):
            if "espacement" in f and 4.0 <= f["espacement"] <= 400.0:
                sur("espacement", f["espacement"], "espacement")
            elif "espacement_s" in f and 4.0 <= f["espacement_s"] * float(ligne.get("vitesse", 0.0)) <= 400.0:
                sur("espacement", round(f["espacement_s"] * float(ligne["vitesse"]), 1), "espacement")
            elif "debit" in f and "vitesse" in f:
                sur("espacement", min(max(round(f["vitesse"] * 3600.0 * float(ligne.get("places", 1) or 1) / f["debit"], 1), 6.0), 400.0), "espacement")
        # pylônes : balanciers de la fiche sur les positions relevées si le compte y est, sinon posés par la règle
        detail = f.get("pylones_detail", [])
        releves = ligne.get("pylones", [])
        positions_estimees = "position des pylônes" in estime
        nombre_fiche = len(detail) or int(f.get("pylones", 0))
        mode = "relevés"
        if detail and len(detail) == len(releves) and not positions_estimees:
            mode = "relevés, balanciers de la fiche"
        elif nombre_fiche and (positions_estimees or len(releves) < 0.7 * nombre_fiche) and ligne.get("profil"):
            # (relevé absent ou très incomplet : moins de 7 pylônes sur 10 de la fiche)
            natures = [nature_de(b) for b in detail] if detail else ["S"] * nombre_fiche
            ds = placer_pylones(ligne["profil"], natures)
            releves = [{"d": d, "montee": [[8, "S"]], "descente": [[6, "S"]]} for d in ds]
            mode = "posés par la règle (%d, d'après la fiche)" % len(ds)
            if "position des pylônes" not in estime:
                estime.append("position des pylônes")
        elif nombre_fiche and len(releves) < nombre_fiche <= len(releves) + 3 and ligne.get("profil") \
                and not str(ligne.get("famille", "")).startswith(("telepherique", "teleski")):
            # quelques pylônes oubliés par la carte (retour d'utilisateur du 11/12/2026 : le dernier pylône de Rosaël,
            # 21 à la fiche et 20 sur la carte, était un géant qui remettait le câble à plat bien avant la gare)
            ds = completer_pylones(ligne["profil"], [q["d"] for q in releves], min(nombre_fiche - len(releves), 2))
            anciens = {round(float(q["d"]), 2) for q in releves}
            ajoutes = [d for d in ds if round(d, 2) not in anciens]
            releves = sorted(releves + [{"d": d, "montee": [[8, "S"]], "descente": [[6, "S"]]} for d in ajoutes],
                             key=lambda q: float(q["d"]))
            ligne["pylones_ajoutes"] = ajoutes
            mode = "relevés (%d) + %d posés là où la ligne en manque (fiche : %d)" % (len(anciens), len(ajoutes), nombre_fiche)
        elif nombre_fiche and len(releves) != nombre_fiche:
            mode = "relevés (%d) ≠ fiche (%d) : relevés gardés" % (len(releves), nombre_fiche)
        if detail and len(detail) == len(releves):
            for py, b in zip(releves, detail):
                py["montee"] = [[n or 8, t] for n, t in b["montee"]]
                py["descente"] = [[n or 6, t] for n, t in b["descente"]]
            if "balanciers" in estime:
                estime.remove("balanciers")
        ligne["pylones"] = releves
        ligne["estime"] = estime
        ligne["source"] = str(ligne.get("source", "")).split(" ; fiche")[0] + " ; fiche de la remontée"
        chemin.write_text(json.dumps(ligne, ensure_ascii=False, indent=1), encoding="utf-8")
        bilan["pylones"].append([nom_l, mode])
        bilan["posees"].append([nom_l, f["nom"], round(note_m, 2)])
        if long_l > 0 and "longueur" in f and abs(f["longueur"] - long_l) / long_l > 0.2:
            bilan["douteuses"].append([nom_l, f["nom"], long_l, f["longueur"]])
    print(json.dumps(bilan, ensure_ascii=False, indent=1))
    return bilan


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    s = p.add_subparsers(dest="quoi", required=True)
    e = s.add_parser("extraire"); e.add_argument("sortie"); e.add_argument("copies", nargs="+")
    f = s.add_parser("fiches"); f.add_argument("brut"); f.add_argument("sortie")
    q = s.add_parser("poser"); q.add_argument("fiches"); q.add_argument("releve"); q.add_argument("--domaine", action="append", required=True)
    a = p.parse_args()
    if a.quoi == "extraire":
        extraire(a.copies, a.sortie)
    elif a.quoi == "fiches":
        fiches(a.brut, a.sortie)
    else:
        poser(a.fiches, a.releve, a.domaine)
    return 0


if __name__ == "__main__":
    sys.exit(main())
