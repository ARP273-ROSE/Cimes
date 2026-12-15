"""Banc du jeu à plusieurs sur une station : relais local (127.0.0.1) et deux jeux sans écran
(moteur_cimes/banc_reseau_joueur.gd), puis comparaison de ce que chacun voit au même instant de temps commun.

    python3 outils/banc_reseau_stations.py --station A.cimes [--station-b B.cimes] --lignes clé,clé,… --sortie DOSSIER

Avec --station-b différente : B doit être refusé (un salon ne mêle pas deux stations). Sinon, pour chaque ligne suivie :
écart entre les véhicules de A et ceux de B (le plus proche, le long de la boucle), état des va-et-vient, abscisse de
chaque rame de train ; joueur A dessiné chez B (assis, puis dans une rame de train). Résumé dans DOSSIER/resume.txt.
"""
from __future__ import annotations

import argparse
import json
import os
import random
import statistics
import subprocess
import sys
import time

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def lancer_joueur(role, station, url, sortie, lignes, duree, code="", extra=()):
    a = ["godot", "--headless", "--path", os.path.join(RACINE, "moteur"), "-s", "cimes/banc_reseau_joueur.gd", "--",
         "--station=" + station, "--role=" + role, "--url=" + url, "--sortie=" + sortie, "--lignes=" + lignes,
         "--duree=%g" % duree]
    if code:
        a.append("--code=" + code)
    a.extend(extra)
    journal = open(os.path.join(sortie, "godot_%s.log" % role), "w")
    return subprocess.Popen(a, stdout=journal, stderr=subprocess.STDOUT)


def attendre(chemin, procs, delai):
    t0 = time.time()
    while time.time() - t0 < delai:
        if os.path.exists(chemin) and os.path.getsize(chemin) > 0:
            return True
        if any(p.poll() is not None for p in procs):
            if os.path.exists(chemin):
                return True
            return False
        time.sleep(1.0)
    return False


def ecart_boucle(a, b, L):
    d = abs(a - b) % L
    return min(d, L - d)


