#!/usr/bin/env python3
"""Télésièges qui passent par-dessus une crête : une seule ligne au lieu des deux relevées sur la carte.

    cretes_remontees.py RELEVE [--table cretes_remontees.json]     (appelé aussi par vitesses_remontees.py)

La seconde ligne, relevée depuis l'autre versant, est retournée et mise au bout de la première : même tracé, mêmes pylônes,
le sommet entre les deux. Elle est ensuite mise de côté (`cle.json.remplacee`). Les réglages « crete » (distance du sommet
depuis la gare aval, m) et « gare_alpha » vont dans moteur/livrees.json (« cables »), lus par le moteur.
Rejouable : un second passage ne change rien ; un nouveau relevé en deux lignes est fusionné de nouveau.
"""
import json
import sys
from pathlib import Path

TABLE = Path(__file__).resolve().parent / "cretes_remontees.json"
PRES_DU_SOMMET = 20.0          # m : un pylône relevé à moins de cela du sommet est celui du bord du replat
ECART_SOMMET = 5.0             # m : les deux lignes doivent se rejoindre


def fusionner(a: dict, b: dict, r: dict) -> dict:
    """`a` puis `b` retournée ; altitudes et abscisses comptées depuis la gare aval de `a`."""
    from releve_station import Repere

    rep = Repere(*a["amont"])
    ecart = sum(v * v for v in rep.local(*b["amont"])) ** 0.5
    if ecart > ECART_SOMMET:
        raise SystemExit(f"{a['cle']} : les deux versants ne se rejoignent pas au sommet ({ecart:.1f} m)")
    la, lb = float(a["profil"][-1][0]), float(b["profil"][-1][0])
    total = la + lb
    dy = float(b["altitude_aval"]) - float(a["altitude_aval"])
    d = dict(a)
    d["amont"] = b["aval"]
    d["profil"] = a["profil"] + [[round(total - float(x), 2), round(float(y) + dy, 2)] for x, y in reversed(b["profil"][:-1])]
    pylones = [dict(p) for p in a["pylones"]] + [{**p, "d": round(total - float(p["d"]), 2)} for p in reversed(b["pylones"])]
    for bord in (la - float(r["bord_sommet"]), la + float(r["bord_sommet"])):
        meme_cote = [p for p in pylones if (p["d"] < la) == (bord < la) and abs(p["d"] - la) <= PRES_DU_SOMMET]
        if not meme_cote:
            pylones.append({"d": round(bord, 2), "montee": [[8, "S"]], "descente": [[8, "S"]]})
    d["pylones"] = sorted(pylones, key=lambda p: p["d"])
    if a.get("axe") and b.get("axe"):
        d["axe"] = a["axe"] + list(reversed(b["axe"]))[1:]
    for k in ("sens_droite", "vitesse", "debit", "annee", "constructeur"):
        if k in r:
            d[k] = r[k]
    d["espacement"] = round(float(d["vitesse"]) * 3600.0 * float(d["places"]) / float(d["debit"]), 1)
    d["crete"] = round(la, 2)
    d["source"] = "%s ; %s ; %s" % (a["source"], b["source"], r["source"])
    d["estime"] = [e for e in a.get("estime", []) if e != "vitesse"] + list(r.get("estime", []))
    return d


def poser(releve: Path, table: Path = TABLE) -> int:
    releve = Path(releve)
    lignes = json.loads(Path(table).read_text(encoding="utf-8")).get(releve.name, {})
    n = 0
    for cle, r in lignes.items():
        fa, fb = releve / f"{cle}.json", releve / f"{r['autre']}.json"
        if not fa.is_file():
            continue
        a = json.loads(fa.read_text(encoding="utf-8"))
        if fb.is_file():
            if "crete" in a:
                raise SystemExit(f"{cle} : déjà fusionnée, et {r['autre']} est revenue : relevé à refaire")
            a = fusionner(a, json.loads(fb.read_text(encoding="utf-8")), r)
            fa.write_text(json.dumps(a, ensure_ascii=False, indent=1), encoding="utf-8")
            fb.rename(releve / f"{r['autre']}.json.remplacee")
        if "crete" not in a:
            continue
        n += 1
        # gares.json : la ligne retirée n'y est plus citée, et le bout amont de la première n'est plus au sommet
        for nom in ("livrees", "gares"):
            f = releve / "moteur" / f"{nom}.json"
            t = json.loads(f.read_text(encoding="utf-8")) if f.is_file() else ({"cabines": {}} if nom == "livrees" else {})
            avant = json.dumps(t)
            for v in t.values():
                if isinstance(v, dict):
                    v.pop(r["autre"], None)
            if nom == "gares":
                t.get("reculs_amont", {}).pop(cle, None)
            else:
                t.setdefault("cables", {}).setdefault(cle, {}).update({"crete": a["crete"], "gare_alpha": r["gare_alpha"]})
            if json.dumps(t) != avant:
                f.parent.mkdir(parents=True, exist_ok=True)
                f.write_text(json.dumps(t, ensure_ascii=False), encoding="utf-8")
    return n


def main() -> None:
    if len(sys.argv) not in (2, 4) or (len(sys.argv) == 4 and sys.argv[2] != "--table"):
        raise SystemExit(__doc__)
    print(json.dumps({"cretes": poser(Path(sys.argv[1]), Path(sys.argv[3]) if len(sys.argv) == 4 else TABLE)}))


if __name__ == "__main__":
    main()
