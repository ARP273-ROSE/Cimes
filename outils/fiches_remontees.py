#!/usr/bin/env python3
"""Fiches chiffrées des remontées, tirées d'une copie locale de reportages (pages HTML à « champ : valeur »).

  fiches_remontees.py extraire SORTIE.json COPIE [COPIE …]   lit chaque copie (_manifest.json + reportages/*.html)
  fiches_remontees.py fiches BRUT.json SORTIE.json           une fiche chiffrée par reportage
  fiches_remontees.py debits FICHES.json RELEVE --domaine MOT [--ecrire]   relevé déjà complété : débit, vitesse et
                                                             espacement seulement (aucune vitesse ne baisse)
  fiches_remontees.py poser-recherche FICHES_WEB.json RELEVE   fiches trouvées ailleurs, déjà rattachées par clé
  fiches_remontees.py poser FICHES.json RELEVE --domaine MOT [--domaine MOT …]
                                                             rapproche les fiches des remontées d'un relevé (nom,
                                                             genre, places, longueur, altitudes des gares, tronçons
                                                             du complément de la station) et écrit les valeurs

La copie n'est que lue ; rien n'est téléchargé. Les sorties restent hors du dépôt : seules des valeurs numériques
(longueur, dénivelé, vitesse, débit, nombre de pylônes, année…) et des noms de remontées passent dans un paquet,
jamais un texte ni une image de la source.
"""
import argparse
import difflib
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
GENRES = (("TSCD", "telemixte"), ("TSD", "telesiege_debrayable"), ("TSF", "telesiege_fixe"), ("TCD", "telecabine"), ("TMX", "telemixte"),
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


# --- lecture de secours dans le corps du texte -----------------------------------------------------------------------
# Beaucoup de reportages donnent leurs caractéristiques en simples lignes de texte (« champ : valeur unité » dans un même
# paragraphe), que la lecture par cases ne voit pas. Seuls débit, vitesse, nombre de véhicules et espacement sont repris,
# avec leur unité, dans des bornes plausibles, et dans la seule fiche de l'appareil du titre ; au moindre doute, rien
# n'est pris et la raison est notée. Une valeur déjà lue n'est jamais remplacée : le désaccord est noté.
TEXTE_VEHICULES = r"(?:vehicules?|sieges?|cabines?|perches?|agres|suspentes?|enrouleurs?|bennes?)"
TEXTE_CHAMPS = (      # (clé, rang : le plus petit l'emporte, libellé entier sans accents)
    ("debit", 0, r"debit(?: horaire| a la montee| en montee| montee| \(montee\)| a la montee et a la descente| actuel| d'exploitation| opere)?"),
    ("debit", 1, r"debit (?:maxim(?:al|um|un)|maxi|max\.?|theorique|autorise|effectif maximal)(?: (?:theorique|maximal))?"
                 r"(?: (?:a la |en )?montee| \((?:a la )?montee\))?|debit (?:a la |en )?montee (?:theorique|autorise)"),
    ("debit", 2, r"debit provisoire(?: (?:a la )?montee)?"),
    ("debit", 2, r"debit (?:definitif|a terme)(?: (?:a la )?montee)?"),
    ("vitesse", 0, r"vitesses? (?:reelle )?d.exploitation(?: (?:normale|theorique))?(?: (?:a la|en) montee)?|vitesse(?: en ligne| nominale)?"),
    ("vitesse", 1, r"vitesse d.exploitation (?:maxi(?:male?|mum)?|max\.?)(?: theorique)?(?: a la montee)?"
                   r"|vitesse (?:maxi(?:male?|mum)?|max\.?|theorique) d.exploitation(?: (?:a la )?montee)?"),
    ("vitesse", 2, r"vitesse (?:maxi(?:male?|mum)?|max\.?)(?: en ligne)?|vitesse en ligne maximale"),
    ("vehicules", 0, r"nombre (?:total )?(?:de |d')" + TEXTE_VEHICULES + r"(?:/suspentes)?(?: total| en service| en ligne)?"),
    ("espacement", 0, r"(?:espacement|intervalle|cadencement)(?: (?:entre |des |de )?(?:les |deux |2 |chaque )?" + TEXTE_VEHICULES + r")?"),
    ("capacite", 0, r"capacite(?: (?:des|d.une?|par) " + TEXTE_VEHICULES + r")?|nombre de (?:personnes|places)(?: ?(?:/|par) ?" + TEXTE_VEHICULES + r")?"),
    ("longueur", 0, r"longueur (?:developpee|inclinee|suivant la pente|de la ligne|reelle)|longueur"),
    ("annee", 0, r"annee (?:de construction|de mise en service)"),
    ("pylones", 0, r"(?:nombre de |nb )pylones"),
)
TEXTE_CHAMPS = tuple((c, r, re.compile(m)) for c, r, m in TEXTE_CHAMPS)
TEXTE_UTILES = ("debit", "vitesse", "vehicules", "espacement", "espacement_s")
TEXTE_NOMBRE = r"(\d{1,3}(?:[ '.]\d{3})+(?![\d])|\d+(?:[.,]\d+)?)"
TEXTE_UNITES = {
    "debit": r"\s*(?:(?:p|pers?|personnes?|skieurs?|passagers?)\.?\s*(?:/|par|a l')\s*(?:h|heures?)\b)",
    "vitesse": r"\s*(m(?:etres?)?\s*(?:/|par)\s*s(?:ec(?:ondes?)?)?\b|km\s*/\s*h\b)",
    "longueur": r"\s*m(?:etres?)?\b",
    "espacement": r"\s*(m(?:etres?)?|s(?:ec(?:onde)?s?)?)\b",
}
# vitesse en exploitation plausible par famille (m/s) ; ailleurs, les bornes générales
TEXTE_VITESSES = {"teleski": (0.4, 5.0), "telesiege_fixe": (0.8, 3.2), "telesiege_debrayable": (2.0, 7.0), "telecabine": (1.5, 8.0),
                  "telemixte": (2.0, 7.0), "funitel": (2.0, 9.0), "tapis": (0.2, 2.0)}


def lignes_texte(page: str) -> list:
    """Lignes de texte d'une page : une par paragraphe, case ou retour à la ligne ; « champ », « : valeur » recollés."""
    x = re.sub(r"<script.*?</script>|<style.*?</style>|<!--.*?-->", "", page, flags=re.S | re.I)
    x = re.sub(r"\s+", " ", x)
    x = re.sub(r"(?i)<(?:br|hr|/?(?:p|div|li|ul|ol|tr|td|th|table|h\d|center|blockquote))\b[^>]*>", "\n", x)
    x = html.unescape(re.sub(r"<[^>]+>", "", x))
    sortie = []
    for l in x.split("\n"):
        l = re.sub(r"\s+", " ", l).strip()
        if not l:
            continue
        if sortie and (l.startswith(":") or (sortie[-1].endswith(":") and len(sortie[-1]) <= 60 and ":" not in l)) and ":" not in sortie[-1][:-1]:
            sortie[-1] = sortie[-1].rstrip(": ") + " : " + l.lstrip(": ")
        else:
            sortie.append(l)
    return sortie


def valeur_texte(cle: str, texte: str):
    """(valeur, unité, doute) d'une valeur écrite dans le texte. Les parenthèses (« (100 %) », « (1500 en débit
    définitif) ») sont écartées ; deux nombres restants (« 900 / 1200 p/h », « 720 puis 900 ») : doute."""
    v = re.sub(r"\([^)]*\)?", " ", sans_accent(texte)).replace("\u202f", " ").replace("\xa0", " ")
    v = re.sub(r"\s+", " ", v).strip(" *.;")
    # (deux appareils jumeaux, « 900 p/h | 900 p/h » : une seule valeur si elles sont égales)
    parts = [x.strip() for x in re.split(r" [|/] ", v)]
    if len(parts) > 1 and len(set(parts)) == 1:
        v = parts[0]
    if cle == "vehicules":
        v = re.sub(r"\s*(?:\+|et)\s*(?:\d+|une?)\s*(?:(?:vehicules?|sieges?|cabines?|plateaux?|perches?)\s*(?:de|d')\s*(?:services?|maintenance|secours)|plateaux?)$", "", v)
        m = re.fullmatch(r"(\d{1,3})(?: (?:" + TEXTE_VEHICULES + r"|unites)(?: \d places)?)?", v)
        return (float(m.group(1)), "", "") if m else (None, "", "nombre de véhicules non lisible")
    if cle in ("capacite", "annee", "pylones"):
        m = re.match(r"(\d+)", v)
        return (float(m.group(1)), "", "") if m else (None, "", "")
    v = re.sub(r"^(?:env(?:iron|\.)?|~|≈|max(?:i|imum|\.)?|jusqu'a)\s*", "", v)
    m = re.match(TEXTE_NOMBRE + TEXTE_UNITES[cle], v)
    if not m:
        return None, "", ("%s sans unité ou à plusieurs valeurs" % cle) if re.search(r"\d", v) else ""
    if re.search(r"\d", re.sub(r"a \d+ ?%", "", v[m.end():])) and cle != "longueur":
        return None, "", "%s à plusieurs valeurs" % cle
    brut = m.group(1)
    if re.fullmatch(r"\d{1,3}(?:[ '.]\d{3})+", brut) and (cle in ("debit", "longueur") or "." not in brut):
        brut = re.sub(r"[ '.]", "", brut)
    n, unite = float(brut.replace(",", ".")), (m.group(2) if m.lastindex and m.lastindex >= 2 else "")
    if unite.startswith("km"):
        n = round(n / 3.6, 2)
    return n, ("s" if cle == "espacement" and unite.startswith("s") else ""), ""


def champs_texte(lignes: list) -> list:
    """[(rang de la ligne, clé, rang du libellé, libellé, valeur, unité, doute)] des caractéristiques écrites en texte."""
    sortie = []
    for i, l in enumerate(lignes):
        if len(l) > 200 or ":" not in l:
            continue
        nom, valeur = sans_accent(l).split(":", 1)
        nom = re.sub(r"^[^a-z0-9]+|[^a-z0-9.)]+$", "", nom)
        for cle, rang, motif in TEXTE_CHAMPS:
            if motif.fullmatch(nom):
                if nom == "debit horaire":      # (« débit horaire : 1200 personnes » : l'heure est dans le libellé)
                    valeur = re.sub(r"(\d ?)(?:personnes?|pers\.?|skieurs?)(?! ?(?:/|par|a l'|\w))", r"\1p/h", valeur)
                v, unite, doute = valeur_texte(cle, valeur)
                if v is not None or doute:
                    sortie.append((i, cle, rang, nom, v, unite, doute))
                break
    return sortie


def lire_texte(page: str, titre: str, famille: str = "") -> tuple:
    """({clé: valeur}, [doutes]) du corps du texte, pour l'appareil du titre. La page est découpée en fiches (une fiche
    commence quand un même libellé revient avec une autre valeur, ou après un long passage sans caractéristiques) ;
    celle de l'appareil du titre a les places de son code ; à défaut, la plus récente si toutes sont datées, ou la seule
    fournie. Sinon : doute, rien n'est pris."""
    blocs, dernier = [[]], None
    for c in champs_texte(lignes_texte(page)):
        vus = {b[3]: b[4] for b in blocs[-1]}
        if blocs[-1] and ((c[3] in vus and vus[c[3]] != c[4]) or c[0] - dernier > 40):
            blocs.append([])
        blocs[-1].append(c)
        dernier = c[0]
    utiles = [b for b in blocs if any(c[1] in ("debit", "vitesse", "vehicules", "espacement") for c in b)]
    if not utiles:
        return {}, []
    doutes = []
    places = places_du_code(titre) if famille not in ("teleski", "telepherique", "funiculaire", "tapis") else []

    def premier(b, cle):
        return next((c[4] for c in b if c[1] == cle and c[4] is not None), None)

    if places:
        bons = [b for b in utiles if premier(b, "capacite") in places]
        neutres = [b for b in utiles if premier(b, "capacite") is None]
        if bons:
            utiles = bons
        elif neutres:
            utiles = neutres
        else:
            return {}, ["places du texte (%s) autres que celles du titre" % ", ".join("%g" % premier(b, "capacite") for b in utiles)]
    if len(utiles) > 1:
        fournies = [b for b in utiles if len({c[1] for c in b}) >= 4]
        if len(fournies) == 1 and all(len({c[1] for c in b}) <= 1 for b in utiles if b is not fournies[0]):
            utiles = fournies
        else:
            annees = [premier(b, "annee") for b in utiles]
            if all(annees) and annees.count(max(annees)) == 1:
                utiles = [utiles[annees.index(max(annees))]]
    lus = {}
    for cle in ("debit", "vitesse", "vehicules", "espacement"):
        trouves = set()
        for b in utiles:
            cs = [c for c in b if c[1] == cle]
            if cs:
                rang = min(c[2] for c in cs)
                doutes += [c[6] for c in cs if c[2] == rang and c[6]]
                trouves |= {(c[4], c[5]) for c in cs if c[2] == rang}
        if cle == "espacement":       # (« 12 m » et « 5 s » : deux écritures du même espacement)
            for unite, nom in (("", "espacement"), ("s", "espacement_s")):
                v = {t[0] for t in trouves if t[1] == unite and t[0] is not None}
                if len(v) == 1:
                    lus[nom] = v.pop()
                elif v:
                    doutes.append("plusieurs espacements")
        elif len(trouves) == 1 and None not in {t[0] for t in trouves}:
            lus[cle] = trouves.pop()[0]
        elif len(trouves) > 1:
            doutes.append("plusieurs valeurs de %s : %s" % (cle, " / ".join(sorted("%g" % t[0] for t in trouves if t[0] is not None))))
    # bornes : celles des fiches, resserrées pour la vitesse selon la famille
    for cle in list(lus):
        bas, haut = TEXTE_VITESSES.get(famille, BORNES["vitesse"]) if cle == "vitesse" else ((2.0, 600.0) if cle == "espacement_s" else BORNES[cle])
        if not bas <= lus[cle] <= haut:
            doutes.append("%s hors bornes : %g" % (cle, lus.pop(cle)))
    if places and "debit" in lus and famille.startswith("telesiege") and max(places) * 3600.0 / lus["debit"] < 4.0:
        doutes.append("débit impossible pour ces places : %g" % lus.pop("debit"))
    # longueur du texte : gardée à part, pour le seul contrôle croisé (elle n'entre pas dans le rapprochement)
    longueurs = {premier(b, "longueur") for b in utiles} - {None}
    if lus and len(longueurs) == 1 and BORNES["longueur"][0] <= min(longueurs) <= BORNES["longueur"][1]:
        lus["longueur"] = longueurs.pop()
    return lus, sorted(set(doutes))


def famille_du_titre(titre: str) -> str:
    code = re.search(r"\(([A-Z0-9]+)[ )x]", titre) or re.search(r"\(([A-Z0-9]+)", titre)
    if code:
        return next((fam for prefixe, fam in GENRES if code.group(1).startswith(prefixe)), "")
    return "funiculaire" if sans_accent(titre).startswith("funiculaire") else ""


def completer_du_texte(f: dict, texte: dict, doutes: list):
    """Ajoute à la fiche les valeurs du texte qui lui manquent (« du_texte ») et note désaccords et doutes."""
    pris, desaccords = [], {}
    for cle, v in texte.items():
        if cle == "longueur":
            if "longueur" not in f:
                f["longueur_texte"] = v
        elif cle not in f:
            f[cle] = v
            pris.append(cle)
        elif abs(f[cle] - v) > 0.02 * max(abs(f[cle]), abs(v)):
            desaccords[cle] = [f[cle], v]
    for nom, valeur in (("du_texte", pris), ("desaccords", desaccords), ("doutes", doutes)):
        if valeur:
            f[nom] = valeur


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
            lus, doutes = lire_texte(t, str(v.get("titre", "")), famille_du_titre(str(v.get("titre", ""))))
            out["%s:%s" % (racine.name, ident)].update({c: x for c, x in (("texte", lus), ("doutes", doutes)) if x})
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
    f["nom_court"] = nom_propre(titre)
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
    completer_du_texte(f, brut.get("texte") or {}, brut.get("doutes") or [])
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
              "tk", "ts", "tc", "tsd", "tsf", "tkd", "tke", "tcd", "tph", "ex"}


