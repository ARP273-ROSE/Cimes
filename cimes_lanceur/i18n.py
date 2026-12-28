"""Textes du lanceur de Cimes en français et en anglais, langue détectée automatiquement.

Règles (celles du kit des applications) :
* chaque clé existe dans les deux langues — un test l'exige ;
* les champs de format ({n}, {nom}…) sont les mêmes d'une langue à l'autre,
  sinon le texte lèverait une erreur à l'exécution, chez l'utilisateur ;
* une clé manquante retombe sur l'anglais, puis sur la clé elle-même :
  un texte non traduit est un défaut cosmétique, un bouton vide est une panne.

Ce module ne dépend pas de Qt.
"""
from __future__ import annotations

import os
import re
import sys

LANGUES = ("fr", "en")
_langue = None


def detecter() -> str:
    """Langue d'AFFICHAGE du système (pas celle des formats de date).

    Windows : GetUserDefaultUILanguage (la locale de format peut être
    britannique chez un francophone, et inversement). macOS : la liste
    AppleLanguages des préférences globales, lue sans lancer de commande.
    Linux : variables d'environnement.
    """
    for var in ("LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"):
        val = os.environ.get(var, "")
        if val and val not in ("C", "POSIX") and not val.startswith("C."):
            return "fr" if val.lower().startswith("fr") else "en"
    if sys.platform == "win32":
        try:
            import ctypes
            langid = ctypes.windll.kernel32.GetUserDefaultUILanguage()
            return "fr" if (langid & 0x3FF) == 0x0C else "en"
        except Exception:
            pass
    if sys.platform == "darwin":
        try:
            import plistlib
            from pathlib import Path
            chemin = Path.home() / "Library" / "Preferences" / ".GlobalPreferences.plist"
            with open(chemin, "rb") as f:
                langues = plistlib.load(f).get("AppleLanguages") or []
            if langues:
                return "fr" if str(langues[0]).lower().startswith("fr") else "en"
        except Exception:
            pass
    return "en"


def definir_langue(code: str | None) -> str:
    """Fixe la langue ('fr', 'en', ou None/'auto' pour la détection)."""
    global _langue
    _langue = code if code in LANGUES else detecter()
    return _langue


def langue() -> str:
    return _langue or definir_langue(None)


def tr(cle: str, **champs) -> str:
    textes = TEXTES.get(cle)
    if not textes:
        return cle
    modele = textes.get(langue()) or textes.get("en") or cle
    try:
        texte = modele.format(**champs) if champs else modele
    except (KeyError, IndexError, ValueError):
        texte = modele
    return insecables(texte) if langue() == "fr" else texte


def insecables(texte: str) -> str:
    """Espaces insécables de la typographie française : jamais de « ? » ni de « » » seuls en début de ligne."""
    return re.sub(r" (?=[?!:;»%])|(?<=«) ", "\u00a0", texte)


def pluriel(n: int, cle_un: str, cle_plusieurs: str, **champs) -> str:
    return tr(cle_un if n == 1 else cle_plusieurs, n=n, **champs)


