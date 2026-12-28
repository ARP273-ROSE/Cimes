"""Où se range une station : pays, région, massif — pour le tri, le filtre et la recherche du lanceur.

Le paquet d'une station annonce son pays et l'origine de son repère (latitude, longitude), rien d'autre : son
descripteur refuse tout champ inconnu, un « massif » ajouté là ferait donc rejeter la station par les lanceurs déjà
installés. Le massif se déduit ici de la position. Une station nouvelle se range ainsi toute seule ; hors des zones
connues, elle va dans « Autres massifs » de son pays.

Ce module ne dépend pas de Qt.
"""
from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass

# ordre d'affichage des pays ; les autres suivent, par code
PAYS = ("FR", "CH", "IT")

# massif → région (clés de texte), dans l'ordre d'affichage
MASSIFS = {
    "mont_blanc": "alpes_nord",
    "chablais": "alpes_nord",
    "vanoise": "alpes_nord",
    "oisans": "alpes_nord",
    "sancy": "massif_central",
    "cantal": "massif_central",
    "oberland": "alpes_suisses",
    "valais": "alpes_suisses",
}
AUTRE = "autre"

# (massif, pays, latitudes, longitudes) : la première zone qui contient l'origine de la station l'emporte
ZONES = (
    ("chablais", "FR", (46.05, 46.45), (6.30, 6.95)),
    ("mont_blanc", "FR", (45.70, 46.05), (6.45, 7.10)),
    ("vanoise", "FR", (45.15, 45.70), (6.35, 7.20)),
    ("oisans", "FR", (44.75, 45.30), (5.85, 6.55)),
    ("sancy", "FR", (45.30, 45.80), (2.50, 3.10)),
    ("cantal", "FR", (44.80, 45.30), (2.40, 3.10)),
    ("oberland", "CH", (46.40, 46.85), (7.20, 8.40)),
    ("valais", "CH", (45.85, 46.40), (6.75, 8.50)),
)

# domaines à cheval sur une frontière : l'autre pays, après celui qu'annonce le paquet
AUSSI = {
    "vallee-de-chamonix": ("IT",),
    "portes-du-soleil": ("CH",),
    "zermatt-cervinia": ("IT",),
}

# villages et secteurs que l'on tape volontiers à la place du nom du domaine
LIEUX = {
    "vallee-de-chamonix": "Mont-Blanc Aiguille du Midi Brévent Flégère Grands Montets Argentière Les Houches Vallorcine Le Tour Skyway",
    "portes-du-soleil": "Avoriaz Morzine Les Gets Châtel Champéry Morgins Les Crosets La Chapelle d'Abondance Saint-Jean-d'Aulps",
    "zermatt-cervinia": "Cervin Matterhorn Breuil Valtournenche Gornergrat Rothorn Sunnegga",
    "les-3-vallees": "Trois Vallées Courchevel Méribel Val Thorens Les Menuires Saint-Martin-de-Belleville Orelle La Tania Brides",
    "les-arcs-la-plagne": "Paradiski Peisey Vallandry Montchavin Champagny Bourg-Saint-Maurice Aiguille Rouge",
    "tignes-val-disere": "Espace Killy Grande Motte Solaise Bellevarde Le Fornet Val d'Isère",
    "oisans": "La Meije 2 Alpes Vaujany Oz Auris Pic Blanc Alpe d'Huez",
    "jungfrau": "Eiger Mürren Schilthorn Männlichen Interlaken Lauterbrunnen Aletsch Bettmeralp Riederalp Belalp",
    "sancy": "Le Mont-Dore Super-Besse Besse Chastreix Auvergne",
    "le-lioran": "Auvergne Super-Lioran",
    "praz-de-lys-sommand": "Taninges",
}

# stations connues d'avance : de quoi les ranger pendant qu'elles se téléchargent
CONNUES = {
    "vallee-de-chamonix": ("Vallée de Chamonix – Courmayeur", "FR", "mont_blanc"),
    "portes-du-soleil": ("Les Portes du Soleil", "FR", "chablais"),
    "praz-de-lys-sommand": ("Praz de Lys – Sommand", "FR", "chablais"),
    "les-3-vallees": ("Les 3 Vallées", "FR", "vanoise"),
    "les-arcs-la-plagne": ("Les Arcs – La Plagne", "FR", "vanoise"),
    "tignes-val-disere": ("Tignes – Val d'Isère", "FR", "vanoise"),
    "oisans": ("Oisans : La Grave – Les Deux Alpes – L'Alpe d'Huez", "FR", "oisans"),
    "sancy": ("Massif du Sancy", "FR", "sancy"),
    "le-lioran": ("Le Lioran – Plomb du Cantal", "FR", "cantal"),
    "jungfrau": ("Wengen – Grindelwald – Jungfraujoch", "CH", "oberland"),
    "zermatt-cervinia": ("Zermatt – Cervinia", "CH", "valais"),
}


@dataclass(frozen=True)
class Lieu:
    """Rangement d'une station."""
    pays: tuple[str, ...]          # celui du paquet d'abord, puis ceux de l'autre côté de la frontière
    massif: str
    region: str

    @property
    def principal(self) -> str:
        return self.pays[0] if self.pays else ""

    def cle_tri(self) -> tuple:
        rang_pays = PAYS.index(self.principal) if self.principal in PAYS else len(PAYS)
        massifs = list(MASSIFS)
        rang = massifs.index(self.massif) if self.massif in MASSIFS else len(massifs)
        return rang_pays, self.principal, rang


def situer(identifiant: str, pays: str = "", origine: dict | None = None) -> Lieu:
    """Pays et massif d'une station, d'après sa position ; à défaut, d'après la table des stations connues."""
    connue = CONNUES.get(identifiant)
    pays = (pays or (connue[1] if connue else "")).upper()
    massif = ""
    try:
        lat, lon = float(origine["lat"]), float(origine["lon"])
        massif = next((m for m, p, la, lo in ZONES if p == pays and la[0] <= lat <= la[1] and lo[0] <= lon <= lo[1]), "")
    except (KeyError, TypeError, ValueError):
        if connue and connue[1] == pays:
            massif = connue[2]
    tous = tuple(dict.fromkeys(p for p in (pays, *AUSSI.get(identifiant, ())) if p))
    return Lieu(tous, massif or AUTRE, MASSIFS.get(massif, ""))


def nom_de_fichier(identifiant: str, brut: str) -> str:
    """Nom d'une station que l'on n'a pas pu ouvrir : le sien si on la connaît, sinon celui de son fichier."""
    return CONNUES[identifiant][0] if identifiant in CONNUES else brut


def nom_provisoire(identifiant: str) -> str:
    """Nom lisible d'une station dont on n'a pas encore ouvert le paquet."""
    connue = CONNUES.get(identifiant)
    return connue[0] if connue else identifiant.replace("-", " ").strip().capitalize()


def simplifier(texte: str) -> str:
    """Minuscules, sans accent ni ponctuation : « L'Alpe d'Huez » → « l alpe d huez »."""
    sans = "".join(c for c in unicodedata.normalize("NFD", texte or "") if not unicodedata.combining(c))
    return " ".join(re.findall(r"[a-z0-9]+", sans.lower()))


def correspond(recherche: str, *textes: str) -> bool:
    """Vrai si chaque mot cherché commence un mot des textes (sans accents, dans n'importe quel ordre)."""
    mots = simplifier(" ".join(textes)).split()
    return all(any(m.startswith(r) for m in mots) for r in simplifier(recherche).split())