# Noms de la carte écrits tout autrement que ceux des fiches (nom de la carte, sans accents → nom propre de la fiche).
# Le rapprochement reste soumis au genre, aux places, à la longueur et aux altitudes : l'alias ne fait que remplacer
# le nom. Source de chaque rapprochement : la fiche du même genre dont les deux gares et la longueur concordent.
ALIAS = {
    "tizaly": "Tzaly",                # Courmayeur, téléski : gares à 6 m près (1950/1988 m), 231 m pour 233 m
    "preyerand": "Télépreyerand",     # Les Menuires, téléphérique pulsé 3x12 : 358 m pour 358 m, gares à 45 m
}


def nom_propre(titre: str) -> str:
    """Nom propre d'une remontée d'après le titre de sa fiche : ce qui suit le code entre parenthèses (« (TSD6) »,
    « (TPHP 3x4) », « (3S) »…), sans l'article. (La première parenthèse n'est pas toujours le code : « Téléphérique
    (bicâble) à va-et-vient 125 places (TPH125) Hohtälli » — le nom pris jusqu'ici était « à va-et-vient 125 places
    (TPH125) Hohtälli », et aucun téléphérique bicâble n'était rapproché.)"""
    titre = titre.replace("’", "'")
    code = re.search(r"\(\s*[A-Z0-9][A-Z0-9 /x]*\)", titre)
    reste = titre[code.end():] if code else re.sub(r"^.*?\)\s*", "", titre)
    return re.sub(r"^\s*(?:du|de la|de l'|des|de|d'|le|la|les)\s+", "", reste.strip(), flags=re.I).strip()


