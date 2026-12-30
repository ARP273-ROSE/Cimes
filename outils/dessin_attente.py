#!/usr/bin/env python3
"""Dessin de l'écran de chargement (écran d'attente) : tout le décor fixe, en triangles.

    dessin_attente.py                 écrit attente_dessin.tres (moteur_cimes/ et moteur/cimes/) et outils/attente_web.jpg
    dessin_attente.py --apercu X.png [--vue x0,y0,x1,y1] [--larg 1600] [--sans-noel]     aperçu sans le jeu

Repère : 1600 × 900 (le cadre 16:9), et de la marge tout autour pour les autres écrans. Le câble, les cabines et la
neige qui tombe sont animés par moteur_cimes/ecran_attente.gd ; la géométrie de la ligne est dans attente_voie.gd.
"""
import argparse
import base64
import ctypes
import math
import subprocess
import sys
import tempfile
import zlib
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from attente_objets import *            # noqa: F401,F403
from attente_pinceau import Couche, alpha, lisse, mix, rgb
from attente_relief import LUNE, aretes, bruit, crete, facettes, grille, h3, m3, pas

ICI = Path(__file__).resolve().parents[1]
X0, X1 = -700.0, 2300.0                # marge de décor pour les écrans très larges

C_RAS = r"""
#include <math.h>
void ras(float*img,int W,int H,const float*v,const int*ix,int nt,int*idb,int base){
 for(int t=0;t<nt;t++){const float*a=v+6*ix[3*t],*b=v+6*ix[3*t+1],*c=v+6*ix[3*t+2];
  float d=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]); if(fabsf(d)<1e-9)continue;
  float x0=fminf(a[0],fminf(b[0],c[0])),x1=fmaxf(a[0],fmaxf(b[0],c[0])),y0=fminf(a[1],fminf(b[1],c[1])),y1=fmaxf(a[1],fmaxf(b[1],c[1]));
  int i0=fmaxf(0,ceilf(x0-.5f)),i1=fminf(W-1,floorf(x1-.5f)),j0=fmaxf(0,ceilf(y0-.5f)),j1=fminf(H-1,floorf(y1-.5f));
  for(int j=j0;j<=j1;j++)for(int i=i0;i<=i1;i++){float px=i+.5f,py=j+.5f;
   float w1=((px-a[0])*(c[1]-a[1])-(py-a[1])*(c[0]-a[0]))/d,w2=((b[0]-a[0])*(py-a[1])-(b[1]-a[1])*(px-a[0]))/d,w0=1-w1-w2;
   if(w0<0||w1<0||w2<0)continue;
   if(idb){idb[j*W+i]=base+t;continue;}
   float al=w0*a[5]+w1*b[5]+w2*c[5];float*p=img+3*(j*W+i);
   for(int k=0;k<3;k++){float q=w0*a[2+k]+w1*b[2+k]+w2*c[2+k];p[k]+=(q-p[k])*al;}
  }}}
"""


def _ras():
    d = Path(tempfile.mkdtemp())
    (d / 'r.c').write_text(C_RAS)
    subprocess.run(['cc', '-O3', '-shared', '-fPIC', '-o', str(d / 'r.so'), str(d / 'r.c'), '-lm'], check=True)
    return ctypes.CDLL(str(d / 'r.so'))


RAS = _ras()


# --- ciel -------------------------------------------------------------------------------------------------------------

