#!/usr/bin/env python3
"""Téléphérique de l'Aiguille du Midi : aménagement des gares de Chamonix et du Plan de l'Aiguille (deux bâtiments), ajouté
aux édifices de gare_aval_aiguille.py et gare_plan_aiguille.py : bardages à lames, luminaires, panneaux de lieu en texte
simple, bancs, portillons, poulies de renvoi visibles, marquage des quais.

    python outils/complements/batisseurs/interieur_gares_midi.py     (après ces deux bâtisseurs ; peut être relancé)

ESTIMÉ : toutes les places et tailles (aucun plan). Rien de plein au gabarit des cabines (voies à ± 4 m à Chamonix et à
l'arrivée du Plan, ± 10 m au départ du second tronçon) ni sur les passages. Aucun logo ni nom d'exploitant.
"""
import json

from aiguille_du_midi import COMPLEMENT

d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
ED = {q["cle"]: q for q in d["edifices"]}
for c in ("gare_aval_aiguille_midi", "gare_plan_aiguille_t1", "gare_plan_aiguille_t2"):
    ED[c]["pieces"] = [q for q in ED[c]["pieces"] if not q.get("amenagement")]


class G:
    def __init__(self, cle):
        self.p = ED[cle]["pieces"]

    def a(self, **k):
        self.p.append({**k, "amenagement": True})

    def b(self, x0, x1, y0, y1, z0, z1, m, solide=False):
        self.a(f="boite", c=[round((x0 + x1) / 2, 2), round(y0, 3), round((z0 + z1) / 2, 2)],
               t=[round(x1 - x0, 2), round(y1 - y0, 3), round(z1 - z0, 2)], m=m, solide=solide)

    def barre(self, a, b, r, m):
        self.a(f="barre", c=list(a), b=list(b), r=r, m=m)

    def texte(self, x, y, z, vers, t, h, c=(1.0, 1.0, 1.0)):
        self.a(f="texte", c=[x, y, z], t=t, vers=vers, h=h, couleur=list(c), lumineux=True)

    def banc(self, x0, x1, z0, z1):
        self.b(x0, x1, 0.38, 0.46, z0, z1, "platelage", True)
        long_x = x1 - x0 > z1 - z0
        for u in (0.12, 0.88):
            if long_x:
                xx = x0 + (x1 - x0) * u
                self.b(xx - 0.05, xx + 0.05, 0.0, 0.38, z0 + 0.05, z1 - 0.05, "acier_sombre")
            else:
                zz = z0 + (z1 - z0) * u
                self.b(x0 + 0.05, x1 - 0.05, 0.0, 0.38, zz - 0.05, zz + 0.05, "acier_sombre")

    def poulie(self, x, y, z, r):
        """Poulie de renvoi verticale (axe en travers) : jante rouge, flasques sombres, moyeu, chaise d'acier."""
        self.barre((x - 0.16, y, z), (x + 0.16, y, z), r, "volet_rouge")
        for s in (-1, 1):
            self.barre((x + s * 0.17, y, z), (x + s * 0.21, y, z), r * 0.80, "acier_sombre")
            self.barre((x + s * 0.22, y, z), (x + s * 0.25, y, z), r * 0.30, "acier_blanc")
            self.barre((x + s * 0.45, y, z), (x + s * 0.45, y + r + 1.4, z - 0.9), 0.10, "acier_sombre")
            self.barre((x + s * 0.45, y, z), (x + s * 0.45, y + r + 1.4, z + 0.9), 0.10, "acier_sombre")
        self.barre((x - 0.6, y, z), (x + 0.6, y, z), 0.14, "acier_sombre")