def mots(t: str) -> set:
    """Mots significatifs d'un nom : sans accents ni articles, au singulier ; les numéros (« 2 », « II », « 2 2 ») n'en
    sont pas — ils distinguent les tronçons ou les jumeaux, jamais deux remontées différentes (« Jardin Alpin 3 »
    n'est pas « Plattières 3 »)."""
    sortie = set()
    for m in re.split(r"[^a-z0-9]+", sans_accent(t)):
        if not m or m in MOTS_VIDES or re.fullmatch(r"\d{1,2}|[ivx]{1,4}", m):
            continue
        sortie.add(m[:-1] if len(m) > 3 and m[-1] in "sx" else m)
    return sortie


def proches(a: str, b: str) -> bool:
    """Deux mots du même nom écrits autrement (« Breitboden » et « Breitenboden », « Findeln » et « Findelbahn »)."""
    if a == b:
        return True
    if min(len(a), len(b)) < 7 or a[:5] != b[:5]:
        return False
    return difflib.SequenceMatcher(None, a, b).ratio() >= 0.8


def ressemblance(ma: set, mb: set) -> float:
    """Part des mots communs (Jaccard, mots proches comptés communs)."""
    if not ma or not mb:
        return 0.0
    # (un nom en un mot, l'autre en deux : « Cieloalto » et « Cielo Alto »)
    for a, b in ((ma, mb), (mb, ma)):
        if len(a) == 1 and len(b) == 2 and next(iter(a)) in ("".join(b), "".join(reversed(list(b)))):
            return 1.0
    commun = sum(1 for x in ma if any(proches(x, y) for y in mb))
    return commun / max(len(ma) + len(mb) - commun, 1)


def familles_proches(a: str, b: str) -> bool:
    sieges = {"telesiege_debrayable", "telesiege_fixe", "telemixte"}
    return a == b or (a in sieges and b in sieges) or {a, b} <= {"telecabine", "telemixte", "funitel"} or (
        "trois_s" in (a, b) and {a, b} <= {"trois_s", "telecabine", "telepherique"})


def jumeaux(nom: str) -> int:
    """Nombre d'appareils qu'une fiche décrit ensemble (« I & II », « I-II-III », « 1 & 2 », « A & B ») : 1 sinon."""
    m = re.search(r"(?<![\w'])((?:[ivx]{1,3}|\d|[ab])(?:\s*(?:&|-|/|,|et)\s*(?:[ivx]{1,3}|\d|[ab]))+)\s*$",
                  sans_accent(re.sub(r"\(.*?\)", "", nom)))
    return min(len(re.findall(r"[ivx]{1,3}|\d|[ab]", m.group(1))), 4) if m else 1


def altitudes_fiche(f: dict):
    """(basse, haute) d'une fiche si ses deux altitudes sont plausibles, sinon None (« 2 → 3 m » sur certaines)."""
    if "alt_aval" not in f or "alt_amont" not in f:
        return None
    bas, haut = sorted((float(f["alt_aval"]), float(f["alt_amont"])))
    return (bas, haut) if bas >= 300.0 and haut - bas >= 3.0 else None


def places_compatibles(ligne: dict, f: dict) -> bool:
    """Places de la carte (non estimées) et du code de la fiche : un écart franc trahit un autre appareil du même nom
    (le 3S de 24 places des Grands Montets n'est pas l'ancien téléphérique de 60)."""
    p = int(ligne.get("places", 0) or 0)
    cle = places_releve(str(ligne.get("cle", "")), {})
    if cle and cle in places_du_code(str(f.get("nom", ""))):
        # (la clé garde les places de la carte ; celles de la ligne ont pu être réécrites par la fiche d'un appareil
        # remplacé, et la fiche de l'appareil actuel était alors refusée à chaque pose suivante)
        return True
    if p <= 1 or "places" in ligne.get("estime", []) or ligne.get("famille") in ("teleski", "tapis", "funiculaire"):
        return True
    nombres = places_du_code(str(f.get("nom", "")))
    if not nombres or p in nombres:
        return True
    return max(p, nombres[0]) / min(p, nombres[0]) <= 1.3


