"""Virages des téléskis : l'axe de la carte est suivi, un pylône à chaque coude, rien d'inventé sur une ligne droite."""
import math
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RACINE / "outils"))
import axes_remontees as A  # noqa: E402

PLAN = A.Plan([45.0, 6.0], [45.009, 6.0])       # (1 002 m plein nord)


def ligne(pts, **k):
    return {"cle": "tk_x", "famille": "teleski", "aval": [45.0, 6.0], "amont": [45.009, 6.0], "altitude_aval": 2000.0,
            "profil": [[25 * i, 5.0 * i] for i in range(40)] + [[PLAN.longueur, 200.0]], "estime": [],
            "pylones": [{"d": 100.0 * i, "montee": [[8, "S"]], "descente": [[6, "S"]]} for i in range(1, 10)],
            "axe": [PLAN.geo(*p) for p in pts], **k}


def ecart(d, places, pts):
    axe = [(0.0, 0.0)] + [PLAN.vers(q) for q in places] + [(PLAN.longueur, 0.0)]
    return max(A.ecart_axe(p, axe) for p in pts)


def test_repere_aller_retour():
    assert all(abs(a - b) < 0.02 for a, b in zip(PLAN.vers(PLAN.geo(400.0, 120.0)), (400.0, 120.0)))


def test_coude_suivi_et_angle_reparti():
    pts = [(0, 0), (500, 200), (PLAN.longueur, 0)]
    d = ligne(pts)
    places = A.poser_ligne(d)
    assert len(places) == len(d["pylones"]) and ecart(d, places, pts) < 3.0
    axe = [(0.0, 0.0)] + [PLAN.vers(q) for q in places] + [(PLAN.longueur, 0.0)]
    assert max(abs(A.cap(b, c) - A.cap(a, b)) for a, b, c in zip(axe, axe[1:], axe[2:])) <= A.ANGLE_PYLONE + 0.5
    une = [dict(p) for p in d["pylones"]]
    assert A.poser_ligne(d) == places and d["pylones"] == une          # rejouable
    A.restaurer(d)
    assert len(d["pylones"]) == 9 and "profil_droite" not in d


def test_ligne_retournee_boucle_et_bruit():
    pts = [(0, 0), (500, 200), (PLAN.longueur, 0)]
    assert A.poser_ligne(ligne(pts[::-1]))
    assert A.poser_ligne(ligne([(0, 0), (500, 2), (PLAN.longueur, 0)])) == []
    # boucle de lâcher refermée sur la gare amont (Planey) : la ligne reste droite
    L = PLAN.longueur
    assert A.poser_ligne(ligne([(0, 0), (500, 1), (L, 0), (L + 60, 70), (L + 20, 90), (L, 0)])) == []


def test_virage_en_plusieurs_noeuds():
    pts = [(0, 0), (480, 190), (490, 192), (500, 190), (PLAN.longueur, 0)]
    c = A.coudes(pts)
    assert len(c) == 1 and abs(abs(c[0][2]) - 42.4) < 2.0 and math.dist(c[0][:2], (490, 194)) < 5.0
