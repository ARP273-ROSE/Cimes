#!/usr/bin/env python3
"""Églises, chapelles et abbayes d'une station : recensement, mesures au LiDAR, fiches de style, pièces pour le moteur.

    python outils/eglises.py recenser RELEVE CACHE      complète outils/complements/eglises/<station>.json (jamais d'écrasement)
    python outils/eglises.py ecrire RELEVE              écrit RELEVE/moteur/eglises.json, annexe du paquet
    python outils/eglises.py ecrire tignes-val-disere --sortie=moteur/data/station/eglises.json      (station livrée avec le moteur)

`recenser` demande numpy, scipy et shapely ; `ecrire` rien. Sources : OpenStreetMap (ODbL), BD TOPO, LiDAR HD et BD ORTHO de l'IGN
(licence ouverte Etalab 2.0), swissSURFACE3D et swissALTI3D (swisstopo, données ouvertes), base Mérimée (ministère de la Culture,
licence ouverte). Styles et teintes : lus à l'œil sur des photos libres de Wikimedia Commons, jamais recopiées ni versées au dépôt.

FICHE (cotes en mètres, hauteurs au-dessus du sol moyen autour des murs) :
  id        identifiant de la carte (wNNN chemin, rNNN relation, nNNN point d'OpenStreetMap, BATIMENT… de la BD TOPO)
  nom, place [lat, lon] du milieu de la nef, cap (degrés, de la façade vers le chevet)
  nef [longueur, largeur, égout, faîtage], toit (pans, travers, croupe, croupes, plat, croupe_facade), debord
  chevet ["plat"] ou ["rond" | "pans", rayon] ou ["carre", longueur, largeur, égout, faîtage]
  volumes   [[u0, u1, w0, w1, égout, faîtage, toit], …] : bas-côtés, transept, sacristie (u vers le chevet, w à droite)
  avant [longueur, largeur, égout, faîtage] : avant-corps qui porte la façade ; etendue [u0, u1, w0, w1] : emprise donnée à la main
  clocher   {"pos": [u, w], "cote", "base", "fut", "haut", "forme", "ouies", "horloge", "murs", "toit", "coq", …} ; clochers : plusieurs
            formes : voir FORMES ; "mur" : clocher-mur ; « ajoure » : clocheton de bois ouvert ; « base » : hauteur où naît un clocher posé sur le toit
  murs, couverture  « matière#rrggbb » ; baies (par côté), facade [élément, …] : voir ELEMENTS
  soignee   vrai : modelée d'après photos ; pieces : pièces ajoutées telles quelles (centimètres, format du moteur, teinte en #rrggbb)
  relevee   vrai : déjà dessinée, avec sa pièce propre, par outils/batiments_releves.py (rien n'est écrit ici)
  annee, source [adresses ou références], vu (vrai si le style vient d'une photo), estime [clés ESTIMÉES]
"""
import json
import math
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
DOSSIER = os.path.join(ICI, 'complements', 'eglises')
M_LAT = 111320.0
MATIERES = {'bois': 0, 'bois_vertical': 1, 'pierre': 2, 'crepi': 3, 'neige': 4, 'poutre': 5, 'lauze': 6, 'tavaillon': 8, 'tole': 9,
            'ecailles': 10, 'ardoise': 14, 'beton': 3}
