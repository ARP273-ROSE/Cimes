"""Chaîne de fabrication d'une station et contrôle qui la refuse incomplète (outils/fabriquer_station.py, controler_station.py)."""
import json
import os
import struct
import sys
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(RACINE / "outils"), str(RACINE)]
import controler_station as K  # noqa: E402
import fabriquer_station as F  # noqa: E402
import frontieres  # noqa: E402

DEMO = RACINE / "stations" / "demo.cimes"


def _ecrire(ch, nom, texte):
    ch.releve.mkdir(parents=True, exist_ok=True)
    f = ch.releve / nom
    f.write_text((f.read_text(encoding="utf-8") if f.is_file() else "") + texte, encoding="utf-8")


def _chaine(tmp_path, compte, casse=(), entree=None):
    ch = F.Chaine("ma-station", tmp_path / "travail")

    def faire(nom):
        def f():
            compte.append(nom)
            _ecrire(ch, "a.txt", nom + ";")
            if nom in casse:
                raise F.Echec("coupée")
        return f
    return ch, [F.Etape(n, n, faire=faire(n), entrees=[entree] if entree and n == "deux" else []) for n in ("un", "deux", "trois")]


def test_reprise_la_ou_elle_s_etait_arretee(tmp_path):
    """L'étape coupée repart de l'état d'avant elle (rien en double), celles d'avant ne sont pas refaites."""
    compte = []
    ch, e = _chaine(tmp_path, compte, casse=("deux",))
    with pytest.raises(SystemExit) as err:
        ch.lancer(e)
    assert "deux" in str(err.value) and (ch.base / "journaux" / "deux.log").is_file()
    ch, e = _chaine(tmp_path, compte)
    assert ch.lancer(e) and compte == ["un", "deux", "deux", "trois"]
    assert (ch.releve / "a.txt").read_text(encoding="utf-8") == "un;deux;trois;"
    assert ch.lancer(e) and len(compte) == 4


def test_entree_changee_refait_la_suite(tmp_path):
    compte, f = [], tmp_path / "entree.json"
    f.write_text("1")
    ch, e = _chaine(tmp_path, compte, entree=f)
    ch.lancer(e)
    f.write_text("2")
    ch, e = _chaine(tmp_path, compte, entree=f)
    ch.lancer(e)
    assert compte == ["un", "deux", "trois", "deux", "trois"]
    assert (ch.releve / "a.txt").read_text(encoding="utf-8") == "un;deux;trois;"
    ch.lancer(e, refaire="trois")
    assert compte[5:] == ["trois"]
    ch.ranger(e)
    assert not ch.releve.exists() and ch.lancer(e) and len(compte) == 6
    f.write_text("3")                                      # rangée puis changée : tout repart du début
    ch, e = _chaine(tmp_path, compte, entree=f)
    ch.lancer(e)
    assert compte[6:] == ["un", "deux", "trois"]


def test_etape_du_moteur_jamais_lancee_d_office(tmp_path):
    compte = []
    ch, e = _chaine(tmp_path, compte)
    e[1].moteur = True
    assert ch.lancer(e) is False and compte == ["un"]


def test_copie_au_nom_de_la_station(tmp_path):
    """Garages, tapis, crêtes et vitesses planchers sont cherchés sous le nom du dossier : une copie nommée autrement les a fait
    perdre aux onze paquets de la 0.2.38."""
    ch = F.Chaine("ma-station", tmp_path)
    assert ch.releve.name == "ma-station"
    with pytest.raises(SystemExit):
        F.Chaine("../ailleurs", tmp_path)


def test_pieces(tmp_path):
    r = tmp_path / "releve"
    for d, c in (("a", b"1"), ("b", b"2")):
        (tmp_path / d / "s").mkdir(parents=True)
        (tmp_path / d / "s" / "batiments.bin").write_bytes(c)
    r.mkdir()
    F.poser_pieces([tmp_path / "a", tmp_path / "b"], "s", r)
    assert (r / "moteur" / "batiments.bin").read_bytes() == b"2"
    (tmp_path / "a" / "s" / "autre.exe").write_bytes(b"")
    with pytest.raises(SystemExit):
        F.poser_pieces([tmp_path / "a"], "s", r)


