#!/usr/bin/env python3
"""Courses de Coupe du monde et de championnats d'une station : tracés et résultats réels pour le moteur.

    courses_fis.py lister PAGES                          une ligne par page de résultats lue (pour choisir)
    courses_fis.py poser PAGES COMPLEMENT.json RELEVE    écrit RELEVE/moteur/courses.json

PAGES : dossier de pages de résultats de la FIS enregistrées sous rN.html (N : numéro de course) ; rien n'est
téléchargé ici. COMPLEMENT.json (outils/complements/STATION.json) porte la clé « courses » :
    [{"cle": "eclipse_dh_h", "nom": "L'Éclipse — descente", "disc": "DH", "z0": 2235, "z1": 1290,
      "pistes": ["L'Éclipse"], "jour": 0, "courses_fis": [109005, …]}, …]
« pistes » : noms des pistes de la carte chaînées de haut en bas ; « jour » : parité du jour où le tracé est piqueté
(−1 : tous les jours). Quand les pistes ne s'enchaînent pas par leur nom, « troncons » donne l'axe, de haut en bas :
[["nom de piste", [x, z] du début du tronçon], …] (le tronçon de ce nom dont un bout est le plus près du point, pris
dans ce sens) ; « entrainement » : vrai pour accepter les entraînements officiels (course jamais disputée). Pour chaque course : date, numéro, liste de départ de la première manche (dossard, nom, nation,
temps en secondes, −1 pour un abandon), altitudes de départ et d'arrivée de la page (0 : inconnues).
Seuls des noms publics de compétiteurs et des nombres passent dans le paquet.
"""
import json
import re
import sys
from pathlib import Path

DISC = {"Giant Slalom": "GS", "Slalom": "SL", "Downhill": "DH", "Super G": "SG"}


def texte(x: str) -> str:
    return re.sub(r"\s+", " ", re.sub("<[^>]+>", " ", x)).strip()


def secondes(t: str):
    t = t.strip()
    if not re.fullmatch(r"(\d+:)?\d+\.\d+", t):
        return None
    if ":" in t:
        m, s = t.split(":")
        return int(m) * 60 + float(s)
    return float(t)


def course(chemin: Path):
    s = chemin.read_text(encoding="utf-8", errors="replace")
    k = re.search(r'event-header__kind">(.*?)</div', s, re.S)
    kind = texte(k.group(1)) if k else ""
    entrainement = "Training" in kind
    kind = kind.replace(" Training", "")
    if "Parallel" in kind or "Team" in kind or "Combined" in kind or "Qualification" in kind:
        return None
    disc = None
    for cle, v in DISC.items():
        if kind.endswith(cle):
            disc = v
    if "Giant Slalom" in kind:
        disc = "GS"
    if disc is None:
        return None
    d = re.search(r'so-date="(\d{4}-\d\d-\d\d)', s)
    i = s.find('id="events-info-results"')
    if i < 0:
        return None
    morceaux = re.split(r'<div class="g-xs-24 bold">(.*?)</div>', s[i:])
    coureurs, section = [], "classés"
    for n, m in enumerate(morceaux):
        if n % 2 == 1:
            section = texte(m)
            continue
        for r in re.findall(r'<a class="table-row".*?</a>', m, re.S):
            c = [texte(x) for x in re.findall(r'<div class="[^"]*(?:justify|g-lg)[^"]*">(.*?)</div>', r, re.S)]
            if len(c) < 7 or not c[1].isdigit():
                continue
            nat = re.search(r'country__name-short">(\w+)<', r)
            temps = [secondes(x) for x in c[7:] if secondes(x) is not None]
            if section.lower() in ("did not finish", "did not finish 1st run", "disqualified", "disqualified 1st run"):
                t1 = -1.0
            elif temps:
                t1 = temps[0]
            else:
                continue
            nom = re.sub(r"[^\w '.\-]", "", c[3])[:60]
            coureurs.append([int(c[1]), nom, (nat.group(1) if nat else "")[:3], round(t1, 2)])
    coureurs.sort(key=lambda x: x[0])
    t = texte(s)
    za = re.search(r"Start Altitude:?\s*(\d{3,4})\s*m", t)
    zb = re.search(r"Finish Altitude:?\s*(\d{3,4})\s*m", t)
    return {"z0": int(za.group(1)) if za else 0, "z1": int(zb.group(1)) if zb else 0, "disc": disc,
            "genre": "F" if kind.startswith("Women") else "H", "date": d.group(1) if d else "", "numero": int(chemin.stem[1:]),
            "coureurs": coureurs[:140], "titre": kind + (" (entraînement)" if entrainement else ""), "entrainement": entrainement}


