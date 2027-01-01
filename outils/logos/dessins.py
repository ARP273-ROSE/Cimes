"""Les logos des remontées, redessinés à la main d'après ce qu'on voit sur les photos des reportages (numéros dans
outils/logos_remontees.json). Repère : hauteur 100, largeur donnée. `@logo(nom, largeur)` ; couleurs réglables pour les
versions blanches posées sur les caisses sombres.
"""
import math

from plume import arc, lisse

LOGOS: dict = {}
BLANC, NOIR = "#f4f5f6", "#17181b"


def logo(cle: str, largeur: float, **variantes):
    def deco(f):
        LOGOS[cle] = (largeur, f, {})
        for v, reglages in variantes.items():
            LOGOS[f"{cle}_{v}"] = (largeur, f, reglages)
        return f
    return deco


# ---------------------------------------------------------------- Tignes, Val d'Isère
# corps, serre et queue (moitié gauche, l'autre en miroir) ; les ailes sont faites de six rémiges séparées
AIGLE = [(50, 12), (43, 20), (42, 30), (35, 27), (32, 24), (32, 58), (38, 60), (40, 63), (33, 61), (28, 63), (20, 62), (26, 66), (18, 72),
         (27, 70), (25, 79), (32, 72), (35, 78), (38, 69), (45, 68), (43, 74), (47, 74), (42, 82), (47, 81), (44, 89), (47, 89), (50, 99)]


@logo("valdisere_aigle", 100, blanc={"c": BLANC}, noir={"c": NOIR})
def aigle(p, c="#c8202f", x=0, y=0, e=1.0):
    m = lambda q: [(x + u * e, y + v * e) for u, v in q]
    p.poly(m(AIGLE + [(100 - u, v) for u, v in reversed(AIGLE)]), c)
    for i in range(6):
        h0, h1 = 7 + 9 * i, 13.6 + 9 * i
        g = lambda h: 1 + (h - 7) * .47
        dedans = 21 if i == 0 else 34
        plume = [(g(h0), h0), (dedans, h0 + 1.5), (36, h1 + 9 if i == 0 else h0 + 2), (36, h1 + 3), (g(h1), h1)]
        p.poly(m(plume), c)
        p.poly(m([(100 - u, v) for u, v in plume]), c)
    # tête tournée vers la gauche, bec
    p.poly(m([(57, 24), (57, 14), (53, 8), (46, 7), (40, 11), (38, 17), (43, 15), (43, 24)]), c)


@logo("valdisere", 150, blanc={"c": BLANC}, noir={"c": NOIR})
def valdisere(p, c="#c8202f"):
    aigle(p, c, 43, 1, .64)
    p.serif("Val d'Isère", 75, 97, 21, c, 146, plein=.155, fin=.04, ancre="c")


@logo("valdisere_ligne", 400, blanc={"c": BLANC}, noir={"c": NOIR})
def valdisere_ligne(p, c="#c8202f"):
    aigle(p, c, 0, 2, .96)
    p.serif("Val d'Isère", 108, 74, 42, c, 288, plein=.155, fin=.04)


@logo("valdisere_telepheriques", 112)
def vi_tele(p):
    p.rect(0, 0, 112, 100, "#b3232f")
    aigle(p, BLANC, 43, 15, .26)
    p.serif("Val d'Isère", 56, 61, 13.8, BLANC, 97, plein=.155, fin=.045, ancre="c")
    p.rect(8, 66.5, 104, 67.4, BLANC)
    p.texte("TELEPHERIQUES", 56, 81, 7.4, BLANC, 90, "droit", esp=1.6, ancre="c")


@logo("tignes", 330, blanc={"c": BLANC})
def tignes(p, c="#d8232a", y=0, h=100):
    # lettres hautes et serrées, coupées d'un filet clair au tiers haut
    x = 4
    b = y + h - 4
    for car, l in (("T", 58), ("I", 22), ("G", 58), ("N", 60), ("E", 52), ("S", 56)):
        p.texte(car, x, b, h - 8, c, l - 4, gras=5)
        x += l
    p.d.rectangle([0, (y + h * .36) * p.k, p.l * p.k, (y + h * .40) * p.k], fill=(255, 255, 255, 0))


@logo("stgm_ligne", 190)
def stgm_ligne(p, c="#23262b"):
    # bandeau de la gare des Lanches : sigle et petit rond bleu à la vague
    p.texte("STGM", 2, 84, 62, c, 118, gras=3)
    p.rond(158, 52, 30, "#1d55a8")
    p.poly([(129, 58), (150, 44), (160, 56), (187, 54), (184, 66), (174, 77), (158, 82), (142, 77), (132, 67)], "white")


@logo("stgm", 100)
def stgm(p, c="#d8232a", b="#1d55a8"):
    # vignette arrondie cerclée de rouge : vague de neige sur ciel bleu, sigle rouge dessous (plaque des sièges des Lanches)
    k = p.k
    p.d.rounded_rectangle([3 * k, 3 * k, 97 * k, 97 * k], 22 * k, fill="white", outline=c, width=max(1, round(1.5 * k)))
    p.d.rounded_rectangle([12 * k, 8 * k, 88 * k, 62 * k], 18 * k, fill=b)
    p.d.polygon([(x * k, y * k) for x, y in ((10, 64), (54, 34), (62, 40), (64, 50), (72, 57), (90, 56), (90, 66), (10, 66))], fill="white")
    p.texte("STGM", 18, 86, 20, c, 64, gras=1)


@logo("tignes_killy", 230, blanc={"c": BLANC})
def tignes_killy(p, c="#d8232a"):
    x = 18
    for car, l in (("T", 34), ("I", 14), ("G", 36), ("N", 37), ("E", 32), ("S", 34)):
        p.texte(car, x, 60, 56, c, l - 3, gras=4)
        x += l + 1
    p.d.rectangle([0, 24 * p.k, p.l * p.k, 26 * p.k], fill=(255, 255, 255, 0))
    p.texte("espace killy", 115, 90, 23, BLANC if c != BLANC else c, 190, ancre="c")


@logo("tignes_carre", 100)
def tignes_carre(p):
    p.rect(0, 0, 100, 100, "#1d3f6e")
    p.poly(lisse([(0, 62), (22, 34), (46, 22), (66, 30), (74, 48), (100, 58)]) + [(100, 100), (0, 100)], BLANC)
    p.rect(0, 64, 100, 100, "#17181b")
    p.texte("TIGNES", 50, 92, 22, "#d8232a", 90, ancre="c", gras=2)


# ---------------------------------------------------------------- Les 3 Vallées
def _trois(p, x, y, e, gris, bleu, rouge):
    t = lisse([(2, 17), (12, 5), (28, 3), (38, 12), (34, 26), (22, 38), (36, 46), (42, 60), (36, 78), (20, 90), (2, 90), (-14, 80)], n=8)
    n = len(t)
    ep = [1.5 + 10.5 * min(1, i / 14, (n - 1 - i) / 16) for i in range(n)]
    q = [(x + a * e, y + b * e) for a, b in t]
    p.trait(q, [w * e for w in ep], gris)
    p.trait(q[:26], [w * e * 1.02 for w in ep[:26]], bleu)
    p.trait(q[70:], [w * e * 1.02 for w in ep[70:]], rouge)


@logo("3vallees", 270, blanc={"c": BLANC, "g": BLANC}, blanc_uni={"c": BLANC, "g": BLANC, "b": BLANC, "r": BLANC})
def v3(p, c="#3b3f46", g="#75797f", b="#1c62ae", r="#d42a2e"):
    _trois(p, 84, 2, .98, g, b, r)
    p.texte("Les", 2, 66, 36, c, 62, "droit", .22, 4)
    p.texte("vallées", 128, 66, 34, c, 136, "droit", .22, 4)
    p.texte("savoie france", 132, 86, 12, c, 92, "droit", .22, 1)


@logo("valthorens_v", 100, blanc={"f": BLANC, "c": "#7d1a2b"}, fil={"f": None})
def vt_v(p, f="#8a1c30", c=BLANC, x=0, e=1.0):
    if f:
        p.rond(x + 50 * e, 50 * e, 49 * e, f)
    else:
        p.anneau(x + 50 * e, 50 * e, 45 * e, 5 * e, c)
    # V plume et barre du T
    p.poly([(x + a * e, b * e) for a, b in lisse([(25, 32), (36, 28), (40, 48), (46, 78), (40, 80), (31, 54)], True)], c)
    p.poly([(x + a * e, b * e) for a, b in [(41, 79), (46, 79), (69, 33), (79, 33), (81, 26), (50, 26), (47, 33), (58, 33)]], c)


@logo("valthorens", 370, blanc={"t": BLANC, "f": None}, blanc_plein={"t": BLANC})
def valthorens(p, t="#33363c", f="#8a1c30"):
    vt_v(p, f, BLANC, 0, 1.0)
    p.texte("Val Thorens", 114, 66, 41, t, 248, "droit", .2, 4)
    p.texte("2300 m", 362, 90, 12, t, 50, "gras", .2, ancre="d", esp=1)


@logo("valthorens_colonne", 118)
def valthorens_colonne(p, c=BLANC):
    # cabines bleues de Péclet : cercle au trait, nom dessous, « Les 3 Vallées »
    vt_v(p, None, c, 35, .48)
    p.texte("Val Thorens", 57, 72, 19, c, 112, "droit", .2, 1.8, ancre="c")
    p.texte("2300 m", 59, 82, 5, c, 32, "gras", .1, ancre="c", esp=1)
    p.texte("Les 3 Vallées", 59, 97, 7.5, c, 42, "gras", .15, ancre="c")