def appareil_actuel(k: str, cle: str, toutes: dict, mots_f: dict, reste: dict) -> str:
    """Fiche de l'appareil en service quand `k` est celle d'un appareil remplacé : même nom, même domaine, genre
    proche, plus récente, et les places de la clé — ou, si aucune fiche du nom ne les a, `k` inchangée. (Le TSF3 des
    Brochaux de 1980 allait au débrayable 6 places de 2015 : sa longueur était plus proche de 20 m.)"""
    places, f = places_releve(cle, {}), toutes[k]
    if not places or places in places_du_code(str(f.get("nom", ""))):
        return k
    alt = altitudes_fiche(f)
    choix = []
    for q, g in toutes.items():
        if q == k or mots_f[q] != mots_f[k] or not familles_proches(f.get("famille", ""), g.get("famille", "")) \
                or places not in places_du_code(str(g.get("nom", ""))) or g.get("annee", 0) <= f.get("annee", 0) \
                or g.get("domaine", [])[:2] != f.get("domaine", [])[:2] or reste.get(q, 1) <= 0 \
                or numeros(nom_propre(str(g.get("nom", "")))) != numeros(nom_propre(str(f.get("nom", "")))):
            continue
        alt_g = altitudes_fiche(g)
        if alt and alt_g and abs(alt[0] - alt_g[0]) + abs(alt[1] - alt_g[1]) > 150.0:
            continue
        choix.append(q)
    return max(choix, key=lambda q: toutes[q].get("annee", 0)) if choix else k


def places_du_code(titre: str) -> list:
    """Places annoncées par le code d'une fiche : « (TCD8/10) » → [8, 10], « (TPHP 3x4) » → [4, 3, 12], « (TPH125) » → [125] ;
    « (3S) » n'en annonce pas. (« 3x4 » : 4, 3 ou 12.)"""
    code = re.search(r"\(\s*([A-Z0-9][A-Z0-9 /x-]*)\)", titre)
    if not code:
        return []
    c = code.group(1)
    fois = re.search(r"\d+\s*x\s*(\d+)", c)     # (« 2x15 » : 2 cabines de 15 places ; la carte note l'un, l'autre ou le produit)
    if fois:
        n = int(re.match(r"\D*(\d+)", c).group(1))
        return [int(fois.group(1)), n, n * int(fois.group(1))]
    m = re.search(r"[A-Z]\s*(\d+)((?:\s*[/-]\s*\d+)*)", c)
    return [int(m.group(1))] + [int(n) for n in re.findall(r"\d+", m.group(2))] if m else []


ROMAINS = {"i": 1, "ii": 2, "iii": 3, "iv": 4, "v": 5}


def numeros(t: str) -> set:
    """Numéros d'un nom (« Plateau Rosa 1 » → {1}, « Plateau Rosa II » → {2}, « Arare I & II » → {1, 2})."""
    sortie = set()
    for m in re.split(r"[^a-z0-9]+", sans_accent(re.sub(r"\(.*?\)", "", t))):
        if re.fullmatch(r"\d", m):
            sortie.add(int(m))
        elif m in ROMAINS:
            sortie.add(ROMAINS[m])
    return sortie


def note_rapprochement(nom: set, fam: str, bas_haut, longueur: float, ligne: dict, f: dict, mots_f: set):
    """Note du rapprochement d'une remontée (ou d'une ligne à tronçons) avec une fiche, None s'il est exclu. Nom :
    part des mots communs ; longueur et altitudes des gares, quand les deux côtés les donnent, l'appuient ou
    l'écartent (deux appareils du même nom — l'ancien et l'actuel, un téléski et un télésiège — se trahissent par
    leurs gares)."""
    if "famille" in f and not familles_proches(fam, f["famille"]):
        return None
    if not places_compatibles(ligne, f):
        return None
    note = ressemblance(nom, mots_f)
    if note <= 0.0:
        return None
    # départage d'appareils du même nom : même genre exact (TSD et non TSF), même numéro (« Rosa 1 » : « Rosa I »)
    if f.get("famille") == fam:
        note += 0.1
    n_l, n_f = numeros(str(ligne.get("nom", ""))), numeros(nom_propre(str(f.get("nom", ""))))
    if n_l and n_f:
        note += 0.1 if n_l & n_f else -0.1
    if longueur > 0 and "longueur" in f:
        ecart = abs(f["longueur"] - longueur) / max(longueur, 1.0)
        note += 0.5 if ecart < 0.08 else (0.2 if ecart < 0.2 else -0.4)
    alt_f = altitudes_fiche(f)
    if bas_haut and alt_f:
        e = abs(bas_haut[0] - alt_f[0]) + abs(bas_haut[1] - alt_f[1])
        if e > 300.0:
            return None
        note += (0.5 - e / 200.0) if e <= 60.0 else (0.1 if e <= 150.0 else -0.4)
    return note


def chaines_de(dossier: Path, cles: set, complement=None) -> list:
    """Lignes à plusieurs tronçons du relevé (« troncons » du complément de la station — par défaut
    complements/<nom du dossier du relevé>.json à côté de ce script) : listes de clés, de l'aval vers l'amont."""
    chemin = Path(complement) if complement else Path(__file__).resolve().parent / "complements" / (dossier.name + ".json")
    try:
        paires = json.loads(chemin.read_text(encoding="utf-8")).get("troncons") or []
    except (OSError, ValueError):
        return []
    suivant = {}
    for p in paires:
        if isinstance(p, list) and len(p) >= 2 and p[0] in cles and p[1] in cles:
            suivant[p[0]] = p[1]
    chaines = []
    for debut in [k for k in suivant if k not in suivant.values()]:
        chaine = [debut]
        while chaine[-1] in suivant and suivant[chaine[-1]] not in chaine:
            chaine.append(suivant[chaine[-1]])
        chaines.append(chaine)
    return chaines


def anonyme(ligne: dict, cle: str) -> bool:
    """Remontée sans nom sur la carte (son nom est sa clé, « tk_473347179 »)."""
    nom = str(ligne.get("nom", cle))
    return nom == cle or bool(re.fullmatch(r"[a-z0-9]+_\d{5,}", nom))


