#!/usr/bin/env python3
"""Trains d'une station relevée : voie, arrêts, tunnels, crémaillère — depuis OpenStreetMap (ODbL).

  releve_trains.py RELEVE [--osm FICHIER] [--garder-osm FICHIER] [--relief-hd DOSSIER_DU_PACK] [--complement FICHIER]

RELEVE est le dossier écrit par outils/releve_station.py (station.json, relief.grille, relief.f32). Écrit
RELEVE/moteur/trains.json, annexe que le paquet emporte telle quelle :

  {"trains": [{"cle", "nom", "cremaillere" ("" : voie à adhérence), "ecartement" (mm), "longueur" (m),
               "trace": [[x, z, y], …]   repère du jeu, y = altitude de la voie,
               "arrets": [{"nom", "d"}]  d = distance le long de la voie depuis son bout le plus bas,
               "tunnels": [[d0, d1], …], "ponts": [[d0, d1], …], "viaducs": [[d0, d1], …], "source"}]}

« viaducs » : les ponts de maçonnerie à arches (bridge=viaduct, bridge:structure=arch), aussi dans « ponts ». Les
arrêts sont les gares et haltes de la carte, et les quais nommés (bien des haltes n'ont que leur quai sur la carte).

Une ligne = une relation « route » ferroviaire de la carte ; ses voies sont mises bout à bout, la plus longue suite
est gardée, coupée au relief relevé. Deux relations qui parcourent la même voie (les deux sens, deux dessertes) ne
donnent qu'une ligne. L'altitude est celle du relief à 25 m, lissée sur 300 m (une voie ferrée n'a pas de marche) ;
en tunnel et sur un pont, la pente est tenue droite d'un bout à l'autre (le relief n'y donne pas la voie).

Avec --relief-hd (le dossier d'un pack haute définition, tuiles mnt/ au mètre de outils/pack_hd_station.py), la voie
est relevée sur le relief au mètre : à chaque pas de 2 m, la médiane d'un profil en travers de 7 m (la plateforme,
pas le talus ni le rail d'à côté), puis une médiane glissante de 30 m et un lissage de 40 m. Là où le pack ne couvre
pas, le relief à 25 m sert comme sans l'option.

Avec --complement (le fichier outils/complements/STATION.json), trois clés facultatives de « trains.<clé de ligne> » :
  "altitudes": {"Nom d'arrêt": altitude (m), …}   arrêts en tunnel dont l'altitude est publiée : le profil du tunnel
      passe par eux (droites raccordées, pente bornée à 250 ‰) au lieu d'aller droit d'un portail à l'autre ;
  "arrets_non_desservis": ["Nom d'arrêt", …]      arrêts gardés dans les données, où les rames ne s'arrêtent plus ;
  "cavernes": {"Nom d'arrêt": {…}, …}              arrêt en tunnel dessiné en salle creusée dans la roche (champs lus
      et bornés par le moteur, trains_caverne.gd : côté et largeur du quai, hauteur, voies, issue, baies vitrées).
Le nom d'une relation « Réf: A => B => C » de la carte est rendu « A – B – C » (la clé de la ligne ne change pas).
"""
import argparse
import json
import math
import re
import sys
import time
import unicodedata
import urllib.parse
import urllib.request
from pathlib import Path

import numpy as np

OVERPASS = ["https://overpass.openstreetmap.fr/api/interpreter", "https://overpass-api.de/api/interpreter"]
M_PAR_DEGRE = 111320.0
VOIES = ("rail", "narrow_gauge", "tram", "light_rail")
LONGUEUR_MINI = 800.0                 # m : en dessous, ce n'est pas une ligne (raccordement, voie de dépôt)


def texte(v, n=80) -> str:
    return "".join(c for c in str(v or "") if c.isprintable())[:n].strip()


def cle_de(nom: str) -> str:
    plat = unicodedata.normalize("NFKD", nom).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", "_", plat).strip("_")[:40] or "train"


REPONSE_MAX = 256 << 20               # octets : au-delà, la réponse du service est refusée


def chercher(url: str, corps: bytes) -> bytes:
    """Réponse d'une adresse en https, bornée en taille."""
    if not url.startswith("https://"):
        raise OSError("adresse refusée (https exigé)")
    with urllib.request.urlopen(urllib.request.Request(url, data=corps, headers={"User-Agent": "cimes-releve/0.1"}), timeout=180) as r:
        reponse = r.read(REPONSE_MAX + 1)
    if len(reponse) > REPONSE_MAX:
        raise OSError("réponse trop grosse")
    return reponse


class ReliefAuMetre:
    """Les tuiles mnt/ d'un pack haute définition (2000 nœuds de côté au pas de 1 m), lues à la demande."""
    COTE = 2000

    def __init__(self, tuiles: Path, x0: float, z0: float, ni: int, nj: int):
        self.tuiles, self.x0, self.z0, self.ni, self.nj, self.cache = tuiles, x0, z0, ni, nj, {}

    def hauteur(self, x: float, z: float) -> float:
        i, j = int(round(z - self.z0)), int(round(x - self.x0))
        if not (0 <= i < self.ni and 0 <= j < self.nj):
            return math.nan
        ti, tj = i - i % self.COTE, j - j % self.COTE
        if (ti, tj) not in self.cache:
            f = self.tuiles / ("%05d_%05d.bin" % (ti, tj))
            h, w = min(self.COTE, self.ni - ti), min(self.COTE, self.nj - tj)
            self.cache[(ti, tj)] = np.memmap(f, "<f4", "r", shape=(h, w)) if f.exists() and f.stat().st_size == 4 * h * w else None
        t = self.cache[(ti, tj)]
        if t is None:
            return math.nan
        v = float(t[i - ti, j - tj])
        return v if -500.0 < v < 9000.0 else math.nan


