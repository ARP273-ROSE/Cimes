#!/usr/bin/env python3
"""Où sont rangés les véhicules des remontées débrayables d'une station quand elle ferme.

    python outils/rangement_vehicules.py rapprocher FICHES.json [--station ID --domaine MOT …]
    python outils/rangement_vehicules.py batiments [--cache DOSSIER] [--hors-ligne]
    python outils/rangement_vehicules.py calculer
    python outils/rangement_vehicules.py bilan
    python outils/rangement_vehicules.py poser RELEVE        (appelé aussi par vitesses_remontees.py ; `moteur` pour la
                                                              station livrée avec le moteur)

Tout est écrit dans outils/rangement_vehicules.json, à relancer dans cet ordre pour une nouvelle station (les autres
stations gardent leurs valeurs) :
  « faits »  : écrits à la main, un par reportage lu (numéro de la fiche) — des faits et des nombres, jamais une phrase
               de la source. type, ou (aval, amont, intermediaire), part (tout, partie), nombre de véhicules, mode, moyen.
  « muets »  : reportages lus en entier qui ne parlent d'aucun rangement (au plus d'un rail de service).
  « bulles » : reportages de télésièges à bulles.
  « joints » : ligne de plus de deux tronçons (clé du premier) → intermédiaires qui ont le garage (1 : entre 1er et 2e).
  « calage_contour » : véhicules tenus par UNE gare, d'après les reportages qui le disent, face au calcul.
  « lignes » : le résultat, par station et par remontée ; réécrit par ce programme.

Certitude d'une ligne : « reportage » (lu), « emprise » (un bâtiment accolé à la gare peut contenir toute la file, rien
d'autre n'est connu), « ESTIMÉ » (règle d'estimation, voir `estimer`). Bibliothèque standard seulement.

Bâtiments : BD TOPO de l'IGN (licence ouverte Etalab 2.0) en France, OpenStreetMap (ODbL) ailleurs. Les réponses
sont gardées dans target/rangement/ (relance sans réseau : --hors-ligne).
"""
import argparse
import contextlib
import io
import json
import math
import re
import shutil
import sys
import tempfile
import time
import urllib.parse
import urllib.request
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
TABLE = Path(__file__).resolve().with_suffix(".json")
RELEVES = RACINE / "target" / "releves"
LIGNES_MOTEUR = RACINE / "moteur" / "data" / "remontees"
DU_MOTEUR = "tignes-val-disere"          # la station rangée dans le moteur
CACHE = RACINE / "target" / "rangement"
FAMILLES = ("telesiege_debrayable", "telecabine", "trois_s", "funitel", "telemixte")
TYPES = ("contour", "accole", "souterrain", "mixte", "aucun")
LIEUX = ("aval", "amont", "intermediaire")
DOMAINES = {
    "jungfrau": ["Jungfrau Region", "Aletsch Arena", "Belalp"], "le-lioran": ["Lioran"], "les-3-vallees": ["Les 3 Vallées"],
    "les-arcs-la-plagne": ["Paradiski"], "oisans": ["Deux Alpes", "Alpe d'Huez", "La Grave"],
    "portes-du-soleil": ["Portes du Soleil"], "praz-de-lys-sommand": ["Praz de Lys"], "sancy": ["Sancy", "Mont-Dore", "Super-Besse"],
    "vallee-de-chamonix": ["Vallée de Chamonix", "Les Houches", "Courmayeur"], "zermatt-cervinia": ["Zermatt", "Cervinia"],
    DU_MOTEUR: ["Espace Tignes"]}

# --- géométrie du jeu (lue dans ligne_remontee*.gd le 28/12/2026 ; rien n'y est modifié) -----------------------------
L_GARE = 24.0             # du nez de gare à l'axe de la poulie
L_FREIN = 18.0            # lanceur
ALLONGE_BAS = 7.5
V_CONTOUR = {"siege": 1.0, "cabine": 0.25, "grande": 0.5}      # m/s dans le contour