VITRAIL, HORLOGE, CADRAN, OUIE, PORTE = 7, 11, 12, 13, 15
TOITS = {'pans': 0, 'travers': 1, 'croupe': 2, 'croupes': 3, 'plat': 4, 'appentis_g': 5, 'appentis_d': 6, 'croupe_facade': 7}
PIERRE_CLAIRE = 'crepi#a39c8f'
# Coiffes de clocher : suites d'anneaux [côtés, [(rayon, débord en mètres, hauteur), …]] ; rayon en part de la demi-largeur du fût,
# hauteur en part de la coiffe. Dessin d'après photos ; largeurs calées sur la médiane des coupes du lidar (5 à 12 clochers par forme),
# puis, clocher par clocher, par « part » (rapport relevé / dessin des anneaux à huit pans).
FORMES = {
    # Savoie : bulbe simple sur sa jupe, bulbe à lanternon, double bulbe, lanterne et petit bulbe sous une aiguille
    'bulbe': [[4, [(1.0, .45, 0), (.80, 0, .04), (.62, 0, .11)]],
              [8, [(.54, 0, .10), (.52, 0, .16), (.60, 0, .22), (.66, 0, .30), (.61, 0, .38), (.46, 0, .46), (.30, 0, .54), (.18, 0, .62), (.11, 0, .75), (.02, 0, 1)]]],
    'bulbe_lanternon': [[4, [(1.0, .45, 0), (.80, 0, .04), (.62, 0, .10)]],
                        [8, [(.56, 0, .09), (.66, 0, .16), (.60, 0, .23), (.46, 0, .29), (.40, 0, .33)]],
                        [8, [(.38, 0, .33), (.38, 0, .50)]],
                        [8, [(.52, 0, .49), (.45, 0, .53), (.34, 0, .57), (.40, 0, .63), (.29, 0, .70), (.16, 0, .77), (.08, 0, .86), (.02, 0, 1)]]],
    'bulbe_double': [[4, [(1.0, .45, 0), (.74, 0, .07)]],
                     [8, [(.66, 0, .06), (.76, 0, .14), (.72, 0, .22), (.52, 0, .29), (.36, 0, .35)]],
                     [8, [(.34, 0, .35), (.34, 0, .45)]],
                     [8, [(.54, 0, .44), (.59, 0, .52), (.51, 0, .59), (.31, 0, .67), (.18, 0, .75), (.10, 0, .84), (.02, 0, 1)]]],
    'aiguille_lanterne': [[4, [(1.0, .45, 0), (.92, 0, .03), (.60, 0, .15)]], [8, [(.54, 0, .14), (.50, 0, .34)]],
                          [8, [(.64, 0, .33), (.56, 0, .38), (.40, 0, .43), (.44, 0, .50), (.27, 0, .59), (.11, 0, .71), (.02, 0, 1)]]],
    # deux lanternes octogonales étagées sous une aiguille (Bas-Valais)
    'lanternes': [[4, [(1.0, .30, 0), (.62, 0, .13)]], [8, [(.56, 0, .12), (.54, 0, .38)]], [8, [(.72, 0, .36), (.40, 0, .48)]],
                  [8, [(.36, 0, .47), (.34, 0, .66)]], [8, [(.50, 0, .64), (.14, 0, .76), (.02, 0, 1)]]],
    'dome': [[4, [(1.0, .35, 0), (1.0, .10, .06)]], [8, [(.98, 0, .06), (.92, 0, .30), (.72, 0, .55), (.40, 0, .72), (.12, 0, .80), (.03, 0, 1)]]],
    # flèche effilée de métal sur un pavillon très débordant (Tarentaise)
    'fleche_effilee': [[4, [(1.0, .60, 0), (.55, 0, .14), (.38, 0, .21)]], [8, [(.37, 0, .20), (.28, 0, .36), (.02, 0, 1)]]],
    'fleche': [[4, [(1.0, .35, 0), (.78, 0, .10)]], [8, [(.76, 0, .09), (.02, 0, 1)]]],
    # flèches de pierre (Dauphiné, Haute-Tarentaise) ; les quatre clochetons sont ajoutés par « clochetons »
    'fleche_pierre': [[4, [(1.0, .10, 0), (.86, 0, .02), (.03, 0, 1)]]],
    'fleche_pierre8': [[4, [(1.0, .10, 0), (.98, 0, .02), (.80, 0, .03)]], [8, [(.86, 0, .02), (.03, 0, 1)]]],
    # flèche suisse : pyramide à huit pans à la base évasée, bardeaux
    'fleche_suisse': [[4, [(1.0, .50, 0), (.68, 0, .11)]], [8, [(.66, 0, .10), (.48, 0, .22), (.36, 0, .36), (.02, 0, 1)]]],
    'pavillon': [[4, [(1.0, .45, 0), (.03, 0, 1)]]],
    'plat': [[4, [(1.0, .15, 0), (1.0, .15, 1)]]],
}
ELEMENTS = ('porte', 'porte_haute', 'oculus', 'deux_baies', 'trois_baies', 'niche', 'fronton', 'fronton_colonnes', 'auvent', 'porche',
            'porche_colonnes', 'cadran', 'horloge', 'chaines', 'bande', 'peinte')