def glissant(d: np.ndarray, y: np.ndarray, demi: np.ndarray, f) -> np.ndarray:
    """f (moyenne, médiane) de y sur la fenêtre de demi-largeur demi[k] (m) autour de chaque point de la voie ;
    aux bouts, la fenêtre se resserre pour rester centrée (une moyenne de travers y fausserait l'altitude)."""
    demi = np.minimum(demi, np.minimum(d - d[0], d[-1] - d))
    a, b = np.searchsorted(d, d - demi), np.searchsorted(d, d + demi, side="right")
    return np.array([f(y[a[k]:max(b[k], a[k] + 1)]) for k in range(len(d))])


PENTE_MAXI = 0.25                     # m/m : au-delà, une altitude imposée est refusée (crémaillère la plus raide admise ici)
RAYON_RACCORD = 600.0                 # m : raccord vertical entre deux pentes d'un profil imposé (ESTIMÉ)


def nom_affiche(nom: str) -> str:
    """Nom d'une ligne tel que le joueur le lit : sans la référence de la carte ni ses flèches (« R1: A => B » →
    « A – B »). Un nom sans flèche, ou sans référence chiffrée devant, est rendu tel quel."""
    sans = re.sub(r"^[^:=]{0,10}\d[^:=]{0,6}:\s*", "", nom)
    if "=>" not in nom or sans == nom:
        return nom
    return " – ".join(m.strip() for m in sans.split("=>") if m.strip()) or nom


def imposer_altitudes(d: np.ndarray, y: np.ndarray, tunnels: list, noeuds: list, pente_maxi: float = PENTE_MAXI,
                      rayon: float = RAYON_RACCORD) -> np.ndarray:
    """Profil en long (d abscisses, y altitudes) repris dans les tunnels qui portent un arrêt d'altitude connue.
    noeuds : [(abscisse, altitude), …]. Dans chaque tunnel concerné, la voie va en droites du portail au premier arrêt,
    d'arrêt en arrêt, puis au portail suivant (altitude des portails : celle du profil reçu) ; un tunnel qui touche un
    bout de la ligne y garde, au-delà de son dernier arrêt, la pente qui y mène (pas de cassure sous le quai du terminus). Chaque changement de pente est
    raccordé sur rayon·Δpente mètres (deux moyennes glissantes : noyau en triangle), et les droites sont décalées
    jusqu'à ce que la voie raccordée passe à moins de 5 cm de chaque altitude imposée. Un arrêt hors tunnel est
    ignoré (le relief y donne la voie). ValueError si deux points imposent plus de pente_maxi."""
    def bout(xs, hs, cote):
        # pente de la droite qui touche ce bout (0 : le premier arrêt ; -1 : le dernier), nulle s'il est seul
        if len(xs) < 2:
            return 0.0
        a, b = (0, 1) if cote == 0 else (-2, -1)
        return (hs[b] - hs[a]) / max(xs[b] - xs[a], 1e-6)

    y = np.array(y, dtype=float)
    for d0, d1 in tunnels:
        dans = sorted((float(s), float(h)) for s, h in noeuds if d0 <= s <= d1)
        if not dans:
            continue
        cibles = [h for _, h in dans]
        ou = [s for s, _ in dans]
        zone = (d >= d0 - 0.5) & (d <= d1 + 0.5)                # (bornes des ouvrages arrondies au décimètre)
        for _ in range(12):
            xs, hs = list(ou), list(cibles)
            if d0 > d[0] + 1.0:
                xs, hs = [float(d0)] + xs, [float(np.interp(d0, d, y))] + hs
            else:
                xs, hs = [float(d[0])] + xs, [hs[0] - bout(xs, hs, 0) * (xs[0] - float(d[0]))] + hs
            if d1 < d[-1] - 1.0:
                xs, hs = xs + [float(d1)], hs + [float(np.interp(d1, d, y))]
            else:
                xs, hs = xs + [float(d[-1])], hs + [hs[-1] + bout(xs, hs, -1) * (float(d[-1]) - xs[-1])]
            pentes = [(hs[k + 1] - hs[k]) / max(xs[k + 1] - xs[k], 1e-6) for k in range(len(xs) - 1) if xs[k + 1] - xs[k] > 1.0]
            if max(abs(p) for p in pentes) > pente_maxi + 0.004:
                raise ValueError("altitudes imposées : %.0f ‰ entre deux points du tunnel %.0f–%.0f m (%.0f ‰ au plus)"
                                 % (1000.0 * max(abs(p) for p in pentes), d0, d1, 1000.0 * pente_maxi))
            droit = y.copy()
            droit[zone] = np.interp(d[zone], xs, hs)
            # (pente du profil reçu de part et d'autre : le portail est raccordé comme un arrêt)
            dehors = [float(np.interp(d0, d, y) - np.interp(max(d0 - 60.0, d[0]), d, y)) / 60.0,
                      float(np.interp(min(d1 + 60.0, d[-1]), d, y) - np.interp(d1, d, y)) / 60.0]
            # (au bout de la ligne, la droite est prolongée : ni cassure, ni tronçon à compter)
            debut, fin = d0 > d[0] + 1.0, d1 < d[-1] - 1.0
            cassure = max(abs(b - a) for a, b in zip(([dehors[0]] if debut else []) + pentes, pentes[0 if debut else 1:] + ([dehors[1]] if fin else [])))
            entre = [b - a for a, b in zip(xs, xs[1:]) if b - a > 1.0][0 if debut else 1:None if fin else -1]
            large = min(max(rayon * cassure, 20.0), 0.45 * min(entre)) if entre else 20.0
            demi = np.where((d >= d0 - large) & (d <= d1 + large), large / 2.0, 0.0)
            lisse = droit
            for _ in range(2):
                lisse = glissant(d, lisse, demi, np.mean)
            ecarts = [h - float(np.interp(s, d, lisse)) for (s, h) in dans]
            if max(abs(e) for e in ecarts) < 0.05:
                break
            cibles = [c + e for c, e in zip(cibles, ecarts)]
        y = lisse
    return y


