#!/usr/bin/env python3
"""Axe coudé des téléskis : les virages de la carte, un pylône de virage à chaque coude.

    axes_remontees.py importer RELEVE OSM.json [OSM.json …]   note l'axe de la voie (« axe », [lat, lon] de l'aval vers
                                                              l'amont) dans chaque remontée d'un relevé existant
    axes_remontees.py RELEVE                                  pose les virages (appelé à la fin de completer_station.py,
                                                              ou de « poser-recherche » sans complément) ; rejouable

Un relevé ne gardait que les deux bouts de la voie : 50 téléskis passaient jusqu'à 267 m de leur vrai tracé. Le moteur
sait suivre un axe coudé : « cables.<clé>.axe_pylones » de moteur/livrees.json donne la place de chaque pylône, les deux
brins, le layon et le skieur suivent ; l'abscisse d d'un pylône reste sa projection sur la droite des gares.
"""
import json
import math
import sys
from pathlib import Path

ECART_MIN = 3.0          # m hors de la droite des gares : en dessous, ligne droite (bruit de saisie)
TOLERANCE = 1.0          # m : simplification du tracé (Douglas-Peucker)
ANGLE_MIN = 2.5          # degrés : bruit de saisie
GROUPE = 15.0            # m : nœuds d'un même virage
ANGLE_PYLONE = 21.0      # degrés déviés au plus par un pylône : 20,7° sur le P10 de Ferrand Sud, seul au virage (photos
                         # du reportage 1768) ; au-delà, plusieurs pylônes à PAS_VIRAGE (ESTIMÉ)
PAS_VIRAGE = 10.0        # m entre deux pylônes d'un même virage (ESTIMÉ)
ACCROCHE = 15.0          # m : un pylône de la carte si près du coude EST le pylône de virage
FAMILLES = ("teleski",)


class Plan:
    """Repère plan (m) d'une ligne : d le long de la droite aval → amont, x à droite de la montée (+X du moteur)."""

    def __init__(self, aval, amont):
        self.la, self.lo = float(aval[0]), float(aval[1])
        self.k = 111320.0 * math.cos(math.radians(self.la))
        e, n = (amont[1] - self.lo) * self.k, (amont[0] - self.la) * 111320.0
        self.longueur = math.hypot(e, n)
        self.u = (e / self.longueur, n / self.longueur)

    def vers(self, q):
        e, n = (q[1] - self.lo) * self.k, (q[0] - self.la) * 111320.0
        return (e * self.u[0] + n * self.u[1], e * self.u[1] - n * self.u[0])

    def geo(self, d, x):
        e, n = d * self.u[0] + x * self.u[1], d * self.u[1] - x * self.u[0]
        return [round(self.la + n / 111320.0, 7), round(self.lo + e / self.k, 7)]


def ecart_droite(p, a, b) -> float:
    l2 = (b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2
    t = 0.0 if l2 == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * (b[0] - a[0]) + (p[1] - a[1]) * (b[1] - a[1])) / l2))
    return math.hypot(p[0] - a[0] - t * (b[0] - a[0]), p[1] - a[1] - t * (b[1] - a[1]))


def ecart_axe(p, axe) -> float:
    return min(ecart_droite(p, a, b) for a, b in zip(axe, axe[1:]))


def simplifier(pts: list, tol: float) -> list:
    if len(pts) < 3:
        return pts
    k = max(range(1, len(pts) - 1), key=lambda i: ecart_droite(pts[i], pts[0], pts[-1]))
    if ecart_droite(pts[k], pts[0], pts[-1]) <= tol:
        return [pts[0], pts[-1]]
    return simplifier(pts[:k + 1], tol)[:-1] + simplifier(pts[k:], tol)


def cap(a, b) -> float:
    return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))


def sans_boucle(pts: list) -> list:
    """Voie qui repasse par un de ses points (boucle de lâcher dessinée au sommet du Planey) : coupée au premier passage."""
    for i, p in enumerate(pts):
        for j in range(i + 2, len(pts)):
            if math.dist(p, pts[j]) < 1.0:
                return pts[:i + 1]
    return pts


