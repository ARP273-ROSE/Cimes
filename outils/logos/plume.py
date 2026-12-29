"""Plume vectorielle des logos : polygones, courbes, traits et lettres tracées, dessinés dans une image transparente.

Repère d'un logo : hauteur 100, largeur libre, y vers le bas. Rien n'est lu d'une photo : chaque forme est une suite de
points écrite à la main. Lettres droites : polices libres du dépôt (Liberation Sans, Nunito), étirées ou penchées ;
lettres à empattements et cursives : tracées ici, trait par trait.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

POLICES = Path(__file__).resolve().parents[2] / "moteur" / "fonts"
FICHIERS = {"gras": "LiberationSans-Bold.ttf", "droit": "LiberationSans-Regular.ttf", "rond": "Nunito.ttf"}
_polices: dict = {}


def police(nom: str) -> ImageFont.FreeTypeFont:
    if nom not in _polices:
        f = ImageFont.truetype(str(POLICES / FICHIERS[nom]), 400)
        if nom == "rond":
            f.set_variation_by_axes([800])
        _polices[nom] = f
    return _polices[nom]


def lisse(pts: list, ferme: bool = False, n: int = 10) -> list:
    """Courbe passant par tous les points (Catmull-Rom)."""
    p = list(pts)
    p = [p[-1]] + p + [p[0], p[1]] if ferme else [p[0]] + p + [p[-1]]
    s = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        for k in range(n):
            t = k / n
            s.append(tuple(0.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t
                                  + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3) for j in (0, 1)))
    if not ferme:
        s.append(tuple(p[-2]))
    return s


def arc(cx, cy, rx, ry, a0, a1, n=28) -> list:
    """Arc d'ellipse, degrés, 0 à droite, sens des aiguilles d'une montre (y vers le bas)."""
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * k / n)),
             cy + ry * math.sin(math.radians(a0 + (a1 - a0) * k / n))) for k in range(n + 1)]


# Lettres à empattements : largeur, traits [(genre, points)], empattements [(x, y)] ; ligne de base y = 0, capitale y = 1.
# genre : "G" plein, "F" délié, "C" courbe dont l'épaisseur suit la direction.
def _o(cx, cy, rx, ry, a0=0, a1=360):
    return ("C", [(x, y) for x, y in arc(cx, cy, rx, ry, a0, a1, 36)])


H = 0.66       # hauteur des minuscules
SERIF = {
    "A": (.82, [("F", [(.08, 0), (.41, 1)]), ("G", [(.41, 1), (.74, 0)]), ("F", [(.20, .34), (.62, .34)])], [(.08, 0), (.74, 0)]),
    "V": (.82, [("G", [(.08, 1), (.41, 0)]), ("F", [(.41, 0), (.74, 1)])], [(.08, 1), (.74, 1)]),
    "O": (.90, [_o(.45, .5, .37, .5)], []),
    "R": (.76, [("G", [(.16, 0), (.16, 1)]), ("C", [(.16, 1), (.38, 1)] + arc(.38, .76, .22, .24, 90, -90) + [(.16, .52)]),
                ("G", [(.36, .52), (.68, 0)])], [(.16, 0), (.12, 1), (.68, 0)]),
    "P": (.68, [("G", [(.16, 0), (.16, 1)]), ("C", [(.16, 1), (.36, 1)] + arc(.36, .74, .24, .26, 90, -90) + [(.16, .48)])], [(.16, 0), (.12, 1)]),
    "I": (.36, [("G", [(.18, 0), (.18, 1)])], [(.18, 0), (.18, 1)]),
    "Z": (.72, [("F", [(.08, .80), (.08, 1), (.62, 1)]), ("G", [(.62, 1), (.08, 0)]), ("F", [(.08, 0), (.66, 0), (.66, .2)])], []),
    "M": (.98, [("F", [(.14, 0), (.16, 1)]), ("G", [(.16, 1), (.49, .12)]), ("F", [(.49, .12), (.82, 1)]), ("G", [(.82, 1), (.84, 0)])], [(.14, 0), (.84, 0), (.13, 1), (.85, 1)]),
    "N": (.86, [("F", [(.14, 0), (.14, 1)]), ("G", [(.14, 1), (.72, 0)]), ("F", [(.72, 0), (.72, 1)])], [(.14, 0), (.72, 1), (.10, 1)]),
    "E": (.68, [("G", [(.16, 0), (.16, 1)]), ("F", [(.16, 1), (.60, 1), (.60, .82)]), ("F", [(.16, .52), (.48, .52)]), ("F", [(.16, 0), (.62, 0), (.62, .2)])], [(.12, 0), (.12, 1)]),
    "W": (1.16, [("G", [(.08, 1), (.34, 0)]), ("F", [(.34, 0), (.58, .9)]), ("G", [(.58, .9), (.82, 0)]), ("F", [(.82, 0), (1.08, 1)])], [(.08, 1), (1.08, 1)]),
    "G": (.88, [_o(.45, .5, .37, .5, -40, -320), ("G", [(.76, .08), (.76, .44)])], [(.74, .44)]),
    "U": (.84, [("G", [(.16, 1), (.16, .32)]), ("C", [(.16, .32)] + [(.43 - .27 * math.cos(math.radians(a)), .30 - .30 * math.sin(math.radians(a))) for a in range(0, 181, 10)]), ("F", [(.70, .30), (.70, 1)])], [(.16, 1), (.70, 1)]),
    "D": (.84, [("G", [(.16, 0), (.16, 1)]), ("C", [(.16, 1), (.34, 1)] + arc(.34, .5, .42, .5, 90, -90) + [(.16, 0)])], [(.12, 0), (.12, 1)]),
    "L": (.64, [("G", [(.16, 0), (.16, 1)]), ("F", [(.16, 0), (.58, 0), (.58, .22)])], [(.12, 0), (.16, 1)]),
    "T": (.76, [("G", [(.38, 0), (.38, 1)]), ("F", [(.06, .80), (.06, 1), (.70, 1), (.70, .80)])], [(.38, 0)]),
    "S": (.66, [("C", lisse([(.56, .82), (.44, .99), (.24, .98), (.11, .80), (.20, .62), (.44, .46), (.56, .26), (.46, .04), (.24, 0), (.08, .18)]))], []),
    "a": (.58, [("C", lisse([(.10, .50), (.20, .64), (.34, .62), (.41, .46)])), ("G", [(.41, .46), (.41, .04)]), ("C", lisse([(.41, .40), (.20, .34), (.08, .18), (.18, .01), (.32, .05), (.41, .18)]))], [(.46, 0)]),
    "l": (.32, [("G", [(.16, 0), (.16, 1.04)])], [(.16, 0), (.11, 1.04)]),
    "d": (.64, [_o(.28, .32, .21, .32), ("G", [(.48, 0), (.48, 1.04)])], [(.52, 0), (.43, 1.04)]),
    "s": (.46, [("C", lisse([(.38, .54), (.28, .65), (.14, .62), (.09, .48), (.24, .35), (.38, .20), (.32, .04), (.18, 0), (.07, .12)]))], []),
    "e": (.54, [("C", [(x, y) for x, y in arc(.27, .32, .20, .32, 5, 320, 30)]), ("F", [(.08, .36), (.46, .36)])], []),
    "r": (.42, [("G", [(.15, 0), (.15, H)]), ("C", lisse([(.15, .42), (.22, .60), (.36, .62)]))], [(.15, 0), (.10, H)]),
    "o": (.60, [_o(.30, .32, .22, .32)], []),
    "n": (.66, [("G", [(.15, 0), (.15, H)]), ("C", lisse([(.15, .44), (.28, .64), (.44, .62), (.51, .44)])), ("G", [(.51, .46), (.51, 0)])], [(.15, 0), (.51, 0), (.10, H)]),
    "m": (.98, [("G", [(.15, 0), (.15, H)]), ("C", lisse([(.15, .44), (.26, .64), (.40, .62), (.48, .44)])), ("G", [(.48, .46), (.48, 0)]),
                ("C", lisse([(.48, .44), (.60, .64), (.74, .62), (.81, .44)])), ("G", [(.81, .46), (.81, 0)])], [(.15, 0), (.48, 0), (.81, 0), (.10, H)]),
    "z": (.50, [("F", [(.08, .54), (.08, H), (.42, H)]), ("G", [(.42, H), (.08, 0)]), ("F", [(.08, 0), (.44, 0), (.44, .12)])], []),
    "y": (.60, [("G", [(.08, H), (.30, 0)]), ("F", [(.52, H), (.24, -.24), (.10, -.28)])], [(.08, H), (.52, H)]),
    "'": (.22, [("G", [(.12, 1.02), (.09, .80)])], []),
    "&": (.80, [("C", lisse([(.72, .40), (.52, .10), (.30, 0), (.10, .20), (.22, .48), (.44, .70), (.40, .94), (.24, .94), (.20, .74), (.40, .36), (.72, 0)]))], []),
    " ": (.30, [], []),
}
ACCENTS = {"è": ("e", [(.20, .98), (.32, .78)]), "é": ("e", [(.34, .98), (.22, .78)]), "Ü": ("U", None)}


class Plume:
    def __init__(self, largeur: float, px_h: int, sur: int = 4):
        self.l, self.k = largeur, px_h * sur / 100.0
        self.sur = sur
        self.im = Image.new("RGBA", (max(1, round(largeur * self.k)), px_h * sur), (255, 255, 255, 0))
        self.d = ImageDraw.Draw(self.im)

    def _p(self, pts):
        return [(x * self.k, y * self.k) for x, y in pts]

    def poly(self, pts, c):
        self.d.polygon(self._p(pts), fill=c)

    def galet(self, pts, c, n=10):
        self.poly(lisse(pts, True, n), c)

    def rond(self, cx, cy, rx, c, ry=None):
        ry = rx if ry is None else ry
        self.d.ellipse([(cx - rx) * self.k, (cy - ry) * self.k, (cx + rx) * self.k, (cy + ry) * self.k], fill=c)

    def rect(self, x0, y0, x1, y1, c, r=0):
        self.d.rounded_rectangle([x0 * self.k, y0 * self.k, x1 * self.k, y1 * self.k], r * self.k, fill=c)

    def trait(self, pts, e, c, bout=True):
        """Trait d'épaisseur `e` (nombre, ou une valeur par point : pleins et déliés)."""
        es = e if isinstance(e, (list, tuple)) else [e] * len(pts)
        for (a, b), (ea, eb) in zip(zip(pts, pts[1:]), zip(es, es[1:])):
            dx, dy = b[0] - a[0], b[1] - a[1]
            q = math.hypot(dx, dy) or 1e-6
            nx, ny = -dy / q / 2, dx / q / 2
            self.poly([(a[0] + nx * ea, a[1] + ny * ea), (b[0] + nx * eb, b[1] + ny * eb), (b[0] - nx * eb, b[1] - ny * eb), (a[0] - nx * ea, a[1] - ny * ea)], c)
        for i, (p, ep) in enumerate(zip(pts, es)):
            if bout or 0 < i < len(pts) - 1:
                self.rond(p[0], p[1], ep / 2, c)

    def anneau(self, cx, cy, r, e, c, ry=None, a0=0, a1=360):
        self.trait(arc(cx, cy, r, r if ry is None else ry, a0, a1, 72), e, c)

    def texte(self, t, x, base, h, c, l=None, nom="gras", pente=0.0, gras=0.0, esp=0.0, ancre="g", contour=None):
        """Texte : `h` hauteur des capitales, `l` largeur imposée (étire), pente (tangente), gras (épaississement), esp (entre lettres)."""
        f = police(nom)
        cap = -f.getbbox("H", anchor="ls")[1]
        s = h / cap
        g = gras / s if gras else 0
        x0, pos = 0.0, []
        for i, car in enumerate(t):
            pos.append(x0)
            x0 += f.getlength(t[i:i + 2]) - f.getlength(t[i + 1:i + 2]) + esp / s
        natif = max(x0 - esp / s, 1.0)
        m = 60 + int(g)
        W, HH = int(natif + 2 * m), int(cap * 2.1 + 2 * m)
        ma = Image.new("L", (W, HH), 0)
        dm = ImageDraw.Draw(ma)
        yb = int(cap * 1.45 + m)
        for car, px in zip(t, pos):
            dm.text((m + px, yb), car, font=f, fill=255, anchor="ls", stroke_width=int(round(g / 2)))
        sx = (l / natif) if l else s
        if ancre != "g":
            x -= natif * sx * (0.5 if ancre == "c" else 1.0)
        k = self.k
        # image finale (X, Y) → masque
        a = 1.0 / (sx * k)
        b = pente * s / sx / s / k
        dy = 1.0 / (s * k)
        ox = m - x * k * a - base * k * b
        oy = yb - base * k * dy
        r = ma.transform(self.im.size, Image.AFFINE, (a, b, ox, 0, dy, oy), Image.BICUBIC)
        if contour:
            coul, ep = contour
            from PIL import ImageFilter
            n = max(1, int(ep * k))
            e = r
            while n > 0:
                q = min(n, 6)
                e = e.filter(ImageFilter.MaxFilter(2 * q + 1))
                n -= q
            self.im.paste(coul, (0, 0), e)
        self.im.paste(c, (0, 0), r)
        self.d = ImageDraw.Draw(self.im)
        return natif * sx

    def serif(self, t, x, base, h, c, l=None, plein=.15, fin=.05, esp=0.0, ancre="g"):
        """Texte en lettres à empattements tracées."""
        lt = []
        for car in t:
            acc = None
            if car in ACCENTS:
                car, acc = ACCENTS[car][0], (ACCENTS[car][1] or "tréma")
            lt.append((SERIF[car], acc))
        natif = sum(g[0] + esp for g, _ in lt) - esp
        sx = l / natif if l else h
        if ancre != "g":
            x -= natif * sx * (0.5 if ancre == "c" else 1.0)
        for (la, traits, emp), acc in lt:
            for genre, pts in traits:
                q = [(x + a * sx, base - b * h) for a, b in pts]
                if genre == "C":
                    es = []
                    for i in range(len(pts)):
                        a, b = pts[max(0, i - 1)], pts[min(len(pts) - 1, i + 1)]
                        dx, dy = b[0] - a[0], b[1] - a[1]
                        es.append((fin + (plein - fin) * abs(dy) / (math.hypot(dx, dy) or 1)) * h)
                    self.trait(q, es, c)
                else:
                    self.trait(q, (plein if genre == "G" else fin) * h, c, False)
            for a, b in emp:
                b2 = b + (fin / 2 if b == 0 else -fin / 2 if b >= H else 0)
                self.trait([(x + (a - .13) * sx, base - b2 * h), (x + (a + .13) * sx, base - b2 * h)], fin * h, c, False)
            if acc == "tréma":
                for a in (.30, .56):
                    self.rond(x + a * sx, base - 1.18 * h, .07 * h, c)
            elif acc:
                self.trait([(x + a * sx, base - b * h) for a, b in acc], [.10 * h, .04 * h], c)
            x += (la + esp) * sx
        return natif * sx

    def fini(self) -> Image.Image:
        """Réduit (moyenne pondérée par l'opacité : pas de liseré)."""
        w, h = self.im.size
        return self.im.convert("RGBa").resize((max(1, round(w / self.sur)), h // self.sur), Image.BOX).convert("RGBA")
