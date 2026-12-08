"""Cohérence du kit commun (installeur, mises à jour, paquets).

Ces écarts ne se voient que chez l'utilisateur : un verrou nommé que l'installeur ne connaît
pas, une version écrite deux fois, une clé de kit.json oubliée, des données de l'utilisateur
qui voyagent dans l'archive de mise à jour, un second workflow qui publie.
"""
import json
import re
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
KIT = json.loads((RACINE / "kit.json").read_text(encoding="utf-8"))
sys.path.insert(0, str(RACINE))


def test_verrou_nomme_identique_a_l_installeur():
    iss = (RACINE / "installer.iss").read_text(encoding="utf-8")
    assert "AppMutex={#AppName}EnCours" in iss
    entree = (RACINE / KIT["point_entree"]).read_text(encoding="utf-8")
    assert 'f"{NOM}EnCours"' in entree and f'NOM = "{KIT["nom_fichier"]}"' in entree


def test_version_unique():
    version = (RACINE / KIT["fichier_version"]).read_text(encoding="utf-8").strip()
    assert re.fullmatch(r"\d+\.\d+\.\d+", version)
    journal = (RACINE / KIT["journal_technique"]).read_text(encoding="utf-8")
    assert re.search(rf"^## {re.escape(version)}\b", journal, re.M), "journal sans la version"
    import cimes_lanceur
    assert cimes_lanceur.__version__ == version
    cargo = (RACINE / "Cargo.toml").read_text(encoding="utf-8")
    assert f'version = "{version}"' in cargo, "Cargo.toml porte une autre version"


def test_kit_json_complet():
    for cle in ("nom_technique", "nom_fichier", "nom_affiche", "depot_distribution", "point_entree",
                "icone", "appid", "icone_png", "icone_icns", "description_fr", "description_en",
                "categories_linux", "cle_publique_maj"):
        assert KIT.get(cle), cle
    assert "A_COMPLETER" not in json.dumps(KIT)
    for chemin in [KIT["point_entree"], KIT["icone_png"], KIT["icone_icns"],
                   *KIT["modules"], *KIT["paquets"], *KIT["assets"]]:
        assert (RACINE / chemin).exists(), chemin


def test_standard_du_kit():
    # (écart voulu au standard : les packs haute définition et les stations vivent dans d'autres publications du même
    # dépôt, que « release_unique » supprimerait à chaque version)
    assert KIT["release_unique"] is False
    assert "signature_maj.py" in KIT["modules"]
    # application destinée à des tiers : le nom de la machine n'est jamais transmis
    assert KIT["rapports"] == {"poste": "installation"}


def test_donnees_de_l_utilisateur_hors_de_l_archive():
    for nom in ("_rapports", "reglages_rapports.json", "reglages.ini", "stations"):
        assert nom in KIT["fichiers_proteges"], nom


def test_un_seul_workflow_de_publication():
    wf = RACINE / ".github" / "workflows"
    publient = [p.name for p in wf.glob("*.yml")
                if "action-gh-release" in p.read_text(encoding="utf-8")
                or "gh release create" in p.read_text(encoding="utf-8")]
    assert publient == ["release.yml"], publient


def test_fichiers_du_kit_identiques_au_gabarit():
    """Les fichiers du kit ne se retouchent pas à la main : on les repose."""
    gabarit = RACINE.parent / "_kit_windows" / "gabarits"
    if not gabarit.is_dir():
        import pytest
        pytest.skip("gabarit du kit absent de cette machine")
    for nom in ("reporting.py", "updater.py", "signature_maj.py", "build_package.py",
                "build_unix.py", "outils_kit.py", "interface_kit.py", "installer.iss"):
        assert (RACINE / nom).read_bytes() == (gabarit / nom).read_bytes(), nom


def test_une_seule_source_pour_le_logo():
    svg = (RACINE / "logo.svg").read_text(encoding="utf-8")
    assert svg.lstrip().startswith("<?xml") and "<svg" in svg
    for taille in (16, 32, 64, 128, 256, 512):
        assert (RACINE / f"logo_{taille}.png").exists(), taille


def test_aucune_cle_privee_dans_le_depot():
    """Une clé privée Ed25519 en Base64 fait 44 caractères : aucune ne doit traîner ici."""
    import base64
    publiques = {c["base64"] for c in json.loads((RACINE / "cles_paquets.json").read_text(encoding="utf-8"))["cles"]}
    publiques.add(KIT["cle_publique_maj"])
    suspects = []
    for f in RACINE.rglob("*"):
        if not f.is_file() or any(p in f.parts for p in ("target", ".git", "_donnees", "__pycache__", ".godot")):
            continue
        if f.suffix in {".key", ".pem", ".cle"}:
            suspects.append(str(f))
            continue
        if f.suffix not in {".py", ".json", ".toml", ".md", ".gd", ".rs", ".yml", ".sh", ".txt", ".cfg"}:
            continue
        for mot in re.findall(r"(?<![A-Za-z0-9+/])[A-Za-z0-9+/]{43}=(?![A-Za-z0-9+/=])", f.read_text(encoding="utf-8", errors="ignore")):
            try:
                if len(base64.b64decode(mot)) == 32 and mot not in publiques:
                    suspects.append(f"{f.relative_to(RACINE)} : {mot[:6]}…")
            except ValueError:
                pass
    assert not suspects, suspects