def poser(fiches_json, releve, domaines, complement=None):
    """Rapproche les fiches des remontées du relevé et y écrit leurs valeurs. Rapprochement global : chaque couple
    (remontée, fiche) reçoit une note (nom, genre, places, longueur, altitudes des gares) et les meilleurs couples
    passent d'abord — une fiche ne va plus à la première remontée du même nom dans l'ordre des fichiers.
      · fiche de deux appareils (« I & II ») : donnée à chacun ;
      · ligne à tronçons (complément « troncons ») : une fiche de la ligne entière (gares aux deux bouts) ou d'un
        seul tronçon donne aux autres tronçons ce qui vaut pour toute la ligne (constructeur, année, vitesse,
        places, débit), jamais ses pylônes ;
      · fiche d'un autre domaine que ceux demandés (remontée voisine prise dans le relevé, domaine nommé autrement) :
        seulement si le nom, les deux altitudes (à 40 m en tout) et la longueur (à 15 %) concordent ;
      · remontée sans nom : la seule fiche du domaine du même genre dont les deux gares (à 15 m) et la longueur
        (à 10 %) concordent."""
    toutes = json.loads(Path(fiches_json).read_text(encoding="utf-8"))
    cherche = [sans_accent(d) for d in domaines]
    du_domaine = {k for k, f in toutes.items() if any(c in sans_accent(" ".join(f.get("domaine", []))) for c in cherche)}
    mots_f = {k: mots(nom_propre(str(f.get("nom", "")))) for k, f in toutes.items()}
    dossier = Path(releve)
    bilan = {"fiches_du_domaine": len(du_domaine), "posees": [], "pylones": [], "sans_fiche": [], "sans_fiche_cles": [],
             "douteuses": []}
    lignes = {}
    for chemin in sorted(dossier.glob("*.json")):
        if chemin.stem == "station":
            continue
        ligne = json.loads(chemin.read_text(encoding="utf-8"))
        p = ligne.get("profil") or []
        longueur = float(p[-1][0]) if p else 0.0
        bas_haut = None
        if p and float(ligne.get("altitude_aval", 0) or 0) > 300.0:
            a = float(ligne["altitude_aval"])
            bas_haut = tuple(sorted((a + float(p[0][1]), a + float(p[-1][1]))))
        lignes[chemin.stem] = {"chemin": chemin, "ligne": ligne, "longueur": longueur, "bas_haut": bas_haut,
                               "mots": mots(ALIAS.get(sans_accent(str(ligne.get("nom") or chemin.stem)),
                                                         str(ligne.get("nom") or chemin.stem))), "fam": str(ligne.get("famille", ""))}
    couples = []   # (note, [clés des remontées], clé de la fiche, mode)
    for cle, l in lignes.items():
        if anonyme(l["ligne"], cle):
            proches_alt = []
            for k in du_domaine:
                f, alt_f = toutes[k], altitudes_fiche(toutes[k])
                if (alt_f and l["bas_haut"] and l["longueur"] > 0 and "longueur" in f and f.get("famille") == l["fam"]
                        and abs(alt_f[0] - l["bas_haut"][0]) <= 15.0 and abs(alt_f[1] - l["bas_haut"][1]) <= 15.0
                        and abs(f["longueur"] - l["longueur"]) / l["longueur"] < 0.1):
                    proches_alt.append(k)
            if len(proches_alt) == 1:
                couples.append((0.6, [cle], proches_alt[0], "altitudes"))
            continue
        for k, f in toutes.items():
            hors = k not in du_domaine
            if hors:
                alt_f = altitudes_fiche(f)
                if not (alt_f and l["bas_haut"]) or abs(alt_f[0] - l["bas_haut"][0]) + abs(alt_f[1] - l["bas_haut"][1]) > 40.0 \
                        or ressemblance(l["mots"], mots_f[k]) < 0.5 \
                        or ("longueur" in f and l["longueur"] > 0 and abs(f["longueur"] - l["longueur"]) / l["longueur"] >= 0.15):
                    continue
            n = note_rapprochement(l["mots"], l["fam"], l["bas_haut"], l["longueur"], l["ligne"], f, mots_f[k])
            if n is not None and hors:
                n -= 0.3     # (une fiche du domaine qui concorde autant passe avant)
            if n is None or n < 0.5:
                continue
            couples.append((n, [cle], k, "hors domaine" if hors else "nom"))
    # lignes à tronçons, vues entières : nom de leurs tronçons, gares des deux bouts, longueur totale
    chaines = chaines_de(dossier, set(lignes), complement)
    for chaine in chaines:
        membres = [lignes[c] for c in chaine]
        nom = set().union(*(m["mots"] for m in membres))
        bas_haut = None
        if all(m["bas_haut"] for m in membres):
            bas_haut = (min(m["bas_haut"][0] for m in membres), max(m["bas_haut"][1] for m in membres))
        longueur = sum(m["longueur"] for m in membres)
        for k in du_domaine:
            n = note_rapprochement(nom, membres[0]["fam"], bas_haut, longueur, membres[0]["ligne"], toutes[k], mots_f[k])
            if n is not None and n >= 0.5:
                couples.append((n, list(chaine), k, "ligne entière"))
    couples.sort(key=lambda c: (-c[0], c[3] != "ligne entière", c[1], c[2]))
    pose, reste, noms_pris, ambigues = {}, {}, {}, set()

    def libre(k, cles, mode):
        if k not in reste:
            reste[k] = jumeaux(str(toutes[k].get("nom", ""))) if mode != "ligne entière" else 1
        # (une fiche de jumeaux va à des remontées de noms différents : « Arare 1 » et « Arare 2 », pas deux morceaux
        # d'« Arare 1 »)
        return reste[k] > 0 and not any(sans_accent(str(lignes[c]["ligne"].get("nom", c))) in noms_pris.get(k, ()) for c in cles)

    def meme_appareil(a, b):
        fa, fb = toutes[a], toutes[b]
        return fa.get("famille") == fb.get("famille") and mots_f[a] == mots_f[b] and (
            not altitudes_fiche(fa) or not altitudes_fiche(fb) or altitudes_fiche(fa) == altitudes_fiche(fb))

    for i, (note, cles, k, mode) in enumerate(couples):
        if any(c in pose or c in ambigues for c in cles) or not libre(k, cles, mode):
            continue
        # deux fiches libres d'appareils différents, aussi proches l'une que l'autre : rien plutôt qu'un pari
        # (« Petit Covagny » : « Covagny » d'un village ou « Covagnys » du voisin, à 50 m d'altitude chacun). Deux
        # fiches du même appareil (pages en double, ou l'ancien et l'actuel du même nom aux mêmes gares) : la plus
        # récente.
        rivales = [c for c in couples[i + 1:] if c[1] == cles and c[2] != k and c[0] >= note - 0.05 and libre(c[2], cles, c[3])]
        k = appareil_actuel(k, cles[0], toutes, mots_f, reste)
        rivales = [c for c in rivales if c[2] != k and appareil_actuel(c[2], cles[0], toutes, mots_f, reste) != k]
        if any(not meme_appareil(k, c[2]) for c in rivales):
            ambigues.update(cles)
            bilan.setdefault("ambigues", []).append([str(lignes[cles[0]]["ligne"].get("nom", cles[0])), toutes[k]["nom"]]
                                                     + [toutes[c[2]]["nom"] for c in rivales])
            continue
        k = max([k] + [c[2] for c in rivales], key=lambda x: (toutes[x].get("annee", 0), x == k))
        libre(k, cles, mode)
        reste[k] -= 1
        for c in cles:
            pose[c] = (k, note, mode)
            noms_pris.setdefault(k, set()).add(sans_accent(str(lignes[c]["ligne"].get("nom", c))))
    # fiche imposée (remontees_actuelles.json) : appareil dont la clé ne dit pas les places actuelles
    actuelles = json.loads((Path(__file__).resolve().parent / "remontees_actuelles.json").read_text(encoding="utf-8"))
    for c, r in actuelles["remontees"].get(dossier.name, {}).items():
        if c in lignes and r.get("fiche") in toutes:
            pose[c] = (r["fiche"], 9.0, "imposée")
    # tronçons restés sans fiche d'une ligne dont un tronçon a la sienne : ce qui vaut pour toute la ligne
    for chaine in chaines:
        donneurs = [pose[c] for c in chaine if c in pose and pose[c][2] in ("nom", "hors domaine")]
        if donneurs:
            k, note, _ = max(donneurs, key=lambda d: d[1])
            for c in chaine:
                pose.setdefault(c, (k, note, "tronçon de la ligne"))
    for cle, l in lignes.items():
        nom_l = str(l["ligne"].get("nom", cle))
        if cle not in pose:
            bilan["sans_fiche"].append(nom_l)
            bilan["sans_fiche_cles"].append(cle)
            if " ; fiche" in str(l["ligne"].get("source", "")):
                # (posée par une version antérieure du rapprochement, écartée aujourd'hui : ses valeurs restent dans le
                # fichier — à vérifier, ou relevé à refaire depuis la carte)
                bilan.setdefault("fiche_ecartee", []).append(cle)
            continue
        k, note, mode = pose[cle]
        f = toutes[k]
        partage = mode in ("ligne entière", "tronçon de la ligne")
        appliquer(l["chemin"], l["ligne"], f, partage, bilan)
        bilan["posees"].append([nom_l, f["nom"], round(note, 2)] + ([mode] if mode != "nom" else []))
        bilan.setdefault("fiche_de", {})[cle] = [k, mode]
        if not partage and l["longueur"] > 0 and "longueur" in f and abs(f["longueur"] - l["longueur"]) / l["longueur"] > 0.2:
            bilan["douteuses"].append([nom_l, f["nom"], l["longueur"], f["longueur"]])
    lieux_voisins(lignes, bilan)
    print(json.dumps(bilan, ensure_ascii=False, indent=1))
    return bilan