def coudes(pts: list) -> list:
    """[(d, x, angle en degrés)…] des coudes d'un tracé (repère Plan, de l'aval vers l'amont)."""
    s = simplifier(pts, TOLERANCE)
    groupes = []
    for i in range(1, len(s) - 1):
        if groupes and math.dist(s[i], s[groupes[-1][-1]]) < GROUPE:
            groupes[-1].append(i)
        else:
            groupes.append([i])
    sortie = []
    for g in groupes:
        a, b, c, e = s[g[0] - 1], s[g[0]], s[g[-1]], s[g[-1] + 1]
        angle = (cap(c, e) - cap(a, b) + 180.0) % 360.0 - 180.0
        if abs(angle) < ANGLE_MIN:
            continue
        p = b
        if len(g) > 1:         # (virage dessiné en plusieurs nœuds : le croisement des deux portées)
            r, t = (b[0] - a[0], b[1] - a[1]), (e[0] - c[0], e[1] - c[1])
            den = r[0] * t[1] - r[1] * t[0]
            k = ((c[0] - a[0]) * t[1] - (c[1] - a[1]) * t[0]) / den
            p = (a[0] + k * r[0], a[1] + k * r[1])
            if min(math.dist(p, s[i]) for i in g) > GROUPE:
                p = s[g[len(g) // 2]]
        sortie.append((p[0], p[1], angle))
    return sortie


def pylones_de_virage(cs: list, longueur: float) -> list:
    """Points (d, x) des pylônes de virage : un par coude, ou une suite sur l'arc quand l'angle dépasse ANGLE_PYLONE."""
    bouts = [(0.0, 0.0)] + [(d, x) for d, x, _ in cs] + [(longueur, 0.0)]
    pts = []
    for i, (d, x, angle) in enumerate(cs):
        n = max(1, math.ceil(abs(angle) / ANGLE_PYLONE))
        if n == 1:
            pts.append((d, x))
            continue
        c0, pas = cap(bouts[i], (d, x)), angle / n
        # (n − 1 côtés de PAS_VIRAGE, tournés de pas en pas, centrés sur le coude : tangents aux deux portées)
        rel = [(0.0, 0.0)]
        for j in range(1, n):
            a = math.radians(c0 + pas * j)
            rel.append((rel[-1][0] + PAS_VIRAGE * math.cos(a), rel[-1][1] + PAS_VIRAGE * math.sin(a)))
        c1, c2 = math.radians(c0), math.radians(c0 + angle)
        # départ de l'arc à t en deçà du coude sur la portée d'arrivée, fin à t au-delà sur celle de départ (symétrie)
        corde = math.hypot(*rel[-1])
        t = corde / (2.0 * math.cos(math.radians(angle) / 2.0))
        t = min(t, 0.4 * math.dist(bouts[i], (d, x)), 0.4 * math.dist((d, x), bouts[i + 2]))
        dep, fin = (d - t * math.cos(c1), x - t * math.sin(c1)), (d + t * math.cos(c2), x + t * math.sin(c2))
        for r in rel:
            f = 0.0 if corde == 0 else math.hypot(*r) / corde
            pts.append((dep[0] + r[0] + (fin[0] - dep[0] - rel[-1][0]) * f, dep[1] + r[1] + (fin[1] - dep[1] - rel[-1][1]) * f))
    return pts


def x_axe(axe: list, d: float) -> float:
    for a, b in zip(axe, axe[1:]):
        if d <= b[0]:
            return a[1] + (b[1] - a[1]) * max(0.0, min(1.0, (d - a[0]) / max(b[0] - a[0], 0.01)))
    return axe[-1][1]


def relief_de(releve: Path):
    """Altitude du relief du relevé à (lat, lon) ; None sans relief."""
    if not (releve / "relief.f32").is_file() or not (releve / "relief.grille").is_file():
        return None
    import numpy as np
    from releve_station import Repere, bilineaire
    g = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    st = json.loads((releve / "station.json").read_text(encoding="utf-8"))
    rep = Repere(st["origine"]["lat"], st["origine"]["lon"])
    r = np.fromfile(releve / "relief.f32", "<f4").reshape(int(g.get("nz") or g.get("noeuds")), -1)

    def h(lat, lon):
        x, z = rep.local(lat, lon)
        return float(bilineaire(r, np.array([[(x - g["x0"]) / g["pas"]]]), np.array([[(z - g["z0"]) / g["pas"]]]))[0, 0])
    return h


def restaurer(ligne: dict) -> None:
    """Remet pylônes et profil d'avant les virages (avant qu'une fiche ne soit posée de nouveau)."""
    for champ in ("pylones", "profil"):
        if champ + "_droite" in ligne:
            ligne[champ] = ligne.pop(champ + "_droite")


def restaurer_releve(releve: Path) -> None:
    for f in sorted(Path(releve).glob("*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        if isinstance(d, dict) and "pylones_droite" in d:
            restaurer(d)
            f.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")


def poser_ligne(ligne: dict, hauteur=None) -> list:
    """Pose les virages d'une ligne qui porte « axe ». Rend la place [lat, lon] de chaque pylône, [] si elle est droite."""
    from fiches_remontees import nature_de, placer_pylones
    restaurer(ligne)
    if ligne.get("famille") not in FAMILLES or len(ligne.get("axe") or []) < 3:
        return []
    plan = Plan(ligne["aval"], ligne["amont"])
    pts = [plan.vers(q) for q in ligne["axe"]]
    if math.hypot(*pts[0]) > math.hypot(*pts[-1]):
        pts = pts[::-1]                                 # (ligne retournée depuis l'import)
    pts = sans_boucle(pts)
    if math.hypot(*pts[0]) > 30.0 or math.dist(pts[-1], (plan.longueur, 0.0)) > 30.0:
        return []                                       # (gares déplacées loin de la voie : rien plutôt qu'un pari)
    pts = [(0.0, 0.0)] + pts[1:-1] + [(plan.longueur, 0.0)]
    if len(pts) < 3 or max(abs(x) for _, x in pts) <= ECART_MIN:
        return []
    virages = pylones_de_virage(coudes(pts), plan.longueur)
    axe = [(0.0, 0.0)] + virages + [(plan.longueur, 0.0)]
    if not virages or any(b[0] - a[0] < 2.0 for a, b in zip(axe, axe[1:])):
        return []                                       # (le tracé recule le long de la droite des gares : à voir)
    anciens = ligne.get("pylones", [])
    if ligne.get("profil"):
        profil = [[p[0], p[1]] for p in ligne["profil"]]
        if hauteur is not None:
            for p in profil:
                x = x_axe(axe, p[0])
                if abs(x) >= 1.0:
                    p[1] = round(hauteur(*plan.geo(p[0], x)) - float(ligne["altitude_aval"]), 2)
        ligne["profil_droite"], ligne["profil"] = ligne["profil"], profil
    if "position des pylônes" in ligne.get("estime", []) and anciens and ligne.get("profil"):
        # (positions déduites du terrain sous la droite des gares : à refaire sous l'axe)
        ds = placer_pylones(ligne["profil"], [nature_de(p) for p in anciens])
        libres = [dict(p, d=d) for p, d in zip(anciens, ds)]
    else:
        libres = [dict(p) for p in anciens]
    pylones = []
    for d, _ in virages:
        pres = min(libres, key=lambda p: abs(float(p["d"]) - d), default=None)
        if pres is not None and abs(float(pres["d"]) - d) <= ACCROCHE:
            libres.remove(pres)
        else:
            pres = {"montee": [[8, "S"]], "descente": [[6, "S"]]}
        pylones.append(dict(pres, d=round(d, 2)))
    pylones += [p for p in libres if all(abs(float(p["d"]) - d) > 8.0 for d, _ in virages)]
    pylones.sort(key=lambda p: float(p["d"]))
    ligne["pylones_droite"], ligne["pylones"] = anciens, pylones
    ligne["virages"] = [round(a, 1) for _, _, a in coudes(pts)]
    return [plan.geo(float(p["d"]), x_axe(axe, float(p["d"]))) for p in pylones]


def poser_axes(releve: Path) -> dict:
    releve = Path(releve)
    sortie = releve / "moteur" / "livrees.json"
    livrees = json.loads(sortie.read_text(encoding="utf-8")) if sortie.is_file() else {"cabines": {}}
    cables, hauteur, bilan = livrees.setdefault("cables", {}), relief_de(releve), {"coudees": 0, "du_complement": 0}
    for f in sorted(releve.glob("*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        if not isinstance(d, dict) or not d.get("axe"):
            continue
        cle, avant = d["cle"], json.dumps(d)
        regl = cables.get(cle, {})
        if "axe_pylones" in regl and not regl.get("axe_carte"):
            bilan["du_complement"] += 1                 # (tracé d'une orthophoto ou d'un complément : prime)
            continue
        places = poser_ligne(d, hauteur)
        if places:
            cables.setdefault(cle, {}).update({"axe_pylones": places, "axe_carte": True})
            bilan["coudees"] += 1
        elif regl.get("axe_carte"):
            del regl["axe_pylones"], regl["axe_carte"]
        if json.dumps(d) != avant:
            f.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")
    if cables:
        sortie.parent.mkdir(parents=True, exist_ok=True)
        sortie.write_text(json.dumps(livrees, ensure_ascii=False), encoding="utf-8")
    return bilan


def sans_crochet(d: dict, plan: Plan, g: list) -> list:
    """Voie finie par un crochet (moins de 60 m, à plus de 60° de la ligne : la sortie du lâcher, Poya 2) : la gare
    amont est au départ du crochet, pas à son bout. Déplace la gare et ramène pylônes et profil à la ligne raccourcie."""
    from fiches_remontees import hauteur_profil
    pts = [plan.vers(q) for q in g]
    for i in range(len(pts) - 2, 0, -1):
        if math.dist(pts[i], pts[-1]) > 60.0 or math.dist(pts[i], (plan.longueur, 0.0)) > 60.0:
            break
        ecart = abs((cap(pts[-2], pts[-1]) - cap(pts[0], pts[i]) + 180.0) % 360.0 - 180.0)
        if 60.0 < ecart < 150.0 and all(abs((cap(a, b) - cap(pts[0], pts[i]) + 180.0) % 360.0 - 180.0) > 30.0
                                        for a, b in zip(pts[i:], pts[i + 1:])):
            if math.dist(pts[-1], (plan.longueur, 0.0)) < 1.0 and max(ecart_droite(q, pts[0], pts[i]) for q in pts[:i]) < 5.0:
                k = math.hypot(*pts[i]) / plan.longueur
                d["amont"], g = list(g[i]), g[:i + 1]
                d["pylones"] = [dict(p, d=round(p["d"], 2)) for p in d["pylones"] if p["d"] < k * plan.longueur - 15.0]
                bout = round(k * plan.longueur, 2)
                d["profil"] = [p for p in d["profil"] if p[0] < bout - 5.0] + [[bout, round(hauteur_profil(d["profil"], bout), 2)]]
    return g


def importer(releve: Path, cartes: list) -> int:
    import re
    voies = {}
    for c in cartes:
        els = json.loads(Path(c).read_text(encoding="utf-8")).get("elements", [])
        noeuds = {e["id"]: [e["lat"], e["lon"]] for e in els if e.get("type") == "node" and "lat" in e}
        for e in els:
            if e.get("type") == "way" and "aerialway" in e.get("tags", {}):
                g = [[p["lat"], p["lon"]] for p in e["geometry"] if p] if e.get("geometry") \
                    else [noeuds[n] for n in e.get("nodes", []) if n in noeuds]
                if len(g) > 1:
                    voies[e["id"]] = g
    n = 0
    for f in sorted(Path(releve).glob("*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        m = re.search(r"voie (\d+)", str(d.get("source", ""))) if isinstance(d, dict) and d.get("aval") else None
        if not m or int(m[1]) not in voies:
            continue
        g, plan = voies[int(m[1])], Plan(d["aval"], d["amont"])
        if math.hypot(*plan.vers(g[0])) > math.hypot(*plan.vers(g[-1])):
            g = g[::-1]
        if d.get("famille") in FAMILLES:
            g = sans_crochet(d, plan, g)
        d["axe"] = g
        f.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")
        n += 1
    return n


def main() -> None:
    if len(sys.argv) >= 4 and sys.argv[1] == "importer":
        print(json.dumps({"axes": importer(Path(sys.argv[2]), sys.argv[3:])}))
    elif len(sys.argv) == 2:
        print(json.dumps(poser_axes(Path(sys.argv[1]))))
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
