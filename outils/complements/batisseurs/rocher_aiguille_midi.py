#!/usr/bin/env python3
"""Rocher de l'Aiguille du Midi tiré du nuage de points classé LiDAR HD de l'IGN (Licence Ouverte 2.0), parois comprises.

    python outils/complements/batisseurs/rocher_aiguille_midi.py DALLE.copc.laz

Écrit outils/complements/donnees/aiguille_du_midi_rocher.json et remplace la pièce « relief » de l'édifice
« aiguille_du_midi » par une pièce « rocher » (edifices_domaine.gd). Dalle LHD_FXX_1001_6539 (1 km × 1 km, 47 millions de
points, 259 Mo) : adresse dans le champ « url_npl » de la couche WFS IGNF_LIDAR-HD_METADONNEE:metadata ; à garder hors du
dépôt. Il faut laspy[lazrs], numpy, scipy, scikit-image, trimesh et open3d, et le relevé target/releves/vallee-de-chamonix.
Se lance après aiguille_du_midi.py et sommet_aiguille_midi.py.

Étapes : 1. points au voisinage du sommet, bâtiments, flèche, câbles et gares retirés ; 2. surface de Poisson orientée ;
3. volume de distances au pas de 0,7 m : raccord au relief de la station sur le bord, halles, galerie, couloirs des cabines
et passerelle creusés ; 4. maillage décimé (complet et allégé), clarté (intensité du laser) et creux portés par les sommets.
Repère : celui de l'édifice (x est, y altitude − 3600, z sud).
"""
import base64
import json
import math
import sys
import zlib
from pathlib import Path

import numpy as np
import open3d as o3d
from scipy.ndimage import binary_dilation, distance_transform_edt, minimum_filter, uniform_filter
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes

sys.path.insert(0, str(Path(__file__).resolve().parent))
import aiguille_du_midi as B  # noqa: E402

COMPLEMENT = B.COMPLEMENT
Rl = COMPLEMENT.parents[2] / "target" / "releves" / "vallee-de-chamonix"
SORTIE = COMPLEMENT.parent / "donnees" / "aiguille_du_midi_rocher.json"
LAT0, LON0, ORIGINE, M_LAT = B.LAT0, B.LON0, B.ORIGINE, B.M_LAT
PENTE = 0.6                 # pente du fond du couloir de départ du Panoramic (cabines), ESTIMÉE
BUDGETS = (("complet", 88000), ("leger", 24000))
# boîtes de la galerie et des halles (sommet_aiguille_midi.py : « galeries » de l'ancienne pièce relief)
GALERIES = [[5.87, 8.77, 176.9, 180.0, -11.75, -5.35, -26.729], [7.2, 35.0, 174.3, 180.0, -6.2, -3.8], [35.28, 50.68, 173.46, 182.5, -10.96, 8.24, -42.864], [47.12, 62.52, 173.46, 189.0, 3.19, 19.59, -42.864]]


# --- 1. nuage : Lambert-93 -> repère de l'édifice
e=0.0818191910428158;n=0.7256077650532670;C=11754255.426096;xs=700000;ys=12655612.049876
def inv(X,Y):
    dx=X-xs;dy=ys-Y;R=np.hypot(dx,dy);gam=np.arctan2(dx,dy);lon=np.radians(3)+gam/n;L=-np.log(R/C)/n
    p=2*np.arctan(np.exp(L))-np.pi/2
    for _ in range(8): p=2*np.arctan(((1+e*np.sin(p))/(1-e*np.sin(p)))**(e/2)*np.exp(L))-np.pi/2
    return np.degrees(p),np.degrees(lon)
def loc(X,Y):
    la,lo=inv(X,Y);k=M_LAT*np.cos(np.radians(ORIGINE[0]))
    return (lo-LON0)*k,-(la-LAT0)*M_LAT

import laspy  # noqa: E402,F401
from laspy.copc import Bounds, CopcReader  # noqa: E402

