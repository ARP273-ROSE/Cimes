# Essai Windows 13 — 2026-12-06b (lanceur « 3 - Tignes de jour »), serveurs.cfg

Zip vérifié : SHA-256 commence par 5ef2b672a33194b4. Le contenu de serveurs.cfg n'est pas recopié ici ; les journaux sont expurgés des chemins personnels et des adresses (`<adresse>`). Journaux A/B/C = sortie d'erreur + sortie standard. 0 ligne ERROR ou erreur de script dans les trois.

## A) serveurs.cfg en place
- MESURE d'une minute : `[Relevé] envoi au point de collecte : fait (200)`.
  - principal 4,79 / 7,02 / 8,2 ms, skieurs_pistes 1,66 ms.
- MULTIJOUEUR (A1) : le panneau s'ouvre avec l'état « Hors réseau » et le message « Aucun autre salon ouvert pour l'instant ». Pas d'erreur, aucun salon créé, panneau refermé.
- **Incident** (A0) : au premier lancement, les clics sur les boutons et la touche Z restaient sans effet, alors que les infobulles de survol s'affichaient.
  - Aucune alternance de premier plan dans le journal, aucune touche ni bouton coincé côté Windows.
  - **Une frappe d'Échap a tout débloqué**. Le clic suivant sur CARTE a marché, puis MESURE a démarré normalement.
  - Cela ressemble à un panneau ou une fenêtre modale invisible qui capte les clics, et que Échap ferme.
  - Contexte : la fenêtre du jeu s'ouvre à (1109,549)-(2731,1505), donc déborde à droite et en bas d'un écran de 2560x1440 (session à distance en cours ; le jeu, lui, voit un écran 3840x2160). Je l'avais déplacée par programme avant le premier clic.
  - Je ne l'ai pas revu aux lancements B et C, faits dans les mêmes conditions. C'est peut-être la même cause que le gel de l'essai 11.

## B) serveurs.cfg renommé en .off
- Le jeu démarre et se joue normalement : la carte s'ouvre (B0) et les boutons répondent.
- MESURE : le journal dit `[Relevé] pas de point de collecte réglé : relevé gardé sur la machine`.
  - Je n'ai **pas vu à l'écran** le message « Relevé de fluidité gardé sur cette machine ». Mes captures ont démarré environ 7 s après la fin de la mesure ; il a pu disparaître avant. Le bouton affiche « MESURE… » pendant l'enregistrement.
- MULTIJOUEUR sans relais (B1) :
  - titre « Adresse du relais à régler » ;
  - champ « Relais » vide, avec le texte indicatif `wss://…/reseau` ;
  - CRÉER UN SALON reste actif ;
  - la ligne « Recherche des salons ouverts… » ne change pas au bout de 7 s. Elle tourne dans le vide sans relais ; un message « pas de relais réglé » serait plus clair.
  - Fermé avec FERMER (B2). Attention : FERMER descend de ~32 px quand le champ Relais est affiché.
- Journal : 0 ERROR, 0 erreur de script. Le fichier a été remis en place ensuite.

## C) collecte en clair (`http://exemple.org/c`), relais inchangé
- Le journal dit bien `[Serveurs] adresse « collecte » refusée (liaison chiffrée exigée)`. La ligne est sur la **sortie standard**, pas sur la sortie d'erreur, contrairement aux lignes `[Relevé]`.
- La mesure reste sur la machine : `[Relevé] pas de point de collecte réglé : relevé gardé sur la machine`. Aucun envoi.
- Captures toutes les 0,6 s autour de la fin de la mesure (C1) : là non plus, pas de message « gardé sur cette machine » visible. Seule l'infobulle de MESURE s'affiche, puisque la souris est restée dessus.
- Le fichier d'origine est remis : son empreinte est identique à celle du zip.