def lire(pages: Path) -> dict:
    lues = {}
    for f in sorted(pages.glob("r*.html")):
        c = course(f)
        if c and any(x[3] > 0 for x in c["coureurs"]) and "ancelled" not in f.read_text(encoding="utf-8", errors="replace"):          # (course annulée : rien)
            lues[c["numero"]] = c
    return lues


def axe(releve: Path, troncons: list) -> list:
    """Axe à plat [x, z, …] : les tronçons nommés, chacun pris depuis son bout le plus proche du point donné."""
    pistes = json.loads((releve / "moteur" / "pistes.json").read_text(encoding="utf-8"))
    sortie = []
    for nom, (x, z) in troncons:
        mieux = None
        for p in pistes:
            if p[0] != nom:
                continue
            pts = [(p[2][i], p[2][i + 1]) for i in range(0, len(p[2]), 2)]
            for sens in (pts, pts[::-1]):
                d = ((sens[0][0] - x) ** 2 + (sens[0][1] - z) ** 2) ** 0.5
                if d < 60.0 and (mieux is None or d < mieux[0]):
                    mieux = (d, sens)
        if mieux is None:
            raise SystemExit("tronçon introuvable : « %s » près de %s" % (nom, (x, z)))
        for q in mieux[1]:
            if not sortie or (sortie[-2], sortie[-1]) != (round(q[0], 1), round(q[1], 1)):
                sortie += [round(q[0], 1), round(q[1], 1)]
    return sortie


def main() -> None:
    if len(sys.argv) < 3 or sys.argv[1] not in ("lister", "poser"):
        raise SystemExit(__doc__)
    lues = lire(Path(sys.argv[2]))
    if sys.argv[1] == "lister":
        for n, c in sorted(lues.items(), key=lambda kv: kv[1]["date"]):
            fin = [x for x in c["coureurs"] if x[3] > 0]
            print(n, c["date"], c["disc"], c["genre"], c["z0"], c["z1"], "%d partants" % len(c["coureurs"]),
                  "meilleur %s %.2f" % tuple(min(fin, key=lambda x: x[3])[1::2]), "|", c["titre"])
        return
    complement = json.loads(Path(sys.argv[3]).read_text(encoding="utf-8"))
    courses, resultats = [], {}
    for c in complement.get("courses", []):
        editions = []
        for n in c.get("courses_fis", []):
            e = lues.get(int(n))
            if e is None or e["disc"] != c["disc"] or (e["entrainement"] and not c.get("entrainement")):
                print("  ! %s : course %s absente des pages, d'une autre discipline ou entraînement" % (c["cle"], n))
                continue
            editions.append([e["date"], e["numero"], e["coureurs"], e["z0"], e["z1"]])
        editions.sort(key=lambda e: e[0])
        courses.append({"cle": c["cle"], "nom": c["nom"], "disc": c["disc"], "z0": c["z0"], "z1": c["z1"],
                        "pistes": c["pistes"], "jour": c.get("jour", -1), "resultats": c["cle"]})
        if c.get("troncons"):
            courses[-1]["axe"] = axe(Path(sys.argv[4]), c["troncons"])
        resultats[c["cle"]] = editions
        print("%-22s %-34s %d édition(s), %d coureurs" % (c["cle"], c["nom"], len(editions), sum(len(e[2]) for e in editions)))
    sortie = Path(sys.argv[4]) / "moteur" / "courses.json"
    if courses:
        sortie.write_text(json.dumps({"courses": courses, "resultats": resultats}, ensure_ascii=False), encoding="utf-8")
    else:
        sortie.unlink(missing_ok=True)


if __name__ == "__main__":
    main()