# --- encombrement d'un véhicule rangé, au plus serré : (longueur le long du rail, largeur en travers), en mètres ------
# ESTIMÉ d'après les gabarits courants des constructeurs : caisse + 0,2 m entre deux caisses ; siège : garde-corps relevé.
CABINES = ((4, 1.6, 1.6), (6, 1.9, 1.8), (8, 2.2, 2.0), (10, 2.5, 2.1), (12, 2.8, 2.2), (16, 3.2, 2.4), (24, 4.0, 2.6),
           (99, 5.0, 2.8))
SIEGE_PROFONDEUR = 1.1    # ESTIMÉ ; à bulle : 1.4
SIEGE_BULLE = 1.4
JEU_LATERAL = 0.5         # m entre deux files (passage d'un agent), ESTIMÉ
BOUTS = 4.0               # m perdus aux bouts d'une file (aiguillage, porte), ESTIMÉ
# Part du contour réellement remplie. Mesurée sur les gares dont le nombre est connu (`calage_contour`) : au plus serré
# le calcul en met trop, les poutres des lanceurs ne servant pas toutes.
REMPLISSAGE_CONTOUR = 0.7

# --- bâtiments -------------------------------------------------------------------------------------------------------
AXE_RECHERCHE = (-34.0, 30.0)            # m le long de l'axe, autour de la gare (négatif : à l'arrière)
DEMI_GARE = 5.5                          # m de part et d'autre de l'axe
ACCOLE = 8.0                             # m : au-delà, le bâtiment n'est plus « accolé »
AIRE_MINI = 60.0
# Bâtiment voisin que les photos du reportage montrent sans rapport avec la remontée (Falaise : son garage est la gare
# prolongée sur poteaux ; l'emprise de 45 × 18 m est à une vingtaine de mètres)
AUTRES_BATIMENTS = {("sancy", "tsd4_falaise", "aval")}
AIRE_GARE = 330.0                        # m² pris par la gare elle-même dans un bâtiment qui la contient (30 × 11, ESTIMÉ)
AIRE_MAXI = 5000.0                       # au-delà : résidence ou galerie, l'emprise ne dit rien du garage
WFS = ("https://data.geopf.fr/wfs/ows?SERVICE=WFS&VERSION=2.0.0&REQUEST=GetFeature&TYPENAMES=BDTOPO_V3:batiment"
       "&OUTPUTFORMAT=application/json&SRSNAME=EPSG:4326&COUNT=200&BBOX=%.5f,%.5f,%.5f,%.5f,urn:ogc:def:crs:EPSG::4326")
RAYON = 75.0
OVERPASS = "https://overpass-api.de/api/interpreter"


def lire_table():
    return json.loads(TABLE.read_text(encoding="utf-8"))


def ecrire_table(t):
    """Une ligne de texte par fait et par remontée : les différences restent lisibles."""
    def objet(d, marge):
        return "{\n" + ",\n".join("%s%s: %s" % (marge, json.dumps(k, ensure_ascii=False), json.dumps(v, ensure_ascii=False))
                                  for k, v in d.items()) + "\n" + marge[:-1] + "}"
    morceaux = []
    for k, v in t.items():
        if k == "faits":
            corps = objet(dict(sorted(v.items(), key=lambda x: int(x[0]))), "  ")
        elif k == "lignes":
            corps = "{\n" + ",\n".join('  %s: %s' % (json.dumps(s), objet(l, "   ")) for s, l in v.items()) + "\n }"
        else:
            corps = json.dumps(v, ensure_ascii=False)
        morceaux.append(" %s: %s" % (json.dumps(k), corps))
    TABLE.write_text("{\n" + ",\n".join(morceaux) + "\n}\n", encoding="utf-8")


# --- lignes d'une station --------------------------------------------------------------------------------------------
def lignes_station(station):
    """{clé: ligne} de toutes les remontées d'une station ({} si son relevé n'est pas sur cette machine)."""
    sortie = {}
    if station == DU_MOTEUR:
        for f in sorted(LIGNES_MOTEUR.glob("*.json")):
            l = json.loads(f.read_text(encoding="utf-8"))
            genre = str(l.get("type", "")).lower() if isinstance(l, dict) else ""
            if not l or "aval" not in l:
                continue
            l["famille"] = ("telesiege_debrayable" if "siège débray" in genre else "telecabine" if "télécabine" in genre
                            else "autre")
            sortie[f.stem] = l
        return sortie
    for f in sorted((RELEVES / station).glob("*.json")):
        l = json.loads(f.read_text(encoding="utf-8"))
        if isinstance(l, dict) and "famille" in l:
            sortie[f.stem] = l
    return sortie


