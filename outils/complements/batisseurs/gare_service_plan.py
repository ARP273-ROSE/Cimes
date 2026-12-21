#!/usr/bin/env python3
"""Gare haute de la ligne de service (Plan de l'Aiguille) : abri accolé à la halle, ancrage des porteurs, renvoi du
tracteur.

    python outils/complements/batisseurs/gare_service_plan.py     (après gare_plan_aiguille.py, qui ouvre les baies)

Repère : nez de la gare dans le jeu, +z vers le fond (z = t), voies à ± 1,5 m. Le tracé des câbles est celui du moteur,
inchangé : porteurs à 3,6 m du quai (courte suspente) finissant à t = 13 m, tracteur 0,32 m dessous, renvoyé à t = 16,3 m vers
le bas ; plancher des nacelles au niveau du quai. ESTIMÉ : toutes les cotes de l'abri (aucun plan, aucune photo de ce côté).
"""
import json
import math

from aiguille_du_midi import COMPLEMENT

LIGNE = "tph3_ligne_de_service_aiguille_du_midi_1"
NEZ, FOND, PALIER = (1550.7, 1490.3), (0.5272, 0.8498), 2304.0
P = []


def b(x0, x1, y0, y1, z0, z1, m, solide=True):
    P.append(dict(f="boite", c=[round((x0 + x1) / 2, 2), y0, round((z0 + z1) / 2, 2)],
                  t=[round(x1 - x0, 2), round(y1 - y0, 2), round(z1 - z0, 2)], m=m, solide=solide))


def barre(p, q, r, m="acier_sombre"):
    P.append(dict(f="barre", c=list(p), b=list(q), r=r, m=m))


# ancrage : pour chaque voie, deux joues de béton (le tracteur passe entre elles) et la tête où entre le porteur
HC = 3.6                                                                # porteur au-dessus du quai (moteur : H_CABLE_NACELLE)
YR = HC - 0.32 - 0.30                                                    # axe de la poulie de renvoi du tracteur
for s in (-1.5, 1.5):
    for j in (-1, 1):
        b(s + j * 0.45 - 0.2, s + j * 0.45 + 0.2, 0.0, 4.3, 12.95, 15.2, "beton")
    b(s - 0.25, s + 0.25, HC - 0.18, 4.3, 12.95, 15.2, "beton")
    barre((s, HC, 12.4), (s, HC, 12.95), 0.10, "acier_gris")                          # culot du porteur
    b(s - 0.3, s + 0.3, HC - 0.2, HC + 0.2, 12.87, 12.95, "acier_sombre", False)      # plaque d'appui
    # poulie de renvoi du tracteur sur sa chaise, coffre où il descend
    barre((s - 0.05, YR, 16.3), (s + 0.05, YR, 16.3), 0.29, "volet_rouge")
    barre((s - 0.4, YR, 16.3), (s + 0.4, YR, 16.3), 0.05)
    for j in (-1, 1):
        barre((s + j * 0.35, 0.0, 16.3), (s + j * 0.35, YR + 0.2, 16.3), 0.07)
        barre((s + j * 0.35, YR, 16.3), (s + j * 0.35, 1.6, 15.2), 0.05)
    b(s - 0.3, s + 0.3, 0.0, 0.8, 16.4, 16.95, "acier_gris")

# abri : toit jusqu'au mur ouest de la halle (de biais), murs bardés, dalle sur son soubassement
HT = 7.35                                                               # (la potence du moteur monte à 6,9 m)
P.append(dict(f="prisme", c=[0, HT, 0], pts=[[5.6, -1.6], [-5.6, 19.5], [-5.6, 26.4], [5.6, 26.4]], h=0.35, m="tole_sombre"))
b(-5.3, 5.3, -4.0, -0.02, 15.9, 26.2, "beton")
for x, z0 in ((5.2, 11.0), (-5.2, 19.6)):
    b(x - 0.15, x + 0.15, -4.0, 2.4, z0, 26.2, "blanc_gris")
    b(x - 0.15, x + 0.15, 2.4, HT, z0, 26.2, "bardage_beige")
    for k in range(3 if x > 0 else 1):
        b(x - 0.19, x + 0.19, 3.6, 5.8, z0 + 1.3 + 4.6 * k, z0 + 4.5 + 4.6 * k, "vitre", False)
b(-5.35, 5.35, -4.0, 2.4, 26.0, 26.3, "blanc_gris")
b(-5.35, 5.35, 2.4, HT, 26.0, 26.3, "bardage_beige")
for z in (-0.8, 5.2):
    barre((5.2, -1.0, z), (5.2, HT, z), 0.15)
barre((5.2, HT - 0.2, -1.4), (5.2, HT - 0.2, 11.0), 0.18)
for z in (9.0, 18.0, 23.0):
    b(-0.9, 0.9, HT - 0.10, HT - 0.02, z, z + 0.25, "eclairage", False)
b(-1.6, 1.6, 4.45, 5.05, 13.0, 13.08, "panneau_bleu", False)
P.append(dict(f="texte", c=[0, 4.75, 12.96], t="Ligne de service", vers=-90.0, h=0.32, couleur=[1.0, 1.0, 1.0], lumineux=True))

P.append(dict(f="percement", c=[0, -0.45, 8.0], t=[9.0, 0.9, 16.4]))
# parcours d'essai (banc_chemin_pied) : le quai ; sous le dernier portique, entre ses poteaux (contrôlés par --poteaux)
P.append(dict(f="chemin", c=[0, 0, 0], nom="quai de service", pts=[[3.4, 0, 1.0], [3.4, 0, 9.0]]))
P.append(dict(f="chemin", c=[0, 0, 0], nom="portique de service, au milieu", pts=[[0, -0.3, -42.0], [0, -3.0, -50.0]]))

d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
e = dict(cle="gare_plan_service", nom="Plan de l'Aiguille — ligne de service", x=NEZ[0], z=NEZ[1], y=PALIER,
         cap=round(math.degrees(math.atan2(-FOND[0], FOND[1])), 2), pieces=P)
d["edifices"] = [q for q in d["edifices"] if q["cle"] != e["cle"]] + [e]
S = (" Plan de l'Aiguille, gare haute de la ligne de service : abri, baies, massifs d'ancrage, renvoi du"
     " tracteur ESTIMÉS (tracé des câbles inchangé).")
if S not in d["sources"]:
    d["sources"] += S
COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
print(len(P), "pièces ;", len(d["edifices"]), "édifices")
