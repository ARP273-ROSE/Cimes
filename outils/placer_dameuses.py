#!/usr/bin/env python3
"""Dameuses garées le jour au pied des remontées : une au moins par groupe de gares du bas, deux ou trois aux grands départs.

  placer_dameuses.py PAQUET.cimes SORTIE.json [--pack=arbres.pnhd] [--annexes=DOSSIER] [--liste]

Lit un paquet de station fabriqué (remontées, pistes, bâtiments, routes, relief, arbres) et écrit SORTIE.json, à poser dans
RELEVE/moteur/dameuses.json : mêmes places pour tous les joueurs, avec ou sans décor haute définition. À refaire quand une
remontée, une piste ou un bâtiment change ; --pack : arbres du décor haute définition de la station (à donner s'il existe). --annexes : fichiers plus
récents que ceux du paquet (decor.bin, batiments.bin, arbres_voisins.pnhd…).
Groupe : gares du bas à moins de GROUPE m l'une de l'autre, de proche en proche (un groupe de seuls tapis ne compte pas).
Place : cercle de R m autour de la dameuse hors de tout obstacle, à plat, près d'une gare, nez vers la piste la plus proche ; le
chemin droit jusqu'à la piste est libre (elle part travailler le soir par là). Marges et distances ESTIMÉES.
Sortie : {"places": [{"x", "z", "cap", "groupe", "sortie"}], "groupes": [{"nom", "gares", "places", "raison"}]} (m, repère du jeu ;
cap en radians, nez vers −z à 0 ; "sortie" : chemin libre jusqu'à la piste)."""
import json
import math
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import controler_station as C  # noqa: E402

GROUPE = 150.0
R = 5.6                    # m : demi-diagonale de la dameuse (4,35 × 2,75) et 0,45 m de jeu
R_CHEMIN = 3.4             # m : demi-largeur et jeu
LOIN = 110.0               # m au plus d'une gare du bas du groupe
IDEAL = (18.0, 45.0)       # m de la gare
N_RECHANGE, ECART_RECHANGE = 30, 9.0                                           # places de rechange par groupe, m entre elles
PENTE_MAX = math.tan(math.radians(8.0))
ENTRE = 7.5                # m d'axe en axe, côte à côte
DEMI_PISTE = 9.0           # m : partie centrale de la piste, tenue libre autour de son axe
FILE = (55.0, 11.0)        # m derrière une gare du bas, demi-largeur : la file, ses guides et leur entrée
SORTIE = (40.0, 11.0)      # m après une gare du haut
PRES_PISTE = 160.0
ROULANTS = ("tapis",)
EN_VILLE = ("funiculaire", "telepherique", "telecabine", "trois_s", "funitel")


def variante(b, o=0):
    """Valeur écrite par var_to_bytes (Godot 4), réduite aux types des tables de pistes."""
    t = struct.unpack_from("<I", b, o)[0]
    o += 4
    k, large = t & 0xFFFF, t >> 16 & 1
    if k == 0:
        return None, o
    if k == 1:
        return bool(struct.unpack_from("<I", b, o)[0]), o + 4
    if k == 2:
        return (struct.unpack_from("<q", b, o)[0], o + 8) if large else (struct.unpack_from("<i", b, o)[0], o + 4)
    if k == 3:
        return (struct.unpack_from("<d", b, o)[0], o + 8) if large else (struct.unpack_from("<f", b, o)[0], o + 4)
    if k in (4, 21):
        n = struct.unpack_from("<I", b, o)[0]
        return b[o + 4:o + 4 + n].decode(), o + 4 + (n + 3 & ~3)
    if k == 27:
        n, d = struct.unpack_from("<I", b, o)[0] & 0x7FFFFFFF, {}
        o += 4
        for _ in range(n):
            c, o = variante(b, o)
            d[c], o = variante(b, o)
        return d, o
    if k == 28:
        n, a = struct.unpack_from("<I", b, o)[0] & 0x7FFFFFFF, []
        o += 4
        for _ in range(n):
            v, o = variante(b, o)
            a.append(v)
        return a, o
    simples = {30: ("i", 1), 31: ("q", 1), 32: ("f", 1), 33: ("d", 1), 35: ("f", 2)}
    if k in simples:
        c, m = simples[k]
        n = struct.unpack_from("<I", b, o)[0]
        v = list(struct.unpack_from("<%d%s" % (n * m, c), b, o + 4))
        return v, o + 4 + n * m * struct.calcsize("<" + c)
    raise ValueError("type %d à l'octet %d" % (k, o - 4))