def ciel():
    c = Couche()
    fixes = [e for e in etoiles() if not scintille(e)]
    tons = [(-1150, '#02040d'), (-300, '#040818'), (0, '#070d24'), (150, '#0c1636'), (300, '#1c2553'), (400, '#38346a'), (470, '#64497c'),
            (530, '#a0647f'), (580, '#d98a78'), (640, '#f0b184'), (1400, '#f0b184')]

    def f(x, y):
        # la lueur du couchant est plus vive à gauche, derrière la vallée
        yy = y - 34.0 * math.exp(-((x - 330.0) / 520.0) ** 2) * (0 if y < 200 else 1) + 26.0 * pas(500, 1500, x) * pas(250, 420, y)
        yy = min(yy, 1399.0)
        for (a, ca), (b, cb) in zip(tons, tons[1:]):
            if yy <= b:
                t = (yy - a) / (b - a)
                col = mix(rgb(ca), rgb(cb), t)
                break
        # voie lactée, à peine
        d = (x * 0.42 + (y - 40.0) * 0.9 - 215.0) / 120.0
        n = 0.5 + 0.5 * float(bruit(np.array(x / 90.0), np.array(y / 70.0), 4))
        v = math.exp(-d * d) * (0.35 + 0.65 * n) * (1 - float(pas(120, 360, y))) * 0.085
        g = math.exp(-((x - LUNE[0]) ** 2 + (y - LUNE[1]) ** 2) / 260.0 ** 2) * 0.10
        return tuple(min(col[k] + v * (0.75, 0.85, 1.15)[k] + g * (0.75, 0.88, 1.2)[k], 1.0) for k in range(3)) + (1.0,)
    ys = np.concatenate([np.arange(-1150, -100, 75), np.arange(-100, 680, 13), [760, 1400]])
    c.nappe(np.arange(X0, X1 + 1, 42), ys, f)
    for x, y, r, a, cr, cv, cb, _ in fixes:
        c.halo(x, y, r * 2.2, (cr, cv, cb, a), n=8, anneaux=3, dur=2.0)
    lune(c)
    return c


def lune(c):
    x, y = LUNE
    r = 41.0
    c.halo(x, y, 330, rgb('#9db4f2', 0.20), n=48, anneaux=14)
    c.halo(x, y, 120, rgb('#c9d6ff', 0.30), n=48, anneaux=12)
    # couronne pâle
    for k in range(3):
        c.halo(x, y, 78 - 6 * k, rgb('#e8edff', 0.13), n=40)
    n = 64
    bord, coeur = rgb('#d9dbe2'), rgb('#fbf8ec')
    P, C = [(x, y)], [coeur]
    for k, f in enumerate((0.35, 0.6, 0.8, 0.92, 1.0)):
        for j in range(n):
            a = j * math.tau / n
            P.append((x + r * f * math.cos(a), y + r * f * math.sin(a)))
            C.append(mix(coeur, bord, f ** 4 * 0.85 + 0.15 * max(0.0, math.cos(a - 0.6)) * f))
    T = [(0, 1 + j, 1 + (j + 1) % n) for j in range(n)]
    for k in range(4):
        a, b = 1 + k * n, 1 + (k + 1) * n
        T += [q for j in range(n) for q in ((a + j, b + j, b + (j + 1) % n), (a + j, b + (j + 1) % n, a + (j + 1) % n))]
    c.poly([(x + r * math.cos(j * math.tau / n), y + r * math.sin(j * math.tau / n)) for j in range(n)], bord)
    c.brut(np.hstack([P, np.zeros((len(P), 2)), C]), T)
    # mers : taches douces superposées
    for mx, my, mr, k in ((-14, -13, 15, .50), (-20, 2, 13, .42), (-9, 9, 11, .30), (5, -15, 10, .44), (14, -9, 9, .42), (19, 1, 7, .36),
                          (-2, -20, 9, .25), (24, -13, 4.5, .45), (-6, 21, 7, .16)):
        c.halo(x + mx, y + my, mr, rgb('#8d93a8', k), n=20, anneaux=6, dur=1.7)
    for mx, my, mr in ((3, 28, 2.4), (-24, -2, 1.7), (-13, 3, 1.8)):
        c.halo(x + mx, y + my, mr * 2.6, rgb('#ffffff', 0.55), n=14, anneaux=5)


def scintille(e):
    """Étoiles animées par le jeu : les plus vives, loin au-dessus des crêtes (elles se dessinent par-dessus le décor)."""
    return e[2] > 0.95 and e[1] < (330 if e[0] < 1000 else 40)


def etoiles():
    """[x, y, rayon, éclat, r, v, b, rythme] : posées et animées par le jeu (scintillement discret)."""
    r = np.random.default_rng(11)
    out = []
    for _ in range(900):
        x, y = r.uniform(X0, X1), r.uniform(-1140, 430)
        dl = math.hypot(x - LUNE[0], y - LUNE[1])
        if dl < 62 or r.random() > 1.0 - 0.95 * float(pas(60, 430, y)) or r.random() < 0.8 * math.exp(-(dl / 170) ** 2):
            continue
        m = r.random() ** 3.2
        t = r.random()
        col = (1.0, 0.86, 0.72) if t < 0.16 else ((0.78, 0.87, 1.0) if t < 0.55 else (1.0, 0.98, 0.94))
        out.append((x, y, 0.75 + 1.55 * m, (0.30 + 0.70 * m) * (1.0 - 0.75 * float(pas(150, 430, y))), *col, 0.5 + r.random()))
    return out


