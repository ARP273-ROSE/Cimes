#!/usr/bin/env python3
"""Compléments d'une station, écrits à la main d'après photos : rames et ligne de contact de ses trains, livrées de ses
cabines, édifices.

    completer_station.py RELEVE outils/complements/STATION.json

Ajoute aux lignes de RELEVE/moteur/trains.json (outils/releve_trains.py) les champs « rame » et « catenaire » de leur
clé, marque « batiment »: false les arrêts de ses « gares_modelisees » (noms d'arrêts dessinés en édifice), et écrit RELEVE/moteur/edifices.json et RELEVE/moteur/livrees.json (clé « cabines »). Le moteur contrôle chaque champ à la lecture ; ici, seulement la forme.
Déduit aussi, d'après le relevé, les croisements de lignes à câble (pylône à deux étages : `croisements_candidats`,
mesurés par le moteur au chargement ; `croisements`, imposés à la main) ; une station
sans compléments les reçoit avec un fichier de compléments vide (`{}`).
"""
import json
import math
import re
import sys
from pathlib import Path


ANNEE_CARDAN = 2010     # ESTIMÉ : après, entraînements directs fréquents
# sièges de télésiège dessinés en plus de celui de la famille : « fixe_4b », fixe 4 places à grand arceau (relevé en photo)
# « fixe_2_cintre » : 2 places de rénovation, suspente en S au milieu du siège
SIEGES = ("fixe_4b", "fixe_2_cintre")


