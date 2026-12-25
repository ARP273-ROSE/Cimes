#!/usr/bin/env python3
"""Plan de l'Aiguille : machinerie des DEUX tronçons du téléphérique de l'Aiguille du Midi, dans la salle des machines de
gare_plan_aiguille.py. Organes FONCTIONNELS : pièces « poulie » et « contrepoids » du moteur (machinerie_gare.gd), liées
aux lignes par leur clé — chaque roue tourne à ω = v / r, v vitesse du câble tracteur de sa ligne, sens déduit ici du
trajet du câble ; les arbres des moteurs tournent RAPPORT fois plus vite ; les contrepoids des porteurs du tronçon 2
montent de la longueur de câble que la cabine appelle dans la portée (calculée par la ligne).

    python outils/complements/batisseurs/machinerie_plan_aiguille.py   (après gare_plan_aiguille.py, gare_service_plan.py
                                                                        et interieur_gares_midi.py ; peut être relancé)

D'après une vue éclatée de la gare (référence hors dépôt, rien n'en est copié), telle qu'on la lit :
- deux groupes moteurs sur un même plancher, au-dessus de la halle : grandes poulies couchées (arbre vertical) sur un
  réducteur à renvoi d'angle, arbre horizontal, frein, moteur électrique ; un groupe à deux poulies rouges jumelles avec
  un moteur de secours, l'autre à une poulie rouge et une poulie verte, deux moteurs en ligne ;
- les tracteurs arrivent des voies sur des poulies de déviation et des batteries de galets ;
- les porteurs du tronçon qui monte passent chacun sur un sabot courbe et plongent dans un puits où pend un contrepoids
  cylindrique ; un troisième puits, plus petit, sous la poulie verte : tension d'un tracteur.
Choix du jeu (la vue ne dit pas quel groupe sert quel tronçon) : poulies jumelles = tronçon 2, rouge + verte = tronçon 1,
contrepoids de tension du tracteur du tronçon 1 pendu sous la poulie verte, dans la halle.
ESTIMÉ : toutes les cotes (rayons des poulies 2,0 et 1,6 m, 1,0 m pour les déviations), le rapport des réducteurs (20, soit
~1 200 tr/min au moteur à pleine vitesse), la place de chaque organe, les masses (aucune fiche). Mesuré : axes et voies
des deux lignes du jeu, hauteur de leurs câbles en gare, vitesses des lignes (10 et 12,5 m/s, inchangées).
"""
import json
import math

from aiguille_du_midi import COMPLEMENT
from gare_plan_aiguille import T1, T2, Y_SALLE, X_PUITS, Z_PUITS, PROF_PUITS, H_CABLE

DX_CHARIOT = 0.2914                 # le porteur est en dedans de l'axe de la voie (chariot du jeu)
Y_TRACTEUR = 0.32                   # tracteur sous le porteur
Z_RENVOI, R_RENVOI = 16.3, 0.30     # poulie de renvoi du tracteur derrière le quai (du nez), son rayon ; câble de 2 cm
Y_ROUES = Y_SALLE + 1.9             # plan des grandes poulies couchées
R_DEV = 1.0                         # poulies de déviation (verticales) en tête des colonnes montantes
RAPPORT = 20.0                      # réducteur : tours du moteur par tour de poulie motrice
MAT = {"rouge_poulie_m": {"c": [0.78, 0.10, 0.09], "rug": 0.45, "metal": 0.3},
       "vert_poulie_m": {"c": [0.12, 0.55, 0.24], "rug": 0.45, "metal": 0.3},
       "orange_reducteur": {"c": [0.90, 0.45, 0.12], "rug": 0.5, "metal": 0.3},
       "bleu_moteur": {"c": [0.16, 0.42, 0.78], "rug": 0.5, "metal": 0.3},
       "rose_frein": {"c": [0.86, 0.36, 0.62], "rug": 0.5, "metal": 0.2},
       "jaune_secours": {"c": [0.93, 0.76, 0.12], "rug": 0.55, "metal": 0.2},
       "cable_machine": {"c": [0.17, 0.17, 0.18], "rug": 0.5, "metal": 0.6}}