X0,Y0=1001399.27,6538412.94     # sommet, Lambert-93
p=CopcReader.open(sys.argv[1]).query(Bounds(mins=np.array([X0-230,Y0-260]),maxs=np.array([X0+270,Y0+260])))
gx_,gz_=loc(np.asarray(p.x),np.asarray(p.y))
A=np.c_[gx_,np.asarray(p.z)-B.BASE,gz_,p.classification,p.return_number,p.intensity].astype(float)
BRUT=A
R=(-166,240,-186,194)  # avec marge
m=(A[:,0]>R[0]-8)&(A[:,0]<R[1]+8)&(A[:,2]>R[2]-8)&(A[:,2]<R[3]+8);A=A[m]
P=A[:,:3];C=A[:,3].astype(int)
k6=cKDTree(P[C==6])
d6,_=k6.query(P,distance_upper_bound=1.3,workers=8)
x,y,z=P.T
bad=np.isin(C,(6,66,67,7,18))|((d6<1.2)&(C!=2))|((d6<0.5))
# fleche : point le plus haut
i=y.argmax();fx,fz=x[i],z[i];print('fleche',P[i])
bad|=(np.hypot(x-fx,z-fz-2)<13)&(y>236.3)&(C!=2)
bad|=(np.hypot(x-fx,z-fz-2)<11.5)&(y>236.6)
bad|=(np.hypot(x-fx,z-fz-2)<16)&(y>238)
bad|=(x>-45)&(x<14)&(z>-62)&(z<-12)&(y>176.5)&(C!=2)
bad|=(x>32)&(x<70)&(z>-14)&(z<28)&(y>172)&(C!=2)
P=P[~bad];C=C[~bad];I=A[~bad,5];print(len(P),'gardes, retires',bad.sum())
pc=o3d.geometry.PointCloud(o3d.utility.Vector3dVector(P))
# reduction a 0.35 m, intensite moyenne
pc.colors=o3d.utility.Vector3dVector(np.repeat((np.clip(I/np.percentile(I,99.5),0,1))[:,None],3,1))
pc=pc.voxel_down_sample(0.35)
pc,_=pc.remove_radius_outlier(12,1.2)
pc.estimate_normals(o3d.geometry.KDTreeSearchParamHybrid(1.4,40))
P=np.asarray(pc.points);N=np.asarray(pc.normals).copy();print(len(P),'apres voxel')
# orientation : du cote ou l'on est le plus au-dessus de la surface de dessus (MNS 0,5 m)
g=0.5;nx=int((R[1]-R[0]+20)/g);nz=int((R[3]-R[2]+20)/g);ox,oz=R[0]-10,R[2]-10
H=np.full((nx,nz),-999.);ii=np.clip(((P[:,0]-ox)/g).astype(int),0,nx-1);jj=np.clip(((P[:,2]-oz)/g).astype(int),0,nz-1)
np.maximum.at(H,(ii,jj),P[:,1])
v=H<-900;idx=distance_transform_edt(v,return_distances=False,return_indices=True);H=H[idx[0],idx[1]]
def ab(Q): return Q[:,1]-H[np.clip(((Q[:,0]-ox)/g).astype(int),0,nx-1),np.clip(((Q[:,2]-oz)/g).astype(int),0,nz-1)]
s=np.zeros(len(P))
for t in (1,2,3.5,5): s+=np.clip(ab(P+N*t),-8,8)-np.clip(ab(P-N*t),-8,8)
N[s<0]*=-1
s=np.abs(s)
# propagation douce : vote des voisins surs
T=cKDTree(P);_,nn=T.query(P,16,workers=8)
for _ in range(6):
    dot=np.einsum('ijk,ik->ij',N[nn],N);w=(np.sign(dot)*np.minimum(s[nn],6)).sum(1);f=(w<0);N[f]*=-1
    if f.sum()<20: break
    print('retournes',f.sum())
pc.normals=o3d.utility.Vector3dVector(N)

