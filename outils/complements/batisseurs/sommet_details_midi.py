"""Aiguille du Midi, détails du sommet (édifice « aiguille_du_midi_details », même repère que « aiguille_du_midi » :
x vers l'est, z vers le sud, y depuis 3 600 m) : chevalet rouge au-dessus de l'arrivée des câbles, arcs-guides à
l'entrée des deux couloirs de la gare, coupole sur le toit du piton nord, « tube » vitré accroché à la face ouest du
piton central, terrasses à garde-corps (toit de la gare, bout du tube).

D'après un schéma d'ensemble du sommet (référence hors dépôt, rien n'en est copié) : la disposition générale (gare au
piton nord, passerelle, ascenseur, galerie vers le Panoramic) est celle du bâtisseur aiguille_du_midi.py ; ici, seulement
des pièces ajoutées, sans toucher au rocher ni au chemin à pied gare → passerelle → galerie → Panoramic (le tube et le
chevalet sont sans collision, les terrasses sont hors de ce chemin).
Mesuré (relevé de surface de l'IGN, déjà dans aiguille_du_midi.py) : quai de la gare à 3 781 m, toit de la halle à
3 794 m, voies à ± 10 m de l'axe, pente du câble au nez 0,96, rocher du piton central.
ESTIMÉ : toutes les cotes des pièces ajoutées (aucun plan) — place, taille et hauteur du chevalet, longueur et
évasement des arcs-guides, diamètre de la coupole, tracé et section du tube, taille des terrasses.

Usage : python3 outils/complements/batisseurs/sommet_details_midi.py (puis outils/completer_station.py).
"""
import json
import math

from aiguille_du_midi import COMPLEMENT, Pieces

CLE = "aiguille_du_midi_details"
GARE = (-15.84, -43.84)              # nez de la gare (bout amont de la ligne), repère de l'édifice
AXE = (0.0662, 0.9978)               # sens de la montée (vers le sud)
VOIE = 10.0                          # demi-écart des voies
QUAI = 181.0                         # 3 781 m
PENTE = 0.96                         # pente du câble au nez (cabine qui monte jusqu'au quai)
TOIT = 194.3                         # dessus de la dalle de toit de la halle (3 794 m + dalle)
ROUGE = "volet_rouge"


def sur_voie(d: float, s: float, e: float = 0.0) -> tuple[float, float]:
    """Point à d m avant le nez (vers le nord, d > 0), sur la voie s (-1 ouest, +1 est), décalé de e en travers."""
    tx, tz = AXE[1], -AXE[0]          # (en travers, vers l'est)
    return (GARE[0] - AXE[0] * d + tx * (s * VOIE + e), GARE[1] - AXE[1] * d + tz * (s * VOIE + e))


def chevalet(p: Pieces) -> None:
    """Portique rouge en travers des deux couloirs, contre la façade nord, 11 m avant le nez : la cabine y passe
    10,6 m plus bas que le quai, le câble et le chariot vers 3 778-3 780 m ; poutre haute à 3 783-3 784,6 m, trois
    pieds hors des voies, du pied de la façade (3 760 m) à la poutre (ESTIMÉ)."""
    d = 11.0
    cap = -math.degrees(math.atan2(AXE[0], AXE[1]))
    y0, y1 = 160.0, 183.0
    for e in (-VOIE - 6.5, 0.0, VOIE + 6.5):          # pieds : à 6,5 m des voies, et entre elles (rocher de la halle)
        x, z = sur_voie(d, 0, e)
        p.boite([x, y0, z], [1.2, y1 - y0, 1.2], ROUGE, cap=cap, solide=False)
        p.boite([x, y0, z], [2.4, 0.6, 2.4], "beton", cap=cap, solide=False)
    x, z = sur_voie(d, 0)
    p.boite([x, y1, z], [2 * VOIE + 14.2, 1.6, 1.4], ROUGE, cap=cap, solide=False)
    p.boite([x, y1 + 1.6, z], [2 * VOIE + 15.0, 0.25, 2.0], "galva", cap=cap, solide=False)    # passerelle de visite
    for s in (-1, 1):
        # deux bras jusqu'à la façade nord de la gare, au-dessus des couloirs (hors du passage des câbles)
        for e in (-4.2, 4.2):
            xa, za = sur_voie(d / 2 + 1.0, s, e)
            p.boite([xa, y1 + 0.3, za], [0.7, 0.7, d - 2.0], ROUGE, cap=cap, solide=False)
        # sabots de guidage au-dessus de chaque voie, sous la poutre (2 m au-dessus du chariot)
        xs, zs = sur_voie(d, s)
        p.boite([xs, y1 - 0.9, zs], [3.2, 0.9, 1.0], ROUGE, cap=cap, solide=False)