# --- montagnes --------------------------------------------------------------------------------------------------------

def _profil(X, sommets):
    xs = np.array([s[0] for s in sommets], float)
    return np.interp(X, xs, np.array([s[1] for s in sommets], float))


def chaine(c, graine, sommets, y0, dx, zmax, incl, relief, teinte, seuil=0.09, forme=0.9):
    """Chaîne lointaine : ligne de crête (sommets [x, hauteur]), contreforts qui descendent vers nous."""
    X, Z = grille(X0, X1, dx, 0, zmax, dx * 1.25, graine)
    zz = Z / zmax
    tors = bruit(X / 170.0, Z / 90.0, graine) * 34.0
    H = _profil(X + tors * 0.35, sommets)
    H = H + 9.0 * bruit(X / 27.0, Z / 50.0, graine + 1) * (1 - zz) + 2.5 * bruit(X / 14.0, Z / 20.0, graine + 2)
    cr = crete((X + tors) / 105.0, Z / 260.0, graine + 3, 4)
    H = H * (1.0 - zz ** forme) + relief * (cr - 0.62) * np.minimum(zz * 3.2, 1.0) * (1.0 - 0.45 * zz)
    facettes(c, X, Z, H, y0, incl, teinte, seuil, face=330.0, bosse=1.0, ras=RAS)


def lointains(c):
    def t1(x, y, h, n, e, creux, al):
        lit = pas(0.18, 0.72, e + 0.05 * al)
        neige = pas(0.10, 0.34, n[:, 1] + 0.0016 * (h - 60) + 0.10 * al)
        o = m3(h3('#4d4676'), h3('#6f6394'), neige)
        l = m3(h3('#85719c'), h3('#e6c9d6'), neige)
        col = m3(o, l, lit)
        return m3(col, h3('#c08a98'), 0.75 * pas(470, 610, y))
    chaine(c, 3, [(-700, 120), (-560, 190), (-430, 130), (-300, 215), (-170, 140), (-60, 180), (40, 235), (120, 178), (200, 205), (298, 296), (385, 212),
                  (440, 232), (520, 268), (610, 188), (690, 222), (765, 262), (850, 190), (930, 205), (1010, 246), (1090, 180), (1200, 220), (1400, 180),
                  (1640, 240), (1760, 180), (1900, 260), (2060, 170), (2300, 230)], 690, 11, 230, 0.42, 74, t1)
    c.nappe(np.arange(X0, X1 + 1, 60), [470, 520, 560, 600, 640, 720], lambda x, y: rgb(
        '#e0a49c', float(pas(470, 640, y)) * (0.52 + 0.20 * float(bruit(np.array(x / 210.0), np.array(y / 60.0), 9)))))

    def t2(x, y, h, n, e, creux, al):
        lit = pas(0.20, 0.70, e + 0.06 * al)
        neige = pas(0.22, 0.44, n[:, 1] + 0.0022 * (h - 95) + 0.10 * al)
        o = m3(h3('#262c57'), h3('#4a5590'), neige)
        l = m3(h3('#4c5283'), h3('#c9d4f3'), neige)
        col = m3(o, l, lit)
        return m3(col, h3('#5d5684'), 0.80 * pas(560, 690, y))
    chaine(c, 8, [(-700, 210), (-560, 270), (-420, 190), (-250, 285), (-120, 180), (-20, 215), (70, 262), (150, 190), (228, 226), (335, 300), (430, 205),
                  (520, 172), (600, 222), (700, 160), (800, 170), (900, 150), (1100, 120), (1700, 160), (1850, 250), (1990, 190), (2130, 280), (2300, 200)],
           760, 10, 230, 0.42, 92, t2)
    c.nappe(np.arange(X0, X1 + 1, 60), [560, 610, 650, 690, 760], lambda x, y: rgb(
        '#7f6f9c', float(pas(560, 700, y)) * (0.55 + 0.25 * float(bruit(np.array(x / 170.0), np.array(y / 50.0), 19)))))