# --- 2. surface de Poisson
NP,NI=np.asarray(pc.points),np.asarray(pc.colors)[:,0]
me,_=o3d.geometry.TriangleMesh.create_from_point_cloud_poisson(pc,depth=10,scale=1.05,linear_fit=True)

# --- 3. volume de distances
X=(-150.,232.);Z=(-170.,178.);D=0.7;BORD=18.
cx,cz=B.monde(B.LAT0,B.LON0);sol=B.grossier(Rl)
xs=np.arange(X[0],X[1]+1e-6,(X[1]-X[0])/round((X[1]-X[0])/D));zs=np.arange(Z[0],Z[1]+1e-6,(Z[1]-Z[0])/round((Z[1]-Z[0])/D))
XX,ZZ=np.meshgrid(xs,zs,indexing='ij')
G=np.vectorize(lambda a,b:sol(cx+a,cz+b)-B.BASE)(XX,ZZ)
V=np.asarray(me.vertices);k=(V[:,0]>X[0])&(V[:,0]<X[1])&(V[:,2]>Z[0])&(V[:,2]<Z[1])
y0=min(V[k,1].min(),G.min())-3;ys=np.arange(y0,V[k,1].max()+3,D);print('volume',len(xs),len(ys),len(zs),'y',y0,ys[-1],'relief 25m',G.min(),G.max())
sc=o3d.t.geometry.RaycastingScene();sc.add_triangles(o3d.t.geometry.TriangleMesh.from_legacy(me))
S=np.empty((len(xs),len(ys),len(zs)),'f4')
# exterieur par lancer vers le haut/bas : surface de Poisson fermee ; signe par nombre de croisements
for i in range(0,len(xs),16):
    q=np.stack(np.meshgrid(xs[i:i+16],ys,zs,indexing='ij'),-1).astype('f4')
    S[i:i+16]=sc.compute_signed_distance(q,nsamples=3).numpy()
print('signe : haut',np.median(S[:,-1]),'bas',np.median(S[:,0]))
# plein sous la surface : la surface de Poisson se referme par en dessous, parfois pres du sol au bord du nuage
haut=np.where(S.min(1)<0,ys[len(ys)-1-(S[:,::-1]<0).argmax(1)],ys[0]);haut=np.where(ZZ>35,uniform_filter(minimum_filter(haut,3),7)-1.5,minimum_filter(haut,9)-12)
for i in range(len(xs)): S[i]=np.minimum(S[i],ys[:,None]-haut[i][None])
# raccord au relief de la station sur le bord
d=np.minimum(np.minimum(XX-X[0],X[1]-XX),np.minimum(ZZ-Z[0],Z[1]-ZZ))
t=np.clip((d-1.)/BORD,0,1);t=t*t*(3-2*t)
gx,gz=np.gradient(G,xs,zs);co=1/np.sqrt(1+gx**2+gz**2)
Y=ys[None,:,None]
def boite(c,dem,cap):   # fonction du rang : distance signee a une boite tournee (cap comme une piece boite)
    a=math.radians(cap);u=(XX-c[0])*math.cos(a)+(ZZ-c[2])*math.sin(a);w=-(XX-c[0])*math.sin(a)+(ZZ-c[2])*math.cos(a)
    H2=np.maximum(np.abs(u)-dem[0],np.abs(w)-dem[2]);yy=np.abs(ys[:,None]-c[1])-dem[1]
    return lambda i: np.maximum(H2[i][None],yy)
d_=json.loads(COMPLEMENT.read_text(encoding='utf-8'))
E=next(e for e in d_['edifices'] if e['cle']=='aiguille_du_midi')
trous=[]
for b in GALERIES:
    M=0.35;trous.append(boite(((b[0]+b[1])/2,(b[2]+b[3])/2,(b[4]+b[5])/2),((b[1]-b[0])/2+M,(b[3]-b[2])/2+M,(b[5]-b[4])/2+M),b[6] if len(b)==7 else 0.))
