#!/usr/bin/env python3
"""Gare du Panoramic Mont-Blanc à l'Aiguille du Midi, plus courte à l'œil (G6, « gare trop longue ») : la halle du jeu
fait 32 m (demi-tour des cabines, poulie à 24 m du bout de la ligne, rayon 4 m) ; seuls ses 16 derniers mètres côté
ligne restent en caisse claire, l'arrière (adossé au piton central) prend la couleur du rocher gris : murs bas, mur du
fond et plafond. Rien ne bouge (mêmes boîtes, mêmes collisions, quai et galerie inchangés). Longueur visible ESTIMÉE.

usage : python3 outils/complements/batisseurs/gare_panoramic_midi_courte.py   (sans effet si déjà appliquée ; à jouer
après sommet_aiguille_midi.py)
"""
import json
import math

from aiguille_du_midi import COMPLEMENT

O = (45.915, 6.865)
T0, T1 = -31.2, 1.0                  # fond et façade de la halle (sommet_aiguille_midi.py)
T_VISIBLE = 16.0                     # caisse claire gardée depuis la façade, ESTIMÉ
ROC = "roche_grise"


def monde(lat, lon):
    return ((lon - O[1]) * 111320.0 * math.cos(math.radians(O[0])), -(lat - O[0]) * 111320.0)


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    e = next(x for x in d["edifices"] if x["cle"] == "aiguille_du_midi")
    am, av = monde(45.8787696, 6.8879441), monde(45.8460038, 6.9316539)
    n = math.dist(am, av)
    u = ((av[0] - am[0]) / n, (av[1] - am[1]) / n)
    cap = -math.degrees(math.atan2(u[0], u[1]))
    p = (am[0] - e["x"], am[1] - e["z"])
    t_cut = T1 - T_VISIBLE

    def t_de(q):                      # abscisse le long de la ligne du centre d'une boîte
        return (q["c"][0] - p[0]) * u[0] + (q["c"][2] - p[1]) * u[1]

    gare = [q for q in e["pieces"] if q.get("f") == "boite" and q.get("cap") is not None and abs(q["cap"] - round(cap, 3)) < 0.01]
    if any(q.get("m") == ROC for q in gare):
        print("déjà appliquée")
        return
    neuves, n_mod = [], 0
    for q in e["pieces"]:
        if q in gare and q["m"] == "blanc_gris":
            t, lg = t_de(q), q["t"][2]
            a, b = t - lg / 2, t + lg / 2
            if b <= t_cut + 0.5:                                   # tout entière derrière : mur du fond, plafond
                q = dict(q, m=ROC)
                n_mod += 1
            elif a < t_cut - 0.5 and lg > 20.0:                    # mur long : coupé en deux
                for s0, s1, m in ((a, t_cut, ROC), (t_cut, b, "blanc_gris")):
                    dt = (s0 + s1) / 2 - t
                    neuves.append(dict(q, c=[round(q["c"][0] + u[0] * dt, 2), q["c"][1], round(q["c"][2] + u[1] * dt, 2)],
                                       t=[q["t"][0], q["t"][1], round(s1 - s0, 2)], m=m))
                n_mod += 1
                continue
        neuves.append(q)
    e["pieces"] = neuves
    phrase = ("Gare du Panoramic Mont-Blanc à l'Aiguille du Midi : caisse claire gardée sur les 16 m côté ligne, arrière"
              " de la halle (demi-tour des cabines, adossé au piton) à la couleur du rocher ; longueur visible ESTIMÉE")
    if phrase not in d["sources"]:
        d["sources"] = d["sources"].rstrip(". ") + ". " + phrase + "."
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False), encoding="utf-8")
    print(n_mod, "pièces de la gare retouchées ;", len(e["pieces"]), "pièces")


if __name__ == "__main__":
    main()
