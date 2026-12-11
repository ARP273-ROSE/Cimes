# Écart entre les emprises de l'arrivée de la télécabine de Lognan et du départ du 3S des Grands Montets,
# selon le recul de la gare amont (rc) et l'avance de la gare aval (av), en mètres (gares : quai de 26 m, largeur voie +
# 4 m de bâtiment de chaque côté, ESTIMÉ). Lancer : sage lognan.sage DOSSIER_DU_RELEVÉ
import json, sys
D = sys.argv[1].rstrip('/') + '/'
a = json.load(open(D + 'tcd10_telecabine_de_lognan.json')); b = json.load(open(D + '3s_3s_des_grands_montets.json'))
k = cos(45.97*pi/180).n(); M = 111320
def xy(p): return vector(RDF, [(p[1]-a['amont'][1])*M*k, (p[0]-a['amont'][0])*M])
def u(l): v = xy(l['amont']) - xy(l['aval']); return v/v.norm()
def rect(o, v, t0, t1, hw):
    lat = vector(RDF, [-v[1], v[0]])
    return [o+v*t0-lat*hw, o+v*t1-lat*hw, o+v*t1+lat*hw, o+v*t0+lat*hw]
def dseg(p, q, r):
    d = r - q; t = max(0, min(1, (p-q).dot_product(d)/d.dot_product(d))); return (p - (q + t*d)).norm()
def dedans(p, P):
    s = [ (P[(i+1)%4]-P[i])[0]*(p-P[i])[1] - (P[(i+1)%4]-P[i])[1]*(p-P[i])[0] for i in range(4)]
    return all(x >= 0 for x in s) or all(x <= 0 for x in s)
def dist(P, Q):
    if any(dedans(p, Q) for p in P) or any(dedans(q, P) for q in Q): return 0
    return min([dseg(p, Q[i], Q[(i+1)%4]) for p in P for i in range(4)] + [dseg(q, P[i], P[(i+1)%4]) for q in Q for i in range(4)])
ua, ub = u(a), u(b)
print('rc\\av', [0, 6, 10, 14, 18])
for rc in [0, 6, 10, 14, 18, 22]:
    lig = []
    for av in [0, 6, 10, 14, 18]:
        A = xy(a['amont']) - ua*rc; B = xy(b['aval']) + ub*av
        lig.append(round(dist(rect(A, ua, -3, 26, 3+4), rect(B, -ub, -3, 26, 5+4)), 1))
    print(rc, lig)
