"""Gares qui se chevauchent : appareil à plusieurs tronçons, ou gares à séparer (retour d'essai du 16/12/2026 : Youla et
Arp à Courmayeur, sommet du téléphérique de Champéry et télésiège de Planachaux).

    python outils/resoudre_chevauchements.py LOG RELEVE [COMPLEMENT] [--fiches FICHES] [--osm OSM.json …] [--ecrire]

LOG : sortie de `moteur/cimes/banc_altitude_gares.gd` sur le paquet de la station (nez posé, sens de sortie, quai).
Emprises et paires : celles de `outils/chevauchement_gares.py` (mêmes règles, jumelages de RELEVE/moteur/gares.json
exclus). Pour chaque paire qui se chevauche :

1. Plusieurs tronçons d'un même appareil ? Bout haut de l'un et bout bas de l'autre au même nœud OpenStreetMap ou à
   moins de 15 m, axes à moins de 35°, même famille, même constructeur, même année (fiches posées dans le relevé).
   Renforcent : nom à suffixe 1/2 ou I/II, fiche d'une ligne unique de longueur égale à la somme des deux. Preuves
   concordantes → tronçon continu proposé (« troncons » du complément) ; géométrie concordante mais constructeur ou
   année inconnus → AMBIGU, rien n'est changé ; constructeur ou année différents → deux appareils.
2. Sinon, séparation : le nez d'une des deux gares glisse vers l'intérieur de sa ligne (gare aval avancée, gare amont
   reculée : seuls sens du moteur), du plus petit décalage qui sépare les emprises, plus 2 m. Gare déplacée : la plus
   petite emprise d'abord ; jamais une gare dont le décalage a été posé d'après photo aérienne, LiDAR ou SWISSIMAGE
   (cité dans les « sources » du complément). Refusé si le relevé au nouveau nez s'écarte de plus de 3 m du quai, si le
   total dépasse 80 m ou si la gare déplacée en chevauche une autre.

--ecrire : écrit les décalages (« gares_decalees ») et les tronçons dans COMPLEMENT, avec une note ESTIMÉ dans
« sources ». Sans --ecrire : rapport seul. Code de sortie 0 ; la dernière ligne résume (paires, tronçons, séparations,
ambigus, non résolus).
"""
import argparse, json, math, os, re, unicodedata

MARGE, PAS, PLAFOND, ECART_QUAI = 2.0, 0.5, 80.0, 3.0


def lire_gares(log, R):
    G = []
    for l in open(log, encoding="utf-8", errors="replace"):
        if not l.startswith("GARE ") or " nez " not in l:
            continue
        t = l.split()
        cle, bout, quai = t[1], t[2], float(t[3])
        decal = float(t[9]) if len(t) > 9 and re.fullmatch(r"-?[\d.]+", t[9]) else 0.0
        i = t.index("nez")
        x, z, sx, sz = float(t[i + 1]), float(t[i + 2]), float(t[i + 4]), float(t[i + 5])
        f = os.path.join(R, cle + ".json")
        L = json.load(open(f)) if os.path.isfile(f) else {}
        voie = float(L.get("voie", 6.0))
        lg = 8.0 if cle.startswith("tsf") else 5.0 if cle.startswith("tk") else 24.0
        demi = voie / 2 + 1.5
        if (L.get("famille") == "telepherique" or (not L and cle.startswith("tph"))) and float(L.get("places") or 99) > 6:
            # gare générique du téléphérique (telepherique.gd, _gare_tph) : quai de 16 m, bâtiment de 18 m derrière à
            # l'aval (2 m de plus de chaque côté), dalle de 8 m derrière à l'amont ; plus grande que celle des lignes
            lg, demi = (34.0, voie / 2 + 5.0) if bout == "aval" else (26.0, voie / 2 + 3.5)
        G.append({"cle": cle, "bout": bout, "quai": quai, "decal": decal, "x": x, "z": z, "sx": sx, "sz": sz,
                  "voie": voie, "lg": lg, "demi": demi, "d": 0.0})
    return G


def coins(g, d=None):
    d = g["d"] if d is None else d
    x, z = g["x"] - g["sx"] * d, g["z"] - g["sz"] * d
    demi = g["demi"]
    return [(x + g["sx"] * t0 - g["sz"] * w, z + g["sz"] * t0 + g["sx"] * w)
            for t0, w in ((-2, -demi), (-2, demi), (g["lg"] + 2, demi), (g["lg"] + 2, -demi))]