@logo("eau_d_olle", 200)
def eau_d_olle(p, c=BLANC):
    p.texte("Eau d'Olle", 4, 46, 30, c, 142, "droit", 0, 2)
    p.texte("Express", 4, 88, 30, c, 112, "droit", 0, 2)
    # trois virgules, comme deux traces de ski
    for d, e in ((0, 7), (15, 5), (27, 3.5)):
        p.trait(lisse([(166 + d * .6, 96 - d * .5), (176 + d * .8, 70), (170 + d * .9, 40 + d * .4)]), e, c)


@logo("setam", 200, blanc={"c": BLANC})
def setam(p, c="#3b3f46"):
    p.texte("SETAM", 6, 92, 84, c, 176, "gras", .2, 3)
    for y in (24, 42, 60, 78):
        p.d.rectangle([0, y * p.k, p.l * p.k, (y + 3) * p.k], fill=(255, 255, 255, 0))


def _fleur(p, cx, cy, r, c):
    for i in range(8):
        a = math.radians(45 * i)
        for d, k in ((1.0, .30), (.62, .16)):
            q = [(0, 0), (r * d * .5, r * k), (r * d, 0), (r * d * .5, -r * k)]
            f = [(cx + u * math.cos(a + (.39 if d < 1 else 0)) - v * math.sin(a + (.39 if d < 1 else 0)),
                  cy + u * math.sin(a + (.39 if d < 1 else 0)) + v * math.cos(a + (.39 if d < 1 else 0))) for u, v in q]
            p.trait(f + [f[0]], r * .075, c)
    p.rond(cx, cy, r * .12, c)


@logo("orelle", 210, blanc={"c": BLANC})
def orelle(p, c="#33363c"):
    p.texte("Orelle", 2, 68, 42, c, 104, "droit", 0, 6)
    _fleur(p, 160, 50, 47, c)


@logo("orelle_3v", 420, blanc={"c": BLANC})
def orelle_3v(p, c="#33363c"):
    orelle(p, c)
    p.rect(222, 10, 224, 90, c)
    _trois(p, 288, 22, .62, c, c, c)
    p.texte("Les", 238, 64, 22, c, 38, "droit", .22, 3)
    p.texte("vallées", 316, 64, 21, c, 86, "droit", .22, 3)


def _meribel_v(p, x, y, e):
    for dy, c in ((0, "#2b4a94"), (20, BLANC), (40, "#d2232f")):
        p.poly([(x + a * e, y + (b + dy) * e) for a, b in [(2, 8), (46, 36), (90, 8), (90, 27), (46, 56), (2, 27)]], c)


@logo("meribel_v", 92)
def meribel_v(p):
    _meribel_v(p, 0, 0, 1.0)


@logo("meribel_pile", 110, noir={"c": "#22304e"})
def meribel_pile(p, c=BLANC):
    # chevron au-dessus du nom : cabines de la Tougnète (blanc) et du Mont Vallon (sombre)
    for y, t in ((2, "#26468f"), (20, "#f2f4f6"), (38, "#d6232b")):
        p.poly([(20, y), (55, y + 22), (90, y), (90, y + 18), (55, y + 40), (20, y + 18)], t)
    p.texte("MÉRIBEL", 55, 97, 18, c, 104, "gras", ancre="c")


@logo("meribel_coeur", 110, noir={"c": NOIR})
def meribel_coeur(p, c=BLANC):
    # « I (cœur en chevron) MÉRIBEL » des gares en bois (Saulire Express)
    p.rect(12, 6, 21, 62, c)
    p.poly([(30, 4), (52, 4), (62, 16), (72, 4), (96, 4), (96, 20), (62, 62), (30, 20)], "#3aa7c9")
    p.poly([(38, 12), (50, 12), (62, 27), (75, 12), (88, 12), (62, 44)], BLANC)
    p.poly([(62, 27), (75, 12), (88, 12), (88, 17), (62, 50), (54, 40)], "#d2427a")
    p.texte("MÉRIBEL", 55, 94, 22, c, 104, "gras", ancre="c")


@logo("meribel", 270, noir={"t": "#20304f"})
def meribel(p, t=BLANC):
    _meribel_v(p, 0, 4, .92)
    p.texte("MÉRIBEL", 96, 58, 38, t, 168, "gras", 0, 2)
    p.texte("cœur des 3 vallées", 97, 80, 13, t, 150, "gras")


@logo("meribel_3v", 480)
def meribel_3v(p):
    meribel(p)
    p.rect(280, 12, 282, 88, BLANC)
    _trois(p, 348, 20, .64, BLANC, BLANC, BLANC)
    p.texte("Les", 296, 63, 23, BLANC, 40, "droit", .22, 3)
    p.texte("vallées", 378, 63, 22, BLANC, 92, "droit", .22, 3)


def _flocon_courchevel(p, cx, cy, r, bleu, rouge):
    # soleil-flocon : demi-disque rouge à droite, bleu à gauche, étoile à huit branches réservée en blanc
    p.poly(arc(cx, cy, r, r, 100, 260), bleu)
    p.poly(arc(cx, cy, r, r, -80, 80), rouge)
    for i in range(8):
        a = math.radians(45 * i + 10)
        p.trait([(cx, cy), (cx + r * 1.12 * math.cos(a), cy + r * 1.12 * math.sin(a))], r * .16, BLANC)
        for s in (-1, 1):
            m = (cx + r * .62 * math.cos(a), cy + r * .62 * math.sin(a))
            p.trait([m, (m[0] + r * .3 * math.cos(a + s * .8), m[1] + r * .3 * math.sin(a + s * .8))], r * .09, BLANC)


@logo("courchevel", 190, blanc={"t": BLANC})
def courchevel(p, t="#23386b"):
    _flocon_courchevel(p, 95, 32, 28, "#23386b", "#b9322f")
    p.texte("COURCHEVEL", 95, 83, 16, t, 186, "gras", 0, 1.5, ancre="c", esp=6)
    p.texte("SAVOIE · FRANCE", 95, 98, 7.5, t, 176, "droit", ancre="c", esp=5)


@logo("s3v", 210, blanc={"c": BLANC})
def s3v(p, c="#5f666e"):
    for i in range(3):
        x = 62 + 30 * i
        p.trait(lisse([(x - 24, 12), (x - 8, 34), (x, 52), (x + 10, 34), (x + 28, 10)]), 7, c)
    p.texte("Société des Trois Vallées", 105, 88, 16, c, 204, "gras", .2, ancre="c")


@logo("menuires", 330, blanc={"c": BLANC, "s": BLANC})
def menuires(p, c="#b52b31", s="#5b6f86"):
    p.texte("LES", 2, 34, 18, c, 36, "gras", 0)
    p.texte("Menuires", 34, 88, 58, c, 214, "droit", 0, 4)
    # voile : une aile rouge, une aile ardoise
    p.poly(lisse([(262, 90), (290, 60), (300, 18), (312, 44), (306, 74), (282, 90)], True), c)
    p.poly(lisse([(256, 74), (274, 48), (296, 10), (286, 52), (268, 78)], True), s)


@logo("menuires_m", 440, noir={"c": "#33363c", "f": BLANC})
def menuires_m(p, c=BLANC, f="#34383e"):
    p.rond(50, 50, 48, c)
    p.trait(lisse([(24, 74), (30, 40), (38, 28), (48, 46), (50, 66), (52, 46), (62, 28), (70, 40), (76, 74)]), 7, f)
    p.trait([(38, 30), (62, 74)], 4, f)
    p.trait([(62, 30), (38, 74)], 4, f)
    p.texte("friendlyMenuires", 112, 68, 38, c, 322, "gras")


@logo("saint_martin", 230, blanc={"c": BLANC, "s": BLANC, "f": "#1f7f98"})
def saint_martin(p, c="#16384c", s="#2f9db4", f=BLANC):
    p.rect(76, 0, 124, 46, s)
    p.poly(lisse([(84, 40), (90, 22), (104, 10), (118, 14), (112, 22), (100, 24), (106, 36), (96, 44)], True), f)
    p.trait([(78, 44), (122, 30)], 3, f)
    p.texte("Saint Martin", 2, 76, 24, c, 212, "gras")
    p.texte("de Belleville", 2, 97, 15, s, 212, "droit", esp=2)


@logo("la_tania", 200)
def la_tania(p, c="#cf3a31"):
    p.trait([(52, 52), (84, 18), (98, 34), (116, 6), (156, 50)], [3, 6, 4, 7, 3], "#8b8f94")
    p.texte("LA TANIA", 100, 92, 34, c, 194, "droit", 0, 3, ancre="c")


# ---------------------------------------------------------------- Constructeurs
@logo("poma", 290, blanc={"c": BLANC, "j": BLANC})
def poma(p, c="#1c4a9c", j="#f2c50f"):
    p.texte("POMA", 4, 92, 48, c, 190, "gras", .22, 6)
    p.poly([(104, 34), (232, 14), (288, 2), (226, 36), (198, 60), (208, 32), (150, 34)], j)
    p.poly([(212, 30), (250, 22), (214, 50)], j)


def _marque_d(p, x, y, e, c, i):
    """Carré au rond coupé d'un filet, avec le D en réserve ; e : côté."""
    p.rect(x, y, x + e, y + e, c)
    cx, cy = x + e * .50, y + e * .50
    p.rond(cx, cy, e * .435, i)
    p.rect(x + e * .275, y + e * .10, x + e * .315, y + e * .90, c)
    p.poly([(cx - e * .015, cy - e * .225)] + arc(cx, cy, e * .24, e * .225, 90, -90) + [(cx - e * .015, cy + e * .225)], c)


@logo("doppelmayr", 400, texte={"f": None, "c": "#0b3a8c"}, blanc={"f": None})
def doppelmayr(p, f="#0b3a93", c="#ffffff"):
    if f:
        p.rect(0, 0, 400, 100, f)
    _marque_d(p, 16, 17, 67, c, f or ("#0b3a93" if c != "#0b3a8c" else "#ffffff"))
    p.texte("Doppelmayr", 91, 84, 34, c, 290, "droit", 0, .8)