tab=next(q for q in E['pieces'] if q['f']=='boite' and q.get('m')=='acier_sombre' and q['t'][0]==2.6 and 'cap' in q)
trous.append(boite((tab['c'][0],tab['c'][1]+1.9,tab['c'][2]),(1.7,2.2,tab['t'][2]/2-3.0),tab['cap']))
# couloir de l'ascenseur (galerie laterale, plein sud) et sa gaine verticale jusqu'a la terrasse du piton central
trous.append(boite((12.9,177.95,14.4),(1.15,1.6,18.4),0.));trous.append(boite((12.9,212.,33.8),(1.6,35.9,1.6),0.))
# batiments nord : le rocher s'arrete sous les planchers
a=np.array(B.lire_mns());r,c=np.mgrid[0:300,0:300];bati=(r>=88)&(r<=136)&(c>=106)&(c<=160)&(a>=3787.5)
im=lambda m:m[np.clip(np.rint(ZZ+149.5).astype(int),0,299),np.clip(np.rint(XX+149.5).astype(int),0,299)]
Pl=np.full(XX.shape,1e3);b=im(binary_dilation(bati,iterations=1));Pl[b]=B.NIVEAU_GARE-B.BASE-.6
gare=B.monde(45.8792938,6.8869955);av=B.monde(45.9014593,6.8848818);n=math.hypot(gare[0]-av[0],gare[1]-av[1]);ax=((gare[0]-av[0])/n,(gare[1]-av[1])/n)
x=cx+XX-gare[0];z=cz+ZZ-gare[1];s=x*ax[0]+z*ax[1];lat=np.abs(x*ax[1]-z*ax[0]);tr=np.abs(lat-B.VOIE/2)
lib=((tr<4.8)|((lat<B.VOIE/2)&(s>-6)))&(s>-125)&(s<16)
pf=np.where(s<B.DEMI_CAISSE+.7,B.NIVEAU_QUAI+B.PENTE_ARRIVEE*np.minimum(s-B.DEMI_CAISSE,0)-B.MARGE_CABINE,B.NIVEAU_QUAI-.4)-B.BASE
Pl[lib]=np.minimum(Pl[lib],pf[lib])
Pl[np.hypot(XX-12.5,ZZ-28.8)<13]=np.minimum(Pl[np.hypot(XX-12.5,ZZ-28.8)<13],B.NIVEAU_TERRASSE-B.BASE-.3)
q=(np.abs(XX-12.5)<5)&(np.abs(ZZ-28.9)<9.3);Pl[q]=np.minimum(Pl[q],235.6)
# gare et depart du Panoramic
p2=B.monde(45.8787696,6.8879441);a2=B.monde(45.8460038,6.9316539);n=math.hypot(a2[0]-p2[0],a2[1]-p2[1]);u=((a2[0]-p2[0])/n,(a2[1]-p2[1])/n)
lp=json.loads((Rl/'tph12_panoramic_mont_blanc.json').read_text());pr=lp['profil'] if isinstance(lp['profil'],list) else json.loads(lp['profil'])
yp=float(lp['altitude_aval'])+float(pr[-1][1])-B.BASE;demi=float(lp['voie'])/2+3.
x=cx+XX-p2[0];z=cz+ZZ-p2[1];s=x*u[0]+z*u[1];lat=np.abs(x*u[1]-z*u[0]);print('quai panoramic',yp,'voie',lp['voie'])
f1=np.where((s>-12)&(s<=.5)&(lat<5),yp-.5,np.where((s>.5)&(s<90)&(lat<demi),yp-1.5-PENTE*np.maximum(s-.5,0),1e3))
for i in range(len(xs)):
    g=(ys[:,None]-G[i][None])*co[i][None]; q=S[i]
    q=q*t[i][None]+np.clip(g,-15,15)*(1-t[i][None])
    q=np.maximum(q,ys[:,None]-Pl[i][None])
    # plafond a 13 m au-dessus du fond dans le couloir du Panoramic
    q=np.maximum(q,np.minimum(ys[:,None]-f1[i][None],np.maximum(yp+13-ys[:,None],-50)))
    for h in trous: q=np.maximum(q,-h(i))
    S[i]=q