def separees(a, b):
    for P in (a, b):
        for i in range(4):
            ex, ez = P[(i + 1) % 4][0] - P[i][0], P[(i + 1) % 4][1] - P[i][1]
            nx, nz = -ez, ex
            pa = [p[0] * nx + p[1] * nz for p in a]
            pb = [p[0] * nx + p[1] * nz for p in b]
            if max(pa) <= min(pb) or max(pb) <= min(pa):
                return True
    return False


def metres(p, q):
    k = 111320.0
    return ((q[1] - p[1]) * k * math.cos(math.radians((p[0] + q[0]) / 2)), (q[0] - p[0]) * k)


def sans_accent(s):
    return "".join(c for c in unicodedata.normalize("NFD", s.lower()) if unicodedata.category(c) != "Mn")


def base_nom(nom):
    return re.sub(r"[\s_-]*(\b(i{1,3}|iv)\b|\d)$", "", sans_accent(nom).replace("_", " ").strip()).strip()


def suffixe(nom):
    m = re.search(r"(\b(i{1,3}|iv)\b|\b\d)$", sans_accent(nom).strip())
    return m.group(1) if m else None


def longueur_pente(L):
    p = L.get("profil") or []
    return sum(math.hypot(p[i + 1][0] - p[i][0], p[i + 1][1] - p[i][1]) for i in range(len(p) - 1))


def sol(L, bout, d):
    """Altitude du relevé à d m du bout, vers l'intérieur de la ligne (profil horizontal → altitude)."""
    p = L.get("profil") or []
    if len(p) < 2:
        return None
    x = d if bout == "aval" else p[-1][0] - d
    x = min(max(x, 0.0), p[-1][0])
    for i in range(len(p) - 1):
        if p[i][0] <= x <= p[i + 1][0]:
            u = (x - p[i][0]) / max(p[i + 1][0] - p[i][0], 1e-6)
            return L.get("altitude_aval", 0.0) + p[i][1] + u * (p[i + 1][1] - p[i][1])
    return None


def variantes(nom, cle):
    """Façons dont les « sources » nomment une ligne : nom du relevé, sans le sigle du genre, nom tiré de la clé."""
    n = re.sub(r"[’'\-]", " ", sans_accent(nom))
    v = {n.strip(), re.sub(r"^(tph|tsd|tsf|tcd|tc|tk|3s|telepherique|telecabine|telesiege|teleski)\s+", "", n).strip(),
         re.sub(r"^[a-z0-9]+_", "", cle).replace("_", " ")}
    return {x for x in v if len(x) >= 4}


def protegees(C, lignes):
    """(clé, bout) dont le décalage déjà posé est à garder : tous ceux posés à la main, sauf ceux que les « sources »
    disent sans photo aérienne (ou posés par cet outil). Prudence voulue : un décalage d'après photo aérienne, LiDAR ou
    SWISSIMAGE n'est jamais retouché, et les « sources » ne nomment pas toujours la ligne comme le relevé."""
    src = C.get("sources", "")
    src = " ".join(src) if isinstance(src, list) else str(src)
    phrases = [re.sub(r"[’'\-]", " ", sans_accent(p)) for p in re.split(r"(?<=[.;])\s+", src)]
    libres = [p for p in phrases if "sans photo" in p or "resoudre_chevauchements" in p]
    out = set()
    for sorte, bout in (("avances_aval", "aval"), ("reculs_amont", "amont")):
        for cle in C.get("gares_decalees", {}).get(sorte, {}):
            noms = variantes(lignes.get(cle, {}).get("nom", ""), cle)
            if not any(n in p for p in libres for n in noms):
                out.add((cle, bout))
    return out


