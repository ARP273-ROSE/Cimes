#!/usr/bin/env python3
"""Rocher de l'Aiguille du Midi : fond du couloir de sortie du Panoramic Mont-Blanc abaissé sous les cabines.

Le câble s'incline dans la halle (panoramic_gares.py, RENTRE) et non plus devant : les cabines passent plus bas à la façade. Les
sommets du fond du couloir, de la halle à 10 m devant, descendent de BAISSE (ESTIMÉ : environ 1 m sous la cabine). Parois et
reste du rocher inchangés. À jouer une fois après rocher_aiguille_midi.py (sans effet ensuite : clé « sortie_panoramic »).

usage : python3 outils/complements/batisseurs/rocher_sortie_panoramic.py
"""
import base64
import json
import zlib

import aiguille_du_midi as B
import numpy as np
from panoramic_gares import RENTRE, unite

BAISSE = 1.0
MAILLE = {"complet": 1.0, "leger": 2.0}


def main():
    fichier = B.COMPLEMENT.parent / "donnees" / "aiguille_du_midi_rocher.json"
    d = json.loads(fichier.read_text(encoding="utf-8"))
    if "sortie_panoramic" in d:
        print("déjà fait")
        return
    c = json.loads(B.COMPLEMENT.read_text(encoding="utf-8"))
    e = next(q for q in c["edifices"] if q["cle"] == "aiguille_du_midi")
    quai = float(c["cables"]["tph12_panoramic_mont_blanc"]["quai_amont"]) - e["y"]
    p, a = B.monde(45.8787696, 6.8879441), B.monde(45.8460038, 6.9316539)
    u = unite(p, a)
    lo, hi = np.array(d["lo"]), np.array(d["hi"])
    for nom in ("complet", "leger"):
        nv, nt = d[nom]["nv"], d[nom]["nt"]
        b = zlib.decompress(base64.b64decode(d[nom]["d"]))
        v = lo + np.frombuffer(b[:6 * nv], "<u2").reshape(-1, 3) / 65535 * (hi - lo)
        n8 = np.frombuffer(b[6 * nv:9 * nv], "i1").reshape(-1, 3).astype(float)
        t8 = np.frombuffer(b[9 * nv:12 * nv], "u1").reshape(-1, 3).astype(float)
        f = np.frombuffer(b[12 * nv:], "<u2").reshape(-1, 3).astype(int)
        assert len(f) == nt

        def lieu(v):
            x, z = e["x"] + v[:, 0] - p[0], e["z"] + v[:, 2] - p[1]
            s, lat = x * u[0] + z * u[1], np.abs(x * u[1] - z * u[0])
            return s, lat, v[:, 1] - (quai - 1.45 - 0.6 * np.maximum(s - 0.5, 0))

        # mailles du couloir recoupées (le fond tenait en quelques grands triangles) : arêtes de plus de MAILLE coupées en deux
        for _ in range(7):
            a_ = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1)
            ar, inv = np.unique(a_, axis=0, return_inverse=True)
            inv = inv.reshape(3, -1).T
            m = (v[ar[:, 0]] + v[ar[:, 1]]) / 2
            s, lat, h = lieu(m)
            couper = (np.linalg.norm(v[ar[:, 0]] - v[ar[:, 1]], axis=1) > MAILLE[nom]) & (s > -RENTRE - 4) & (s < 12) & (lat < 7.5) & (np.abs(h) < 2.5)
            if not couper.any():
                break
            num = np.full(len(ar), -1)
            num[couper] = len(v) + np.arange(couper.sum())
            v = np.concatenate([v, m[couper]])
            n8 = np.concatenate([n8, (n8[ar[couper, 0]] + n8[ar[couper, 1]]) / 2])
            t8 = np.concatenate([t8, (t8[ar[couper, 0]] + t8[ar[couper, 1]]) / 2])
            g = []
            for (i, j, k), (x, y, z) in zip(f[(num[inv] >= 0).any(1)], num[inv][(num[inv] >= 0).any(1)]):
                for _t in range(3):                                # (rotation : la première arête est coupée, la dernière non si possible)
                    if x >= 0 and (z < 0 or y >= 0):
                        break
                    i, j, k, x, y, z = j, k, i, y, z, x
                if y < 0:
                    g += [(i, x, k), (x, j, k)]
                elif z < 0:
                    g += [(i, x, k), (x, y, k), (x, j, y)]
                else:
                    g += [(i, x, z), (x, j, y), (z, y, k), (x, y, z)]
            f = np.concatenate([f[(num[inv] < 0).all(1)], np.array(g)])
        s, lat, h = lieu(v)
        w = np.clip((10 - s) / 6, 0, 1) * np.clip((6 - lat) / 1.5, 0, 1) * (s > -RENTRE - 2) * (np.abs(h) < 0.7)
        v[:, 1] -= BAISSE * w
        assert len(v) < 65536
        q = np.rint(np.clip((v - lo) / (hi - lo), 0, 1) * 65535).astype("<u2")
        b = q.tobytes() + np.rint(n8).astype("i1").tobytes() + np.rint(t8).astype("u1").tobytes() + f.astype("<u2").tobytes()
        d[nom] = {"nv": len(v), "nt": len(f), "d": base64.b64encode(zlib.compress(b, 9)).decode()}
        print(nom, nv, "→", len(v), "sommets,", nt, "→", len(f), "triangles,", int((w > 0).sum()), "abaissés")
    d["sortie_panoramic"] = BAISSE
    fichier.write_text(json.dumps(d), encoding="utf-8")


if __name__ == "__main__":
    main()