@logo("doppelmayr_garaventa", 266)
def dopp_gara(p):
    f = "#0b3a93"
    p.rect(0, 0, 266, 100, f)
    p.rect(0, 48.6, 266, 51.4, BLANC)
    _marque_d(p, 7, 7, 34, BLANC, f)
    p.texte("Doppelmayr", 44, 41, 17, BLANC, 138, "droit", 0, .5)
    # demi-roue à rayons
    p.poly(arc(112, 79, 21, 21, 180, 360), BLANC)
    p.poly(arc(112, 79, 14.5, 14.5, 180, 360), f)
    for a in (-60, -20, 20, 60):
        b = math.radians(a - 90)
        p.trait([(112, 79), (112 + 17 * math.cos(b), 79 + 17 * math.sin(b))], 3, BLANC, False)
    p.poly(arc(112, 79, 6.5, 6.5, 180, 360), BLANC)
    p.texte("GARAVENTA", 112, 96.5, 13.5, BLANC, 116, "gras", ancre="c", gras=1)


@logo("leitner", 260, blanc={"c": BLANC})
def leitner(p, c="#10357c"):
    p.texte("LEITNER", 4, 62, 54, c, 246, "gras", 0, 5)
    p.texte("ropeways", 252, 92, 20, c, 150, "droit", ancre="d", esp=2)


@logo("mnd_bartholet", 330, blanc={"c": BLANC, "g": BLANC})
def bartholet(p, c="#14306a", g="#5c6a7c"):
    p.poly([(96, 14), (122, 2), (118, 12), (136, 8), (110, 22)], c)
    p.texte("MND", 92, 46, 24, c, 56, "gras")
    p.texte("ROPEWAYS", 156, 46, 24, g, 168, "droit")
    p.rect(2, 56, 44, 98, "#d8232a")
    p.rect(19, 62, 27, 92, "#ffffff")
    p.rect(8, 73, 38, 81, "#ffffff")
    p.texte("BARTHOLET", 52, 97, 40, c, 274, "gras")


@logo("sigma", 220, blanc={"c": BLANC})
def sigma(p, c="#8a9096"):
    p.texte("SIGMA", 6, 80, 60, c, 206, "gras", .1, esp=4)


# ---------------------------------------------------------------- Les Arcs, La Plagne
def _bonnet(p, x, y, e, r="#dc2a30", n=NOIR, lunettes=True):
    p.rond(x + 30 * e, y + 8 * e, 9 * e, r)
    p.poly([(x + a * e, y + b * e) for a, b in lisse([(4, 72), (10, 40), (20, 20), (30, 14), (40, 20), (50, 40), (56, 72)]) + [(56, 82), (4, 82)]], r)
    if lunettes:
        p.poly([(x + a * e, y + b * e) for a, b in lisse([(3, 84), (28, 85), (24, 100), (10, 100)], True)], n)
        p.poly([(x + a * e, y + b * e) for a, b in lisse([(57, 84), (32, 85), (36, 100), (50, 100)], True)], n)
        p.rect(x + 2 * e, y + 82 * e, x + 58 * e, y + 87 * e, n)
        for cx in (17, 43):
            p.trait([(x + (cx - 5) * e, y + 92 * e), (x + (cx + 5) * e, y + 92 * e)], 1.6 * e, BLANC)
            p.trait([(x + cx * e, y + 87 * e), (x + cx * e, y + 97 * e)], 1.6 * e, BLANC)
        p.trait([(x + a * e, y + b * e) for a, b in lisse([(20, 106), (30, 111), (40, 106)])], 3 * e, r)


@logo("plagne_ancien", 100, blanc={"n": BLANC})
def plagne_ancien(p, n=NOIR):
    _bonnet(p, 32, 0, .60, n=NOIR)
    p.texte("la Plagne", 50, 85, 17, n, 96, "gras", 0, .8, ancre="c")
    p.texte("Paradiski", 3, 99, 9.5, n, 62, "droit")


@logo("plagne", 150, rouge={"c": "#c9252c"})
def plagne(p, c=BLANC):
    # massif au trait, bonnet et lunettes à la cime
    p.trait([(4, 92), (38, 50), (48, 60), (62, 34)], 5, c, False)
    p.trait([(88, 26), (146, 62)], 5, c, False)
    _bonnet(p, 60, 2, .40, c, c, False)
    p.rect(57, 37, 88, 39.5, c)
    for a in (59, 74):
        p.poly(lisse([(a, 39), (a + 13, 39), (a + 10, 48), (a + 3, 48)], True), c)
    p.texte("LA PLAGNE", 88, 80, 17, c, 104, "gras", ancre="c")
    p.texte("Paradiski", 88, 95, 10, c, 50, "droit", ancre="c")


@logo("plagne_ligne", 290, noir={"c": "#23284a"})
def plagne_ligne(p, c=BLANC):
    # nom à gauche, bonnet et lunettes d'une seule couleur à droite (cabines du Vanoise Express, livrée 2022)
    p.texte("LA PLAGNE", 4, 90, 24, c, 208, "droit", gras=.8, esp=3)
    p.rond(257, 6, 6, c)
    p.poly(lisse([(234, 66), (239, 38), (248, 18), (257, 11), (266, 18), (275, 38), (280, 66)]), c)
    p.rect(231, 70, 283, 74, c)
    for x in (244, 270):
        p.poly(lisse([(x - 12, 79), (x + 11, 79), (x + 8, 92), (x - 9, 92)], True), c)


@logo("live3000", 130)
def live3000(p, c=BLANC):
    s = [(6, 96), (36, 46), (46, 60), (78, 4), (90, 44), (98, 38), (126, 96)]
    p.trait(s + [s[0]], 3.5, c)
    for i in range(1, 7):
        y = 96 - 11 * i
        g = 6 + (96 - y) * .62
        d = 126 - (96 - y) * .47
        if y > 62:
            p.trait([(g, y), (d, y)], 1.6, c, False)
        else:
            p.trait([(max(46, g + 6 * (i - 3)), y), (d, y)], 1.6, c, False)
    for a, b in ((36, 46), (78, 4), (98, 38)):
        for q in (-18, -6, 8, 20):
            p.trait([(a, b), (a + q, min(96, b + 60))], 1.6, c, False)
    p.texte("LIVE3000", 66, 90, 20, c, 96, "gras", 0, 2, ancre="c", contour=("#2a2f38", 2.5))


@logo("paradiski", 270, blanc={"c": BLANC})
def paradiski(p, c="#2b2e34"):
    _flocon(p, 46, 48, 40, c)
    p.texte("paradiski", 74, 82, 42, c, 184, "gras", .2, 1)


@logo("paradiski_2022", 340, noir={"c": "#1d2030"})
def paradiski_2022(p, c=BLANC):
    p.texte("Paradiski", 4, 97, 49, c, 278, "droit", gras=3)
    # flocon fin : six branches à boules et petites barbes, anneau au milieu
    x, y, r = 308, 30, 28
    for i in range(6):
        a = math.radians(60 * i + 25)
        m = lambda d, t=0.0: (x + d * math.cos(a) - t * math.sin(a), y + d * math.sin(a) + t * math.cos(a))
        p.trait([m(9), m(r - 2)], 3.2, c, False)
        p.rond(*m(r - 3), 3.2, c)
        p.trait([m(20, 7), m(14), m(20, -7)], 2.6, c, False)
    p.anneau(x, y, 9.5, 3, c)


@logo("vanoise_picto", 100)
def vanoise_picto(p, c=BLANC):
    # benne à deux étages au trait, sous son bras en V (fronton du Vanoise Express)
    p.trait([(40, 4), (28, 38)], 4, c, False)
    p.trait([(60, 4), (72, 38)], 4, c, False)
    p.trait(lisse([(50, 2), (50, 38)]), 3, c, False)
    p.trait([(28, 38), (72, 38), (92, 90), (88, 96), (12, 96), (8, 90), (28, 38)], 5, c)
    p.trait([(18, 65), (82, 65)], 4, c, False)
    p.trait([(43, 38), (38, 96)], 3.4, c, False)
    p.trait([(57, 38), (62, 96)], 3.4, c, False)


def _flocon(p, cx, cy, r, c):
    for i in range(6):
        a = math.radians(60 * i + 30)
        p.trait([(cx, cy), (cx + r * math.cos(a), cy + r * math.sin(a))], r * .30, c)
        p.rond(cx + r * .92 * math.cos(a), cy + r * .92 * math.sin(a), r * .19, c)
    p.rond(cx, cy, r * .42, c)
    p.rond(cx, cy, r * .14, "#8a9096")


def _triangle_arcs(p, x, y, e, c):
    # triangle fait de petits triangles, base arrondie
    A, B, C = (50, 4), (96, 86), (4, 86)
    q = lambda a, b, t: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
    m = lambda z: (x + z[0] * e, y + z[1] * e)
    bas = lisse([B, (74, 95), (50, 97), (26, 95), C])
    p.trait([m(z) for z in [A] + bas + [A]], 6 * e, c)
    for t in (1 / 3, 2 / 3):
        p.trait([m(q(A, B, t)), m(q(A, C, t))], 5 * e, c, False)
        p.trait([m(q(A, B, t)), m((4 + 92 * t, 95))], 5 * e, c, False)
        p.trait([m(q(A, C, t)), m((96 - 92 * t, 95))], 5 * e, c, False)


@logo("arcs_ancien", 330)
def arcs_ancien(p):
    _triangle_arcs(p, 2, 2, .96, "#d13a30")
    p.texte("Les Arcs", 108, 58, 48, "#1b3e8f", 216, "gras", .15, 3)
    p.texte("BOURG SAINT MAURICE", 106, 88, 19, "#1b3e8f", 216, "gras", .1)


