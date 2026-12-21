#!/usr/bin/env python3
"""Rocher de l'Aiguille du Midi : pas de neige sous les toits des halles (fond des baies d'arrivée du téléphérique, halle du
Panoramic). Retouche outils/complements/donnees/aiguille_du_midi_rocher.json ; à relancer après rocher_aiguille_midi.py.
"""
import base64
import json
import zlib
from pathlib import Path

F = Path(__file__).resolve().parent.parent / "donnees" / "aiguille_du_midi_rocher.json"
TOITS = [(-31.0, -2.0, -53.5, -26.0, 184.0)]            # x0, x1, z0, z1, plafond (repère de l'édifice)

d = json.loads(F.read_text(encoding="utf-8"))
for nom in ("complet", "leger"):
    e = d[nom]
    b = bytearray(zlib.decompress(base64.b64decode(e["d"])))
    n = 0
    for k in range(e["nv"]):
        x, y, z = (d["lo"][a] + (d["hi"][a] - d["lo"][a]) * int.from_bytes(b[k * 6 + 2 * a:k * 6 + 2 * a + 2], "little") / 65535
                   for a in range(3))
        if any(x0 < x < x1 and z0 < z < z1 and y < h for x0, x1, z0, z1, h in TOITS):
            b[e["nv"] * 9 + k * 3 + 2] = 0
            n += 1
    e["d"] = base64.b64encode(zlib.compress(bytes(b), 9)).decode("ascii")
    print(nom, n, "sommets sous toit")
F.write_text(json.dumps(d, separators=(",", ":")) + "\n", encoding="utf-8")