def test_archives_ouvertes_par_le_lanceur(tmp_path):
    from cimes_lanceur import packs
    p = tmp_path / "pack"
    p.mkdir()
    for n, t in (("relief.pnhd", 700), ("ortho.pnhd", 900), ("arbres.pnhd", 50), ("pack_hd.cimes", 10)):
        (p / n).write_bytes(n.encode() * t)
    (p / "notes.md").write_text("hors du décor")
    l = F.archiver(p, "ma-station", tmp_path, partie_max=11_000)
    assert [f.name for f in l] == ["cimes-pack-hd-ma-station.zip", "cimes-pack-hd-ma-station.2.zip"]
    for k, a in enumerate(l):
        packs._extraire(a, "ma-station", tmp_path / "pose", k == 0, k == len(l) - 1)
    assert {f.name: f.read_bytes() for f in (tmp_path / "pose").iterdir()} == {f.name: f.read_bytes() for f in p.iterdir() if f.suffix != ".md"}
    with pytest.raises(ValueError):
        F.archiver(p, "ma-station", tmp_path, partie_max=5_000)
    (p / "pack_hd.cimes").unlink()
    with pytest.raises(ValueError):
        F.archiver(p, "ma-station", tmp_path)


def _batiments(pente=400, zones=((0, 0, 5000),)):
    b = struct.pack("<4sIII", b"PNBR", 1, len(zones), 1) + b"".join(struct.pack("<iiI", *z) for z in zones)
    b += bytes([1, 0, 0, 140, 0, 0, 0, 0, 0, 0, 0, 0]) + bytes(15) + struct.pack("<BhiiH", 0, 0, 100, 200, 0)
    return b + struct.pack("<BBhhh", 4, 0, 600, pente, 0) + struct.pack("<8h", 0, 0, 90, 0, 90, 90, 0, 90) + bytes(4)


def test_batiments_refuses_comme_par_le_moteur():
    zones, centres = K.lire_batiments(_batiments())
    assert zones == [(0.0, 0.0, 500.0)] and centres == [(10.0, 20.0)]
    K.lire_batiments(_batiments(pente=3000))
    for b, raison in ((_batiments(pente=3001), "corps 0"), (_batiments()[:-1], "corps 0"), (_batiments() + b"\0", "en trop"), (b"PNBX" + _batiments()[4:], "en-tête")):
        with pytest.raises(ValueError, match=raison):
            K.lire_batiments(b)


def _station(**k):
    s = object.__new__(K.Station)
    s.id, s.fiche, s.e, s.points, s.sources = "ma-station", {"id": "ma-station", "pays": "FR", "credits": []}, {}, [], {}
    s.lat, s.lon, s.m_lon = 46.0, 7.0, 77_000.0
    s.lignes = {"tk_a": {"aval": (46.0, 7.0), "amont": (46.0, 7.01), "famille": "teleski", "vitesse": 3.0}}
    # frontière au méridien de la station : France à l'ouest, Italie à l'est
    s.frontieres = [["FR", [[45.0, 6.0], [47.0, 6.0], [47.0, 7.0], [45.0, 7.0]]], ["IT", [[45.0, 7.0], [47.0, 7.0], [47.0, 8.0], [45.0, 8.0]]]]
    for c, v in k.items():
        setattr(s, c, v)
    return s


def etats(s, theme):
    return [(e, d) for t, e, d in s.points if t == theme]


def test_versant_sans_village_ni_foret():
    """Chamonix, Zermatt : le côté étranger d'une frontière restait sans maison ni arbre."""
    carte = [(x + 7 * k, 100 + 7 * k) for x in (-400, 100) for k in range(30)]
    s = _station()
    s.e["moteur/bati.bin"] = b"".join(struct.pack("<hhh", int(x), int(z), 1) for x, z in carte)
    K.controle_villages(s, [q for q in carte if q[0] < 0])
    assert [e for e, _ in etats(s, "bâtiments")] == [K.MANQUE] and "IT" in etats(s, "bâtiments")[0][1]
    s = _station(e=s.e)
    K.controle_villages(s, carte)
    assert [e for e, _ in etats(s, "bâtiments")] == [K.BON]