def valeurs_imposees(station: str) -> dict:
    """{clé: champs fixés à la main} : complément de la station et table des remontées actuelles — jamais réécrits."""
    ici, sortie = Path(__file__).resolve().parent, {}
    try:
        c = json.loads((ici / "complements" / (station + ".json")).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        c = {}
    table = json.loads((ici / "remontees_actuelles.json").read_text(encoding="utf-8"))["remontees"].get(station, {})
    for source in (c.get("lignes") or {}, c.get("lignes_ajoutees") or {}, table):
        entrees = source.items() if isinstance(source, dict) else [(str(x.get("cle", "")), x) for x in source if isinstance(x, dict)]
        for cle, regl in entrees:
            if isinstance(regl, dict):
                sortie.setdefault(cle, set()).update(k for k in ("vitesse", "debit", "espacement") if k in regl)
    for cle, regl in (c.get("cables") or {}).items():
        if isinstance(regl, dict) and regl.get("pulse"):
            sortie.setdefault(cle, set()).update(("vitesse", "debit", "espacement"))
    return sortie


def vehicules_obtenus(ligne: dict) -> float:
    """Nombre de véhicules en ligne d'après l'espacement (aller et retour, longueur suivant la pente, sans les gares)."""
    e = float(ligne.get("espacement") or 0.0)
    return longueur_boucle(ligne) / e if e > 0.0 else 0.0


def debits(fiches_json, releve, domaines, ecrire=False):
    """Débit, vitesse et espacement des seules fiches, sur un relevé déjà complété : rien d'autre n'est touché (pylônes,
    genre, gares…). Le rapprochement est celui de `poser`, fait sur une copie ; valeurs imposées par le complément
    gardées ; aucune vitesse ne baisse. Rend une ligne de tableau par remontée changée ou douteuse."""
    import contextlib
    import io
    import shutil
    import tempfile

    import axes_remontees
    toutes = json.loads(Path(fiches_json).read_text(encoding="utf-8"))
    dossier = Path(releve)
    with tempfile.TemporaryDirectory() as tmp:
        copie = Path(tmp) / dossier.name
        copie.mkdir()
        for f in dossier.glob("*.json"):
            d = json.loads(f.read_text(encoding="utf-8"))
            if isinstance(d, dict) and "famille" in d and "profil" in d:
                shutil.copy(f, copie)
        with contextlib.redirect_stdout(io.StringIO()):
            axes_remontees.restaurer_releve(copie)
            pose = poser(fiches_json, copie, domaines).get("fiche_de", {})
    imposees, bilan = valeurs_imposees(dossier.name), {"changees": [], "ecarts_vehicules": [], "genres": [], "refusees": []}
    partagees = {}
    for cle, (k, mode) in sorted(pose.items()):
        partagees.setdefault(k, []).append(cle)
    lignes = {cle: json.loads((dossier / (cle + ".json")).read_text(encoding="utf-8")) for cle in pose}
    for cle, (k, mode) in sorted(pose.items()):
        d, f, fixe = lignes[cle], toutes[k], imposees.get(cle, set())
        if "fiche (recherche)" in str(d.get("source", "")) or d.get("famille") in ("telepherique", "funiculaire", "tapis"):
            continue
        avant = [float(d.get(c) or 0.0) for c in ("debit", "vitesse", "espacement")] + [round(vehicules_obtenus(d))]
        if {d.get("famille"), f.get("famille")} == {"telesiege_fixe", "telesiege_debrayable"}:
            # (fixe au relevé, débrayable à la fiche, ou l'inverse : le genre d'abord, à la main)
            bilan["genres"].append([cle, d.get("famille"), f.get("code")])
            continue
        l_fiche, l_ligne = f.get("longueur", f.get("longueur_texte", 0.0)), longueur_boucle(d) / 2.0
        if len(partagees[k]) == 1 and l_fiche and l_ligne and not 0.6 < l_fiche / l_ligne < 1.67:
            bilan["refusees"].append([cle, k, "longueur %d m, fiche %d m" % (l_ligne, l_fiche)])
            continue
        copie, estime_avant = dict(d), list(d.get("estime", []))
        estime = d.setdefault("estime", [])

        def sur(champ, valeur):
            d[champ] = valeur
            if champ in estime:
                estime.remove(champ)
        if "vitesse" in f and "vitesse" not in fixe and f["vitesse"] >= avant[1]:
            sur("vitesse", f["vitesse"])
        if "debit" in f and "debit" not in fixe:
            sur("debit", f["debit"])
        if not {"espacement", "debit"} & fixe:
            e = espacement_de(d, f, sum(longueur_boucle(lignes[c]) for c in partagees[k])
                              if mode in ("ligne entière", "tronçon de la ligne") else 0.0)
            if e and (abs(e - avant[2]) > 0.02 * e or d["vitesse"] != avant[1]):
                sur("espacement", e)
        elif "espacement" not in fixe and "debit" in fixe and d["vitesse"] != avant[1]:
            sur("espacement", min(max(round(d["vitesse"] * 3600.0 * float(d.get("places") or 1) / float(d["debit"]), 1), 6.0), 400.0))
        apres = [float(d.get(c) or 0.0) for c in ("debit", "vitesse", "espacement")] + [round(vehicules_obtenus(d))]
        # intervalle entre deux véhicules impossible (deux appareils comptés ensemble, unité fausse…) : ligne laissée
        intervalle = apres[2] / max(apres[1], 0.1)
        if avant != apres and intervalle < min(4.9 if "telesiege" in d["famille"] else 3.5, avant[2] / max(avant[1], 0.1)):
            bilan["refusees"].append([cle, k, avant, apres])
            d.clear()
            d.update(copie, estime=estime_avant)
        elif avant != apres:
            bilan["changees"].append([cle, k, avant, apres, f.get("vehicules"), f.get("du_texte", [])])
            if ecrire:
                (dossier / (cle + ".json")).write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")
        # contrôle croisé : véhicules écrits au reportage et véhicules obtenus (tous les tronçons d'une ligne ensemble)
        if "vehicules" in f and cle == partagees[k][-1]:
            seuls = [vehicules_obtenus(lignes[c]) for c in partagees[k]]
            obtenus = min(seuls + [sum(seuls)], key=lambda n: abs(n - f["vehicules"]))
            if abs(obtenus - f["vehicules"]) > 0.25 * f["vehicules"]:
                bilan["ecarts_vehicules"].append([cle, k, round(obtenus), f["vehicules"], mode])
    print(json.dumps(bilan, ensure_ascii=False))
    return bilan


def poser_web(fiches_web, releve):
    """Fiches trouvées hors des copies (recherche documentaire du 15/12/2026), déjà rattachées à une clé de remontée :
    {clé: {champs de fiche…, "sources": {champ: url}, "certitude", "note"}}. Écartées : appareils en projet, tracé
    du relevé qui n'est pas celui de l'appareil (« tracé » dans la note). Les places de la clé (tsf4…) priment."""
    toutes = json.loads(Path(fiches_web).read_text(encoding="utf-8"))
    bilan = {"posees_web": [], "ecartees_web": [], "pylones": [], "douteuses": []}
    for cle, w in toutes.items():
        chemin = Path(releve) / f"{cle}.json"
        note = str(w.get("note", "")).lower()
        if not chemin.exists() or "projet" in note or "tracé" in note:
            bilan["ecartees_web"].append(cle)
            continue
        ligne = json.loads(chemin.read_text(encoding="utf-8"))
        f = {k: v for k, v in w.items() if v is not None and k not in ("sources", "certitude", "note", "station", "nom_source")}
        m = re.match(r"[a-z]+(\d+)_", cle)
        if m and "places" in f and int(f["places"]) != int(m.group(1)):
            f.pop("places")
        lieu = re.sub(r"\s*\(.*?\)", "", str(w.get("station", ""))).split(" - ")[0].strip()
        if lieu:
            f["domaine"] = ["recherche", lieu]
        f["nom"] = str(w.get("nom_source", cle))
        appliquer(chemin, ligne, f, False, bilan)
        ligne = json.loads(chemin.read_text(encoding="utf-8"))
        if "fiche (recherche)" not in str(ligne.get("source", "")):
            ligne["source"] = str(ligne.get("source", "")) + " ; fiche (recherche)"
            chemin.write_text(json.dumps(ligne, ensure_ascii=False, indent=1), encoding="utf-8")
        bilan["posees_web"].append(cle)
    print(json.dumps({k: (len(v) if isinstance(v, list) else v) for k, v in bilan.items()}, ensure_ascii=False))
    return bilan


def lieu_fiche(f: dict) -> str:
    d = [str(x) for x in f.get("domaine", []) if str(x).strip()]
    if len(d) < 2:
        return ""
    lieu = re.sub(r"\s*\(.*?\)", "", d[-1].split(" - ")[0]).strip()
    return lieu if len(lieu) <= 24 else ""


def lieux_voisins(lignes: dict, bilan: dict, rayon_m: float = 1500.0):
    """Remontée sans lieu : celui de la remontée la plus proche (gare aval à moins de `rayon_m`), marqué « voisine »."""
    connus = [(l["ligne"]["aval"], l["ligne"]["quartier"]) for l in lignes.values()
              if l["ligne"].get("quartier") and l["ligne"].get("aval")]
    for cle, l in lignes.items():
        lg = l["ligne"]
        if (lg.get("quartier") and lg.get("quartier_source") != "voisine") or not lg.get("aval") or not connus:
            continue
        a = lg["aval"]
        m_lon = 111320.0 * math.cos(math.radians(a[0]))
        dist, lieu = min((math.hypot((b[0] - a[0]) * 111320.0, (b[1] - a[1]) * m_lon), q) for b, q in connus)
        if dist <= rayon_m and lg.get("quartier") != lieu:
            lg["quartier"], lg["quartier_source"] = lieu, "voisine"
            l["chemin"].write_text(json.dumps(lg, ensure_ascii=False, indent=1), encoding="utf-8")
            bilan.setdefault("lieux_voisins", []).append([cle, lieu, round(dist)])


def places_releve(cle: str, ligne: dict) -> int:
    """Places de la remontée d'après la carte : celles de sa clé (« tsd6_brochaux » : 6), que les fiches posées
    n'ont pas réécrites, sinon celles de la ligne."""
    m = re.match(r"(?:ts[df]|tcd)(\d+)_", cle)
    return int(m.group(1)) if m else int(ligne.get("places") or 0)


def longueur_boucle(ligne: dict) -> float:
    """Aller et retour suivant la pente (m), sans les gares."""
    p = ligne.get("profil") or []
    return 2.0 * sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(p, p[1:]))


