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
        return modele.format(**champs) if champs else modele
    except (KeyError, IndexError, ValueError):
        return modele


def pluriel(n: int, cle_un: str, cle_plusieurs: str, **champs) -> str:
    return tr(cle_un if n == 1 else cle_plusieurs, n=n, **champs)


TEXTES: dict[str, dict[str, str]] = {
    # ------------------------------------------------------------------ fenêtre
    "app.sous_titre": {"fr": "Simulateur de domaines skiables", "en": "Ski resort simulator"},
    "stations.titre": {"fr": "Stations", "en": "Resorts"},
    "stations.aucune": {"fr": "Aucune station installée.\nAjoutez un paquet de station (fichier .cimes) par le menu Fichier.",
                        "en": "No resort installed.\nAdd a resort package (.cimes file) from the File menu."},
    "stations.verification": {"fr": "Vérification…", "en": "Checking…"},
    "app.nom": {"fr": "Cimes", "en": "Cimes"},
    "decor.aucun": {"fr": "Décor haute définition : pas encore proposé pour cette station.",
                    "en": "High-definition scenery: not available yet for this resort."},
    "decor.recherche": {"fr": "Décor haute définition : lecture de la liste en ligne…",
                        "en": "High-definition scenery: reading the online list…"},
    "decor.injoignable": {"fr": "Décor haute définition : la liste en ligne n'a pas pu être lue (connexion ?).",
                          "en": "High-definition scenery: the online list could not be read (connection?)."},
    "decor.reessayer": {"fr": "Réessayer", "en": "Try again"},
    "decor.propose": {"fr": "Décor haute définition (relief au mètre, photo aérienne) : {taille} Go à télécharger.",
                      "en": "High-definition scenery (1 m terrain, aerial photo): {taille} GB to download."},
    "decor.installe": {"fr": "Décor haute définition installé ({taille} Go).",
                       "en": "High-definition scenery installed ({taille} GB)."},
    "decor.telechargement": {"fr": "Décor haute définition : {pourcent} % ({fait} / {total} Go)",
                             "en": "High-definition scenery: {pourcent}% ({fait} / {total} GB)"},
    "decor.verification": {"fr": "Décor haute définition : vérification…", "en": "High-definition scenery: checking…"},
    "decor.pose": {"fr": "Décor haute définition : installation…", "en": "High-definition scenery: installing…"},
    "decor.pret": {"fr": "Décor haute définition installé : il servira au prochain lancement de la station.",
                   "en": "High-definition scenery installed: it will be used the next time the resort starts."},
    "decor.perime": {"fr": "Décor haute définition : une nouvelle version est en ligne ({taille} Go à télécharger).",
                     "en": "High-definition scenery: a new version is online ({taille} GB to download)."},
    "decor.mettre_a_jour": {"fr": "Mettre à jour le décor HD", "en": "Update HD scenery"},
    "stations.mises_a_jour": {"fr": "Stations mises à jour : {noms}.", "en": "Resorts updated: {noms}."},
    "decor.maj_auto": {"fr": "Mise à jour du décor haute définition : {noms}…",
                       "en": "Updating high-definition scenery: {noms}…"},
    "decor.pose_en_cours": {"fr": "Décor haute définition en cours d'installation : un instant.",
                            "en": "High-definition scenery is being installed: one moment."},
    "decor.perimes": {"fr": "Nouveau décor haute définition disponible : {noms}.",
                      "en": "New high-definition scenery available: {noms}."},
    "decor.telecharger": {"fr": "Télécharger le décor HD", "en": "Download HD scenery"},
    "decor.annuler": {"fr": "Mettre en pause", "en": "Pause"},
    "decor.commence": {"fr": "Décor haute définition : {pourcent} % déjà reçus ({fait} / {total} Go), gardés sur le disque.",
                       "en": "High-definition scenery: {pourcent}% already received ({fait} / {total} GB), kept on disk."},
    "decor.reprendre": {"fr": "Reprendre le téléchargement", "en": "Resume download"},
    "decor.en_pause": {"fr": "Téléchargement en pause : ce qui est reçu est gardé, même si vous fermez Cimes.",
                       "en": "Download paused: what was received is kept, even if you close Cimes."},
    "decor.supprimer": {"fr": "Supprimer le décor HD", "en": "Remove HD scenery"},
    "decor.confirmer_suppression": {"fr": "Supprimer le décor haute définition de « {nom} » ?\nIl pourra être retéléchargé.",
                                    "en": "Remove the high-definition scenery of “{nom}”?\nIt can be downloaded again."},
    "tous.telecharger": {"fr": "Télécharger tous les décors HD", "en": "Download all HD scenery"},
    "tous.reprendre": {"fr": "Reprendre tous les décors", "en": "Resume all scenery"},
    "tous.pause": {"fr": "Tout mettre en pause", "en": "Pause all"},
    "tous.premier": {"fr": "Télécharger en premier", "en": "Download first"},
    "tous.etat": {"fr": "Décors HD : {poses} sur {nombre} installés, {reste} Go restants.",
                  "en": "HD scenery: {poses} of {nombre} installed, {reste} GB left."},
    "tous.en_cours": {"fr": "En cours : {nom}.", "en": "Now: {nom}."},
    "tous.temps": {"fr": " Encore {duree} environ pour tout.", "en": " About {duree} left for everything."},
    "tous.attente": {"fr": "En attente de la connexion : la suite repartira seule.",
                     "en": "Waiting for the connection: it will carry on by itself."},
    "tous.installes": {"fr": "Tous les décors HD sont installés ({nombre}).", "en": "All HD scenery is installed ({nombre})."},
    "tous.fini": {"fr": "Tous les décors HD sont installés.", "en": "All HD scenery is installed."},
    "tous.coupure": {"fr": "Connexion coupée : ce qui est reçu est gardé, nouvel essai dans une minute.",
                     "en": "Connection lost: what was received is kept, trying again in one minute."},
    "tous.echecs": {"fr": "{nombre} décor(s) n'ont pas pu être installés. « Reprendre tous les décors » pour réessayer.",
                    "en": "{nombre} scenery download(s) could not be installed. Use “Resume all scenery” to try again."},
    "tous.place": {"fr": "Il faut {faut} Go libres pour tous les décors, et il en reste {libre}. Faites de la place, ou "
                         "choisissez les stations une par une.",
                   "en": "All the scenery needs {faut} GB of free space, and {libre} GB are left. Make some room, or "
                         "pick the stations one by one."},
    "tous.confirmer": {"fr": "Télécharger {nombre} décors, {taille} Go en tout ?\n\nIls arrivent l'un après l'autre. "
                             "Vous pouvez jouer, mettre en pause ou fermer Cimes : la suite reprendra à la réouverture.",
                       "en": "Download {nombre} scenery packs, {taille} GB in all?\n\nThey arrive one after the other. "
                             "You can play, pause or close Cimes: it carries on when you open it again."},
    "decor.erreur.reseau": {"fr": "La connexion est coupée. Ce qui est reçu est gardé : cliquez sur « Reprendre » quand vous voulez.",
                            "en": "The connection was lost. What was received is kept: click “Resume” whenever you like."},
    "decor.erreur.place": {"fr": "Pas assez de place sur le disque pour ce décor (il en faut deux fois sa taille).",
                           "en": "Not enough disk space for this scenery (twice its size is needed)."},
    "decor.erreur.empreinte": {"fr": "Le décor reçu est abîmé, même après un second essai. Réessayez plus tard ; "
                                     "le jeu marche sans lui.",
                               "en": "The scenery received is damaged, even after a second attempt. Try again later; "
                                     "the game works without it."},
    "decor.erreur.archive": {"fr": "Ce décor a été mal publié : le défaut vient de nous, pas de votre ordinateur. "
                                   "Le jeu marche sans lui.",
                             "en": "This scenery was published incorrectly: the fault is ours, not your computer's. "
                                   "The game works without it."},
    "decor.erreur.occupe": {"fr": "Une autre fenêtre de Cimes télécharge déjà un décor. Fermez-la, puis réessayez.",
                            "en": "Another Cimes window is already downloading scenery. Close it, then try again."},
    "decor.erreur.pose": {"fr": "Le décor est téléchargé, mais ses fichiers sont utilisés par un autre programme. Fermez "
                                "le jeu, puis réessayez : rien ne sera retéléchargé.",
                          "en": "The scenery is downloaded, but its files are in use by another program. Close the "
                                "game, then try again: nothing will be downloaded twice."},
    "station.refusee": {"fr": "Paquet refusé", "en": "Package rejected"},
    "station.resume": {"fr": "{lignes} remontées · version {version}", "en": "{lignes} lifts · version {version}"},
    "detail.choisir": {"fr": "Choisissez une station dans la liste.", "en": "Pick a resort in the list."},
    "detail.pays": {"fr": "Pays", "en": "Country"},
    "detail.version": {"fr": "Version des données", "en": "Data version"},
    "detail.lignes": {"fr": "Remontées", "en": "Lifts"},
    "detail.pylones": {"fr": "Pylônes", "en": "Towers"},
    "detail.vehicules": {"fr": "Véhicules en ligne", "en": "Carriers on the line"},
    "detail.relief": {"fr": "Relief", "en": "Terrain"},
    "detail.relief.valeur": {"fr": "{nx} × {nz} points tous les {pas} m, de {mini} à {maxi} m d'altitude",
                             "en": "{nx} × {nz} points every {pas} m, from {mini} to {maxi} m above sea level"},
    "detail.relief.absent": {"fr": "absent du paquet", "en": "not in the package"},
    "detail.taille": {"fr": "Taille du paquet", "en": "Package size"},
    "detail.signature": {"fr": "Authenticité", "en": "Authenticity"},
    "detail.signe": {"fr": "Signature vérifiée : le contenu est exactement celui qui a été publié.",
                     "en": "Signature verified: the content is exactly what was published."},
    "detail.non_signe": {"fr": "Paquet non signé, accepté en mode développement seulement.",
                         "en": "Unsigned package, accepted in development mode only."},
    "detail.refusees": {"fr": "Remontées écartées au chargement : {n}", "en": "Lifts left out at loading: {n}"},
    "detail.sources": {"fr": "Sources des données", "en": "Data sources"},
    "detail.fichier": {"fr": "Fichier", "en": "File"},
    "unite.mio": {"fr": "{n} Mio", "en": "{n} MiB"},
    "bouton.lancer": {"fr": "Lancer la station", "en": "Start the resort"},
    "bouton.actualiser": {"fr": "Actualiser", "en": "Refresh"},
    "machine.titre": {"fr": "Cette machine", "en": "This machine"},
    "machine.resume": {"fr": "{fils} fils d'exécution · {memoire} · {niveau}", "en": "{fils} threads · {memoire} · {niveau}"},
    "machine.memoire": {"fr": "{n} Gio de mémoire", "en": "{n} GiB of memory"},
    "machine.memoire.inconnue": {"fr": "mémoire inconnue", "en": "memory unknown"},
    "machine.reglage": {"fr": "Réglage de départ : {fils} fils de calcul, classe {classe}.",
                        "en": "Starting preset: {fils} worker threads, class {classe}."},
    "machine.classe.0": {"fr": "modeste (détail réduit)", "en": "modest (reduced detail)"},
    "machine.classe.1": {"fr": "moyenne", "en": "medium"},
    "machine.classe.2": {"fr": "forte (détail complet)", "en": "strong (full detail)"},
    "machine.inconnue": {"fr": "Le cœur de calcul n'a pas pu être interrogé.", "en": "The computing core could not be queried."},
    # ------------------------------------------------------------------ erreurs du cœur
    "erreur.outil_absent": {"fr": "Le cœur de calcul de Cimes est absent de cette installation. Réinstallez l'application.",
                            "en": "The Cimes computing core is missing from this installation. Reinstall the application."},
    "erreur.delai": {"fr": "La vérification du paquet a pris trop de temps.", "en": "Checking the package took too long."},
    "erreur.es": {"fr": "Fichier introuvable ou illisible.", "en": "File missing or unreadable."},
    "erreur.format": {"fr": "Ce fichier n'est pas un paquet de station Cimes de cette version.",
                      "en": "This file is not a Cimes resort package of this version."},
    "erreur.tronque": {"fr": "Le fichier est incomplet. Téléchargez-le de nouveau.", "en": "The file is incomplete. Download it again."},
    "erreur.limite": {"fr": "Le fichier dépasse les tailles admises.", "en": "The file exceeds the allowed sizes."},
    "erreur.empreinte": {"fr": "Le fichier est abîmé (empreinte fausse). Téléchargez-le de nouveau.",
                         "en": "The file is damaged (wrong checksum). Download it again."},
    "erreur.non_signe": {"fr": "Ce paquet n'est pas signé : il est refusé.", "en": "This package is not signed: it is rejected."},
    "erreur.signature": {"fr": "La signature de ce paquet est fausse : il est refusé.",
                         "en": "The signature of this package is wrong: it is rejected."},
    "erreur.valeur": {"fr": "Le fichier contient une valeur hors limites.", "en": "The file contains an out-of-range value."},
    "erreur.donnees_moteur": {"fr": "Les données de cette station destinées au moteur 3D sont illisibles.",
                              "en": "This resort's data for the 3D engine cannot be read."},
    "erreur.ordre_chargement": {"fr": "Le moteur 3D a lu des données avant de vérifier la station. Signalez cet incident.",
                                "en": "The 3D engine read data before checking the resort. Please report this incident."},
    "erreur.json": {"fr": "La description de la station est illisible.", "en": "The resort description cannot be read."},
    "erreur.moteur_absent": {"fr": "Le moteur 3D est absent de cette installation. Réinstallez l'application.",
                             "en": "The 3D engine is missing from this installation. Reinstall the application."},
    "erreur.moteur_echec": {"fr": "Le moteur 3D n'a pas pu démarrer.", "en": "The 3D engine could not start."},
    "etat.moteur_lance": {"fr": "Moteur 3D lancé : {nom}", "en": "3D engine started: {nom}"},
    "etat.moteur_fini": {"fr": "Moteur 3D fermé.", "en": "3D engine closed."},
    "erreur.station_sans_3d": {"fr": "Cette station est authentique, mais son paquet ne contient pas encore les données du moteur 3D (relief et remontées en trois dimensions). Elle ne peut pas être lancée.",
                               "en": "This resort is genuine, but its package does not yet contain the 3D engine data (terrain and lifts in three dimensions). It cannot be started."},
    "etat.moteur_plante": {"fr": "Le moteur 3D s'est arrêté sur une erreur (code {code}).",
                           "en": "The 3D engine stopped on an error (code {code})."},
    # ------------------------------------------------------------------ menus
    "menu.fichier": {"fr": "&Fichier", "en": "&File"},
    "menu.ajouter": {"fr": "&Ajouter une station…", "en": "&Add a resort…"},
    "menu.dossier": {"fr": "&Ouvrir le dossier des stations", "en": "&Open the resorts folder"},
    "menu.quitter": {"fr": "&Quitter", "en": "&Quit"},
    "menu.langue": {"fr": "&Langue", "en": "&Language"},
    "menu.langue.auto": {"fr": "Celle du système", "en": "System language"},
    "menu.langue.fr": {"fr": "Français", "en": "Français"},
    "menu.langue.en": {"fr": "English", "en": "English"},
    "menu.aide": {"fr": "&Aide", "en": "&Help"},
    "menu.manuel": {"fr": "&Manuel", "en": "&Manual"},
    "menu.signaler": {"fr": "&Signaler un problème…", "en": "&Report a problem…"},
    "menu.maj": {"fr": "&Rechercher une mise à jour", "en": "&Check for updates"},
    "menu.rapports": {"fr": "Envoyer les rapports d'&incident automatiquement", "en": "Send &incident reports automatically"},
    "menu.developpement": {"fr": "Accepter les paquets non signés (&développement)", "en": "Accept unsigned packages (&development)"},
    "menu.a_propos": {"fr": "À &propos", "en": "&About"},
    "a_propos.texte": {"fr": "<b>Cimes {version}</b><br>Simulateur de domaines skiables : un moteur commun, une station par paquet.<br><br>Cœur de calcul en Rust, affichage par Godot.",
                       "en": "<b>Cimes {version}</b><br>Ski resort simulator: one shared engine, one package per resort.<br><br>Computing core in Rust, rendering by Godot."},
    "manuel.absent": {"fr": "Le navigateur n'a pas pu s'ouvrir. Le manuel est à cette adresse :\n{adresse}",
                      "en": "The browser could not be opened. The manual is at this address:\n{adresse}"},
    "ajouter.titre": {"fr": "Ajouter une station", "en": "Add a resort"},
    "ajouter.filtre": {"fr": "Paquets de station Cimes (*.cimes)", "en": "Cimes resort packages (*.cimes)"},
    "ajouter.refuse": {"fr": "Ce paquet n'a pas été ajouté.\n\n{raison}", "en": "This package was not added.\n\n{raison}"},
    "ajouter.fait": {"fr": "Station ajoutée : {nom}", "en": "Resort added: {nom}"},
    "ajouter.echec": {"fr": "Le fichier n'a pas pu être copié dans le dossier des stations.\n\n{erreur}",
                      "en": "The file could not be copied to the resorts folder.\n\n{erreur}"},
    # ------------------------------------------------------------------ kit : accord, MAJ, signalement
    "accord.titre": {"fr": "Aider à améliorer Cimes ?", "en": "Help improve Cimes?"},
    "accord.texte": {"fr": "En cas de plantage, Cimes peut envoyer un rapport technique (version, système, trace de l'erreur). Aucun fichier personnel n'est transmis. Ce choix se change à tout moment dans le menu Aide.",
                     "en": "If it crashes, Cimes can send a technical report (version, system, error trace). No personal file is sent. You can change this at any time in the Help menu."},
    "dlg.oui": {"fr": "Oui", "en": "Yes"},
    "dlg.non": {"fr": "Non", "en": "No"},
    "demarrage.echec": {"fr": "Cimes n'a pas pu démarrer.\n\n{erreur}\n\nJournal : {chemin}",
                        "en": "Cimes could not start.\n\n{erreur}\n\nLog: {chemin}"},
    "maj.titre": {"fr": "Mise à jour", "en": "Update"},
    "maj.recherche": {"fr": "Recherche d'une mise à jour…", "en": "Checking for updates…"},
    "maj.a_jour": {"fr": "Cimes {version} est à jour.", "en": "Cimes {version} is up to date."},
    "maj.dispo": {"fr": "La version {nouvelle} est disponible (vous avez la {version}).",
                  "en": "Version {nouvelle} is available (you have {version})."},
    "maj.installer": {"fr": "Installer", "en": "Install"},
    "maj.non_verifiee": {
        "fr": "Impossible de vérifier s'il existe une version plus récente que Cimes {version}.\n\nVérifie ta connexion, ou ouvre la page de téléchargement.",
        "en": "Could not check for a version newer than Cimes {version}.\n\nCheck your connection, or open the download page."},
    "maj.page": {"fr": "Ouvrir la page de téléchargement", "en": "Open the download page"},
    "maj.plus_tard": {"fr": "Plus tard", "en": "Later"},
    "maj.telechargement": {"fr": "Téléchargement de la mise à jour…", "en": "Downloading the update…"},
    "maj.verrou": {"fr": "La mise à jour n'a pas pu remplacer un fichier en cours d'utilisation. Fermez le moteur 3D puis recommencez.",
                   "en": "The update could not replace a file in use. Close the 3D engine and try again."},
    "maj.echec": {"fr": "La mise à jour a échoué.\n\n{erreur}", "en": "The update failed.\n\n{erreur}"},
    "maj.redemarre": {"fr": "Mise à jour installée. Cimes va redémarrer.", "en": "Update installed. Cimes will restart."},
    "signal.titre": {"fr": "Signaler un problème", "en": "Report a problem"},
    "signal.invite": {"fr": "Décrivez ce qui s'est passé :", "en": "Describe what happened:"},
    "signal.exemple": {"fr": "Exemple : la station ne se charge pas après l'ajout du paquet…",
                       "en": "Example: the resort does not load after adding the package…"},
    "signal.note": {"fr": "Le rapport contient la version, le système, la liste des stations installées et votre texte. Aucun fichier personnel.",
                    "en": "The report holds the version, the system, the list of installed resorts and your text. No personal file."},
    "signal.envoyer": {"fr": "Envoyer", "en": "Send"},
    "signal.merci": {"fr": "Merci", "en": "Thank you"},
    "signal.parti": {"fr": "Le rapport a été envoyé.", "en": "The report has been sent."},
    "signal.local": {"fr": "Le rapport n'a pas pu partir ; il est enregistré ici :\n{chemin}",
                     "en": "The report could not be sent; it is saved here:\n{chemin}"},
}