def test_arbres_comptes_par_pays(tmp_path):
    n = 201
    relief = b"CIMR" + struct.pack("<HIIddfff", 1, n, n, -2500.0, -2500.0, 25.0, 1500.0, 1.0) + bytes(2 * n * n)

    def foret(cases):
        return struct.pack("<4sIddfI", b"PNAB", 1, -2500.0, -2500.0, 250.0, len(cases)) + b"".join(struct.pack("<HHIQI", x, z, nb, 0, 0) for x, z, nb in cases)
    (tmp_path / "arbres.pnhd").write_bytes(foret([(2, 3, 5000)]))
    s = _station(relief=K.Relief(relief))
    K.controle_arbres(s, tmp_path)
    assert etats(s, "arbres")[0][0] == K.MANQUE and "IT (0 arbres" in etats(s, "arbres")[0][1]
    s = _station(relief=K.Relief(relief), e={"moteur/arbres_voisins.pnhd": foret([(15, 3, 4000)])})
    K.controle_arbres(s, tmp_path)
    assert etats(s, "arbres")[0][0] == K.BON
    s = _station(relief=K.Relief(relief))
    K.controle_arbres(s, None)
    assert etats(s, "arbres")[0][0] == K.REGARDER, "pas compté n'est jamais dit bon"


def test_credits_selon_les_donnees_portees():
    s = _station(e={"moteur/batiments.bin": _batiments()})          # (un bâtiment à l'est : en Italie)
    s.fiche["credits"] = [{"source": "© les contributeurs d'OpenStreetMap", "licence": "ODbL 1.0"}, {"source": "IGN — LiDAR HD"}]
    K.controle_credits(s)
    assert [e for e, _ in etats(s, "crédits")] == [K.MANQUE, K.MANQUE]
    assert "IGN — LiDAR HD" in etats(s, "crédits")[0][1] and "Valle d'Aosta" in etats(s, "crédits")[1][1]


def test_station_incomplete_refusee(capsys, monkeypatch):
    """La station de démonstration, sans fiches, églises ni décor : refusée, avec la liste de ses manques."""
    s = K.controler(DEMO)
    manques = {t for t, e, _ in s.points if e == K.MANQUE}
    assert {"paquet", "fiches", "églises", "bâtiments", "haute montagne", "rangement", "décor HD", "lanceur"} <= manques
    assert all(e == K.REGARDER for t, e, _ in s.points if t in ("à l'œil", "moteur"))
    monkeypatch.setattr(sys, "argv", ["controler_station.py", str(DEMO), "--tableau"])
    assert K.main() == 1 and "REFUSÉE" in capsys.readouterr().out


def test_journaux_du_moteur(tmp_path):
    """Un essai d'un autre paquet, ou plus vieux que le paquet, ne prouve rien ; un essai absent est un manque."""
    p = tmp_path / "x-ma-station.cimes"
    p.write_bytes(b"")
    os.utime(p, (1000, 1000))

    def journal(nom, paquet, age, fin="BANC_STATION OK"):
        f = tmp_path / (nom + ".log")
        f.write_text("--- godot --script res://cimes/banc_station.gd -- --mode=normal --station=../build/%s --lignes=tk_a\n%s\n" % (paquet, fin), encoding="utf-8")
        os.utime(f, (age, age))
    journal("autre", "y-ma-station.cimes", 2000)
    journal("vieux", p.name, 500)
    s = _station(paquet=p)
    K.controle_moteur(s, tmp_path)
    assert {e for _, e, _ in s.points} == {K.MANQUE} and "1 remontées sur 1" in etats(s, "remontées")[0][1]
    journal("bon", p.name, 2000)
    s = _station(paquet=p)
    K.controle_moteur(s, tmp_path)
    assert etats(s, "remontées")[0][0] == K.BON
    journal("bon", p.name, 2000, "BANC_STATION ECHEC")
    s = _station(paquet=p)
    K.controle_moteur(s, tmp_path)
    assert etats(s, "remontées")[0][0] == K.MANQUE