def entrainements_cardan(releve: Path) -> dict:
    """Entraînement des débrayables (télécabines, télésièges débrayables) d'après les gares motrice et tension de leur
    fiche (fiches_remontees.py poser) : même gare (aval ou amont) et appareil d'avant ANNEE_CARDAN → « cardan_<gare> »
    (poulie motrice portée par le chariot de tension, réducteur fixe au sol, arbre vertical à cardans) ; gares
    différentes → rien (réducteur accouplé directement à la poulie, le dessin par défaut) ; fiche muette (motrice ou
    tension absente) → rien. {clé de ligne: réglage}."""
    out = {}
    for f in sorted(releve.glob("*.json")):
        if f.name == "station.json" or f.name.startswith("geometrie"):
            continue
        try:
            lg = json.loads(f.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        if not isinstance(lg, dict) or lg.get("famille") not in ("telecabine", "telesiege_debrayable"):
            continue
        m, t, a = lg.get("motrice"), lg.get("tension"), lg.get("annee") or 0
        if m in ("aval", "amont") and m == t and 0 < int(a) < ANNEE_CARDAN and lg.get("cle"):
            out[lg["cle"]] = "cardan_" + m
    return out


def decouper(releve: Path, cle: str, gares: list) -> list:
    """Coupe la ligne `cle` du relevé en tronçons à ses gares intermédiaires (une seule ligne de la carte, des gares en
    ligne où le câble est dévié : Jardin Alpin). `gares` : [[lat, lon], …] de l'aval vers l'amont. Écrit `cle_1`,
    `cle_2`… (droites d'une gare à l'autre, profil relu sur le relief du relevé comme releve_station.py, pylônes
    reportés sur leur tronçon) et met la ligne entière de côté (`cle.json.avant_decoupe`). Rejouable : une fois
    coupée, rien ne change. Rend les clés des tronçons."""
    import math

    import numpy as np
    from releve_station import Repere, bilineaire

    cles = [f"{cle}_{k + 1}" for k in range(len(gares) + 1)]
    f = releve / f"{cle}.json"
    if not f.is_file():
        if all((releve / f"{c}.json").is_file() for c in cles):
            return cles
        raise SystemExit(f"decoupes : « {cle} » n'est pas une ligne du relevé")
    if not (isinstance(gares, list) and gares and all(isinstance(g, list) and len(g) == 2
                                                       and all(isinstance(v, (int, float)) for v in g) for g in gares)):
        raise SystemExit(f"decoupes.{cle} : [[lat, lon], …] attendu")
    lg = json.loads(f.read_text(encoding="utf-8"))
    grille = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    origine = json.loads((releve / "station.json").read_text(encoding="utf-8"))["origine"]
    relief = np.fromfile(releve / "relief.f32", dtype="<f4").reshape(int(grille["nz"]), int(grille["nx"]))
    rep = Repere(float(origine["lat"]), float(origine["lon"]))
    pas = float(grille["pas"])

    def hauteur(x: float, z: float) -> float:
        return float(bilineaire(relief, np.array([[(x - grille["x0"]) / pas]]), np.array([[(z - grille["z0"]) / pas]]))[0, 0])

    pts = [rep.local(*lg["aval"])] + [rep.local(float(g[0]), float(g[1])) for g in gares] + [rep.local(*lg["amont"])]
    a, b = pts[0], pts[-1]
    longueur = math.dist(a, b)
    ux, uz = (b[0] - a[0]) / longueur, (b[1] - a[1]) / longueur
    # (abscisses des gares projetées sur l'axe de la ligne entière : celles des pylônes du relevé)
    ds = [(p[0] - a[0]) * ux + (p[1] - a[1]) * uz for p in pts]
    if any(not 30.0 < d1 - d0 for d0, d1 in zip(ds, ds[1:])):
        raise SystemExit(f"decoupes.{cle} : gares hors de la ligne ou dans le désordre ({[round(d) for d in ds]})")
    for k, c in enumerate(cles):
        p0, p1 = pts[k], pts[k + 1]
        lk = math.dist(p0, p1)
        h0 = hauteur(*p0)
        m = max(2, int(math.ceil(lk / pas)))
        profil = [[round(lk * j / m, 2), round(hauteur(p0[0] + (p1[0] - p0[0]) * j / m, p0[1] + (p1[1] - p0[1]) * j / m) - h0, 2)]
                  for j in range(m + 1)]
        # pylône relevé sur ce tronçon : la projection sur l'axe entier est affine le long du tronçon droit
        pylones = []
        for q in lg.get("pylones", []):
            t = (float(q["d"]) - ds[k]) / (ds[k + 1] - ds[k])
            if 0.0 < t < 1.0:
                pylones.append(dict(q, d=round(t * lk, 2)))
        t = dict(lg)
        t.update({"cle": c, "nom": f"{lg.get('nom', cle)} {k + 1}",
                  "aval": [round(v, 7) for v in rep.geo(*p0)], "amont": [round(v, 7) for v in rep.geo(*p1)],
                  "altitude_aval": round(h0, 2), "profil": profil, "pylones": pylones,
                  "source": f"{lg.get('source', '')} ; tronçon {k + 1} sur {len(cles)}, coupé aux gares intermédiaires"})
        (releve / f"{c}.json").write_text(json.dumps(t, ensure_ascii=False, indent=1), encoding="utf-8")
    f.rename(releve / f"{cle}.json.avant_decoupe")
    return cles


def inverser(lg: dict) -> bool:
    """Ligne retournée : sa gare « aval » devient celle de la carte notée amont, et l'inverse. Pour un tronçon
    DESCENDANT d'une ligne continue, que la carte a dessiné dans l'autre sens (Matterhorn Express : de Schwarzsee les
    cabines descendent à Furgg avant de remonter) : les tronçons d'une ligne s'enchaînent gare amont → gare aval du
    suivant. Profil et pylônes relus depuis l'autre bout, galets de montée et de descente échangés ; le côté de la
    montée ne change pas (même brin, vu de l'autre bout, dans le nouveau sens de montée). Rejouable : rien si déjà
    fait (`inverse` dans la ligne). Rend True si la ligne a changé."""
    if lg.get("inverse") is True:
        return False
    profil = lg["profil"]
    fin, haut = float(profil[-1][0]), float(profil[-1][1])
    lg["altitude_aval"] = round(float(lg["altitude_aval"]) + haut, 2)
    lg["profil"] = [[round(fin - float(d), 2), round(float(h) - haut, 2)] for d, h in reversed(profil)]
    pylones = []
    for q in reversed(lg.get("pylones", [])):
        q = dict(q, d=round(fin - float(q["d"]), 2))
        if "montee" in q and "descente" in q:
            q["montee"], q["descente"] = q["descente"], q["montee"]
        pylones.append(q)
    lg["pylones"] = pylones
    lg["aval"], lg["amont"] = lg["amont"], lg["aval"]
    for k in ("aval_releve", "altitude_aval_releve", "decalage_aval_droite"):
        if k in lg:
            raise SystemExit(f"ligne {lg.get('cle')} : inverse après un décalage de la gare aval")
    lg["inverse"] = True
    return True


def decaler_aval(releve: Path, lg: dict, m) -> bool:
    """Gare aval déplacée de `m` mètres en travers de la ligne (à droite en regardant l'amont, négatif : à gauche), la
    gare amont fixe : deux gares voisines dont les quais se recouvrent dans le jeu (Funitel et télésiège des
    3 Vallées). Point de la carte gardé dans `aval_releve`, altitude décalée de l'écart du relief entre les deux
    points, profil relu sur le relief du relevé (comme decouper), pylônes reportés à la même fraction de la ligne.
    Rejouable : recalculé depuis `aval_releve`, rien ne change à valeur égale. Rend True si la ligne a changé."""
    import math

    import numpy as np
    from releve_station import Repere, bilineaire

    if not isinstance(m, (int, float)) or not 0.0 < abs(float(m)) <= 20.0:
        raise SystemExit(f"ligne {lg.get('cle')} : decalage_aval_droite = {m!r} (m, 0 < |m| ≤ 20)")
    if lg.get("decalage_aval_droite") == float(m):
        return False
    grille = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    origine = json.loads((releve / "station.json").read_text(encoding="utf-8"))["origine"]
    relief = np.fromfile(releve / "relief.f32", dtype="<f4").reshape(int(grille["nz"]), int(grille["nx"]))
    rep = Repere(float(origine["lat"]), float(origine["lon"]))
    pas = float(grille["pas"])

    def hauteur(x: float, z: float) -> float:
        return float(bilineaire(relief, np.array([[(x - grille["x0"]) / pas]]), np.array([[(z - grille["z0"]) / pas]]))[0, 0])

    if "aval_releve" not in lg:
        lg["aval_releve"] = list(lg["aval"])
        lg["altitude_aval_releve"] = lg["altitude_aval"]
    a0, b = rep.local(*lg["aval_releve"]), rep.local(*lg["amont"])
    l0 = math.dist(a0, b)
    # (x vers l'est, z vers le sud : la droite de (ux, uz) est (-uz, ux))
    ux, uz = (b[0] - a0[0]) / l0, (b[1] - a0[1]) / l0
    a = (a0[0] - uz * float(m), a0[1] + ux * float(m))
    lk = math.dist(a, b)
    h0 = hauteur(*a)
    n = max(2, int(math.ceil(lk / pas)))
    lg["profil"] = [[round(lk * j / n, 2), round(hauteur(a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n) - h0, 2)]
                    for j in range(n + 1)]
    lg["altitude_aval"] = round(float(lg["altitude_aval_releve"]) + h0 - hauteur(*a0), 2)
    l_avant = math.dist(rep.local(*lg["aval"]), b)
    for q in lg.get("pylones", []):
        q["d"] = round(float(q["d"]) * lk / l_avant, 2)
    lg["aval"] = [round(v, 7) for v in rep.geo(*a)]
    lg["decalage_aval_droite"] = float(m)
    if "position de la gare aval" not in lg.get("estime", []):
        lg["estime"] = lg.get("estime", []) + ["position de la gare aval"]
    return True


def joindre_aval(releve: Path, lg: dict, prec: str) -> bool:
    """Tronçon du haut prolongé vers l'aval jusqu'au bout amont du tronçon `prec` : la carte arrête souvent les deux
    voies de part et d'autre du bâtiment de la gare intermédiaire (25 m à Holenstein), alors que le moteur part d'un
    point COMMUN aux deux tronçons et recule chacun d'une demi-gare ; sans cela la gare de départ du haut est poussée
    d'autant dans le versant et le premier pylône tombe dessous. Pylônes gardés à leur place au sol (projetés sur le
    nouvel axe), profil relu sur le relief du relevé. Rejouable : rien si déjà fait. Rend True si la ligne a changé."""
    import math

    import numpy as np
    from releve_station import Repere, bilineaire

    f = releve / f"{prec}.json"
    if not isinstance(prec, str) or not f.is_file():
        raise SystemExit(f"ligne {lg.get('cle')} : joindre_aval = {prec!r} n'est pas une ligne du relevé")
    cible = json.loads(f.read_text(encoding="utf-8"))["amont"]
    if lg.get("joint_a") == prec and list(lg["aval"]) == list(cible):
        return False
    if "aval_releve" in lg:
        raise SystemExit(f"ligne {lg.get('cle')} : joindre_aval avec un décalage de la gare aval")
    grille = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    origine = json.loads((releve / "station.json").read_text(encoding="utf-8"))["origine"]
    relief = np.fromfile(releve / "relief.f32", dtype="<f4").reshape(int(grille["nz"]), int(grille["nx"]))
    rep = Repere(float(origine["lat"]), float(origine["lon"]))
    pas = float(grille["pas"])

    def hauteur(x: float, z: float) -> float:
        return float(bilineaire(relief, np.array([[(x - grille["x0"]) / pas]]), np.array([[(z - grille["z0"]) / pas]]))[0, 0])

    a0, b, a = rep.local(*lg["aval"]), rep.local(*lg["amont"]), rep.local(*cible)
    ecart = math.dist(a0, a)
    if not 0.0 < ecart <= 60.0:
        raise SystemExit(f"ligne {lg.get('cle')} : joindre_aval, {ecart:.1f} m entre les deux tronçons (60 au plus)")
    l0, lk = math.dist(a0, b), math.dist(a, b)
    fin = float(lg["profil"][-1][0])
    u0 = ((b[0] - a0[0]) / l0, (b[1] - a0[1]) / l0)
    u = ((b[0] - a[0]) / lk, (b[1] - a[1]) / lk)
    for q in lg.get("pylones", []):
        t = float(q["d"]) * l0 / fin
        q["d"] = round((a0[0] + u0[0] * t - a[0]) * u[0] + (a0[1] + u0[1] * t - a[1]) * u[1], 2)
    h0 = hauteur(*a)
    lg["altitude_aval"] = round(float(lg["altitude_aval"]) + h0 - hauteur(*a0), 2)
    n = max(2, int(math.ceil(lk / pas)))
    lg["profil"] = [[round(lk * j / n, 2), round(hauteur(a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n) - h0, 2)]
                    for j in range(n + 1)]
    lg["aval"] = list(cible)
    lg["joint_a"] = prec
    return True


def poser_axe(releve: Path, lg: dict, aval: list, amont: list) -> bool:
    """Les deux gares d'une ligne reportées à leur place MESURÉE (axe relevé au laser), [lat, lon], à 30 m au plus des bouts de
    la voie de la carte : profil et altitude aval relus sur le relief du relevé. Lignes sans pylône seulement (jumelles).
    Rejouable : rien si déjà fait. Rend True si la ligne a changé."""
    import math

    import numpy as np
    from releve_station import Repere, bilineaire

    for q in (aval, amont):
        if not (isinstance(q, list) and len(q) == 2 and all(isinstance(v, (int, float)) for v in q)):
            raise SystemExit(f"ligne {lg.get('cle')} : axe mesuré {q!r} n'est pas [lat, lon]")
    if list(lg["aval"]) == list(aval) and list(lg["amont"]) == list(amont):
        return False
    if lg.get("pylones"):
        raise SystemExit(f"ligne {lg.get('cle')} : axe mesuré sur une ligne à pylônes")
    grille = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    origine = json.loads((releve / "station.json").read_text(encoding="utf-8"))["origine"]
    relief = np.fromfile(releve / "relief.f32", dtype="<f4").reshape(int(grille["nz"]), int(grille["nx"]))
    rep = Repere(float(origine["lat"]), float(origine["lon"]))
    pas = float(grille["pas"])

    def hauteur(x: float, z: float) -> float:
        return float(bilineaire(relief, np.array([[(x - grille["x0"]) / pas]]), np.array([[(z - grille["z0"]) / pas]]))[0, 0])

    a, b = rep.local(*aval), rep.local(*amont)
    for bout, q in (("aval", a), ("amont", b)):
        if math.dist(rep.local(*lg[bout]), q) > 30.0:
            raise SystemExit(f"ligne {lg.get('cle')} : axe mesuré à plus de 30 m de la carte (gare {bout})")
    lk, h0 = math.dist(a, b), hauteur(*a)
    n = max(2, int(math.ceil(lk / pas)))
    lg["profil"] = [[round(lk * j / n, 2), round(hauteur(a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n) - h0, 2)]
                    for j in range(n + 1)]
    lg["altitude_aval"] = round(h0, 2)
    lg["aval"], lg["amont"] = [float(v) for v in aval], [float(v) for v in amont]
    lg["axe"] = [lg["aval"], lg["amont"]]
    return True


def prolonger_amont(releve: Path, lg: dict, point: list) -> bool:
    """Gare amont reportée à sa vraie place `point` = [lat, lon] (poulie de retour mesurée au laser, au-delà du bout de la
    voie de la carte, 200 m au plus) : profil relu sur le relief du relevé, pylônes gardés à leur abscisse. Rejouable :
    rien si déjà fait. Rend True si la ligne a changé."""
    import math

    import numpy as np
    from releve_station import Repere, bilineaire

    if not (isinstance(point, list) and len(point) == 2 and all(isinstance(v, (int, float)) for v in point)):
        raise SystemExit(f"ligne {lg.get('cle')} : amont_mesure = {point!r} n'est pas [lat, lon]")
    if list(lg["amont"]) == list(point):
        return False
    grille = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    origine = json.loads((releve / "station.json").read_text(encoding="utf-8"))["origine"]
    relief = np.fromfile(releve / "relief.f32", dtype="<f4").reshape(int(grille["nz"]), int(grille["nx"]))
    rep = Repere(float(origine["lat"]), float(origine["lon"]))
    pas = float(grille["pas"])

    def hauteur(x: float, z: float) -> float:
        return float(bilineaire(relief, np.array([[(x - grille["x0"]) / pas]]), np.array([[(z - grille["z0"]) / pas]]))[0, 0])

    a, b0, b = rep.local(*lg["aval"]), rep.local(*lg["amont"]), rep.local(*point)
    if math.dist(b0, b) > 200.0:
        raise SystemExit(f"ligne {lg.get('cle')} : amont_mesure à {math.dist(b0, b):.0f} m du bout de la carte (200 au plus)")
    lk, h0 = math.dist(a, b), hauteur(*a)
    n = max(2, int(math.ceil(lk / pas)))
    lg["profil"] = [[round(lk * j / n, 2), round(hauteur(a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n) - h0, 2)]
                    for j in range(n + 1)]
    lg["amont"] = [float(v) for v in point]
    return True


def decaler_ligne(lg: dict, m) -> bool:
    """Ligne entière déplacée de `m` mètres en travers (à droite en regardant l'amont, négatif : à gauche), profil et pylônes gardés :
    deux téléskis jumeaux dont les montées se touchent (au plus 6 m : le relief ne change pas). Rejouable."""
    import math
    if not isinstance(m, (int, float)) or not 0.0 < abs(float(m)) <= 6.0:
        raise SystemExit(f"ligne {lg.get('cle')} : decalage_droite = {m!r} (m, 0 < |m| ≤ 6)")
    reste = float(m) - float(lg.get("decalage_droite", 0.0))
    if abs(reste) < 0.001:
        return False
    a, b = lg["aval"], lg["amont"]
    k = math.cos(math.radians(float(a[0])))
    ux, uy = (float(b[1]) - float(a[1])) * k, float(b[0]) - float(a[0])
    n = math.hypot(ux, uy)
    dlat, dlon = -ux / n * reste / 111320.0, uy / n * reste / 111320.0 / k
    for c in ("aval", "amont"):
        lg[c] = [round(float(lg[c][0]) + dlat, 7), round(float(lg[c][1]) + dlon, 7)]
    lg["axe"] = [[round(float(q[0]) + dlat, 7), round(float(q[1]) + dlon, 7)] for q in lg["axe"]]
    lg["decalage_droite"] = float(m)
    return True


def ajouter_ligne(releve: Path, cle: str, d: dict) -> None:
    """Écrit la remontée `cle`, absente de la carte, sur le relief du relevé (rejouable)."""
    import numpy as np
    from releve_station import Repere, bilineaire
    if not re.fullmatch(r"[a-z0-9_]+", cle) or cle == "station":
        raise SystemExit(f"lignes_ajoutees : {cle!r} n'est pas une clé de remontée")
    st = json.loads((releve / "station.json").read_text(encoding="utf-8"))
    g = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    relief = np.fromfile(releve / "relief.f32", "<f4").reshape(g["nz"], g["nx"])
    rep = Repere(st["origine"]["lat"], st["origine"]["lon"])

    def sol(x, z):
        return float(bilineaire(relief, np.array([(x - g["x0"]) / g["pas"]]), np.array([(z - g["z0"]) / g["pas"]]))[0])

    a, b = rep.local(*d["aval"]), rep.local(*d["amont"])
    lon = math.dist(a, b)
    if lon < 60.0:
        raise SystemExit(f"lignes_ajoutees : {cle} a moins de 60 m")
    ux, uz = (b[0] - a[0]) / lon, (b[1] - a[1]) / lon
    h0 = sol(*a)
    m = max(2, math.ceil(lon / g["pas"]))
    # « axe_sur_pylones » : ligne à virage, le câble passe par chaque pylône de pylones_geo ; le profil est relevé sous lui
    coude = [(0.0, 0.0)]
    if d.get("axe_sur_pylones"):
        for q in d["pylones_geo"]:
            x, z = rep.local(*q)
            coude.append(((x - a[0]) * ux + (z - a[1]) * uz, (z - a[1]) * ux - (x - a[0]) * uz))
    coude.append((lon, 0.0))
    if any(q[0] <= p[0] for p, q in zip(coude, coude[1:])):
        raise SystemExit(f"lignes_ajoutees : {cle}, les pylônes d'une ligne à virage vont de l'aval vers l'amont")

    def travers(s):
        return float(np.interp(s, [c[0] for c in coude], [c[1] for c in coude]))

    profil = []
    for k in range(m + 1):
        s_, t_ = lon * k / m, travers(lon * k / m)
        profil.append([round(s_, 2), round(sol(a[0] + ux * s_ - uz * t_, a[1] + uz * s_ + ux * t_) - h0, 2)])
    pylones = []
    for q in d.get("pylones_geo", []):
        x, z = rep.local(*q)
        s_ = (x - a[0]) * ux + (z - a[1]) * uz
        ecart = abs((z - a[1]) * ux - (x - a[0]) * uz - travers(s_))
        if not 4.9 <= s_ <= lon - 4.9 or ecart > 12.0:
            raise SystemExit(f"lignes_ajoutees : pylône de {cle} à {s_:.0f} m de l'aval, {ecart:.0f} m de l'axe")
        pylones.append({"d": round(s_, 2), "montee": [[8, "S"]], "descente": [[6, "S"]]})
    fiche = {k: v for k, v in d.items() if k not in ("pylones_geo", "axe_geo", "axe_sur_pylones")}
    points = d["pylones_geo"] if d.get("axe_sur_pylones") else d.get("axe_geo", [])
    fiche.update({"cle": cle, "station": st["nom"]["fr"], "altitude_aval": round(h0, 2), "profil": profil,
                  "pylones": sorted(pylones, key=lambda p: p["d"]), "axe": [d["aval"], *points, d["amont"]]})
    (releve / f"{cle}.json").write_text(json.dumps(fiche, ensure_ascii=False, indent=1), encoding="utf-8")


def poser_pistes_anciennes(releve: Path, anciennes: list) -> int:
    """« pistes_anciennes » du complément → moteur/pistes_plus.json. Chaque piste : {"nom", "couleur" (0 à 3), "avec" : clé
    de la remontée d'époque sans laquelle elle n'est pas montrée, "points" : [[lat, lon, "vu" ou "estime"]…] du haut vers
    le bas, "source"}. « vu » : lu sur une photo aérienne d'époque ; « estime » : supposé entre deux points vus."""
    from releve_station import Repere
    st = json.loads((releve / "station.json").read_text(encoding="utf-8"))
    rep = Repere(st["origine"]["lat"], st["origine"]["lon"])
    out = []
    for p in anciennes:
        pts = p["points"]
        if p["couleur"] not in (0, 1, 2, 3) or len(pts) < 2 or not p.get("source") or any(q[2] not in ("vu", "estime") for q in pts):
            raise SystemExit(f"pistes_anciennes : {p.get('nom')!r} mal décrite")
        if not (releve / f"{p['avec']}.json").is_file():
            raise SystemExit(f"pistes_anciennes : {p['nom']!r} tient à {p['avec']!r}, absente du relevé")
        out.append([p["nom"], p["couleur"], [round(v, 1) for q in pts for v in rep.local(q[0], q[1])], {"avec": p["avec"]}])
    (releve / "moteur").mkdir(exist_ok=True)
    (releve / "moteur" / "pistes_plus.json").write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    return len(out)


def completer(releve: Path, complements: dict) -> dict:
    bilan = {"trains": 0, "edifices": 0}
    # ligne relevée deux fois (deux voies de la carte sur le même tracé) : {clé retirée: clé gardée}. Retirée seulement
    # si ses deux gares sont à moins de 15 m de celles de la ligne gardée. Rejouable : rien si elle n'est plus là.
    # ligne prise dans le rectangle de l'emprise mais qui n'est pas du domaine (station voisine, seconde voie d'un
    # évitement) : liste de clés retirées du relevé. Rejouable : rien si la ligne n'est plus là ; un relevé refait
    # les ramène, le complément les retire de nouveau.
    hors = complements.get("hors_domaine")
    if isinstance(hors, list) and hors:
        for cle in hors:
            if not isinstance(cle, str) or not re.fullmatch(r"[a-z0-9_]+", cle) or cle == "station":
                raise SystemExit(f"hors_domaine : {cle!r} n'est pas une clé de remontée")
            (releve / f"{cle}.json").unlink(missing_ok=True)
        bilan["hors_domaine"] = len(hors)
    # ligne absente de la carte (démontée, hors service) mais retrouvée sur la photo aérienne : {clé: {aval, amont :
    # [lat, lon], pylones_geo : [[lat, lon]…], et les champs d'une remontée}}. Profil relevé sur le relief à 25 m.
    ajoutees = complements.get("lignes_ajoutees")
    if isinstance(ajoutees, dict) and ajoutees:
        for cle, d in ajoutees.items():
            ajouter_ligne(releve, cle, d)
        bilan["lignes_ajoutees"] = len(ajoutees)
    if isinstance(complements.get("pistes_anciennes"), list):
        bilan["pistes_anciennes"] = poser_pistes_anciennes(releve, complements["pistes_anciennes"])
    doublons = complements.get("doublons")
    if isinstance(doublons, dict) and doublons:
        for retiree, gardee in doublons.items():
            f_r, f_g = releve / f"{retiree}.json", releve / f"{gardee}.json"
            if not isinstance(gardee, str) or retiree == gardee or not f_g.is_file():
                raise SystemExit(f"doublons : {retiree!r} → {gardee!r} (clé retirée → clé gardée, présente dans le relevé)")
            if not f_r.is_file():
                continue
            a, b = json.loads(f_r.read_text(encoding="utf-8")), json.loads(f_g.read_text(encoding="utf-8"))
            for bout in ("aval", "amont"):
                ecart = math.hypot((float(a[bout][0]) - float(b[bout][0])) * 111320.0,
                                   (float(a[bout][1]) - float(b[bout][1])) * 111320.0 * math.cos(math.radians(float(a[bout][0]))))
                if ecart > 15.0:
                    raise SystemExit(f"doublons : {retiree} n'est pas sur le tracé de {gardee} (gare {bout} à {ecart:.0f} m)")
            f_r.unlink()
        bilan["doublons"] = len(doublons)
    # lignes jumelles : deux téléphériques à voie unique, indépendants, côte à côte (une cabine chacun), relevés comme
    # deux lignes — {clé: clé de la ligne de référence}. La ligne prend le profil et l'altitude aval de sa référence
    # (leurs gares partagent le quai du milieu : mêmes niveaux), et ses gares sont ramenées au droit de celles de la
    # référence (même abscisse le long de l'axe). L'écart en travers à chaque gare (m, signé dans le repère de la
    # ligne : +x à droite en montant) est rendu aux câbles des deux lignes (« jumelle_aval », « jumelle_amont »).
    # Forme mesurée : {clé: {"ligne": clé de la référence, "aval": [lat, lon], "amont": [lat, lon], "ecart": m}} — axe de la
    # référence relevé au laser (poser_axe) et écart mesuré entre les deux axes, le même aux deux gares, du côté où la
    # carte met la voisine. Rejouable : une ligne déjà alignée ne change plus.
    ecarts_jumelles: dict = {}
    jumelles = complements.get("jumelles")
    if isinstance(jumelles, dict) and jumelles:
        for cle, ref in jumelles.items():
            mesure = ref if isinstance(ref, dict) else {}
            if mesure:
                ref = mesure.get("ligne")
                if set(mesure) != {"ligne", "aval", "amont", "ecart"} or not isinstance(mesure["ecart"], (int, float)):
                    raise SystemExit(f"jumelles : {cle!r}, forme mesurée = ligne, aval, amont, ecart")
            f_c, f_r = releve / f"{cle}.json", releve / f"{ref}.json"
            if not isinstance(ref, str) or cle == ref or not f_c.is_file() or not f_r.is_file():
                raise SystemExit(f"jumelles : {cle!r} → {ref!r} (deux lignes du relevé)")
            a, r = json.loads(f_c.read_text(encoding="utf-8")), json.loads(f_r.read_text(encoding="utf-8"))
            if mesure and poser_axe(releve, r, mesure["aval"], mesure["amont"]):
                f_r.write_text(json.dumps(r, ensure_ascii=False), encoding="utf-8")
            la0, lo0 = float(r["aval"][0]), float(r["aval"][1])
            m_lon = 111320.0 * math.cos(math.radians(la0))

            def en_m(pt):                      # (x vers l'est, y vers le sud, autour de la gare aval de la référence)
                return (float(pt[1]) - lo0) * m_lon, -(float(pt[0]) - la0) * 111320.0

            bx, by = en_m(r["amont"])
            n = math.hypot(bx, by)
            ux, uy = bx / n, by / n
            tx, ty = -uy, ux                   # (+x du repère de la ligne, comme le moteur)
            ecarts = {}
            for bout, (ox, oy) in (("aval", (0.0, 0.0)), ("amont", (bx, by))):
                px, py = en_m(a[bout])
                e = (px - ox) * tx + (py - oy) * ty
                if not 3.0 <= abs(e) <= 40.0:
                    raise SystemExit(f"jumelles : {cle} est à {e:.1f} m de {ref} en gare {bout} (3 à 40 m attendus)")
                if mesure:
                    e = math.copysign(float(mesure["ecart"]), e)
                qx, qy = ox + e * tx, oy + e * ty
                a[bout] = [round(la0 - qy / 111320.0, 7), round(lo0 + qx / m_lon, 7)]
                ecarts[bout] = round(e, 2)
            avant = f_c.read_text(encoding="utf-8")
            a["axe"] = [a["aval"], a["amont"]]
            a["profil"], a["altitude_aval"] = r["profil"], r["altitude_aval"]
            note = "profil et altitudes de la ligne jumelle"
            if note not in a.get("estime", []):
                a["estime"] = a.get("estime", []) + [note]
            apres = json.dumps(a, ensure_ascii=False)
            if apres != avant:
                f_c.write_text(apres, encoding="utf-8")
            ecarts_jumelles[ref] = {"jumelle_aval": ecarts["aval"], "jumelle_amont": ecarts["amont"]}
            ecarts_jumelles[cle] = {"jumelle_aval": -ecarts["aval"], "jumelle_amont": -ecarts["amont"]}
        bilan["jumelles"] = len(jumelles)
    # lignes à gares intermédiaires en ligne, coupées en tronçons (avant tout ce qui lit leurs clés)
    decoupes = complements.get("decoupes")
    if isinstance(decoupes, dict) and decoupes:
        for cle, gares in decoupes.items():
            decouper(releve, cle, gares)
        bilan["decoupes"] = len(decoupes)
    annexe = releve / "moteur" / "trains.json"
    if annexe.is_file() and isinstance(complements.get("trains"), dict):
        trains = json.loads(annexe.read_text(encoding="utf-8"))
        for t in trains.get("trains", []):
            c = complements["trains"].get(t.get("cle"))
            if isinstance(c, dict):
                for champ in ("rame", "catenaire"):
                    if isinstance(c.get(champ), dict):
                        t[champ] = c[champ]
                modelisees = c.get("gares_modelisees", [])
                pavillons = c.get("gares_pavillon", [])
                for a in t.get("arrets", []):
                    a.pop("batiment", None)
                    if a.get("nom") in modelisees:
                        a["batiment"] = False
                    elif a.get("nom") in pavillons:
                        a["batiment"] = "pavillon"
                manque = (set(modelisees) | set(pavillons)) - {a.get("nom") for a in t.get("arrets", [])}
                if manque:
                    raise SystemExit("gares_modelisees / gares_pavillon : arrêt absent de « %s » : %s" % (t.get("cle"), sorted(manque)))
                bilan["trains"] += 1
        annexe.write_text(json.dumps(trains, ensure_ascii=False), encoding="utf-8")
    # livrées des cabines : {clé de ligne: "#caisse#liseré#toit"} (hexadécimal, les deux dernières facultatives)
    cabines = complements.get("cabines")
    sortie = releve / "moteur" / "livrees.json"
    entrainements = entrainements_cardan(releve)
    bilan["cardans"] = len(entrainements)
    # siège d'un télésiège, à la place de celui de sa famille : réglage de ligne « siege » (SIEGES), porté au moteur par
    # livrees.json (« cables » → table REGLAGES ; LigneRemontee._modele_siege)
    sieges = {}
    for cle, regl in (complements.get("lignes") or {}).items():
        if isinstance(regl, dict) and "siege" in regl:
            if regl["siege"] not in SIEGES:
                raise SystemExit(f"ligne {cle} : siege « {regl['siege']} » inconnu ({', '.join(SIEGES)})")
            sieges[cle] = regl["siege"]
    # (des « cables » seuls suffisent : sans livrée ni entraînement, ils n'étaient pas écrits)
    if (isinstance(cabines, dict) and cabines) or entrainements or sieges or complements.get("cables"):
        cabines = cabines if isinstance(cabines, dict) else {}
        connues = {json.loads(f.read_text(encoding="utf-8")).get("cle") for f in releve.glob("*.json")
                   if f.name not in ("station.json",) and not f.name.startswith("geometrie")}
        for cle in cabines:
            if cle not in connues:
                raise SystemExit("livrée d'une ligne absente du relevé : %s" % cle)
        sortie.parent.mkdir(parents=True, exist_ok=True)
        annexe_c = {"cabines": cabines}
        # câbles : {clé: {"porteurs": 1, "cavaliers": false}} pour une ligne à un seul porteur par voie, sans cavaliers
        cables = complements.get("cables")
        if isinstance(cables, dict) and cables:
            for cle in cables:
                if cle not in connues:
                    raise SystemExit("câbles d'une ligne absente du relevé : %s" % cle)
            bilan["cables"] = len(cables)
        cables = {k: dict(v) for k, v in (cables or {}).items()}
        # funiculaire à l'air libre (« air_libre ») sans « trace » : le tracé en plan de la carte (« axe » de la fiche), en
        # mètres vers l'est et vers le sud depuis la gare aval (FuniAirLibre le ramène sur ses deux gares)
        for cle, c in cables.items():
            if c.get("air_libre") is True and "trace" not in c:
                lg_f = json.loads((releve / f"{cle}.json").read_text(encoding="utf-8"))
                axe_f = lg_f.get("axe") or []
                if len(axe_f) < 2:
                    raise SystemExit(f"câbles : {cle} est « air_libre » sans tracé (ni « trace », ni « axe » dans le relevé)")
                la_f, lo_f = float(lg_f["aval"][0]), float(lg_f["aval"][1])
                m_lon_f = 111320.0 * math.cos(math.radians(la_f))
                c["trace"] = [[round((float(q[1]) - lo_f) * m_lon_f, 1), round(-(float(q[0]) - la_f) * 111320.0, 1)]
                              for q in axe_f]
        # remontée ajoutée à virage : la place de chaque pylône donne l'axe du câble au moteur
        for cle, d in (complements.get("lignes_ajoutees") or {}).items():
            if d.get("axe_sur_pylones"):
                cables.setdefault(cle, {})["axe_pylones"] = d["pylones_geo"]
        for cle, ecarts in ecarts_jumelles.items():
            cables.setdefault(cle, {}).update(ecarts)
        for cle, entr in entrainements.items():
            cables.setdefault(cle, {}).setdefault("entrainement", entr)
        for cle, siege in sieges.items():
            cables.setdefault(cle, {})["siege"] = siege
        if cables:
            annexe_c["cables"] = cables
        sortie.write_text(json.dumps(annexe_c, ensure_ascii=False), encoding="utf-8")
        bilan["cabines"] = len(cabines)
    else:
        sortie.unlink(missing_ok=True)
    # gares posées à leur altitude vraie là où le relief de la station (maille large) l'écrase : {clé: {"altitude_amont": m,
    # "sur": m}} relève la fin du profil, en rampe sur les derniers « sur » mètres. Rejouable : l'écart restant est nul.
    lignes = complements.get("lignes")
    geometrie: dict = {}
    if isinstance(lignes, dict):
        for cle, regl in lignes.items():
            f = releve / f"{cle}.json"
            if not f.is_file() or not isinstance(regl, dict):
                raise SystemExit(f"ligne : « {cle} » n'est pas une ligne du relevé")
            lg = json.loads(f.read_text(encoding="utf-8"))
            change = False
            if "decalage_aval_droite" in regl:
                change = decaler_aval(releve, lg, regl["decalage_aval_droite"]) or change
            if "decalage_droite" in regl:
                change = decaler_ligne(lg, regl["decalage_droite"]) or change
            if regl.get("inverse") is True:
                change = inverser(lg) or change
            # (après le retournement : on joint la gare aval du sens de marche ; un tronçon du dessous retourné vient avant)
            if "joindre_aval" in regl:
                change = joindre_aval(releve, lg, regl["joindre_aval"]) or change
            if "amont_mesure" in regl:
                change = prolonger_amont(releve, lg, regl["amont_mesure"]) or change
            # côté du brin montant, vu de la gare aval vers l'amont (« droite » | « gauche »), à la place de celui de la
            # fiche ou, sans fiche, du défaut (droite) : il fixe le sens de rotation de la boucle. Source dans « sources ».
            if "sens" in regl:
                if regl["sens"] not in ("droite", "gauche"):
                    raise SystemExit(f"ligne {cle} : sens = « droite » ou « gauche »")
                if lg.get("sens_droite") != (regl["sens"] == "droite"):
                    lg["sens_droite"] = regl["sens"] == "droite"
                    change = True
            if "altitude_amont" in regl:
                profil = lg["profil"]
                ecart = float(regl["altitude_amont"]) - (float(lg["altitude_aval"]) + float(profil[-1][1]))
                sur = float(regl.get("sur", 100.0))
                fin = float(profil[-1][0])
                if abs(ecart) > 0.05:
                    for pt in profil:
                        pt[1] = round(pt[1] + ecart * min(max((pt[0] - (fin - sur)) / sur, 0.0), 1.0), 2)
                    change = True
            # genre et caractéristiques publiés, à la place de ceux de la carte (ex. un 3S relevé comme téléphérique) :
            # famille, voie (m), places, constructeur, année, diamètre du câble (mm), débit (p/h), espacement (m) ; télésiège :
            # appareil remplacé encore sur la carte, et dont la fiche du même nom n'a pas été rapprochée (Parsa)
            genres = {"telepherique": "téléphérique", "trois_s": "téléporté tricâble (3S)", "funitel": "funitel",
                      "telecabine": "télécabine", "telesiege_debrayable": "télésiège débrayable",
                      "telesiege_fixe": "télésiège fixe", "funiculaire": "funiculaire"}
            if "famille" in regl:
                if regl["famille"] not in genres:
                    raise SystemExit(f"ligne {cle} : famille « {regl['famille']} » inconnue ({', '.join(genres)})")
                if lg.get("famille") != regl["famille"]:
                    lg["famille"] = regl["famille"]
                    lg["estime"] = [e for e in lg.get("estime", []) if "relevé comme" not in e and "déduit des places" not in e]
                    change = True
            # « fiche: false » : fiche d'un autre appareil du même nom, posée à tort ici. Constructeur, année et code effacés, secteur
            # à redonner s'il venait d'elle ; la vitesse reste (jamais baissée). Avant les champs publiés, qui l'emportent.
            if "fiche" in regl:
                if regl["fiche"] is not False:
                    raise SystemExit(f"ligne {cle} : « fiche » n'admet que false (fiche à retirer)")
                if lg.get("quartier_source") == "fiche" and not regl.get("quartier"):
                    raise SystemExit(f"ligne {cle} : fiche retirée, son secteur est à redonner (« quartier »)")
                propre = {"source": str(lg.get("source", "")).split(" ; fiche de la remontée")[0]}
                if regl.get("quartier"):
                    propre.update(quartier=str(regl["quartier"]), quartier_source="voisine")
                if "code_fiche" in lg or lg.get("source") != propre["source"]:
                    propre.update(constructeur="", annee=0)
                    lg.pop("code_fiche", None)
                if any(lg.get(k) != v for k, v in propre.items()):
                    lg.update(propre)
                    change = True
            for champ, bornes in (("voie", (1.0, 40.0)), ("places", (1, 300)), ("annee", (1850, 2100)),
                                  ("diametre_cable", (10.0, 90.0)), ("debit", (50.0, 9000.0)), ("espacement", (4.0, 400.0))):
                if champ in regl:
                    v = regl[champ]
                    if not isinstance(v, (int, float)) or not bornes[0] <= v <= bornes[1]:
                        raise SystemExit(f"ligne {cle} : {champ} = {v!r} hors de {bornes}")
                    if lg.get(champ) != v or champ in lg.get("estime", []):
                        lg[champ] = v
                        lg["estime"] = [e for e in lg.get("estime", []) if e != champ]
                        change = True
            if isinstance(regl.get("constructeur"), str) and lg.get("constructeur") != regl["constructeur"]:
                lg["constructeur"] = regl["constructeur"]
                change = True
            if "famille" in regl or "places" in regl:
                genre = genres.get(lg.get("famille"), "")
                # funitel : deux trains à va-et-vient (cables.<clé>.pulse) ou double monocâble (livrée « /dmc »)
                if lg.get("famille") == "funitel":
                    if ((complements.get("cables") or {}).get(cle, {}).get("pulse") or {}).get("va_et_vient"):
                        genre = "funitel à va-et-vient"
                    elif str((complements.get("cabines") or {}).get(cle, "")).endswith("/dmc"):
                        genre = "double monocâble"
                if lg.get("famille") == "teleski" and "places" in regl:
                    genre = "téléski"
                if genre:
                    t = f"{genre} {int(lg.get('places', 0))} places"
                    if genre == "téléski" and int(lg.get("places", 0)) <= 1:
                        t = genre
                    if lg.get("type") != t:
                        lg["type"] = t
                        change = True
            # vitesse publiée (m/s), à la place de la valeur estimée du relevé
            if "vitesse" in regl and (lg.get("vitesse") != float(regl["vitesse"]) or "vitesse" in lg.get("estime", [])):
                lg["vitesse"] = float(regl["vitesse"])
                lg["estime"] = [e for e in lg.get("estime", []) if e != "vitesse"]
                change = True
            # pylônes de la carte qui n'existent pas (nœud de gare noté pylône, doublon) : retirés par leur distance à
            # la gare aval (à 10 m près), source dans « sources ». Rejouable : une fois retirés, plus rien ne correspond.
            if "pylones_retirer" in regl:
                avant = len(lg.get("pylones", []))
                lg["pylones"] = [q for q in lg.get("pylones", [])
                                 if not any(abs(float(q["d"]) - float(d)) <= 10.0 for d in regl["pylones_retirer"])]
                change = change or len(lg["pylones"]) != avant
            # pylônes de la carte à la place de ceux posés par la règle : une fiche annonce plus de pylônes que la carte
            # n'en porte, le relevé les a alors tous posés à pas régulier (fiches_remontees.py) et ceux de la carte,
            # réels, ne servaient plus. `pylones_carte` : leurs abscisses depuis la gare aval (m, de l'aval vers
            # l'amont, source dans « sources »). Seulement si les galets du relevé sont ceux par défaut (une fiche
            # pylône par pylône va avec ses positions). Rejouable : une fois posés, rien ne change.
            # `pylones_estimes` : de même, mais positions ESTIMÉES (aucun relevé : placées sur le profil, aux ruptures de
            # pente) ; la ligne reste marquée « position des pylônes » estimée. Avec `balanciers` (fiche pylône par
            # pylône), les galets relevés peuvent être remplacés : ceux de la fiche sont reposés juste après.
            cle_pos = "pylones_carte" if "pylones_carte" in regl else "pylones_estimes"
            if cle_pos in regl:
                ds = regl[cle_pos]
                fin = float(lg["profil"][-1][0])
                if not (isinstance(ds, list) and ds and all(isinstance(d, (int, float)) for d in ds)
                        and all(b - a >= 6.0 for a, b in zip(ds, ds[1:])) and 5.0 <= ds[0] and ds[-1] <= fin - 5.0):
                    raise SystemExit(f"ligne {cle} : {cle_pos} = abscisses croissantes (m), à 6 m au moins l'une de l'autre")
                defaut = {"montee": [[8, "S"]], "descente": [[6, "S"]]}
                if "balanciers" not in regl and any({k: q.get(k) for k in defaut} != defaut for q in lg.get("pylones", [])):
                    raise SystemExit(f"ligne {cle} : {cle_pos} ne remplace pas des pylônes aux galets relevés")
                if [float(q["d"]) for q in lg.get("pylones", [])] != [round(float(d), 2) for d in ds]:
                    lg["pylones"] = [dict({"d": round(float(d), 2)}, **defaut) for d in ds]
                    change = True
                estimee = cle_pos == "pylones_estimes"
                if estimee != ("position des pylônes" in lg.get("estime", [])):
                    lg["estime"] = [e for e in lg.get("estime", []) if e != "position des pylônes"] + (
                        ["position des pylônes"] if estimee else [])
                    change = True
            # hauteurs publiées des pylônes, de l'aval vers l'amont (une par pylône du relevé) ; « estimer » : hauteur
            # la plus faible qui garde le câble à GARDE_CABLE m au-dessus du relief (ESTIMÉ ; sinon 10 m par défaut,
            # et le câble d'un téléphérique plongeait vers un pylône nain)
            # balanciers d'une fiche qui compte plus de pylônes que la carte (pylônes de gare non cartographiés) : ceux
            # de la fiche à poser sur les pylônes du relevé, dans l'ordre, de l'aval vers l'amont —
            # `balanciers` : [[montée, descente], …], chacun [[nombre, « S » | « C »], …] ; source dans « sources »
            # (funitel, [[8, « S »], [8, « C »]] : le 8SC des fiches, huit galets dessous et huit dessus face à face)
            if "balanciers" in regl:
                bs = regl["balanciers"]
                ok = isinstance(bs, list) and len(bs) == len(lg.get("pylones", [])) and all(
                    isinstance(b, list) and len(b) == 2 and all(
                        isinstance(c, list) and c and all(isinstance(g, list) and len(g) == 2 and isinstance(g[0], int)
                                                          and g[0] > 0 and g[1] in ("S", "C") for g in c) for c in b) for b in bs)
                if not ok:
                    raise SystemExit(f"ligne {cle} : balanciers = [[montée, descente], …] pour chacun des {len(lg.get('pylones', []))} pylônes")
                for q, b in zip(lg["pylones"], bs):
                    if q.get("montee") != b[0] or q.get("descente") != b[1]:
                        q["montee"], q["descente"] = b[0], b[1]
                        change = True
            if regl.get("hauteurs_pylones") == "estimer":
                geometrie[cle] = [{"k": k, "h": h} for k, h in enumerate(estimer_hauteurs(lg))]
            elif "hauteurs_pylones" in regl:
                # (null : hauteur inconnue, calculée par le moteur entre les connues)
                hauts = [None if h is None else float(h) for h in regl["hauteurs_pylones"]]
                if len(hauts) != len(lg.get("pylones", [])):
                    raise SystemExit(f"ligne « {cle} » : {len(hauts)} hauteurs pour {len(lg.get('pylones', []))} pylônes")
                geometrie[cle] = [{"k": k, "h": h} for k, h in enumerate(hauts) if h is not None]
            if change:
                f.write_text(json.dumps(lg, ensure_ascii=False), encoding="utf-8")
            bilan["lignes"] = bilan.get("lignes", 0) + 1
    sortie_g = releve / "geometrie_complement.json"
    if geometrie:
        sortie_g.write_text(json.dumps(geometrie, ensure_ascii=False), encoding="utf-8")
    else:
        sortie_g.unlink(missing_ok=True)
    # gares accrochées au versant (bâtiment en encorbellement, pas de terrassement) : [[clé, "aval" | "amont"]...]
    accrochees = complements.get("gares_accrochees")
    sortie_a = releve / "moteur" / "gares.json"
    gares: dict = {}
    if isinstance(accrochees, list) and accrochees:
        for g in accrochees:
            if not (isinstance(g, list) and len(g) == 2 and g[1] in ("aval", "amont") and (releve / f"{g[0]}.json").is_file()):
                raise SystemExit(f"gares_accrochees : {g!r} n'est pas [clé d'une ligne du relevé, « aval » ou « amont »]")
        gares["accrochees"] = accrochees
        bilan["gares_accrochees"] = len(accrochees)
    # gares déplacées sur leur axe (deux gares voisines qui se chevauchent) : {"avances_aval": {clé: m}, "reculs_amont": {clé: m}}
    decalees = complements.get("gares_decalees")
    if isinstance(decalees, dict) and decalees:
        for sorte, table in decalees.items():
            if sorte not in ("avances_aval", "reculs_amont") or not isinstance(table, dict):
                raise SystemExit(f"gares_decalees : « {sorte} » n'est ni avances_aval ni reculs_amont")
            for cle, m in table.items():
                if not (releve / f"{cle}.json").is_file() or not isinstance(m, (int, float)) or not (-24.0 if sorte == "reculs_amont" else 0.0) <= float(m) <= 80.0 or not m:
                    raise SystemExit(f"gares_decalees.{sorte} : {cle!r} → {m!r} (clé du relevé, 0 < m ≤ 80 ; recul amont : −24 ≤ m)")
            gares[sorte] = {c: float(m) for c, m in table.items()}
        bilan["gares_decalees"] = sum(len(t) for t in decalees.values())
    # lignes à plusieurs tronçons, gare intermédiaire continue (tous les véhicules la traversent) : [[clé du bas, clé du
    # haut], …] → table JUMELAGES du moteur, [bas, haut, "continu"]. [bas, haut, "arret"] : gare intermédiaire où les
    # cabines s'arrêtent vraiment (portes ouvertes, on y descend et on y monte dans les deux sens : Jardin Alpin) →
    # « arrets » de gares.json, à part (un jeu plus ancien n'y voit qu'une gare traversée). [bas, haut, "angle"] : gare
    # d'angle (le câble tourne, on n'y monte ni n'y descend ; les véhicules débrayés la passent sans s'arrêter : Grand
    # Paradis) → « angles » de gares.json, à part de même
    jum = complements.get("troncons")
    if isinstance(jum, list) and jum:
        for j in jum:
            if not (isinstance(j, list) and len(j) in (2, 3) and all(isinstance(c, str) and (releve / f"{c}.json").is_file() for c in j[:2])
                    and (len(j) == 2 or j[2] in ("arret", "angle"))):
                raise SystemExit(f"troncons : {j!r} n'est pas [clé du tronçon bas, clé du tronçon haut(, « arret » | « angle »)]")
            # (la cabine passe d'un tronçon à l'autre sans changer de côté ; un tronçon sans fiche propre gardait la
            # droite par défaut, l'autre la gauche de sa fiche — Olympe, Jardin Alpin, 28/12/2026)
            cotes = [json.loads((releve / f"{c}.json").read_text(encoding="utf-8")).get("sens_droite") for c in j[:2]]
            if cotes[0] != cotes[1]:
                raise SystemExit(f"troncons : {j[0]} et {j[1]} montent de côtés opposés — réglage « sens » de l'un des deux")
        gares["jumelages"] = [[j[0], j[1], "continu"] for j in jum]
        for sorte, nom in (("arret", "arrets"), ("angle", "angles")):
            paires = [[j[0], j[1]] for j in jum if len(j) == 3 and j[2] == sorte]
            if paires:
                gares[nom] = paires
                bilan[nom] = len(paires)
        bilan["troncons"] = len(jum)
    # gares voisines posées sur un palier commun à l'altitude donnée : [[[[clé, aval?, arrière m, devant?], …], altitude,
    # marge latérale m, raccord m], …] (table PALIERS du moteur)
    paliers = complements.get("paliers")
    if isinstance(paliers, list) and paliers:
        for pl in paliers:
            ok = isinstance(pl, list) and len(pl) == 4 and isinstance(pl[0], list) and pl[0] \
                and all(isinstance(v, (int, float)) for v in pl[1:])
            ok = ok and all(isinstance(g, list) and len(g) == 4 and (releve / f"{g[0]}.json").is_file()
                            and isinstance(g[1], bool) and isinstance(g[2], (int, float)) and isinstance(g[3], bool)
                            for g in pl[0])
            if not ok:
                raise SystemExit(f"paliers : {pl!r} n'est pas [[[clé, aval?, arrière, devant?], …], altitude, marge, raccord]")
        gares["paliers"] = paliers
        bilan["paliers"] = len(paliers)
    # couloirs sous le câble, à la sortie d'une gare où le relief de la station (maille de 25 m) remplit un vide réel :
    # [[clé, aval?, longueur m, pente du câble (m/m, + en s'éloignant de la gare), profondeur sous la gare m], …]
    couloirs = complements.get("couloirs_cable")
    if isinstance(couloirs, list) and couloirs:
        for c in couloirs:
            ok = isinstance(c, list) and len(c) == 5 and isinstance(c[0], str) and (releve / f"{c[0]}.json").is_file() \
                and isinstance(c[1], bool) and all(isinstance(v, (int, float)) for v in c[2:]) \
                and 5.0 <= c[2] <= 200.0 and -2.0 <= c[3] <= 2.0 and 0.0 <= c[4] <= 30.0
            if not ok:
                raise SystemExit(f"couloirs_cable : {c!r} n'est pas [clé, aval?, longueur 5-200, pente ±2, profondeur 0-30]")
        gares["couloirs_cable"] = couloirs
        bilan["couloirs_cable"] = len(couloirs)
    # croisements en plan de deux lignes (pylône à deux étages) : candidats (table CROISEMENTS_CANDIDATS du moteur,
    # qui ne pose le pylône que si l'écart de ses câbles, calculés sans lui, est sous la garde), ou imposés (table
    # CROISEMENTS) / interdits à la main : {"imposer": [[clé du dessus, clé du dessous], …], "interdire": [[clé, clé], …]} ;
    # « pylones » : [[clé, rang du pylône dans le relevé, h_min, h_max], …] — hauteur (sol → câble) bornée du pylône voisin
    # d'un croisement où aucun pylône à deux étages ne se pose (portée d'un téléphérique, d'un funitel), table
    # HAUTEURS_CROISEMENT du moteur
    crois, candidats, detail, hauteurs = croisements(releve, complements.get("croisements"))
    if hauteurs:
        gares["hauteurs_croisement"] = hauteurs
        bilan["hauteurs_croisement"] = len(hauteurs)
    if crois:
        gares["croisements"] = crois
        bilan["croisements"] = len(crois)
    if candidats:
        gares["croisements_candidats"] = candidats
        bilan["croisements_candidats"] = len(candidats)
    bilan["croisements_en_plan"] = len(detail)
    if gares:
        sortie_a.write_text(json.dumps(gares, ensure_ascii=False), encoding="utf-8")
    else:
        sortie_a.unlink(missing_ok=True)
    edifices = complements.get("edifices")
    sortie = releve / "moteur" / "edifices.json"
    if isinstance(edifices, list) and edifices:
        # (le moteur n'accepte qu'un nom de 24 caractères au plus, minuscules, chiffres et « _ » : edifices_domaine._nom)
        for e in edifices:
            if not re.fullmatch(r"[a-z0-9_]{1,24}", str(e.get("cle", ""))):
                raise SystemExit("clé d'édifice refusée par le moteur (24 caractères au plus, a-z 0-9 _) : %r" % e.get("cle"))
        # (pièce à « fichier » : ses champs volumineux — maillage d'un rocher — sont dans outils/complements/donnees)
        edifices = [dict(e, pieces=[piece_complete(p) for p in e.get("pieces", [])]) for e in edifices]
        sortie.parent.mkdir(parents=True, exist_ok=True)
        sortie.write_text(json.dumps({"matieres": complements.get("matieres", {}), "edifices": edifices}, ensure_ascii=False),
                          encoding="utf-8")
        bilan["edifices"] = len(edifices)
    else:
        sortie.unlink(missing_ok=True)
    bilan["secteurs"] = secteurs(releve, complements.get("secteurs"))
    return bilan


def piece_complete(p):
    """Une pièce d'édifice, ses champs de « fichier » (JSON de outils/complements/donnees) ajoutés."""
    if not isinstance(p, dict) or "fichier" not in p:
        return p
    nom = str(p["fichier"])
    if not re.fullmatch(r"[a-z0-9_]+\.json", nom):
        raise SystemExit("fichier de pièce refusé : %r" % nom)
    lu = json.loads((Path(__file__).resolve().parent / "complements" / "donnees" / nom).read_text(encoding="utf-8"))
    return {**lu, **{k: v for k, v in p.items() if k != "fichier"}}


def secteurs(releve: Path, table) -> int:
    """Domaines nommés de la station, inscrits en bas des panneaux de piste (DomaineSkiable.station_de_piste ;
    « LES GRANDS MONTETS » sur le panneau photographié) :
    {"NOM COURT": ["clé de remontée", "quartier:Quartier de la fiche", …], …}. Chaque remontée nommée (ou de ce quartier,
    si elle n'est pas nommée ailleurs) donne au secteur les deux bouts de sa ligne ; une piste prend le secteur du bout de
    remontée le plus proche du milieu de son axe. Écrit RELEVE/moteur/secteurs.json : [[nom, x, z], …]."""
    sortie = releve / "moteur" / "secteurs.json"
    if not isinstance(table, dict) or not table:
        sortie.unlink(missing_ok=True)
        return 0
    from releve_station import Repere
    origine = json.loads((releve / "station.json").read_text(encoding="utf-8"))["origine"]
    rep = Repere(float(origine["lat"]), float(origine["lon"]))
    lignes = {}
    for f in sorted(releve.glob("*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        if isinstance(d, dict) and "famille" in d and "aval" in d and "amont" in d:
            lignes[d["cle"]] = d
    nommees = {c: nom for nom, cles in table.items() for c in cles if not c.startswith("quartier:")}
    for c in nommees:
        if c not in lignes:
            raise SystemExit(f"secteurs : remontée {c!r} absente du relevé")
    points = []
    for nom, cles in table.items():
        if not isinstance(nom, str) or not 0 < len(nom) <= 24 or not isinstance(cles, list):
            raise SystemExit(f"secteurs : {nom!r} → [clé ou « quartier:… », …] (nom de 24 caractères au plus)")
        quartiers = {c[9:] for c in cles if c.startswith("quartier:")}
        for c, d in lignes.items():
            if nommees.get(c) == nom or (c not in nommees and d.get("quartier") in quartiers):
                for bout in ("aval", "amont"):
                    x, z = rep.local(float(d[bout][0]), float(d[bout][1]))
                    points.append([nom, round(x, 1), round(z, 1)])
    sortie.parent.mkdir(parents=True, exist_ok=True)
    sortie.write_text(json.dumps(points, ensure_ascii=False), encoding="utf-8")
    return len(points)




# Croisements (pylône à deux étages, RemonteesDomaine._croisements). Écart vertical minimal entre le câble du dessus et
# celui du dessous au point de croisement : RemonteesDomaine.ECART_CROISEMENT, 7 m (ESTIMÉ : véhicule du dessus 3,6 à
# 4,4 m sous son câble, VehiculeRemontee.hauteur_cable_gare, plus 2,5 à 3,5 m de garde au-dessus du câble et des pinces
# du dessous).
# Hauteur naturelle des câbles (cable_naturel) : pylônes du relevé à la hauteur la plus faible qui garde le véhicule au-
# dessus du relief (estimer_hauteurs, réglages ESTIMÉS par famille ci-dessous). Comparée aux câbles du jeu au point de
# croisement (banc_audit_pylones --croisements, 34 croisements des cinq stations importées, 12/12/2026), elle se trompe
# de -24 à +8 m par ligne (p10 -7,6 m, p90 +3,9 m) : elle ne dit pas si l'écart naturel suffit. Chaque croisement en
# plan est donc un CANDIDAT : le moteur calcule au chargement les deux câbles sans pylône de croisement, comme il les
# construira, et ne pose le pylône à deux étages que si leur écart est sous la garde. Elle ne sert ici qu'à départager
# deux lignes de même rang (le moteur les départage ensuite sur ses propres câbles).
# famille → (garde du câble au-dessus du relief m, hauteur minimale d'un pylône m, câble en gare m), ESTIMÉS
REGLAGES_CABLE = {"teleski": (9.5, 6.0, 4.2), "telesiege_fixe": (9.5, 5.0, 4.0), "telesiege_debrayable": (9.5, 6.0, 4.0),
                  "telecabine": (9.5, 7.0, 4.0)}
FLECHE_CROISEMENT = 0.015
# Qui passe dessus : le rang de la famille (le téléski jamais : sa perche doit atteindre le skieur, 9 m au plus ; le
# télésiège sous la télécabine : siège évacué à la corde, 15 m du sol en règle générale) ; à rang égal, le câble
# naturellement le plus haut. Deux téléskis ne se croisent pas sur un pylône à deux étages (rendus à part). Téléphérique,
# 3S, funitel : un pylône imposé dans leur portée n'existe pas ; un croisement qui les touche se dit à la main.
RANG_CROISEMENT = {"teleski": 0, "telesiege_fixe": 1, "telesiege_debrayable": 2, "telecabine": 3}
M_PAR_DEGRE_LAT = 111_320.0


def _sol_profil(profil: list, d: float) -> float:
    for (d0, h0), (d1, h1) in zip(profil, profil[1:]):
        if d0 <= d <= d1:
            return h0 + (h1 - h0) * ((d - d0) / (d1 - d0) if d1 > d0 else 0.0)
    return profil[0][1] if d < profil[0][0] else profil[-1][1]


def cable_naturel(lg: dict, d: float, connues: dict = None) -> float:
    """Altitude (m) du câble de la ligne à d m de la gare aval, sans croisement (ESTIMÉ) : pylônes à leur hauteur connue
    (`connues` : {rang: m}, geometrie_*.json du relevé), sinon à celle d'estimer_hauteurs (REGLAGES_CABLE), câble droit
    d'un appui à l'autre moins la flèche."""
    profil = [(float(a), float(b)) for a, b in lg["profil"]]
    garde, h_min, h_gare = REGLAGES_CABLE.get(lg.get("famille"), (GARDE_CABLE, 8.0, H_GARE_CABLE))
    hs = estimer_hauteurs(lg, garde=garde, h_min=h_min, h_gare=h_gare, fleche=FLECHE_CROISEMENT, rampe_m=100.0)
    connues = connues or {}
    appuis = [(profil[0][0], profil[0][1] + h_gare)]
    appuis += [(float(q["d"]), _sol_profil(profil, float(q["d"])) + float(connues.get(k, hs[k])))
               for k, q in enumerate(lg.get("pylones", []))]
    appuis.append((profil[-1][0], profil[-1][1] + h_gare))
    for (a, ya), (b, yb) in zip(appuis, appuis[1:]):
        if a <= d <= b:
            t = (d - a) / (b - a) if b > a else 0.0
            return float(lg["altitude_aval"]) + ya + (yb - ya) * t - 4.0 * FLECHE_CROISEMENT * (b - a) * t * (1.0 - t)
    return float(lg["altitude_aval"]) + _sol_profil(profil, d) + h_gare


def croisements(releve: Path, manuels) -> tuple:
    """Croisements des lignes à câble du relevé qui se croisent en plan entre leurs gares (à 20 m au moins de chacune,
    comme RemonteesDomaine._croisements). Candidats [dessus, dessous] : toutes deux de RANG_CROISEMENT et pas deux
    téléskis ; dessus : RANG_CROISEMENT, puis le câble naturellement le plus haut (cable_naturel, ESTIMÉ). `manuels` :
    {"imposer": [[dessus, dessous]…], "interdire": [[a, b]…]} l'emporte ; "pylones": [[clé, rang, h_min, h_max]…] est
    contrôlé. Rend (paires imposées, candidats, détail de chaque croisement en plan : [a, b, d_a, d_b, écart estimé,
    angle], hauteurs bornées)."""
    import math

    lignes = {}
    for f in sorted(releve.glob("*.json")):
        try:
            lg = json.loads(f.read_text(encoding="utf-8"))
        except ValueError:
            continue
        if isinstance(lg, dict) and all(k in lg for k in ("cle", "aval", "amont", "profil", "altitude_aval")) \
                and lg.get("famille") not in ("tapis", "funiculaire", "fil_neige") and len(lg["profil"]) >= 2:
            lignes[lg["cle"]] = lg
    manuels = manuels if isinstance(manuels, dict) else {}
    for sorte in ("imposer", "interdire"):
        for c in manuels.get(sorte, []):
            if not (isinstance(c, list) and len(c) == 2 and c[0] != c[1] and all(x in lignes for x in c)):
                raise SystemExit(f"croisements.{sorte} : {c!r} n'est pas [clé, clé] de deux lignes à câble du relevé")
    # (« notes » : texte libre, la source ou l'estimation de chaque entrée)
    if set(manuels) - {"imposer", "interdire", "pylones", "notes"}:
        raise SystemExit(f"croisements : « {sorted(set(manuels) - {'imposer', 'interdire', 'pylones', 'notes'})} » ni "
                         "imposer, ni interdire, ni pylones, ni notes")
    hauteurs = []
    for h in manuels.get("pylones", []):
        if not (isinstance(h, list) and len(h) == 4 and h[0] in lignes and isinstance(h[1], int)
                and 0 <= h[1] < len(lignes[h[0]].get("pylones", []))
                and all(isinstance(v, (int, float)) and not isinstance(v, bool) for v in h[2:])
                and 0.0 <= h[2] < h[3] <= 120.0):
            raise SystemExit(f"croisements.pylones : {h!r} n'est pas [clé, rang d'un pylône du relevé, h_min, h_max]")
        hauteurs.append([h[0], h[1], float(h[2]), float(h[3])])
    interdits = {frozenset(c) for c in manuels.get("interdire", [])}
    imposes = {frozenset(c): list(c) for c in manuels.get("imposer", [])}
    if interdits & set(imposes):
        raise SystemExit("croisements : une paire à la fois imposée et interdite")
    if not lignes:
        return [], [], [], hauteurs
    # hauteurs connues des pylônes (registre, compléments) : {clé: {rang: m}}
    connues: dict = {}
    for f in sorted(releve.glob("geometrie_*.json")):
        try:
            g = json.loads(f.read_text(encoding="utf-8"))
        except ValueError:
            continue
        for cle, pys in (g.items() if isinstance(g, dict) else ()):
            for q in pys if isinstance(pys, list) else ():
                if isinstance(q, dict) and isinstance(q.get("k"), int) and isinstance(q.get("h"), (int, float)):
                    connues.setdefault(cle, {})[q["k"]] = float(q["h"])
    lat0 = sum(lg["aval"][0] for lg in lignes.values()) / len(lignes)
    lon0 = sum(lg["aval"][1] for lg in lignes.values()) / len(lignes)
    m_lon = M_PAR_DEGRE_LAT * math.cos(math.radians(lat0))

    def plan(p):
        return (p[1] - lon0) * m_lon, (p[0] - lat0) * M_PAR_DEGRE_LAT

    paires, candidats, detail = [], [], []
    cles = sorted(lignes)
    for i, a in enumerate(cles):
        for b in cles[i + 1:]:
            A, B = lignes[a], lignes[b]
            (p1, p2), (q1, q2) = map(plan, (A["aval"], A["amont"])), map(plan, (B["aval"], B["amont"]))
            u1, u2 = (p2[0] - p1[0], p2[1] - p1[1]), (q2[0] - q1[0], q2[1] - q1[1])
            la, lb = math.hypot(*u1), math.hypot(*u2)
            den = u1[0] * u2[1] - u1[1] * u2[0]
            if la < 1.0 or lb < 1.0 or abs(den) < 1e-6 * la * lb:
                continue
            w = (q1[0] - p1[0], q1[1] - p1[1])
            ta, tb = (w[0] * u2[1] - w[1] * u2[0]) / den, (w[0] * u1[1] - w[1] * u1[0]) / den
            # (distances le long du profil de chaque ligne, sa longueur horizontale)
            da, db = ta * float(A["profil"][-1][0]), tb * float(B["profil"][-1][0])
            if not (20.0 <= da <= float(A["profil"][-1][0]) - 20.0 and 20.0 <= db <= float(B["profil"][-1][0]) - 20.0):
                continue
            ya, yb = cable_naturel(A, da, connues.get(a)), cable_naturel(B, db, connues.get(b))
            angle = math.degrees(math.acos(min(1.0, abs(u1[0] * u2[0] + u1[1] * u2[1]) / (la * lb))))
            # (téléphérique, 3S, funitel : au-dessus de tout, à leurs 20 à 100 m de portée)
            ra, rb = RANG_CROISEMENT.get(A.get("famille"), 9), RANG_CROISEMENT.get(B.get("famille"), 9)
            dessus, dessous = (a, b) if (ra, ya) >= (rb, yb) else (b, a)
            ecart = (ya - yb) if dessus == a else (yb - ya)
            detail.append([dessus, dessous, round(da if dessus == a else db, 1), round(db if dessus == a else da, 1),
                           round(ecart, 1), round(angle)])
            cle = frozenset((a, b))
            if cle in imposes:
                paires.append(imposes.pop(cle))
            elif cle not in interdits and max(ra, rb) in (1, 2, 3):
                candidats.append([dessus, dessous])
    # (imposé sans croisement en plan entre les gares : le moteur le dirait « pas de croisement en ligne » et l'ignorerait)
    if imposes:
        raise SystemExit(f"croisements.imposer : ces lignes ne se croisent pas entre leurs gares : {list(imposes.values())}")
    return paires, candidats, detail, hauteurs


GARDE_CABLE = 20.0      # m sous le câble porteur, au plus près du relief (ESTIMÉ)
FLECHE = 0.025          # flèche d'une portée chargée, rapportée à sa longueur (ESTIMÉ, câble porteur tendu)
H_GARE_CABLE = 10.0     # m du sol au câble, en gare (ESTIMÉ)


def estimer_hauteurs(lg: dict, garde: float = None, h_min: float = 8.0, h_gare: float = None, fleche: float = None,
                     rampe_m: float = 250.0) -> list:
    """Hauteur de chaque pylône : la plus faible (au moins h_min m) qui garde le câble, flèche comprise, à `garde` m
    (GARDE_CABLE) au-dessus du relief du profil dans les deux portées voisines."""
    garde = GARDE_CABLE if garde is None else garde
    h_gare = H_GARE_CABLE if h_gare is None else h_gare
    fleche = FLECHE if fleche is None else fleche
    profil = [(float(a), float(b)) for a, b in lg["profil"]]

    def sol(d: float) -> float:
        for (d0, h0), (d1, h1) in zip(profil, profil[1:]):
            if d0 <= d <= d1:
                return h0 + (h1 - h0) * ((d - d0) / (d1 - d0) if d1 > d0 else 0.0)
        return profil[0][1] if d < profil[0][0] else profil[-1][1]

    ds = [profil[0][0]] + [float(q["d"]) for q in lg.get("pylones", [])] + [profil[-1][0]]
    h = [h_gare] + [h_min] * (len(ds) - 2) + [h_gare]
    for _ in range(200):
        bouge = False
        for i in range(len(ds) - 1):
            a, b = ds[i], ds[i + 1]
            ya, yb, longueur = sol(a) + h[i], sol(b) + h[i + 1], b - a
            pire, t_pire = 0.0, 0.5
            for k in range(1, 64):
                t = k / 64.0
                y = ya + (yb - ya) * t - 4.0 * fleche * longueur * t * (1.0 - t)
                x = a + t * longueur
                # (près d'une gare, le câble y descend : la garde croît de 0 à GARDE_CABLE sur les 250 premiers mètres)
                rampe = min(1.0, min(x - ds[0], ds[-1] - x) / rampe_m)
                manque = sol(x) + garde * rampe - y
                if manque > pire:
                    pire, t_pire = manque, t
            if pire > 0.05:
                bouge = True
                # (on relève l'appui le plus proche du point bas, pas une gare)
                gauche = 0 < i and (t_pire < 0.5 or i + 1 == len(ds) - 1)
                j = i if gauche else i + 1
                if j in (0, len(ds) - 1):
                    j = i + 1 if j == 0 else i
                if j in (0, len(ds) - 1):
                    continue
                poids = (1.0 - t_pire) if j == i else t_pire
                h[j] += min(pire / max(poids, 0.2), 30.0)
        if not bouge:
            break
    return [round(min(x, 150.0), 1) for x in h[1:-1]]


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    import haute_montagne
    print(json.dumps({"haute_montagne": haute_montagne.controler(Path(sys.argv[1]))["resultat"]}, ensure_ascii=False))
    import axes_remontees
    axes_remontees.restaurer_releve(Path(sys.argv[1]))      # (les étapes travaillent sur la ligne sans ses virages)
    print(json.dumps(completer(Path(sys.argv[1]), json.loads(Path(sys.argv[2]).read_text(encoding="utf-8")))))
    # vitesses nominales et appareils en service (jamais sous la vitesse du 21/12/2026)
    import vitesses_remontees
    print(json.dumps({"vitesses": vitesses_remontees.regler_releve(Path(sys.argv[1]))}))
    print(json.dumps({"virages": axes_remontees.poser_axes(Path(sys.argv[1]))}))
    # fiches affichées au poste de conduite : toujours celles du relevé complété
    import fiches_info_station
    print(json.dumps({"fiches": fiches_info_station.ecrire(Path(sys.argv[1]))}))


if __name__ == "__main__":
    main()