# --- Chamonix (halle ± 9 m, fond à 27 m, voies ± 4 m) -----------------------------------------------------------------
g = G("gare_aval_aiguille_midi")
g.b(-8.9, 8.9, 0.0, 3.0, 26.88, 26.98, "clair")
g.b(-7.0, 7.0, 6.2, 9.9, 26.86, 26.98, "panneau_bleu")
g.texte(0.0, 9.05, 26.82, -90.0, "AIGUILLE DU MIDI", 1.0)
g.texte(0.0, 7.95, 26.82, -90.0, "Plan de l'Aiguille 2 317 m", 0.55)
g.texte(0.0, 7.0, 26.82, -90.0, "Aiguille du Midi 3 777 m", 0.55)
for s, t in ((-1, "QUAI 1"), (1, "QUAI 2")):
    g.b(s * 8.0 - 0.75, s * 8.0 + 0.75, 3.35, 4.1, 0.86, 0.96, "panneau_bleu")
    g.texte(s * 8.0, 3.72, 0.82, -90.0, t, 0.42)
    g.b(s * 8.0 - 0.75, s * 8.0 + 0.75, 3.35, 4.1, 12.04, 12.14, "panneau_bleu")
    g.texte(s * 8.0, 3.72, 12.18, 90.0, t, 0.42)
    for k in range(4):
        g.b(s * 8.0 - 0.09, s * 8.0 + 0.09, 4.12, 4.19, 1.6 + 2.6 * k, 3.4 + 2.6 * k, "eclairage")
    for k in range(3):
        g.b(s * 8.93 - 0.05, s * 8.93 + 0.05, 9.0, 9.2, 13.5 + 4.2 * k, 16.5 + 4.2 * k, "eclairage")
    # contrôle : portillons entre la halle et le quai, bras vitrés (passages libres au milieu et le long des murs)
    for k in range(3):
        x = s * (2.6 + 1.5 * k)
        g.b(x - 0.14, x + 0.14, 0.0, 1.02, 17.2, 18.4, "acier_gris", True)
        g.b(x - 0.10, x + 0.10, 1.02, 1.05, 17.3, 18.3, "eclairage")
        g.b(min(x, x + s * 0.55), max(x, x + s * 0.55), 0.35, 0.95, 17.78, 17.82, "verre") if k < 2 else None
    g.poulie(s * 4.0, 11.2, 23.6, 1.7)
    g.b(s * 4.0 - 0.9, s * 4.0 + 0.9, 14.3, 14.6, 21.5, 26.9, "acier_sombre")
    g.b(s * 7.1 - 0.06, s * 7.1 + 0.06, 0.003, 0.012, 0.6, 14.0, "bande_jaune")
    g.banc(s * 5.0 - 1.2, s * 5.0 + 1.2, 23.6, 24.05)

# --- Plan de l'Aiguille, arrivée du premier tronçon (murs ± 9 m, longueur 13 m, voies ± 4 m) -------------------------------
g = G("gare_plan_aiguille_t1")
for s in (-1, 1):
    v = 180.0 if s > 0 else 0.0
    x1 = 7.6 if s > 0 else -9.0                                        # face intérieure du mur
    xm = x1 + s * 0.3
    g.b((x1 - s * 0.04) - 0.05, (x1 - s * 0.04) + 0.05, 5.4, 7.3, 2.4, 10.4, "panneau_bleu")
    g.texte(x1 - s * 0.14, 6.72, 6.4, v, "PLAN DE L'AIGUILLE", 0.68)
    g.texte(x1 - s * 0.14, 5.86, 6.4, v, "2 317 m", 0.5)
    g.b((x1 - s * 0.04) - 0.05, (x1 - s * 0.04) + 0.05, 0.0, 2.6, 0.4, 12.8, "clair")
    g.b((x1 - s * 0.07) - 0.07, (x1 - s * 0.07) + 0.07, 2.65, 2.8, 0.6, 12.6, "eclairage")
    for k in range(3):                                                  # baies hautes dans les murs, des deux côtés
        g.b(xm - 0.36, xm + 0.36, 9.0, 12.2, 1.2 + 4.0 * k, 4.2 + 4.0 * k, "vitre")
        for zz in (1.15 + 4.0 * k, 4.25 + 4.0 * k):
            g.b(xm - 0.39, xm + 0.39, 8.9, 12.3, zz - 0.05, zz + 0.05, "acier_sombre")
    g.b(xm - 0.42, xm + 0.42, 13.2, 14.4, -0.4, 13.0, "bois_rouge")      # bandeau de bois sous le toit
    g.b(s * 7.1 - 0.06, s * 7.1 + 0.06, 0.081, 0.09, 0.0, 10.0, "bande_jaune")
    g.b(s * 4.0 - 1.2, s * 4.0 + 1.2, 14.0, 14.12, 1.0, 1.3, "eclairage")
    g.b(s * 4.0 - 1.2, s * 4.0 + 1.2, 14.0, 14.12, 9.0, 9.3, "eclairage")