def multi_troncons(bas, haut, osm, fiches):
    """('continu' | 'ambigu' | None, preuves) pour bas/amont × haut/aval."""
    pa, pb = bas.get("amont"), haut.get("aval")
    if not (pa and pb):
        return None, "coordonnées absentes"
    dx, dz = metres(pa, pb)
    dist = math.hypot(dx, dz)
    wa = re.search(r"voie (\d+)", bas.get("source", ""))
    wb = re.search(r"voie (\d+)", haut.get("source", ""))
    meme_noeud = bool(wa and wb and osm.get(int(wa.group(1))) and osm.get(int(wb.group(1)))
                      and osm[int(wa.group(1))][-1] == osm[int(wb.group(1))][0])
    if not (meme_noeud or dist < 15.0):
        return None, f"bouts à {dist:.0f} m"
    ua, ub = metres(bas["aval"], bas["amont"]), metres(haut["aval"], haut["amont"])
    ang = math.degrees(abs(math.atan2(ua[0] * ub[1] - ua[1] * ub[0], ua[0] * ub[0] + ua[1] * ub[1])))
    preuves = [("même nœud OSM" if meme_noeud else f"bouts à {dist:.0f} m"), f"axes à {ang:.0f}°"]
    if ang >= 35.0:
        return None, ", ".join(preuves)
    if bas.get("famille") != haut.get("famille"):
        return None, ", ".join(preuves + ["familles différentes"])
    ca, cb = (bas.get("constructeur") or "").strip(), (haut.get("constructeur") or "").strip()
    na, nb = bas.get("annee"), haut.get("annee")
    if (ca and cb and sans_accent(ca) != sans_accent(cb)) or (na and nb and int(na) != int(nb)):
        return None, ", ".join(preuves + [f"constructeur/année {ca or '?'} {na or '?'} ≠ {cb or '?'} {nb or '?'}"])
    sa, sb = suffixe(bas.get("nom", "")), suffixe(haut.get("nom", ""))
    if sa and sb and base_nom(bas["nom"]) == base_nom(haut["nom"]):
        preuves.append(f"noms {bas['nom']} / {haut['nom']}")
    somme = longueur_pente(bas) + longueur_pente(haut)
    for f in fiches:
        if base_nom(str(f.get("nom_court", ""))) == base_nom(bas.get("nom", "")) and f.get("longueur") \
                and abs(float(f["longueur"]) - somme) < 0.05 * somme:
            preuves.append(f"fiche d'une ligne de {f['longueur']:.0f} m (somme {somme:.0f} m)")
            break
    if not (ca and cb and na and nb):
        return "ambigu", ", ".join(preuves + ["constructeur ou année inconnus"])
    preuves.append(f"{ca} {int(na)}")
    return "continu", ", ".join(preuves)