def hexa(t):
    """(matière, « #rrggbb ») de « matière#rrggbb »."""
    m, _, c = t.partition('#')
    if m not in MATIERES or len(c) != 6:
        raise SystemExit('matière illisible : %r' % t)
    int(c, 16)
    return MATIERES[m], '#' + c


class Pieces:
    """Liste de pièces au format de moteur/scripts/eglises.gd : centimètres, teintes rangées dans une palette commune."""

    def __init__(self, palette):
        self.palette = palette
        self.l = []

    def teinte(self, c):
        if c not in self.palette:
            self.palette.append(c)
        return self.palette.index(c)

    @staticmethod
    def cm(*v):
        return [int(round(x * 100)) for x in v]

    def volume(self, u0, u1, w0, w1, he, hf, toit, murs, couv, deb, y0=0.0):
        gm, cm = hexa(murs)
        gt, ct = hexa(couv)
        self.l.append(['V', *self.cm(u0, u1, w0, w1, y0, he, max(hf, he)), TOITS[toit], gm, self.teinte(cm), gt, self.teinte(ct), *self.cm(deb), 0])

    def abside(self, u, w, r, direction, n, he, hf, murs, couv, y0=0.0):
        gm, cm = hexa(murs)
        gt, ct = hexa(couv)
        self.l.append(['A', *self.cm(u, w, r), int(round(direction)), n, *self.cm(y0, he, hf), gm, self.teinte(cm), gt, self.teinte(ct)])

    def boite(self, u0, u1, w0, w1, y0, y1, mat, det=0):
        g, c = hexa(mat)
        self.l.append(['B', *self.cm(u0, u1, w0, w1, y0, y1), g, self.teinte(c), det])

    def anneaux(self, u, w, y0, n, mat, rh, rot=0):
        g, c = hexa(mat)
        self.l.append(['R', *self.cm(u, w, y0), n, g, self.teinte(c), rot, *self.cm(*[x for p in rh for x in p])])

    def pose(self, u, w, y, direction, genre, teinte, hw, h, det=1):
        self.l.append(['P', *self.cm(u, w, y), int(round(direction)), genre, self.teinte(teinte), *self.cm(hw, h), det])

    def colonne(self, u, w, y0, y1, r, mat):
        g, c = hexa(mat)
        self.l.append(['C', *self.cm(u, w, y0, y1, r), g, self.teinte(c)])

    def fronton(self, u, ep, w0, w1, y0, y1, corniche, mat):
        g, c = hexa(mat)
        self.l.append(['F', *self.cm(u, ep, w0, w1, y0, y1, corniche), g, self.teinte(c)])

    def croix(self, u, w, y, h, coq=0):
        self.l.append(['X', *self.cm(u, w, y, h), int(bool(coq))])