@logo("arcs", 120, rouge={"c": "#c93a31"}, noir={"c": NOIR})
def arcs(p, c=BLANC):
    _triangle_arcs(p, 37, 0, .46, c)
    p.texte("LES ARCS", 60, 74, 20, c, 116, "gras", 0, 1, ancre="c")
    p.texte("Paradiski", 116, 94, 13, c, 60, "droit", ancre="d")


@logo("peisey", 210, noir={"c": NOIR})
def peisey(p, c=BLANC):
    p.texte("PEISEY", 134, 46, 24, c, 82, "gras", ancre="d")
    p.texte("VALLANDRY", 134, 76, 24, c, 130, "gras", ancre="d")
    p.trait(lisse([(172, 88), (146, 56), (142, 30), (156, 16), (174, 28), (184, 46), (198, 34), (200, 18), (186, 10), (172, 24), (156, 60)]), 8, c)
    p.trait(lisse([(172, 88), (196, 60), (204, 40)]), 8, c)
    p.texte("Paradiski", 134, 96, 12, c, 56, "droit", ancre="d")


def _nom_seul(cle, texte, l, c=BLANC, h=70, **o):
    LOGOS[cle] = (l, lambda p, c=c: p.texte(texte, l / 2 - 3 * o.get("pente", 0), 84, h, c, l - 14, ancre="c", **o), {})


_nom_seul("villaroger", "VILLAROGER", 700, esp=22, pente=.1, h=78)
_nom_seul("transarc", "TRANSARC", 620, esp=24, h=78)
_nom_seul("vallandry", "VALLANDRY", 640, esp=22, h=78)
_nom_seul("huez_express", "HUEZ Express", 500, gras=3)
_nom_seul("matterhorn_express", "MATTERHORN-EXPRESS", 560, h=80, gras=5)
_nom_seul("riffelberg_express", "RIFFELBERG-EXPRESS", 660, h=78, gras=4)
_nom_seul("vaujany_jaune", "VAUJANY", 960, c="#e8c61a", h=74, gras=6, pente=.05, contour=("#3f4a1c", 3))
_nom_seul("cervinia_web", "www.cervinia.it", 520, c="#2f6fb7", h=62)
_nom_seul("zermatt_web", "matterhornparadise.ch", 760, h=60, nom="droit")


# ---------------------------------------------------------------- Oisans
def _deux(p, x, y, e, c):
    t = lisse([(17, 34), (20, 16), (34, 9), (48, 18), (47, 36), (34, 54), (20, 70), (12, 84)], n=8)
    n = len(t)
    p.trait([(x + a * e, y + b * e) for a, b in t], [(10 + 9 * math.sin(math.pi * min(1, i / (n * .75)))) * e for i in range(n)], c)
    p.rond(x + 18 * e, y + 32 * e, 11 * e, c)
    p.poly([(x + a * e, y + b * e) for a, b in lisse([(4, 90), (14, 76), (32, 78), (48, 82), (60, 74), (60, 90), (48, 98), (28, 94), (8, 98)], True)], c)


@logo("2alpes", 290, couleur={"c": "#38597f", "d": "#dc3a2e"})
def alpes2(p, c=BLANC, d=BLANC):
    p.texte("les", 2, 66, 44, c, 70, "rond")
    _deux(p, 76, 0, 1.0, d)
    p.texte("alpes", 142, 66, 44, c, 144, "rond")


@logo("2alpes_3600", 290)
def alpes2_3600(p):
    alpes2(p, "#38597f", "#dc3a2e")
    p.texte("3600", 284, 96, 20, "#dc3a2e", 60, "gras", ancre="d")


@logo("2alpes_aeon", 290)
def alpes2_aeon(p):
    q = lambda a: a * .66
    p.texte("les", 40, 44, 29, BLANC, 48, "rond")
    _deux(p, 90, 0, .66, BLANC)
    p.texte("alpes", 134, 44, 29, BLANC, 98, "rond")
    p.poly([(146, 68), (240, 68), (230, 98), (136, 98)], BLANC)
    p.texte("AEON", 188, 91, 15, "#2c3038", 62, "droit", ancre="c", esp=3)


@logo("alpe_huez", 190)
def alpe_huez(p, c=BLANC):
    p.trait(arc(100, 46, 84, 40, -150, 165, 60), [1.5 + 4 * math.sin(math.pi * k / 60) for k in range(61)], c)
    # marmotte rouge à la place du point
    p.galet([(44, 36), (46, 16), (56, 8), (66, 16), (68, 36), (56, 40)], "#c9323a")
    p.rond(56, 18, 7, "#f2d9b8")
    p.rond(53, 17, 1.6, NOIR)
    p.rond(59, 17, 1.6, NOIR)
    p.texte("alpe d'huez", 98, 66, 30, c, 172, "rond", ancre="c")
    p.texte("L'Île au soleil", 100, 82, 10, c, 80, "gras", .2, ancre="c")


@logo("alpe_huez_aeon", 250, noir={"c": NOIR})
def alpe_huez_aeon(p, c=BLANC):
    p.texte("alpe", 4, 60, 40, c, 100, "gras", ancre="g")
    p.texte("huez", 146, 60, 40, c, 100, "gras", ancre="g")
    p.rect(110, 41, 140, 47, c)
    p.rect(122, 29, 128, 59, c)
    p.poly([(178, 74), (246, 74), (240, 98), (172, 98)], c)
    p.texte("AEON", 209, 93, 14, "#7a5a3a", 50, "gras", ancre="c")


@logo("alpe_huez_carre", 100)
def huez_carre(p, f="#22262c", c=BLANC):
    p.rect(0, 0, 100, 100, c)
    p.rect(5, 5, 95, 95, f)
    p.texte("a", 18, 78, 58, c, 34, "rond")
    p.texte("h", 50, 78, 58, c, 34, "rond")


@logo("huez_flocons", 180)
def huez_barres(p):
    for i, c in enumerate(("#cf3232", "#f0c419", "#5b3fa0")):
        x = 6 + 48 * i
        p.trait([(x + 8, 84), (x + 62, 18)], 18, c)
        p.trait([(x + 8, 84), (x + 62, 18)], 3, BLANC, False)


@logo("pic_blanc_3330", 610)
def pic_blanc(p):
    p.texte("PIC BLANC 3330 m", 299, 86, 73, "#b9c0c4", 580, "gras", .12, ancre="c")


@logo("oz_vaujany", 290, blanc={"r": BLANC, "b": BLANC})
def oz_vaujany(p, r="#c4304a", b="#1f6a94"):
    p.texte("Oz", 4, 56, 44, r, 60, "rond")
    p.trait(lisse([(74, 60), (92, 46), (98, 26), (92, 8)]), 7, b)
    p.trait(lisse([(86, 66), (106, 52), (112, 34), (108, 20)]), 5, b)
    p.texte("Vaujany", 122, 56, 44, r, 164, "rond")
    p.texte("ALPE D'HUEZ GRAND DOMAINE", 145, 92, 17, b, 280, "gras", ancre="c")


@logo("vaujany", 230, blanc={"c": BLANC, "j": BLANC})
def vaujany(p, c="#23307c", j="#efc41c"):
    p.trait(lisse([(8, 14), (22, 40), (34, 64), (50, 34), (72, 6)]), 9, c)
    p.texte("AU", 52, 64, 40, c, 66, "gras", .1)
    p.texte("ANY", 134, 64, 40, c, 92, "gras", .1)
    p.trait([(122, 26), (120, 70), (110, 80)], 9, c)
    for k in range(9):
        a = math.radians(-170 + 20 * k)
        p.trait([(123 + 7 * math.cos(a), 16 + 7 * math.sin(a)), (123 + 15 * math.cos(a), 16 + 15 * math.sin(a))], 2.5, j)
    p.rond(123, 16, 6, j)
    p.texte("1250 - 3330 m", 6, 92, 13, c, 80, "droit", .2)
    p.texte("Station village", 224, 92, 15, c, 110, "droit", .2, ancre="d")


@logo("oz", 130)
def oz(p):
    p.rect(0, 0, 130, 100, "#1c4fb0")
    p.serif("OZ", 65, 80, 60, BLANC, 104, ancre="c", plein=.17)


@logo("oz_montagne", 100)
def oz_montagne(p):
    p.rect(0, 0, 100, 100, BLANC)
    p.poly([(10, 0), (70, 0), (10, 90)], "#1c4fb0")
    p.poly([(88, 10), (88, 88), (26, 88)], "#22965a")
    p.trait([(18, 96), (80, 4)], 6, "#d23a34", False)


# ---------------------------------------------------------------- Portes du Soleil
@logo("le_pleney", 420)
def le_pleney(p, c=BLANC):
    p.texte("Le Pléney", 210, 76, 66, c, 404, "gras", ancre="c")


@logo("portes_soleil", 330, blanc={"c": BLANC})
def portes_soleil(p, c="#1f1f22"):
    p.trait([(112, 30), (126, 26), (134, 14), (142, 18), (152, 6), (160, 12), (172, 4), (184, 12), (196, 10), (206, 20), (218, 18), (234, 30)], 2.4, c)
    p.texte("Portes du", 4, 68, 32, c, 172, "gras", .2)
    p.texte("oleil", 232, 68, 32, c, 92, "gras", .2)
    s = lisse([(232, 28), (218, 22), (202, 30), (200, 44), (214, 56), (226, 68), (222, 84), (202, 94), (172, 92), (140, 82)], n=8)
    n = len(s)
    ep = [3 + 10 * math.sin(math.pi * min(1, i / (n * .8))) if i < n * .8 else 3 for i in range(n)]
    p.trait(s, ep, c)
    p.trait([(a + 1.5, b - 1) for a, b in s[4:22]], 3, "#2a4fa0")
    b = s[46:]
    p.trait(b, [9 * (1 - i / len(b)) + 1 for i in range(len(b))], "#c92a30")
    p.rect(211, 81, 213.5, 90, BLANC)
    p.rect(207.7, 84.3, 216.8, 86.8, BLANC)