# Cotes du dessin de la voie dans le jeu (trains_domaine.gd), dont dépend la garde au sol d'un profil raccordé
JEU_H_RAIL, JEU_LISSE_VIRAGE, JEU_RACCORD_CREM, JEU_RACCORD_ADH = 0.25, 12.0, 12.0, 32.0


def lissage_du_jeu(v: np.ndarray, w: int, prolonge: bool = True) -> np.ndarray:
    """Trois moyennes glissantes de demi-largeur w points, bouts tenus : le lissage que le jeu applique au profil en long
    (prolongé dans sa pente aux bouts) et au tracé à plat (fenêtre resserrée aux bouts)."""
    n = len(v)
    if prolonge:
        marge, k0 = 3 * w + 2, max(min(w, n - 1), 1)
        g0, g1 = (v[k0] - v[0]) / k0, (v[-1] - v[-1 - k0]) / k0
        v = np.concatenate([v[0] - g0 * np.arange(marge, 0, -1), v, v[-1] + g1 * np.arange(1, marge + 1)])
    i = np.arange(len(v))
    r = np.minimum(w, np.minimum(i, len(v) - 1 - i))
    for _ in range(3):
        c = np.concatenate([[0.0], np.cumsum(v)])
        v = (c[i + r + 1] - c[i - r]) / (2 * r + 1)
    return v[marge:marge + n] if prolonge else v


def raccorder_profil(d: np.ndarray, y: np.ndarray, bas: np.ndarray, rayon: float, pente_maxi: float, demi_jeu: float,
                     fixes: np.ndarray | None = None) -> np.ndarray:
    """Profil en long d'une voie : le plus proche de y (somme des écarts) qui reste au-dessus de `bas` (le sol que le
    jeu affiche, −inf dans les ouvrages), dont aucun raccordement vertical n'est plus serré que `rayon` et dont la
    pente ne dépasse pas `pente_maxi` ; les points de `fixes` ne bougent pas. Une voie réelle est en remblai ou en
    tranchée là où le sol fait une bosse : son profil ne suit pas le terrain. La garde au sol est tenue APRÈS le lissage
    du jeu (demi_jeu m), qui abaisse un peu les sommets. d : à pas égal. ValueError si c'est impossible."""
    from scipy import sparse
    from scipy.optimize import linprog
    n, h = len(d), float(d[1] - d[0])
    w = max(int(round(demi_jeu / h)), 1)
    fixes = np.zeros(n, bool) if fixes is None else fixes
    bas = np.where(fixes, -np.inf, bas)
    un = sparse.identity(n, format="csr")
    d1 = sparse.diags([-1.0, 1.0], [0, 1], shape=(n - 1, n), format="csr")
    d2 = sparse.diags([1.0, -2.0, 1.0], [0, 1, 2], shape=(n - 2, n), format="csr")
    zero1, zero2 = sparse.csr_matrix((n - 1, n)), sparse.csr_matrix((n - 2, n))
    g1, g2 = d1 @ y, d2 @ y
    # inconnues : l'écart z au profil mesuré, et sa valeur absolue e (à rendre minimale)
    a_ub = sparse.vstack([sparse.hstack([un, -un]), sparse.hstack([-un, -un]),
                          sparse.hstack([d2, zero2]), sparse.hstack([-d2, zero2]),
                          sparse.hstack([d1, zero1]), sparse.hstack([-d1, zero1])], format="csr")
    c2, c1 = h * h / rayon, pente_maxi * h
    b_ub = np.concatenate([np.zeros(2 * n), c2 - g2, c2 + g2, c1 - g1, c1 + g1])
    cout = np.concatenate([np.zeros(n), np.ones(n)])
    plancher = bas.copy()
    z = np.zeros(n)
    for _ in range(6):
        mini = np.where(np.isfinite(plancher), plancher - y, -np.inf)
        bornes = [(0.0, 0.0) if fixes[k] else (None if mini[k] == -np.inf else float(mini[k]), None) for k in range(n)] + [(0.0, None)] * n
        res = linprog(cout, A_ub=a_ub, b_ub=b_ub, bounds=bornes, method="highs")
        if res.status != 0:
            raise ValueError("profil impossible à raccorder (rayon %.0f m, pente %.0f pour mille) : %s" % (rayon, 1000 * pente_maxi, res.message))
        z = res.x[:n]
        manque = np.where(np.isfinite(bas), bas - lissage_du_jeu(y + z, w), -np.inf)
        if float(manque.max()) <= 0.0:
            break
        plancher = np.where(manque > -0.05, plancher + np.maximum(manque, 0.0) + 0.05, plancher)
    return y + z


ENTRAXE_GARE = 4.6                    # m : entre deux voies à quai d'une gare de rebroussement (ESTIMÉ)


def couper_au_rebroussement(suite: list, arrets: list):
    """Coupe le tracé (points [x, z, marque]) à la pointe où la voie repart en arrière (demi-tour de plus de 150° à moins
    de 150 m d'un des `arrets` (x, z)). Rend les deux parties, chacune raccourcie du côté de la pointe jusqu'où elle est à
    ENTRAXE_GARE de l'autre ; None s'il n'y a pas de pointe."""
    suite = [q for k, q in enumerate(suite) if k == 0 or math.dist(q[:2], suite[k - 1][:2]) > 0.01]       # (points doublés aux jonctions)
    pire, ou = 150.0, -1
    for k in range(1, len(suite) - 1):
        if not any(math.dist(suite[k][:2], a) < 150.0 for a in arrets):
            continue
        u = (suite[k][0] - suite[k - 1][0], suite[k][1] - suite[k - 1][1])
        v = (suite[k + 1][0] - suite[k][0], suite[k + 1][1] - suite[k][1])
        n = math.hypot(*u) * math.hypot(*v)
        if n < 1e-9:
            continue
        angle = math.degrees(math.acos(max(-1.0, min(1.0, (u[0] * v[0] + u[1] * v[1]) / n))))
        if angle > pire:
            pire, ou = angle, k
    if ou < 0:
        return None

    def dense(pts):                    # (points tous les mètres, en partant de la pointe)
        out = [list(pts[0])]
        for q in pts[1:]:
            p, n = out[-1], max(1, int(math.ceil(math.dist(out[-1][:2], q[:2]))))
            out += [[p[0] + (q[0] - p[0]) * i / n, p[1] + (q[1] - p[1]) * i / n, q[2] if i == n or p[2] == q[2] else 0] for i in range(1, n + 1)]
        return out

    avant, apres = dense(suite[ou::-1]), dense(suite[ou:])
    k = next((i for i in range(min(len(avant), len(apres))) if math.dist(avant[i][:2], apres[i][:2]) >= ENTRAXE_GARE), None)
    if k is None:
        return None
    return avant[k:][::-1], apres[k:]