def debrayables(station):
    return {k: l for k, l in lignes_station(station).items() if l["famille"] in FAMILLES}


def complement(station):
    try:
        return json.loads((RACINE / "outils" / "complements" / (station + ".json")).read_text(encoding="utf-8"))
    except OSError:
        return {}


def pulsees(noeud):
    """Clés dont un réglage du complément porte « pulse » : pinces fixes, va-et-vient ou trains de cabines."""
    trouvees = set()
    if isinstance(noeud, dict):
        for k, v in noeud.items():
            if isinstance(v, dict) and v.get("pulse"):
                trouvees.add(k)
            trouvees |= pulsees(v)
    return trouvees


def chaines(station, cles):
    if station == DU_MOTEUR:
        return [["tsd6_bollin", "tsd6_fresse"]]
    import fiches_remontees as F
    return F.chaines_de(Path(station), set(cles))


# --- 1. rapprochement avec les fiches (méthode de fiches_remontees.py, sur une copie : le relevé n'est pas touché) ----
def rapprocher(fiches, stations, domaines):
    import fiches_remontees as F
    t = lire_table()
    impose = t.get("fiches_imposees", {})
    for st in stations:
        toutes = lignes_station(st)
        if not toutes:
            print("relevé absent :", st)
            continue
        with tempfile.TemporaryDirectory() as tmp:
            d = Path(tmp) / st
            d.mkdir()
            for k, l in toutes.items():
                (d / (k + ".json")).write_text(json.dumps(l, ensure_ascii=False), encoding="utf-8")
            with contextlib.redirect_stdout(io.StringIO()):
                de = F.poser(fiches, d, domaines or DOMAINES[st]).get("fiche_de", {})
        anciennes = t["lignes"].get(st, {})
        t["lignes"][st] = {}
        for k, l in sorted(debrayables(st).items()):
            complete = de.get(k, [""])[0]
            fiche = impose.get(st, {}).get(k, complete.split(":")[-1])
            t["lignes"][st][k] = {**anciennes.get(k, {}), "nom": l.get("nom", k), "fiche": fiche, "pays": pays_de(st, l, complete)}
        print(st, len(t["lignes"][st]), "débrayables,", sum(not x["fiche"] for x in t["lignes"][st].values()), "sans fiche")
    ecrire_table(t)


# --- 2. bâtiments accolés --------------------------------------------------------------------------------------------
def repere(ligne, gare):
    """Point de la gare, et fonction (lat, lon) → (d, t) : d le long de l'axe vers la ligne, t en travers."""
    a, b = ligne["aval"], ligne["amont"]
    axe = ligne.get("axe") or []
    if gare == "amont":
        a, b = b, a
        axe = axe[::-1]
    if len(axe) > 1:                     # (premier tronçon de l'axe : la ligne peut tourner plus loin)
        b = axe[1]
    m_lon = 111320.0 * math.cos(math.radians(a[0]))
    ux, uy = (b[1] - a[1]) * m_lon, (b[0] - a[0]) * 111320.0
    n = math.hypot(ux, uy) or 1.0
    ux, uy = ux / n, uy / n

    def vers(lat, lon):
        x, y = (lon - a[1]) * m_lon, (lat - a[0]) * 111320.0
        return (x * ux + y * uy, -x * uy + y * ux)
    return a, vers


def dedans(p, x, y):
    ok, j = False, len(p) - 1
    for i in range(len(p)):
        if (p[i][1] > y) != (p[j][1] > y) and x < (p[j][0] - p[i][0]) * (y - p[i][1]) / (p[j][1] - p[i][1]) + p[i][0]:
            ok = not ok
        j = i
    return ok


def aire(p):
    return abs(sum(p[i - 1][0] * p[i][1] - p[i][0] * p[i - 1][1] for i in range(len(p)))) / 2.0


