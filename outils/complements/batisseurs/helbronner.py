"""Gare sommitale de la Skyway Monte Bianco à la Pointe Helbronner (3462-3466 m, frontière franco-italienne).

Publié (sources dans vallee-de-chamonix.json, clé « sources ») : gare en forme de cristal (« shaped like a crystal »),
quatre niveaux sur une petite emprise, terrasses en porte-à-faux, façade inclinée, poutres d'acier laquées blanc autour
de grandes surfaces vitrées, toit courbe portant une terrasse circulaire de 14 m de diamètre (vue à 360°) ; architecte
Studio Progetti Cillara Rossi, ouverture le 30/05/2015.
Mesuré : emprise OpenStreetMap (voie 707019757) tournée dans l'axe des deux lignes (cap 57° : la Skyway arrive du
sud-est, le Panoramic part au nord-ouest) — corps principal de 29 × 28 m et trois avancées de 12,5 × 5 m côté sud-est.
Le relief du jeu est au pas de 25 m : il aplatit la pointe (3423-3436 m sous l'emprise, pour 3462 m au sommet) ; depuis le
01/01/2027 le palier la relève de 30 m (dénivelé du Panoramic : 311 m publiés, 341 m avant).
ESTIMÉS (aucune cote publiée) : hauteur des niveaux (4,5 m), toit plat sous la terrasse (la courbe n'est pas rendue),
bandes vitrées et planchers blancs, hauteur des avancées.
Retours d'essai du 13/12/2026 (« le départ du Panoramic est enfermé dans un bâtiment, les cabines passent à travers un
mur ») : les gares du jeu de la Skyway et du Panoramic étaient l'une dans l'autre, dans un corps de verre plein. Le
départ du Panoramic est avancé de 30 m sur son axe (sa poulie de demi-tour arrive près du bout de la ligne de la
carte, devant la face nord-ouest), les trois premiers niveaux du corps sont une halle vide ouverte au sud-est devant les
voies de la Skyway, et la gare du Panoramic (voie OSM 288359503, accolée au nord-ouest) est une halle de béton clair à
deux baies, d'après des vues prises à bord de la ligne (prises de l'utilisateur, hors dépôt : caisse claire sur socle de
pierre, deux baies hautes et sombres, annexe bardée de bois) ; une porte relie les deux halles derrière le quai de la
Skyway. Publié (pages de l'exploitant et de l'office du tourisme, encyclopédie en ligne) : le Panoramic part de la
Pointe Helbronner, terrasse circulaire, puits d'ascenseur vers le refuge Torino ; aucun plan des niveaux trouvé.
ESTIMÉS : la halle de la Skyway (trois niveaux vides), la place de la porte, toutes les cotes de la halle du Panoramic
(20 × 37 m dans l'axe de la gare Skyway, 8 m de haut, baies de 4,2 × 7 m), l'annexe, l'avancée du milieu resserrée.

Usage : python3 outils/complements/batisseurs/helbronner.py (puis outils/completer_station.py).
"""
import json
import math

from montenvers import COMPLEMENT, MATIERES, Pieces, emprise