def espacement_de(ligne: dict, f: dict, boucle: float = 0.0) -> float:
    """Espacement (m) des véhicules d'une ligne en boucle : celui de la fiche (mètres, sinon secondes), sinon déduit du
    débit et de la vitesse ; 0 si la fiche n'en dit rien. Quand la ligne va plus vite que sa fiche, l'intervalle en
    secondes — donc le débit — est gardé, et l'espacement en mètres suit la vitesse du jeu. Quand l'espacement écrit et
    le débit se contredisent de plus de 15 % (unité fausse, espacement du débit définitif…) : celui qui donne le nombre
    de véhicules écrit, sinon le débit. `boucle` : aller et retour de toute la ligne décrite, si elle a plusieurs
    tronçons (à défaut, celui de cette ligne ; négatif : inconnu)."""
    if ligne.get("famille") in ("telepherique", "funiculaire", "tapis"):
        return 0.0
    v = float(ligne.get("vitesse") or 0.0)
    v_fiche = float(f.get("vitesse") or v)
    ecrit = calcule = 0.0
    if "espacement" in f and 4.0 <= f["espacement"] <= 400.0:
        ecrit = f["espacement"] if abs(v - v_fiche) < 0.01 else round(f["espacement"] * v / v_fiche, 1)
    elif "espacement_s" in f and 4.0 <= f["espacement_s"] * v <= 400.0:
        ecrit = round(f["espacement_s"] * v, 1)
    if "debit" in f and v > 0.0:
        places = float(ligne.get("places", 1) or 1)
        if ligne.get("famille") == "teleski" and str(f.get("code", "")) == "TKE2":
            places = 2.0             # (archets à deux places, notés à une place sur la carte)
        calcule = min(max(round(v * 3600.0 * places / f["debit"], 1), 6.0), 400.0)
    if not ecrit or not calcule or abs(ecrit - calcule) <= 0.15 * calcule:
        return ecrit or calcule
    boucle = (boucle or longueur_boucle(ligne)) * v / max(v_fiche, 0.1)      # (véhicules de la fiche : à la vitesse de la fiche)
    if "vehicules" in f and boucle > 0.0:
        return min((calcule, ecrit), key=lambda e: abs(math.log(boucle / e / f["vehicules"])))
    return calcule