def rectangle(p):
    """(longueur, largeur) du plus petit rectangle orienté sur un des murs."""
    mieux = None
    for i in range(len(p)):
        dx, dy = p[i][0] - p[i - 1][0], p[i][1] - p[i - 1][1]
        n = math.hypot(dx, dy)
        if n < 0.5:
            continue
        u = [(x * dx + y * dy) / n for x, y in p]
        v = [(-x * dy + y * dx) / n for x, y in p]
        c = (max(u) - min(u), max(v) - min(v))
        if mieux is None or c[0] * c[1] < mieux[0] * mieux[1]:
            mieux = c
    return (max(mieux), min(mieux)) if mieux else (0.0, 0.0)


def ecart_a_la_gare(p):
    """Distance (m) du polygone à la bande de la gare (0 : ils se touchent ou se recouvrent), et aire commune."""
    x0, x1 = AXE_RECHERCHE
    commun, pas = 0, 1.0
    x = x0 + 0.5
    while x < x1:
        y = -DEMI_GARE + 0.5
        while y < DEMI_GARE:
            commun += dedans(p, x, y)
            y += pas
        x += pas
    if commun:
        return 0.0, float(commun)
    d = 1e9
    for i in range(len(p)):
        a, b = p[i - 1], p[i]
        n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1])))
        for k in range(n + 1):
            x, y = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
            d = min(d, math.hypot(max(x0 - x, 0.0, x - x1), max(abs(y) - DEMI_GARE, 0.0)))
    return d, 0.0


def contours_osm(points):
    """Bâtiments OpenStreetMap autour des points, en une seule question (les extraits du relevé n'ont pas les contours)."""
    q = "[out:json][timeout:120];(%s);out geom;" % "".join(
        "way[building](around:%d,%.6f,%.6f);" % (RAYON, lat, lon) for lat, lon in points)
    for essai in range(4):
        try:
            r = urllib.request.Request(OVERPASS, urllib.parse.urlencode({"data": q}).encode(), {"User-Agent": "releve-batiments/1"})
            with urllib.request.urlopen(r, timeout=150) as f:
                e = json.loads(f.read(64 << 20))["elements"]
            return [[(g["lat"], g["lon"]) for g in x["geometry"]] for x in e if len(x.get("geometry") or []) > 3]
        except (OSError, ValueError):
            if essai == 3:
                raise
            time.sleep(20.0 * (essai + 1))
    return []


def contours_bdtopo(lat, lon):
    dl, dg = RAYON / 111320.0, RAYON / (111320.0 * math.cos(math.radians(lat)))
    url = WFS % (lat - dl, lon - dg, lat + dl, lon + dg)
    for essai in range(4):
        try:
            with urllib.request.urlopen(url, timeout=60) as r:
                d = json.loads(r.read(32 << 20))
            break
        except (OSError, ValueError):
            if essai == 3:
                raise
            time.sleep(2.0 * (essai + 1))
    out = []
    for f in d.get("features", []):
        g = f.get("geometry") or {}
        polys = g.get("coordinates", []) if g.get("type") == "MultiPolygon" else [g.get("coordinates", [])]
        out += [[(c[1], c[0]) for c in p[0]] for p in polys if p]
    return out


def pays_de(station, ligne, fiche):
    """« fr », « ch » ou « it » : d'après la copie d'où vient la fiche (« …-suisse:12 »), sinon la station."""
    copie = fiche.split(":")[0]
    if copie:
        return "ch" if copie.endswith("-suisse") else "it" if copie.endswith("-italie") else "fr"
    if station in ("jungfrau", "zermatt-cervinia"):
        return "ch"
    lat, lon = ligne["aval"]
    return "it" if station == "vallee-de-chamonix" and lat < 45.835 and lon > 6.93 else "fr"