O = (5180.0, 7700.7)
CAP = 57.0
SOL = 3464.0                      # la pointe est à 3462 m, la gare publiée à 3466 : le palier rend au relief les 30 m rabotés (raccord 55 m)
H_NIV, N_NIV = 4.5, 4
CORPS = ((-6.5, 2.0), (29.0, 28.0))          # (centre l, w), (longueur, largeur)
AVANCEES = [(-10.5, 5.0), (-0.5, 2.0), (9.7, 5.0)]    # (w du centre, largeur), de l = 8 à 20,5 ; celle du milieu
#                                                       resserrée (5 m sur l'emprise) pour tenir entre les voies du jeu
# Niveaux du jeu (lus au banc, relatifs à SOL) : quai d'arrivée de la Skyway, quai du Panoramic
Y_SKY = -1.07
Y_PANO = -1.07                     # (même niveau : palier commun posé par main())
# Sols des deux halles : 2 cm SOUS le palier (terrain aplani à SOL + Y_SKY, qui porte toujours) et 6 cm sous la dalle
# de quai du jeu (dessus à + 4 cm), et le terrain n'est pas dessiné sous eux (pièces « percement »). Au niveau du palier
# ou de la dalle de quai, deux surfaces dans le même plan clignotaient (banc_sols_gares : 423 m² à 1 mm entre le terrain
# et le sol de la halle du Panoramic, 69 m² à 0,2 mm entre la dalle de quai de la Skyway et le socle relevé de 4 cm).
D_SOL = -0.02
L_NEZ_SKY = 3.5                    # devant le nez de la gare du jeu (l = 3,9), le terrain reste dessiné entre les voies
BAIE_SKY = (-7.6, 8.0)             # face sud-est ouverte devant les deux voies et le quai (w)
H_BAIE_SKY = 12.9                  # … jusque sous le plancher du dernier niveau
PORTE = (0.0, 3.0)                 # porte entre les deux halles (w), face nord-ouest, derrière le quai de la Skyway
# Halle du Panoramic : l du nez de la gare du jeu (départ avancé de AVANCE m sur l'axe de la ligne, réglage
# « gares_decalees »), emprise en w qui contient les deux voies (la ligne part à 9,8° de l'axe de la gare Skyway)
AVANCE = 30.0
PANO = dict(l_nez=-56.1, w=(-3.0, 17.0), h=8.0, baies=[(5.7, 8.7), (9.7, 12.7)], h_baie=7.0)     # (voie de 4 m en gare)
L_AV0, L_AV1 = 8.0, 20.5
# Caisse claire de la gare du Panoramic (G6, « gare trop longue ») : 17 m depuis la façade, plus haute de 1,5 m ;
# derrière, jusqu'au mur de la Skyway, la partie qui abrite le demi-tour des cabines (poulie du jeu à 24 m du nez)
# est une halle basse de pierre, au même gabarit intérieur. Le quai, la porte et le sol ne bougent pas. ESTIMÉ.
L_CAISSE, H_CAISSE_PLUS = 17.0, 1.5
MATIERES_GARE = {
    "acier_blanc": {"c": [0.90, 0.91, 0.92], "rug": 0.45, "metal": 0.3},
    "verre_bleu": {"c": [0.30, 0.42, 0.50], "rug": 0.08, "metal": 0.6},
}


def _monde(l: float, w: float) -> tuple:
    a = math.radians(CAP)
    return (O[0] + l * math.cos(a) - w * math.sin(a), O[1] + l * math.sin(a) + w * math.cos(a))


def boite(p, l0, l1, w0, w1, y0, y1, m, **k):
    """Boîte par ses bornes : l (vers le sud-est) de l0 à l1, w de w0 à w1, y de y0 à y1."""
    p.boite([(l0 + l1) / 2, y0, (w0 + w1) / 2], [l1 - l0, y1 - y0, w1 - w0], m, **k)