# --- arete est : trace du pied, du portillon au replat ou l'on chausse (OSM « Arête Équipée de l'Aiguille du Midi »),
# chemin le moins raide sur le nuage ; marche de 1,6 m de large taillee dans la crete (largeur ESTIMEE)
from skimage.graph import MCP_Geometric  # noqa: E402
haut=ys[np.clip(len(ys)-1-(S[:,::-1]<0).argmax(1),0,len(ys)-2)]
i1=np.clip(len(ys)-1-(S[:,::-1]<0).argmax(1),0,len(ys)-2);ii_,kk_=np.indices(i1.shape)
sa,sb=S[ii_,i1,kk_],S[ii_,i1+1,kk_];haut=ys[i1]+D*np.clip(-sa/np.where(sb-sa==0,1,sb-sa),0,1)
from scipy.ndimage import gaussian_filter  # noqa: E402
hl=gaussian_filter(haut,2);pgx,pgz=np.gradient(hl,xs,zs);pen=np.degrees(np.arctan(np.hypot(pgx,pgz)))
OSM=[(55.3,-1.6),(66,-2),(80,-4),(102,-14),(109,-41),(125,-60),(190,-98),(201,-154),(215,-142)]
cout=1+(np.clip(pen-22,0,None)/7)**2
pd=np.full(XX.shape,1e9)
for (ax0,az0),(bx0,bz0) in zip(OSM,OSM[1:]):
    tt=np.clip(((XX-ax0)*(bx0-ax0)+(ZZ-az0)*(bz0-az0))/((bx0-ax0)**2+(bz0-az0)**2),0,1);pd=np.minimum(pd,np.hypot(XX-ax0-tt*(bx0-ax0),ZZ-az0-tt*(bz0-az0)))
cout=cout+np.clip(pd-6,0,None)**2
ix=lambda a,b:(int(np.abs(xs-a).argmin()),int(np.abs(zs-b).argmin()))
mc=MCP_Geometric(cout);mc.find_costs([ix(56.5,-2.2)]);ch=np.array(mc.traceback(ix(*OSM[-1])))
from scipy.ndimage import gaussian_filter1d  # noqa: E402
px=np.r_[55.3,gaussian_filter1d(xs[ch[:,0]],5,mode='nearest')];pz=np.r_[-1.6,gaussian_filter1d(zs[ch[:,1]],5,mode='nearest')]
L=np.r_[0,np.cumsum(np.hypot(np.diff(px),np.diff(pz)))];l=np.arange(0,L[-1],1.);px,pz=np.interp(l,L,px),np.interp(l,L,pz)
from scipy.interpolate import RegularGridInterpolator  # noqa: E402
py=gaussian_filter1d(RegularGridInterpolator((xs,zs),haut)(np.c_[px,pz]),3.,mode='nearest');QUAI_P=yp
py=np.where(l<2.2,QUAI_P-.03,py);py[l>=2.2]=np.interp(l[l>=2.2],np.r_[2.2,l[l>=8]],np.r_[QUAI_P-.03,py[l>=8]])
print('arete : %.0f m, de %.1f a %.1f, pente max %.0f deg, moyenne %.0f deg'%(l[-1],py[0],py[-1],np.degrees(np.arctan(np.abs(np.gradient(py,l)))).max(),np.degrees(np.arctan((py[0]-py[-1])/l[-1]))))
for i in np.unique(np.concatenate([ix(a,b)[0]+np.arange(-6,7) for a,b in zip(px,pz)])):
    if not 0<=i<len(xs): continue
    dd=np.hypot(xs[i]-px[:,None],zs[None]-pz[:,None]);j=dd.argmin(0);dm=dd.min(0);k=np.where((dm<3.)&~((np.abs(XX[i]-43)<13)&(((xs[i]-p2[0])*u[1]-(zs-p2[1])*u[0])<7.85)))[0]
    if not len(k): continue
    pl=np.where(l[j[k]]<3,1.6,.8);w=np.clip((dm[k]-pl)/(3.-pl),0,1);w=w*w*(3-2*w);hn=py[j[k]]*(1-w)+haut[i,k]*w
    S[i][:,k]=(ys[:,None]-hn[None])*.7