def batiments(stations, cache, hors_ligne):
    t = lire_table()
    for st in stations:
        lignes = debrayables(st)
        fichier = cache / (st + ".json")
        memoire = json.loads(fichier.read_text(encoding="utf-8")) if fichier.exists() else {}
        connues = t["lignes"].get(st, {})
        pays = {k: connues.get(k, {}).get("pays") or pays_de(st, l, "") for k, l in lignes.items()}
        ailleurs = {c: repere(l, g)[0] for k, l in lignes.items() for g in ("aval", "amont")
                    for c in ["%s/%s" % (k, g)] if c not in memoire and pays[k] != "fr"}
        osm = contours_osm(list(ailleurs.values())) if ailleurs and not hors_ligne else []
        for k, l in lignes.items():
            for gare in ("aval", "amont"):
                (lat, lon), vers = repere(l, gare)
                c = "%s/%s" % (k, gare)
                if c not in memoire:
                    if hors_ligne:
                        continue
                    if pays[k] == "fr":
                        memoire[c] = {"source": "BD TOPO", "contours": contours_bdtopo(lat, lon)}
                    else:
                        dl, dg = RAYON / 111320.0, RAYON / 78000.0
                        memoire[c] = {"source": "OpenStreetMap", "contours": [
                            p for p in osm if any(abs(q[0] - lat) < dl and abs(q[1] - lon) < dg for q in p)]}
                mieux = None
                for contour in memoire[c]["contours"]:
                    p = [vers(*q) for q in contour]
                    if p[0] == p[-1]:
                        p = p[:-1]
                    s = aire(p) if len(p) > 2 else 0.0
                    if s < AIRE_MINI:
                        continue
                    ecart, commun = ecart_a_la_gare(p)
                    if ecart > ACCOLE:
                        continue
                    utile = s - min(commun, AIRE_GARE)
                    if utile < AIRE_MINI:
                        continue
                    lg, la = rectangle(p)
                    b = {"longueur": round(lg, 1), "largeur": round(utile / lg, 1), "aire": round(utile), "ecart": round(ecart, 1),
                         "source": memoire[c]["source"]}
                    if s > AIRE_MAXI:
                        b["trop_grand"] = True
                    if mieux is None or (b.get("trop_grand", False), -b["aire"]) < (mieux.get("trop_grand", False), -mieux["aire"]):
                        mieux = b
                x = t["lignes"].setdefault(st, {}).setdefault(k, {"nom": l.get("nom", k), "fiche": "", "pays": pays[k]})
                x.setdefault("batiment", {})[gare] = mieux
        cache.mkdir(parents=True, exist_ok=True)
        fichier.write_text(json.dumps(memoire), encoding="utf-8")
        print(st, len(lignes), "lignes")
    ecrire_table(t)


# --- 3. capacités ----------------------------------------------------------------------------------------------------
def cabine(ligne):
    return ligne["famille"] != "telesiege_debrayable"


def encombrement(ligne, bulles=False):
    """(longueur le long du rail, largeur en travers) d'un véhicule rangé au plus serré, jeu compris. ESTIMÉ."""
    n = int(ligne.get("places") or 4)
    if cabine(ligne):
        return next((a, b) for p, a, b in CABINES if n <= p)
    return (SIEGE_BULLE if bulles else SIEGE_PROFONDEUR), 0.5 * n + 0.5


def par_gare(ligne, bulles=False):
    """Véhicules que le contour et les voies d'une gare du jeu tiennent : (au plus serré, réaliste). Voies droites des deux
    côtés, demi-tour au rayon de la voie : dans la courbe, les coins intérieurs se rapprochent, le pas s'allonge."""
    pas, large = encombrement(ligne, bulles)
    R = float(ligne.get("voie") or 6.0) / 2.0
    dedans_ = max(R - large / 2.0, 0.35)
    serre = 2 * int(L_GARE / pas) + int(math.pi * R / (pas * R / dedans_))
    return serre, int(serre * REMPLISSAGE_CONTOUR)


def vehicules_du_jeu(ligne):
    """Nombre de véhicules que le jeu pose sur la ligne (LigneRemontee._peupler : un tour de boucle / l'intervalle)."""
    v, e = float(ligne.get("vitesse") or 5.0), float(ligne.get("espacement") or 0.0)
    p = ligne.get("profil") or []
    if e <= 0 or len(p) < 2:
        return 0
    boucle = 2.0 * sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(p, p[1:]))
    lente = V_CONTOUR["siege" if not cabine(ligne) else "grande" if int(ligne.get("places") or 0) >= 20 else "cabine"]
    zone = 2 * L_GARE + math.pi * float(ligne.get("voie") or 6.0) / 2.0
    # lanceurs : énergie cinétique perdue à peu près linéairement → vitesse moyenne (v + v_lente) / 2
    en_gare = 2 * L_FREIN / ((v + lente) / 2.0) + max(zone - 2 * L_FREIN - ALLONGE_BAS, 5.0) / lente + ALLONGE_BAS / v
    return max(2, round((boucle / v + 2.0 * en_gare) / (e / v)))


