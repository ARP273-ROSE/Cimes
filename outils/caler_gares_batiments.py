"""Gares calées sur le bâtiment OpenStreetMap de leur station (retour d'essai du 17/12/2026 : « des gares de départ et
d'arrivée qui se chevauchent alors que sur OSM c'est bien séparé »).

    python outils/caler_gares_batiments.py --requete RELEVE            (demande Overpass à passer au service, une fois)
    python outils/caler_gares_batiments.py LOG RELEVE COMPLEMENT --osm BATIMENTS.json [--ecrire] [--detail]

LOG : sortie de `moteur/cimes/banc_altitude_gares.gd` sur le paquet de la station (nez posé, sens de sortie, quai).
BATIMENTS.json : réponse Overpass de --requete (bâtiments et « aerialway=station » à moins de 70 m d'un bout de ligne,
avec leur géométrie ; le relevé n'en garde que la boîte). Cet outil ne parle pas au réseau.

Le bout d'une ligne sur la carte est presque toujours au bout extérieur du bâtiment (poulie) ; le jeu, lui, pose la gare
du nez vers l'extérieur sur l_gare (24 m pour un débrayable) : sa gare débordait de ~13 m derrière le bâtiment réel,
sur les voisins. Bâtiment d'une gare : le polygone qui contient le bout de ligne (sinon le plus proche à moins de
8 m ; « aerialway=station » d'abord), long de 12 à 150 m pour 80 m² au moins, d'axe à moins de 20° de la ligne s'il est allongé, et
dont l'axe de la ligne passe dans la largeur. Rectangle d'aire minimale : centre, longueur, largeur, angle.

Calage : le nez glisse sur l'axe (gare aval avancée, gare amont reculée : seuls sens du moteur, « gares_decalees ») pour
que le bout extérieur de l'emprise du jeu (l_gare + 2 m) vienne au bout extérieur du bâtiment. L'axe du câble ne bouge
pas ; quai, embarquement et débarquement suivent le nez comme pour tout décalage. Refusé : moins de 3 m de changement,
au-delà de 80 m, relevé au nouveau nez à plus de 3 m du quai, nouveau chevauchement d'une autre gare (emprises de
outils/chevauchement_gares.py) — alors le plus grand décalage sans chevauchement entre l'ancien et le visé, s'il en
reste un utile. Jamais touchées : gares bâties par un édifice (« gare_batie »), paliers communs, gares accrochées,
gares de tronçons (jumelages), décalages posés d'après photo aérienne, LiDAR ou SWISSIMAGE, aval déplacé en travers,
jonctions du Mont-Blanc (Helbronner, Plan de l'Aiguille, Aiguille du Midi, Skyway, Panoramic), téléskis, tapis et
funiculaires, gares à moins de 60 m d'un édifice du complément. Le jeu ne sait ni tourner une gare hors de l'axe du câble ni changer sa longueur ligne par ligne : angle et
taille du bâtiment sont mesurés, pas appliqués. Valeurs ESTIMÉES, notées dans « sources ».

Sortie : une ligne par gare calée, puis « MESURE » (gares, bâtiment trouvé, écarts médians de position et d'angle,
chevauchements entre gares de lignes différentes, gares du jeu qui empiètent sur le bâtiment d'une autre ligne), avant
et après calage.
"""
import argparse, json, math, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from resoudre_chevauchements import coins, lire_gares, protegees, remplacer, separees, sol  # noqa: E402

M_DEG = 111320.0
RAYON, DIST_MAX, LONG_MAX, ANGLE_MAX = 70.0, 8.0, 150.0, 20.0
LONG_MIN, AIRE_MIN = 12.0, 80.0          # (en deçà : cabane, guichet, local de vigie — pas la gare)
CHANGE_MIN, PLAFOND, ECART_QUAI, PAS, PRES_EDIFICE = 3.0, 80.0, 3.0, 0.5, 60.0
JONCTIONS = re.compile(r"helbronner|plan_de_l_aiguille|aiguille_du_midi|skyway|panoramic")