def gare() -> dict:
    p = Pieces()
    (cl, cw), (L, W) = CORPS
    h_tot = H_NIV * N_NIV
    l0, l1, w0, w1 = cl - L / 2, cl + L / 2, cw - W / 2, cw + W / 2
    # socle enterré (béton) : la gare est ancrée dans la roche ; son dessus est le sol de la halle, au niveau du quai du jeu
    # (2 cm sous le terrain aplani, qui n'est pas dessiné dans la gare : D_SOL)
    # (sous le quai du jeu, le socle s'arrête 1,6 m plus bas : plein jusqu'au niveau du quai, il comblait les baies où
    # les cabines de la Skyway descendent en arrivant — mesuré au banc de gabarit, caisse 0,6 m sous le quai)
    lq, wq0, wq1 = -7.5, -6.0, 7.0
    boite(p, l0, lq, w0, w1, -14.0, Y_SKY + D_SOL, "beton")
    boite(p, lq, l1, w0, wq0, -14.0, Y_SKY + D_SOL, "beton")
    boite(p, lq, l1, wq1, w1, -14.0, Y_SKY + D_SOL, "beton")
    boite(p, lq, l1, wq0, wq1, -14.0, Y_SKY - 1.6, "beton")
    # halle d'arrivée de la Skyway sur les trois premiers niveaux : vide, ceinte de verre ; la face sud-est est ouverte
    # devant les deux voies et le quai, la face nord-ouest par la porte de la halle du Panoramic
    r = 1.2
    e = 0.3
    haut = 3 * H_NIV               # (câble d'un téléphérique à 7,9 m du quai, chariot au-dessus)
    boite(p, l0 + r, l1 - r, w0 + r, w0 + r + e, Y_SKY, haut, "verre_bleu")
    boite(p, l0 + r, l1 - r, w1 - r - e, w1 - r, Y_SKY, haut, "verre_bleu")
    for wa, wb in ((w0 + r, BAIE_SKY[0]), (BAIE_SKY[1], w1 - r)):
        boite(p, l1 - r - e, l1 - r, wa, wb, Y_SKY, haut, "verre_bleu")
    boite(p, l1 - r - e, l1 - r, BAIE_SKY[0], BAIE_SKY[1], H_BAIE_SKY, haut, "verre_bleu")
    for wa, wb in ((w0 + r, PORTE[0]), (PORTE[1], w1 - r)):
        boite(p, l0 + r, l0 + r + e, wa, wb, Y_SKY, haut, "verre_bleu")
    boite(p, l0 + r, l0 + r + e, PORTE[0], PORTE[1], Y_SKY + 2.6, haut, "verre_bleu")
    for y in (0.0, H_NIV, 2 * H_NIV):
        # (bandeaux blancs des planchers, en ceinture : la halle reste vide au-dessus du quai)
        for wa, wb in ((w0 + r - 0.3, w0 + r + 0.1), (w1 - r - 0.1, w1 - r + 0.3)):
            boite(p, l0 + r - 0.3, l1 - r + 0.3, wa, wb, y, y + 0.5, "acier_blanc", solide=False)
    for k in range(3, N_NIV):
        y = k * H_NIV
        # verre en retrait du plancher (façade inclinée : chaque niveau un peu plus large que celui du dessous)
        r = 1.2 - 0.4 * k
        p.boite([cl, y + 0.5, cw], [L - 2 * r, H_NIV - 0.5, W - 2 * r], "verre_bleu")
        p.boite([cl, y, cw], [L - 2 * r + 0.6, 0.5, W - 2 * r + 0.6], "acier_blanc")
    for k in range(N_NIV):
        y = k * H_NIV
        r = 1.2 - 0.4 * k
        # montants blancs sur les deux grandes faces
        for s in (-1, 1):
            for i in range(7):
                p.boite([cl - L / 2 + r + 0.2 + i * (L - 2 * r - 0.4) / 6, y + 0.5, cw + s * (W / 2 - r)],
                        [0.3, H_NIV - 0.5, 0.3], "acier_blanc")
    # dalle du toit et terrasse circulaire de 14 m
    p.boite([cl, h_tot, cw], [L + 0.4, 0.7, W + 0.4], "acier_blanc")
    p.cyl([cl, h_tot + 0.7, cw], 7.0, 0.4, "platelage")
    p.append(dict(f="garde_corps", c=[cl, h_tot + 1.1, cw], r=7.0, h=1.1, m="galva"))
    # cage d'escalier et d'ascenseurs sous la terrasse (le puits descend au refuge Torino)
    p.boite([cl - 9.0, h_tot + 0.7, cw - 8.0], [4.0, 3.2, 4.0], "acier_blanc")
    # trois avancées vitrées vers le sud-est (deux niveaux), sur poutres blanches ; celle du milieu tient entre les deux
    # voies de la Skyway
    l_c, l_l = (L_AV0 + L_AV1) / 2, L_AV1 - L_AV0
    for w, larg in AVANCEES:
        p.boite([l_c, H_NIV, w], [l_l, 2 * H_NIV - 0.5, larg], "verre_bleu")
        p.boite([l_c, H_NIV - 0.5, w], [l_l + 0.4, 0.5, larg + 0.4], "acier_blanc")
        p.boite([l_c, 3 * H_NIV - 0.5, w], [l_l + 0.4, 0.5, larg + 0.4], "acier_blanc")
        p.boite([l_c, -14.0, w], [l_l, 14.0 + H_NIV - 0.5, larg], "beton")
    halle_panoramic(p, l0 + 1.2)
    # terrain non dessiné sous les sols (il porte toujours) : le corps jusqu'au nez du quai du jeu, les deux côtés des
    # baies devant lui, la halle du Panoramic
    for la, lb, wa, wb in ((l0 + 0.05, L_NEZ_SKY, w0 + 0.05, w1 - 0.05), (L_NEZ_SKY, l1 - 0.05, w0 + 0.05, wq0),
                           (L_NEZ_SKY, l1 - 0.05, wq1, w1 - 0.05),
                           (PANO["l_nez"] - 1.0, l0 + 0.05, PANO["w"][0], PANO["w"][1])):
        p.append(dict(f="percement", c=[round((la + lb) / 2, 2), round(Y_SKY - 0.5, 2), round((wa + wb) / 2, 2)],
                      t=[round(lb - la, 2), 1.0, round(wb - wa, 2)]))
    return dict(cle="gare_skyway_helbronner", nom="Gare Skyway de la Pointe Helbronner", x=O[0], z=O[1], y=SOL,
                cap=CAP, pieces=p, remplace=[emprise((O[0] + 0.545 * 0.5, O[1] + 0.839 * 0.5), CAP, 44.0, 30.0),
                                             emprise(_monde(-38.5, 7.0), CAP, 40.0, 24.0)])