def capacite(b, ligne, bulles=False):
    """Véhicules que tient un bâtiment : files × longueur / pas. 0 sans bâtiment, None s'il est trop grand pour conclure."""
    if not b:
        return 0
    if b.get("trop_grand"):
        return None
    pas, large = encombrement(ligne, bulles)
    files = int(b["largeur"] / (large + JEU_LATERAL))
    return files * max(int((b["longueur"] - BOUTS) / pas), 0)


# --- 4. règle d'estimation -------------------------------------------------------------------------------------------
def estimer(ligne, bulles, capacites, france, muette):
    """Rangement probable quand aucun reportage n'en parle : (type, lieu). Taux de réussite : voir `verifier`.
      · reportage lu mais muet : rien (il décrit les gares, rail de service compris : un garage s'y verrait) ;
      · sinon cabine, siège à bulle, ou débrayable hors de France : garage accolé ;
      · siège sans bulle en France : rien, les sièges passent la nuit sur le câble ;
      · lieu : la gare dont le bâtiment accolé est le plus grand, sinon en bas."""
    if muette or not (cabine(ligne) or bulles or not france):
        return "aucun", ""
    return "accole", max(("aval", "amont"), key=lambda g: (capacites[g] or 0, g == "aval"))


def famille_type(t):
    """Ce que la règle peut espérer distinguer : un garage (accolé, souterrain, mixte), les voies de gare, ou rien."""
    return "garage" if t in ("accole", "souterrain", "mixte") else t


def lieux_du_troncon(ou, chaine, k, joints):
    """Lieux d'un fait (« aval » et « amont » de la ligne entière) ramenés aux gares de ce tronçon."""
    if len(chaine) < 2:
        return list(ou)
    i, n, sortie = chaine.index(k), len(chaine), []
    if "aval" in ou and i == 0:
        sortie.append("aval")
    if "amont" in ou and i == n - 1:
        sortie.append("amont")
    if "intermediaire" in ou:
        if i > 0 and (joints is None or i in joints):
            sortie.append("aval")
        if i < n - 1 and (joints is None or i + 1 in joints):
            sortie.append("amont")
    return [g for g in ("aval", "amont") if g in sortie]