def chaine(voies: list) -> list:
    """Les voies (listes de points [x, z, ouvrage]) mises bout à bout : la plus longue suite. Le point de jonction
    est gardé des deux côtés : chacun porte la marque (0 à l'air libre, 1 tunnel, 2 pont) de sa voie."""
    def bout(a, b):
        return math.dist(a[:2], b[:2]) < 2.0

    reste, meilleure, meilleure_l = [v for v in voies if len(v) >= 2], [], 0.0
    while reste:
        suite = reste.pop(0)
        avance = True
        while avance:
            avance = False
            for k, v in enumerate(reste):
                if bout(suite[-1], v[0]):
                    suite = suite + v
                elif bout(suite[-1], v[-1]):
                    suite = suite + v[::-1]
                elif bout(suite[0], v[-1]):
                    suite = v + suite
                elif bout(suite[0], v[0]):
                    suite = v[::-1] + suite
                else:
                    continue
                reste.pop(k)
                avance = True
                break
        l = sum(math.dist(suite[k][:2], suite[k + 1][:2]) for k in range(len(suite) - 1))
        if l > meilleure_l:
            meilleure, meilleure_l = suite, l
    return meilleure


def simplifier(pts: list, tol: float) -> list:
    """Douglas-Peucker sans récursion, écart mesuré dans l'espace (points [x, z, y, …]) : une rupture de pente sur
    un alignement droit est gardée."""
    garde, pile = {0, len(pts) - 1}, [(0, len(pts) - 1)]
    while pile:
        a, b = pile.pop()
        if b - a < 2:
            continue
        pa, u = np.array(pts[a][:3], dtype=float), np.array(pts[b][:3], dtype=float) - np.array(pts[a][:3], dtype=float)
        u /= max(float(np.linalg.norm(u)), 1e-9)
        v = np.array([q[:3] for q in pts[a + 1:b]], dtype=float) - pa
        ecarts = np.linalg.norm(v - np.outer(v @ u, u), axis=1)
        ou = int(np.argmax(ecarts))
        pire, ou = float(ecarts[ou]), a + 1 + ou
        if pire > tol:
            garde.add(ou)
            pile += [(a, ou), (ou, b)]
    return [pts[k] for k in sorted(garde)]


