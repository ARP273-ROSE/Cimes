#!/usr/bin/env python3
"""Pylônes réels des remontées suisses : position, nombre et hauteur, tirés du registre fédéral des obstacles à la
navigation aérienne (OFAC, couche « ch.bazl.luftfahrthindernis » de geo.admin.ch, données publiques).

Le registre décrit chaque installation à câble par ses portées (segments d'un appui au suivant, avec l'altitude du
câble à chaque bout) et par ses pylônes (points, avec leur hauteur au-dessus du sol). Pour chaque ligne du relevé :
  — pylônes absents de la carte (position estimée) : remplacés par les appuis du registre, si ses portées couvrent
    toute la ligne ;
  — pylônes relevés sur la carte : positions gardées, hauteurs prises au registre là où un appui correspond ;
    pour un téléphérique ou un tricâble de même nombre d'appuis, les positions du registre remplacent celles de la carte.
Les hauteurs vont dans RELEVE/geometrie_registre.json (clé de ligne → rang → hauteur), que l'import lit.

    pylones_suisse.py RELEVE [--ecrire]        sans --ecrire : montre seulement ce qui changerait

Les réponses du service sont gardées dans RELEVE/_registre/ (hors paquet) : une seconde passe ne redemande rien.
Seuls des nombres passent dans le paquet. Hors de Suisse le registre ne répond rien : lignes inchangées.
"""
import json
import math
import statistics
import sys
import urllib.parse
import urllib.request
from pathlib import Path

SERVICE = "https://api3.geo.admin.ch/rest/services/api/MapServer/identify"
COUCHE = "ch.bazl.luftfahrthindernis"
ECART_AXE = 18.0          # un appui du registre est à moins de cela de l'axe de la ligne, m
RETRAIT = {"telepherique": 60.0, "trois_s": 60.0}      # en deçà d'une gare : charpente de la gare, pas un pylône
H_MAX = 200.0


def demander(cache: Path, cle: str, sud: float, ouest: float, nord: float, est: float) -> list:
    fichier = cache / (cle + ".json")
    if fichier.is_file():
        return json.loads(fichier.read_text(encoding="utf-8"))
    tout, decalage = [], 0
    while True:
        q = urllib.parse.urlencode({"geometryType": "esriGeometryEnvelope", "geometry": "%f,%f,%f,%f" % (ouest, sud, est, nord),
                                    "sr": "4326", "layers": "all:" + COUCHE, "tolerance": "0", "returnGeometry": "true",
                                    "geometryFormat": "geojson", "limit": "200", "offset": str(decalage), "lang": "fr"})
        req = urllib.request.Request(SERVICE + "?" + q, headers={"User-Agent": "client-generique/1.0"})
        with urllib.request.urlopen(req, timeout=60) as r:
            lot = json.loads(r.read(8 << 20).decode("utf-8")).get("results", [])
        tout += lot
        if len(lot) < 200 or decalage > 2000:
            break
        decalage += 200
    cache.mkdir(parents=True, exist_ok=True)
    fichier.write_text(json.dumps(tout), encoding="utf-8")
    return tout


def nombre(v, mini, maxi):
    return float(v) if isinstance(v, (int, float)) and not isinstance(v, bool) and mini <= v <= maxi else None


def appuis_du_registre(ligne: dict, objets: list):
    """[(d, altitude du câble ou None, hauteur de pylône ou None)] de l'installation du registre posée sur la ligne,
    et la part de la ligne que ses portées couvrent."""
    (la0, lo0), (la1, lo1) = ligne["aval"], ligne["amont"]
    kx = 111320.0 * math.cos(math.radians(la0))
    bx, bz = (lo1 - lo0) * kx, (la1 - la0) * 110540.0
    corde = math.hypot(bx, bz)
    if corde < 30.0:
        return [], 0.0
    ux, uz = bx / corde, bz / corde
    longueur = float(ligne["profil"][-1][0])
    groupes = {}
    for o in objets:
        p, g = o.get("properties") or {}, o.get("geometry") or {}
        if p.get("obstacletype") != "CABLE_CAR" or g.get("type") not in ("Point", "LineString"):
            continue
        pts = [g["coordinates"]] if g["type"] == "Point" else g["coordinates"]
        noeuds = []
        for c in pts:
            if not (isinstance(c, list) and len(c) >= 2 and nombre(c[0], -180, 180) is not None and nombre(c[1], -90, 90) is not None):
                noeuds = []
                break
            x, z = (c[0] - lo0) * kx, (c[1] - la0) * 110540.0
            noeuds.append((x * ux + z * uz, abs(x * uz - z * ux), nombre(c[2], 0, 5000) if len(c) > 2 else None))
        if not noeuds:
            continue
        gr = groupes.setdefault(str(p.get("registrationnumber", "")).split("_")[0][:40], {"points": [], "portees": []})
        if g["type"] == "Point":
            gr["points"].append((noeuds[0][0], noeuds[0][1], nombre(p.get("maxheightagl"), 1.0, H_MAX)))
        else:
            gr["portees"].append(noeuds)
    meilleur, couverture_max = [], 0.0
    for gr in groupes.values():
        bouts = [n for portee in gr["portees"] for n in portee]
        if len(bouts) < 2 or statistics.median(n[1] for n in bouts) > ECART_AXE:
            continue
        sur_axe = [portee for portee in gr["portees"] if all(n[1] <= ECART_AXE * 1.5 for n in portee)]
        if not sur_axe:
            continue
        # part de la ligne couverte par les portées (réunion des intervalles)
        inter = sorted((max(0.0, min(n[0] for n in po)), min(corde, max(n[0] for n in po))) for po in sur_axe)
        couvert, fin = 0.0, 0.0
        for a, b in inter:
            if b > max(a, fin):
                couvert += b - max(a, fin)
                fin = b
        couverture = couvert / corde
        if couverture <= couverture_max:
            continue
        couverture_max = couverture
        echelle = longueur / corde
        brut = [(n[0] * echelle, n[2], None) for po in sur_axe for n in po]
        brut += [(d * echelle, None, h) for d, ecart, h in gr["points"] if ecart <= ECART_AXE * 1.5]
        brut.sort(key=lambda t: t[0])
        meilleur = []
        for d, alt, h in brut:                      # les deux brins et le point du pylône : un seul appui
            if meilleur and d - meilleur[-1][0] < 14.0:
                d0, a0, h0 = meilleur[-1]
                meilleur[-1] = (d0, max(x for x in (a0, alt) if x is not None) if (a0 is not None or alt is not None) else None,
                                h0 if h0 is not None else h)
            else:
                meilleur.append((d, alt, h))
    return meilleur, couverture_max


