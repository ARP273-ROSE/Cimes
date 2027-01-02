# Crédits et sources des données

Code sous licence MIT. Données des stations : © les contributeurs d'OpenStreetMap (ODbL 1.0) ;
IGN — RGE ALTI, LiDAR HD, BD TOPO et BD ORTHO (Licence Ouverte Etalab 2.0). Polices Source Sans 3, Liberation Sans et Nunito (SIL OFL 1.1).
Bâtiments et routes de décor hors de France : en Suisse, swissBUILDINGS3D 3.0, swissTLM3D, swissSURFACE3D Raster, swissALTI3D et
SWISSIMAGE (« © swisstopo », données ouvertes OGD) et Registre fédéral des bâtiments et des logements (Office fédéral de la statistique ;
étages, usage et époque, sans aucune adresse), obstacles à la navigation aérienne de l'OFAC pour les câbles ; en Vallée d'Aoste, contours et routes d'OpenStreetMap (ODbL) et hauteurs des modèles
régionaux de surface et de terrain ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/deed.it), rééchantillonnés et réduits à une
hauteur de murs et de toit par bâtiment) : « Dati estratti dal Modello Digitale delle Superfici (DSM) della Regione Autonoma Valle
d'Aosta. » Au Piémont, contours, usages et hauteurs de la base BDTRE 2024 : « Regione Piemonte — BDTRE », sous la même
licence, données modifiées.

Arbres des versants suisses et italiens absents du pack haute définition (`outils/arbres_voisins.py`, fichier
`arbres_voisins.pnhd` du paquet de station) : en Suisse, sommets de swissSURFACE3D Raster moins swissALTI3D dans les bois de
swissTLM3D ; en Vallée d'Aoste, sommets du DSM 2005-2008 moins le terrain ; au Piémont, bois de la BDTRE, où la place et la
hauteur de chaque arbre sont ESTIMÉES. Mêmes sources et mêmes licences que ci-dessus.

Pack haute définition, côté suisse : swissALTI3D, swissSURFACE3D Raster et SWISSIMAGE, source : Office fédéral de topographie swisstopo (« © swisstopo », données ouvertes OGD, conditions d'utilisation de geo.admin.ch).
Itinéraires de haute montagne (carte et panneaux) : © les contributeurs d'OpenStreetMap (ODbL 1.0 ; voies et relations
`piste:type=skitour` et `freeride`, `route=ski`), glaciers compris ; en Suisse et sur ses bords, couche « Itinéraires à ski »
(`ch.swisstopo-karto.skitouren`, produite avec le Club alpin suisse), source : Office fédéral de topographie swisstopo
(« © swisstopo », [conditions d'utilisation](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices) :
usage, diffusion, transformation et usage commercial permis, source obligatoire). Tracés simplifiés, raccordés et en
partie estimés pour le jeu : ne pas s'en servir en montagne.
Sifflements de marmotte (`moteur/sounds/marmotte_sifflement_*.wav`) : extraits de « Alpine marmot call », TanguyLoïs,
Wikimedia Commons, CC BY-SA 4.0 (découpés, filtrés, normalisés ; mêmes conditions).
Cris de chocard (`moteur/sounds/chocard_cri_*.wav`) : extraits de « Pyrrhocorax graculus - Alpine Chough XC496698 » et
« XC496677 », Marie-Lan Taÿ Pamart, Wikimedia Commons, CC BY-SA 4.0 (découpés, filtrés, normalisés ; mêmes conditions).

Météo réelle : [Open-Meteo](https://open-meteo.com/) (CC BY 4.0) ; mesures des stations automatiques, source : MétéoSuisse
([données ouvertes](https://opendatadocs.meteoswiss.ch/)), mêlées au modèle près de chaque station.
