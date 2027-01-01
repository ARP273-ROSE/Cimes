"""Aiguille du Midi, arrivée du second tronçon : machinerie des câbles, guides d'entrée et treillis rouge (édifice
« midi_sommet_cables », même repère que « aiguille_du_midi » : x est, z sud, y depuis 3 600 m).

    python3 outils/complements/batisseurs/cables_sommet_midi.py     (après batiments_aiguille_midi.py ; peut être relancé)

Faits (fiche technique) : gare amont retour FIXE, deux poulies de retour, dont une à freins ; porteurs ancrés sur deux
tommes. D'après photos (références seulement) : deux longs tubes cintrés de chaque côté de chaque couloir, évasés au-delà
de la façade et ancrés dans le rocher ; treillis d'acier rouge au coin est, du rocher au toit.
ESTIMÉ : rayons, reculs et hauteurs des organes, longueur et ouverture des tubes, place exacte du treillis.
"""
import json
import math

import gares_sancy as gs
from aiguille_du_midi import COMPLEMENT
from gares_sancy import P

CLE, LIGNE = "midi_sommet_cables", "tph65_tph_aiguille_du_midi"
NEZ, AXE, QUAI = (-15.84, -43.84), (0.0662, 0.9978), 181.0
H, PENTE, V = 7.86, 0.9817, 10.0 - 0.2914          # porteur au quai, sa pente (banc_fonds_cables), axe des câbles
DY = 0.32
ZD, RD = 4.4, 1.20                                  # poulie de déviation du tracteur
ZR, RR = 6.6, 1.50                                  # poulie de retour, couchée
ZT, RT = 10.4, 1.20                                 # tomme d'ancrage
FERME = 14.1                                        # dessous des fermes de la halle, sur le quai


def m(lat, y, recul):
    """Repère de la gare (en travers vers l'est, hauteur sur le quai, recul depuis le nez) → édifice."""
    return [round(NEZ[0] + AXE[0] * recul + AXE[1] * lat, 3), round(QUAI + y, 3), round(NEZ[1] + AXE[1] * recul - AXE[0] * lat, 3)]


def traces():
    a = math.atan(PENTE)
    r = RD + gs.R_CABLE
    yc = H - DY + PENTE * (ZD - r * math.sin(a)) - r * math.cos(a)
    rp = r + DY * math.cos(a)                       # porteur concentrique, au-dessus
    tra, por = [[round(ZD - r * math.sin(a), 3)]], [[round(ZD - rp * math.sin(a), 3)]]
    for k in range(1, 8):
        t = a * (1 - k / 7)
        tra.append([round(ZD - r * math.sin(t), 3), round(yc + r * math.cos(t), 3)])
        por.append([round(ZD - rp * math.sin(t), 3), round(yc + rp * math.cos(t), 3)])
    yt, yp = yc + r, yc + rp
    rr = RR + gs.R_CABLE
    for k in range(0, 13):
        t = math.radians(90.0 * k / 12)
        tra.append([round(ZR + rr * math.sin(t), 3), round(yt, 3), round(rr * (1 - math.cos(t)), 3)])
    tra.append([round(ZR + rr, 3), round(yt, 3), round(V, 3)])
    rt = RT + 0.026
    for k in range(0, 13):
        t = math.radians(90.0 * k / 12)
        por.append([round(ZT + rt * math.sin(t), 3), round(yp - rt + rt * math.cos(t), 3)])
    return dict(yc=yc, yt=yt, yp=yp, tra=tra, por=por)


