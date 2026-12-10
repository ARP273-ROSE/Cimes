# Tracteur libre des téléphériques va-et-vient à un porteur par voie (Aiguille du Midi) : tension horizontale H
# ESTIMÉE par la garde au sol, faute de valeur publiée.
#
# Sources (reportage RM.net 1000, Futura-Sciences, Le Dauphiné 2025) : tracteur unique de 39 mm (1er tronçon) et
# 46 mm (2e tronçon, Futura), rupture 139 t, « le tracteur n'est pas tendu », flèche « très importante » ;
# 1er tronçon : portique à rouleaux aux deux tiers de la grande portée (≈ 1 800 m, gare – pylône P3 de 70 m) pour
# que le tracteur ne touche pas le sol ; 2e tronçon : portée unique, « risque que le câble touche la moraine ».
#
# Modèle : chaînette y = c + a·cosh((x − xm)/a), a = H/w, w = 0,0039·d²·g N/m (câble à torons). Cabine en gare
# amont : le tracteur aval couvre toute la ligne (cas le plus bas). Profil : relevé du jeu (d, altitude relative).
#
# Lancer : docker exec sagemath sage /home/sage/work/cimes/tracteur_libre.sage
import json
R = RealField(60)
g = R(9.81)
P = json.load(open('/home/sage/work/cimes/profils_aiguille.json'))


def chainette(x1, y1, x2, y2, a):
    # paramètres (xm, c) de la chaînette de paramètre a passant par les deux appuis
    x1, y1, x2, y2, a = R(x1), R(y1), R(x2), R(y2), R(a)
    L = x2 - x1
    xm = (x1 + x2) / 2 - a * asinh((y2 - y1) / (2 * a * sinh(L / (2 * a))))
    c = y1 - a * cosh((x1 - xm) / a)
    return xm, c


def sol(profil, x):
    for k in range(len(profil) - 1):
        if profil[k][0] <= x <= profil[k + 1][0]:
            u = (x - profil[k][0]) / (profil[k + 1][0] - profil[k][0])
            return R(profil[k][1]) + u * (R(profil[k + 1][1]) - R(profil[k][1]))
    return R(profil[-1][1])


def garde(profil, appuis, a):
    # garde minimale au sol (m) et son abscisse, entre des appuis successifs
    pire = (R(10)**9, 0)
    for (x1, y1), (x2, y2) in zip(appuis, appuis[1:]):
        xm, c = chainette(x1, y1, x2, y2, a)
        n = max(2, int((x2 - x1) / 5))
        for k in range(1, n):
            x = R(x1) + (R(x2) - R(x1)) * k / n
            gd = c + a * cosh((x - xm) / a) - sol(profil, x)
            if gd < pire[0]:
                pire = (gd, x)
    return pire


def etude(nom, cle, dmm, appuis_f, rouleau=None):
    pr = P[cle]['profil']
    w = R(0.0039) * dmm**2 * g
    print('== %s : tracteur %d mm, w = %.1f N/m, longueur %.0f m, dénivelée %.0f m' % (nom, dmm, w, pr[-1][0], pr[-1][1]))
    for HkN in [50, 75, 100, 125, 150, 200, 250, 300]:
        a = R(HkN) * 1000 / w
        ap = appuis_f(pr)
        gd, x = garde(pr, ap, a)
        ligne = '  H = %3d kN (a = %5.0f m) : garde mini %7.1f m à d = %5.0f m' % (HkN, a, gd, x)
        if rouleau is not None:
            dr, hr = rouleau
            ap2 = sorted(ap + [(dr, sol(pr, dr) + hr)])
            gd2, x2 = garde(pr, ap2, a)
            ligne += ' ; avec rouleaux (%d m, %d m) : %7.1f m à d = %5.0f m' % (dr, hr, gd2, x2)
        # tension au point haut : H + w·(y_haut − y_bas de la chaînette), en t
        (x1, y1), (x2, y2) = ap[0], ap[-1]
        xm, c = chainette(x1, y1, x2, y2, a)
        ybas = c + a if x1 < xm < x2 else min(y1, y2)
        T = (R(HkN) * 1000 + w * (max(y1, y2) - ybas)) / (1000 * g)
        ligne += ' ; tension en haut %.1f t (rupture 139 t : coef %.1f)' % (T, 139 / T)
        print(ligne)


H_GARE = 3.9
# 1er tronçon : gare – P3 (70 m, RM.net) ; puis P3 – P2 – P1 – Plan (pylônes du relevé ; hauteurs RM.net)
etude('Chamonix – Plan de l\'Aiguille (grande portée, gare – P3)', 'tph68_tph_plan_de_l_aiguille', 39,
      lambda pr: [(0, pr[0][1] + H_GARE), (1424.27, sol(pr, 1424.27) + 70)], rouleau=(949, 8))
etude('Plan de l\'Aiguille – Aiguille du Midi (portée unique)', 'tph65_tph_aiguille_du_midi', 46,
      lambda pr: [(0, pr[0][1] + H_GARE), (pr[-1][0], pr[-1][1] + H_GARE)])
