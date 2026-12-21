"""Repère de la gare du Panoramic à l'Aiguille du Midi (édifice « aiguille_du_midi ») : t le long de la ligne vers
Helbronner depuis son bout amont, lat en travers (vers le nord-est) ; mêmes cotes que sommet_aiguille_midi.py."""
import json
import math

from aiguille_du_midi import COMPLEMENT, LAT0, LON0, monde

_a, _v, _o = monde(45.8787696, 6.8879441), monde(45.8460038, 6.9316539), monde(LAT0, LON0)
_n = math.dist(_a, _v)
U = ((_v[0] - _a[0]) / _n, (_v[1] - _a[1]) / _n)
V = (U[1], -U[0])
P0 = (_a[0] - _o[0], _a[1] - _o[1])
CAP = round(-math.degrees(math.atan2(U[0], U[1])), 3)
QUAI = float(json.loads(COMPLEMENT.read_text(encoding="utf-8"))["cables"]["tph12_panoramic_mont_blanc"]["quai_amont"]) - 3600.0
T0 = -31.2                        # mur du fond de la halle


def pt(t: float, lat: float) -> tuple[float, float]:
    return P0[0] + U[0] * t + V[0] * lat, P0[1] + U[1] * t + V[1] * lat