def _clocher(p, f, c, murs_nef, couv_nef):
    u, w = c['pos']
    d = c['cote'] / 2.0
    base = c.get('base', 0.0)
    fut = c['fut']
    haut = max(c['haut'], fut + 0.3)
    murs = c.get('murs', murs_nef)
    toit = c.get('toit', couv_nef)
    enduit = hexa(murs)[1]
    forme = c['forme']
    if forme == 'mur':
        # clocher-mur : pan mince percé d'une ou deux arcades, sous un petit toit
        ep = c.get('ep', 0.7)
        p.boite(u - ep / 2, u + ep / 2, w - d, w + d, base, fut, murs)
        n = c.get('ouies', 1)
        hw = min(0.45, d / n * 0.55)
        for s in (0, 180):
            for k in range(n):
                p.pose(u + (ep / 2 if s == 0 else -ep / 2), w + (k - (n - 1) / 2) * 2 * d / n, fut - 1.9, s, OUIE, enduit, hw, 1.4, 0)
        p.volume(u - ep / 2, u + ep / 2, w - d, w + d, fut, haut, 'pans', murs, toit, 0.18, y0=fut - 0.1)
        p.croix(u, w, haut + 0.2, c.get('croix', 0.9), c.get('coq'))
        return
    if c.get('ajoure'):
        # clocheton de bois ou lanterne : quatre poteaux, on voit au travers
        e = max(0.12, d * 0.18)
        for a in (-1, 1):
            for b in (-1, 1):
                p.boite(u + a * (d - e) - e, u + a * (d - e) + e, w + b * (d - e) - e, w + b * (d - e) + e, base, fut, murs)
        p.boite(u - d, u + d, w - d, w + d, base, base + 0.35 * (fut - base) if c.get('ajoure') == 1 else base + 0.2, murs)
    else:
        p.boite(u - d, u + d, w - d, w + d, base, fut, murs)
        for y in c.get('bandeaux', []):
            p.boite(u - d - .10, u + d + .10, w - d - .10, w + d + .10, y - .12, y + .12, c.get('pierre', PIERRE_CLAIRE), 1)
        if c.get('corniche', fut > 10):
            p.boite(u - d - .22, u + d + .22, w - d - .22, w + d + .22, fut - .35, fut, c.get('pierre', PIERRE_CLAIRE))
        if c.get('chaines'):
            for a in (-1, 1):
                for b in (-1, 1):
                    p.boite(u + a * d - .28, u + a * d + .28, w + b * d - .28, w + b * d + .28, base, fut - .3, c['chaines'], 1)
        n = c.get('ouies', 1 if d < 2.2 else 2)
        ho = c.get('h_ouie', min(2.4, max(0.9, 0.2 * (fut - base), 0.75 * d)))
        hw = c.get('l_ouie', min(0.62, d * (0.42 if n == 1 else 0.24)))
        yo = c.get('y_ouie', fut - ho - max(0.7, 0.09 * (fut - base)))
        for etage in range(c.get('etages_ouies', 1)):
            for s, (a, b) in enumerate(((1, 0), (0, 1), (-1, 0), (0, -1))):
                for k in range(n):
                    o = (k - (n - 1) / 2) * hw * 2.9
                    p.pose(u + a * d + abs(b) * o, w + b * d + abs(a) * o, yo - etage * (ho + 1.0), s * 90, OUIE, enduit, hw, ho, 0)
        if c.get('horloge'):
            r = c.get('r_horloge', min(1.0, d * 0.36))
            y = c['horloge'] if c['horloge'] is not True else yo - (c.get('etages_ouies', 1) - 1) * (ho + 1.0) - r - .45
            for s, (a, b) in enumerate(((1, 0), (0, 1), (-1, 0), (0, -1))):
                p.pose(u + a * d, w + b * d, y, s * 90, HORLOGE, c.get('cadran', '#ece8dc'), r, 0, 0)
        for y in c.get('jours', []):
            for s, (a, b) in enumerate(((1, 0), (0, 1), (-1, 0), (0, -1))):
                p.pose(u + a * d, w + b * d, y, s * 90, VITRAIL, enduit, 0.22, 0.9)
    H = haut - fut
    suite = c.get('anneaux') or FORMES[forme]
    part = c.get('part', 1.0)
    haut_anneaux = 0.0
    for q in suite:
        n, rh = q[0], q[1]
        mat = q[2] if len(q) > 2 else toit
        pts = [(d * r[0] * (part if n == 8 else 1.0) + r[1], H * r[2]) for r in rh]
        haut_anneaux = max(haut_anneaux, pts[-1][1])
        p.anneaux(u, w, fut, n, mat, [(max(a, 0.02), b) for a, b in pts])
    if forme == 'bulbe_lanternon' and d > 1.2:
        r = 0.38 * d * part
        for s, (a, b) in enumerate(((1, 0), (0, 1), (-1, 0), (0, -1))):
            p.pose(u + a * r, w + b * r, fut + .32 * H, s * 90, OUIE, hexa(toit)[1], r * 0.28, .14 * H)
    if c.get('clochetons'):
        r = min(0.55, d * 0.24)
        for a in (-1, 1):
            for b in (-1, 1):
                p.anneaux(u + a * (d - r), w + b * (d - r), fut, 4, toit, [(r, 0), (r, .08 * H), (0.03, c.get('h_clocheton', .28) * H)])
    p.croix(u, w, fut + haut_anneaux, c.get('croix', 1.5 if d > 1.5 else 0.8), c.get('coq'))