g.b(-2.3, 2.3, 4.3, 5.9, 12.4, 12.5, "panneau_bleu")
g.texte(0.0, 5.4, 12.36, -90.0, "Correspondance", 0.42)
g.texte(0.0, 4.75, 12.36, -90.0, "Aiguille du Midi 3 777 m", 0.32)
for x in (-2.2, 2.2):
    g.barre((x, 5.9, 12.45), (x, 13.2, 12.45), 0.04, "galva")

# --- Plan de l'Aiguille, départ du second tronçon (murs ± 15,5 m, corps central |x| < 5,8 m, halle z 16 à 41 m, voies ± 10 m)
g = G("gare_plan_aiguille_t2")
for q in g.p:                                                           # bardage nervuré par la matière
    if q["f"] in ("boite", "toit") and q["m"] == "enduit_beige":
        q["m"] = "bardage_beige"
g.p[:] = [q for q in g.p if not (q["f"] == "fenetres" and q.get("n") == 60)]
g.b(-5.6, 5.6, 6.4, 9.6, 15.02, 15.12, "panneau_bleu")
g.texte(0.0, 8.8, 15.16, 90.0, "AIGUILLE DU MIDI", 0.95)
g.texte(0.0, 7.6, 15.16, 90.0, "3 777 m", 0.75)
g.texte(0.0, 6.8, 15.16, 90.0, "Départ du second tronçon", 0.38)
g.b(-5.4, 5.4, 3.12, 3.18, 1.0, 1.2, "eclairage")
g.b(-5.4, 5.4, 3.12, 3.18, 7.0, 7.2, "eclairage")
g.b(-5.4, 5.4, 3.12, 3.18, 13.0, 13.2, "eclairage")
for x in (-12.5, -4.2, 4.2, 12.5):
    for k in range(4):
        g.b(x - 0.12, x + 0.12, 11.85, 11.97, 18.0 + 5.8 * k, 21.6 + 5.8 * k, "eclairage")
for s in (-1, 1):
    g.b(s * 15.42 - 0.05, s * 15.42 + 0.05, 0.0, 2.8, 0.4, 15.6, "clair")
    g.b(s * 15.40 - 0.06, s * 15.40 + 0.06, 2.85, 3.0, 0.6, 15.4, "eclairage")
    g.b(s * 13.5 - 0.06, s * 13.9 + 0.06, 0.081, 0.09, 0.0, 14.0, "bande_jaune")
    g.b(s * 6.2 - 0.06, s * 6.2 + 0.06, 0.081, 0.09, 0.0, 14.0, "bande_jaune")
    for k in range(5):                                                  # fenêtres de la halle, dans le bardage
        if s < 0 and k < 4:                                             # (baie de la ligne de service)
            continue
        g.b(s * 15.8 - 0.36, s * 15.8 + 0.36, 5.2, 7.6, 17.0 + 4.6 * k, 20.2 + 4.6 * k, "vitre")
        g.b(s * 15.8 - 0.40, s * 15.8 + 0.40, 5.0, 5.2, 16.9 + 4.6 * k, 20.3 + 4.6 * k, "blanc_gris")
g.b(15.36, 15.46, 0.0, 2.8, 16.4, 40.6, "clair")
for z in (27.0, 32.4):
    g.banc(5.0, 5.5, z, z + 2.4)