def t_haute(x, y, h, n, e, creux, al):
    """Neige, glace et roche du grand massif."""
    lit = pas(0.16, 0.66, e + 0.05 * al)
    up = n[:, 1] + 0.10 * al
    neige = pas(0.30, 0.46, up - 0.10 * creux + 0.35 * pas(230, 90, y) - 0.30 * pas(430, 640, y))
    o_r, l_r = m3(h3('#141a38'), h3('#1d2347'), pas(0, 1, creux + .5)), m3(h3('#46507c'), h3('#5a6390'), pas(0, 1, creux + .5))
    o_n, l_n = m3(h3('#3c4c86'), h3('#5a6fae'), pas(-1, 1, creux)), m3(h3('#aebfe9'), h3('#f4f8ff'), pas(0.38, 0.97, e))
    col = m3(m3(o_r, l_r, lit), m3(o_n, l_n, lit), neige)
    g = _glacier(x, y)
    col = m3(col, m3(h3('#6f8ad0'), h3('#c3d8fb'), pas(0.05, 0.75, e + .10 * al)), .85 * g)
    return m3(col, h3('#2b3263'), 0.72 * pas(420, 640, y))


def massif(c):
    X, Z = grille(690, X1, 9.6, -60, 420, 11.0, 21)
    w = bruit(X / 85.0, Z / 85.0, 5) * 20.0
    w2 = bruit(X / 85.0, Z / 85.0, 6) * 20.0
    A = [([(690, 40, 30), (800, 105, 20), (905, 190, 10), (985, 250, 5), (1040, 268, 0), (1100, 338, 0), (1160, 372, 0), (1240, 470, 0), (1300, 520, 0), (1352, 602, 0), (1392, 640, 0),
           (1440, 668, 0), (1492, 630, 0), (1545, 560, 0), (1600, 540, 0), (1668, 468, 0), (1760, 500, 0), (1850, 420, 0), (1960, 450, 0), (2080, 350, 0), (2300, 300, 0)], 1.10),
         ([(1440, 668, 0), (1452, 560, 60), (1420, 440, 130), (1440, 330, 210), (1400, 200, 300), (1420, 90, 400)], 1.05),
         ([(1300, 520, 0), (1275, 400, 70), (1225, 300, 150), (1190, 190, 240), (1120, 80, 340)], 1.05),
         ([(1545, 560, 0), (1580, 440, 80), (1560, 330, 160), (1620, 200, 260), (1600, 80, 380)], 1.05),
         ([(1100, 338, 0), (1060, 235, 70), (1000, 130, 160), (960, 30, 260)], 1.05),
         ([(1760, 500, 0), (1740, 380, 90), (1780, 240, 190), (1740, 100, 320)], 1.05),
         ([(1960, 450, 0), (1990, 310, 100), (1960, 180, 210), (2000, 60, 330)], 1.05)]
    H = aretes(X + w, Z + w2 * 0.8, A)
    H += 34 * (crete((X + w) / 78.0, Z / 150.0, 31, 3) - 0.62) + 2.0 * bruit(X / 15.0, Z / 19.0, 33)
    # le glacier comble le creux entre les deux arêtes
    g = np.exp(-(((X - 1345) / 62.0) ** 2)) * pas(30, 90, Z) * (1 - pas(290, 380, Z))
    Hg = 455 - 0.95 * (Z - 40) + 3 * bruit(X / 26.0, Z / 12.0, 35)
    H = H + np.maximum(Hg - H, 0) * pas(0.15, 0.6, g)
    facettes(c, X, Z, H, 750, 0.36, t_haute, 0.07, face=300.0, ras=RAS)
    c.nappe(np.arange(640, X1 + 1, 50), [380, 450, 520, 600, 760], lambda x, y: rgb(
        '#56578c', float(pas(390, 640, y)) * float(pas(640, 860, x)) * (0.45 + 0.30 * float(bruit(np.array(x / 150.0), np.array(y / 60.0), 29)))))