@logo("avoriaz", 220, blanc={"c": BLANC})
def avoriaz(p, c=NOIR):
    p.trait([(78, 24), (104, 18), (122, 8), (134, 14), (150, 2), (166, 12), (196, 18), (214, 16)], [1, 3, 4, 3, 5, 3, 3, 1], c)
    p.serif("A", -4, 74, 52, c, 52)
    p.serif("VORIAZ", 42, 74, 40, c, 176)
    p.texte("1800", 122, 98, 17, c, 118, "gras", ancre="c", esp=10)


@logo("morzine", 220, blanc={"c": BLANC, "g": BLANC})
def morzine(p, c="#26282c", g="#7d8288"):
    p.trait([(16, 40), (34, 8), (44, 22), (56, 2), (76, 34)], [2, 5, 3, 5, 2], g)
    p.serif("M", 0, 72, 52, c, 62)
    p.serif("ORZINE", 58, 72, 40, c, 160)
    p.texte("Portes du Soleil", 214, 95, 14, c, 118, "gras", .2, ancre="d")


@logo("les_gets", 180, blanc={"b": BLANC})
def les_gets(p, b="#2450a8"):
    j = "#f4c81d"
    for k in range(16):
        a = math.radians(22.5 * k)
        p.trait([(78 + 18 * math.cos(a), 30 + 18 * math.sin(a)), (78 + 29 * math.cos(a), 30 + 29 * math.sin(a))], 5, j)
    p.rond(78, 30, 21, j)
    p.rond(71, 27, 2.6, NOIR)
    p.rond(85, 27, 2.6, NOIR)
    p.trait(lisse([(68, 36), (78, 42), (88, 36)]), 2.2, NOIR)
    p.texte("LES", 4, 94, 40, b, 66, "gras", .15, 4)
    p.texte("GETS", 72, 94, 50, b, 100, "gras", .15, 4)


def _ecrit(p, chemins, e, c, x=0, y=0, k=1.0):
    for q in chemins:
        p.trait([(x + a * k, y + b * k) for a, b in lisse(q, n=8)], e * k, c)


CHATEL = [[(40, 40), (28, 32), (12, 40), (6, 58), (16, 70), (36, 62)], [(62, 6), (52, 40), (44, 70), (52, 46), (66, 40), (68, 54), (62, 68), (72, 66)],
          [(104, 42), (90, 38), (78, 52), (80, 68), (94, 64), (104, 44), (98, 66), (108, 66)], [(82, 26), (94, 14), (104, 26)],
          [(130, 14), (122, 44), (116, 66), (128, 66)], [(108, 34), (142, 32)], [(140, 54), (158, 46), (156, 36), (142, 42), (138, 60), (150, 68), (164, 60)],
          [(186, 4), (176, 40), (170, 66), (180, 68), (190, 60)]]


@logo("chatel", 196, rouge={"c": "#d0333a", "f": BLANC}, blanc={"f": None})
def chatel(p, c=BLANC, f="#1f86c8"):
    if f:
        _ecrit(p, CHATEL, 21, f, 2, 12, .96)
    _ecrit(p, CHATEL, 11, c, 2, 12, .96)


@logo("champery", 220)
def champery(p):
    p.rond(92, 18, 18, "#c8332c")
    p.rond(93, 19, 13, NOIR)
    p.rond(94, 19, 8.5, "#2aa79b")
    ch = [[(40, 36), (24, 34), (8, 54), (6, 72), (20, 78), (38, 68)], [(48, 30), (44, 54), (42, 74), (52, 56), (60, 60), (60, 76)],
          [(84, 58), (72, 56), (66, 70), (76, 76), (84, 60), (88, 76)], [(94, 58), (94, 76), (102, 60), (106, 76), (114, 60), (120, 74)],
          [(128, 58), (126, 96)], [(128, 62), (140, 56), (144, 68), (130, 76)], [(150, 68), (164, 62), (158, 54), (150, 64), (156, 76), (168, 72)],
          [(174, 58), (174, 76), (178, 62), (188, 58)], [(192, 56), (198, 72)], [(210, 54), (202, 76), (190, 96)]]
    _ecrit(p, ch, 3.6, NOIR)
    p.trait([(158, 48), (184, 40)], 5, "#c8332c")


@logo("champery_planachaux", 230)
def champ_plan(p):
    p.texte("Champéry", 6, 46, 34, BLANC, 180, "gras")
    p.texte("Planachaux", 6, 90, 34, BLANC, 216, "gras")


# ---------------------------------------------------------------- Praz de Lys, Lioran, Sancy
@logo("praz_de_lys", 220)
def praz_de_lys(p, b="#2c62c4"):
    j, v = "#f3e01e", "#57b947"
    p.poly([(56, 14), (138, 4), (146, 34), (118, 50), (64, 44)], "#4fd3dc")
    p.trait([(52, 52), (72, 30), (92, 46), (124, 44), (160, 50)], [2, 6, 5, 4, 2], v)
    for k in range(9):
        a = math.radians(40 * k + 12)
        p.trait([(104 + 17 * math.cos(a), 26 + 17 * math.sin(a)), (104 + 29 * math.cos(a), 26 + 29 * math.sin(a))], 4.5, j)
    p.rond(104, 26, 13, j)
    p.serif("Praz de Lys", 2, 83, 23, b, 108)
    p.serif("Sommand", 118, 83, 23, b, 100)


@logo("lioran", 170, nom={"seul": True})
def lioran(p, seul=False):
    b = "#1f4f9a"
    if not seul:
        p.rect(0, 0, 170, 100, "#e8edf0", 3)
        p.poly([(0, 66)] + lisse([(0, 66), (40, 58), (90, 66), (170, 54)]) + [(170, 100), (0, 100)], "#6fb543")
        p.poly(lisse([(22, 8), (12, 22), (18, 40), (30, 46), (24, 30), (36, 22), (48, 26), (40, 10)], True), "#17181b")
        p.trait(lisse([(38, 12), (56, 4), (70, 16)]), 4, "#17181b")
        p.rect(118, 78, 162, 92, "#d0312d", 2)
        p.texte("CANTAL", 140, 89, 7.5, BLANC, 36, "gras", ancre="c")
    p.texte("le lioran", 88, 60, 34, b, 150, "rond", ancre="c", contour=(BLANC, 2.5))


@logo("lioran_ligne", 230)
def lioran_ligne(p):
    p.texte("le lioran", 115, 74, 58, "#1f4f9a", 220, "rond", ancre="c")


def _depuis(x0, y0, e):
    """Points relevés sur un agrandissement → repère du logo."""
    return lambda q: [((x - x0) / e, (y - y0) / e) for x, y in q]


@logo("mont_dore", 134)
def mont_dore(p, c=BLANC):
    r = _depuis(816, 205, 2.07)
    # crête jaune-vert en M
    crete = [(884, 278), (888, 258), (915, 222), (930, 232), (945, 240), (985, 207), (1008, 218), (1026, 242), (1000, 254), (984, 243), (962, 256),
             (945, 262), (928, 254), (908, 268)]
    p.poly(lisse(r(crete), True), c)
    p.poly(lisse(r([(955 + (x - 955) * .90, 243 + (y - 243) * .82) for x, y in crete]), True), "#c9d84a")
    p.trait(lisse(r([(900, 258), (920, 236), (945, 249), (985, 218), (1008, 236)])), 2.2, "#eef08c")
    # goutte verte à gauche, goutte rouge à droite
    for g, t in (([(855, 300), (872, 289), (900, 296), (916, 315), (919, 335), (890, 328), (866, 317)], "#2f9e5b"),
                 ([(982, 304), (996, 274), (1020, 252), (1050, 254), (1040, 272), (1012, 290)], "#c9474a")):
        cx, cy = sum(x for x, _ in g) / len(g), sum(y for _, y in g) / len(g)
        p.poly(lisse(r(g), True), c)
        p.poly(lisse(r([(cx + (x - cx) * .80, cy + (y - cy) * .74) for x, y in g]), True), t)
    # personnage blanc bleuté : tête ronde, étoile à cinq branches
    corps = [(906, 290), (930, 294), (955, 262), (966, 268), (966, 296), (990, 314), (984, 323), (960, 318), (938, 345), (930, 340), (936, 314), (908, 300)]
    p.poly(lisse(r(corps), True), c)
    p.poly(lisse(r([(948 + (x - 948) * .74, 304 + (y - 304) * .74) for x, y in corps]), True), "#9cc4ea")
    x, y = r([(935, 278)])[0]
    p.rond(x, y, 5.0, c)
    p.rond(x, y, 3.4, "#9cc4ea")
    p.texte("LE MONT-DORE", 67, 84, 13.2, c, 130, "gras", ancre="c", gras=.5)
    p.texte("Où la vie prend des couleurs", 67, 97, 8, c, 126, "droit", .25, gras=.4, ancre="c")


@logo("mont_dore_noir", 470)
def mont_dore_noir(p):
    # lettres très grasses aux angles ronds, larges ; le jaune est celui de la caisse
    p.texte("LE MONT-DORE", 235, 84, 64, "#141416", 446, "gras", ancre="c", gras=13, esp=9)