def comparer(A, B, out):
    ra = {k: d for k, d in A["releves"]}
    rb = {k: d for k, d in B["releves"]}
    communs = sorted(set(ra) & set(rb))
    out.append("relevés communs : %d (½ s)" % len(communs))
    lignes = sorted({n for k in communs for n in ra[k] if n != "trains"})
    t0 = communs[0] if communs else 0
    for n in lignes:
        pires, etats_diff, n_k = [], 0, 0
        serie = []
        for k in communs:
            a, b = ra[k].get(n), rb[k].get(n)
            if a is None or b is None:
                continue
            n_k += 1
            if a["etat"] != b["etat"]:
                etats_diff += 1
            if a["vv"]:
                e = abs(a["s"] - b["s"])
                pires.append(e)
                serie.append((k - t0, round(e, 2), a["phase"], b["phase"]))
            else:
                L = a["L"]
                sb = sorted(b["s"])
                m = 0.0
                for s in a["s"]:
                    m = max(m, min(ecart_boucle(s, x, L) for x in sb))
                pires.append(m)
                serie.append((k - t0, round(m, 2), round(a["v"], 2), round(b["v"], 2), round(b["f"], 3)))
        if not pires:
            continue
        fin = pires[len(pires) // 2:]
        out.append("%-40s %s n=%d écart médian %.2f m, pire %.2f m, médian 2e moitié %.2f m, pire 2e moitié %.2f m, "
                   "états différents %d" % (n, "va-et-vient" if ra[communs[0]].get(n, {}).get("vv") else "boucle", n_k,
                                            statistics.median(pires), max(pires), statistics.median(fin), max(fin),
                                            etats_diff))
        out.append("    série (½ s depuis le début, écart, …) : " + " ".join(str(x) for x in serie[::10]))
    # trains
    pt = []
    for k in communs:
        ta, tb = ra[k].get("trains", []), rb[k].get("trains", [])
        for i in range(min(len(ta), len(tb))):
            pt.append((k - t0, i, ta[i][0], abs(ta[i][1] - tb[i][1]), ta[i][3], tb[i][3]))
    if pt:
        par = {}
        for x in pt:
            par.setdefault(x[2], []).append(x)
        for cle, l in par.items():
            out.append("train %-30s écart médian %.2f m, pire %.2f m ; retard A max %.1f s, B max %.1f s"
                       % (cle, statistics.median([x[3] for x in l]), max(x[3] for x in l), max(x[4] for x in l),
                          max(x[5] for x in l)))
    # joueur A dessiné chez B
    vrai = A["vrai"]
    for genre in ("siege", "train"):
        vr = [v for v in vrai if v[4] == genre]
        if not vr:
            continue
        lo, hi = vr[0][0], vr[-1][0]
        ecarts, ecarts_att, bord = [], [], 0
        for u in B["vu"]:
            if not (lo + 1.0 < u[0] < hi - 0.5):
                continue
            # vraie place de A au même instant de temps commun (la plus proche notée)
            j = min(range(len(vr)), key=lambda i: abs(vr[i][0] - u[0]))
            if abs(vr[j][0] - u[0]) > 0.1:
                continue
            d = sum((vr[j][c + 1] - u[c + 1]) ** 2 for c in range(3)) ** 0.5
            ecarts.append(d)
            bord += 1 if u[4] else 0
            if genre == "train":
                ecarts_att.append(sum((u[6 + c] - u[1 + c]) ** 2 for c in range(3)) ** 0.5)
        if ecarts:
            q = sorted(ecarts)
            out.append("A %s vu par B : %d images, écart médian %.2f m, 9/10 %.2f m, pire %.2f m, « à bord » %d"
                       % (genre, len(q), q[len(q) // 2], q[int(len(q) * 0.9)], q[-1], bord))
            if ecarts_att:
                q2 = sorted(ecarts_att)
                out.append("    écart à la même place dans la rame de B : médian %.2f m, pire %.2f m"
                           % (q2[len(q2) // 2], q2[-1]))
    out.append("événements A : %s" % json.dumps(A["evts"]))
    out.append("événements B : %s" % json.dumps(B["evts"]))
    out.append("calages A %d, B %d" % (A["calages"], B["calages"]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--station", required=True)
    ap.add_argument("--station-b", default="")
    ap.add_argument("--lignes", default="")
    ap.add_argument("--sortie", required=True)
    ap.add_argument("--duree", type=float, default=90.0)
    ap.add_argument("--extra", default="", help="options du jeu pour les deux joueurs (--sans-foret,--sans-hd…), "
                    "séparées par des virgules : moins de mémoire")
    a = ap.parse_args()
    os.makedirs(a.sortie, exist_ok=True)
    for f in ("code.txt", "A.json", "B.json", "rame.txt"):
        if os.path.exists(os.path.join(a.sortie, f)):
            os.remove(os.path.join(a.sortie, f))
    port = random.randint(18800, 19500)
    url = "ws://127.0.0.1:%d" % port
    relais = subprocess.Popen([sys.executable, os.path.join(RACINE, "reseau/relais/relais.py"), "--hote", "127.0.0.1",
                               "--port", str(port)], stdout=open(os.path.join(a.sortie, "relais.log"), "w"),
                              stderr=subprocess.STDOUT)
    procs = [relais]
    out = []
    try:
        time.sleep(1.5)
        extra = [x for x in a.extra.split(",") if x]
        pa = lancer_joueur("A", a.station, url, a.sortie, a.lignes, a.duree, extra=extra)
        procs.append(pa)
        if not attendre(os.path.join(a.sortie, "code.txt"), procs, 1500):
            out.append("ÉCHEC : pas de salon créé par A")
            return 1
        code = open(os.path.join(a.sortie, "code.txt")).read().strip()
        pb = lancer_joueur("B", a.station_b or a.station, url, a.sortie, a.lignes, a.duree, code, extra)
        procs.append(pb)
        ok_b = attendre(os.path.join(a.sortie, "B.json"), [pb], 1800)
        if ok_b and json.load(open(os.path.join(a.sortie, "B.json")))["refus"]:
            # (B refusé : A attendrait un autre joueur jusqu'au bout)
            B = json.load(open(os.path.join(a.sortie, "B.json")))
            out.append("stations : A %s, B %s" % (os.path.basename(a.station), B["station"]))
            out.append("B refusé : %s" % B["refus"])
            return 0
        ok_a = attendre(os.path.join(a.sortie, "A.json"), [pa], 600)
        if not (ok_a and ok_b):
            out.append("ÉCHEC : journaux manquants (A %s, B %s)" % (ok_a, ok_b))
            return 1
        A = json.load(open(os.path.join(a.sortie, "A.json")))
        B = json.load(open(os.path.join(a.sortie, "B.json")))
        out.append("stations : A %s, B %s" % (A["station"], B["station"]))
        if B["refus"]:
            out.append("B refusé : %s" % B["refus"])
            return 0
        comparer(A, B, out)
        return 0
    finally:
        for p in procs[::-1]:
            if p.poll() is None:
                p.terminate()
                try:
                    p.wait(10)
                except subprocess.TimeoutExpired:
                    p.kill()
        txt = "\n".join(out)
        print(txt)
        open(os.path.join(a.sortie, "resume.txt"), "w").write(txt + "\n")


if __name__ == "__main__":
    sys.exit(main())