def _facade(p, f, u, l, he, hf, murs):
    """Éléments de la façade, au plan u, tournés vers l'arrivant."""
    el = f.get('facade', [])
    teinte = hexa(murs)[1]
    pierre = f.get('pierre', PIERRE_CLAIRE)
    grand = l > 9.0
    hp = f.get('h_porte', min(3.4 if grand else 2.3, he - 0.5))
    lp = f.get('l_porte', 0.95 if grand else 0.6)
    pente = (hf - he) / max(l / 2, .1)
    if 'porte' in el or 'porte_haute' in el:
        p.pose(u, 0, 0, 180, PORTE, teinte, lp, hp * (1.2 if 'porte_haute' in el else 1.0), 0)
    y = hp + 1.2
    if 'fronton' in el:
        p.boite(u - .28, u, -lp - .75, -lp - .3, 0, hp + .25, pierre, 1)
        p.boite(u - .28, u, lp + .3, lp + .75, 0, hp + .25, pierre, 1)
        p.fronton(u - .15, .17, -lp - .8, lp + .8, hp + .47, hp + 1.35, .12, pierre)
        y = hp + 2.2
    if 'niche' in el and y + 1.6 < hf - pente * .6 - .4:
        p.pose(u, 0, y, 180, OUIE, teinte, .38, 1.3)
        p.boite(u - .35, u, -.55, .55, y - .15, y, pierre, 1)
        p.boite(u - .16, u - .02, -.17, .17, y + .05, y + 1.0, 'crepi#cfc6b4', 1)
        y += 2.2
    if 'fronton_colonnes' in el:
        # portique antique : fronton sur quatre colonnes devant la façade
        a = l * f.get('part_portique', .42)
        hc = f.get('h_colonnes', he * .62)
        for k in range(4):
            p.colonne(u - 2.4, -a + .5 + k * (2 * a - 1.0) / 3, 0, hc, .34, pierre)
        p.boite(u - 2.9, u, -a, a, hc, hc + .7, pierre)
        p.fronton(u - 1.3, 1.5, -a, a, hc + .9, hc + .9 + a * .46, .25, pierre)
        y = hc + .9 + a * .46 + .7
    if 'porche_colonnes' in el:
        a = f.get('l_porche', min(l * .32, 2.6))
        pr = f.get('p_porche', 2.4)
        hc = hp + .5
        for b in (-1, 1):
            p.colonne(u - pr + .3, b * (a - .3), 0, hc, .19, pierre)
        p.volume(u - pr, u + .05, -a, a, hc + .3, hc + .3 + a * .55, 'pans', murs, f['couverture'], .35, y0=hc)
        y = max(y, hc + a * .55 + 1.0)
    if 'auvent' in el or 'porche' in el:
        a = f.get('l_porche', min(l * .5 - .2, l * .5 if 'porche' in el else 1.7))
        pr = f.get('p_porche', 2.6 if 'porche' in el else 1.3)
        hc = hp + .35
        bois = f.get('bois', 'poutre#4a3120')
        if 'porche' in el:
            n = 2 + int(a > 2.4) * 2
            for k in range(n):
                w = -a + .2 + k * (2 * a - .4) / (n - 1)
                p.boite(u - pr, u - pr + .22, w - .11, w + .11, 0, hc, bois)
        p.l.append(['V', *p.cm(u - pr, u, -a, a, hc - .18, hc, hc), TOITS['plat'], hexa(bois)[0], p.teinte(hexa(bois)[1]), hexa(f['couverture'])[0],
                    p.teinte(hexa(f['couverture'])[1]), *p.cm(.2), 0])
        y = max(y, hc + 1.1)
    toit = f.get('toit', 'pans') if not f.get('avant') else 'pans'
    plafond = he if toit in ('croupes', 'plat', 'travers') else he + (hf - he) * .5 if toit == 'croupe_facade' else hf

    def libre(w, h):                     # hauteur d'appui possible sous le rampant ou la croupe
        return min(he + pente * (l / 2 - abs(w)), plafond) - h - .35
    if 'deux_baies' in el:
        w = l * (.24 if grand else .29)
        h = 2.0 if grand else .95
        yb = f.get('y_baies', y if grand else 1.0)
        if yb < libre(w + .4, h):
            for b in (-1, 1):
                p.pose(u, b * w, yb, 180, VITRAIL, teinte, .48 if grand else .3, h, 0 if grand else 1)
    if 'trois_baies' in el:
        for b in (-1, 0, 1):
            h = 2.6 + (.7 if b == 0 else 0)
            if y < libre(1.3 * abs(b) + .4, h):
                p.pose(u, b * 1.35, y, 180, VITRAIL, teinte, .42, h, 0)
        y += 3.8
    if 'horloge' in el:
        r = f.get('r_horloge', .8)
        yh = f.get('y_horloge', min(max(y + r, he * .8), libre(r, r)))
        p.pose(u, 0, yh, 180, HORLOGE, '#ece8dc', r, 0, 0)
        y = yh + 1.6 * r
    if 'oculus' in el:
        r = f.get('r_oculus', .85 if grand else .38)
        yo = f.get('y_oculus', min(max(y + r, .55 * (he + hf) / 1.0 if grand else hp + 1.0), libre(r * .7, r)))
        if yo > hp + r * .8:
            p.pose(u, 0, yo, 180, VITRAIL, teinte, r, 0, 0)
    if 'cadran' in el:
        # (cadran solaire : sur la façade si elle voit le soleil, sinon sur le côté sud — voir pieces())
        if f['_sud'][0]:
            p.pose(u, l * .30, he * .55, 180, CADRAN, '#e6dcc0', .8, 1.5)
    if 'chaines' in el:
        for b in (-1, 1):
            p.boite(u - .06, u + .5, b * l / 2 - .06 - (.5 if b > 0 else 0), b * l / 2 + .06 + (.5 if b < 0 else 0), 0, he - .1, f.get('chaine', pierre), 1)
    if 'bande' in el:
        p.boite(u - .10, u + .02, -l / 2, l / 2, he - .15, he + .15, pierre, 1)
    if 'peinte' in el:
        # décor peint : pilastres et arc au-dessus de la porte, à plat
        t = f.get('peinture', 'crepi#a8593a')
        for b in (-1, 1):
            p.boite(u - .03, u, b * (lp + .62) - .12, b * (lp + .62) + .12, 0, hp + .5, t, 1)
        p.boite(u - .03, u, -lp - .8, lp + .8, hp + .42, hp + .66, t, 1)