def arcs_guides(p: Pieces) -> None:
    """Tubes évasés de part et d'autre de chaque couloir, à mi-hauteur de cabine, suivant la pente d'arrivée : 2,6 m
    de l'axe au nez, 4,2 m à 9 m devant (ESTIMÉ, caisse de 3 m de large) ; consoles vers les parois."""
    cap0 = -math.degrees(math.atan2(AXE[0], AXE[1]))
    n = 9
    for s in (-1, 1):
        for cote in (-1, 1):
            for k in range(n):
                d0, d1 = float(k), float(k + 1)
                e0, e1 = 2.6 + 0.02 * d0 * d0, 2.6 + 0.02 * d1 * d1
                (xa, za), (xb, zb) = sur_voie(d0, s, cote * e0), sur_voie(d1, s, cote * e1)
                y = QUAI - PENTE * (d0 + d1) / 2 + 1.3
                lg = math.hypot(xb - xa, zb - za) + 0.05
                cap = -math.degrees(math.atan2(xb - xa, zb - za))
                p.boite([(xa + xb) / 2, y - 0.09, (za + zb) / 2], [0.18, 0.18, lg], "acier_blanc", cap=cap, solide=False)
                if k % 3 == 0:
                    xc, zc = sur_voie(d0 + 0.5, s, cote * (e0 + 0.6))
                    p.boite([xc, y - 0.9, zc], [0.14, 0.9, 0.14], "galva", cap=cap0, solide=False)


def coupole(p: Pieces) -> None:
    """Coupole blanche sur le toit du piton nord, côté sud-ouest (tambour et calotte en quatre tranches, ESTIMÉ)."""
    cx, cz, y = -28.0, -21.0, 193.12
    p.cyl([cx, y, cz], 3.0, 1.6, "blanc_gris")
    y += 1.6
    for r0, r1, h in ((3.0, 2.75, 0.8), (2.75, 2.2, 0.8), (2.2, 1.35, 0.7), (1.35, 0.25, 0.6)):
        p.cyl([cx, y, cz], r0, h, "acier_blanc", r2=r1)
        y += h
    p.boite([cx + 0.35, 194.72, cz], [0.5, 2.9, 0.08], "acier_sombre", solide=False)     # fente d'observation
    for k in range(8):                                                                   # garde-corps rond
        a0 = 2 * math.pi * k / 8
        p.boite([cx + 4.2 * math.cos(a0), 193.12, cz + 4.2 * math.sin(a0)], [0.06, 1.1, 0.06], "galva", solide=False)
    p.append(dict(f="garde_corps", c=[cx, 193.12, cz], r=4.2, h=1.1, m="galva"))