def _glacier(x, y):
    """0..1 : dans la langue de glace, le long de son axe (de sous le sommet vers le bas à droite)."""
    t = np.clip(((x - 1500) * 170 + (y - 212) * 185) / (170 ** 2 + 185 ** 2), 0, 1)
    d = np.hypot(x - 1500 - 170 * t, y - 212 - 185 * t)
    return pas(1.0, .62, d / (18 + 34 * t + 5 * np.sin(x * .09)))


def crevasses(c):
    """Glacier suspendu au flanc du sommet : crevasses courtes, en travers de la pente, plus serrées à la rupture."""
    r = np.random.default_rng(12)
    for k in range(46):
        t = r.uniform(.10, .97)
        e = r.uniform(-.75, .75) * (16 + 30 * t)
        x, y = 1500 + 170 * t + e * .74, 212 + 185 * t - e * .68
        if _glacier(x, y) < .7:
            continue
        l = r.uniform(5, 13) * (.7 + .5 * t)
        tour = -.72 + .012 * e + r.uniform(-.12, .12)
        co, si = math.cos(tour), math.sin(tour)
        L = [(x + co * u * l + si * 2.2 * (u * u - 1) * -1, y + si * u * l + co * 2.2 * (1 - u * u)) for u in np.linspace(-1, 1, 7)]
        c.ligne(L[:4], .3, rgb('#2c3f82', .85), 1.9)
        c.ligne(L[3:], 1.9, rgb('#2c3f82', .85), .3)
        c.ligne([(px + .5, py + 1.3) for px, py in L[1:6]], .7, rgb('#dce8ff', .8), .3)


def t_epaule(x, y, h, n, e, creux, al):
    """Arête de la ligne : alpage enneigé, barres rocheuses, puis la pente dans l'ombre."""
    lit = pas(0.22, 0.70, e + 0.05 * al)
    neige = pas(0.34, 0.52, n[:, 1] - 0.16 * creux + 0.08 * al)
    o = m3(h3('#0f1530'), h3('#33427a'), neige)
    l = m3(h3('#39436f'), m3(h3('#93a7dc'), h3('#d6e2fd'), pas(0.45, 0.95, e + 0.05 * al)), neige)
    col = m3(o, l, lit)
    return m3(col, h3('#131a38'), 0.80 * pas(640, 800, y + 0.05 * (x - 700)))


CRETE_LIGNE = [(-700, 120), (-500, 170), (-300, 150), (-120, 190), (40, 205), (90, 212), (345, 212), (420, 206), (520, 232), (620, 262), (700, 296), (742, 304), (800, 304), (850, 330), (930, 372),
               (1010, 430), (1080, 490), (1130, 512), (1168, 556), (1186, 562), (1400, 562), (1440, 540), (1500, 505), (1560, 480), (1700, 420), (1900, 380), (2100, 300), (2300, 320)]


def epaule(c):
    X, Z = grille(X0, X1, 10.0, 0, 330, 12.0, 41)
    zz = Z / 330.0
    tors = bruit(X / 120.0, Z / 70.0, 43) * 26
    pl = np.maximum(pas(70, 110, X) * (1 - pas(350, 400, X)), np.maximum(pas(1165, 1185, X) * (1 - pas(1400, 1430, X)), pas(735, 750, X) * (1 - pas(792, 806, X))))
    H = _profil(X + 0.3 * tors * (1 - pl), CRETE_LIGNE)
    H += (8 * bruit(X / 34.0, Z / 40.0, 44) + 2.5 * bruit(X / 14.0, Z / 17.0, 45)) * (1 - 0.95 * pl * (1 - pas(20, 45, Z)))
    cr = crete((X + tors + 0.35 * Z) / 150.0, Z / 330.0, 46, 3)
    H = H * (1 - pas(0.02, 1.15, zz)) + 150 * (cr - 0.60) * pas(16, 120, Z) * (1 - 0.4 * zz)
    facettes(c, X, Z, H, 900, 0.40, t_epaule, 0.07, face=300.0, ras=RAS, bas=806.0)


# --- aperçu, écriture ----------------------------------------------------------------------------------------------------

def couches():
    fond_ciel = ciel()
    fond = Couche()
    lointains(fond)
    massif(fond)
    crevasses(fond)
    epaule(fond)
    d = {'ciel': fond_ciel, 'relief': fond}
    d.update(objets())
    return d