def _plan_facade(f, L, l, he, hf):
    """Plan, largeur et hauteurs de la façade : celle du clocher-porche s'il tient le milieu de l'entrée."""
    for c in _clochers(f):
        if c['forme'] != 'mur' and not c.get('base') and abs(c['pos'][1]) < 1.0 and c['pos'][0] - c['cote'] / 2 < -L / 2 + .1:
            y = c['fut'] * .55
            return c['pos'][0] - c['cote'] / 2, c['cote'], y, y
    return -L / 2, l, he, hf


def pieces(f, palette):
    """Pièces d'une fiche (repère : u de la façade vers le chevet, w à droite, y au-dessus du sol moyen)."""
    p = Pieces(palette)
    if f.get('seul'):                    # tout est donné par « pieces » (édifices sans nef : tentes, rotondes)
        L, l, he, hf = f['nef']
    else:
        L, l, he, hf = f['nef']
        murs, couv, deb = f['murs'], f['couverture'], f.get('debord', .7)
        a = math.radians(f['cap'])
        # (façade tournée vers −u ; est x, sud z)
        f['_sud'] = (math.cos(a) > .35, -math.cos(a + math.pi / 2) > .35)
        toit = f.get('toit', 'pans')
        p.volume(-L / 2, L / 2, -l / 2, l / 2, he, hf, toit, murs, couv, deb)
        ch = f.get('chevet', ['plat'])
        if ch[0] in ('rond', 'pans'):
            r = min(ch[1], l / 2)
            p.abside(L / 2 - .05, 0, r, 0, 7 if ch[0] == 'rond' else 3, he * ch[2] if len(ch) > 2 else he, he + (hf - he) * r / (l / 2) * .92 if len(ch) < 3 else he * ch[2] + r * .7, murs, couv)
        elif ch[0] == 'carre':
            p.volume(L / 2 - .05, L / 2 + ch[1], -ch[2] / 2, ch[2] / 2, ch[3], ch[4], 'croupe' if f.get('chevet_croupe', True) else 'pans', murs, couv, deb * .7)
        for v in f.get('volumes', []):
            p.volume(*v[:7], v[7] if len(v) > 7 else murs, v[8] if len(v) > 8 else couv, deb * .7)
        # baies des longs côtés
        n = f.get('baies', 0)
        teinte = hexa(murs)[1]
        hb = f.get('h_baie', min(3.2, max(.9, he * .36)))
        lb = f.get('l_baie', min(.65, hb * .27))
        yb = f.get('y_baie', max(1.0, he - hb - max(.7, he * .12, deb * (hf - he) / (l / 2) * 1.0 + .45)))
        for b in (-1, 1):
            for k in range(n):
                u = -L / 2 + L * (k + .5) / n
                if any(abs(u - c['pos'][0]) < c['cote'] / 2 + lb and b * c['pos'][1] > l / 2 - .5 for c in _clochers(f) if c['forme'] != 'mur'):
                    continue
                if any(v[0] - lb < u < v[1] + lb and (v[3] > l / 2 + .5 if b > 0 else v[2] < -l / 2 - .5) for v in f.get('volumes', [])):
                    continue
                p.pose(u, b * l / 2, yb, 90 * b, VITRAIL, teinte, lb, hb, 0 if hb > 2 else 1)
            if f.get('contreforts') and b:
                for k in range(n + 1):
                    u = -L / 2 + .3 + (L - .6) * k / max(n, 1)
                    p.boite(u - .32, u + .32, b * l / 2 - (.8 if b < 0 else 0), b * l / 2 + (.8 if b > 0 else 0), 0, he * .72, f.get('mat_contreforts', murs), 0)
        if 'cadran' in f.get('facade', []) and not f['_sud'][0]:
            b = 1 if f['_sud'][1] else -1
            p.pose(-L * .2, b * l / 2, he * .5, 90 * b, CADRAN, '#e6dcc0', .8, 1.5)
        if f.get('avant'):               # avant-corps : volume étroit devant la nef, qui porte la façade
            v = f['avant']
            p.volume(-L / 2 - v[0], -L / 2 + .3, -v[1] / 2, v[1] / 2, v[2], v[3], 'pans', murs, couv, deb * .6)
            _facade(p, f, -L / 2 - v[0], v[1], v[2], v[3], murs)
        else:
            _facade(p, f, *_plan_facade(f, L, l, he, hf), murs)
        for c in _clochers(f):
            _clocher(p, f, c, murs, couv)
        if not _clochers(f) and f.get('croix', True):
            p.croix(-L / 2, 0, hf + .5, .8)
    for q in f.get('pieces', []):
        q = [p.teinte(x) if isinstance(x, str) and x.startswith('#') else x for x in q]
        p.l.append(q)
    f.pop('_sud', None)
    return p.l