def croix(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


class M(list):
    """Pièces de machinerie d'un édifice ; `ligne`, `cote` : brin de référence (x de la LIGNE) ; `entre` : +1 si ce brin
    ENTRE dans la gare quand il va vers l'amont (gare amont de sa ligne), −1 s'il en sort (gare aval)."""

    def __init__(self, ligne, cote):
        super().__init__()
        self.ligne, self.cote = ligne, cote

    def a(self, **k):
        for n in ("c", "b"):
            if n in k:
                k[n] = [round(v, 3) for v in k[n]]
        if "haut" in k:
            k["haut"] = round(k["haut"], 3)
        self.append({**k, "machinerie": True})

    def boite(self, c, t, m, cap=0.0, solide=False):
        self.a(f="boite", c=[round(v, 3) for v in c], t=[round(v, 3) for v in t], m=m, cap=cap, solide=solide)

    def barre(self, a, b, r, m):
        self.a(f="barre", c=[round(v, 3) for v in a], b=[round(v, 3) for v in b], r=r, m=m)

    def cyl(self, c, r, h, m):
        self.a(f="cylindre", c=[round(v, 3) for v in c], r=r, h=h, m=m, solide=False)

    def poulie(self, c, axe, r, contact, sens, m, style="roue", l=None, r_cable=None, rapport=1.0):
        """Roue de centre c et d'axe `axe` ; le câble la touche en `contact` et y file selon `sens` quand le brin de
        référence va vers l'amont : signe de ω = ((contact − c) × sens) · axe."""
        s = sum(u * v for u, v in zip(croix([p - q for p, q in zip(contact, c)], sens), axe))
        e = dict(f="poulie", c=[round(v, 3) for v in c], axe=list(axe), r=r, m=m, style=style, ligne=self.ligne,
                 cote=self.cote, rapport=round(math.copysign(rapport, s), 3))
        if l is not None:
            e["l"] = l
        if r_cable is not None:
            e["r_cable"] = r_cable
        self.a(**e)
        return math.copysign(1.0, s)


def groupe(m: M, a: float, R: float, zc: float, entre: float, m_b: str, moteurs: int, secours: bool, x_ref: float) -> None:
    """Boucle du tracteur d'une ligne dans le repère de sa gare (+z vers le fond) : brins à x = ± a, renvoi derrière le
    quai, colonnes montantes, poulies de déviation, deux poulies couchées de rayon R (motrice du côté x_ref, l'autre de
    matière m_b) reliées par le brin du fond, réducteur, arbre, frein, moteur(s).
    `entre` : sens (en z) du brin de référence, celui du côté x_ref, quand il va vers l'amont."""
    yt = H_CABLE - Y_TRACTEUR
    zr = Z_RENVOI + R_RENVOI + 0.02                 # colonne montante
    for sx in (-1.0, 1.0):
        x = sx * a
        s = entre if sx == x_ref else -entre        # sens en z de ce brin quand le brin de référence va vers l'amont
        # renvoi derrière le quai : le tracteur passe dessous et monte
        m.poulie([x, yt + R_RENVOI + 0.02, Z_RENVOI], [1, 0, 0], R_RENVOI, [x, yt, Z_RENVOI], [0, 0, s], "acier_gris", l=0.16)
        for d in (-0.14, 0.14):
            m.barre([x + d, yt + R_RENVOI, Z_RENVOI], [x + d, Y_SALLE - 0.5, Z_RENVOI], 0.05, "acier_sombre")
        # déviation en tête de colonne : le câble passe dessus et file à l'horizontale vers le fond
        cd = [x, Y_ROUES - R_DEV, zr + R_DEV]
        m.poulie(cd, [1, 0, 0], R_DEV, [x, Y_ROUES, zr + R_DEV], [0, 0, s], "acier_gris", l=0.2)
        for d in (-0.22, 0.22):
            m.barre([x + d, Y_SALLE, cd[2] - 0.7], [x + d, cd[1], cd[2]], 0.06, "acier_sombre")
            m.barre([x + d, Y_SALLE, cd[2] + 0.7], [x + d, cd[1], cd[2]], 0.06, "acier_sombre")
        m.barre([x - 0.3, cd[1], cd[2]], [x + 0.3, cd[1], cd[2]], 0.07, "acier_sombre")
        # brin droit jusqu'à sa grande poulie
        m.barre([x, Y_ROUES, zr + R_DEV], [x, Y_ROUES, zc], 0.02, "cable_machine")
        # grande poulie couchée : contact au point de tangence du brin droit
        motrice = sx == x_ref
        cp = [x - sx * R, Y_ROUES, zc]
        sg = m.poulie(cp, [0, 1, 0], R, [x, Y_ROUES, zc], [0, 0, s], "rouge_poulie_m" if motrice else m_b, l=0.26)
        if motrice:
            # réducteur à renvoi d'angle sous la poulie, arbre de sortie vertical, arbre d'entrée horizontal vers le fond
            m.boite([cp[0], Y_SALLE, zc], [1.5, 1.05, 1.5], "orange_reducteur", solide=True)
            m.a(f="poulie", c=[cp[0], Y_SALLE + 1.4, zc], axe=[0, 1, 0], r=0.2, l=0.7, style="arbre", m="acier_gris",
                ligne=m.ligne, cote=m.cote, r_cable=R, rapport=sg)
            ya = Y_SALLE + 0.62
            z = zc + 0.75
            def arbre(z0, z1):
                m.a(f="poulie", c=[cp[0], ya, (z0 + z1) / 2], axe=[0, 0, 1], r=0.09, l=round(z1 - z0, 3), style="arbre",
                    m="acier_gris", ligne=m.ligne, cote=m.cote, r_cable=R, rapport=sg * RAPPORT)
            arbre(z, z + 0.9)
            # frein : disque sur l'arbre rapide, étrier rose sur son bâti
            m.a(f="poulie", c=[cp[0], ya, z + 1.0], axe=[0, 0, 1], r=0.42, l=0.05, style="disque", m="acier_gris",
                ligne=m.ligne, cote=m.cote, r_cable=R, rapport=sg * RAPPORT)
            m.boite([cp[0] + 0.36, Y_SALLE, z + 1.0], [0.3, ya - Y_SALLE + 0.25, 0.3], "rose_frein")
            m.boite([cp[0] - 0.36, Y_SALLE, z + 1.0], [0.3, ya - Y_SALLE + 0.25, 0.3], "rose_frein")
            z += 1.1
            for k in range(moteurs):
                arbre(z, z + 0.5)
                m.boite([cp[0], Y_SALLE, z + 1.5], [1.2, 1.15, 2.0], "bleu_moteur", solide=True)
                m.boite([cp[0], Y_SALLE + 1.15, z + 1.5], [0.7, 0.3, 0.9], "acier_sombre")
                z += 2.5
            if secours:
                # moteur de secours (thermique) à côté du réducteur, non accouplé en marche normale : fixe
                m.boite([cp[0] + sx * 2.3, Y_SALLE, zc + 2.4], [1.1, 1.3, 2.2], "jaune_secours", solide=True)
                m.barre([cp[0] + sx * 1.75, ya, zc + 1.6], [cp[0] + sx * 0.75, ya, zc + 0.3], 0.06, "acier_sombre")
        else:
            m.cyl([cp[0], Y_SALLE, zc], 0.5, Y_ROUES - Y_SALLE - 0.2, m_b)
            m.boite([cp[0], Y_SALLE, zc], [1.3, 0.25, 1.3], "acier_sombre")
    # brin du fond, d'une poulie à l'autre
    m.barre([-(a - R), Y_ROUES, zc + R], [a - R, Y_ROUES, zc + R], 0.02, "cable_machine")


def troncon2() -> M:
    """Départ du tronçon 2 (gare AVAL de sa ligne) : x de l'édifice = x de la ligne ; le brin de référence (x < 0) SORT
    de la gare quand il va vers l'amont."""
    m = M(T2, -1)
    groupe(m, 10.0 - DX_CHARIOT, 2.0, 21.6, -1.0, "rouge_poulie_m", 1, True, -1.0)
    # porteurs : chaque porteur (ancré au sommet) passe sur un sabot courbe au-dessus de son puits et porte un
    # contrepoids, qui MONTE quand la cabine creuse le câble dans la portée (gain 1 : pas de mouflage)
    R_S = 1.6
    for sx in (-1.0, 1.0):
        x = sx * X_PUITS
        m.barre([x, H_CABLE, 13.0], [x, H_CABLE, Z_PUITS - R_S], 0.025, "cable_machine")
        pts = [(H_CABLE - R_S + R_S * math.cos(t), Z_PUITS - R_S + R_S * math.sin(t)) for t in [k * math.pi / 12 for k in range(7)]]
        for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
            m.barre([x, y0, z0], [x, y1, z1], 0.025, "cable_machine")
            m.barre([x, y0 - 0.13, z0 - 0.05], [x, y1 - 0.13, z1 - 0.05], 0.1, "rose_frein")
        m.barre([x, H_CABLE - R_S, Z_PUITS - R_S], [x, H_CABLE - 0.3, Z_PUITS - R_S], 0.09, "acier_sombre")
        m.barre([x, H_CABLE - R_S, Z_PUITS - R_S], [x, H_CABLE - R_S, Z_PUITS - 0.3], 0.09, "acier_sombre")
        m.barre([x - 2.9, H_CABLE - R_S, Z_PUITS - R_S], [x + 2.9, H_CABLE - R_S, Z_PUITS - R_S], 0.16, "acier_sombre")
        for d in (-2.9, 2.9):
            m.barre([x + d, 0.0, Z_PUITS - R_S], [x + d, H_CABLE - R_S, Z_PUITS - R_S], 0.14, "acier_sombre")
        m.a(f="contrepoids", c=[x, -PROF_PUITS + 1.5, Z_PUITS], r=2.3, h=3.0, m="acier_sombre", ligne=T2, brin="porteur",
            cote=sx, gain=1.0, course=[0.0, 17.0], haut=H_CABLE - R_S)
    return m


def troncon1() -> M:
    """Arrivée du tronçon 1 (gare AMONT de sa ligne) : x de l'édifice = −x de la ligne ; le brin de référence (x de
    l'édifice < 0, x de la ligne > 0) ENTRE dans la gare quand il va vers l'amont."""
    m = M(T1, 1)
    a, R, zc = 4.0 - DX_CHARIOT, 1.6, 22.6
    groupe(m, a, R, zc, 1.0, "vert_poulie_m", 2, False, -1.0)
    # tension du tracteur : contrepoids pendu sous la poulie verte, dans la halle, entre quatre guides
    xg, yb = a - R, 8.6
    for dx, dz in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
        m.barre([xg + dx * 1.0, yb - 1.6, zc + dz * 1.0], [xg + dx * 1.0, Y_SALLE - 0.5, zc + dz * 1.0], 0.06, "acier_sombre")
    for dz in (-1, 1):
        m.barre([xg - 1.0, yb - 1.6, zc + dz * 1.0], [xg + 1.0, yb - 1.6, zc + dz * 1.0], 0.06, "acier_sombre")
    m.a(f="contrepoids", c=[xg, yb, zc], r=0.8, h=1.6, m="vert_poulie_m", ligne=T1, brin="tracteur", gain=-1.0,
        course=[-1.2, 1.2], haut=Y_SALLE - 0.5)
    return m


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    d.setdefault("matieres", {}).update(MAT)
    ed = {e["cle"]: e for e in d["edifices"]}
    for cle, m in (("gare_plan_aiguille_t2", troncon2()), ("gare_plan_aiguille_t1", troncon1())):
        ed[cle]["pieces"] = [q for q in ed[cle]["pieces"] if not q.get("machinerie")] + list(m)
        print("%-24s %3d pièces dont %d de machinerie (%d poulies ou arbres, %d contrepoids)" % (
            cle, len(ed[cle]["pieces"]), len(m), sum(q["f"] == "poulie" for q in m), sum(q["f"] == "contrepoids" for q in m)))
    # le tracteur monte derrière le quai jusqu'au centre de sa poulie de déviation (réglages de ligne, porte.gd)
    d["cables"][T2]["renvoi_tracteur_aval"] = round(Y_ROUES - R_DEV, 2)
    d["cables"][T1]["renvoi_tracteur_amont"] = round(Y_ROUES - R_DEV, 2)
    # ordre des édifices : celui d'avant (la ligne de service après les deux gares)
    cles = [e["cle"] for e in d["edifices"]]
    if cles.index("gare_plan_service") < cles.index("gare_plan_aiguille_t1"):
        d["edifices"] = [e for e in d["edifices"] if e["cle"] != "gare_plan_service"] + [ed["gare_plan_service"]]
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