def calculer(stations):
    t = lire_table()
    faits, muets, bulles = t["faits"], set(t["muets"]), set(t["bulles"])
    for st in stations:
        lignes = debrayables(st)
        if not lignes:
            continue
        comp = complement(st)
        fixes = pulsees(comp)
        en_chaine = {k: c for c in chaines(st, lignes) for k in c}
        for k, l in lignes.items():
            x = t["lignes"][st][k]
            f, a_bulles = x["fiche"], x["fiche"] in bulles
            chaine = en_chaine.get(k, [k])
            jeu = vehicules_du_jeu(l)
            fr = x["pays"] == "fr"
            serre, reel = par_gare(l, a_bulles)
            bat = {g: None if (st, k, g) in AUTRES_BATIMENTS else b for g, b in (x.get("batiment") or {}).items()}
            cap = {g: capacite(bat.get(g), l, a_bulles) for g in ("aval", "amont")}
            y = {"nom": l.get("nom", k), "fiche": f, "pays": x["pays"]}
            fait = t["faits_par_ligne"].get(st, {}).get(k) or faits.get(f)
            est = estimer(l, a_bulles, cap, fr, f in muets)
            if k in fixes:
                y.update(type="aucun", ou=[], certitude="reportage", source="pinces fixes, va-et-vient ou trains de cabines")
            elif fait:
                y.update(type=fait["type"], ou=lieux_du_troncon(fait.get("ou", []), chaine, k, t["joints"].get(chaine[0])),
                         certitude="reportage", source="fiche " + f)
                y.update({c: fait[c] for c in ("part", "nombre", "repartition", "contour", "mode", "moyen") if c in fait})
                if len(chaine) > 1 and "nombre" in fait:
                    y["nombre_ligne_entiere"] = True     # (tous les tronçons ensemble)
                if fait["type"] != "aucun" and not y["ou"]:
                    if fait.get("ou"):
                        y["par_le_troncon_voisin"] = True
                    else:
                        y["lieu_estime"] = True
                        y["ou"] = [est[1] or "aval"]
            else:
                capable = [g for g in ("aval", "amont") if cap[g] and cap[g] >= jeu]
                y.update(type=est[0], ou=[est[1]] if est[1] else [], certitude="ESTIMÉ", part="tout" if est[0] != "aucun" else None,
                         source="fiche %s muette ; règle" % f if f in muets else "aucune fiche ; règle")
                if est[0] == "accole" and est[1] in capable:
                    y["certitude"] = "emprise"
                elif est[0] == "aucun" and capable:
                    y["batiment_capable"] = capable      # (assez grand pour tout contenir, mais rien ne dit que c'est un garage)
            y["vehicules_jeu"] = jeu
            y["par_gare"] = {"serre": serre, "realiste": reel}
            y["reste_en_ligne_si_tasses"] = max(jeu - 2 * reel, 0)
            y["batiment"] = {g: ({**bat[g], "capacite": cap[g]} if bat.get(g) else None) for g in ("aval", "amont")}
            # Le reportage et le bâtiment d'accord ? (garage en surface qui prend tout : il lui faut un bâtiment, assez grand)
            n = y.get("nombre") or jeu
            if len(chaine) > 1:
                n = min(n, jeu)
            if fait and y["type"] == "accole" and y.get("part") == "tout" and y["ou"] and not y.get("lieu_estime") \
                    and not any(m in fait.get("note", "") for m in ("sans abri", "à l'intérieur", "au plafond")):
                caps = [cap[g] for g in y["ou"]]
                if None not in caps:
                    if sum(caps) == 0:
                        y["contradiction"] = "aucun bâtiment accolé dans les données"
                    elif sum(caps) < 0.6 * n:
                        y["contradiction"] = "bâtiment trop petit : %d places pour %d" % (sum(caps), n)
            t["lignes"][st][k] = {c: v for c, v in y.items() if v is not None}
    t["verification"] = verifier(t)
    ecrire_table(t)


def verifier(t):
    """Taux de réussite de la règle, sur les seules lignes connues par reportage (une fois par reportage et par station,
    pinces fixes exclues), sans lui dire que le reportage parle ; à comparer à « toujours un garage ». Ces lignes connues
    sont surtout des lignes à garage, puisqu'un reportage parle du garage quand il existe : « muettes » compte, cas par
    cas, les lignes dont le reportage n'en dit rien (tenues pour sans garage, ce qu'aucune source ne confirme)."""
    vus, juste, lieu_juste, lieu_n, toujours, n = set(), 0, 0, 0, 0, 0
    par_type, par_station, par_cas = {}, {}, {}
    bulles, muets = set(t["bulles"]), set(t["muets"])
    grands = {"garage_accole_connu": [0, 0], "reportage_muet": [0, 0]}      # [bâtiment capable de tout prendre, lignes]
    for st, lignes in t["lignes"].items():
        rel = debrayables(st)
        for k, x in lignes.items():
            if k not in rel or "type" not in x or x["source"].startswith("pinces fixes") or (st, x["fiche"]) in vus:
                continue
            l, b = rel[k], x["fiche"] in bulles
            fr = x["pays"] == "fr"
            cas = "cabine" if cabine(l) else "siège hors de France" if not fr else "siège à bulle" if b else "siège sans bulle, France"
            c = par_cas.setdefault(cas, {"justes": 0, "connues": 0, "muettes": 0})
            cap = {g: (x["batiment"].get(g) or {}).get("capacite", 0) or 0 for g in ("aval", "amont")}
            capable = max(cap.values()) >= x["vehicules_jeu"]
            if x["fiche"] in muets:
                vus.add((st, x["fiche"]))
                c["muettes"] += 1
                grands["reportage_muet"][0] += capable
                grands["reportage_muet"][1] += 1
            if x["certitude"] != "reportage":
                continue
            vus.add((st, x["fiche"]))
            if x["type"] == "accole":
                grands["garage_accole_connu"][0] += capable
                grands["garage_accole_connu"][1] += 1
            e, lieu = estimer(l, b, cap, fr, False)
            vrai = famille_type(x["type"])
            ok = famille_type(e) == vrai
            n += 1
            juste += ok
            toujours += vrai == "garage"
            c["justes"] += ok
            c["connues"] += 1
            for d, q in ((par_type, vrai), (par_station, st)):
                a = d.setdefault(q, [0, 0])
                a[0] += ok
                a[1] += 1
            if ok and vrai == "garage" and x.get("ou") and not x.get("lieu_estime"):
                lieu_n += 1
                lieu_juste += lieu in x["ou"]
    return {"lignes_connues": n, "type_juste": juste, "toujours_garage": toujours, "lieu_juste": [lieu_juste, lieu_n],
            "par_cas": par_cas, "par_type": par_type, "par_station": par_station, "batiment_capable": grands}