def _clochers(f):
    return ([f['clocher']] if f.get('clocher') else []) + f.get('clochers', [])


def emprise(f):
    """Rectangle [u0, u1, w0, w1] (m) qui contient murs et clochers, pour écarter le bâtiment de la carte."""
    L, l = f['nef'][:2]
    if f.get('etendue'):
        return list(f['etendue'])
    u, w = [-L / 2 - f.get('avant', [0])[0], L / 2], [-l / 2, l / 2]
    ch = f.get('chevet', ['plat'])
    if ch[0] != 'plat':
        u.append(L / 2 + ch[1])
    for v in f.get('volumes', []):
        u += v[:2]
        w += v[2:4]
    for c in _clochers(f):
        d = c['cote'] / 2
        u += [c['pos'][0] - d, c['pos'][0] + d]
        w += [c['pos'][1] - d, c['pos'][1] + d]
    return [min(u), max(u), min(w), max(w)]


def en_jeu(f, origine):
    lat, lon = origine
    return (f['place'][1] - lon) * M_LAT * math.cos(math.radians(lat)), (lat - f['place'][0]) * M_LAT


def lire_fiches(station):
    chemin = os.path.join(DOSSIER, station + '.json')
    return json.load(open(chemin, encoding='utf-8')) if os.path.exists(chemin) else {'eglises': []}