# sols finis, 8 cm au-dessus de la dalle : la neige du terrain affiché la perçait par plaques. Hors du passage des cabines.
g = G("gare_plan_aiguille_t1")
g.b(-2.2, 2.2, -0.1, 0.08, -0.5, 13.0, "sol_gare", True)
for x0, x1 in ((-8.95, -5.9), (5.9, 7.55)):
    g.b(x0, x1, -0.1, 0.08, -0.5, 13.0, "sol_gare", True)
g = G("gare_plan_aiguille_t2")
# (ouvert sur la fosse de contrepoids du milieu de la halle, parapet compris)
from gare_plan_aiguille import PUITS, R_PUITS, Z_PUITS  # noqa: E402
FX0, FX1, FZ0, FZ1 = PUITS[-1][1][0] - R_PUITS - 0.3, PUITS[-1][1][0] + R_PUITS + 0.3, Z_PUITS - R_PUITS - 0.3, Z_PUITS + R_PUITS + 0.3
for x0, x1, z0, z1 in ((-7.9, 7.9, -0.5, 16.0), (12.1, 15.4, -0.5, 16.0), (-15.4, -12.1, -0.5, 14.9), (-5.3, 5.3, 16.0, FZ0),
                       (-5.3, FX0, FZ0, 24.3), (FX1, 5.3, FZ0, 24.3), (12.7, 15.4, 16.0, 24.3), (-2.2, FX0, 24.3, FZ1),
                       (FX1, 15.4, 24.3, FZ1), (-2.2, 15.4, FZ1, 41.0)):
    g.b(x0, x1, -0.1, 0.08, z0, z1, "sol_gare", True)

for c, x0, x1, z0, z1 in (("gare_plan_aiguille_t1", -8.95, 7.55, -0.6, 13.2), ("gare_plan_aiguille_t2", -15.45, 15.45, -0.6, 41.5)):
    G(c).a(f="percement", c=[round((x0 + x1) / 2, 2), -0.45, round((z0 + z1) / 2, 2)], t=[round(x1 - x0, 2), 0.9, round(z1 - z0, 2)])

# esplanade de Chamonix : talus de neige damée de 6 m autour de la dalle (son chant se voyait tout du long)
g = G("gare_aval_aiguille_midi")
X, Z0, Z1, E, Y = 35.0, 43.0, 71.0, 6.0, -2.0
h, b = -0.03 - Y, 0.1
for q in ([[-X, Z1, h], [X, Z1, h], [X, Z1 + E, b], [-X, Z1 + E, b]],
          [[X, Z0, h], [X + E, Z0, b], [X + E, Z1, b], [X, Z1, h]], [[-X, Z1, h], [-X - E, Z1, b], [-X - E, Z0, b], [-X, Z0, h]],
          [[X, Z1, h], [X + E, Z1, b], [X, Z1 + E, b]], [[-X, Z1, h], [-X, Z1 + E, b], [-X - E, Z1, b]],
          [[27.3, Z0, h], [27.3, Z0 - E, b], [X, Z0 - E, b], [X, Z0, h]], [[-X, Z0, h], [-X, Z0 - E, b], [-27.3, Z0 - E, b], [-27.3, Z0, h]],
          [[X, Z0, h], [X, Z0 - E, b], [X + E, Z0, b]], [[-X, Z0, h], [-X - E, Z0, b], [-X, Z0 - E, b]]):
    g.a(f="prisme", c=[0, Y, 0], pts=q, m="neige")

d["matieres"].update({"sol_gare": {"c": [0.50, 0.49, 0.47], "rug": 0.85}, "bande_jaune": {"c": [0.95, 0.74, 0.10], "rug": 0.8},
                      "bardage_beige": {**{k: v for k, v in d["matieres"]["enduit_beige"].items() if k != "lames"}, "lames": 0.7}})
d["matieres"]["bois_rouge"]["lames"] = 0.32
COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
print({c: len(ED[c]["pieces"]) for c in ED if c.startswith(("gare_aval", "gare_plan"))}, len(d["matieres"]), "matières")