v,f,_,_=marching_cubes(S,0.);v=np.c_[np.interp(v[:,0],range(len(xs)),xs),np.interp(v[:,1],range(len(ys)),ys),np.interp(v[:,2],range(len(zs)),zs)]
import trimesh  # noqa: E402
m=trimesh.Trimesh(v,f,process=False);cc=m.split(only_watertight=False);cc=sorted(cc,key=lambda q:-len(q.faces));print('morceaux',[len(q.faces) for q in cc[:8]],len(cc));m=cc[0]

# --- 4. décimation, normales, clarté, creux
T=cKDTree(NP)
m=o3d.geometry.TriangleMesh(o3d.utility.Vector3dVector(np.asarray(m.vertices)),o3d.utility.Vector3iVector(np.asarray(m.faces)))
m.remove_duplicated_vertices();m.remove_degenerate_triangles()
V=np.asarray(m.vertices);F=np.asarray(m.triangles)
ms=o3d.geometry.TriangleMesh(m).filter_smooth_taubin(4);ms.compute_vertex_normals();NV=np.asarray(ms.vertex_normals).copy()
m.compute_vertex_normals();nul=~np.isfinite(NV).all(1)|(np.linalg.norm(NV,axis=1)<.5);NV[nul]=np.asarray(m.vertex_normals)[nul]
nul=~np.isfinite(NV).all(1)|(np.linalg.norm(NV,axis=1)<.5);NV[nul]=(0,1,0);print('normales refaites',nul.sum())
if NV[np.argmax(V[:,1])][1]<0: NV=-NV;print('normales retournees')
KV=cKDTree(V)
# neige : surface lisse sur 4 m (ecart au plan) et pas raide ; le rocher, meme peu pentu, est casse
e_=np.zeros(len(V))
for a_ in range(0,len(V),40000):
    _,w_=KV.query(V[a_:a_+40000],160,workers=8);g_=V[w_]-V[w_].mean(1,keepdims=True)
    e_[a_:a_+40000]=np.sqrt(np.clip(np.linalg.eigvalsh(np.einsum('nki,nkj->nij',g_,g_)/160)[:,0],0,None))