def sol(profil, d):
    for (d0, y0), (d1, y1) in zip(profil, profil[1:]):
        if d0 <= d <= d1:
            return y0 + (y1 - y0) * (d - d0) / max(d1 - d0, 1e-6)
    return profil[-1][1]


def main() -> None:
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    releve, ecrire = Path(sys.argv[1]), "--ecrire" in sys.argv
    geometrie = {}
    for f in sorted(releve.glob("*.json")):
        try:
            ligne = json.loads(f.read_text(encoding="utf-8"))
        except ValueError:
            continue
        if not isinstance(ligne, dict) or "pylones" not in ligne or ligne.get("famille") in ("funiculaire", "tapis"):
            continue
        (la0, lo0), (la1, lo1) = ligne["aval"], ligne["amont"]
        objets = demander(releve / "_registre", ligne["cle"][:60], min(la0, la1) - 0.001, min(lo0, lo1) - 0.0015,
                          max(la0, la1) + 0.001, max(lo0, lo1) + 0.0015)
        appuis, couverture = appuis_du_registre(ligne, objets)
        if not appuis:
            continue
        longueur = float(ligne["profil"][-1][0])
        retrait = RETRAIT.get(ligne["famille"], 20.0)
        en_ligne = [a for a in appuis if retrait < a[0] < longueur - retrait]

        def hauteur(a):
            if a[2] is not None:
                return a[2]
            if a[1] is not None:
                h = a[1] - (float(ligne["altitude_aval"]) + sol(ligne["profil"], a[0]))
                return h if 3.0 <= h <= H_MAX else None
            return None

        estimee = "position des pylônes" in ligne.get("estime", [])
        avant = len(ligne["pylones"])
        # un monocâble dont le registre ne donne que de très longues portées : seuls ses grands pylônes y sont
        monocable = ligne["famille"] not in ("telepherique", "trois_s")
        complet = couverture >= 0.9 and not (monocable and longueur / (len(en_ligne) + 1) > 350.0)
        # téléphériques et tricâbles : même nombre d'appuis au registre que sur la carte → positions du registre
        # (levé officiel ; la carte place parfois ces grands pylônes à plusieurs dizaines de mètres)
        memes = not monocable and len(en_ligne) == avant and avant > 0
        if (estimee or memes) and complet:
            modele = ligne["pylones"][0] if ligne["pylones"] else {"montee": [[8, "S"]], "descente": [[6, "S"]]}
            ligne["pylones"] = [dict(modele, d=round(a[0], 2)) for a in en_ligne]
            ligne["estime"] = [e for e in ligne["estime"] if e != "position des pylônes"]
            hs = {k: hauteur(a) for k, a in enumerate(en_ligne)}
            action = "positions et hauteurs du registre"
        else:
            hs = {}
            for k, p in enumerate(ligne["pylones"]):
                proches = [a for a in en_ligne if abs(a[0] - float(p["d"])) <= 15.0]
                if proches and not estimee:
                    hs[k] = hauteur(min(proches, key=lambda a: abs(a[0] - float(p["d"]))))
            action = "hauteurs du registre" if hs else "rien de sûr"
        hs = {k: round(h, 1) for k, h in hs.items() if h is not None}
        if hs:
            geometrie[ligne["cle"]] = [{"k": k, "h": h} for k, h in sorted(hs.items())]
            if len(hs) == len(ligne["pylones"]):
                ligne["estime"] = [e for e in ligne["estime"] if e != "hauteur des pylônes"]
        print("%-46s %5.0f m  carte %2d%s  registre %2d (couvre %3.0f %%)  → %2d pylônes, %2d hauteurs  [%s]" % (
            f.name[:46], longueur, avant, "e" if estimee else " ", len(en_ligne), 100 * couverture, len(ligne["pylones"]), len(hs), action))
        if ecrire and action != "rien de sûr":
            if "registre OFAC" not in ligne.get("source", ""):
                ligne["source"] = (ligne.get("source", "") + " ; pylônes : registre OFAC des obstacles à la navigation aérienne").strip(" ;")
            f.write_text(json.dumps(ligne, ensure_ascii=False), encoding="utf-8")
    if ecrire:
        (releve / "geometrie_registre.json").write_text(json.dumps(geometrie, ensure_ascii=False), encoding="utf-8")
    print("%d lignes avec des hauteurs réelles" % len(geometrie))


if __name__ == "__main__":
    main()