@logo("super_besse", 104)
def super_besse(p):
    r = _depuis(36, 80, 5.2)
    b, o, j = "#2a63c0", "#e8872a", "#f2c437"
    # coque bleue du haut : liseré blanc, éclats de côté, deux traces de ski blanches
    p.poly(lisse(r([(204, 318), (218, 258), (262, 204), (250, 260), (232, 316)]), True), BLANC)
    p.poly(lisse(r([(212, 308), (224, 262), (248, 226), (238, 270), (226, 308)]), True), b)
    p.poly(lisse(r([(420, 82), (452, 112), (464, 165), (446, 246), (418, 240), (440, 160)]), True), BLANC)
    p.poly(lisse(r([(430, 98), (450, 128), (456, 168), (444, 226), (436, 220), (446, 160)]), True), "#6f9fdc")
    haut = lisse(r([(236, 314), (262, 218), (330, 130), (404, 82)])) + lisse(r([(404, 82), (444, 140), (436, 232), (408, 306)])) + r([(320, 294)])
    p.poly(haut, BLANC)
    p.poly(lisse(r([(246, 302), (270, 222), (334, 140), (402, 92)])) + lisse(r([(402, 92), (434, 144), (426, 230), (402, 296)])) + r([(320, 284)]), b)
    p.poly(lisse(r([(268, 298), (320, 214), (380, 142)])) + lisse(r([(380, 142), (344, 216), (302, 292)])), BLANC)
    p.poly(lisse(r([(326, 288), (368, 210), (410, 122)])) + lisse(r([(410, 122), (394, 210), (358, 290)])), BLANC)
    # flocon jaune
    x, y = r([(290, 162)])[0]
    for ep, c in ((3.6, BLANC), (1.8, j)):
        for i in range(3):
            a = math.radians(30 + 60 * i)
            p.trait([(x - 5.8 * math.cos(a), y - 5.8 * math.sin(a)), (x + 5.8 * math.cos(a), y + 5.8 * math.sin(a))], ep, c)
    # coque orange du bas : montagne enneigée, soleil
    p.poly(lisse(r([(152, 498), (142, 545), (172, 602), (190, 590), (166, 545)]), True), BLANC)
    bas = lambda e: [(270 + (u - 270) * e, 485 + (v - 485) * e) for u, v in [(200, 386), (180, 460), (164, 545), (206, 594), (292, 552), (352, 460), (368, 388), (290, 398)]]
    p.poly(r(bas(1.0)[:1]) + lisse(r(bas(1.0)[1:7])) + r(bas(1.0)[7:]), BLANC)
    p.poly(r(bas(.91)[:1]) + lisse(r(bas(.91)[1:7])) + r(bas(.91)[7:]), o)
    p.poly(r([(176, 540), (206, 492), (222, 452), (240, 418), (258, 428), (248, 462), (252, 490), (242, 518), (262, 530), (296, 526), (256, 560), (206, 588), (180, 562)]), BLANC)
    p.poly(lisse(r([(182, 556), (200, 544), (214, 552), (210, 574), (200, 584)]), True), "#a8763a")
    x, y = r([(372, 384)])[0]
    for ray, c in ((9.4, BLANC), (8.2, j)):
        p.poly([(x + ray * (1 if i % 2 else .58) * math.cos(math.pi * i / 9), y + ray * (1 if i % 2 else .58) * math.sin(math.pi * i / 9)) for i in range(18)], c)
    # nom sur une ligne, lettres fines et espacées
    p.texte("Besse", 1, 54.5, 7.6, "#3d8fe0", 32, "droit", gras=.7, esp=.8)
    p.texte("Super", 37.5, 54.5, 8.2, "#ee6a2c", 32, "droit", gras=.8, esp=.8, contour=("#1c1c22", .5))
    p.texte("Besse", 103, 54.5, 7.6, "#3d8fe0", 31, "droit", gras=.7, esp=.8, ancre="d")


# ---------------------------------------------------------------- Vallée de Chamonix, Courmayeur
def _fleches(p, cx, cy, r, c, e=.13):
    # quatre flèches montantes en losange
    for dx, dy in ((0, -.42), (-.42, .08), (.42, .08), (0, .52)):
        x, y = cx + dx * r, cy + dy * r
        p.trait([(x, y + .30 * r), (x, y - .22 * r)], e * r, c, False)
        p.trait([(x - .24 * r, y + .02 * r), (x, y - .24 * r), (x + .24 * r, y + .02 * r)], e * r, c)


@logo("mont_blanc_rond", 100, gris={"c": "#5a6068"}, blanc={"c": BLANC})
def mb_rond(p, c="#c9ced2"):
    p.anneau(50, 50, 45, 7, c)
    _fleches(p, 50, 50, 40, c, .16)


@logo("compagnie_mont_blanc", 104)
def cmb(p, c="#c9dce8", f="#1f5b86"):
    e = lisse([(50, 0), (92, 6), (104, 26), (96, 60), (76, 88), (52, 100), (28, 88), (8, 60), (0, 26), (12, 6)], True, 8)
    m = lambda k: [(52 + (a - 52) * k, 48 + (b - 48) * k) for a, b in e]
    p.poly(e, c)
    p.poly(m(.94), f)
    p.poly(m(.87), c)
    p.texte("COMPAGNIE DU", 52, 26, 8.5, f, 72, "gras", ancre="c")
    p.texte("MONT BLANC", 52, 40, 8.5, f, 68, "gras", ancre="c")
    p.anneau(52, 67, 19, 3, f)
    _fleches(p, 52, 67, 17, f, .15)


@logo("chamonix", 110, blanc={"c": BLANC, "b": BLANC, "s": BLANC})
def chamonix(p, c="#c4163a", b="#17375e", s="#1c6194"):
    p.poly([(10, 0), (96, 0), (96, 62)] + lisse([(100, 66), (82, 50), (66, 38), (44, 35), (24, 42), (4, 54)]) + [(10, 48)], s)
    p.texte("chamonix", 55, 86, 22, c, 106, "gras", 0, 1.5, ancre="c")
    p.texte("MONT - BLANC", 55, 99, 8, b, 104, "gras", ancre="c", esp=2)


@logo("chamonix_panoramic", 150)
def cham_pano(p):
    p.rond(75, 16, 15, BLANC)
    p.anneau(75, 16, 12, 1.6, "#c93a3a")
    p.poly([(66, 23), (73, 10), (77, 15), (80, 11), (85, 23)], "#4b6f9a")
    p.texte("CHAMONIX", 75, 58, 22, BLANC, 144, "gras", ancre="c")
    p.rect(0, 64, 150, 100, "#c8242c")
    p.texte("PANORAMIC", 75, 80, 13, BLANC, 120, "droit", ancre="c", esp=8)
    p.texte("MONT-BLANC", 75, 95, 9.5, BLANC, 78, "gras", ancre="c")


@logo("les_houches", 220)
def les_houches(p, c="#7e2b35"):
    p.rect(0, 0, 220, 100, "#dcdfe2")
    p.trait([(82, 36), (110, 8), (124, 26), (140, 10), (168, 36)], [2, 5, 3, 5, 2], "#6f9cc4")
    p.texte("Les", 8, 72, 20, c, 32, "gras")
    p.texte("Houches", 42, 72, 40, c, 168, "gras")
    p.texte("Vallée de Chamonix - Mont-Blanc", 110, 91, 10, "#5a5f66", 190, "droit", ancre="c")


@logo("houches_bandeau", 230)
def houches_bandeau(p):
    for i, c in enumerate(("#e8edf0", "#4f9fd0", "#3aa66a", "#d23a8a", "#6b4aa0")):
        p.rect(3 + 45 * i, 6, 44 + 45 * i, 94, c)
    p.trait([(6, 74), (40, 38), (58, 60), (92, 26), (118, 62), (150, 34), (186, 66), (222, 40)], 5, BLANC)


@logo("cabine_picto", 72)
def cabine_picto(p, f=BLANC, c=NOIR):
    p.rect(0, 0, 72, 100, f)
    p.trait([(6, 30), (66, 12)], 4, c, False)
    p.trait([(36, 22), (36, 44)], 4, c, False)
    p.rect(18, 42, 54, 86, c, 8)
    p.rect(24, 48, 34, 66, f, 2)
    p.rect(38, 48, 48, 66, f, 2)


@logo("vallorcine_balme", 100)
def balme(p):
    p.rond(50, 50, 49, "#57347f")
    p.rond(50, 50, 40, "#d98ab4")
    p.poly([(16, 66), (38, 32), (50, 48), (62, 26), (84, 66)], BLANC)
    p.texte("BALME", 50, 84, 13, BLANC, 46, "gras", ancre="c")


@logo("courmayeur", 210, noir={"c": NOIR})
def courmayeur(p, c=BLANC):
    p.trait(arc(56, 52, 44, 44, 180, 300, 30), 7, c)
    p.poly([(18, 66), (40, 36), (50, 48), (62, 30), (98, 66), (74, 66), (62, 50), (52, 64), (42, 52), (32, 66)], c)
    p.poly([(56, 6), (76, 2), (82, 22), (62, 26)], "#ecc53a")
    p.texte("mont blanc", 206, 58, 17, c, 104, "gras", ancre="d")
    p.texte("COURMAYEUR", 4, 97, 28, c, 202, "gras", 0, 2)


@logo("skyway", 300, blanc={"c": BLANC, "d": BLANC})
def skyway(p, c="#38a6d4", d="#3f6f86"):
    x = 6
    s = [[(38, 26), (14, 24), (10, 38), (36, 46), (32, 60), (8, 58)], [(54, 6), (54, 60)], [(82, 24), (58, 42), (84, 60)],
         [(96, 24), (112, 58)], [(128, 24), (108, 78)], [(140, 24), (152, 58), (166, 28), (180, 58), (192, 24)],
         [(232, 32), (216, 24), (204, 42), (216, 59), (232, 46)], [(233, 24), (233, 60)], [(248, 24), (264, 58)], [(282, 24), (260, 78)]]
    for q in s:
        p.trait([(x + a, b) for a, b in q], 8, c)
    p.texte("MONTE BIANCO", 150, 98, 15, d, 210, "droit", ancre="c", esp=10)