def lignes_du_releve(R):
    out = {}
    for f in sorted(os.listdir(R)):
        if f.endswith(".json") and "_" in f:
            try:
                d = json.load(open(os.path.join(R, f), encoding="utf-8"))
            except ValueError:
                continue
            if isinstance(d, dict) and "profil" in d:
                out[f[:-5]] = d
    return out


def requete(R):
    pts = [L.get(b + "_releve") or L.get(b) for L in lignes_du_releve(R).values() for b in ("aval", "amont")]
    corps = "".join("way(around:%g,%.7f,%.7f)[building];way(around:%g,%.7f,%.7f)[aerialway=station];"
                    "relation(around:%g,%.7f,%.7f)[building];" % (RAYON, p[0], p[1], RAYON, p[0], p[1], RAYON, p[0], p[1])
                    for p in pts if p)
    return "[out:json][timeout:180];(" + corps + ");out body geom;"


def repere(R):
    o = json.load(open(os.path.join(R, "station.json"), encoding="utf-8"))["origine"]
    ml = M_DEG * math.cos(math.radians(o["lat"]))
    return lambda lat, lon: ((lon - o["lon"]) * ml, -(lat - o["lat"]) * M_DEG)


def enveloppe(P):
    P = sorted(set(P))
    if len(P) < 3:
        return P
    def cr(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    bas, haut = [], []
    for p in P:
        while len(bas) >= 2 and cr(bas[-2], bas[-1], p) <= 0:
            bas.pop()
        bas.append(p)
    for p in reversed(P):
        while len(haut) >= 2 and cr(haut[-2], haut[-1], p) <= 0:
            haut.pop()
        haut.append(p)
    return bas[:-1] + haut[:-1]


def rectangle(H):
    """Rectangle d'aire minimale de l'enveloppe H : centre, axe long (unitaire), longueur, largeur."""
    best = None
    for i in range(len(H)):
        ex, ez = H[(i + 1) % len(H)][0] - H[i][0], H[(i + 1) % len(H)][1] - H[i][1]
        n = math.hypot(ex, ez)
        if n < 1e-6:
            continue
        ux, uz = ex / n, ez / n
        a = [p[0] * ux + p[1] * uz for p in H]
        b = [-p[0] * uz + p[1] * ux for p in H]
        aire = (max(a) - min(a)) * (max(b) - min(b))
        if best is None or aire < best[0]:
            ca, cb = (max(a) + min(a)) / 2, (max(b) + min(b)) / 2
            best = (aire, (ca * ux - cb * uz, ca * uz + cb * ux), (ux, uz), max(a) - min(a), max(b) - min(b))
    _, c, u, l1, l2 = best
    if l2 > l1:
        u, l1, l2 = (-u[1], u[0]), l2, l1
    return c, u, l1, l2


def dedans(p, poly):
    x, z = p
    r = False
    for i in range(len(poly)):
        a, b = poly[i], poly[i - 1]
        if (a[1] > z) != (b[1] > z) and x < (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]) + a[0]:
            r = not r
    return r


def distance(p, poly):
    if dedans(p, poly):
        return 0.0
    d = 1e9
    for i in range(len(poly)):
        a, b = poly[i], poly[i - 1]
        ex, ez = b[0] - a[0], b[1] - a[1]
        t = max(0.0, min(1.0, ((p[0] - a[0]) * ex + (p[1] - a[1]) * ez) / (ex * ex + ez * ez or 1e-9)))
        d = min(d, math.hypot(p[0] - a[0] - t * ex, p[1] - a[1] - t * ez))
    return d


