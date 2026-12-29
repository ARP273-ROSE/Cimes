"""Fermeture d'une station à plusieurs : relais local et deux jeux sans écran (moteur_cimes/banc_rangement_joueur.gd).

    python3 outils/banc_rangement_reseau.py --station X.cimes --ligne CLÉ --sortie DOSSIER [--ancien DOSSIER_MOTEUR] [--auto] [--trois]

Sans --ancien : A ferme la station, B suit et part pendant le rangement, C arrive en cours de route et rallume tout.
Avec --ancien (moteur d'une version d'avant) : c'est elle qui rejoint A, voit la ligne s'arrêter et la redémarre.
Avec --auto : c'est l'heure de fermeture automatique, réglée chez A, qui ferme (le réglage de B, invité, ne ferme rien).
Avec --trois : les trois jeux tournent ensemble ; B rallume, C rejoint pendant le rangement (trois moteurs en mémoire).
Compare, au même instant de temps commun, l'état et le nombre de véhicules sur le câble. Code 1 au moindre échec.
"""
import argparse
import json
import random
import subprocess
import sys
import time
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]


def lancer(role, moteur, station, url, sortie, ligne, code="", extra=()):
    a = ["godot", "--headless", "--path", str(moteur), "-s", "cimes/banc_rangement_joueur.gd", "--", "--mode=normal", "--meteo=beau",
         "--depart=domaine", "--sans-foret", "--station=" + station, "--role=" + role, "--url=" + url, "--sortie=" + str(sortie), "--ligne=" + ligne,
         "--dev"]
    a += extra
    if code:
        a.append("--code=" + code)
    return subprocess.Popen(a, stdout=open(sortie / f"{role}.log", "w"), stderr=subprocess.STDOUT)


def lire(sortie, role):
    f = sortie / f"{role}.log"
    lignes = f.read_text(errors="replace").splitlines() if f.is_file() else []
    return ([x for x in lignes if x.startswith("RESEAU ")], [json.loads(x[6:])[1] for x in lignes if x.startswith("SUIVI ")],
            [x for x in lignes if "SCRIPT ERROR" in x])


def comparer(a, b, qui, tour=0.0):
    """Écarts entre A et l'autre : secondes d'état différent, pire écart du nombre de véhicules sur le câble."""
    par = {round(x[0]): x for x in a}
    diff, pire, n = 0, 0, 0
    for y in b:
        x = par.get(round(y[0]))
        if x is None:
            continue
        n += 1
        if len(y) > 5:
            diff += x[4] != y[4]
            pire = max(pire, abs(x[5] - y[5]))
        else:
            diff += (x[1] == "marche") != (y[1] == "marche")
    print(f"A et {qui} : {n} s communes, {diff} s d'état différent" + (f", pire écart {pire} véhicules sur le câble" if b and len(b[0]) > 5 else ""))
    return n > 20 and diff <= 6 and pire <= 3


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--station", required=True)
    p.add_argument("--ligne", required=True)
    p.add_argument("--sortie", type=Path, required=True)
    p.add_argument("--moteur", type=Path, default=RACINE / "moteur")
    p.add_argument("--ancien", type=Path)
    p.add_argument("--auto", action="store_true")
    p.add_argument("--trois", action="store_true")
    a = p.parse_args()
    auto = (["--auto"] if a.auto else []) + (["--trois"] if a.trois else [])
    a.sortie.mkdir(parents=True, exist_ok=True)
    for f in ("code.txt", "range.txt"):
        (a.sortie / f).unlink(missing_ok=True)
    port = random.randint(18800, 19500)
    url = f"ws://127.0.0.1:{port}"
    procs = [subprocess.Popen([sys.executable, str(RACINE / "reseau/relais/relais.py"), "--hote", "127.0.0.1", "--port", str(port)],
                              stdout=open(a.sortie / "relais.log", "w"), stderr=subprocess.STDOUT)]
    ok = True
    try:
        time.sleep(1.5)
        jeu_a = lancer("A", a.moteur, a.station, url, a.sortie, a.ligne, extra=auto + (["--avec-ancien"] if a.ancien else []))
        procs.append(jeu_a)
        t0 = time.time()
        while not (a.sortie / "code.txt").is_file() or not (a.sortie / "code.txt").read_text().strip():
            if jeu_a.poll() is not None or time.time() - t0 > 1500:
                print("ÉCHEC : pas de salon créé par A")
                return 1
            time.sleep(1.0)
        code = (a.sortie / "code.txt").read_text().strip()
        roles = ["V"] if a.ancien else ["B", "C"]
        for r in roles:
            j = lancer(r, a.ancien if r == "V" else a.moteur, a.station, url, a.sortie, a.ligne, code, auto if r != "V" else [])
            procs.append(j)
            if not a.trois:
                j.wait(3000)
        for j in procs[2:]:
            j.wait(3000)
        jeu_a.wait(600)
        suivi_a = lire(a.sortie, "A")[1]
        for r in ["A"] + roles:
            dits, suivi, erreurs = lire(a.sortie, r)
            print("\n".join(dits + erreurs[:3]))
            ok = ok and bool(dits) and dits[-1].endswith("fini") and not any("[ECHEC]" in x for x in dits)
            if r != "A":
                ok = comparer(suivi_a, suivi, r) and ok
    except subprocess.TimeoutExpired:
        print("ÉCHEC : trop long")
        ok = False
    finally:
        for q in procs[::-1]:
            if q.poll() is None:
                q.terminate()
                try:
                    q.wait(10)
                except subprocess.TimeoutExpired:
                    q.kill()
    print("BANC_RANGEMENT_RESEAU", "OK" if ok else "ECHEC")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
