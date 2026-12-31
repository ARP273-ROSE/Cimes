#!/usr/bin/env python3
"""Pylônes, hauteurs et voie d'une station entière, lus dans les nuages de points ouverts (LiDAR HD de l'IGN en France,
swissSURFACE3D de swisstopo en Suisse), et complément PROPOSÉ avec source, incertitude et confiance.

    releve_pylones_laser.py lire      RELEVE [--lignes a,b] [--cache DOSSIER] [--fiches fiches.json] [--sortie x.json]
                                      [--complement c.json] [--figure DOSSIER] [--seuil 0.6] [--maxi-mo 400]
    releve_pylones_laser.py ceder     PROPOSITION JOURNAL      (journal de banc_audit_pylones --strict ou de banc_batteries sur le paquet d'essai)
    releve_pylones_laser.py appliquer PROPOSITION COMPLEMENT --sortie NOUVEAU [--lignes a,b]

`lire` : télésièges et télécabines seulement (téléski, téléphérique, 3S, funitel : non). RELEVE est une COPIE déjà passée par
completer_station.py : les abscisses proposées sont celles de l'axe complété. Par ligne : axe et voie réels, têtes de
pylônes, hauteur sol → câble aux galets, flèche de chaque portée (elle dit s'il manque un pylône, et donne la tension
du câble si assez de portées s'accordent). Une ligne sous le seuil de confiance n'a AUCUNE valeur proposée : elle est
dans « listees », avec sa raison. Une ligne dont le complément fixe déjà les pylônes demande SEUIL_NET.
Hors de France et de Suisse (Italie) : aucun nuage ; seulement `pylones_bas`, hauteurs calculées au plus bas.
Le nuage de chaque ligne (quelques Mo, points à moins de DEMI m de l'axe) est gardé dans le cache, sous target/ : une
lecture interrompue reprend à la ligne suivante, et chaque morceau à l'octet où il s'est arrêté. Rien n'en va au dépôt.
Masse des véhicules : ESTIMÉE par type. `appliquer` écrit dans le texte du complément, sans toucher au reste.
Dépendances : celles de pylones_image.py ; aucune n'est chargée avant l'usage.
"""
import argparse
import datetime
import json
import math
import re
import sys
import unicodedata
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
RACINE = Path(__file__).resolve().parents[1]

FAMILLES = ("telesiege_fixe", "telesiege_debrayable", "telecabine")
DEMI = 12.0                 # (m) demi-largeur du nuage gardé
SEUIL, SEUIL_NET = 0.6, 0.8
GROUPE = 20.0               # (m)
CHARGE_MAX = 1.5            # (° par galet) au-delà, un pylône de bout rend sa hauteur au calcul (audit : défaut à 2,1)
ECART = 7.0                 # (m) entre deux têtes : les trois appuis d'une crête sont parfois à 7,5 m les uns des autres
HAUSSE_MAX, ACCORD_MAX, ANGLE_MAX = 5.0, 3.0, 15.6        # (m, m, °) corrections pour le relief du jeu ; douze galets de 1,3°
INC_D, INC_H, INC_VOIE = 0.5, 0.5, 0.2          # (m) incertitudes, contrôlées sur 82 pylônes du Sancy relevés à la main (95 % à 0,4 m près en hauteur, 0,6 m en place)
# (classes du sol, de la végétation, des bâtiments, de l'eau, des ponts, des points faux ou virtuels : ni câble ni pylône)
HORS = (2, 3, 4, 5, 6, 7, 9, 17, 18, 65, 66, 67)
# masse d'un véhicule vide, pince comprise (kg) — ESTIMÉ ; absent : valeur de la famille dans le moteur
MASSES = {("telesiege_fixe", 2): 90, ("telesiege_fixe", 3): 130, ("telesiege_fixe", 4): 170, ("telesiege_debrayable", 4): 400}
RETRAIT = {"telesiege_fixe": 9.5, "telesiege_debrayable": 14.0, "telecabine": 14.0}     # (m) en deçà : charpente de la gare
G = 9.81
DEBORD = 0.08               # (m) du câble au bout de la tête : demi-train de galets et flasque ; calé sur les lignes à voie mesurée des deux façons


def _np():
    import numpy
    return numpy


# --- lecture d'une ligne ---------------------------------------------------------------------------------------------
def redresser(p, axe):
    """écarts comptés depuis la droite des deux gares : les nœuds de la carte zigzaguent de 1 à 3 m, la ligne non. Une
    vraie ligne à virage (nœuds à plus de 8 m) garde le tracé de la carte"""
    np = _np()
    if np.abs(axe.noeuds[:, 1]).max() <= 8.0:
        p = p.copy()
        p[:, 1] += axe.ecart(p[:, 0])
    return p


def dur(p, h):
    """points qui peuvent être câble, véhicule ou pylône"""
    np = _np()
    return ~np.isin(p[:, 3], HORS) & (h > 2.5) & (h < 60)