def relever(releve: Path, osm: dict, tuiles: Path | None = None, complement: dict | None = None) -> list:
    station = json.loads((releve / "station.json").read_text(encoding="utf-8"))
    g = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    nx, nz, pas, x0, z0 = int(g["nx"]), int(g["nz"]), float(g["pas"]), float(g["x0"]), float(g["z0"])
    relief = np.fromfile(releve / "relief.f32", "<f4").reshape(nz, nx)
    lat_o, lon_o = float(station["origine"]["lat"]), float(station["origine"]["lon"])
    m_lon = M_PAR_DEGRE * math.cos(math.radians(lat_o))
    # (le relevé n'est pas forcément centré sur l'origine : élargi d'un côté, vallée de Chamonix jusqu'au Dolent)
    x_min, x_max = x0 + 2 * pas, x0 + (nx - 3) * pas
    z_min, z_max = z0 + 2 * pas, z0 + (nz - 3) * pas
    metre = ReliefAuMetre(tuiles, x0, z0, int(round((nz - 1) * pas)) + 1, int(round((nx - 1) * pas)) + 1) if tuiles else None

    def local(la, lo):
        return (lo - lon_o) * m_lon, (lat_o - la) * M_PAR_DEGRE

    def hauteur(x, z):
        fx, fz = min(max((x - x0) / pas, 0.0), nx - 1.001), min(max((z - z0) / pas, 0.0), nz - 1.001)
        i, j = int(fz), int(fx)
        v, u = fz - i, fx - j
        return float(relief[i, j] * (1 - u) * (1 - v) + relief[i, j + 1] * u * (1 - v) + relief[i + 1, j] * (1 - u) * v + relief[i + 1, j + 1] * u * v)

    def sol_affiche(x, z):
        """Le sol que le jeu affiche : mailles de 25 m coupées en deux triangles (relief_builder.gd, _tri_sur)."""
        fx, fz = min(max((x - x0) / pas, 0.0), nx - 1.001), min(max((z - z0) / pas, 0.0), nz - 1.001)
        i, j = int(fz), int(fx)
        v, u = fz - i, fx - j
        a_, b_, c_, d_ = float(relief[i, j]), float(relief[i, j + 1]), float(relief[i + 1, j]), float(relief[i + 1, j + 1])
        return a_ + (b_ - a_) * u + (c_ - a_) * v if u + v <= 1.0 else d_ + (c_ - d_) * (1.0 - u) + (b_ - d_) * (1.0 - v)

    voies, arrets_carte = {}, []
    for e in osm.get("elements", []):
        t = e.get("tags", {})
        if e.get("type") == "way" and t.get("railway") in VOIES and "geometry" in e:
            voies[e["id"]] = e
        elif e.get("type") == "node" and (t.get("railway") in ("station", "halt", "tram_stop", "stop")
                                          or t.get("public_transport") == "stop_position") and t.get("name"):
            # (rang : 0 gare de la carte, 1 position d'arrêt d'une ligne — la gare donne son nom quand les deux y sont)
            arrets_carte.append((local(e["lat"], e["lon"]), texte(t["name"], 60), 0 if t.get("railway") in ("station", "halt") else 1))
    for e in osm.get("elements", []):
        t = e.get("tags", {})
        if e.get("type") == "way" and (t.get("railway") == "platform" or t.get("public_transport") == "platform") and t.get("name") \
                and e.get("geometry"):
            g = [local(q["lat"], q["lon"]) for q in e["geometry"]]
            arrets_carte.append(((sum(q[0] for q in g) / len(g), sum(q[1] for q in g) / len(g)), texte(t["name"], 60), 2))
    lignes = []
    for rel in sorted((e for e in osm.get("elements", []) if e.get("type") == "relation"), key=lambda e: e["id"]):
        membres = [voies[m["ref"]] for m in rel.get("members", []) if m.get("type") == "way" and m.get("ref") in voies
                   and "platform" not in m.get("role", "")]
        membres = [v for v in membres if v["tags"].get("service") not in ("yard", "siding", "spur", "crossover")]
        if not membres:
            continue
        morceaux, cran, ecart = [], {}, {}
        for v in membres:
            tv = v["tags"]
            ouvrage = 1 if tv.get("tunnel") not in (None, "no") or tv.get("covered") == "yes" else \
                3 if tv.get("bridge") == "viaduct" or tv.get("bridge:structure") == "arch" else 2 if tv.get("bridge") not in (None, "no") else 0
            morceaux.append([[*local(q["lat"], q["lon"]), ouvrage] for q in v["geometry"]])
            l = sum(math.dist(morceaux[-1][k][:2], morceaux[-1][k + 1][:2]) for k in range(len(morceaux[-1]) - 1))
            r = v["tags"].get("rack", "no")
            cran[r] = cran.get(r, 0.0) + l
            ecart[v["tags"].get("gauge", "")] = ecart.get(v["tags"].get("gauge", ""), 0.0) + l
        suite = chaine(morceaux)
        # coupée au relief relevé : la plus longue partie d'un seul tenant à l'intérieur
        dedans, parts, cour = [x_min < q[0] < x_max and z_min < q[1] < z_max for q in suite], [], []
        for q, ok in zip(suite, dedans):
            if ok:
                cour.append(q)
            elif cour:
                parts.append(cour)
                cour = []
        if cour:
            parts.append(cour)
        if not parts:
            continue
        suite = max(parts, key=len)
        longueur = sum(math.dist(suite[k][:2], suite[k + 1][:2]) for k in range(len(suite) - 1))
        if longueur < LONGUEUR_MINI:
            continue
        ids = {v["id"] for v in membres}
        avec_cran = sum(l for r, l in cran.items() if r != "no")
        genre_cran = max((r for r in cran if r != "no"), key=lambda r: cran[r], default="") if avec_cran > 0.3 * sum(cran.values()) else ""
        lignes.append({"rel": rel["id"], "nom": texte(rel.get("tags", {}).get("name") or rel.get("tags", {}).get("ref") or "Train"),
                       "ids": ids, "suite": suite, "longueur": longueur, "cremaillere": "oui" if genre_cran == "yes" else genre_cran,
                       "ecartement": int(float(max(ecart, key=ecart.get) or 0)) if re.fullmatch(r"\d+", max(ecart, key=ecart.get) or "") else 0})
    # une seule ligne par voie : la plus longue d'abord, les autres si elles apportent au moins 40 % de voie nouvelle
    # (jugé sur le tracé, pas sur les voies : deux dessertes prennent souvent chacune une voie d'une double voie)
    gardees, deja = [], np.empty((0, 2))
    for l in sorted(lignes, key=lambda l: -l["longueur"]):
        pts = np.array([q[:2] for q in l["suite"]], dtype=float)
        if len(deja):
            pres = [float(np.min(np.hypot(deja[:, 0] - q[0], deja[:, 1] - q[1]))) < 30.0 for q in pts[::max(1, len(pts) // 200)]]
            if np.mean(pres) > 0.6:
                continue
        # (points resserrés à 20 m pour que la comparaison suivante ne dépende pas du découpage de la carte)
        dense = [pts[0]]
        for q in pts[1:]:
            n = max(1, int(math.dist(dense[-1], q) / 20.0))
            dense += [dense[-1] + (q - dense[-1]) * k / n for k in range(1, n + 1)]
        deja = np.vstack([deja, np.array(dense)])
        gardees.append(l)
    # rebroussement (complément : « rebroussement »: nom de l'arrêt) : la ligne y est coupée en deux, chacune finissant
    # à cet arrêt sur sa propre voie — un train y repart en sens inverse, comme à un terminus. Les deux voies sont
    # arrêtées là où elles sont encore à ENTRAXE_GARE l'une de l'autre (au-delà, la carte les confond en une pointe).
    parties = []
    for l in gardees:
        cle0 = ("crem_" if l["cremaillere"] else "train_") + cle_de(l["nom"])
        regle0 = (complement or {}).get(cle0) if isinstance((complement or {}).get(cle0), dict) else {}
        coupe = couper_au_rebroussement(l["suite"], [p_ for p_, nom, _ in arrets_carte if nom == regle0.get("rebroussement")]) \
            if regle0.get("rebroussement") else None
        if regle0.get("rebroussement") and coupe is None:
            raise SystemExit("complément, ligne « %s » : pas de rebroussement à l'arrêt « %s »" % (cle0, regle0["rebroussement"]))
        if coupe is None:
            parties.append(l)
        else:
            a_, b_ = coupe
            grande, petite = (a_, b_) if len(a_) >= len(b_) else (b_, a_)
            parties.append(dict(l, suite=grande, partie=True))
            parties.append(dict(l, suite=petite, partie=True, cle=cle0 + "_2", regle=cle0))
    trains, cles = [], set()
    for l in parties:
        suite = l["suite"]
        # points resserrés (2 m sur le relief au mètre, 10 m sinon), pour porter altitude et ouvrages
        maille = 2.0 if metre else 10.0
        fin = [suite[0]]
        for q in suite[1:]:
            p = fin[-1]
            n = max(1, int(math.ceil(math.dist(p[:2], q[:2]) / maille)))
            fin += [[p[0] + (q[0] - p[0]) * k / n, p[1] + (q[1] - p[1]) * k / n, p[2] if p[2] == q[2] or k < n and q[2] == 0 else q[2] if k == n else 0]
                    for k in range(1, n + 1)]
        if hauteur(*fin[0][:2]) > hauteur(*fin[-1][:2]):
            fin = fin[::-1]
        # … puis à pas égal le long de la voie : une moyenne glissante sur des points inégalement serrés fait
        # une marche à chaque sommet du tracé
        xz = np.array([q[:2] for q in fin], dtype=float)
        d = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(xz, axis=0).T))])
        du = np.linspace(0.0, d[-1], int(math.ceil(d[-1] / maille)) + 1)
        k0 = np.clip(np.searchsorted(d, du, side="right") - 1, 0, len(fin) - 2)
        fin = [[float(np.interp(v, d, xz[:, 0])), float(np.interp(v, d, xz[:, 1])),
                fin[k][2] if fin[k][2] == fin[k + 1][2] else fin[k + 1][2] if v >= d[k + 1] else 0] for v, k in zip(du, k0)]
        xz = np.array([q[:2] for q in fin], dtype=float)
        d = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(xz, axis=0).T))])
        y = np.array([hauteur(q[0], q[1]) for q in fin])
        precis = np.zeros(len(fin), bool)
        if metre:
            # profil en travers : la médiane de 7 points espacés de 1 m, perpendiculaires à la voie
            sens = np.gradient(xz, axis=0)
            sens /= np.maximum(np.hypot(sens[:, 0], sens[:, 1]), 1e-9)[:, None]
            for k in range(len(fin)):
                h = [metre.hauteur(xz[k, 0] - sens[k, 1] * t, xz[k, 1] + sens[k, 0] * t) for t in range(-3, 4)]
                h = [v for v in h if v == v]
                if len(h) >= 4:
                    y[k], precis[k] = float(np.median(h)), True
        marque = np.array([int(q[2]) for q in fin])
        ouvrages, k = {1: [], 2: [], 3: []}, 0
        while k < len(fin):
            if marque[k]:
                a, m = k, marque[k]
                while k + 1 < len(fin) and marque[k + 1] == m:
                    k += 1
                ouvrages[m].append([round(float(d[max(a - 1, 0)]), 1), round(float(d[min(k + 1, len(fin) - 1)]), 1)])
            k += 1
        tunnels, ponts, viaducs = ouvrages[1], sorted(ouvrages[2] + ouvrages[3]), ouvrages[3]
        # en tunnel et sur un pont, le relief ne donne pas la voie : pente droite d'un bout à l'autre. Au mètre, les
        # abords sont faussés aussi (tête de tunnel, culée, ravin) : la droite part de GARDE plus loin, à l'altitude
        # que prolonge la voie mesurée sur les 40 m d'avant. Deux ouvrages qui se suivent de près n'en font qu'un.
        garde = 15.0 if metre else 0.0
        portees = []
        for d0, d1 in sorted(tunnels + ponts):
            if portees and d0 - portees[-1][1] < 2 * garde + 30.0:
                portees[-1][1] = max(portees[-1][1], d1)
            else:
                portees.append([d0, d1])
        libre = np.ones(len(fin), bool)
        for d0, d1 in portees:
            libre &= (d < d0 - garde) | (d > d1 + garde)

        def appui(ou: float, cote: int) -> tuple:
            k = min(int(np.searchsorted(d, ou)), len(d) - 1)
            pres = libre & bon & precis & ((d >= ou - 40.0) & (d <= ou) if cote < 0 else (d >= ou) & (d <= ou + 40.0))
            if garde and pres.sum() >= 8:
                pente, niveau = np.polyfit(d[pres] - ou, y[pres], 1)
                return float(niveau), float(pente)
            return float(y[k]), None

        # une voie n'a pas de marche : médiane glissante de 30 m là où le relief est au mètre (un rocher, un quai,
        # un écart du tracé n'y pèsent pas), droites des ouvrages, puis moyenne glissante en deux passes — 40 m au
        # mètre, 300 m sur le relief à 25 m. Ce qui s'écarte de plus de 1,5 m de la voie ainsi lissée n'est pas la
        # plateforme (galerie, passage supérieur, bâtiment de gare) : écarté, et le lissage repris.
        brut, bon, mesure = y.copy(), np.ones(len(fin), bool), precis.copy()
        for _ in range(5):
            y = np.interp(d, d[bon], brut[bon])
            precis = mesure.copy()
            if precis.any():
                y = np.where(precis, glissant(d, y, np.full(len(d), 15.0), np.median), y)
            for d0, d1 in portees:
                da, db = max(d0 - garde, 0.0), min(d1 + garde, float(d[-1]))
                # (un ouvrage au bout de la ligne — gare couverte, tunnel coupé par le bord du relevé — n'a d'appui
                # mesuré que d'un côté : la voie y est tenue de niveau s'il est court, dans la pente mesurée sinon)
                (ya, pa), (yb, pb) = appui(da, -1), appui(db, +1)
                if d0 - garde <= 0.0 < d[-1] - db and pb is not None:
                    ya = yb - (pb * (db - da) if db - da > 200.0 else 0.0)
                elif d1 + garde >= d[-1] and da > 0.0 and pa is not None:
                    yb = ya + (pa * (db - da) if db - da > 200.0 else 0.0)
                dans = (d >= da) & (d <= db)
                y[dans] = np.interp(d[dans], [da, db], [ya, yb])
                precis[dans] = precis[dans].any()
            demi = np.where(precis, 20.0, 150.0)
            for _ in range(2):
                y = glissant(d, y, demi, np.mean)
            rejet = bon & libre & mesure & (np.abs(brut - y) > 1.5)
            if not rejet.any() or (bon & ~rejet).sum() < 2:
                break
            bon &= ~rejet
        if y[0] > y[-1]:
            # (le relief à 25 m s'était trompé de bout le plus bas : la voie mesurée décide)
            fin, y, precis, d = fin[::-1], y[::-1], precis[::-1], d[-1] - d[::-1]
            tunnels, ponts, viaducs = ([[round(float(d[-1]) - b, 1), round(float(d[-1]) - a, 1)] for a, b in o[::-1]] for o in (tunnels, ponts, viaducs))
        pts = [[fin[k][0], fin[k][1], float(y[k]), float(d[k])] for k in range(len(fin))]
        # arrêts : gares d'abord, puis la plus proche de la voie ; un seul arrêt à moins de 200 m, un seul d'un même nom
        # à moins de 500 m (deux positions d'arrêt d'une gare, une par sens)
        candidats = []
        for (ax, az), nom, rang in arrets_carte:
            k = int(np.argmin([(q[0] - ax) ** 2 + (q[1] - az) ** 2 for q in pts]))
            ecart = math.dist(pts[k][:2], (ax, az))
            if ecart < 60.0:
                candidats.append((rang, ecart, nom, pts[k][3]))
        arrets = []
        for _, _, nom, ou in sorted(candidats, key=lambda c: (c[0], c[1])):
            if all(abs(a["d"] - ou) > 200.0 and (a["nom"] != nom or abs(a["d"] - ou) > 500.0) for a in arrets):
                arrets.append({"nom": nom, "d": round(ou, 1)})
        arrets.sort(key=lambda a: a["d"])
        cle = l.get("cle") or ("crem_" if l["cremaillere"] else "train_") + cle_de(l["nom"])
        while cle in cles:
            cle += "_2"
        cles.add(cle)
        # (seconde partie d'une ligne coupée : ses propres réglages s'il y en a, sinon ceux de la ligne)
        regle = (complement or {}).get(cle) if isinstance((complement or {}).get(cle), dict) else \
            (complement or {}).get(l.get("regle")) if isinstance((complement or {}).get(l.get("regle")), dict) else {}
        if l.get("partie"):
            regle = {k_: v_ for k_, v_ in regle.items() if k_ != "rebroussement"}
        imposees = regle.get("altitudes") if isinstance(regle.get("altitudes"), dict) else {}
        noeuds = [(a["d"], float(imposees[a["nom"]])) for a in arrets if a["nom"] in imposees]
        absents = sorted((set(imposees) | set(regle.get("arrets_non_desservis", []))) - {a["nom"] for a in arrets})
        if absents:
            raise SystemExit("complément, ligne « %s » : arrêt absent du relevé : %s" % (cle, absents))
        hors = [a["nom"] for a in arrets if a["nom"] in imposees and not any(d0 <= a["d"] <= d1 for d0, d1 in tunnels)]
        if hors:
            print("  %s : altitude imposée ignorée hors tunnel (le relief décide) : %s" % (cle, hors), file=sys.stderr)
        estime_profil = []
        if len(noeuds) > len(hors):
            try:
                y = imposer_altitudes(d, y, tunnels, noeuds)
            except ValueError as e:
                raise SystemExit("%s : %s" % (cle, e))
            for k in range(len(pts)):
                pts[k][2] = float(y[k])
            estime_profil = ["profil du tunnel entre les arrêts d'altitude publiée (droites raccordées)"]
        # profil raccordé (complément : « rayon_vertical » m, « pente_maxi » m/m) : au-dessus du sol que le jeu affiche
        # (mailles du relief à 25 m, sous le tracé tel que le jeu le lisse), hors ouvrages, 0,3 m de garde
        if isinstance(regle.get("rayon_vertical"), (int, float)) and regle["rayon_vertical"] > 0:
            pas_d = float(d[1] - d[0])
            wv = max(int(round(JEU_LISSE_VIRAGE / pas_d)), 1)
            xj = lissage_du_jeu(np.array([q[0] for q in pts]), wv, False)
            zj = lissage_du_jeu(np.array([q[1] for q in pts]), wv, False)
            dehors = np.ones(len(pts), bool)
            for d0, d1 in tunnels + ponts + viaducs:
                dehors &= (d < d0 + pas_d) | (d > d1 - pas_d)      # (le jeu ne lève pas la voie dans un ouvrage ; ses bords comptent)
            bas = np.where(dehors, np.array([sol_affiche(xj[k], zj[k]) for k in range(len(pts))]) + 0.12 - JEU_H_RAIL + 0.3, -np.inf)
            fixes = np.zeros(len(pts), bool)
            if estime_profil:
                for d0, d1 in tunnels:
                    if any(d0 <= s_ <= d1 for s_, _ in noeuds):
                        fixes |= (d >= d0) & (d <= d1)
            try:
                neuf = raccorder_profil(d, y, bas, float(regle["rayon_vertical"]), float(regle.get("pente_maxi", PENTE_MAXI)),
                                        JEU_RACCORD_CREM if l["cremaillere"] else JEU_RACCORD_ADH, fixes)
            except ValueError as e:
                raise SystemExit("%s : %s" % (cle, e))
            print("  %s : profil raccordé au rayon de %.0f m, écart au profil mesuré %.2f m en moyenne, %.1f m au plus" % (
                cle, regle["rayon_vertical"], float(np.mean(np.abs(neuf - y))), float(np.max(np.abs(neuf - y)))), file=sys.stderr)
            y = neuf
            for k in range(len(pts)):
                pts[k][2] = float(y[k])
            estime_profil = estime_profil + ["profil en long raccordé (rayon vertical mini, voie au-dessus du sol à 25 m)"]
        cavernes = regle.get("cavernes") if isinstance(regle.get("cavernes"), dict) else {}
        if set(cavernes) - {a["nom"] for a in arrets}:
            raise SystemExit("complément, ligne « %s » : caverne d'un arrêt absent du relevé : %s" % (cle, sorted(set(cavernes) - {a["nom"] for a in arrets})))
        for a in arrets:
            if a["nom"] in regle.get("arrets_non_desservis", []):
                a["desservi"] = False
            if isinstance(cavernes.get(a["nom"]), dict):
                a["caverne"] = cavernes[a["nom"]]
        # (un profil imposé porte des raccords : simplifié plus fin, ils restent des courbes)
        gardes = simplifier(pts, 0.05 if "rayon_vertical" in regle else 0.1 if estime_profil else 0.3 if metre else 1.0)
        pente = np.abs(np.diff(y)) / np.maximum(np.diff(d), 1e-6)
        trains.append({"cle": cle, "nom": "%s – %s" % (arrets[0]["nom"], arrets[-1]["nom"]) if l.get("partie") and len(arrets) >= 2 else nom_affiche(l["nom"]), "cremaillere": l["cremaillere"], "ecartement": l["ecartement"],
                       "longueur": round(float(d[-1]), 1), "denivelee": round(float(y[-1] - y[0]), 1),
                       "pente_maxi_pct": round(100.0 * float(np.percentile(pente, 99)), 1),
                       "trace": [[round(q[0], 2), round(q[1], 2), round(q[2], 2)] for q in gardes],
                       "arrets": arrets, "tunnels": tunnels, "ponts": ponts, "viaducs": viaducs, "source": "OpenStreetMap, relation %d" % l["rel"],
                       "au_metre_pct": round(100.0 * float(precis.mean()), 1),
                       "estime": (["altitude de la voie (relief à 25 m lissé)"] if precis.mean() < 0.9 else []) + estime_profil + ["rames", "horaire", "vitesse"]})
    return trains


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("releve")
    p.add_argument("--osm", default="", help="réponse Overpass déjà enregistrée (JSON)")
    p.add_argument("--garder-osm", default="", help="enregistre la réponse du service dans ce fichier")
    p.add_argument("--relief-hd", default="", metavar="DOSSIER", help="dossier d'un pack haute définition : voie relevée au mètre")
    p.add_argument("--complement", default="", metavar="FICHIER", help="complément de la station : altitudes d'arrêts en tunnel, arrêts non desservis")
    a = p.parse_args()
    releve = Path(a.releve)
    complement = json.loads(Path(a.complement).read_text(encoding="utf-8")).get("trains", {}) if a.complement else None
    osm = None
    if a.osm:
        osm = json.loads(Path(a.osm).read_bytes())
    else:
        station = json.loads((releve / "station.json").read_text(encoding="utf-8"))
        g = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
        lat_o, lon_o = float(station["origine"]["lat"]), float(station["origine"]["lon"])
        dz = (int(g["nz"]) - 1) * float(g["pas"]) / 2 / M_PAR_DEGRE
        dx = (int(g["nx"]) - 1) * float(g["pas"]) / 2 / (M_PAR_DEGRE * math.cos(math.radians(lat_o)))
        boite = "%f,%f,%f,%f" % (lat_o - dz, lon_o - dx, lat_o + dz, lon_o + dx)
        # (arrêts nommés des relations en plus des gares : le TMB à Saint-Gervais-les-Bains n'est qu'une position
        # d'arrêt de sa ligne, sans gare sur la carte)
        demande = ('[out:json][timeout:120];relation["route"~"^(train|railway|tram|light_rail)$"](%s)->.r;.r out body;'
                   'way(r.r)["railway"];out tags geom;node(r.r)["name"]["public_transport"="stop_position"];out body;'
                   'node["railway"~"^(station|halt|tram_stop)$"](%s);out body;') % (boite, boite)
        for essai in range(6):
            try:
                osm = json.loads(chercher(OVERPASS[essai % len(OVERPASS)], urllib.parse.urlencode({"data": demande}).encode()))
                break
            except (OSError, ValueError) as e:
                print("trains : essai %d manqué (%s)" % (essai + 1, e), file=sys.stderr)
                time.sleep(10 + 10 * essai)
    if not isinstance(osm, dict):
        raise SystemExit("trains : aucun service n'a répondu")
    if a.garder_osm:
        Path(a.garder_osm).write_text(json.dumps(osm), encoding="utf-8")
    tuiles = Path(a.relief_hd) / "mnt" if a.relief_hd else None
    if tuiles and not tuiles.is_dir():
        raise SystemExit("--relief-hd : pas de tuiles de relief au mètre dans %s" % tuiles)
    trains = relever(releve, osm, tuiles, complement)
    sortie = releve / "moteur" / "trains.json"
    sortie.parent.mkdir(parents=True, exist_ok=True)
    if trains:
        sortie.write_text(json.dumps({"trains": trains}, ensure_ascii=False), encoding="utf-8")
    else:
        sortie.unlink(missing_ok=True)
    for t in trains:
        print("  %-36s %-6s %6.0f m  %+5.0f m  pente %4.1f %%  %d arrêts  %d tunnels  %d ponts  %d points  au mètre %3.0f %%" % (
            t["cle"], t["cremaillere"] or "-", t["longueur"], t["denivelee"], t["pente_maxi_pct"], len(t["arrets"]),
            len(t["tunnels"]), len(t["ponts"]), len(t["trace"]), t["au_metre_pct"]))
    print(json.dumps({"trains": len(trains)}))


if __name__ == "__main__":
    main()