def halle_panoramic(p: Pieces, l_fond: float) -> None:
    """Gare du Panoramic Mont-Blanc, accolée au nord-ouest : caisse de béton clair sur un socle de pierre, deux baies
    hautes vers la ligne (une par voie), annexe bardée de bois sur le côté — d'après des vues de la ligne prises à
    bord (hors dépôt). La halle va du nez de la gare du jeu au mur de la gare de la Skyway ; les cabines y font
    demi-tour (poulie à 24 m du nez)."""
    la, lb = PANO["l_nez"] - 1.0, l_fond
    lc = la + L_CAISSE                   # bout de la caisse claire ; derrière, la partie basse de pierre
    wa, wb = PANO["w"]
    y0, y1 = Y_PANO, Y_PANO + PANO["h"]
    y2 = y1 + H_CAISSE_PLUS              # toit de la caisse claire, plus haut que celui de l'arrière
    boite(p, la - 0.6, lb, wa - 0.6, wb + 0.6, -14.0, y0 - 0.6, "moellons")
    boite(p, la, lb, wa, wb, y0 - 0.6, y0 + D_SOL, "beton")
    for w0, w1 in ((wa - 0.4, wa), (wb, wb + 0.4)):
        boite(p, la, lc, w0, w1, y0, y2, "blanc_gris")
        boite(p, lc, lb, w0, w1, y0, y1, "moellons")
    # façade vers la ligne : deux baies, trumeau entre elles, linteau
    bords = [wa - 0.4] + [v for b in PANO["baies"] for v in b] + [wb + 0.4]
    for k in range(0, len(bords), 2):
        boite(p, la - 0.4, la, bords[k], bords[k + 1], y0, y2, "blanc_gris")
    for b in PANO["baies"]:
        boite(p, la - 0.4, la, b[0], b[1], y0 + PANO["h_baie"], y2, "blanc_gris")
        boite(p, la - 0.46, la - 0.4, b[0] - 0.25, b[1] + 0.25, y0 + PANO["h_baie"], y0 + PANO["h_baie"] + 0.3, "acier_sombre", solide=False)
        # portes noires relevées au-dessus du passage des cabines (photos), fendues à l'aplomb des câbles
        wm = (b[0] + b[1]) / 2
        for w0, w1 in ((b[0], wm - 0.08), (wm + 0.08, b[1])):
            boite(p, la + 0.02, la + 0.10, w0, w1, y0 + 5.35, y0 + PANO["h_baie"], "acier_sombre", solide=False)
        for w in (b[0] - 0.25, b[1]):
            boite(p, la - 0.46, la - 0.4, w, w + 0.25, y0, y0 + PANO["h_baie"], "acier_sombre", solide=False)
    # toits plats : caisse claire (acrotère, garde-corps de la terrasse technique), arrière de pierre plus bas, mur
    # de pignon de la caisse au-dessus de lui
    boite(p, la - 0.6, lc, wa - 0.6, wb + 0.6, y2, y2 + 0.4, "blanc_gris")
    boite(p, lc, lb, wa - 0.6, wb + 0.6, y1, y1 + 0.4, "pierre_sombre")
    boite(p, lc - 0.4, lc, wa - 0.4, wb + 0.4, y1, y2, "blanc_gris")
    for a, b in (((la - 0.5, wa - 0.5), (lc, wa - 0.5)), ((la - 0.5, wb + 0.5), (lc, wb + 0.5)), ((la - 0.5, wa - 0.5), (la - 0.5, wb + 0.5))):
        p.garde_droit(a, b, y2 + 0.4)
    # mur du fond enduit, devant la paroi vitrée de la Skyway (elle s'arrête un mètre avant l'angle), percé de la porte
    hp = 2.6
    boite(p, lb - 0.14, lb - 0.04, wa, PORTE[0], y0, y1, "blanc_gris")
    boite(p, lb - 0.14, lb - 0.04, PORTE[1], wb + 0.4, y0, y1, "blanc_gris")
    boite(p, lb - 0.14, lb - 0.04, PORTE[0], PORTE[1], y0 + hp, y1, "blanc_gris")
    # annexe bardée de bois, en encorbellement sur le côté nord-est
    ax0, ax1 = la + 2.0, la + 9.0
    boite(p, ax0, ax1, wa - 4.4, wa - 0.4, y0 + 0.4, y0 + 4.4, "planches_grises")
    boite(p, ax0 - 0.2, ax1 + 0.2, wa - 4.6, wa - 0.4, y0 + 4.4, y0 + 4.6, "acier_sombre", solide=False)
    for l in (ax0 + 0.5, ax1 - 0.5):
        p.append(dict(f="barre", c=[round(l, 2), round(y0 + 0.4, 2), round(wa - 4.2, 2)], b=[round(l, 2), round(y0 - 3.0, 2), round(wa - 0.5, 2)], r=0.08, m="acier_sombre"))
    # marches entre le sol de la halle de la Skyway et celui du Panoramic (devant la porte)
    n = max(int(round(abs(Y_SKY - Y_PANO) / 0.2)), 0)
    for k in range(n):
        y = Y_PANO + (Y_SKY - Y_PANO) * (k + 1) / (n + 1)
        boite(p, lb - 0.5 * (n - k), lb, PORTE[0] - 0.3, PORTE[1] + 0.3, Y_PANO - 0.3, y, "beton")


