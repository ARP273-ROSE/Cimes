"""Gares dont les emprises se chevauchent en plan (retour d'essai du 13/12/2026 : « quatre ou cinq gares empilées »).

    python outils/chevauchement_gares.py LOG RELEVE

LOG : sortie de `moteur/cimes/banc_altitude_gares.gd` sur le paquet de la station (une ligne GARE par gare, nez posé
par le jeu et sens de sortie). Emprise d'une gare = celle de ce banc : du nez, de −2 m à l_gare + 2 m vers l'extérieur
de la ligne (24 m, télésiège fixe 8 m, téléski 5 m), demi-largeur voie/2 + 1,5 m. Les gares intermédiaires d'une
ligne continue (jumelages de RELEVE/moteur/gares.json) ne comptent pas : c'est une seule gare. Les bâtiments réels ne
sont pas connus du jeu : la mesure dit ce que le jeu dessine l'un sur l'autre, pas ce qui existe.
"""
import sys,json,math,os,re
log,R=sys.argv[1],sys.argv[2]
dz=float(sys.argv[3]) if len(sys.argv)>3 else 1e9
jum=set()
try:
    g=json.load(open(R+'/moteur/gares.json'))
    for j in g.get('jumelages',[]): jum.add((j[0],'amont',j[1],'aval')); jum.add((j[1],'aval',j[0],'amont'))
except Exception: pass
G=[]
for l in open(log,encoding='utf-8',errors='replace'):
    if not l.startswith('GARE ') or ' nez ' not in l: continue
    t=l.split(); cle,bout=t[1],t[2]; y=float(t[3])
    i=t.index('nez'); x,z=float(t[i+1]),float(t[i+2]); sx,sz=float(t[i+4]),float(t[i+5])
    voie=6.0
    f=R+'/'+cle+'.json'
    if os.path.isfile(f):
        voie=float(json.load(open(f)).get('voie',6.0))
    lg=8.0 if cle.startswith('tsf') else 5.0 if cle.startswith('tk') else 24.0
    demi=voie/2+1.5
    c=[(x+sx*t0+(-sz)*w, z+sz*t0+sx*w) for t0,w in ((-2,-demi),(-2,demi),(lg+2,demi),(lg+2,-demi))]
    G.append((cle,bout,y,c))
def sep(a,b):
    for P in (a,b):
        for i in range(4):
            ex,ez=P[(i+1)%4][0]-P[i][0],P[(i+1)%4][1]-P[i][1]; nx,nz=-ez,ex
            pa=[p[0]*nx+p[1]*nz for p in a]; pb=[p[0]*nx+p[1]*nz for p in b]
            if max(pa)<=min(pb) or max(pb)<=min(pa): return True
    return False
n=0
for i in range(len(G)):
    for j in range(i+1,len(G)):
        a,b=G[i],G[j]
        if a[0]==b[0] or (a[0],a[1],b[0],b[1]) in jum: continue
        if abs(a[2]-b[2])>dz: continue
        if not sep(a[3],b[3]):
            n+=1; print(f"  {a[0]}/{a[1]} ({a[2]:.0f} m) × {b[0]}/{b[1]} ({b[2]:.0f} m)")
print(f"CHEVAUCHEMENTS : {n} paire(s) sur {len(G)} gares")