def axe_et_voie(p, h, longueur, type_=4.6, demi_axe=8.0):
    """(écart à l'aval, à l'amont, voie) : deux brins parallèles qui portent le plus de points durs"""
    np = _np()
    o = dur(p, h) & (h > 4) & (p[:, 0] > 15) & (p[:, 0] < longueur - 15)
    if o.sum() < 60:
        return None
    pas, n, bord = 0.25, int(longueur // 2) + 1, demi_axe + 5.0
    nt = int(2 * bord / pas)
    g = np.zeros((n, nt), "f4")
    g[(p[o, 0] // 2).astype(int), np.clip(((p[o, 1] + bord) / pas).astype(int), 0, nt - 1)] = 1.0
    g = np.maximum(g, np.maximum(np.roll(g, 1, 1), np.roll(g, -1, 1)))
    u, i = (np.arange(n) + 0.5) / n, np.arange(n)

    def note(c0, c1, w):
        c = c0 + (c1 - c0) * u
        lire = lambda d: g[i, np.clip(((c + d + bord) / pas).astype(int), 0, nt - 1)]
        a, b = lire(-w / 2).mean(), lire(w / 2).mean()
        return float(a + b + min(a, b) + 0.3 * lire(0.0).mean() - 0.004 * (abs(c0) + abs(c1)))

    e = np.arange(-demi_axe, demi_axe + .01, 0.5)
    _, a, z, w = max((note(c0, c1, w), c0, c1, w) for c0 in e for c1 in e for w in np.arange(type_ - 1.0, type_ + 1.01, 0.5))
    v = np.arange(-0.5, 0.51, 0.25)
    _, a, z, w = max((note(a + i0, z + i1, w + i2), a + i0, z + i1, w + i2) for i0 in v for i1 in v for i2 in v)
    return float(a), float(z), float(w)


def _plein(p, t, m, d, w, demi):
    """part de la largeur entre les deux brins que les points occupent, à `demi` m de d"""
    np = _np()
    m = m & (np.abs(p[:, 0] - d) < demi) & (np.abs(t) < w / 2)
    n = int(round(w / 0.4))
    return len(np.unique(np.clip(((t[m] / w + 0.5) * n).astype(int), 0, n - 1))) / n


def _galets(p, h, t, ok, d, h0, w):
    """(altitude, abscisse) des trains de galets, au bout des bras ; None sans les deux côtés"""
    np = _np()
    k = ok & (np.abs(p[:, 0] - d) < 2.5) & (np.abs(h - h0) < 1.3) & (np.abs(np.abs(t) - w / 2) < 0.75)
    g, r = k & (t < 0), k & (t > 0)
    if g.sum() < 6 or r.sum() < 6:
        return None
    return float(np.median(p[g, 2]) + np.median(p[r, 2])) / 2, float(np.median(p[k, 0]))


def brins_vus(p, t, ok, ds, longueur):
    """[(abscisse, côté, écart)] du milieu de chaque véhicule ou bout de câble, loin des pylônes : pendu sous son câble, un
    siège est centré dessus — les galets, eux, ont leur passerelle d'un seul côté"""
    np = _np()
    loin = ok & (p[:, 0] > 25) & (p[:, 0] < longueur - 25)
    for d in ds:
        loin &= np.abs(p[:, 0] - d) > 5
    out = []
    for c in (-1, 1):
        m = loin & (c * t > 0.3) & (c * t < 5.5)
        o = np.argsort(p[m, 0])
        x, y = p[m, 0][o], t[m][o]
        for i in np.split(np.arange(len(x)), np.where(np.diff(x) > 1.5)[0] + 1):
            if len(i) < 4:
                continue
            a, b = np.percentile(y[i], (4, 96))
            if b - a < 3.6:
                out.append((float(x[i].mean()), c, float(a + b) / 2))
    return out


def recaler(brins, longueur, w0):
    """(correction de l'axe à l'aval, à l'amont, voie, nombre, dispersion) : deux droites parallèles, sans les points égarés"""
    np = _np()
    if min(sum(b[1] == c for b in brins) for c in (-1, 1)) < 3:
        return None
    x, c, y = (np.array(q, float) for q in zip(*brins))
    A = np.c_[1 - x / longueur, x / longueur, c / 2]
    k, m = np.array([0.0, 0.0, w0]), np.abs(y - c * w0 / 2) < 1.5
    for _ in range(6):
        if m.sum() < 8 or len(set(c[m])) < 2:
            return None
        k = np.linalg.lstsq(A[m], y[m], rcond=None)[0]
        res = np.abs(y - A @ k)
        m = res < max(0.25, 2.5 * float(np.median(res[m])))
    n = int(min((c[m] > 0).sum(), (c[m] < 0).sum()))
    return float(k[0]), float(k[1]), float(k[2]), n, float(1.4826 * np.median(res[m]))


def recaler_tetes(p, h, t, ok, tr, longueur, w0, type_):
    """de même sans véhicule ni câble visibles : milieu et bouts des bras de pylône (DEBORD m au-delà du câble)"""
    np = _np()
    v = []
    for d, h0, _ in tr:
        m = ok & (np.abs(p[:, 0] - d) < 0.8) & (np.abs(h - h0) < 1.2) & (np.abs(t) < max(w0, type_) / 2 + 1.5)
        if m.sum() >= 25:
            a, b = np.percentile(t[m], (3, 97))
            if abs(b - a - 2 * DEBORD - type_) < 1.6:
                v.append((d, float(a + b) / 2, float(b - a) - 2 * DEBORD))
    if len(v) < 3:
        return None
    d, c, w = np.array(v).T
    k, m = (0.0, float(np.median(c))), np.ones(len(d), bool)
    for _ in range(4):
        if m.sum() > 2 and np.ptp(d[m]) > 0.4 * longueur:
            k = np.polyfit(d[m], c[m], 1)
        res = np.abs(c - np.polyval(k, d))
        m = res <= max(0.3, 2.5 * float(np.median(res)))
    return (float(np.polyval(k, 0.0)), float(np.polyval(k, longueur)), float(np.median(w[m])), int(m.sum()),
            float(1.4826 * np.median(np.abs(w[m] - np.median(w[m])))))


def voie_type(famille, places):
    """voie courante du type (m), d'après les reportages : départ de la recherche"""
    if famille == "telesiege_fixe":
        return 3.2 if places <= 2 else 4.0 if places == 3 else 4.6
    if famille == "telesiege_debrayable":
        return 4.8 if places <= 4 else 5.9 if places <= 6 else 7.0
    return 5.0 if places <= 6 else 6.2


def voie_usuelle(ligne):
    """voie (m) d'une ligne que le laser ne donne pas — ESTIMÉ : médiane des lignes du même type lues au Sancy, à Praz de Lys,
    au Lioran et à l'Oisans"""
    f, n, an = ligne["famille"], int(ligne.get("places") or 0), int(ligne.get("annee") or 0)
    if f == "telecabine":
        return 4.5 if 0 < an < 1995 else 5.9
    if f == "telesiege_fixe":
        return 3.2 if n <= 2 else 4.0 if n == 3 else 4.6
    return 4.8 if n <= 4 else 5.9 if n <= 6 else 7.0


def _voie_du_type(famille, places, an=0):
    """bornes plausibles de la voie (m), d'après les reportages ; télécabines d'avant 1995 : 4,3 à 4,7 m, lues sur cinq lignes"""
    if famille == "telecabine" and 0 < an < 1995:
        return 4.0, 7.6
    if famille == "telesiege_fixe":
        return (2.6, 4.0) if places <= 2 else (3.4, 5.2) if places == 3 else (3.9, 5.6)
    if famille == "telecabine":
        return 4.5, 7.6              # (4,6 à 4,8 m aux Bruyères et à Bijolin, câble et têtes d'accord)
    return (4.0, 6.6) if places <= 4 else (4.8, 7.6)


def lire_nuage(p, longueur, famille="telesiege_fixe", places=4, carte=()):
    """{"axe", "voie", "n_voie", "pylones": [{d, h, confiance, …}], "portees": […]} ; None sans câble visible"""
    np = _np()
    import pylones_image as P
    su, sz = P.sol_de(p)
    h = p[:, 2] - np.interp(p[:, 0], su, sz)
    ok, mini, type_ = dur(p, h), RETRAIT[famille], voie_type(famille, places)
    q, essais = p[ok], [(0.0, 0.0, type_)]
    a = axe_et_voie(p, h, longueur, type_)
    if a is None:
        return None
    essais.append(a)

    tous = (h > 2.5) & (h < 60) & ~np.isin(p[:, 3], (2, 7, 9, 17, 65, 66))
    q2 = p[tous].copy()
    q2[:, 3] = 1.0

    def trouver(c0, c1, w):
        t = p[:, 1] - (c0 + (c1 - c0) * p[:, 0] / longueur)
        tr = P.tetes(q, h[ok], t[ok], longueur, w, ECART)
        notes = sorted((x[2] for x in tr), reverse=True)[:12]
        seuil = max(8.0, 0.15 * float(np.median(notes))) if notes else 0.0
        return t, sorted(x for x in tr if x[2] >= seuil and mini <= x[0] <= longueur - mini)

    bilans = []
    for c0, c1, w in essais:                               # l'axe et la voie se recalent sur les véhicules et le câble
        n_voie, e_voie, par_tetes = 0, None, False
        for tour in range(4):
            t, tr = trouver(c0, c1, w)
            if tour == 3:
                break
            k = recaler(brins_vus(p, t, ok, [x[0] for x in tr if x[2] > 25], longueur), longueur, w)
            # (télésiège débrayable et télécabine : véhicules rentrés pour l'été, il ne reste que le câble, et parfois une ligne
            # de téléphone entre les brins ; les têtes tranchent dès qu'elles sont assez nombreuses et d'accord entre elles)
            q_t = recaler_tetes(p, h, t, ok, tr, longueur, w, type_)
            par_tetes = k is None or k[3] < 6 or (q_t is not None and q_t[3] >= 4 and q_t[4] < 0.25 and abs(k[2] - q_t[2]) > 0.5)
            if par_tetes:
                k = q_t
            if k is None or not 2.4 <= k[2] <= 8.2:
                break
            c0, c1, w, n_voie, e_voie = c0 + k[0], c1 + k[1], k[2], k[3], k[4]
        bilans.append((n_voie >= (3 if par_tetes else 6), sum(min(x[2], 100.0) for x in tr) / (1 + 0.1 * abs(w - type_)), c0, c1, w, n_voie, e_voie, par_tetes))
    _, _, c0, c1, w, n_voie, e_voie, par_tetes = max(bilans, key=lambda b: b[:2])
    t, tr = trouver(c0, c1, w)
    # têtes classées à tort en arbre ou en bâtiment : cherchées dans tous les points, là où rien de dur n'a répondu ; il y
    # faut les galets des deux côtés, une tête pleine en travers et mince dans le sens de la ligne
    for x in P.tetes(q2, h[tous], t[tous], longueur, w):
        d = x[0]
        if x[2] < 12 or not mini <= d <= longueur - mini or any(abs(d - y[0]) < 9 for y in tr) or not _galets(p, h, t, tous, d, x[1], w):
            continue
        b = tous & (np.abs(h - x[1]) < 1.2)
        if _plein(p, t, b, d, w, 0.8) >= 0.75 and max(_plein(p, t, b, d - 5, w, 0.8), _plein(p, t, b, d + 5, w, 0.8)) < 0.45:
            c = c0 + (c1 - c0) * d / longueur
            z = P._cable(p[ok], h[ok], d, c, w)
            typique = float(np.median([y[1] for y in tr])) if tr else 8.0
            # (le câble vu de part et d'autre passe à cette hauteur ; à défaut, une tête basse est un arbre)
            if x[1] > 0.55 * typique or (z is not None and abs(z - float(np.interp(d, su, sz)) - x[1]) < 1.8):
                tr.append((*x[:2], -x[2]))
    # pylônes de la carte sans tête lue : même épreuve, tout près de leur place, à la hauteur où la tête est la plus nette
    for d0 in carte:
        if any(abs(d0 - y[0]) < 12 for y in tr) or not mini <= d0 <= longueur - mini:
            continue
        pres = tous & (np.abs(p[:, 0] - d0) < 13) & (np.abs(t) < w / 2 + 1)
        a, b, k = p[pres], t[pres], h[pres]
        mieux = (0.0, 0.0, 0.0)
        for h0 in np.arange(3.5, 28.0, 0.5):
            b_ = np.abs(k - h0) < 0.8
            if b_.sum() < 10:
                continue
            for d in np.arange(d0 - 6, d0 + 6.1, 0.5):
                x = _plein(a, b, b_, d, w, 0.8)
                if x >= 0.75:
                    x -= 0.7 * max(_plein(a, b, b_, d - 4.5, w, 0.8), _plein(a, b, b_, d + 4.5, w, 0.8))
                    n = int((b_ & (np.abs(a[:, 0] - d) < 0.8)).sum())
                    mieux = max(mieux, (round(x, 1), n, (float(d), float(h0))))
        if mieux[0] >= 0.5 and mieux[1] >= 15:
            d, h0 = mieux[2]
            z = P._cable(p[ok], h[ok], d, c0 + (c1 - c0) * d / longueur, w)
            typique = float(np.median([y[1] for y in tr])) if tr else 8.0
            if h0 > 0.5 * typique or (z is not None and abs(z - float(np.interp(d, su, sz)) - h0) < 1.8):
                tr.append((d, h0, -float(mieux[1])))
    tr.sort()
    gal = [_galets(p, h, t, ok if n > 0 else tous, d, h0, w) for d, h0, n in tr]
    # tête à moitié classée en arbre ou en bâtiment : relue dans tous les points
    typique = float(np.median([y[1] for y in tr])) if tr else 8.0
    for i, ((d, h0, n), x) in enumerate(zip(tr, gal)):
        if n > 0 and (x is None or _plein(p, t, ok & (np.abs(h - h0) < 2.0), d, w, 1.0) < 0.6):
            x = _galets(p, h, t, tous, d, h0, w)
            if x and (h0 > 0.55 * typique or min(d, longueur - d) < 25):
                gal[i], tr[i] = x, (d, h0, -n)
    out = []
    for (d, h0, note), x in zip(tr, gal):
        zs = float(np.interp(d, su, sz))
        z = P._cable(p[ok], h[ok], d, c0 + (c1 - c0) * d / longueur, w)
        haut_c = None if z is None else z - zs
        conf, haut, dt = 0.5, haut_c, d
        if x:
            haut, dt, conf = x[0] - float(np.interp(x[1], su, sz)), x[1], 0.8
            if haut_c is not None:
                conf = 1.0 if abs(haut_c - haut) < 1.0 else 0.7
        elif haut is not None and abs(haut - h0) > 2.0:
            haut, conf = None, 0.3
        elif haut is None:
            conf = 0.3
        plein = _plein(p, t, (ok if note > 0 else tous) & (np.abs(h - h0) < 2.0), d, w, 1.0)
        # (portique, clôture ou câble en travers : la même matière déborde la voie des deux côtés)
        b = (ok if note > 0 else tous) & (np.abs(p[:, 0] - d) < 1.0) & (np.abs(h - h0) < 1.5)
        dedans, dehors = (b & (np.abs(t) < w / 2 + 0.6)).sum() / (w + 1.2), min((b & (c * t > w / 2 + 1.0) & (c * t < w / 2 + 3.0)).sum() for c in (-1, 1)) / 2.0
        if plein < 0.6 or (dehors > 0.4 * dedans and min(d, longueur - d) > 25) or (haut is not None and haut < (5.5 if famille != "telesiege_fixe" and min(d, longueur - d) < 25 else 3.4)):
            conf = min(conf, 0.3)
        elif note < 0:
            conf = min(conf, 0.7)
        out.append({"d": round(dt, 1), "h": None if haut is None else round(haut, 1), "z": None if haut is None else haut + zs,
                    "confiance": conf, "note": round(note), "plein": round(plein, 2)})
    out = _trier(out, longueur)
    r = {"axe": [round(c0, 2), round(c1, 2)], "voie": round(w, 2), "n_voie": n_voie, "voie_par": "têtes" if par_tetes else "véhicules et câble",
         "e_voie": None if e_voie is None else round(e_voie, 2), "pylones": out}
    r["portees"] = portees(p[ok], h[ok], t[ok], w, out, longueur)
    for x in out:
        x.pop("z")
    return r


def _trier(l, longueur):
    """deux têtes à moins de 6 m : la plus sûre ; une tête douteuse et sans hauteur n'est pas un pylône"""
    out = []
    for x in sorted((x for x in l if x["confiance"] > 0.3), key=lambda x: x["d"]):
        if out and x["d"] - out[-1]["d"] < ECART:
            if (x["confiance"], x["note"]) > (out[-1]["confiance"], out[-1]["note"]):
                out[-1] = x
            continue
        out.append(x)
    # (au pied d'un pylône, à moins de 12 m, une « tête » deux fois plus basse : passerelle, auvent, siège garé)
    return [x for x in out if not (x["h"] and any(y["h"] and y is not x and abs(y["d"] - x["d"]) < 12 and x["h"] < 0.5 * y["h"] for y in out))]


def arbitrer(pyl, attendus, longueur, carte=()):
    """plus de têtes que de pylônes attendus : celles que la carte n'a pas, au bord d'une gare ou peu sûres, sont de trop.
    Moins : un pylône de la carte que le nuage ne montre pas (arbres) est gardé à sa place, sans hauteur"""
    pyl, loin = list(pyl), lambda x: not carte or min(abs(x["d"] - d) for d in carte) > 10
    while attendus and len(pyl) > attendus:
        c = [x for x in pyl if loin(x) and (x["confiance"] < 0.8 or (min(x["d"], longueur - x["d"]) < 25 and (x["h"] or 0) < 6))]
        if not c:
            break
        pyl.remove(min(c, key=lambda x: (x["h"] or 0) if min(x["d"], longueur - x["d"]) < 25 else 10 + x["confiance"]))
    for d in carte:
        if 10 < d < longueur - 10 and (not attendus or len(pyl) < attendus) and all(abs(d - x["d"]) > 15 for x in pyl):
            pyl.append({"d": round(d, 1), "h": None, "confiance": 0.4, "note": 0, "carte": True})
    return sorted(pyl, key=lambda x: x["d"])


def portees(p, h, t, w, pyl, longueur):
    """flèche de chaque portée entre deux têtes de hauteur connue : [{de, a, n, inv_a, ecart, dessus, vehicules}]. inv_a = poids
    linéique / tension (1/m), ajusté sur le haut de chaque paquet de points (câble ou pince) ; `dessus` : de combien le câble
    passe AU-DESSUS de la corde (un pylône manque) ; `vehicules` : part des paquets hauts de plus d'un mètre"""
    np = _np()
    out, X = [], [x for x in pyl if x["z"] is not None]
    for a, b in zip(X, X[1:]):
        l = b["d"] - a["d"]
        if l < 45 or any(a["d"] < x["d"] < b["d"] for x in pyl):
            continue
        pts, hv = [], 0
        for s in (-1, 1):
            m = (p[:, 0] > a["d"] + 6) & (p[:, 0] < b["d"] - 6) & (np.abs(t - s * w / 2) < 1.2)
            if m.sum() < 3:
                continue
            o = np.argsort(p[m, 0])
            x, z = p[m, 0][o], p[m, 2][o]
            for i in np.split(np.arange(len(x)), np.where(np.diff(x) > 3)[0] + 1):
                if len(i) < 2:
                    continue
                k = i[z[i] > z[i].max() - 0.4]
                hv += z[i].max() - z[i].min() > 1.0
                pts.append((float(x[k].mean()) - a["d"], float(z[i].max())))
        if len(pts) < 4:
            out.append({"de": a["d"], "a": b["d"], "n": len(pts)})
            continue
        x, z = np.array(pts).T
        y, f = z - (a["z"] + (b["z"] - a["z"]) * x / l), x * (l - x) / 2 * math.sqrt(1 + ((b["z"] - a["z"]) / l) ** 2)
        m = np.ones(len(x), bool)
        for _ in range(4):
            c = float(-(y[m] @ f[m]) / (f[m] @ f[m]))
            res = y + c * f
            m2 = np.abs(res) < max(0.5, 2.0 * float(np.median(np.abs(res))))
            if m2.sum() < 4:
                break
            m = m2
        # (poids / tension : courbure d'une parabole libre, que la hauteur lue aux galets ne fausse pas)
        pente = math.sqrt(1 + ((b["z"] - a["z"]) / l) ** 2)
        if m.sum() >= 5 and np.ptp(x[m]) > 0.5 * l:
            for _ in range(3):
                k = np.polyfit(x[m], z[m], 2)
                e = np.abs(z - np.polyval(k, x))
                m2 = e < max(0.3, 2.0 * float(np.median(e[m])))
                if m2.sum() < 5:
                    break
                m = m2
            c = 2 * float(k[0]) / pente
        out.append({"de": a["d"], "a": b["d"], "n": int(m.sum()), "inv_a": c, "ecart": round(float(np.median(np.abs(y + c * f))), 2),
                    "dessus": round(float(np.percentile(y, 80)), 2), "vehicules": round(hv / len(pts), 2)})
    return out


def tension(r, ligne):
    """(tension d'un brin en N, nombre de portées, dispersion relative) d'après les flèches ; None si elles ne s'accordent pas"""
    np = _np()
    v = [(q["inv_a"], q["a"] - q["de"], q["vehicules"]) for q in r["portees"]
         if q.get("inv_a", 0) > 5e-5 and q["ecart"] < 0.35 and q["n"] >= 5 and q["a"] - q["de"] >= 70]
    m, e, dc = masse(ligne), float(ligne.get("espacement") or 0), float(ligne.get("diametre_cable") or 0)
    if len(v) < 3 or not m or e <= 0 or dc <= 0 or "espacement" in ligne.get("estime", []):
        return None
    c = np.array([x[0] for x in v])
    med = float(np.median(c))
    disp = float(np.median(np.abs(c - med)) / med)
    if disp > 0.2:
        return None
    lineique = 0.0039 * dc * dc * G + (m * G / e if np.median([x[2] for x in v]) > 0.3 else 0.0)
    n = lineique / med
    return (int(round(n, -3)), len(v), round(disp, 2)) if 40e3 <= n <= 600e3 else None


def masse(ligne):
    return MASSES.get((ligne["famille"], int(ligne.get("places") or 0)))


# --- fiche et confiance ------------------------------------------------------------------------------------------------
def _mots(s):
    s = unicodedata.normalize("NFD", str(s).lower())
    s = re.sub(r"[^a-z0-9]+", " ", "".join(c for c in s if unicodedata.category(c) != "Mn"))
    return {m for m in s.split() if m not in ("le", "la", "les", "de", "du", "des", "d", "l", "et")}


def fiche_de(ligne, fiches):
    """nombre de pylônes de la fiche publiée de la ligne : même famille, même nom, longueur à 12 % près ; None sinon"""
    nom, L = _mots(ligne.get("nom", "")), float(ligne["profil"][-1][0])
    if not nom:
        return None
    c = []
    for f in fiches.values():
        if f.get("famille") != ligne["famille"] or not f.get("pylones") or _mots(f.get("nom_court") or f.get("nom", "")) != nom:
            continue
        l = float(f.get("longueur_h") or f.get("longueur") or 0)
        an = not ligne.get("annee") or not f.get("annee") or abs(ligne["annee"] - f["annee"]) <= 1
        if an and l and abs(l - L) < 0.12 * L:
            c.append((abs(l - L), int(f["pylones"])))
    return min(c)[1] if c else None


def juger(r, ligne, dates, fiche):
    """(confiance de 0 à 1, [réserves])"""
    pyl, L = r["pylones"], float(ligne["profil"][-1][0])
    note, res = 1.0, []

    def moins(x, pourquoi):
        nonlocal note
        note -= x
        res.append(pourquoi)

    place = "position des pylônes" not in ligne.get("estime", [])
    carte = [float(x["d"]) for x in ligne.get("pylones", [])]
    an = int(ligne.get("annee") or 0)
    vol = [int(d[:4]) for d in dates if d[:4].isdigit()]
    if an and vol and min(vol) <= an:
        return 0.0, ["vol de %s, ligne de %d : l'appareil du nuage peut être le précédent" % (", ".join(dates), an)]
    if len(pyl) < 2:
        return 0.0, ["%d pylône lu" % len(pyl)]
    vus = [x for x in pyl if not x.get("carte")]
    bons = sum(x["h"] is not None and x["confiance"] >= 0.7 for x in vus) / max(1, len(vus))
    if bons < 0.9:
        moins(1.2 * (0.9 - bons), "%d %% des hauteurs sûres" % (100 * bons))
    neufs = [x["d"] for x in pyl if carte and place and min(abs(x["d"] - d) for d in carte) > 15]
    if fiche and fiche == len(pyl):
        if len(neufs) > max(1, len(pyl) // 5):
            moins(0.1, "%d pylônes loin de ceux de la carte" % len(neufs))
    elif fiche:
        moins(0.1 if abs(fiche - len(pyl)) == 1 else 0.45, "%d pylônes lus, %d à la fiche" % (len(pyl), fiche))
    elif carte and len(carte) != len(pyl):
        moins(0.1 if abs(len(carte) - len(pyl)) <= 2 else 0.2, "%d pylônes lus, %d sur la carte (pas de fiche)" % (len(pyl), len(carte)))
    if place and carte:
        seuls = [x["d"] for x in pyl if x.get("carte")] + [d for d in carte if min(abs(d - x["d"]) for x in pyl) > 15 and 15 < d < L - 15]
        if seuls:
            moins(1.0 * len(seuls) / len(pyl), "pylônes de la carte non retrouvés : " + ", ".join("%.0f" % d for d in seuls))
    trous = [q for q in r["portees"] if q.get("dessus", 0) > 1.2]
    if trous:
        moins(0.25 * len(trous), "câble au-dessus de la corde, pylône manquant ? " + ", ".join("%.0f–%.0f" % (q["de"], q["a"]) for q in trous))
    d = [0.0] + [x["d"] for x in pyl] + [L]
    grand = max(b - a for a, b in zip(d, d[1:]))
    if grand > 350:
        moins(0.2, "portée de %.0f m" % grand)
    lo, hi = _voie_du_type(ligne["famille"], int(ligne.get("places") or 0), an)
    if not lo <= r["voie"] <= hi:
        moins(0.3, "voie de %.1f m hors de %.1f–%.1f" % (r["voie"], lo, hi))
    if r["n_voie"] < (3 if r["voie_par"] == "têtes" else 6) or (r["e_voie"] or 9) > 0.45:
        moins(0.2, "voie peu sûre (%d mesures, dispersion %s)" % (r["n_voie"], r["e_voie"]))
    if max(abs(x) for x in r["axe"]) > 7.0:
        moins(0.2, "axe réel à %.1f / %.1f m de celui de la carte" % tuple(r["axe"]))
    return max(0.0, round(note, 2)), res


def accorder_groupes(pyl, ligne, sol):
    """pylônes à moins de GROUPE m les uns des autres (crête, bord de gare) : ils se partagent l'angle du câble, donc seules
    leurs têtes RELATIVES comptent. Le relief du jeu (maille de 25 m) penche autrement que le terrain : chaque hauteur est
    corrigée de l'écart local au milieu du groupe — ou à la gare, si le groupe y touche : c'est son câble qu'il
    rejoint —, de ACCORD_MAX m au plus. Rien si l'angle tient déjà sur une batterie (ANGLE_MAX) : la mesure reste. `sol` : (abscisses, altitudes) du sol au laser"""
    np = _np()
    pr = np.array(ligne["profil"], float)
    ecart = lambda d: float(np.interp(d, pr[:, 0], pr[:, 1]) - np.interp(d, *sol))      # relief du jeu moins sol réel
    L, g = float(pr[-1][0]), []
    X = [(0.0, float(pr[0][1]) + 3.9)] + [(x["d"], float(np.interp(x["d"], pr[:, 0], pr[:, 1])) + x["h"]) for x in pyl if x["h"] is not None] + [(L, float(pr[-1][1]) + 3.9)]
    angle = {b[0]: abs(math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]) - math.atan2(c[1] - b[1], c[0] - b[0]))) for a, b, c in zip(X, X[1:], X[2:])}
    for x in [x for x in pyl if x["h"] is not None] + [None]:
        if g and (x is None or x["d"] - g[-1]["d"] > GROUPE):
            bout = 0.0 if g[0]["d"] < 2 * GROUPE else L if L - g[-1]["d"] < 2 * GROUPE else None
            if len(g) > 1 and max(angle[q["d"]] for q in g) > ANGLE_MAX:
                e = [ecart(q["d"]) for q in g]
                ref = float(np.mean(e)) if bout is None else ecart(bout)
                for q, v in zip(g, e):
                    c = float(np.clip(ref - v, -ACCORD_MAX, ACCORD_MAX))
                    if abs(c) >= 0.1:
                        q["h_laser"], q["h"] = q["h"], round(max(3.5, q["h"] + c), 1)
            g = []
        if x is not None:
            g.append(x)


def ceder(prop, journal):
    """là où le banc d'audit dit « il manque X m de garde … à d=… » : le relief du jeu y monte plus que le terrain. Le pylône
    voisin que ce relief enfonce le plus (à défaut le plus proche) est relevé de ce qui manque, HAUSSE_MAX au plus au-dessus
    de sa mesure (gardée dans « h_laser ») ; au-delà, l'autre voisin, puis plus rien. Et là où banc_batteries dit « GORGE ECHEC … BatterieAval » (câble cassé au nez : pylône collé à une
    gare que le jeu pose autrement), le pylône du bout rend sa hauteur au calcul (null). Rend {ligne: [[d, mesure, hauteur]]}"""
    change = {}
    # (même remède quand banc_audit_pylones y compte plus de CHARGE_MAX degrés par galet : gare réelle plus haute que le relief)
    casses = set(re.findall(r"GORGE ECHEC (\S+) Batterie(Aval|Amont)", journal))
    for bloc in re.split(r"(?m)^LIGNE ", journal)[1:]:
        cle = bloc.split(None, 1)[0]
        rangs = re.findall(r"(?m)^ +P(\d+) .*?\((\d+\.\d+)°/galet\)", bloc)
        if rangs:
            casses |= {(cle, b) for b, r in (("Aval", rangs[0]), ("Amont", rangs[-1])) if float(r[1]) > CHARGE_MAX}
    # (galets d'une fiche : le jeu tord les hauteurs pour s'y tenir, jusqu'à 8 m ; les hauteurs mesurées passent avant, galets recomposés)
    for bloc in re.split(r"(?m)^LIGNE ", journal)[1:]:
        cle = bloc.split(None, 1)[0]
        lg, jeu = prop["lignes"].get(cle, {}), [float(h) for h in re.findall(r"(?m)^ +P\d+ +d= *\d+ +h= *([\d.]+)", bloc)]
        defaut = [[[8, "S"]], [[6, "S"]]]
        if any(q != defaut for q in lg.get("balanciers", [])) and len(jeu) == len(lg["hauteurs_pylones"]):
            tordus = sum(h is not None and abs(h - j) > 1.0 for h, j in zip(lg["hauteurs_pylones"], jeu))
            if tordus > len(jeu) / 4:
                lg["balanciers"] = [defaut] * len(jeu)
                prop["detail"][cle]["balanciers"] = "effacés : %d hauteurs mesurées sur %d n'étaient pas tenues avec les galets de la fiche" % (tordus, len(jeu))
                change[cle] = [["galets de la fiche effacés", tordus, len(jeu)]]
    for cle, bout in sorted(casses):
        lg = prop["lignes"].get(cle)
        k = 0 if bout == "Aval" else -1
        if lg and lg["hauteurs_pylones"][k] is not None:
            q = prop["detail"][cle]["pylones"][k]
            q.update(h_laser=q.get("h_laser", q["h"]), h=None, cause="collé à la gare : le câble cassait au nez, hauteur calculée")
            lg["hauteurs_pylones"][k] = None
            change.setdefault(cle, []).append([lg["pylones_carte"][k], q["h_laser"], None])
    manques = re.findall(r"STRICT (\S+) : il manque ([\d.]+) m de garde chargée et balancée à d=(\d+)", journal)
    for bloc in re.split(r"(?m)^LIGNE ", journal)[1:]:     # (garde sans balancement, sous 2 m)
        cle = bloc.split(None, 1)[0]
        manques += [(cle, 2.0 - float(g), d) for g, d in re.findall(r"! garde (-?[\d.]+) m à d=(\d+)", bloc) if (cle, d) not in {(m[0], m[2]) for m in manques}]
    for cle, manque, d in manques:
        lg = prop["lignes"].get(cle)
        if not lg:
            continue
        dd, hh, det, d, i = lg["pylones_carte"], lg["hauteurs_pylones"], prop["detail"][cle]["pylones"], float(d), 0
        while i < len(dd) and dd[i] < d:
            i += 1
        essais = []
        for k, autre in ((i - 1, i), (i, i - 1)):
            if 0 <= k < len(dd) and hh[k] is not None:
                part = 1.0 - abs(dd[k] - d) / max(abs(dd[autre] - dd[k]) if 0 <= autre < len(dd) else 2 * abs(dd[k] - d) + 1, 1.0)
                h0 = det[k].get("h_laser", hh[k])
                h = round(hh[k] + (float(manque) + 0.1) / max(part, 0.05), 1)
                if part > 0.2 and h - h0 <= HAUSSE_MAX:
                    essais.append((h - h0 + 0.5 * det[k].get("relief", 0.0), k, h0, h))
        if essais:
            _, k, h0, h = min(essais)
            de = a = k                                     # (tout le groupe monte : un seul de ses pylônes prendrait l'angle des autres)
            while de > 0 and dd[de] - dd[de - 1] <= GROUPE:
                de -= 1
            while a < len(dd) - 1 and dd[a + 1] - dd[a] <= GROUPE:
                a += 1
            c = h - hh[k]
            for k in range(de, a + 1):
                if hh[k] is None:
                    continue
                det[k].update(h_laser=det[k].get("h_laser", hh[k]), cause="relevé pour la garde sur le relief du jeu, plus haut que le terrain vers d=%.0f" % d)
                hh[k] = det[k]["h"] = round(hh[k] + c, 1)
                change.setdefault(cle, []).append([dd[k], det[k]["h_laser"], hh[k]])
    return change


def proposer(r, ligne, dates, source, conf):
    """(entrées « lignes », « cables », détail valeur par valeur)"""
    L = float(ligne["profil"][-1][0])
    pyl = [x for x in r["pylones"] if 5.0 <= x["d"] <= L - 5.0]
    lg = {}
    cv = round(min(conf, 1.0 if (r["e_voie"] or 9) < 0.25 and r["n_voie"] >= 15 else 0.7 if r["n_voie"] >= 4 else 0.6), 2)
    src = "%s, vol %s" % (source, ", ".join(dates))
    detail = {"confiance": conf, "source": src}
    if cv >= SEUIL and r["n_voie"] >= (3 if r["voie_par"] == "têtes" else 6):
        lg["voie"] = round(r["voie"], 1)
        detail["voie"] = {"incertitude_m": INC_VOIE * (2 if r["voie_par"] == "têtes" else 1), "lue_sur": r["voie_par"], "mesures": r["n_voie"], "confiance": cv, "source": src}
    lg["pylones_carte"] = [x["d"] for x in pyl]
    lg["hauteurs_pylones"] = [x["h"] if x["confiance"] >= 0.5 else None for x in pyl]
    detail["pylones"] = [{"d": x["d"], "h": h, "incertitude_m": [INC_D, INC_H if x["confiance"] >= 0.7 else 1.0], "confiance": round(min(conf, x["confiance"]), 2), **{k: x[k] for k in ("h_laser", "relief") if k in x},
                         **({"place": "carte, non vu au laser"} if x.get("carte") else {})}
                         for x, h in zip(pyl, lg["hauteurs_pylones"])]
    defaut = ([[8, "S"]], [[6, "S"]])
    anciens = [(q.get("montee"), q.get("descente")) for q in ligne.get("pylones", [])]
    if any(q != defaut for q in anciens):                  # galets d'une fiche pylône par pylône : gardés si le compte y est
        # (un galet au nombre ou au côté inconnu à la fiche n'est pas une valeur que le complément accepte)
        lisibles = all(c and all(isinstance(g[0], int) and g[0] > 0 and g[1] in ("S", "C") for g in c) for q in anciens for c in q)
        gardes = len(anciens) == len(pyl) and lisibles
        lg["balanciers"] = [list(q) for q in anciens] if gardes else [list(defaut)] * len(pyl)
        detail["balanciers"] = "fiche, reposés dans l'ordre" if gardes else "effacés : %d à la fiche, %d pylônes lus" % (len(anciens), len(pyl))
    ca = {"pylones_bas": True}
    if masse(ligne):
        ca["masse_vehicule"] = masse(ligne)
        detail["masse_vehicule"] = {"source": "ESTIMÉ (type de véhicule)", "confiance": 0.4}
    n = tension(r, ligne)
    if n:
        ca["tension_cable"] = n[0]
        detail["tension_cable"] = {"source": "ESTIMÉ : flèche de %d portées, masse estimée" % n[1], "dispersion": n[2], "confiance": 0.5}
    return lg, ca, detail


def lire(a):
    import numpy as np
    import pylones_image as P
    releve, station = Path(a.releve), Path(a.releve).resolve().name
    cache = a.cache or RACINE / "target" / "laser" / station
    fiches = json.loads(a.fiches.read_text(encoding="utf-8")) if a.fiches else {}
    compl = json.loads(a.complement.read_text(encoding="utf-8")) if a.complement else {}
    prop = {"station": station, "date": datetime.date.today().isoformat(), "lignes": {}, "cables": {}, "detail": {}, "listees": {}}
    choix = set(a.lignes.split(",")) if a.lignes else None
    P.Distant.maxi = a.maxi_mo * 1_000_000
    if a.france:
        P.nuage_suisse = lambda axe, demi: (None, [])      # (dalles suisses entières, 200 Mo l'une : seulement sur demande)
    for f in sorted(releve.glob("t[cs]*.json")):
        ligne = json.loads(f.read_text(encoding="utf-8"))
        cle = ligne.get("cle", "")
        if ligne.get("famille") not in FAMILLES or (choix and cle not in choix):
            continue
        try:
            p, dates = P.nuage(ligne, cache, DEMI)
        except (SystemExit, OSError) as e:
            prop["listees"][cle] = {"raison": "pas de nuage : %s" % e}
            print("%-28s LISTÉE  %s" % (cle, e), flush=True)
            continue
        L, p = float(ligne["profil"][-1][0]), redresser(p, P.Axe(ligne, 2154))
        carte = [float(q["d"]) for q in ligne["pylones"]] if "position des pylônes" not in ligne.get("estime", []) else []
        r = lire_nuage(p, L, ligne["famille"], int(ligne.get("places") or 0),
                       carte)
        if r is None:
            prop["listees"][cle] = {"raison": "aucun câble dans le nuage (vol %s)" % ", ".join(dates)}
            print("%-28s LISTÉE  aucun câble" % cle, flush=True)
            continue
        nf = fiche_de(ligne, fiches)
        r["pylones"] = arbitrer(r["pylones"], nf or len(carte), L, carte)
        conf, reserves = juger(r, ligne, dates, nf)
        fixee = any(k in compl.get("lignes", {}).get(cle, {}) for k in ("pylones_carte", "hauteurs_pylones"))
        seuil = max(a.seuil, SEUIL_NET) if fixee else a.seuil
        pris = conf >= seuil
        if pris:
            sol = P.sol_de(p)
            for x in r["pylones"]:
                prf = np.array(ligne["profil"], float)
                x["relief"] = round(float(np.interp(x["d"], prf[:, 0], prf[:, 1]) + ligne["altitude_aval"] - np.interp(x["d"], *sol)), 1)
            accorder_groupes(r["pylones"], ligne, sol)
            src = "LiDAR HD de l'IGN" if P.en_france(cache, cle) else "swissSURFACE3D de swisstopo"
            prop["lignes"][cle], prop["cables"][cle], prop["detail"][cle] = proposer(r, ligne, dates, src, conf)
            if reserves:
                prop["detail"][cle]["reserves"] = reserves
        else:
            prop["listees"][cle] = {"confiance": conf, "raison": " ; ".join(reserves) or "sous le seuil", "lu": r["pylones"], "axe": r["axe"], "voie": r["voie"]}
        hs = [x["h"] or 0.0 for x in r["pylones"] if x["h"] is not None]
        print("%-28s %s %.2f  lus %d fiche %s carte %d  voie %.2f  h %s  tension %s  %s" % (
            cle, "proposée" if pris else "LISTÉE  ", conf, len(r["pylones"]), nf or "?", len(ligne.get("pylones", [])), r["voie"],
            "%.1f/%.1f/%.1f" % (min(hs), float(np.median(hs)), max(hs)) if hs else "?", (tension(r, ligne) or ["—"])[0], " ; ".join(reserves)), flush=True)
        if a.figure:
            a.figure.mkdir(parents=True, exist_ok=True)
            P.figure(ligne, p, r, a.figure / (cle + ".png"), dates)
    if a.sortie:
        a.sortie.write_text(json.dumps(prop, ensure_ascii=False, indent=1), encoding="utf-8")
    print("%d proposées, %d listées, %.0f Mo reçus" % (len(prop["lignes"]), len(prop["listees"]), P.Distant.octets / 1e6))
    return 0


# --- écriture dans le complément, comme du texte -------------------------------------------------------------------------
def _fin(s, i):
    """indice juste après la valeur JSON (objet) qui commence en i"""
    _, j = json.JSONDecoder().raw_decode(s, i)
    return j


def _membres(s, i):
    """{clé: (début de la clé, début de la valeur, fin)} de l'objet qui commence en i"""
    out, dec, blanc = {}, json.JSONDecoder(), re.compile(r"[\s,]*")
    j = blanc.match(s, i + 1).end()
    while s[j] != "}":
        k, f = dec.raw_decode(s, j)
        v = blanc.match(s, s.index(":", f) + 1).end()
        z = _fin(s, v)
        out[k] = (j, v, z)
        j = blanc.match(s, z).end()
    return out


def poser(s, section, cle, valeurs):
    """texte du complément où section.cle porte `valeurs` ; les autres réglages de la ligne et le reste sont intacts"""
    racine = s.index("{")
    m = _membres(s, racine)
    if section not in m:
        s = s[:racine + 1] + '\n "%s": {},' % section + s[racine + 1:] if m else '{\n "%s": {}\n}\n' % section
        m = _membres(s, racine)
    i = m[section][1]
    lignes = _membres(s, i)
    if cle in lignes:
        _, v, z = lignes[cle]
        neuf = dict(json.loads(s[v:z]), **valeurs)
        if neuf == json.loads(s[v:z]):
            return s
        return s[:v] + json.dumps(neuf, ensure_ascii=False) + s[z:]
    return s[:i + 1] + '\n  "%s": %s' % (cle, json.dumps(valeurs, ensure_ascii=False)) + ("," if lignes else "\n ") + s[i + 1:]


def noter(s, note):
    """texte du complément dont « sources » finit par `note`"""
    d = json.loads(s)
    if not isinstance(d.get("sources"), str):
        s = s[:s.index("{") + 1] + '\n "sources": "",' + s[s.index("{") + 1:]
        d = json.loads(s)
    if note in d["sources"]:
        return s
    v = _membres(s, s.index("{"))["sources"]
    return s[:v[1]] + json.dumps((d["sources"] + " " + note).strip(), ensure_ascii=False) + s[v[2]:]


def appliquer(a):
    prop = json.loads(a.proposition.read_text(encoding="utf-8"))
    s = a.complement.read_text(encoding="utf-8")
    choix = a.lignes.split(",") if a.lignes else list(prop["lignes"])
    for cle in choix:
        s = poser(s, "lignes", cle, prop["lignes"][cle])
        s = poser(s, "cables", cle, prop["cables"][cle])
    if choix:
        note = ("Télésièges et télécabines relevés par outils/releve_pylones_laser.py (%s ; places et hauteurs à ±%.1f m, voie à ±%.1f m ; masses et tensions "
                "ESTIMÉES) : %s." % (" et ".join(sorted({prop["detail"][c]["source"].split(",")[0] for c in choix})), INC_H, INC_VOIE,
                                    ", ".join("%s (vol %s)" % (c, prop["detail"][c]["source"].split("vol ")[1]) for c in choix)))
        c = ["%s %.0f (%.1f → %s)" % (k, q["d"], q["h_laser"], "calculée" if q["h"] is None else "%.1f" % q["h"]) for k in choix
             for q in prop["detail"][k]["pylones"] if q.get("h_laser") is not None and (q["h"] is None or abs(q["h"] - q["h_laser"]) >= 0.1)]
        if c:
            note += " Hauteurs corrigées pour le relief du jeu, à maille de 25 m (d, mesure → posée) : %s." % ", ".join(c)
        s = noter(s, note)
    json.loads(s)
    a.sortie.write_text(s, encoding="utf-8")
    print("%d lignes écrites dans %s" % (len(choix), a.sortie))
    return 0


def bas(a):
    """lignes que le laser ne donne pas : « pylones_bas » (hauteur la plus faible qui garde le câble au lieu du plafond du type), voie
    usuelle si le relevé ne fait que l'estimer, masse du type ; rien de ce que le complément fixe déjà ne change"""
    s, faites = a.complement.read_text(encoding="utf-8"), []
    d = json.loads(s)
    for cle in a.lignes.split(","):
        ligne = json.loads((Path(a.releve) / (cle + ".json")).read_text(encoding="utf-8"))
        lg, ca = d.get("lignes", {}).get(cle, {}), d.get("cables", {}).get(cle, {})
        v = {"pylones_bas": True, **({"masse_vehicule": masse(ligne)} if masse(ligne) else {})}
        s = poser(s, "cables", cle, {k: x for k, x in v.items() if k not in ca})
        if "voie" in ligne.get("estime", []) and "voie" not in lg:
            s = poser(s, "lignes", cle, {"voie": voie_usuelle(ligne)})
        faites.append(cle)
    note = ("Lignes sans mesure laser sûre (appareil plus récent que le vol, absent du nuage ou lecture douteuse) : pylônes à la hauteur la plus "
            "faible qui garde le câble, voie et masse usuelles du type, ESTIMÉ : %s." % ", ".join(faites))
    s = noter(s, note)
    a.sortie.write_text(s, encoding="utf-8")
    print("%d lignes réglées au plus bas dans %s" % (len(faites), a.sortie))
    return 0


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    s = p.add_subparsers(dest="action", required=True)
    q = s.add_parser("lire")
    q.add_argument("releve")
    q.add_argument("--lignes", default="")
    for n in ("cache", "fiches", "sortie", "complement", "figure"):
        q.add_argument("--" + n, type=Path)
    q.add_argument("--france", action="store_true", help="LiDAR HD seulement : une ligne hors de France est listée, rien n'est téléchargé en Suisse")
    q.add_argument("--seuil", type=float, default=SEUIL)
    q.add_argument("--maxi-mo", type=float, default=400.0, help="octets reçus au plus en une passe ; au-delà, relancer reprend")
    q = s.add_parser("ceder", help="relève les hauteurs que le relief du jeu ne permet pas, d'après un journal de banc_audit_pylones --strict")
    q.add_argument("proposition", type=Path)
    q.add_argument("journal", type=Path)
    q = s.add_parser("appliquer")
    q.add_argument("proposition", type=Path)
    q.add_argument("complement", type=Path)
    q.add_argument("--sortie", type=Path, required=True)
    q.add_argument("--lignes", default="")
    q = s.add_parser("bas", help="réglage minimal des lignes non relevées")
    q.add_argument("releve")
    q.add_argument("complement", type=Path)
    q.add_argument("--sortie", type=Path, required=True)
    q.add_argument("--lignes", required=True)
    a = p.parse_args()
    if a.action == "bas":
        return bas(a)
    if a.action == "ceder":
        prop = json.loads(a.proposition.read_text(encoding="utf-8"))
        c = ceder(prop, a.journal.read_text(encoding="utf-8", errors="replace"))
        a.proposition.write_text(json.dumps(prop, ensure_ascii=False, indent=1), encoding="utf-8")
        print("hauteurs relevées : %s" % (c or "aucune"))
        return 0
    return lire(a) if a.action == "lire" else appliquer(a)


if __name__ == "__main__":
    sys.exit(main())