def assembler(station, origine):
    """Contenu de eglises.json."""
    palette, out = [], []
    for f in lire_fiches(station)['eglises']:
        x, z = en_jeu(f, origine)
        if f.get('relevee'):
            continue
        f = json.loads(json.dumps(f))
        r = [int(round(v * 100)) for v in emprise(f)]
        out.append({'n': f.get('nom', ''), 'c': [round(x, 2), round(z, 2)], 'a': round((f['cap'] - 90) % 360, 1),
                    'r': [r[0] - 150, r[1] + 150, r[2] - 150, r[3] + 150], 'e': pieces(f, palette)})
    return {'version': 1, 'teintes': palette, 'eglises': out}


ORIGINES = {'tignes-val-disere': (45.45188591, 6.89898136)}          # station livrée avec le moteur : domaine.json, LIEU


def origine_de(releve):
    if releve in ORIGINES:
        return releve, ORIGINES[releve]
    s = json.load(open(os.path.join(releve, 'station.json'), encoding='utf-8'))
    return s['id'], (float(s['origine']['lat']), float(s['origine']['lon']))


def ecrire(releve, sortie=None):
    station, origine = origine_de(releve)
    d = assembler(station, origine)
    sortie = sortie or os.path.join(releve, 'moteur', 'eglises.json')
    if not d['eglises']:
        print(station, ': aucune église')
        return d
    with open(sortie + '.tmp', 'w', encoding='utf-8') as s:
        json.dump(d, s, ensure_ascii=False, separators=(',', ':'))
    os.replace(sortie + '.tmp', sortie)
    print('%s : %d églises et chapelles, %d pièces, %d Ko' % (station, len(d['eglises']), sum(len(e['e']) for e in d['eglises']), os.path.getsize(sortie) >> 10))
    return d


def main(args):
    opts = dict(a[2:].split('=', 1) for a in args if a.startswith('--') and '=' in a)
    pos = [a for a in args if not a.startswith('--')]
    if pos[:1] == ['ecrire'] and len(pos) == 2:
        ecrire(pos[1], opts.get('sortie'))
    elif pos[:1] == ['recenser'] and len(pos) == 3:
        import eglises_mesure
        eglises_mesure.recenser(pos[1], pos[2])
    else:
        raise SystemExit(__doc__)


if __name__ == '__main__':
    main(sys.argv[1:])
