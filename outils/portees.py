#!/usr/bin/env python3
"""Pylônes d'un téléphérique ou d'un tricâble dont la carte ne donne aucun pylône : au lieu d'un pas régulier (qui en
poserait un tous les 130 m, comme sur un télésiège), on cherche les grandes portées que le terrain permet.

Depuis un appui, la portée va le plus loin possible tant que le câble — corde tendue entre les deux appuis, moins sa
flèche — garde une distance au sol ; un pylône n'est posé que là où le terrain l'impose (bosse, rupture de pente).
Une ligne au-dessus d'un vallon ou d'un glacier creux n'en reçoit aucun. Résultat ESTIMÉ, à corriger par la fiche.

    portees.py RELEVE [--ecrire]      refait les pylônes des lignes « telepherique » et « trois_s » dont la position
                                      des pylônes est estimée ; sans --ecrire, montre seulement avant → après
"""
import json
import sys
from pathlib import Path

GARDE = 10.0          # distance minimale du câble au sol, m
H_GARE = 8.0          # hauteur du câble en gare
H_PYLONE = 35.0       # hauteur d'un pylône de téléphérique
FLECHE = 0.035        # flèche à mi-portée, en part de la portée
RETRAIT = 60.0        # pas de pylône à moins de cela d'une gare


def _sol(profil, d):
    for (d0, y0), (d1, y1) in zip(profil, profil[1:]):
        if d0 <= d <= d1:
            return y0 + (y1 - y0) * (d - d0) / max(d1 - d0, 1e-6)
    return profil[-1][1]


def _libre(profil, da, ya, db, yb):
    portee = db - da
    for d, y in profil:
        if da < d < db:
            u = (d - da) / portee
            if ya + (yb - ya) * u - 4.0 * FLECHE * portee * u * (1.0 - u) < y + GARDE:
                return False
    return True


def pylones(profil):
    """Abscisses des pylônes, de l'aval vers l'amont."""
    longueur = profil[-1][0]
    candidats = [d for d, _ in profil if RETRAIT <= d <= longueur - RETRAIT]
    poses, da, ya = [], 0.0, profil[0][1] + H_GARE
    for _ in range(40):
        if _libre(profil, da, ya, longueur, profil[-1][1] + H_GARE):
            break
        suivant = None
        for d in candidats:
            if d > da + 40.0 and _libre(profil, da, ya, d, _sol(profil, d) + H_PYLONE):
                suivant = d
        if suivant is None:                       # terrain trop bombé : on avance d'une courte portée
            reste = [d for d in candidats if d > da + 120.0]
            if not reste:
                break
            suivant = reste[0]
        poses.append(suivant)
        da, ya = suivant, _sol(profil, suivant) + H_PYLONE
    return poses


def main() -> None:
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    ecrire = "--ecrire" in sys.argv
    tout = "--tout" in sys.argv                   # aussi les lignes à pylônes relevés (pour juger la méthode)
    for f in sorted(Path(sys.argv[1]).glob("*.json")):
        try:
            d = json.loads(f.read_text(encoding="utf-8"))
        except ValueError:
            continue
        if not isinstance(d, dict) or d.get("famille") not in ("telepherique", "trois_s"):
            continue
        estime = "position des pylônes" in d.get("estime", [])
        if not estime and not tout:
            continue
        neufs = pylones(d["profil"])
        print("%-52s %5.0f m  %2d → %2d %s  %s" % (f.name[:52], d["profil"][-1][0], len(d["pylones"]), len(neufs),
              "" if estime else "(relevés : inchangés)", [round(x) for x in neufs]))
        if ecrire and estime:
            modele = d["pylones"][0] if d["pylones"] else {"montee": [[8, "S"]], "descente": [[6, "S"]]}
            d["pylones"] = [dict(modele, d=round(x, 2)) for x in neufs]
            f.write_text(json.dumps(d, ensure_ascii=False), encoding="utf-8")


if __name__ == "__main__":
    main()