ng=np.clip((.24-e_)/.12,0,1)*np.clip((NV[:,1]-.45)/.12,0,1);ng=np.maximum(ng,np.clip((NV[:,1]-.72)/.12,0,1))
_,w_=KV.query(V,24,workers=8);ng=ng[w_].mean(1)
# (vers le bord, la neige suit la loi du relief de la station : il se fond dans le terrain autour)
db_=np.minimum(np.minimum(V[:,0]-X[0],X[1]-V[:,0]),np.minimum(V[:,2]-Z[0],Z[1]-V[:,2]));tb_=np.clip((db_-1)/BORD,0,1)
ng=ng*tb_+np.clip((NV[:,1]-.62)/.18,0,1)*(1-tb_);print('neige',(ng>.5).mean().round(3),'rugosite',np.percentile(e_,[10,50,90]).round(2))
sc=o3d.t.geometry.RaycastingScene();sc.add_triangles(V.astype('f4'),F.astype('u4'))
k=np.arange(48)+.5;ph=np.pi*(1+5**.5)*k;yy=1-2*k/48;D=np.c_[np.cos(ph)*np.sqrt(1-yy**2),yy,np.sin(ph)*np.sqrt(1-yy**2)]
lo=V.min(0)-3;hi=V.max(0)+3;out={'lo':lo.round(4).tolist(),'hi':hi.round(4).tolist()};lo=np.array(out['lo']);hi=np.array(out['hi'])
for nom,but in BUDGETS:
    q=m.simplify_quadric_decimation(but,boundary_weight=8.0);q.remove_degenerate_triangles();q.remove_unreferenced_vertices()
    v=np.asarray(q.vertices);f=np.asarray(q.triangles)
    _,i=KV.query(v,workers=8);nv=NV[i]
    # orientation des triangles : sens horaire vu de dehors (Godot)
    fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]);ou=(fn*nv[f].sum(1)).sum(1);f2=np.where((ou>0)[:,None],f[:,::-1],f);print('triangles opposes a la normale',min((ou>0).mean(),(ou<0).mean()))
    f=f[:,::-1] if (ou>0).mean()>.5 else f
    d,i=T.query(v,24,workers=8);w=np.exp(-d**2)+1e-9;c=(NI[i]*w).sum(1)/w.sum(1);c=np.where(d[:,3]>2.5,.72,c);c=np.clip((c-.45)/.45,0,1)
    r=np.concatenate([np.repeat(v+nv*.35,48,0),np.tile(D,(len(v),1))],1).astype('f4');h=sc.cast_rays(r)['t_hit'].numpy().reshape(-1,48)
    co=np.clip(nv@D.T,0,None);ao=(co*np.clip(h/25,0,1)).sum(1)/co.sum(1)
    q16=np.rint(np.clip((v-lo)/(hi-lo),0,1)*65535).astype('<u2');n8=np.rint(nv*127).astype('i1');t8=np.rint(np.c_[c,ao,ng[KV.query(v,workers=8)[1]]]*255).astype('u1')
    b=q16.tobytes()+n8.tobytes()+t8.tobytes()+f.astype('<u2').tobytes();assert len(v)<65536
    z=zlib.compress(b,9);out[nom]={'nv':len(v),'nt':len(f),'d':base64.b64encode(z).decode()};print(nom,len(v),len(f),'brut',len(b),'comprime',len(z),'ao',np.percentile(ao,[5,50,95]).round(2))
out['arete']=[[round(float(a),2),round(float(b),2),round(float(c_),2)] for a,b,c_ in zip(px,py,pz)]
SORTIE.write_text(json.dumps(out),encoding='utf-8')
piece={"f":"rocher","c":[0.0,0.0,0.0],"fichier":SORTIE.name,"percer":[X[0]+.5,X[1]-.5,Z[0]+.5,Z[1]-.5]}
i=next(i for i,q in enumerate(E['pieces']) if q['f'] in ('relief','rocher'));E['pieces'][i]=piece
SRC=(" Rocher de l'Aiguille du Midi : nuage de points classé LiDAR HD de l'IGN (dalle LHD_FXX_1001_6539, acquisition de"
     " juillet 2022, édition du 13/06/2025, Licence Ouverte 2.0), bâtiments et câbles retirés, surface maillée et décimée.")
if SRC not in d_['sources']: d_['sources']+=SRC
COMPLEMENT.write_text(json.dumps(d_,ensure_ascii=False),encoding='utf-8')
s=BRUT[(BRUT[:,3]==2)&(BRUT[:,0]>X[0]+15)&(BRUT[:,0]<X[1]-15)&(BRUT[:,2]>Z[0]+15)&(BRUT[:,2]<Z[1]-15)];s=s[::max(len(s)//60000,1)]
d=sc.compute_distance(s[:,:3].astype('f4')).numpy();print('ecart points sol -> maillage plein',np.percentile(d,[50,90,99]).round(2))
s2=o3d.t.geometry.RaycastingScene();s2.add_triangles(v.astype('f4'),f.astype('u4'));print('leger',np.percentile(s2.compute_distance(s[:,:3].astype('f4')).numpy(),[50,90,99]).round(2))