def batiments(osm, loc):
    B = []
    for e in osm.get("elements", []):
        if e.get("type") == "relation":
            pts = [(q["lat"], q["lon"]) for m in e.get("members", []) if m.get("role") == "outer" for q in m.get("geometry", [])]
        else:
            pts = [(q["lat"], q["lon"]) for q in e.get("geometry") or []]
        if len(pts) < 3:
            continue
        poly = [loc(a, b) for a, b in pts]
        H = enveloppe(poly)
        if len(H) < 3:
            continue
        t = e.get("tags", {})
        c, u, l1, l2 = rectangle(H)
        B.append({"id": e["type"][0] + str(e["id"]), "poly": poly, "env": H, "c": c, "u": u, "L": l1, "W": l2,
                  "station": t.get("aerialway") == "station"})
    return B


def apparier(g, p, B):
    """Bâtiment de la gare g (bout de ligne de la carte p) : (bâtiment, distance, angle) ou None."""
    cands = []
    for b in B:
        if not LONG_MIN <= b["L"] <= LONG_MAX or b["L"] * b["W"] < AIRE_MIN:
            continue
        d = distance(p, b["poly"])
        if d > DIST_MAX:
            continue
        ang = math.degrees(math.acos(min(1.0, abs(b["u"][0] * g["sx"] + b["u"][1] * g["sz"]))))
        travers = [-(q[0] - g["x"]) * g["sz"] + (q[1] - g["z"]) * g["sx"] for q in b["env"]]
        oblique = ang > ANGLE_MAX and b["L"] > 1.3 * b["W"]
        cands.append((oblique, d > 0.0, not b["station"], not (min(travers) < 0.0 < max(travers)), d, b["L"] * b["W"], ang, b))
    if not cands:
        return None
    cands.sort(key=lambda c: c[:6])
    return cands[0][7], cands[0][4], cands[0][6], cands[0][0] or cands[0][3]


def le_long(g, b):
    """Bâtiment sur l'axe de la gare, depuis le nez posé (positif : vers l'extérieur de la ligne)."""
    s = [(q[0] - g["x"]) * g["sx"] + (q[1] - g["z"]) * g["sz"] for q in b["env"]]
    return min(s), max(s)


def emprise_sat(a, b):
    """Polygones convexes disjoints ? (axes séparateurs des deux)."""
    for P in (a, b):
        for i in range(len(P)):
            ex, ez = P[(i + 1) % len(P)][0] - P[i][0], P[(i + 1) % len(P)][1] - P[i][1]
            nx, nz = -ez, ex
            pa = [q[0] * nx + q[1] * nz for q in a]
            pb = [q[0] * nx + q[1] * nz for q in b]
            if max(pa) <= min(pb) or max(pb) <= min(pa):
                return True
    return False