def tube(p: Pieces) -> None:
    """« Tube » : couloir vitré de 2,6 × 2,6 m accroché à la face ouest du piton central, du bout sud de la passerelle
    vers le sud (18 m), sur consoles ; terrasse au bout. Tracé et cotes ESTIMÉS. Sans collision (pas sur le chemin)."""
    x, z0, z1, y = 2.2, 0.0, 18.0, 179.0
    L = z1 - z0
    zc = (z0 + z1) / 2
    p.boite([x, y - 0.3, zc], [2.8, 0.3, L], "beton", solide=False)
    p.boite([x, y + 2.6, zc], [2.9, 0.25, L + 0.2], "alu", solide=False)
    for s in (-1, 1):
        p.boite([x + s * 1.35, y, zc], [0.05, 2.6, L], "verre", solide=False)
    for k in range(int(L // 2) + 1):
        zk = z0 + 2.0 * k
        for s in (-1, 1):
            p.boite([x + s * 1.38, y - 0.3, zk], [0.12, 3.15, 0.12], "galva", solide=False)
        p.boite([x - 2.4, y - 3.5, zk], [0.2, 3.2, 0.2], "galva", solide=False)            # console vers le rocher
    # terrasse au bout du tube, garde-corps sur trois côtés
    zt0, zt1 = z1, z1 + 5.0
    p.boite([x + 0.5, y - 0.3, (zt0 + zt1) / 2], [6.0, 0.3, zt1 - zt0], "platelage", solide=False)
    p.boite([x - 2.5, y, (zt0 + zt1) / 2], [0.05, 1.1, zt1 - zt0], "garde", solide=False)
    p.boite([x + 0.5, y, zt1], [6.0, 1.1, 0.05], "garde", solide=False)
    p.boite([x + 3.5, y, (zt0 + zt1) / 2], [0.05, 1.1, zt1 - zt0], "garde", solide=False)


def terrasse_gare(p: Pieces) -> None:
    """Terrasse sur le toit de la halle de la gare (platelage, garde-corps au nord et à l'ouest, ESTIMÉ)."""
    x0, x1, z0, z1 = -28.6, -3.0, -46.6, -33.0
    p.boite([(x0 + x1) / 2, TOIT, (z0 + z1) / 2], [x1 - x0, 0.1, z1 - z0], "platelage", solide=False)
    p.boite([(x0 + x1) / 2, TOIT + 0.1, z0], [x1 - x0, 1.1, 0.06], "garde", solide=False)
    p.boite([x0, TOIT + 0.1, (z0 + z1) / 2], [0.06, 1.1, z1 - z0], "garde", solide=False)
    for k in range(int((x1 - x0) // 2.5) + 1):
        p.boite([x0 + 2.5 * k, TOIT + 0.1, z0], [0.08, 1.15, 0.08], "galva", solide=False)


def details() -> dict:
    p = Pieces()
    chevalet(p)
    arcs_guides(p)
    coupole(p)
    tube(p)
    terrasse_gare(p)
    return p


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    base = next(e for e in d["edifices"] if e["cle"] == "aiguille_du_midi")
    mats = d.get("matieres", {})
    p = details()
    manque = sorted({q["m"] for q in p} - set(mats))
    if manque:
        raise SystemExit("matières absentes du complément : %s" % manque)
    neuf = dict(cle=CLE, nom="Aiguille du Midi — détails du sommet", x=base["x"], z=base["z"], y=base["y"], cap=0.0, pieces=p)
    d["edifices"] = [e for e in d["edifices"] if e.get("cle") != CLE] + [neuf]
    phrase = ("Aiguille du Midi, détails du sommet d'après un schéma d'ensemble (référence hors dépôt) : chevalet rouge"
              " au-dessus de l'arrivée des câbles, arcs-guides à l'entrée des deux couloirs, coupole sur le toit du piton"
              " nord, « tube » vitré sur la face ouest du piton central avec sa terrasse, terrasse sur le toit de la gare ;"
              " toutes les cotes ESTIMÉES")
    if phrase not in d["sources"]:
        d["sources"] = d["sources"].rstrip(". ") + ". " + phrase + "."
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False), encoding="utf-8")
    print("%-28s %3d pièces" % (CLE, len(p)))


if __name__ == "__main__":
    main()
