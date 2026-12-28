"""Lanceur : tri par pays et massif, recherche, filtres, favoris, station qui arrive, thèmes, images."""
import time
from pathlib import Path

import pytest

QtWidgets = pytest.importorskip("PyQt6.QtWidgets")
from cimes_lanceur import coeur, composants, fenetre as module, i18n, icones, massifs, style  # noqa: E402

RACINE = Path(__file__).resolve().parent.parent
# (identifiant, nom, pays, latitude, longitude du repère) des stations publiées, plus les deux prochaines
STATIONS = [
    ("vallee-de-chamonix", "Vallée de Chamonix – Courmayeur", "FR", 45.915, 6.865),
    ("portes-du-soleil", "Les Portes du Soleil", "FR", 46.22, 6.76),
    ("praz-de-lys-sommand", "Praz de Lys – Sommand", "FR", 46.15, 6.58),
    ("les-3-vallees", "Les 3 Vallées", "FR", 45.335, 6.59),
    ("les-arcs-la-plagne", "Les Arcs – La Plagne", "FR", 45.535, 6.745),
    ("tignes-val-disere", "Tignes – Val d'Isère", "FR", 45.452, 6.899),
    ("oisans", "Oisans : La Grave – Les Deux Alpes – L'Alpe d'Huez", "FR", 45.0725, 6.17),
    ("sancy", "Massif du Sancy", "FR", 45.535, 2.81),
    ("le-lioran", "Le Lioran – Plomb du Cantal", "FR", 45.075, 2.755),
    ("jungfrau", "Wengen – Grindelwald – Jungfraujoch", "CH", 46.52, 7.985),
    ("zermatt-cervinia", "Zermatt – Cervinia", "CH", 45.945, 7.7),
    ("megeve-contamines-saisies", "Megève – Contamines – Les Saisies", "FR", 45.80, 6.62),
    ("verbier-4-vallees", "Verbier – 4 Vallées", "CH", 46.09, 7.25),
]


def _station(ident, nom, pays, lat, lon, ok=True):
    return coeur.Station(chemin=Path(f"{ident}.cimes"), ok=ok, signe=True, identifiant=ident, nom={"fr": nom, "en": nom}, version="1",
                         pays=pays, lignes=1200, pylones=5, vehicules=11893, taille=1_000_000, origine={"lat": lat, "lon": lon},
                         relief={"nx": 401, "nz": 801, "pas": 25.0, "altitude_min": 559.7, "altitude_max": 4804.5})


@pytest.fixture(scope="module")
def app():
    a = QtWidgets.QApplication.instance() or QtWidgets.QApplication([])
    style.appliquer(a, "clair")
    return a


@pytest.fixture
def w(app, tmp_path, monkeypatch):
    i18n.definir_langue("fr")
    monkeypatch.setattr(module.Fenetre, "dossiers", lambda self: [self.dossier_stations])
    f = module.Fenetre(tmp_path / "donnees")
    f.stations = {f"{s[0]}.cimes": _station(*s) for s in STATIONS}
    f._remplir_liste()
    f.show()
    app.processEvents()
    yield f
    f.close()
    i18n.definir_langue("fr")
    style.appliquer(app, "clair")


def idents(w):
    return [n.removesuffix(".cimes") for n in w.liste.noms()]


def test_chaque_station_a_son_massif_sans_table():
    """Le massif vient de la position : les prochaines stations se rangent sans toucher au lanceur."""
    attendu = dict(zip((s[0] for s in STATIONS), ("mont_blanc", "chablais", "chablais", "vanoise", "vanoise", "vanoise", "oisans",
                                                 "sancy", "cantal", "oberland", "valais", "mont_blanc", "valais")))
    for ident, _nom, pays, lat, lon in STATIONS:
        assert massifs.situer(ident, pays, {"lat": lat, "lon": lon}).massif == attendu[ident], ident
        assert massifs.situer("inconnue", pays, {"lat": lat, "lon": lon}).massif == attendu[ident], ident
    for ident, (_nom, pays, massif) in massifs.CONNUES.items():       # (la table provisoire dit la même chose)
        assert (pays, massif) == (next(s[2] for s in STATIONS if s[0] == ident), attendu[ident])


def test_station_inconnue_ou_abimee_va_dans_autres():
    assert massifs.situer("x", "AT", {"lat": 47.0, "lon": 11.0}).massif == massifs.AUTRE
    for origine in (None, {}, {"lat": "nord", "lon": None}, {"lat": 0, "lon": 0}):
        assert massifs.situer("x", "FR", origine).massif == massifs.AUTRE
    assert massifs.situer("x", "", None).pays == ()


def test_textes_des_massifs_et_regions():
    for m, r in massifs.MASSIFS.items():
        assert f"massif.{m}" in i18n.TEXTES and f"region.{r}" in i18n.TEXTES
    assert all(f"pays.{p}" in i18n.TEXTES for p in massifs.PAYS) and {z[0] for z in massifs.ZONES} == set(massifs.MASSIFS)