def mesurer(G, app, jum, titre):
    def med(v):
        v = sorted(v)
        return v[len(v) // 2] if v else float("nan")
    tr = [(g, app[i]) for i, g in enumerate(G) if app[i]]
    ecarts, longs, angles = [], [], []
    for g, (b, _, ang, _) in tr:
        cx, cz = g["x"] + g["sx"] * (g["lg"] / 2 - g["d"]), g["z"] + g["sz"] * (g["lg"] / 2 - g["d"])
        ecarts.append(math.hypot(b["c"][0] - cx, b["c"][1] - cz))
        s0, s1 = le_long(g, b)
        longs.append(abs((g["lg"] + 2 - g["d"]) - s1))
        angles.append(ang)
    paires = [(A, Bg) for i, A in enumerate(G) for Bg in G[i + 1:]
              if A["cle"] != Bg["cle"] and (A["cle"], Bg["cle"]) not in jum and not separees(coins(A), coins(Bg))]
    propres = {(g["cle"], id(b)) for g, (b, *_r) in tr}
    pris = {id(b): b for g, (b, *_r) in tr}
    empiete = 0
    for g in G:
        cg = coins(g)
        if any((g["cle"], k) not in propres and not emprise_sat(cg, b["env"]) for k, b in pris.items()
               if not any((h["cle"], g["cle"]) in jum and (h["cle"], k) in propres for h in G)):
            empiete += 1
    print(f"MESURE {titre} gares={len(G)} batiment={len(tr)} (aerialway=station {sum(b['station'] for _, (b, *_r) in tr)}) "
          f"ecart_centre_med={med(ecarts):.1f} m ecart_bout_med={med(longs):.1f} m angle_med={med(angles):.1f}° "
          f"angle>{ANGLE_MAX:.0f}={sum(a > ANGLE_MAX for a in angles)} chevauchements={len(paires)} empietent={empiete}")
    return paires


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("log", nargs="?"); ap.add_argument("releve", nargs="?"); ap.add_argument("complement", nargs="?")
    ap.add_argument("--requete"); ap.add_argument("--osm"); ap.add_argument("--ecrire", action="store_true")
    ap.add_argument("--detail", action="store_true")
    a = ap.parse_args()
    if a.requete:
        print(requete(a.requete))
        return
    R = a.releve
    C = json.load(open(a.complement, encoding="utf-8")) if a.complement and os.path.isfile(a.complement) else {}
    lignes = lignes_du_releve(R)
    loc = repere(R)
    B = batiments(json.load(open(a.osm, encoding="utf-8")), loc)
    G = lire_gares(a.log, R)
    gares = {}
    try:
        gares = json.load(open(os.path.join(R, "moteur", "gares.json"), encoding="utf-8"))
    except (OSError, ValueError):
        pass
    jum, tronc = set(), set()
    for sorte in ("jumelages", "arrets", "angles"):
        for j in gares.get(sorte, []):
            jum |= {(j[0], j[1]), (j[1], j[0])}
            tronc |= {(j[0], "amont"), (j[1], "aval")}
    dec0 = C.get("gares_decalees", {})
    for g in G:   # décalage déjà posé (le banc donne la distance au point de la carte)
        g["decal"] = float(dec0.get("avances_aval" if g["bout"] == "aval" else "reculs_amont", {}).get(g["cle"], 0.0))
    app = []
    for g in G:
        L = lignes.get(g["cle"], {})
        pt = L.get(g["bout"] + "_releve") or L.get(g["bout"])
        r = apparier(g, loc(*pt), B) if pt else None
        app.append(r if r and not r[3] else None)
    avant = mesurer(G, app, jum, "avant")
    garde = set(protegees(C, lignes)) | tronc
    for cle, c in (C.get("cables") or {}).items():
        b = c.get("gare_batie") if isinstance(c, dict) else None
        garde |= {(cle, x) for x in ("aval", "amont") if b in (x, "les_deux")}
    for p in C.get("paliers", []):
        if isinstance(p, list) and p:
            garde |= {(q[0], "aval" if q[1] else "amont") for q in p[0]}
    garde |= {tuple(q) for q in C.get("gares_accrochees", [])}
    garde |= {(k, "aval") for k, L in lignes.items() if L.get("decalage_aval_droite")}
    # (gare dessinée près d'un édifice du complément, posé en un point fixe : Super-Morzine, Gros Rognon…)
    garde |= {(g["cle"], g["bout"]) for g in G for e in C.get("edifices", []) if isinstance(e, dict)
              and math.hypot(float(e.get("x", 1e9)) - g["x"], float(e.get("z", 1e9)) - g["z"]) < PRES_EDIFICE}
    deja = {(id(A), id(Bg)) for A, Bg in avant} | {(id(Bg), id(A)) for A, Bg in avant}

    def heurte(g, d):
        return [h for h in G if h is not g and h["cle"] != g["cle"] and (g["cle"], h["cle"]) not in jum
                and (id(g), id(h)) not in deja and not separees(coins(g, d), coins(h))]

    notes, n_cale, n_refus = [], 0, 0
    dec = json.loads(json.dumps(dec0))
    ordre = sorted(range(len(G)), key=lambda i: -(app[i][0]["L"] if app[i] else 0))
    for i in ordre:
        g = G[i]
        if not app[i]:
            continue
        cle, bout = g["cle"], g["bout"]
        if (cle, bout) in garde or JONCTIONS.search(cle) or cle.startswith(("tk", "tapis", "funi")) or cle not in lignes:
            continue
        b = app[i][0]
        s0, s1 = le_long(g, b)
        voulu = round(g["decal"] + (g["lg"] + 2.0) - s1)      # bout extérieur de l'emprise du jeu au bout du bâtiment
        if abs(voulu - g["decal"]) < CHANGE_MIN:
            continue
        motif = ""
        if voulu <= 0.0 or voulu > PLAFOND:
            motif = f"visé {voulu:.0f} m hors de 0 à {PLAFOND:.0f} m"
        fait = None
        if not motif:
            # (du visé vers l'ancien : le plus grand décalage qui garde le quai et ne chevauche aucune voisine)
            pas = PAS if voulu > g["decal"] else -PAS
            t = voulu

            def mauvais(t):
                z = sol(lignes[cle], bout, t)
                return z is None or abs(z - g["quai"]) > ECART_QUAI or heurte(g, t - g["decal"])
            while (t - g["decal"]) * pas > 0 and mauvais(t):
                t -= pas
            if abs(t - g["decal"]) >= CHANGE_MIN and not mauvais(t):
                fait = math.floor(t) if pas > 0 else math.ceil(t)
                if mauvais(fait) or abs(fait - g["decal"]) < CHANGE_MIN:
                    fait = None
            if fait is None:
                h = heurte(g, voulu - g["decal"])
                z = sol(lignes[cle], bout, voulu)
                motif = f"chevaucherait {h[0]['cle']}" if h else \
                    f"relevé au nez {z if z is None else round(z, 1)} m, quai {g['quai']:.1f} m"
        if fait is None:
            n_refus += 1
            if a.detail:
                print(f"GARDÉE  {cle}/{bout} décal {g['decal']:.0f} m (bâtiment {b['id']} {b['L']:.0f}×{b['W']:.0f} m) : {motif}")
            continue
        z = sol(lignes[cle], bout, fait)
        g["d"] = fait - g["decal"]
        sorte = "avances_aval" if bout == "aval" else "reculs_amont"
        dec.setdefault(sorte, {})[cle] = float(fait)
        n_cale += 1
        verbe = "avancé" if bout == "aval" else "reculé"
        print(f"CALÉE   {cle}/{bout} {verbe} de {g['decal']:.0f} à {fait} m (bâtiment {b['id']} {b['L']:.0f}×{b['W']:.0f} m, "
              f"angle {app[i][2]:.0f}°, relevé au nez à {abs(z - g['quai']):.1f} m du quai)"
              + ("" if fait == voulu else f" ; visé {voulu} m, borné par le quai ou une voisine"))
        notes.append(f"{lignes[cle].get('nom', cle)} ({bout}) {fait} m (bâtiment OSM {b['id']})")
    for sorte in list(dec):
        dec[sorte] = {k: v for k, v in dec[sorte].items() if v > 0.0}
    mesurer(G, app, jum, "apres")
    print(f"BILAN calees={n_cale} gardees={n_refus}")
    if a.ecrire and a.complement and notes:
        src = C.get("sources", "")
        ajout = ("Gares calées sur le bâtiment OpenStreetMap de leur station (outils/caler_gares_batiments.py, 17/12/2026 : "
                 "bout extérieur de la gare au bout extérieur du bâtiment, sur l'axe du câble ; ESTIMÉ) : " + " ; ".join(notes) + ".")
        src = [s for s in src if not str(s).startswith("Gares calées sur le bâtiment")] if isinstance(src, list) else \
            re.sub(r" ?Gares calées sur le bâtiment OpenStreetMap.*?\)\.(?= |$)", "", str(src))
        C["sources"] = src + [ajout] if isinstance(src, list) else (src.rstrip() + " " + ajout).strip()
        C["gares_decalees"] = dec
        texte = open(a.complement, encoding="utf-8").read()
        for cle in ("gares_decalees", "sources"):
            texte = remplacer(texte, cle, C[cle])
        json.loads(texte)
        with open(a.complement, "w", encoding="utf-8") as f:
            f.write(texte)


if __name__ == "__main__":
    main()