def apercu(d, sortie, vue, larg, noel):
    from PIL import Image
    x0, y0, x1, y1 = vue
    k = larg / (x1 - x0)
    W, H = int(larg), int((y1 - y0) * k)
    img = np.zeros((H, W, 3), np.float32)

    def pose(co, x=0.0, y=0.0, e=1.0):
        v, i = co.tout() if isinstance(co, Couche) else co
        if not len(v):
            return
        p = np.zeros((len(v), 6), np.float32)
        p[:, 0] = (v[:, 0] * e + x - x0) * k + v[:, 2]
        p[:, 1] = (v[:, 1] * e + y - y0) * k + v[:, 3]
        p[:, 2:] = v[:, 4:]
        ix = np.ascontiguousarray(i, np.int32)
        RAS.ras(img.ctypes.data_as(ctypes.c_void_p), W, H, p.ctypes.data_as(ctypes.c_void_p), ix.ctypes.data_as(ctypes.c_void_p), len(ix), None, 0)
    composer(d, pose, noel)
    im = Image.fromarray((np.clip(img, 0, 1) * 255 + np.random.default_rng(1).random(img.shape)).clip(0, 255).astype(np.uint8))
    im.save(sortie, **({'quality': 82, 'optimize': True, 'progressive': True} if str(sortie).endswith('.jpg') else {}))


def composer(d, pose, noel):
    """L'ordre du jeu, au départ : notre cabine au quai du bas, l'autre au quai du haut."""
    import json
    cables = json.loads((ICI / 'outils' / 'attente_cables.json').read_text())
    def points(liste):
        e = Couche()
        for x, y, r, a, cr, cv, cb, _ in liste:
            e.halo(x, y, r * 2.4, (cr, cv, cb, a), n=10, anneaux=4, dur=2.0)
        return e

    def roue(nom, x, y, e=1.0):
        pose(d[nom], x, y, e)
        pose(d[nom + '_bras'], x, y, e)

    def brins(k):
        """Porteur et tracteur au départ, relevés dans le jeu (banc_attente.gd --cables=outils/attente_cables.json)."""
        g = Couche()
        for nom, large, col in (('tracteur', 1.0, '#1a2140'), ('porteur', 2.0, '#131830')):
            g.ligne([(x + k * LOIN[0], y + k * LOIN[1]) for x, y in cables[nom][k]], large, rgb(col))
        pose(g)

    def chariot(x, y, tour=0.0):
        for g_ in GALETS:
            for s in (-g_, g_):
                roue('galet', x + s * math.cos(tour) + R_GALET * math.sin(tour), y + s * math.sin(tour) - R_GALET * math.cos(tour))
        g = Couche()
        for nom, lieux in (('paire', (-20.4, -6.8, 6.8, 20.4)), ('balancier', (-13.6, 13.6)), ('chassis', (0,))):
            v, i = d[nom].tout()
            for l in lieux:
                w = v.copy()
                w[:, 0] += l
                co, si = math.cos(tour), math.sin(tour)
                w[:, 0], w[:, 1] = x + w[:, 0] * co - w[:, 1] * si, y + w[:, 0] * si + w[:, 1] * co
                g.brut(w, i)
        pose(g)
        pose(d['cabine'], x, y, CAISSE)
    for nom in ('ciel', points([e for e in etoiles() if scintille(e)]), 'relief', 'fond_gares'):
        pose(d[nom] if isinstance(nom, str) else nom)
    for k in (1, 0):
        for x, y in (DEV_BAS[k], DEV_HAUT[k]):
            roue('deviation', x + k * LOIN[0], y + k * LOIN[1])
    roue('poulie', *MOTRICE)
    roue('poulie', *TENDEUR)
    brins(1)
    chariot(1240 + LOIN[0], 257 + LOIN[1])
    for k, nom in ((1, 'milieu'), (0, 'milieu_pres')):
        pose(d[nom])
        for (x, y), R, angles in ((PYLONE, RAYON_PYLONE, GALETS_PYLONE), (SABOT_HAUT, RAYON_HAUT, GALETS_HAUT)):
            r = R - SOUS_SABOT - DEMI_TRACTEUR - R_SUPPORT
            for a in angles:
                roue('galet', x + k * LOIN[0] + r * math.sin(a), y + k * LOIN[1] + R - r * math.cos(a), R_SUPPORT / R_GALET)
    brins(0)
    chariot(*cables['chariot'])
    pose(d['facades'])
    pose(d['avant'])
    if noel:
        pose(d['noel'])
        pose(points(ampoules()))