# ---------------------------------------------------------------- Zermatt, Cervinia
CERVIN = [[(4, 96), (24, 62), (34, 58), (46, 22), (54, 4), (66, 14), (72, 40), (84, 62), (104, 96)], [(4, 96), (40, 82), (52, 60), (34, 58)],
          [(46, 22), (58, 34), (52, 60), (72, 74), (104, 96)], [(58, 34), (72, 40)], [(24, 96), (52, 86), (72, 96)]]


def _cervin(p, x, y, e, c, w=5):
    for q in CERVIN:
        p.trait([(x + a * e, y + b * e) for a, b in q], w * e, c)


@logo("matterhorn", 108, bleu={"c": "#2f5f86"})
def matterhorn_m(p, c=BLANC):
    _cervin(p, 0, 0, 1.0, c, 6)


@logo("matterhorn_paradise", 440, bleu={"c": "#2f6290", "d": "#6b9cc4"})
def matterhorn_paradise(p, c=BLANC, d=BLANC):
    _cervin(p, 4, 0, 1.0, c, 5)
    p.texte("MATTERHORN", 124, 52, 40, c, 308, "gras", esp=6)
    p.texte("SKI PARADISE", 124, 92, 28, d, 308, "droit", esp=14)


@logo("zermatt_bergbahnen", 440)
def zbag(p, c=BLANC):
    _cervin(p, 4, 0, 1.0, c, 5)
    p.texte("MATTERHORN", 124, 52, 40, c, 308, "gras", esp=6)
    p.texte("ZERMATT BERGBAHNEN", 124, 90, 24, c, 308, "droit", esp=4)


@logo("zermatt", 116)
def zermatt(p):
    p.poly([(4, 30), (40, 18), (58, 2), (76, 18), (112, 30), (104, 74), (58, 98), (12, 74)], "#173d6e")
    p.texte("ZERMATT", 58, 54, 18, BLANC, 92, "gras", ancre="c")
    p.texte("MATTERHORN", 58, 70, 9, BLANC, 78, "gras", ancre="c")
    p.poly([(46, 80), (70, 80), (58, 92)], "#d0312d")


@logo("gornergrat", 480)
def gornergrat(p):
    p.texte("GORNERGRAT", 242, 86, 72, "#4b2413", 464, "gras", ancre="c", esp=6)
    p.texte("GORNERGRAT", 240, 83, 72, "#d9dcde", 464, "gras", ancre="c", esp=6)


@logo("cervinia", 140)
def cervinia(p):
    b = "#3f86c6"
    p.trait(lisse([(18, 44), (36, 26), (50, 14), (62, 2), (74, 12), (92, 26), (122, 42)]), [2] * 20 + [4] * 41, b)
    _ecrit(p, [[(66, 32), (50, 30), (40, 42), (50, 50), (64, 46)], [(66, 44), (76, 40), (72, 48), (82, 48)], [(88, 40), (86, 50), (92, 42), (100, 40)], [(100, 40), (104, 50), (112, 40)]], 2.4, b)
    p.rect(26, 53, 116, 90, "#233f86")
    p.texte("CERVINIA", 71, 69, 12, BLANC, 82, "gras", ancre="c")
    p.texte("VALTOURNENCHE", 71, 86, 11, BLANC, 84, "gras", ancre="c")
    p.texte("www.cervinia.it", 71, 99, 7, "#233f86", 74, "droit", ancre="c")


@logo("cervino", 330)
def cervino(p):
    p.rect(0, 34, 44, 60, "#b8323c")
    p.rect(290, 34, 330, 60, "#b8323c")
    p.texte("CERVINO", 167, 70, 44, "#33363c", 232, "gras", .2, ancre="c")


@logo("cime_bianche", 200)
def cime_bianche(p):
    p.poly([(0, 38), (52, 2), (80, 22), (118, 0), (200, 38), (200, 43), (0, 43)], "#2f66b8")
    p.texte("CIME BIANCHE", 100, 74, 24, "#2f66b8", 194, "gras", .1, ancre="c")
    p.texte("VALTOURNENCHE", 100, 96, 16, "#2f66b8", 180, "gras", .1, ancre="c")


# ---------------------------------------------------------------- Jungfrau, Aletsch
def _croix(p, x, y, c, r="#d8232a"):
    p.rect(x, y, x + c, y + c, r)
    p.rect(x + c * .41, y + c * .18, x + c * .59, y + c * .82, "#ffffff")
    p.rect(x + c * .18, y + c * .41, x + c * .82, y + c * .59, "#ffffff")


@logo("eiger_express", 420, noir={"c": "#2a2d32"})
def eiger_express(p, c=BLANC):
    p.texte("Eiger", 4, 74, 54, c, 150, "rond")
    _croix(p, 172, 28, 44)
    p.texte("Express", 230, 74, 54, c, 184, "rond")


@logo("jungfrau", 330, noir={"c": "#2a2d32"})
def jungfrau(p, c=BLANC):
    p.texte("Jungfrau", 4, 76, 60, c, 262, "rond")
    _croix(p, 280, 32, 44)


@logo("mannlichen", 330, rouge={"c": "#c9252c", "g": "#5c6066"})
def mannlichen(p, c=BLANC, g=BLANC):
    p.trait([(4, 58), (28, 16), (42, 34), (52, 20), (64, 58)], [3, 8, 6, 8, 5], c)
    p.trait([(28, 16), (60, 6)], 5, c)
    p.texte("ännlichenbahn", 68, 58, 40, c, 256, "rond", .15)
    p.texte("GRINDELWALD", 306, 90, 18, g, 190, "droit", ancre="d", esp=6)
    _croix(p, 312, 74, 14)


@logo("grindelwald", 330)
def grindelwald(p):
    p.rect(0, 0, 330, 100, "#17130f")
    p.texte("Grindelwald", 165, 64, 44, "#f0d8a0", 308, "rond", ancre="c")
    p.poly([(64, 20), (86, 8), (94, 20), (72, 30)], "#d8232a")
    p.trait([(76, 22), (83, 18)], 2.5, "#ffffff")
    p.texte("Eiger, Mönch & Jungfrau", 165, 88, 14, BLANC, 262, "rond", ancre="c")


@logo("grindelwald_bandeau", 560)
def grindelwald_b(p):
    p.rect(0, 0, 560, 100, "#eceef0")
    p.texte("Grindelwald", 280, 74, 48, "#8f2230", 420, "gras", ancre="c")


@logo("wengen", 210, blanc={"c": BLANC})
def wengen(p, c="#0f4a55"):
    p.texte("WENGEN", 16, 40, 25, c, 164, "gras", esp=3.5)
    _croix(p, 188, 11, 13)
    p.trait(lisse([(2, 58), (40, 64), (90, 60), (98, 68), (106, 60), (150, 64), (200, 58)]), 2.6, c)
    p.texte("JUNGFRAU", 98, 94, 16, c, 108, "droit", ancre="c", esp=6)


@logo("schilthorn", 230)
def schilthorn(p):
    f = lambda q: [(a, b) for a, b in q]
    p.poly(f([(6, 48), (12, 34), (200, 2), (222, 8), (226, 48), (214, 62), (160, 72), (150, 90), (24, 98), (8, 86)]), "#1b1b1e")
    q = type(p)(p.l, int(100 * p.k / p.sur), p.sur)
    q.texte("Schilthorn", 112, 66, 34, "#d6217f", 196, "gras", ancre="c", contour=("#ffffff", 3))
    q.texte("Piz Gloria", 200, 92, 16, BLANC, 84, "gras", ancre="d")
    r = q.im.rotate(9, center=(115 * p.k, 50 * p.k), resample=3)
    p.im.alpha_composite(r)


@logo("wengen_murren", 556)
def wengen_murren(p):
    # petites capitales : la première lettre plus haute
    p.rect(0, 0, 556, 100, "#2f629c")
    for x, l0, l1, car, reste in ((18, 64, 176, "W", "ENGEN"), (300, 62, 176, "M", "ÜRREN")):
        p.serif(car, x, 57, 46, BLANC, l0, plein=.13)
        p.serif(reste, x + l0 - 2, 57, 34, BLANC, l1, plein=.14)
    for k in range(12):
        a = math.radians(30 * k)
        p.trait([(279, 33), (279 + 25 * math.cos(a), 33 + 25 * math.sin(a))], 6, "#ecb63a")
    p.rond(279, 33, 13, "#c8402a")
    p.rect(276.5, 25, 281.5, 41, BLANC)
    p.rect(271, 30.5, 287, 35.5, BLANC)
    p.rect(7, 67, 549, 69.5, BLANC)
    p.texte("LAUTERBRUNNENTAL", 278, 93, 15, BLANC, 288, "droit", ancre="c", esp=6)


BETTMER = [[(12, 92), (30, 40), (44, 8)], [(4, 30), (30, 6), (62, 6), (66, 24), (40, 44), (24, 46)], [(26, 46), (56, 50), (58, 72), (34, 90), (6, 84)],
           [(66, 66), (82, 58), (78, 48), (68, 58), (70, 76), (84, 72)], [(104, 24), (92, 60), (90, 74), (100, 70)], [(118, 20), (106, 58), (104, 74), (114, 70)],
           [(88, 44), (128, 38)], [(122, 50), (118, 72), (128, 52), (134, 52), (132, 70), (142, 50), (148, 52), (146, 70), (154, 66)],
           [(156, 62), (170, 54), (166, 46), (156, 54), (158, 70), (172, 66)], [(180, 46), (176, 68), (184, 48), (194, 46)],
           [(214, 46), (202, 46), (196, 60), (204, 68), (214, 50), (212, 66), (220, 62)], [(236, 10), (226, 46), (224, 66), (234, 62)],
           [(244, 46), (234, 92)], [(242, 52), (256, 44), (260, 56), (246, 66)]]