def bilan():
    t = lire_table()
    total = {}
    for st, lignes in t["lignes"].items():
        c = {}
        for x in lignes.values():
            for q in (x["type"], x["certitude"]):
                c[q] = c.get(q, 0) + 1
                total[q] = total.get(q, 0) + 1
        print("%-22s %3d" % (st, len(lignes)), c)
    print("total", sum(len(x) for x in t["lignes"].values()), total)
    print("vérification", json.dumps(t.get("verification"), ensure_ascii=False))
    for st, lignes in t["lignes"].items():
        for k, x in lignes.items():
            if "contradiction" in x:
                print("  contradiction", st, k, x["ou"], x["contradiction"])


def poser(releve, table=TABLE):
    """Écrit le rangement de chaque remontée de la station dans moteur/livrees.json (« cables.<clé>.rangement »), ou dans la
    table RANGEMENT de la station livrée avec le moteur. « aucun » n'est pas écrit : c'est ce que fait le jeu sans la clé."""
    releve = Path(releve)
    moteur = releve.name == "moteur"
    lignes = json.loads(Path(table).read_text(encoding="utf-8"))["lignes"].get(DU_MOTEUR if moteur else releve.name, {})
    utiles = {k: {c: x[c] for c in ("type", "ou", "part", "nombre", "repartition", "contour") if c in x} for k, x in lignes.items() if x["type"] != "aucun"}
    sortie = RACINE / "moteur" / "data" / "station" / "domaine.json" if moteur else releve / "moteur" / "livrees.json"
    d = json.loads(sortie.read_text(encoding="utf-8")) if sortie.is_file() else {"cabines": {}}
    avant = json.dumps(d)
    if moteur:
        d["tables"]["RANGEMENT"] = utiles
    else:
        for c in d.get("cables", {}).values():
            c.pop("rangement", None)
        for k, x in utiles.items():
            if (releve / f"{k}.json").is_file():
                d.setdefault("cables", {}).setdefault(k, {})["rangement"] = x
    if json.dumps(d) != avant:
        sortie.parent.mkdir(parents=True, exist_ok=True)
        sortie.write_text(json.dumps(d, ensure_ascii=False, indent=1) + "\n" if moteur else json.dumps(d, ensure_ascii=False), encoding="utf-8")
    return len(utiles)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("commande", choices=("rapprocher", "batiments", "calculer", "bilan", "poser"))
    p.add_argument("fiches", nargs="?")
    p.add_argument("--station", action="append")
    p.add_argument("--domaine", action="append")
    p.add_argument("--cache", type=Path, default=CACHE)
    p.add_argument("--hors-ligne", action="store_true")
    a = p.parse_args()
    stations = a.station or list(DOMAINES)
    if a.commande == "rapprocher":
        if not a.fiches:
            p.error("il manque FICHES.json")
        rapprocher(a.fiches, stations, a.domaine)
    elif a.commande == "poser":
        if not a.fiches:
            p.error("il manque RELEVE")
        print(poser(a.fiches), "remontées avec un rangement")
    elif a.commande == "batiments":
        batiments(stations, a.cache, a.hors_ligne)
    elif a.commande == "calculer":
        calculer(stations)
    else:
        bilan()
    return 0


if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    raise SystemExit(main())