def ecrire(d):
    """Une ressource Godot dont la métadonnée « donnees » porte tout : en-tête JSON, puis, par couche, sommets (2 réels),
    attributs (couleur 8 bits + direction de frange, 2 réels) et indices — le format des surfaces du moteur, prêt à
    monter dans la carte graphique sans boucle de script. Compacté (zlib), en base 64."""
    import json
    tampon, tete = b'', {'couches': {}, 'etoiles': [], 'ampoules': []}
    for nom, co in d.items():
        v, i = co.tout()
        v = v.copy()
        pas_xy = 8 if nom in ('ciel', 'relief', 'avant') else 64
        v[:, :2] = np.round(v[:, :2] * pas_xy) / pas_xy
        v[:, 2:4] = np.round(v[:, 2:4] * 16) / 16
        # sommets identiques fusionnés
        cle = np.hstack([v[:, :4], np.round(np.clip(v[:, 4:], 0, 1) * 255)]).astype(np.float32)
        u, inv = np.unique(cle, axis=0, return_inverse=True)
        ordre = np.full(len(u), len(cle), np.int64)
        np.minimum.at(ordre, inv.ravel(), np.arange(len(cle)))
        rang = np.argsort(ordre)
        place = np.empty_like(rang)
        place[rang] = np.arange(len(u))
        u, i = u[rang], place[inv.ravel()][i]
        i = i[(i[:, 0] != i[:, 1]) & (i[:, 1] != i[:, 2]) & (i[:, 0] != i[:, 2])]
        att = np.zeros(len(u), np.dtype([('c', 'u1', 4), ('uv', '<f4', 2)]))
        att['c'], att['uv'] = u[:, 4:].astype(np.uint8), u[:, 2:4]
        parts = [u[:, :2].astype('<f4').tobytes(), att.tobytes(), i.astype('<u2' if len(u) <= 65535 else '<u4').tobytes()]
        tete['couches'][nom] = {'n': len(u), 'ni': int(i.size), 'debut': len(tampon), 'tailles': [len(p) for p in parts],
                                'boite': [float(q) for q in (*u[:, :2].min(0), *(u[:, :2].max(0) - u[:, :2].min(0)))]}
        tampon += b''.join(parts)
        print(f"{nom:10s} {len(u):7d} sommets gardés")
    tete['etoiles'] = [[round(float(q), 3) for q in e] for e in etoiles() if scintille(e)]
    tete['ampoules'] = [[round(float(q), 3) for q in e] for e in ampoules()]
    j = json.dumps(tete, separators=(',', ':')).encode()
    j += b' ' * (-len(j) % 4)
    brut = len(j).to_bytes(4, 'little') + j + tampon
    z = zlib.compress(brut, 9)
    texte = ('[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/taille = %d\nmetadata/donnees = PackedByteArray("%s")\n'
             % (len(brut), base64.b64encode(z).decode()))
    for dossier in ('moteur_cimes', 'moteur/cimes'):
        (ICI / dossier / 'attente_dessin.tres').write_text(texte)
    print(f"brut {len(brut) / 1e6:.1f} Mo, compacté {len(z) / 1e3:.0f} ko")


if __name__ == '__main__':
    a = argparse.ArgumentParser()
    a.add_argument('--apercu')
    a.add_argument('--vue', default='0,0,1600,900')
    a.add_argument('--larg', type=float, default=1600)
    a.add_argument('--sans-noel', action='store_true')
    q = a.parse_args()
    d = couches()
    for nom, co in d.items():
        v, i = co.tout()
        print(f"{nom:10s} {len(v):7d} sommets {len(i):7d} triangles")
    if q.apercu:
        apercu(d, q.apercu, [float(x) for x in q.vue.split(',')], q.larg, not q.sans_noel)
    else:
        ecrire(d)
        # image d'attente de la page web, avant que le moteur ne démarre (outils/exporter_web.sh)
        apercu(d, ICI / 'outils' / 'attente_web.jpg', (0, 26, 1600, 926), 1600, False)