@logo("bettmeralp", 268, blanc={"c": BLANC})
def bettmeralp(p, c="#d3222a"):
    _ecrit(p, BETTMER, 6, c)


@logo("aletsch_arena", 330, blanc={"c": BLANC})
def aletsch_arena(p, c="#1f2024"):
    for k in range(10):
        a = math.radians(36 * k)
        p.trait([(22, 24), (22 + 18 * math.cos(a), 24 + 18 * math.sin(a))], 3.5, "#e39a2a")
    p.rond(22, 24, 8, "#c8452c")
    p.trait([(28, 78), (62, 12), (66, 76)], [6, 11, 11], c)
    p.trait([(30, 60), (72, 54)], 6, c)
    p.texte("LETSCH", 74, 74, 38, c, 122, "gras", .2)
    p.texte("ARENA", 200, 74, 38, c, 122, "droit", .2)
    p.texte("Wallis · Schweiz", 218, 96, 13, c, 126, "droit", .2, ancre="c", esp=3)


@logo("aletsch_carre", 112)
def aletsch_carre(p):
    p.rect(0, 0, 112, 100, "#ffffff")
    p.rect(3, 3, 109, 97, "#2a5f9a")
    p.poly([(3, 62), (30, 22), (48, 48), (68, 14), (109, 58), (109, 66), (3, 66)], "#f1f4f6")
    p.poly([(30, 22), (40, 36), (32, 46), (24, 32)], "#6f8397")
    p.poly([(68, 14), (86, 34), (74, 44), (62, 26)], "#6f8397")
    p.trait(lisse([(100, 34), (78, 46), (70, 56), (40, 64)]), 7, "#8fc6e4")
    p.rect(3, 62, 109, 97, "#16181c")
    p.texte("ALETSCH", 8, 78, 13, BLANC, 94, "gras", .1)
    p.texte("ARENA", 8, 94, 13, BLANC, 66, "gras", .1)
    _croix(p, 88, 81, 14)


@logo("belalp", 100)
def belalp(p):
    p.rond(50, 50, 49, "#d6202a")
    p.texte("belalp", 50, 60, 27, BLANC, 90, "gras", ancre="c", gras=2)


@logo("belalp_chevres", 210)
def belalp_chevres(p):
    belalp(p)
    for i in range(3):
        x = 112 + 32 * i
        p.galet([(x, 40), (x + 14, 36), (x + 15, 58), (x, 60)], NOIR)
        p.galet([(x + 13, 36), (x + 28, 38), (x + 28, 58), (x + 13, 60)], BLANC)
        p.galet([(x - 6, 32), (x + 4, 30), (x + 4, 42), (x - 6, 42)], NOIR if i else BLANC)
        for a, c in ((2, NOIR), (9, NOIR), (18, BLANC), (25, BLANC)):
            p.trait([(x + a, 56), (x + a, 72)], 4, c)
        p.trait(lisse([(x - 2, 32), (x + 4, 20), (x + 10, 22)]), 2.6, "#6a6e74")


@logo("eggishorn", 90)
def eggishorn(p):
    p.poly([(2, 4), (60, 0), (52, 26), (4, 40)], "#1f86c4")
    p.poly([(60, 0), (90, 4), (84, 34), (56, 26)], "#ecbc2a")
    p.poly([(4, 40), (52, 28), (84, 36), (76, 56), (30, 70), (2, 60)], "#2a9ad0")
    p.trait(lisse([(6, 34), (30, 46), (54, 36), (84, 40)]), 4, BLANC)
    p.poly([(2, 62), (32, 72), (80, 56), (86, 60), (86, 98), (2, 98)], "#d3222a")
    p.texte("eggishorn", 44, 94, 12, BLANC, 78, "gras", ancre="c")
    p.texte("aletsch", 82, 80, 8, BLANC, 28, "gras", ancre="d")


@logo("riederalp", 330)
def riederalp(p, c=BLANC):
    p.texte("RIEDERALP-BAHNEN", 165, 72, 44, c, 322, "gras", ancre="c", esp=4)


# ---------------------------------------------------------------- Compléments (photos des cabines récentes)
def _flocon_blanc(p, cx, cy, r, c):
    for i in range(8):
        a = math.radians(45 * i)
        p.trait([(cx + r * .22 * math.cos(a), cy + r * .22 * math.sin(a)), (cx + r * math.cos(a), cy + r * math.sin(a))], r * .13, c)
        for s in (-1, 1):
            m = (cx + r * .60 * math.cos(a), cy + r * .60 * math.sin(a))
            p.trait([m, (cx + r * .98 * math.cos(a + s * .30), cy + r * .98 * math.sin(a + s * .30))], r * .11, c)


@logo("courchevel_flocon", 420, noir={"c": NOIR})
def courchevel_flocon(p, c=BLANC):
    _flocon_blanc(p, 50, 50, 47, c)
    p.texte("COURCHEVEL", 112, 70, 42, c, 300, "gras")


@logo("courchevel_flocon_seul", 100, noir={"c": NOIR})
def courchevel_seul(p, c=BLANC):
    _flocon_blanc(p, 50, 50, 47, c)


_nom_seul("courchevel_nom", "COURCHEVEL", 760, h=66, esp=26, gras=5)
_nom_seul("aiguille_du_midi", "AIGUILLE DU MIDI", 720, h=78)
_nom_seul("les_grands_montets", "Les Grands Montets", 780, h=66)
_nom_seul("plomb_du_cantal", "Plomb du Cantal", 560, h=64, c="#1f4f9a")
_nom_seul("la_plagne_nom", "LA PLAGNE", 420, h=74, gras=3)


@logo("chamonix_3777", 250)
def chamonix_3777(p):
    p.texte("MONT BLANC 4810 m", 125, 28, 20, BLANC, 180, "gras", ancre="c")
    p.texte("CHAMONIX", 125, 84, 46, BLANC, 242, "gras", ancre="c")


@logo("montriond", 210)
def montriond(p, c=BLANC):
    p.trait([(4, 74), (22, 18), (34, 50), (48, 14), (60, 74)], [3, 7, 4, 7, 5], c)
    p.trait([(22, 18), (74, 34), (128, 22), (190, 34)], [2, 3, 3, 1], c)
    p.serif("ONTRIOND", 62, 74, 32, c, 144)
    p.texte("Portes du Soleil", 204, 95, 13, c, 108, "gras", .2, ancre="d")


@logo("plagne_champagny", 330)
def plagne_champagny(p):
    p.texte("la Plagne", 4, 56, 38, "#d3323a", 196, "gras")
    p.rect(0, 70, 330, 82, "#2560b4")
    p.rect(0, 88, 330, 97, "#3d9a5c")
    _bonnet(p, 236, 2, .82)


@logo("skyway_cabine", 260)
def skyway_cabine(p):
    q = type(p)(300, int(100 * p.k / p.sur), p.sur)
    skyway(q, BLANC, (0, 0, 0, 0))
    r = q.im.resize((int(p.im.width * .92), int(p.im.height * .80)))
    p.im.alpha_composite(r, (0, 0))
    p.d.rectangle([118 * p.k, 66 * p.k, 260 * p.k, 100 * p.k], fill=(255, 255, 255, 0))
    p.texte("MONTE BIANCO", 256, 90, 18, "#59b6e4", 134, "gras", ancre="d")


@logo("jungfrau_vip", 200)
def jungfrau_vip(p):
    p.trait([(20, 34), (60, 12), (84, 26), (112, 6), (140, 24), (182, 34)], 5, "#d8232a")
    p.texte("VIP", 100, 92, 48, "#e2b23a", 120, "gras", .15, 4, ancre="c")


# ---------------------------------------------------------------- compagnies de chemin de fer (flancs des trains)
@logo("sncf", 210)
def sncf(p):
    # (cartouche incliné aux angles ronds, du rouge au violet, lettres blanches : Mont-Blanc Express)
    bord = lisse([(20, 6), (110, 2), (198, 6), (207, 20), (200, 78), (188, 94), (100, 98), (10, 94), (3, 80), (8, 22)], True, 8)
    p.poly(bord, "#a1006b")
    p.poly(lisse([(20, 9), (100, 5), (150, 7), (140, 93), (100, 95), (12, 91), (6, 80), (11, 24)], True, 8), "#c4002f")
    p.poly(lisse([(20, 9), (80, 6), (100, 7), (90, 94), (60, 94), (12, 91), (6, 80), (11, 24)], True, 8), "#d8132a")
    p.texte("SNCF", 105, 72, 60, BLANC, 168, "gras", .15, ancre="c")


@logo("tmr", 190, blanc={"c": BLANC})
def tmr(p, c="#c8202f"):
    p.texte("TMR", 95, 78, 78, c, 176, "gras", .15, ancre="c", esp=4)
    p.rect(8, 88, 182, 94, c)


@logo("jungfraubahn", 620)
def jungfraubahn(p):
    p.texte("JUNGFRAUBAHN", 310, 84, 72, "#d9b24a", 600, "gras", ancre="c", esp=10)


@logo("schynige_platte", 820)
def schynige_platte(p):
    p.texte("SCHYNIGE PLATTE-BAHN", 410, 84, 72, "#d9b24a", 800, "gras", ancre="c", esp=8)


@logo("matterhorn_gotthard", 760)
def matterhorn_gotthard(p):
    p.texte("matterhorn gotthard bahn", 380, 74, 62, BLANC, 740, "rond", ancre="c")


@logo("tramway_mont_blanc", 780)
def tramway_mont_blanc(p):
    p.texte("TRAMWAY DU MONT-BLANC", 390, 84, 70, "#f0ead6", 760, "gras", ancre="c", esp=8)