def lire_arbres(b):
    import zstandard
    _, _, x0, z0, c, n = struct.unpack_from("<4sIddfI", b)
    dt, out = np.dtype([("x", "<u2"), ("z", "<u2"), ("h", "u1"), ("r", "u1"), ("e", "u1")]), [np.zeros((0, 2))]
    for k in range(n):
        cx, cz, nb, of, t = struct.unpack_from("<HHIQI", b, 32 + 20 * k)
        a = np.frombuffer(zstandard.ZstdDecompressor().decompress(b[32 + 20 * n + of:32 + 20 * n + of + t], max_output_size=nb * 7), dt)
        out.append(np.column_stack([x0 + (cx + a["x"] / 65535) * c, z0 + (cz + a["z"] / 65535) * c]))
    return np.concatenate(out)


def suite(d, o, n):
    x, z = struct.unpack_from("<ii", d, o)
    out = [(x / 10, z / 10)]
    for k in range(n - 1):
        a, b = struct.unpack_from("<hh", d, o + 8 + 4 * k)
        x, z = x + a, z + b
        out.append((x / 10, z / 10))
    return out


class Lieu:
    def __init__(self, paquet, pack=None, annexes=None):
        s = self.s = C.Station(Path(paquet))
        for f in sorted(Path(annexes).iterdir()) if annexes else ():
            if f.name != "station.json":
                s.e["moteur/" + f.name] = f.read_bytes()
        self.sol = self._sol()
        self.pistes = self._pistes()
        self.descentes = self._descentes()
        self.batis, self.routes, self.points = self._decor()
        a = [lire_arbres(b) for b in (s.e.get("moteur/arbres_voisins.pnhd"), Path(pack).read_bytes() if pack else None) if b]
        self.arbres = np.concatenate(a) if a else np.zeros((0, 2))
        self.traces = {k: self._trace(k, l) for k, l in s.lignes.items()}

    def _trace(self, cle, l):
        axe = self.s.sources.get(cle, {}).get("axe") or []
        q = [self.s.local(*p) for p in axe]
        return q if len(q) >= 2 else [self.s.local(*l["aval"]), self.s.local(*l["amont"])]

    def _sol(self):
        r = self.s.relief
        h = r.base + r.quantum * np.frombuffer(r.b, "<u2", r.nx * r.nz, r.debut).reshape(r.nz, r.nx)
        fin = self.s.e.get("moteur/relief_fin.bin")
        grille = None
        if fin:
            import zlib
            try:
                q = np.frombuffer(zlib.decompress(fin), "<f2")
                if q.size == ((r.nz - 1) * 5 + 1) * ((r.nx - 1) * 5 + 1):
                    grille = q.reshape((r.nz - 1) * 5 + 1, -1)
            except zlib.error:
                pass
        self.fin = grille is not None

        def alt(x, z):
            u, v = (np.asarray(x) - r.x0) / r.pas, (np.asarray(z) - r.z0) / r.pas
            y = ndimage.map_coordinates(h, [v, u], order=1, mode="nearest")
            if grille is not None:
                y = y + ndimage.map_coordinates(grille_f, [v * 5, u * 5], order=1, mode="nearest")
            return y
        grille_f = grille.astype("f4") if grille is not None else None
        return alt

    def _pistes(self):
        e, l = self.s.e, []
        for nom in ("moteur/pistes.json", "moteur/pistes_plus.json"):
            l += json.loads(e[nom]) if nom in e else []
        if "moteur/pistes.bin" in e:
            import zstandard
            v = variante(zstandard.ZstdDecompressor().decompress(e["moteur/pistes.bin"][4:]))[0]
            l += next((x for x in v.values() if isinstance(x, list)), []) if isinstance(v, dict) else v
        return [(p[0], int(p[1]), np.array(p[2], float).reshape(-1, 2)) for p in l if len(p[2]) >= 4]

    def _descentes(self):
        """Descentes rejouées par les skieurs fantômes : elles quittent les pistes tracées, et une dameuse garée là serait traversée."""
        b = self.s.e.get("moteur/fantomes.bin")
        if not b:
            return []
        import zstandard
        v = variante(zstandard.ZstdDecompressor().decompress(b[4:]))[0]
        l = next((x for x in v.values() if isinstance(x, list)), []) if isinstance(v, dict) else v
        return [np.array(d[1], float).reshape(-1, 2) for d in l if len(d[1]) >= 4]

    def _decor(self):
        e, batis, routes, points = self.s.e, [], [], []
        d = e.get("moteur/decor.bin")
        if d:
            _, _, nb, nr, _ = struct.unpack_from("<4sIIII", d)
            o = 20
            for _ in range(nb):
                batis.append(suite(d, o + 6, d[o]))
                o += 14 + 4 * (d[o] - 1)
            for _ in range(nr):
                n, large = struct.unpack_from("<HB", d, o)
                routes.append((suite(d, o + 4, n), large / 10))
                o += 12 + 4 * (n - 1)
        b = e.get("moteur/batiments.bin", b"")                                      # bâtiments relevés (batiments_releves.FORMAT)
        if b[:4] == b"PNBR":
            nz, nb = struct.unpack_from("<II", b, 8)
            o = 16 + 12 * nz
            for _ in range(nb):
                nc, (x, z) = b[o], struct.unpack_from("<ii", b, o + 30)
                o += 40
                for _ in range(nc):
                    n = b[o]
                    d = struct.unpack_from("<%dh" % (2 * n), b, o + 8)
                    batis.append([((x + d[2 * k]) / 10, (z + d[2 * k + 1]) / 10) for k in range(n)])
                    o += 8 + 5 * n
        b = e.get("moteur/bati.bin", b"")
        for k in range(0, len(b) - 5, 6):
            x, z, t = struct.unpack_from("<hhh", b, k)
            points.append((x, z, 14.0 if t == 2 else 8.0))
        for ed in (self.s.json("edifices.json") or {}).get("edifices", []):
            r = max([math.hypot(abs(p["c"][0]) + p["t"][0] / 2, abs(p["c"][2]) + p["t"][2] / 2) for p in ed.get("pieces", []) if "c" in p and len(p.get("t", [])) == 3] or [15.0])
            points.append((ed["x"], ed["z"], min(r, 45.0)))
        for t in (self.s.json("trains.json") or {}).get("trains", []):
            routes.append(([(p[0], p[1]) for p in t["trace"]], 2.5))
        return batis, routes, points

    # --- groupes ---
    def groupes(self):
        cles = list(self.s.lignes)
        p = {k: np.array(self.s.local(*self.s.lignes[k]["aval"])) for k in cles}
        reste, out = set(cles), []
        for k in cles:
            if k not in reste:
                continue
            reste.discard(k)
            g, file = [k], [k]
            while file:
                a = file.pop()
                for b in sorted(reste):
                    if np.hypot(*(p[a] - p[b])) <= GROUPE:
                        reste.discard(b)
                        g.append(b)
                        file.append(b)
            if any(self.s.lignes[c]["famille"] not in ROULANTS for c in g):
                out.append(g)
        return out, p

    # --- une carte de 1 m autour d'un groupe ---
    def placer(self, g, p):
        q = np.array([p[k] for k in g])
        marge = LOIN + PRES_PISTE
        x0, z0 = np.floor(q.min(0) - marge)
        w, h = (np.ceil(q.max(0) + marge) - (x0, z0)).astype(int)
        dur, mou = (Image.new("1", (int(w), int(h)), 0) for _ in range(2))      # obstacle ; place à tenir libre, mais qu'on traverse
        D, M = ImageDraw.Draw(dur), ImageDraw.Draw(mou)

        def pres(pts, m=80.0):
            a = np.asarray(pts, float)
            return a[:, 0].max() > x0 - m and a[:, 0].min() < x0 + w + m and a[:, 1].max() > z0 - m and a[:, 1].min() < z0 + h + m

        def loc(pts):
            return [(a - x0, b - z0) for a, b in pts]

        def rond(im, c, r):
            a, b = c[0] - x0, c[1] - z0
            im.ellipse([a - r, b - r, a + r, b + r], fill=1)

        def bande(im, pts, demi):
            # (segment par segment, bouts ronds : une ligne brisée d'un seul trait laisse des trous aux points très serrés)
            q = loc(pts)
            for a, b in zip(q[:-1], q[1:]):
                im.line([a, b], fill=1, width=max(1, int(round(2 * demi))))
            for a, b in q:
                im.ellipse([a - demi, b - demi, a + demi, b + demi], fill=1)
        for b in self.batis:
            if pres(b):
                D.polygon(loc(b), fill=1, outline=1)
        for x, z, r in self.points:
            if x0 - r < x < x0 + w + r and z0 - r < z < z0 + h + r:
                rond(D, (x, z), r)
        a = self.arbres
        for x, z in a[(a[:, 0] > x0) & (a[:, 0] < x0 + w) & (a[:, 1] > z0) & (a[:, 1] < z0 + h)]:
            D.point((x - x0, z - z0), fill=1)
        for r, l in self.routes:
            if pres(r):
                bande(M, r, l + 1.0)
        for _, c, t in self.pistes:
            if pres(t):                                                            # (itinéraires jamais damés compris : on y skie)
                bande(M, t, DEMI_PISTE)
        for t in self.descentes:
            if pres(t):
                bande(M, t, DEMI_PISTE)
        for k, t in self.traces.items():
            if not pres(t):
                continue
            l, t = self.s.lignes[k], np.asarray(t, float)
            v = max(l["voie"], 2.0)
            bande(M, t, v / 2 + 3.0)                                              # sous les véhicules
            for bout, n, (loin, demi) in ((t[0], t[1], FILE), (t[-1], t[-2], SORTIE)):
                u = bout - n
                u = u / max(np.hypot(*u), 1e-6)
                grand = l["famille"] not in ("teleski", "tapis")
                bande(M, [bout, bout + u * loin], demi if l["famille"] != "tapis" else 4.0)
                bande(D, [bout - u * (14.0 if grand else 5.0), bout + u * (14.0 if grand else 5.0)], v / 2 + (4.0 if grand else 1.5))
            for d, _, _ in l["pylones"]:
                e = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(t, axis=0).T))])
                rond(D, (np.interp(d, e, t[:, 0]), np.interp(d, e, t[:, 1])), max(1.2, v / 2 if l["famille"] == "funitel" else 1.2))
        dur, mou = np.array(dur, bool), np.array(mou, bool)
        d_dur = ndimage.distance_transform_edt(~dur)
        d_tout = ndimage.distance_transform_edt(~(dur | mou))
        zz, xx = np.mgrid[0:int(h), 0:int(w)]
        X, Z = x0 + xx + 0.5, z0 + zz + 0.5
        d_g = np.min([np.hypot(X - a[0], Z - a[1]) for a in q], axis=0)
        y = self.sol(X, Z)
        # pente et creux sous la dameuse : écart au plan moyen, sur ±4 m
        gx, gz = ndimage.uniform_filter(np.gradient(y, axis=1), 9), ndimage.uniform_filter(np.gradient(y, axis=0), 9)
        pente = np.hypot(gx, gz)
        for n in (3, 5):                                                           # une bosse sous les chenilles la penche aussi
            pente = np.maximum(pente, np.hypot(ndimage.uniform_filter(np.gradient(y, axis=1), n), ndimage.uniform_filter(np.gradient(y, axis=0), n)))
        axes = [t for _, c, t in self.pistes if c < 4 and np.hypot(*np.diff(t, axis=0).T).sum() >= 250.0 and pres(t)]
        if axes:
            seg = np.concatenate([np.hstack([t[:-1], t[1:]]) for t in axes])
        if not any((np.hypot(t[:, 0] - a[0], t[:, 1] - a[1]) < PRES_PISTE + LOIN).any() for t in axes for a in q) and all(
                self.s.lignes[k]["famille"] in EN_VILLE + ROULANTS for k in g):
            return [], "gare de village, aucune piste n'y arrive"
        bon = (d_tout >= R) & (d_g <= LOIN) & (pente <= PENTE_MAX)
        raisons = [("bâtiments, arbres, files et pistes prennent tout", (d_tout >= R) & (d_g <= LOIN)), ("trop pentu partout", bon)]
        for r, m in raisons:
            if not m.any():
                return [], r
        note = np.where(d_g < IDEAL[0], (IDEAL[0] - d_g) * 3, np.maximum(d_g - IDEAL[1], 0)) + pente * 200 - np.minimum(d_tout, 9.0) * 1.5
        note = np.where(bon, note, 1e9)
        voulu = 3 if len([k for k in g if self.s.lignes[k]["famille"] not in ROULANTS]) >= 6 else 2 if len(g) >= 3 else 1
        ordre = np.argsort(note, axis=None)
        ordre = ordre[:int((note < 1e8).sum())][:60000:7]
        libre, serre = None, None
        for n in ordre:
            i, j = np.unravel_index(n, note.shape)
            c = np.array([X[i, j], Z[i, j]])
            if not axes:
                serre = serre or (c, None, False)
                break
            pied, loin = self._pied(seg, c)
            if loin <= PRES_PISTE and self._chemin(d_dur, c - (x0, z0), pied - (x0, z0)):
                libre = (c, pied, True)
                break
            serre = serre or (c, pied if loin <= PRES_PISTE else None, False)
        c, but, sortie = libre or serre
        u = (but - c) if but is not None and np.hypot(*(but - c)) > 1.0 else np.asarray(self.traces[g[0]][1], float) - c
        u = u / max(np.hypot(*u), 1e-6)
        cap = math.atan2(-u[0], -u[1])
        cote = np.array([-u[1], u[0]])
        out = [(c, cap, sortie)]
        for k in (1, -1, 2, -2):
            if len(out) >= voulu:
                break
            e = c + cote * ENTRE * k
            i, j = int(e[1] - z0), int(e[0] - x0)
            if 0 <= i < h and 0 <= j < w and bon[i, j]:
                out.append((e, cap, bool(sortie and self._chemin(d_dur, e - (x0, z0), self._pied(seg, e)[0] - (x0, z0)))))
        self.rechange = self._rechange(ordre, X, Z, out, axes, seg if axes else None, d_dur, (x0, z0))
        return [{"x": round(float(a[0]), 1), "z": round(float(a[1]), 1), "cap": round(b, 3), "sortie": s_, "pente": round(math.degrees(math.atan(float(pente[int(a[1] - z0), int(a[0] - x0)]))), 1), "gare": round(float(d_g[int(a[1] - z0), int(a[0] - x0)]), 1), "libre": round(float(d_tout[int(a[1] - z0), int(a[0] - x0)]), 1)} for a, b, s_ in out], "" if len(out) >= voulu else "%d place(s) sur %d" % (len(out), voulu)

    def _rechange(self, ordre, X, Z, out, axes, seg, d_dur, o):
        """Places de rechange du groupe, les meilleures d'abord : le jeu nivelle le sol autour des gares (talus compris) et
        prend la première qui est plate chez lui quand une place retenue ici ne l'est plus."""
        pris, avec, sans = [a for a, _, _ in out], [], []
        for n in ordre:
            i, j = np.unravel_index(n, X.shape)
            c = np.array([X[i, j], Z[i, j]])
            if min(np.hypot(*(c - q)) for q in pris) < ECART_RECHANGE:
                continue
            pris.append(c)
            pied, loin = self._pied(seg, c) if axes else (None, 1e9)
            sortie = bool(loin <= PRES_PISTE and self._chemin(d_dur, c - o, pied - o))
            u = pied - c if loin <= PRES_PISTE and loin > 1.0 else np.array([-math.sin(out[0][1]), -math.cos(out[0][1])])
            (avec if sortie else sans).append([round(float(c[0]), 1), round(float(c[1]), 1), round(math.atan2(-u[0], -u[1]), 3), sortie])
            if len(avec) >= N_RECHANGE:
                break
        return (avec + sans)[:N_RECHANGE]

    @staticmethod
    def _pied(seg, c):
        """Point le plus proche sur l'axe d'une piste, et sa distance (le même que DameusePilote._sortie)."""
        ab = seg[:, 2:] - seg[:, :2]
        t = np.clip(((c - seg[:, :2]) * ab).sum(1) / np.maximum((ab ** 2).sum(1), 1e-6), 0, 1)
        pr = seg[:, :2] + ab * t[:, None]
        d = np.hypot(*(pr - c).T)
        m = int(np.argmin(d))
        return pr[m], float(d[m])

    @staticmethod
    def _chemin(d, a, b):
        n = max(int(np.hypot(*(b - a))), 1)
        t = np.linspace(0, 1, n + 1)[:, None]
        q = (a + (b - a) * t).astype(int)
        return bool((d[np.clip(q[:, 1], 0, d.shape[0] - 1), np.clip(q[:, 0], 0, d.shape[1] - 1)] >= R_CHEMIN).all())


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    pack = next((a[7:] for a in sys.argv if a.startswith("--pack=")), None)
    if len(args) != 2:
        sys.exit(__doc__)
    l = Lieu(args[0], pack, next((a[10:] for a in sys.argv if a.startswith("--annexes=")), None))
    gr, p = l.groupes()
    places, bilan = [], []
    for g in gr:
        pl, raison = l.placer(g, p)
        nom = next(l.s.lignes[k]["nom"] for k in g if l.s.lignes[k]["famille"] not in ROULANTS)
        bilan.append({"nom": nom, "gares": g, "places": len(pl), "raison": raison, "rechange": l.rechange if pl else []})
        for q in pl:
            places.append({"x": q["x"], "z": q["z"], "cap": q["cap"], "groupe": len(bilan) - 1, "sortie": q["sortie"]})
        if "--liste" in sys.argv:
            print("%-26s %2d gares  %s %s" % (nom[:26], len(g), " ".join("%.0f m/%.0f°/libre %.0f%s" % (q["gare"], q["pente"], q["libre"], "" if q["sortie"] else " SANS SORTIE") for q in pl) or "AUCUNE", raison))
    Path(args[1]).write_text(json.dumps({"places": places, "groupes": bilan}, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print("%s : %d groupes, %d avec dameuse, %d dameuses, %d sans sortie, relief à %d m, %d arbres" % (l.s.id, len(gr), sum(b["places"] > 0 for b in bilan), len(places), sum(not q["sortie"] for q in places), 5 if l.fin else 25, len(l.arbres)))


if __name__ == "__main__":
    main()