def test_chaque_remontee_a_son_travail():
    s = _station(paquet=Path("x.cimes"), lignes={"tk_%02d" % k: {"famille": "teleski"} for k in range(8)} | {"tapis_a": {"famille": "tapis"}})
    t = K.travaux(s, "q_")
    montees = [a.split("=")[1].split(",") for _, j in t for a in j["args"] if a.startswith("--lignes=")]
    assert sorted(sum(montees, [])) == ["tk_%02d" % k for k in range(8)] and max(map(len, montees)) == 3
    assert all((RACINE / "moteur_cimes" / j["script"].rsplit("/", 1)[1]).is_file() for _, j in t)


def test_releve_modifie_depuis_la_publication(tmp_path):
    r = tmp_path / "releves" / "ma-station"
    (r / "moteur").mkdir(parents=True)
    (r / "station.json").write_text("{}")
    (r / "tk_a.json").write_text("1")
    assert K.changes_depuis(r) is None
    F.sceller(r)
    assert K.changes_depuis(r) == [] and not list(r.glob("*sommes*"))
    (r / "tk_a.json").write_text("2")
    (r / "moteur" / "neuf.json").write_text("")
    assert K.changes_depuis(r) == ["moteur/neuf.json", "tk_a.json"]


def test_pays_de_chaque_station():
    from cimes_lanceur import massifs
    t = frontieres.lire_table()
    assert set(massifs.CONNUES) <= set(t), "outils/frontieres.py à lancer : %s" % sorted(set(massifs.CONNUES) - set(t))
    assert frontieres.pays_en(t["portes-du-soleil"], 46.19, 6.77) == "FR" and frontieres.pays_en(t["portes-du-soleil"], 46.17, 6.87) == "CH"
    for ident, autres in massifs.AUSSI.items():
        assert set(autres) <= {c for c, _ in t[ident]}, ident


def test_plans_lisibles():
    plans = sorted((RACINE / "outils" / "plans_stations").glob("*.json"))
    assert plans
    for f in plans:
        assert F.lire_plan(f)["id"] == f.stem


def test_reglage_inconnu_du_moteur_refuse():
    """Un réglage de ligne que la porte du moteur ne lit pas fait échouer le contrôle (il était ignoré sans bruit)."""
    def etats(cables):
        s = K.Station.__new__(K.Station)
        s.livrees, vus = {"cables": cables}, []
        s.dit = lambda theme, etat, detail: vus.append((etat, detail))
        K.controle_reglages(s)
        return vus
    bon = etats({"tph_a": {"porteurs_ancres": True, "tension_h": 2.6e6, "source_dessin": "x"}})
    assert all(e != K.MANQUE for e, _ in bon)
    mauvais = etats({"tph_a": {"porteurs_encres": True}})
    assert any(e == K.MANQUE and "tph_a.porteurs_encres" in d for e, d in mauvais)


def test_credits_completes_une_seule_fois(tmp_path):
    """Bâtiments de l'IGN et obstacles de l'OFAC, ajoutés après le relevé : crédités, sans doublon."""
    (tmp_path / "station.json").write_text(json.dumps({"pays": "FR", "credits": [{"source": "IGN — LiDAR HD", "licence": "L"}]}), encoding="utf-8")
    (tmp_path / "tsd4_x.json").write_text('{"source": "obstacles OFAC"}', encoding="utf-8")
    for _ in range(2):
        F.completer_credits(tmp_path)
    sources = [c["source"] for c in json.loads((tmp_path / "station.json").read_text(encoding="utf-8"))["credits"]]
    assert len(sources) == 4 and all(sum(m in x for x in sources) == 1 for m in ("LiDAR HD", "BD TOPO", "BD ORTHO", "OFAC"))