def remplacer(texte, cle, valeur):
    """Remplace la valeur de premier niveau de « cle » dans le texte du complément, sans toucher au reste (le format
    des compléments varie d'une station à l'autre) ; clé absente : ajoutée à la fin de l'objet."""
    dec = json.JSONDecoder()
    brut = json.loads(texte)
    for m in re.finditer(re.escape(json.dumps(cle)) + r"\s*:\s*", texte):
        try:
            v, fin = dec.raw_decode(texte, m.end())
        except ValueError:
            continue
        if cle in brut and v == brut[cle]:
            if v == valeur:
                return texte
            vieux = texte[m.end():fin]
            neuf = json.dumps(valeur, ensure_ascii=False)
            if "\n" in vieux:   # même mise en page que l'ancienne valeur (indentation d'un espace par niveau)
                debut = texte.rfind("\n", 0, m.start()) + 1
                marge = texte[debut:m.start()]
                pas = re.search(r"\n([ \t]*)", vieux).group(1)[len(marge):] or " "
                neuf = json.dumps(valeur, ensure_ascii=False, indent=len(pas)).replace("\n", "\n" + marge)
            return texte[:m.end()] + neuf + texte[fin:]
    k = texte.rstrip().rfind("}")
    return texte[:k].rstrip() + ",\n " + json.dumps(cle) + ": " + json.dumps(valeur, ensure_ascii=False) + "\n}\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("log"); ap.add_argument("releve"); ap.add_argument("complement", nargs="?")
    ap.add_argument("--fiches"); ap.add_argument("--osm", nargs="*", default=[]); ap.add_argument("--ecrire", action="store_true")
    a = ap.parse_args()
    R = a.releve
    C = json.load(open(a.complement)) if a.complement and os.path.isfile(a.complement) else {}
    lignes = {}
    for f in os.listdir(R) if os.path.isdir(R) else []:
        if f.endswith(".json") and "_" in f:
            try:
                d = json.load(open(os.path.join(R, f)))
                if isinstance(d, dict) and "profil" in d:
                    lignes[f[:-5]] = d
            except Exception:
                pass
    osm = {}
    for f in a.osm:
        for e in json.load(open(f)).get("elements", []):
            if e.get("type") == "way" and e.get("nodes"):
                osm[e["id"]] = e["nodes"]
    fiches = list(json.load(open(a.fiches)).values()) if a.fiches else []
    jum, batie = set(), set()
    try:
        for j in json.load(open(os.path.join(R, "moteur", "gares.json"))).get("jumelages", []):
            jum |= {(j[0], j[1]), (j[1], j[0])}
    except Exception:
        pass
    paliers = [{(g[0], "aval" if g[1] else "amont") for g in p[0]} for p in C.get("paliers", []) if isinstance(p, list) and p]
    for cle, c in (C.get("cables") or {}).items():   # gare dessinée par un édifice (Helbronner, Aiguille du Midi…)
        b = c.get("gare_batie") if isinstance(c, dict) else None
        batie.update({(cle, x) for x in ("aval", "amont") if b in (x, "les_deux")})
    G = lire_gares(a.log, R)
    for g in G:   # décalage déjà posé : celui du complément (la colonne du banc est la distance au point de la carte)
        g["decal"] = float(C.get("gares_decalees", {}).get("avances_aval" if g["bout"] == "aval" else "reculs_amont", {}).get(g["cle"], 0.0))
    proteg = protegees(C, lignes) | batie
    dec = C.setdefault("gares_decalees", {}) if a.ecrire else json.loads(json.dumps(C.get("gares_decalees", {})))
    troncons = C.setdefault("troncons", []) if a.ecrire else list(C.get("troncons", []))
    n_paires = n_tron = n_sep = 0
    ambigus, non_resolus, manuels, paralleles, notes = [], [], [], [], []

    def chevauche(g, d, sauf):
        return [h for h in G if h is not g and h is not sauf and h["cle"] != g["cle"]
                and (g["cle"], h["cle"]) not in jum and not separees(coins(g, d), coins(h))]

    for i in range(len(G)):
        for j in range(i + 1, len(G)):
            A, B = G[i], G[j]
            if A["cle"] == B["cle"] or (A["cle"], B["cle"]) in jum or separees(coins(A), coins(B)):
                continue
            n_paires += 1
            nom = f"{A['cle']}/{A['bout']} × {B['cle']}/{B['bout']}"
            # 0a. gares d'un même palier commun posé à la main (complément « paliers ») : leur place relative est voulue
            if any({(A["cle"], A["bout"]), (B["cle"], B["bout"])} <= p for p in paliers):
                manuels.append(nom)
                print(f"MANUEL    {nom} : palier commun posé à la main, gardé tel quel")
                continue
            # 0. téléskis (ou appareils de même nom) jumeaux côte à côte (même bout, sens à moins de 20°, nez à moins de 5 m l'un de l'autre sur l'axe) : ainsi
            # sur le terrain ; le moteur ne sait pas écarter deux gares de côté, et les décaler sur l'axe trahirait le départ
            cos = A["sx"] * B["sx"] + A["sz"] * B["sz"]
            lon = (B["x"] - A["x"]) * A["sx"] + (B["z"] - A["z"]) * A["sz"]
            if A["bout"] == B["bout"] and ((A["cle"].startswith("tk") and B["cle"].startswith("tk"))
                                        or base_nom(A["cle"]) == base_nom(B["cle"])) and cos > math.cos(math.radians(20)) \
                    and abs(lon) < 5.0:
                paralleles.append(nom)
                lat = abs((B["x"] - A["x"]) * -A["sz"] + (B["z"] - A["z"]) * A["sx"])
                print(f"PARALLÈLES {nom} : appareils jumeaux, gares côte à côte à {lat:.1f} m — rien changé")
                continue
            # 1. tronçons d'un même appareil ?
            verdict, preuves = None, ""
            if {A["bout"], B["bout"]} == {"aval", "amont"} and A["cle"] in lignes and B["cle"] in lignes:
                bas, haut = (A, B) if A["bout"] == "amont" else (B, A)
                verdict, preuves = multi_troncons(lignes[bas["cle"]], lignes[haut["cle"]], osm, fiches)
                if verdict == "continu":
                    n_tron += 1
                    troncons.append([bas["cle"], haut["cle"]])
                    jum |= {(bas["cle"], haut["cle"]), (haut["cle"], bas["cle"])}
                    print(f"TRONÇONS  {nom} : ligne continue ({preuves})")
                    notes.append(f"{lignes[bas['cle']].get('nom', bas['cle'])} et {lignes[haut['cle']].get('nom', haut['cle'])} : "
                                 f"tronçons d'une même ligne, gare intermédiaire continue ({preuves}) ; ESTIMÉ")
                    continue
                if verdict == "ambigu":
                    ambigus.append(nom)
                    print(f"AMBIGU    {nom} : {preuves} — rien changé")
                    continue
            # 2. séparation
            cand = sorted((g for g in (A, B) if (g["cle"], g["bout"]) not in proteg),
                          key=lambda g: (g["lg"] * g["demi"], g["cle"] not in lignes))
            fait = None
            for g in cand:
                autre = B if g is A else A
                d = g["d"]
                while d < PLAFOND and not separees(coins(g, d), coins(autre)):
                    d += PAS
                total = math.ceil(g["decal"] + d + MARGE)
                if total > PLAFOND:
                    continue
                dpose = total - g["decal"]
                L = lignes.get(g["cle"])
                z = sol(L, g["bout"], total) if L else None
                if z is None or abs(z - g["quai"]) > ECART_QUAI:
                    print(f"  refus {g['cle']}/{g['bout']} à {total} m : relevé {z if z is None else round(z, 1)} m, quai {g['quai']:.1f} m")
                    continue
                if chevauche(g, dpose, autre):
                    print(f"  refus {g['cle']}/{g['bout']} à {total} m : chevaucherait {chevauche(g, dpose, autre)[0]['cle']}")
                    continue
                fait = (g, total, dpose, z)
                break
            if not fait and not cand:
                manuels.append(nom)
                print(f"MANUEL    {nom} : deux décalages posés à la main, gardés tels quels")
                continue
            if not fait:
                non_resolus.append(nom)
                print(f"NON RÉSOLU {nom}" + (f" ({preuves})" if preuves else ""))
                continue
            g, total, dpose, z = fait
            g["d"] = dpose
            n_sep += 1
            sorte = "avances_aval" if g["bout"] == "aval" else "reculs_amont"
            dec.setdefault(sorte, {})[g["cle"]] = float(total)
            verbe = "avancé" if g["bout"] == "aval" else "reculé"
            print(f"SÉPARÉ    {nom} : {g['cle']}/{g['bout']} {verbe} à {total} m (relevé au nez {z:.1f} m, quai {g['quai']:.1f} m)"
                  + (f" ({preuves})" if preuves else ""))
            notes.append(f"{lignes.get(g['cle'], {}).get('nom', g['cle'])} ({g['bout']}) : nez {verbe} à {total} m pour ne plus "
                         f"chevaucher la gare de {lignes.get((B if g is A else A)['cle'], {}).get('nom', (B if g is A else A)['cle'])} "
                         f"(outils/resoudre_chevauchements.py, emprises du jeu + 2 m ; relevé au nez à {abs(z - g['quai']):.1f} m du quai) ; ESTIMÉ")
    if a.ecrire and C and notes:
        src = C.get("sources", "")
        ajout = "Gares qui se chevauchaient (16/12/2026) : " + " ; ".join(notes) + "."
        C["sources"] = src + [ajout] if isinstance(src, list) else (src.rstrip() + " " + ajout).strip()
        texte = open(a.complement, encoding="utf-8").read()
        for cle in ("gares_decalees", "troncons", "sources"):
            if cle != "troncons" or troncons:
                texte = remplacer(texte, cle, C[cle])
        json.loads(texte)
        with open(a.complement, "w", encoding="utf-8") as f:
            f.write(texte)
    print(f"BILAN paires={n_paires} troncons={n_tron} separations={n_sep} ambigus={len(ambigus)} manuels={len(manuels)} paralleles={len(paralleles)} non_resolus={len(non_resolus)}"
          + ("" if not ambigus else " | ambigus : " + " ; ".join(ambigus))
          + ("" if not manuels else " | manuels : " + " ; ".join(manuels))
          + ("" if not non_resolus else " | non résolus : " + " ; ".join(non_resolus)))


if __name__ == "__main__":
    main()
