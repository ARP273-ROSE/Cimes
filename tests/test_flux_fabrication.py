"""Garde-fous de la chaîne de fabrication (flux propres à Cimes : binaires.yml, controle.yml).

Une action tierce suivie par étiquette (« @v4 ») peut changer sans que le dépôt bouge ; un Godot téléchargé sans
contrôle d'empreinte finit dans le jeu publié ; une valeur saisie recopiée dans un script s'y exécute. Ces trois
points sont tenus ici. Le flux release.yml est le gabarit commun du kit : il se corrige dans le kit, pas ici.
"""
import re
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
FLUX = [RACINE / ".github" / "workflows" / n for n in ("binaires.yml", "controle.yml")]


def _texte(p: Path) -> str:
    return p.read_text(encoding="utf-8")


def test_actions_epinglees_par_empreinte():
    for p in FLUX:
        for ligne in _texte(p).splitlines():
            m = re.match(r"\s*(?:-\s*)?uses:\s*(\S+)", ligne)
            if not m or m.group(1).startswith("./"):
                continue
            assert re.fullmatch(r"[\w.-]+/[\w./-]+@[0-9a-f]{40}", m.group(1)), f"{p.name} : {m.group(1)} non épinglée"


def test_depots_tiers_clones_a_un_commit():
    """Un dépôt tiers récupéré par checkout (godot-cpp) l'est à un commit, pas à une branche ni une étiquette."""
    texte = _texte(FLUX[0])
    for m in re.finditer(r"repository:\s*(\S+)\n\s*ref:\s*(\S+)", texte):
        assert re.fullmatch(r"[0-9a-f]{40}", m.group(2)), f"{m.group(1)} suivi par « {m.group(2)} »"


def test_godot_telecharge_puis_controle():
    texte = _texte(FLUX[0])
    version = re.search(r'GODOT_VERSION:\s*"([^"]+)"', texte).group(1)
    empreintes = {}
    for ligne in _texte(RACINE / "outils" / "godot_empreintes.sha512").splitlines():
        somme, nom = ligne.split()
        assert re.fullmatch(r"[0-9a-f]{128}", somme)
        empreintes[nom] = somme
    lignes = texte.splitlines()
    vus = 0
    for k, ligne in enumerate(lignes):
        m = re.search(r'curl .*-o (\S+) "\$base/(Godot_v\$\{GODOT_VERSION\}\S+)"', ligne)
        if not m:
            continue
        vus += 1
        fichier, nom = m.group(1), m.group(2)
        assert ("&&" not in ligne) and lignes[k + 1].strip() == f'controler {fichier} "{nom}"', \
            f"ligne {k + 1} : téléchargement de Godot sans contrôle d'empreinte juste après"
        assert nom.replace("${GODOT_VERSION}", version) in empreintes, f"empreinte absente pour {nom} ({version})"
    assert vus >= 4


def test_aucune_saisie_recopiee_dans_un_script():
    """Dans un bloc « run », ni saisie (inputs), ni sortie d'une autre tâche (needs), ni nom de branche ou titre."""
    for p in FLUX:
        dans_run, retrait = False, 0
        for ligne in _texte(p).splitlines():
            m = re.match(r"(\s*)(?:-\s*)?run:\s*(.*)", ligne)
            if m:
                dans_run, retrait = True, len(m.group(1))
                corps = m.group(2)
            elif dans_run and ligne.strip() and len(ligne) - len(ligne.lstrip()) <= retrait:
                dans_run = False
                continue
            else:
                corps = ligne
            if dans_run:
                assert not re.search(r"\$\{\{\s*(inputs|needs|github\.(event|head_ref|ref_name))\b", corps), \
                    f"{p.name} : valeur extérieure recopiée dans un script : {ligne.strip()[:80]}"



def test_page_web_refus_de_station_reconnu():
    """exporter_web.sh : seule la ligne de réussite de cuire_web.gd laisse continuer (un refus commence aussi par
    « CUIRE_WEB »), et une station cuite d'un essai précédent est effacée avant."""
    texte = _texte(RACINE / "outils" / "exporter_web.sh")
    assert 'grep -E "^CUIRE_WEB \\{"' in texte and 'grep -E "^CUIRE_WEB"' not in texte
    assert texte.index('rm -f "$copie.station.cuit"') < texte.index("cuire_web.gd -- --station")
    cuire = _texte(RACINE / "moteur_cimes" / "cuire_web.gd")
    assert 'print("CUIRE_WEB ", JSON.stringify(' in cuire and 'printerr("CUIRE_WEB refus' in cuire


def test_aucun_essai_n_exige_une_bibliotheque_absente_de_la_fabrication():
    """La fabrication n'installe ni numpy ni ses voisines : un essai qui les importe d'office l'arrête au bout de
    quarante minutes (0.2.27, 0.2.30, 0.2.35). Il faut passer par pytest.importorskip."""
    import re
    from pathlib import Path
    motif = re.compile(r"^(?:import|from)\s+(numpy|scipy|PIL|shapely|pyproj|rasterio|cv2|requests|websockets)\b", re.M)
    fautifs = {f.name: motif.findall(f.read_text(encoding="utf-8")) for f in Path(__file__).parent.glob("test_*.py")}
    assert not {n: m for n, m in fautifs.items() if m}