def test_liste_rangee_par_pays_puis_massif(w):
    assert w.liste.titres() == ["France", "Mont-Blanc", "Chablais", "Vanoise – Tarentaise", "Oisans", "Sancy", "Cantal",
                                "Suisse", "Oberland bernois", "Valais"]
    assert idents(w) == ["megeve-contamines-saisies", "vallee-de-chamonix", "portes-du-soleil", "praz-de-lys-sommand",
                         "les-3-vallees", "les-arcs-la-plagne", "tignes-val-disere", "oisans", "sancy", "le-lioran",
                         "jungfrau", "verbier-4-vallees", "zermatt-cervinia"]


def test_domaine_a_cheval_sous_ses_deux_pays_une_seule_fois(w):
    assert len(idents(w)) == len(set(idents(w))) == len(STATIONS)
    w._puces["CH"].click()
    assert idents(w) == ["portes-du-soleil", "jungfrau", "verbier-4-vallees", "zermatt-cervinia"]
    assert "France" not in w.liste.titres()                 # (les Portes du Soleil sous un titre « France » : contradictoire)
    w._puces["IT"].click()
    assert idents(w) == ["vallee-de-chamonix", "zermatt-cervinia"]
    w._puces["FR"].click()
    assert "portes-du-soleil" in idents(w) and "jungfrau" not in idents(w)
    assert "France et Suisse" in w.liste.item_de("portes-du-soleil.cimes").toolTip()


@pytest.mark.parametrize("cherche, attendu", [
    ("megeve", ["megeve-contamines-saisies"]), ("VALLÉE cham", ["vallee-de-chamonix"]), ("alpe d'huez", ["oisans"]),
    ("avoriaz", ["portes-du-soleil"]), ("courchevel", ["les-3-vallees"]), ("cantal", ["le-lioran"]), ("xyz", []),
    ("valais", ["verbier-4-vallees", "zermatt-cervinia"])])
def test_recherche_sans_accents(w, cherche, attendu):
    w.recherche.setText(cherche)
    assert idents(w) == attendu
    if not attendu:
        assert w.liste.titres() == ["Aucune station trouvée"]
    w.recherche.clear()
    assert len(idents(w)) == len(STATIONS)


def test_recherche_ne_change_pas_la_fiche_et_entree_choisit(w):
    w.choisir("sancy.cimes")
    w.recherche.setText("zermatt")
    assert w.nom.text() == "Massif du Sancy"
    w._premier_resultat()
    assert w.nom.text() == "Zermatt – Cervinia" and w.fil_lieu.text() == "Suisse et Italie  ›  Alpes suisses  ›  Valais"


def test_favoris_et_choix_gardes(w, app, tmp_path):
    w.choisir("oisans.cimes")
    w.basculer_favori()
    w._puces[module.FAVORIS].click()
    assert idents(w) == ["oisans"]
    w.basculer_favori()
    assert idents(w) == [] and w.liste.titres() == ["Pas encore de favori"]
    w.basculer_favori()
    w2 = module.Fenetre(tmp_path / "donnees")
    assert w2._choisi == "oisans.cimes" and w2._favoris == {"oisans.cimes"}
    w2.close()


def test_titres_hors_du_parcours_au_clavier(w, app):
    from PyQt6.QtCore import Qt
    from PyQt6.QtTest import QTest
    w.choisir("vallee-de-chamonix.cimes")
    QTest.keyClick(w.liste, Qt.Key.Key_Down)
    assert w._choisi == "portes-du-soleil.cimes"            # (le titre « Chablais » est sauté)
    lances = []
    w.lancer = lambda: lances.append(1)
    assert w.liste.item_de("sancy.cimes").data(Qt.ItemDataRole.AccessibleTextRole).startswith("Massif du Sancy, 1\u202f200 remontées")


def test_station_qui_arrive_du_reseau(w, app, monkeypatch):
    """Station en ligne pas encore sur le disque : dans la liste, à sa place, avec son avancement, pas encore jouable."""
    del w.stations["sancy.cimes"]
    w._station_avance("sancy.cimes", 0, 10_000_000)
    assert "sancy" in idents(w) and w.liste.titres().count("Sancy") == 1
    w.choisir("sancy.cimes")
    assert not w.btn_lancer.isEnabled() and "0\u00a0%" in w.etat.text()
    w._station_avance("sancy.cimes", 4_000_000, 10_000_000)
    assert "40\u00a0%" in w.etat.text() and w.liste.item_de("sancy.cimes").data(composants.ROLE_LIGNE).texte_etat == "40 %"
    refaites = []
    monkeypatch.setattr(w, "actualiser", lambda: refaites.append(1))
    w._station_avance("sancy.cimes", 10_000_000, 10_000_000)
    assert refaites and not w._arrivees


