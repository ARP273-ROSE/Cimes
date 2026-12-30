# Crédits et sources des données

Code sous licence MIT. Données des stations : © les contributeurs d'OpenStreetMap (ODbL 1.0) ;
IGN — RGE ALTI et LiDAR HD (Licence Ouverte Etalab 2.0). Polices Source Sans 3, Liberation Sans et Nunito (SIL OFL 1.1).
Bâtiments et routes de décor hors de France : en Suisse, swissBUILDINGS3D 3.0, swissTLM3D, swissSURFACE3D Raster, swissALTI3D et
SWISSIMAGE (« © swisstopo », données ouvertes OGD) et Registre fédéral des bâtiments et des logements (Office fédéral de la statistique ;
étages, usage et époque, sans aucune adresse) ; en Vallée d'Aoste, contours et routes d'OpenStreetMap (ODbL) et hauteurs des modèles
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
Sons de téléphérique va-et-vient (`moteur/sounds/remontees/tph_cabine.wav`, `tph_quai_marche.wav`, `tph_quai_effort.wav`) : extraits de la piste son de la vidéo « Meiringen-Reuti », chaîne Gondelbahn Monde (https://youtu.be/bahA1ftSevs), utilisés avec l'autorisation de l'auteur (découpés, filtrés, mis en boucle ; `outils/sons_tph_reels.py`).

Remontées mécaniques (caractéristiques, machineries, gares et véhicules pris comme référence de modélisation) : données et photos du site https://www.remontees-mecaniques.net, utilisées avec l'autorisation de son responsable (aucune photo ni texte du site dans le dépôt).
Sons de train à crémaillère (`moteur/sounds/trains/prises/train_cremaillere.ogg`, `train_cremaillere_tres_lent.ogg`) : extraits de la piste son d'une vidéo en cabine de conduite, descente du Jungfraujoch, chaîne lorirocks777 (https://youtu.be/XgqSIz25HUw), utilisés avec l'autorisation de l'auteur (découpés, mis en boucle, ramenés à la vitesse de référence).
Sons de traction, de démarrage, de freinage et sifflet des trains (`moteur/sounds/trains/prises/train_traction.ogg`, `train_demarrage.ogg`, `train_freinage.ogg`, `train_sifflet.ogg`) : extraits de la piste son d'une vidéo de la montée de la Kleine Scheidegg au Jungfraujoch, chaîne AKSense - Zurich (https://youtu.be/GtSnut0R_DI), utilisés avec l'autorisation de l'auteur (découpés, filtrés, mis en boucle ; `outils/sons_jungfrau_reels.py`).
Annonce de bord du tricâble de Grindelwald au glacier de l'Eiger (`moteur/sounds/remontees/3s_annonce_eiger.ogg`) : extrait de la piste son d'une vidéo du trajet en cabine, chaîne AKSense - Zurich (https://youtu.be/rExb4ZwZ77A), utilisé avec l'autorisation de l'auteur (découpé, filtré ; même outil).