TEXTES: dict[str, dict[str, str]] = {
    # ------------------------------------------------------------------ fenêtre
    "app.sous_titre": {"fr": "Simulateur de domaines skiables", "en": "Ski resort simulator"},
    "app.version": {"fr": "Version {version}", "en": "Version {version}"},
    "pays.FR": {"fr": "France", "en": "France"},
    "pays.CH": {"fr": "Suisse", "en": "Switzerland"},
    "pays.IT": {"fr": "Italie", "en": "Italy"},
    "pays.autre": {"fr": "Autres pays", "en": "Other countries"},
    "pays.et": {"fr": "{un} et {autre}", "en": "{un} and {autre}"},
    "region.alpes_nord": {"fr": "Alpes du Nord", "en": "Northern Alps"},
    "region.massif_central": {"fr": "Massif central", "en": "Massif Central"},
    "region.alpes_suisses": {"fr": "Alpes suisses", "en": "Swiss Alps"},
    "massif.mont_blanc": {"fr": "Mont-Blanc", "en": "Mont Blanc"},
    "massif.chablais": {"fr": "Chablais", "en": "Chablais"},
    "massif.vanoise": {"fr": "Vanoise – Tarentaise", "en": "Vanoise – Tarentaise"},
    "massif.oisans": {"fr": "Oisans", "en": "Oisans"},
    "massif.sancy": {"fr": "Sancy", "en": "Sancy"},
    "massif.cantal": {"fr": "Cantal", "en": "Cantal"},
    "massif.oberland": {"fr": "Oberland bernois", "en": "Bernese Oberland"},
    "massif.valais": {"fr": "Valais", "en": "Valais"},
    "massif.autre": {"fr": "Autres massifs", "en": "Other ranges"},
    "liste.rechercher": {"fr": "Rechercher une station, un village…", "en": "Search a resort or a village…"},
    "liste.toutes": {"fr": "Toutes", "en": "All"},
    "liste.favoris": {"fr": "Mes favoris", "en": "My favourites"},
    "liste.favori": {"fr": "favori", "en": "favourite"},
    "liste.rien": {"fr": "Aucune station trouvée", "en": "No resort found"},
    "liste.pas_de_favori": {"fr": "Pas encore de favori", "en": "No favourite yet"},
    "liste.etat.installe": {"fr": "Décor HD installé", "en": "HD scenery installed"},
    "liste.etat.propose": {"fr": "Décor HD à télécharger", "en": "HD scenery to download"},
    "liste.etat.maj": {"fr": "Nouvelle version du décor HD", "en": "New version of the HD scenery"},
    "liste.etat.cours": {"fr": "Décor HD en cours de téléchargement", "en": "HD scenery downloading"},
    "liste.etat.pause": {"fr": "Décor HD en pause", "en": "HD scenery paused"},
    "liste.etat.attente": {"fr": "Station en cours de téléchargement", "en": "Resort downloading"},
    "liste.etat.refus": {"fr": "Cette station ne s'ouvre pas", "en": "This resort does not open"},
    "favori.ajouter": {"fr": "Ajouter aux favoris", "en": "Add to favourites"},
    "favori.retirer": {"fr": "Retirer des favoris", "en": "Remove from favourites"},
    "stations.titre": {"fr": "Stations", "en": "Resorts"},
    "stations.aucune": {"fr": "Connecté à internet, Cimes télécharge ses stations tout seul.",
                        "en": "When online, Cimes downloads its resorts by itself."},
    "stations.verification": {"fr": "Vérification…", "en": "Checking…"},
    "stations.verification_detail": {"fr": "Vérification de la station, un instant…", "en": "Checking the resort, one moment…"},
    "stations.mises_a_jour": {"fr": "Stations mises à jour : {noms}.", "en": "Resorts updated: {noms}."},
    "stations.echec": {"fr": "{nom} n'a pas pu être téléchargée. Nouvel essai à la prochaine ouverture de Cimes.",
                       "en": "{nom} could not be downloaded. Cimes will try again next time it opens."},
    "vide.liste": {"fr": "Vos stations apparaîtront ici, rangées par pays et massif.",
                   "en": "Your resorts will appear here, sorted by country and range."},
    "vide.titre": {"fr": "Aucune station pour l'instant", "en": "No resort yet"},
    "vide.que_faire": {"fr": "Vérifiez votre connexion, puis rouvrez Cimes. Si vous avez reçu une station (un fichier « .cimes »), "
                             "vous pouvez aussi l'ajouter vous-même.",
                       "en": "Check your connection, then open Cimes again. If someone gave you a resort (a “.cimes” file), "
                             "you can also add it yourself."},
    "vide.ajouter": {"fr": "Ajouter une station…", "en": "Add a resort…"},
    "vide.dossier": {"fr": "Ouvrir le dossier des stations", "en": "Open the resorts folder"},
    "station.resume": {"fr": "{lignes} remontées", "en": "{lignes} lifts"},
    "station.arrive": {"fr": "Téléchargement…", "en": "Downloading…"},
    "station.arrive_detail": {"fr": "Téléchargement de la station : {pourcent} % de {taille} Mo. Elle sera jouable dès la fin.",
                              "en": "Downloading the resort: {pourcent}% of {taille} MB. You can play as soon as it is done."},
    "station.prete": {"fr": "Prête à jouer", "en": "Ready to play"},
    "station.en_partie": {"fr": "Partie en cours", "en": "Now playing"},
    "station.refusee": {"fr": "Ne s'ouvre pas", "en": "Does not open"},
    "station.refusee_detail": {"fr": "Cette station ne peut pas être ouverte.", "en": "This resort cannot be opened."},
    "bouton.lancer": {"fr": "Jouer", "en": "Play"},
    "bouton.en_partie": {"fr": "Partie en cours", "en": "Now playing"},
    "bouton.verification": {"fr": "Vérification…", "en": "Checking…"},
    "bouton.arrive": {"fr": "Téléchargement…", "en": "Downloading…"},
    "chiffre.altitudes": {"fr": "{mini} – {maxi} m", "en": "{mini} – {maxi} m"},
    "chiffre.altitudes.legende": {"fr": "Altitudes du relief", "en": "Terrain altitudes"},
    "chiffre.etendue": {"fr": "{l} × {h} km", "en": "{l} × {h} km"},
    "chiffre.etendue.legende": {"fr": "Territoire à explorer", "en": "Area to explore"},
    # ------------------------------------------------------------------ décors haute définition
    "decor.titre": {"fr": "Décor haute définition", "en": "High-definition scenery"},
    "decor.role": {"fr": "La vraie montagne vue d'avion et un relief précis au mètre : bien plus beau. Facultatif, la station se joue sans.",
                   "en": "The real mountain seen from the air, with terrain accurate to the metre: far better looking. Optional, the resort plays without it."},
    "decor.aucun": {"fr": "Pas encore proposé pour cette station.", "en": "Not available yet for this resort."},
    "decor.recherche": {"fr": "Recherche en ligne…", "en": "Looking online…"},
    "decor.injoignable": {"fr": "Pas de réponse du site de téléchargement. Vérifiez votre connexion.",
                          "en": "No answer from the download site. Check your connection."},
    "decor.reessayer": {"fr": "Réessayer", "en": "Try again"},
    "decor.propose": {"fr": "{taille} Go à télécharger.", "en": "{taille} GB to download."},
    "decor.installe": {"fr": "Installé, il occupe {taille} Go. La station s'affiche en haute définition.",
                       "en": "Installed, using {taille} GB. The resort is shown in high definition."},
    "decor.telechargement": {"fr": "{pourcent} % reçus ({fait} sur {total} Go).", "en": "{pourcent}% received ({fait} of {total} GB)."},
    "decor.verification": {"fr": "Tout est reçu : vérification…", "en": "All received: checking…"},
    "decor.pose": {"fr": "Tout est reçu : installation…", "en": "All received: installing…"},
    "decor.pret": {"fr": "Décor HD installé : il servira à la prochaine partie.",
                   "en": "HD scenery installed: it will be used next time you play."},
    "decor.perime": {"fr": "Une version plus récente est en ligne ({taille} Go).", "en": "A newer version is online ({taille} GB)."},
    "decor.mettre_a_jour": {"fr": "Mettre à jour", "en": "Update"},
    "decor.maj_auto": {"fr": "Mise à jour du décor HD : {noms}…", "en": "Updating the HD scenery: {noms}…"},
    "decor.pose_en_cours": {"fr": "Le décor HD de cette station s'installe : encore un instant.",
                            "en": "This resort's HD scenery is being installed: one more moment."},
    "decor.telecharger": {"fr": "Télécharger", "en": "Download"},
    "decor.annuler": {"fr": "Mettre en pause", "en": "Pause"},
    "decor.commence": {"fr": "En pause : {pourcent} % déjà reçus ({fait} sur {total} Go).",
                       "en": "Paused: {pourcent}% already received ({fait} of {total} GB)."},
    "decor.reprendre": {"fr": "Reprendre", "en": "Resume"},
    "decor.abandonner": {"fr": "Abandonner", "en": "Discard"},
    "decor.abandon.titre": {"fr": "Abandonner ce téléchargement ?", "en": "Discard this download?"},
    "decor.abandon.texte": {"fr": "{taille} Go déjà reçus pour « {nom} » seront effacés du disque.",
                            "en": "{taille} GB already received for “{nom}” will be deleted from the disk."},
    "decor.abandon.oui": {"fr": "Effacer", "en": "Delete"},
    "decor.en_pause": {"fr": "En pause : ce qui est reçu est gardé, même si vous fermez Cimes.",
                       "en": "Paused: what was received is kept, even if you close Cimes."},
    "decor.supprimer": {"fr": "Supprimer", "en": "Remove"},
    "decor.supprimer.titre": {"fr": "Supprimer le décor HD de « {nom} » ?", "en": "Remove the HD scenery of “{nom}”?"},
    "decor.supprimer.oui": {"fr": "Supprimer", "en": "Remove"},
    "decor.confirmer_suppression": {"fr": "Vous récupérez {taille} Go. La station reste jouable, et le décor pourra être téléchargé de nouveau.",
                                    "en": "You get {taille} GB back. The resort can still be played, and the scenery can be downloaded again."},
    "decor.suppression_file": {"fr": "Le téléchargement de tous les décors s'arrêtera aussi : sinon celui-ci reviendrait.",
                               "en": "Downloading all the scenery will stop too: otherwise this one would come back."},
    "decor.probleme": {"fr": "Le décor HD n'a pas pu être installé", "en": "The HD scenery could not be installed"},
    "decor.place": {"fr": "Pas assez de place sur le disque", "en": "Not enough disk space"},
    "tous.titre": {"fr": "Tous les décors HD", "en": "All HD scenery"},
    "tous.recherche": {"fr": "Recherche en ligne…", "en": "Looking online…"},
    "tous.injoignable": {"fr": "Pas de réponse du site de téléchargement.", "en": "No answer from the download site."},
    "tous.aucun": {"fr": "Aucun décor proposé pour l'instant.", "en": "No scenery available yet."},
    "tous.telecharger": {"fr": "Tout télécharger", "en": "Download all"},
    "tous.reprendre": {"fr": "Tout reprendre", "en": "Resume all"},
    "tous.pause": {"fr": "Tout mettre en pause", "en": "Pause all"},
    "tous.premier": {"fr": "Télécharger en premier", "en": "Download first"},
    "tous.etat": {"fr": "{poses} sur {nombre} installés, reste {reste} Go.", "en": "{poses} of {nombre} installed, {reste} GB left."},
    "tous.en_cours": {"fr": "En cours : {nom}.", "en": "Now: {nom}."},
    "tous.temps": {"fr": " Encore {duree} environ.", "en": " About {duree} left."},
    "tous.attente": {"fr": "En attente de la connexion : la suite repartira seule.",
                     "en": "Waiting for the connection: it will carry on by itself."},
    "tous.installes": {"fr": "Les {nombre} décors sont installés.", "en": "All {nombre} are installed."},
    "tous.fini": {"fr": "Tous les décors HD sont installés.", "en": "All HD scenery is installed."},
    "tous.coupure": {"fr": "Connexion coupée : ce qui est reçu est gardé, nouvel essai dans une minute.",
                     "en": "Connection lost: what was received is kept, trying again in one minute."},
    "tous.echecs": {"fr": "Décors HD non installés : {nombre}. Cliquez sur « Tout reprendre » pour réessayer.",
                    "en": "HD scenery not installed: {nombre}. Click “Resume all” to try again."},
    "tous.place": {"fr": "Il faut {faut} Go libres pour tous les décors, et il en reste {libre}. Faites de la place, ou "
                         "choisissez les stations une par une.",
                   "en": "All the scenery needs {faut} GB of free space, and {libre} GB are left. Make some room, or "
                         "pick the resorts one by one."},
    "tous.confirmer.titre": {"fr": "Télécharger les décors HD manquants ({nombre}) ?", "en": "Download the missing HD scenery ({nombre})?"},
    "tous.confirmer": {"fr": "{taille} Go à recevoir, un décor après l'autre.\n\n"
                             "Vous pouvez jouer, mettre en pause ou fermer Cimes : la suite reprendra à la réouverture.",
                       "en": "{taille} GB to receive, one after the other.\n\n"
                             "You can play, pause or close Cimes: it carries on when you open it again."},
    "tous.confirmer.oui": {"fr": "Télécharger", "en": "Download"},
    "decor.erreur.reseau": {"fr": "La connexion est coupée. Ce qui est reçu est gardé : cliquez sur « Reprendre » quand vous voulez.",
                            "en": "The connection was lost. What was received is kept: click “Resume” whenever you like."},
    "decor.erreur.place": {"fr": "Pas assez de place sur le disque : il faut deux fois la taille du décor, le temps de l'installer.",
                           "en": "Not enough disk space: twice the size of the scenery is needed while it is being installed."},
    "decor.erreur.empreinte": {"fr": "Le décor reçu est abîmé, même après un second essai. Réessayez plus tard ; "
                                     "la station se joue sans lui.",
                               "en": "The scenery received is damaged, even after a second attempt. Try again later; "
                                     "the resort plays without it."},
    "decor.erreur.archive": {"fr": "Ce décor a été mal publié : le défaut vient de nous, pas de votre ordinateur. "
                                   "La station se joue sans lui.",
                             "en": "This scenery was published incorrectly: the fault is ours, not your computer's. "
                                   "The resort plays without it."},
    "decor.erreur.occupe": {"fr": "Une autre fenêtre de Cimes télécharge déjà un décor. Fermez-la, puis réessayez.",
                            "en": "Another Cimes window is already downloading scenery. Close it, then try again."},
    "decor.erreur.pose": {"fr": "Le décor est téléchargé, mais ses fichiers sont utilisés par un autre programme. Fermez "
                                "le jeu, puis réessayez : rien ne sera téléchargé deux fois.",
                          "en": "The scenery is downloaded, but its files are in use by another program. Close the "
                                "game, then try again: nothing will be downloaded twice."},
    # ------------------------------------------------------------------ détails et sources
    "detail.titre": {"fr": "Détails et sources", "en": "Details and sources"},
    "detail.version": {"fr": "Version des données", "en": "Data version"},
    "detail.lignes": {"fr": "Remontées", "en": "Lifts"},
    "detail.pylones": {"fr": "Pylônes", "en": "Towers"},
    "detail.vehicules": {"fr": "Cabines, sièges et perches", "en": "Cabins, chairs and tows"},
    "detail.relief": {"fr": "Relief de base", "en": "Base terrain"},
    "detail.relief.valeur": {"fr": "{nx} × {nz} points, un tous les {pas} m", "en": "{nx} × {nz} points, one every {pas} m"},
    "detail.taille": {"fr": "Taille du fichier", "en": "File size"},
    "detail.signature": {"fr": "Authenticité", "en": "Authenticity"},
    "detail.signe": {"fr": "Signature vérifiée : ce fichier est bien celui que nous avons publié.",
                     "en": "Signature verified: this file is the one we published."},
    "detail.non_signe": {"fr": "Station non signée, acceptée en mode développement seulement.",
                         "en": "Unsigned resort, accepted in development mode only."},
    "detail.refusees": {"fr": "Remontées écartées", "en": "Lifts left out"},
    "detail.sources": {"fr": "Sources des données", "en": "Data sources"},
    "detail.fichier": {"fr": "Fichier : {chemin}", "en": "File: {chemin}"},
    "unite.mo": {"fr": "{n} Mo", "en": "{n} MB"},
    # ------------------------------------------------------------------ mon ordinateur
    "machine.titre": {"fr": "Mon ordinateur", "en": "My computer"},
    "machine.resume": {"fr": "Relevé : {systeme}, {fils} fils d'exécution dont {calcul} pour le jeu, {memoire}, processeur {niveau}.",
                       "en": "Readings: {systeme}, {fils} threads of which {calcul} for the game, {memoire}, processor {niveau}."},
    "machine.memoire": {"fr": "{n} Go de mémoire", "en": "{n} GB of memory"},
    "machine.memoire.inconnue": {"fr": "mémoire inconnue", "en": "memory unknown"},
    "machine.classe.0": {"fr": "Ordinateur modeste : le jeu démarre avec moins de détails, pour rester fluide.",
                         "en": "Modest computer: the game starts with fewer details, to stay smooth."},
    "machine.classe.1": {"fr": "Ordinateur moyen : le jeu démarre avec un niveau de détail intermédiaire.",
                         "en": "Average computer: the game starts with a medium level of detail."},
    "machine.classe.2": {"fr": "Ordinateur puissant : le jeu démarre avec tous les détails.",
                         "en": "Powerful computer: the game starts with every detail."},
    "machine.inconnue": {"fr": "Cet ordinateur n'a pas encore pu être examiné.", "en": "This computer could not be examined yet."},
    # ------------------------------------------------------------------ erreurs du cœur
    "erreur.jeu": {"fr": "Le jeu ne peut pas démarrer", "en": "The game cannot start"},
    "erreur.outil_absent": {"fr": "Il manque un fichier à Cimes. Réinstallez l'application.",
                            "en": "A Cimes file is missing. Reinstall the application."},
    "erreur.delai": {"fr": "La vérification a pris trop de temps. Réessayez avec « Actualiser », menu Mes stations.",
                     "en": "Checking took too long. Try “Refresh”, in the My resorts menu."},
    "erreur.es": {"fr": "Fichier introuvable ou illisible.", "en": "File missing or unreadable."},
    "erreur.format": {"fr": "Ce fichier n'est pas une station, ou il est fait pour une autre version de Cimes.",
                      "en": "This file is not a resort, or it was made for another version of Cimes."},
    "erreur.tronque": {"fr": "Le fichier est incomplet. Téléchargez-le de nouveau.", "en": "The file is incomplete. Download it again."},
    "erreur.limite": {"fr": "Le fichier est trop gros pour être une station.", "en": "The file is too large to be a resort."},
    "erreur.empreinte": {"fr": "Le fichier est abîmé. Téléchargez-le de nouveau.", "en": "The file is damaged. Download it again."},
    "erreur.non_signe": {"fr": "Rien ne prouve d'où vient ce fichier (il n'est pas signé) : par sécurité, il est refusé.",
                         "en": "Nothing proves where this file comes from (it is not signed): for safety, it is rejected."},
    "erreur.signature": {"fr": "Ce fichier a été modifié ou ne vient pas de nous (sa signature est fausse) : par sécurité, il est refusé.",
                         "en": "This file was altered or does not come from us (its signature is wrong): for safety, it is rejected."},
    "erreur.valeur": {"fr": "Le fichier contient une valeur impossible.", "en": "The file contains an impossible value."},
    "erreur.donnees_moteur": {"fr": "Les données en trois dimensions de cette station sont illisibles.",
                              "en": "This resort's three-dimensional data cannot be read."},
    "erreur.ordre_chargement": {"fr": "Le jeu a lu la station avant de l'avoir vérifiée. Signalez-nous ce problème, menu Aide.",
                                "en": "The game read the resort before checking it. Please report this problem, in the Help menu."},
    "erreur.json": {"fr": "La description de la station est illisible.", "en": "The resort description cannot be read."},
    "erreur.moteur_absent": {"fr": "Le programme du jeu (moteur 3D) est absent. Réinstallez l'application.",
                             "en": "The game program (3D engine) is missing. Reinstall the application."},
    "erreur.moteur_echec": {"fr": "Le système ou votre antivirus l'a peut-être bloqué. Réessayez, puis réinstallez l'application si cela continue.",
                            "en": "Your system or antivirus may have blocked it. Try again, then reinstall the application if it continues."},
    "erreur.station_sans_3d": {"fr": "Cette station est authentique, mais elle ne contient pas encore son relief et ses remontées en trois dimensions.",
                               "en": "This resort is genuine, but it does not contain its three-dimensional terrain and lifts yet."},
    "etat.moteur_lance": {"fr": "Partie en cours : {nom}", "en": "Now playing: {nom}"},
    "etat.moteur_fini": {"fr": "Partie terminée.", "en": "Game closed."},
    "etat.moteur_plante": {"fr": "Le jeu s'est arrêté tout seul (code {code}).", "en": "The game stopped by itself (code {code})."},
    "incident.texte": {"fr": "Le jeu s'est arrêté tout seul (code {code}). Vous pouvez relancer la station ; si cela recommence, signalez-le.",
                       "en": "The game stopped by itself (code {code}). You can start the resort again; if it happens again, report it."},
    "incident.signaler": {"fr": "Signaler…", "en": "Report…"},
    # ------------------------------------------------------------------ menus
    "menu.jouer": {"fr": "&Jouer", "en": "&Play"},
    "menu.lancer": {"fr": "&Jouer à la station choisie", "en": "&Play the selected resort"},
    "menu.quitter": {"fr": "&Quitter Cimes", "en": "&Quit Cimes"},
    "menu.stations": {"fr": "&Mes stations", "en": "&My resorts"},
    "menu.rechercher": {"fr": "&Rechercher une station", "en": "&Search a resort"},
    "menu.favori": {"fr": "Ajouter aux &favoris", "en": "Add to &favourites"},
    "menu.favori_retirer": {"fr": "Retirer des &favoris", "en": "Remove from &favourites"},
    "menu.ajouter": {"fr": "&Ajouter une station reçue…", "en": "&Add a resort you received…"},
    "menu.dossier": {"fr": "&Ouvrir le dossier des stations", "en": "&Open the resorts folder"},
    "menu.actualiser": {"fr": "A&ctualiser", "en": "&Refresh"},
    "menu.tous": {"fr": "&Télécharger tous les décors HD", "en": "&Download all HD scenery"},
    "menu.tous_reprendre": {"fr": "&Reprendre le téléchargement des décors HD", "en": "&Resume the HD scenery downloads"},
    "menu.tous_pause": {"fr": "Mettre en &pause les décors HD", "en": "&Pause the HD scenery downloads"},
    "menu.reglages": {"fr": "&Réglages", "en": "&Settings"},
    "menu.langue": {"fr": "&Langue", "en": "&Language"},
    "menu.langue.auto": {"fr": "Comme le système", "en": "Same as the system"},
    "menu.langue.fr": {"fr": "Français", "en": "Français"},
    "menu.langue.en": {"fr": "English", "en": "English"},
    "menu.apparence": {"fr": "&Apparence", "en": "&Appearance"},
    "menu.apparence.auto": {"fr": "Comme le système", "en": "Same as the system"},
    "menu.apparence.clair": {"fr": "Claire", "en": "Light"},
    "menu.apparence.sombre": {"fr": "Sombre", "en": "Dark"},
    "menu.rapports": {"fr": "&Envoyer un rapport en cas de plantage", "en": "Send a report after a &crash"},
    "menu.ordinateur": {"fr": "&Mon ordinateur…", "en": "My &computer…"},
    "menu.developpeurs": {"fr": "Pour les &développeurs", "en": "For &developers"},
    "menu.developpement": {"fr": "Accepter les stations &non signées", "en": "Accept &unsigned resorts"},
    "menu.aide": {"fr": "&Aide", "en": "&Help"},
    "menu.manuel": {"fr": "&Mode d'emploi", "en": "&Manual"},
    "menu.signaler": {"fr": "&Signaler un problème…", "en": "&Report a problem…"},
    "menu.maj": {"fr": "&Rechercher une mise à jour", "en": "&Check for updates"},
    "menu.a_propos": {"fr": "À &propos de Cimes", "en": "&About Cimes"},
    # ------------------------------------------------------------------ boîtes de dialogue
    "a_propos.titre": {"fr": "Cimes {version}", "en": "Cimes {version}"},
    "a_propos.texte": {
        "fr": "Simulateur de domaines skiables : de vraies stations, leur relief et leurs remontées.<br><br>"
              "Logiciel libre et gratuit, licence MIT. "
              "<a href='https://github.com/ARP273-ROSE/Cimes'>Page du projet</a><br><br>"
              "Cartes : © les contributeurs d'OpenStreetMap, IGN, swisstopo. Les sources exactes de chaque station sont dans "
              "« Détails et sources ».<br>Affichage : Godot. Police : Source Sans 3 (licence OFL).",
        "en": "Ski resort simulator: real resorts, with their terrain and their lifts.<br><br>"
              "Free and open-source software, MIT licence. "
              "<a href='https://github.com/ARP273-ROSE/Cimes'>Project page</a><br><br>"
              "Maps: © OpenStreetMap contributors, IGN, swisstopo. The exact sources of each resort are under "
              "“Details and sources”.<br>Rendering: Godot. Typeface: Source Sans 3 (OFL licence)."},
    "manuel.titre": {"fr": "Mode d'emploi", "en": "Manual"},
    "manuel.absent": {"fr": "Le navigateur n'a pas pu s'ouvrir. Le mode d'emploi est à cette adresse :\n{adresse}",
                      "en": "The browser could not be opened. The manual is at this address:\n{adresse}"},
    "ajouter.titre": {"fr": "Ajouter une station", "en": "Add a resort"},
    "ajouter.filtre": {"fr": "Stations Cimes (*.cimes)", "en": "Cimes resorts (*.cimes)"},
    "ajouter.refuse": {"fr": "Cette station n'a pas été ajoutée", "en": "This resort was not added"},
    "ajouter.fait": {"fr": "Station ajoutée : {nom}", "en": "Resort added: {nom}"},
    "ajouter.echec": {"fr": "Le fichier n'a pas pu être copié dans le dossier des stations. Le disque est peut-être plein ou protégé.",
                      "en": "The file could not be copied to the resorts folder. The disk may be full or protected."},
    "accord.titre": {"fr": "Aider à améliorer Cimes ?", "en": "Help improve Cimes?"},
    "accord.texte": {"fr": "Si le jeu plante, Cimes peut nous envoyer un rapport technique : version, système, trace de l'erreur. "
                           "Aucun fichier personnel.\n\nCe choix se change quand vous voulez dans le menu Réglages.",
                     "en": "If the game crashes, Cimes can send us a technical report: version, system, error trace. "
                           "No personal file.\n\nYou can change this at any time in the Settings menu."},
    "accord.oui": {"fr": "Envoyer les rapports", "en": "Send reports"},
    "accord.non": {"fr": "Non merci", "en": "No thanks"},
    "dlg.annuler": {"fr": "Annuler", "en": "Cancel"},
    "dlg.fermer": {"fr": "Fermer", "en": "Close"},
    "dlg.details": {"fr": "Détail technique", "en": "Technical detail"},
    "demarrage.echec": {"fr": "Cimes n'a pas pu démarrer.\n\n{erreur}\n\nJournal : {chemin}",
                        "en": "Cimes could not start.\n\n{erreur}\n\nLog: {chemin}"},
    "maj.titre": {"fr": "Mise à jour de Cimes", "en": "Cimes update"},
    "maj.recherche": {"fr": "Recherche d'une mise à jour…", "en": "Checking for updates…"},
    "maj.a_jour.titre": {"fr": "Cimes est à jour", "en": "Cimes is up to date"},
    "maj.a_jour": {"fr": "Vous avez la dernière version : {version}.", "en": "You have the latest version: {version}."},
    "maj.dispo": {"fr": "Cimes {nouvelle} est disponible. Vous avez la version {version}.",
                  "en": "Cimes {nouvelle} is available. You have version {version}."},
    "maj.nouveautes": {"fr": "Nouveautés", "en": "What's new"},
    "maj.nouveautes.titre": {"fr": "Nouveautés de Cimes {version}", "en": "What's new in Cimes {version}"},
    "maj.installer": {"fr": "Installer", "en": "Install"},
    "maj.non_verifiee.titre": {"fr": "Impossible de chercher une mise à jour", "en": "Could not check for updates"},
    "maj.non_verifiee": {
        "fr": "Vous avez Cimes {version}, mais nous ne savons pas s'il existe plus récent.\n\nVérifiez votre connexion, ou ouvrez la page de téléchargement.",
        "en": "You have Cimes {version}, but we cannot tell whether a newer one exists.\n\nCheck your connection, or open the download page."},
    "maj.page": {"fr": "Ouvrir la page de téléchargement", "en": "Open the download page"},
    "maj.plus_tard": {"fr": "Plus tard", "en": "Later"},
    "maj.telechargement": {"fr": "Téléchargement et vérification. Cimes redémarrera tout seul.",
                           "en": "Downloading and checking. Cimes will restart by itself."},
    "maj.verrou": {"fr": "Un fichier est en cours d'utilisation. Fermez le jeu, puis recommencez.",
                   "en": "A file is in use. Close the game, then try again."},
    "maj.echec.titre": {"fr": "La mise à jour a échoué", "en": "The update failed"},
    "maj.echec": {"fr": "Votre version actuelle est toujours là et fonctionne. Réessayez plus tard.",
                  "en": "Your current version is still there and working. Try again later."},
    "maj.redemarre.titre": {"fr": "Mise à jour installée", "en": "Update installed"},
    "maj.redemarre": {"fr": "Cimes va redémarrer.", "en": "Cimes will restart."},
    "signal.titre": {"fr": "Signaler un problème", "en": "Report a problem"},
    "signal.invite": {"fr": "Que s'est-il passé ? Dans quelle station, à quel endroit ?", "en": "What happened? In which resort, and where?"},
    "signal.exemple": {"fr": "Exemple : aux Portes du Soleil, le jeu s'arrête quand je monte dans la télécabine.",
                       "en": "Example: in Les Portes du Soleil, the game stops when I board the gondola."},
    "signal.note": {"fr": "Partent avec votre texte : la version de Cimes, le système et la liste des stations. Aucun fichier personnel.",
                    "en": "Sent with your text: the Cimes version, the system and the list of resorts. No personal file."},
    "signal.envoyer": {"fr": "Envoyer", "en": "Send"},
    "signal.merci": {"fr": "Merci !", "en": "Thank you!"},
    "signal.parti": {"fr": "Votre message est envoyé.", "en": "Your message has been sent."},
    "signal.local": {"fr": "Le message n'a pas pu partir. Il est enregistré ici :\n{chemin}",
                     "en": "The message could not be sent. It is saved here:\n{chemin}"},
}