def construire():
    p, c = P(), traces()
    cap = round(-math.degrees(math.atan2(AXE[0], AXE[1])), 2)
    lat_axe = [AXE[1], 0.0, -AXE[0]]

    def boite(lat, y, recul, t, mat):
        p.append(dict(f="boite", c=gs.r2(m(lat, y, recul)), t=gs.r2(t), m=mat, cap=cap, solide=False))

    def barre(a, b, r, mat):
        p.append(dict(f="barre", c=gs.r2(m(*a)), b=gs.r2(m(*b)), r=r, m=mat))
    for s in (-1, 1):
        x = s * V
        # déviation du tracteur : de la pente à l'horizontale ; sabot du porteur juste au-dessus
        p.append(dict(f="poulie", c=m(x, c["yc"], ZD), axe=lat_axe, r=RD, r_cable=RD, rapport=s * 1.0, l=0.16, style="trous", m="rouge_poulie_m", ligne=LIGNE, cote=1))
        for d in (-0.20, 0.20):
            boite(x + d, c["yc"] - 0.15, ZD, [0.12, FERME - c["yc"] + 0.15, 0.24], "acier_sombre")
        barre((x - 0.26, c["yc"], ZD), (x + 0.26, c["yc"], ZD), 0.08, "acier_gris")
        pts = [(x, q[1] - 0.10, q[0]) for q in c["por"][1:9]]
        for a, b in zip(pts, pts[1:]):
            barre(a, b, 0.07, "acier_sombre")
        # poulie de retour couchée, pendue sous les fermes, et ses deux freins sur la jante (côté est)
        xr = s * (V - RR - gs.R_CABLE)
        p.append(dict(f="poulie", c=m(xr, c["yt"], ZR), axe=[0, 1, 0], r=RR, r_cable=RR, rapport=s * 1.0, l=0.18, style="roue", m="rouge_poulie_m", ligne=LIGNE, cote=1))
        barre((xr, c["yt"] - 0.3, ZR), (xr, FERME, ZR), 0.14, "acier_gris")
        boite(xr, c["yt"] - 0.50, ZR, [0.7, 0.20, 0.7], "acier_sombre")
        for dx, dz in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            barre((xr + 0.3 * dx, c["yt"] + 0.55, ZR + 0.3 * dz), (xr + 1.1 * dx, FERME, ZR + 1.1 * dz), 0.06, "acier_sombre")
        if s > 0:
            for dz in (-0.9, 0.9):
                boite(xr - math.sqrt(RR * RR - 0.81), c["yt"] - 0.18, ZR + dz, [0.34, 0.36, 0.30], "rose_frein")
        # tomme d'ancrage : tambour de bois et de béton sur un corbeau du mur du fond, tours morts
        yt = c["yp"] - RT - 0.026
        p.append(dict(f="poulie", c=m(x, yt, ZT), axe=lat_axe, r=RT - 0.02, r_cable=RT, rapport=0.0001, l=0.9, style="disque", m="bois_toit", ligne=LIGNE, cote=1))
        boite(x, yt - RT - 0.45, ZT + 1.6, [1.5, 0.45, 5.0], "beton")
        for d in (-0.62, 0.62):
            boite(x + d, yt - RT, ZT, [0.24, RT + 0.3, 1.1], "beton")
        for k in (1, 2, 3):
            xx = x - s * 0.10 * k
            for j in range(20):
                a, b = (math.radians(18 * (j + d)) for d in (0, 1))
                barre((xx, yt + 1.225 * math.sin(a), ZT + 1.225 * math.cos(a)), (xx, yt + 1.225 * math.sin(b), ZT + 1.225 * math.cos(b)), 0.026, "cable_machine")
        # guides : deux tubes de chaque côté, droits dans le couloir, évasés devant la façade ; consoles
        for cote in (-1, 1):
            for dy, long in ((0.5, 15.0), (2.6, 13.0)):
                prec = None
                for k in range(16):
                    dn = 3.0 + (long - 3.0) * k / 15            # (devant la cabine à quai, hors de ses portes)
                    e = 1.62 + 0.062 * max(0.0, dn - 7.5) ** 2
                    q = (s * 10.0 + cote * e, dy - PENTE * max(dn, 0.0), -dn)
                    if prec:
                        barre(prec, q, 0.11, "acier_gris")
                    if k in (2, 5, 8, 11, 14):
                        barre(q, (q[0] + cote * 1.3, q[1] - 0.9, q[2] + 0.5), 0.06, "galva")
                        barre(q, (q[0] + cote * 1.3, q[1] + 0.3, q[2] + 0.5), 0.05, "galva")
                    prec = q
    # treillis rouge du coin est : du rocher au bord du toit, incliné
    pied, tete = (16.5, -17.0, -10.2), (15.2, 12.2, -8.9)
    coins = [(-0.7, -0.7), (0.7, -0.7), (0.7, 0.7), (-0.7, 0.7)]

    def q(k, i):
        u = k / 10.0
        return tuple(pied[j] + (tete[j] - pied[j]) * u + (coins[i % 4][0] if j == 0 else coins[i % 4][1] if j == 2 else 0.0) for j in range(3))
    for i in range(4):
        barre(q(0, i), q(10, i), 0.10, "volet_rouge")
        for k in range(11):
            barre(q(k, i), q(k, i + 1), 0.05, "volet_rouge")
            if k < 10:
                barre(q(k, i), q(k + 1, i + 1), 0.05, "volet_rouge")
    return p, c


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    bati = next(e for e in d["edifices"] if e["cle"] == "aiguille_du_midi_bati")
    avant = len(bati["pieces"])
    # anciens guides (baguettes) et plateau du mât, remplacés ici
    bati["pieces"] = [q for q in bati["pieces"] if not (q["f"] == "barre" and q.get("m") == "acier_blanc" and q.get("r") == 0.09 and q["c"][2] < -43.0)
                      and not (q["f"] == "barre" and q.get("m") == "galva" and q.get("r") == 0.06 and q["c"][2] < -43.0)
                      and not (q["f"] == "boite" and q.get("m") == "volet_rouge" and q["t"][:2] == [2.8, 0.3])]
    p, c = construire()
    d["edifices"] = [e for e in d["edifices"] if e["cle"] != CLE] + [dict(
        cle=CLE, nom="Aiguille du Midi, câbles et guides de l'arrivée", x=bati["x"], z=bati["z"], y=bati["y"], cap=bati.get("cap", 0.0), pieces=p)]
    d["cables"][LIGNE].update(fond_porteur_amont=c["por"], fond_tracteur_amont=c["tra"])
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(CLE, len(p), "pièces ; retirées du bâti :", avant - len(bati["pieces"]), {k: round(c[k], 2) for k in ("yc", "yt", "yp")}, len(c["por"]), len(c["tra"]))


if __name__ == "__main__":
    main()