def appliquer(chemin: Path, ligne: dict, f: dict, partage: bool, bilan: dict):
    """Écrit les valeurs de la fiche `f` dans la remontée. `partage` : fiche d'une ligne à tronçons posée sur l'un
    d'eux — seulement ce qui vaut pour toute la ligne (ni pylônes ni sens)."""
    nom_l = str(ligne.get("nom", chemin.stem))
    estime = [e for e in ligne.get("estime", [])]
    ligne.pop("fiche", None)
    # lieu (inscrit sur les cabines, portique d'entrée) : le dernier niveau du domaine de la fiche, sans le site
    # (« Chamonix-Mont-Blanc - Brévent-Flégère » → « Chamonix-Mont-Blanc »)
    lieu = lieu_fiche(f)
    if lieu and (not ligne.get("quartier") or ligne.get("quartier_source") in ("fiche", "voisine")):
        ligne["quartier"], ligne["quartier_source"] = lieu, "fiche"

    # code du téléski (TKD perches débrayables, TKE / TKE2 enrouleurs, TKF perches fixes) : choix du véhicule dessiné
    # (vitesses_remontees.vehicules_teleskis)
    if ligne.get("famille") == "teleski" and str(f.get("code", "")).startswith("TK"):
        ligne["code_fiche"] = str(f["code"])

    def sur(champ, valeur, marque=None):
        ligne[champ] = valeur
        if marque in estime:
            estime.remove(marque)

    # genre fixe / débrayable : celui de la fiche (code TSD / TSF du titre) prime sur la carte, qui note souvent un
    # débrayable « chair_lift » sans plus (retour d'essai du 18/12/2026 : gares de fixe sur Tête de Balme, Autannes à
    # Vallorcine / Le Tour). Seulement à places égales : une fiche d'un appareil remplacé du même nom (TSF3 des
    # Brochaux pour le débrayable 6 places d'aujourd'hui) ne change pas le genre. La clé reste (compléments, parties) ;
    # vitesse hors des bornes du genre → estimée.
    fam_f = {"TSD": "telesiege_debrayable", "TSF": "telesiege_fixe"}.get(str(f.get("code", ""))[:3])
    if fam_f and ligne.get("famille") in ("telesiege_fixe", "telesiege_debrayable") and ligne["famille"] != fam_f \
            and int(f.get("places") or 0) == places_releve(chemin.stem, ligne):
        bilan.setdefault("genres_fiche", []).append([chemin.stem, ligne["famille"], fam_f])
        ligne["famille"] = fam_f
        ligne["type"] = "télésiège %s %d places" % ("débrayable" if fam_f.endswith("debrayable") else "fixe",
                                                      int(f.get("places") or ligne.get("places") or 4))
        estime = [e for e in estime if not e.startswith(("débrayable (déduit", "fixe (déduit"))]
        v = float(ligne.get("vitesse", 0.0))
        if "vitesse" not in f and not (3.3 <= v <= 6.0 if fam_f.endswith("debrayable") else 1.5 <= v <= 2.8):
            ligne["vitesse"] = 5.0 if fam_f.endswith("debrayable") else 2.3
            if "vitesse" not in estime:
                estime.append("vitesse")
    # (une remontée déjà posée ne ralentit jamais : si la fiche dit moins vite, sa vitesse reste, et l'espacement suit)
    if "vitesse" in f and not (" ; fiche" in str(ligne.get("source", "")) and float(ligne.get("vitesse") or 0.0) > f["vitesse"]):
        sur("vitesse", f["vitesse"], "vitesse")
    if "debit" in f:
        sur("debit", f["debit"])
    if "annee" in f:
        sur("annee", int(f["annee"]))
    if "constructeur" in f:
        sur("constructeur", f["constructeur"])
    if "cable_mm" in f:
        sur("diametre_cable", f["cable_mm"], "diametre_cable")
    # gares motrice et tension de la fiche (« aval » / « amont ») : entraînement de la poulie (completer_station.py)
    for champ in ("motrice", "tension"):
        if f.get(champ) in ("aval", "amont"):
            sur(champ, f[champ])
    if "sens" in f and not partage:
        sur("sens_droite", f["sens"] == "droite")
    if "places" in f and f.get("famille") != "teleski" and ligne.get("famille") not in ("telepherique", "funiculaire"):
        sur("places", int(f["places"]), "places")
    e = espacement_de(ligne, f, -1.0 if partage else 0.0)
    if e:
        sur("espacement", e, "espacement")
    # pylônes : balanciers de la fiche sur les positions relevées si le compte y est, sinon posés par la règle
    detail = f.get("pylones_detail", [])
    releves = ligne.get("pylones", [])
    positions_estimees = "position des pylônes" in estime
    nombre_fiche = len(detail) or int(f.get("pylones", 0))
    mode = "relevés"
    if partage:
        mode = "relevés (fiche de la ligne entière : pylônes non repris)"
    elif detail and len(detail) == len(releves) and not positions_estimees:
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
    if detail and len(detail) == len(releves) and not partage:
        for py, b in zip(releves, detail):
            py["montee"] = [[n or 8, t] for n, t in b["montee"]]
            py["descente"] = [[n or 6, t] for n, t in b["descente"]]
        if "balanciers" in estime:
            estime.remove("balanciers")
    ligne["pylones"] = releves
    ligne["estime"] = estime
    ligne["source"] = str(ligne.get("source", "")).split(" ; fiche")[0] + (
        " ; fiche de la ligne (tronçons)" if partage else " ; fiche de la remontée")
    chemin.write_text(json.dumps(ligne, ensure_ascii=False, indent=1), encoding="utf-8")
    bilan["pylones"].append([nom_l, mode])


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    s = p.add_subparsers(dest="quoi", required=True)
    e = s.add_parser("extraire"); e.add_argument("sortie"); e.add_argument("copies", nargs="+")
    f = s.add_parser("fiches"); f.add_argument("brut"); f.add_argument("sortie")
    q = s.add_parser("poser"); q.add_argument("fiches"); q.add_argument("releve"); q.add_argument("--domaine", action="append", required=True)
    w = s.add_parser("poser-recherche"); w.add_argument("fiches_web"); w.add_argument("releve")
    b = s.add_parser("debits"); b.add_argument("fiches"); b.add_argument("releve"); b.add_argument("--domaine", action="append", required=True)
    b.add_argument("--ecrire", action="store_true")
    a = p.parse_args()
    if a.quoi == "debits":
        debits(a.fiches, a.releve, a.domaine, a.ecrire)
    elif a.quoi == "extraire":
        extraire(a.copies, a.sortie)
    elif a.quoi == "fiches":
        fiches(a.brut, a.sortie)
    elif a.quoi == "poser-recherche":
        poser_web(a.fiches_web, a.releve)
        import vitesses_remontees       # (dernière étape des stations sans complément ; sans effet la seconde fois)
        print(json.dumps({"vitesses": vitesses_remontees.regler_releve(Path(a.releve))}))
        if not (Path(__file__).resolve().parent / "complements" / (Path(a.releve).name + ".json")).is_file():
            import axes_remontees               # (sinon : à la fin de completer_station.py)
            print(json.dumps({"virages": axes_remontees.poser_axes(Path(a.releve))}))
    else:
        import axes_remontees
        axes_remontees.restaurer_releve(Path(a.releve))     # (fiches posées sur la ligne sans ses virages)
        poser(a.fiches, a.releve, a.domaine)
    return 0


if __name__ == "__main__":
    sys.exit(main())
