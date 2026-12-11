# Panoramic Mont-Blanc, arrivée à l'Aiguille du Midi : sol sous l'axe de la ligne (relevé de surface IGN au mètre et
# relief de la station à 25 m) le long des 150 derniers mètres, contre la droite du câble qui part de la gare.
#   sage panoramic_aiguille.sage DOSSIER   (aiguille_du_midi_mns.f32, relief.f32, relief.grille)
import sys, json, array, math
D = sys.argv[1]
ORIGINE = (45.915, 6.865); M_LAT = 111320.0; LAT0, LON0 = 45.8789, 6.8872
def monde(lat, lon):
    return ((lon - ORIGINE[1]) * M_LAT * math.cos(math.radians(ORIGINE[0])), -(lat - ORIGINE[0]) * M_LAT)
mns = array.array("f"); mns.frombytes(open(D + "/aiguille_du_midi_mns.f32", "rb").read())
cx, cz = monde(LAT0, LON0)
def h_mns(x, z):
    c, r = x - cx + 149.5, z - cz + 149.5
    i, j = int(c), int(r)
    if not (0 <= i < 299 and 0 <= j < 299):
        return float("nan")
    u, v = c - i, r - j
    a = lambda rr, cc: mns[rr * 300 + cc]
    return (a(j, i) * (1 - u) + a(j, i + 1) * u) * (1 - v) + (a(j + 1, i) * (1 - u) + a(j + 1, i + 1) * u) * v
g = json.load(open(D + "/relief.grille")); rel = array.array("f"); rel.frombytes(open(D + "/relief.f32", "rb").read())
def h_rel(x, z):
    fx, fz = (x - g["x0"]) / g["pas"], (z - g["z0"]) / g["pas"]
    i, j = int(fx), int(fz); u, v = fx - i, fz - j; n = g["nx"]
    return (rel[j*n+i]*(1-u) + rel[j*n+i+1]*u)*(1-v) + (rel[(j+1)*n+i]*(1-u) + rel[(j+1)*n+i+1]*u)*v
aval = monde(45.8460038, 6.9316539); amont = monde(45.8787696, 6.8879441)
ux, uz = amont[0] - aval[0], amont[1] - aval[1]; L = sqrt(ux^2 + uz^2); ux, uz = ux / L, uz / L
y_cable = 3433.33 + 341.13 + 4.6          # bout du profil + câble au-dessus du quai (ESTIMÉ, cabine Omega)
pente = 0.30                               # pente moyenne du câble au départ vers le Gros Rognon (ESTIMÉ, chaînette)
print("L = %.1f m" % L)
for t in range(0, 151, 5):
    x, z = amont[0] - ux * t, amont[1] - uz * t
    yc = y_cable - pente * t
    print("%4d m  MNS %7.1f  relief %7.1f  câble %7.1f  bas cabine %7.1f" % (t, h_mns(x, z), h_rel(x, z), yc, yc - 4.6))