SOURCE = (" Pointe Helbronner (retour d'essai du 13/12/2026 : départ du Panoramic enfermé, cabines à travers un mur) :"
          " le départ du Panoramic est avancé de 30 m sur son axe, hors de la gare de la Skyway (les deux gares du jeu étaient"
          " l'une dans l'autre) ; halle de la Skyway vide sur trois niveaux, ouverte devant ses voies ; gare du Panoramic en"
          " halle de béton clair à deux baies d'après des vues prises à bord (hors dépôt), porte entre les deux halles."
          " Publié : départ du Panoramic à la Pointe Helbronner, terrasse, puits d'ascenseur (pages de l'exploitant et de"
          " l'office du tourisme) ; aucun plan des niveaux trouvé — places, cotes et porte ESTIMÉES.")


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    for k in ("beton", "platelage", "galva"):
        if k not in d.get("matieres", {}):
            d.setdefault("matieres", {})[k] = MATIERES[k]
    for k, v in MATIERES_GARE.items():
        d.setdefault("matieres", {})[k] = v
    neuf = gare()
    for k in ("blanc_gris", "moellons", "planches_grises", "acier_sombre", "pierre_sombre"):
        d["matieres"].setdefault(k, MATIERES.get(k, {"c": [0.82, 0.83, 0.82], "rug": 0.6}))
    # (même place dans la liste : l'ordre des édifices ne change pas)
    rang = next((i for i, e in enumerate(d.get("edifices", [])) if e.get("cle") == neuf["cle"]), len(d.get("edifices", [])))
    # (chemins de la foule ajoutés à la main dans le complément : gardés)
    neuf["pieces"] += [q for e in d.get("edifices", []) if e.get("cle") == neuf["cle"] for q in e["pieces"] if q.get("f") == "chemin"]
    d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") != neuf["cle"]]
    d["edifices"].insert(rang, neuf)
    # les deux gares étaient l'une dans l'autre : départ du Panoramic avancé sur son axe, hors de la gare de la Skyway ;
    # les deux gares sont dessinées ici, le moteur n'y pose que le quai de la Skyway et la poulie du Panoramic
    d.setdefault("gares_decalees", {}).setdefault("avances_aval", {})["tph12_panoramic_mont_blanc"] = AVANCE
    d.setdefault("cables", {}).setdefault("tph12_panoramic_mont_blanc", {})["gare_batie"] = "les_deux"
    d["cables"].setdefault("tph75_skyway_monte_bianco", {})["gare_batie"] = "amont"
    # (le nez avancé du Panoramic tombait 4,1 m plus bas sur le versant : palier commun au niveau du quai de la Skyway)
    pal = [[["tph12_panoramic_mont_blanc", True, 30.0, False], ["tph75_skyway_monte_bianco", False, 10.0, False]], 3462.93, 5.0, 55.0]
    d["paliers"] = [q for q in d.get("paliers", []) if q[0][0][0] != "tph12_panoramic_mont_blanc"] + [pal]
    if SOURCE not in d.get("sources", ""):
        d["sources"] = d.get("sources", "") + SOURCE
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False), encoding="utf-8")
    print("%-28s %3d pièces" % (neuf["cle"], len(neuf["pieces"])))


if __name__ == "__main__":
    main()