def test_etat_du_decor_dans_la_liste(w, tmp_path):
    from cimes_lanceur import packs
    entree = {"taille": 1000, "sha256": "a" * 64, "version": "a" * 64, "date": "2026-01-01T00:00:00Z"}
    w._recevoir_catalogue({i: dict(entree) for i in ("sancy", "oisans", "jungfrau", "le-lioran")})
    for ident, version in (("oisans", "a" * 64), ("jungfrau", "b" * 64)):
        d = packs.dossier(w.donnees, ident)
        d.mkdir(parents=True)
        for f in ("relief.pnhd", "pack_hd.cimes"):
            (d / f).write_bytes(b"x")
        packs._fiche(w.donnees, ident).write_text('{"version": "%s"}' % version, encoding="utf-8")
    packs.partiel(w.donnees, "le-lioran", entree).write_bytes(b"x" * 250)
    w._rafraichir_etats()

    def etat(i):
        d = w.liste.item_de(i + ".cimes").data(composants.ROLE_LIGNE)
        return d.etat, d.texte_etat
    assert etat("sancy") == ("propose", "") and etat("oisans") == ("installe", "") and etat("jungfrau") == ("maj", "")
    assert etat("le-lioran") == ("pause", "25 %") and etat("zermatt-cervinia") == ("", "")


def test_la_liste_ne_saute_pas_a_l_ouverture(app, tmp_path, monkeypatch, demo):
    """Rouvert, le lanceur montre tout de suite les noms de la fois d'avant ; mais rien n'est jouable avant vérification."""
    if coeur.trouver_outil() is None:
        pytest.skip("outil cimes non compilé")
    monkeypatch.setattr(module.Fenetre, "dossiers", lambda self: [self.dossier_stations])
    i18n.definir_langue("fr")
    d = tmp_path / "d"
    (d / "stations").mkdir(parents=True)
    (d / "stations" / "demo.cimes").write_bytes(demo.read_bytes())
    for passage in (1, 2):
        f = module.Fenetre(d)
        nom = f.liste.item_de("demo.cimes").text()
        assert nom == ("Station de démonstration" if passage == 2 else "Demo") and not f.btn_lancer.isEnabled()
        fin = time.monotonic() + 30
        while not f.btn_lancer.isEnabled() and time.monotonic() < fin:
            app.processEvents()
            time.sleep(0.01)
        assert f.btn_lancer.isEnabled()
        f.close()
    (d / coeur.FICHE_CONNUES).write_text('{"demo.cimes": {"nom": {"fr": 3}, "lignes": "x"}, "b": 4}', encoding="utf-8")
    module.Fenetre(d).close()                               # (fiche abîmée : ignorée)


def test_themes_a_chaud(w, app):
    w.changer_apparence("sombre")
    assert style.theme() == "sombre" and w.reglages.value("apparence") == "sombre" and not w.grab().isNull()
    w.changer_apparence("clair")
    assert style.theme() == "clair"


def _contraste(a, b):
    def lum(h):
        v = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
        v = [x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4 for x in v]
        return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]
    haut, bas = sorted((lum(a), lum(b)), reverse=True)
    return (haut + 0.05) / (bas + 0.05)


@pytest.mark.parametrize("nom", ["clair", "sombre"])
def test_contrastes_lisibles(nom):
    c = style.THEMES[nom]
    assert set(c) == set(style.THEMES["clair"])
    paires = [(t, f) for t in ("texte", "second", "action", "vert", "ocre", "rouge") for f in ("carte", "fond")]
    paires += [("sur_action", "action"), ("sur_action", "action_vif"), ("sur_doux", "doux"), ("texte", "rouge_doux"), ("vert", "vert_doux"),
               ("ocre", "ocre_doux"), ("second", "creux"), ("ocre", "doux")]
    for t, f in paires:
        assert _contraste(c[t], c[f]) >= 4.5, (nom, t, f, round(_contraste(c[t], c[f]), 2))
    assert _contraste(c["eteint"], c["creux"]) >= 3.0 and _contraste(c["bord_fort"], c["carte"]) >= 3.0


def test_icones_toutes_dessinables(app):
    for nom in icones.DESSINS:
        im = icones.image(nom, 24, "#000000").toImage()
        assert any(im.pixelColor(x, y).alpha() for x in range(im.width()) for y in range(im.height())), nom


def test_images_des_stations_legeres_et_sans_donnees_cachees():
    """Une capture du jeu par station publiée, au même format, sans métadonnées (ni appareil, ni lieu, ni auteur)."""
    fichiers = {p.stem: p for p in composants.IMAGES.glob("*.jpg")}
    assert set(fichiers) >= set(massifs.CONNUES)
    for p in fichiers.values():
        octets = p.read_bytes()
        assert octets[:2] == b"\xff\xd8" and len(octets) < 200_000, p.name
        assert b"Exif" not in octets and b"http://ns.adobe.com" not in octets, p.name


def test_petite_fenetre_tient(w, app):
    w.resize(1024, 700)
    app.processEvents()
    assert (w.width(), w.height()) == (1024, 700)
    bas = w.btn_lancer.mapTo(w, w.btn_lancer.rect().bottomRight())
    assert bas.x() < 1024 and bas.y() < 700                 # (« Jouer » se voit sans faire défiler)
    for b in (w.btn_lancer, w.btn_tous, w.btn_decor):
        assert b.width() >= b.sizeHint().width() or not b.isVisible()
