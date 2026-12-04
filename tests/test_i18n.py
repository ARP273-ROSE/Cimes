"""Garde-fous de traduction du lanceur et du moteur : rien n'existe dans une seule langue."""
import json
import re
import string
import subprocess
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE))
from cimes_lanceur import i18n  # noqa: E402

SOURCES = [RACINE / "run.py", *sorted((RACINE / "cimes_lanceur").glob("*.py"))]


def champs(modele: str) -> set:
    return {nom for _, nom, _, _ in string.Formatter().parse(modele) if nom}


def test_toutes_les_cles_dans_les_deux_langues():
    for cle, textes in i18n.TEXTES.items():
        for lg in i18n.LANGUES:
            assert textes.get(lg, "").strip(), f"{cle} : texte {lg} vide ou absent"


def test_memes_champs_de_format():
    for cle, textes in i18n.TEXTES.items():
        assert champs(textes["fr"]) == champs(textes["en"]), cle


def test_chaque_cle_utilisee_existe():
    manquantes = set()
    for f in SOURCES:
        texte = f.read_text(encoding="utf-8")
        for cle in re.findall(r'\btr\(\s*"([a-z_0-9.]+)"\s*[,)]', texte):
            if cle not in i18n.TEXTES:
                manquantes.add(f"{f.name} : {cle}")
    assert not manquantes, manquantes


def test_chaque_code_d_erreur_du_coeur_est_traduit():
    """Les codes stables de `Erreur::code` (Rust) ont tous un texte, côté lanceur et côté moteur."""
    rust = (RACINE / "crates" / "cimes-coeur" / "src" / "erreur.rs").read_text(encoding="utf-8")
    codes = set(re.findall(r'=> "([a-z_]+)",', rust))
    assert {"signature", "non_signe", "empreinte", "tronque"} <= codes
    moteur = table_du_moteur()
    for code in codes | {"outil_absent", "delai"}:
        assert f"erreur.{code}" in i18n.TEXTES, code
    for code in codes:
        assert f"ERREUR_{code.upper()}" in moteur, code


def test_cle_inconnue_ne_casse_rien():
    assert i18n.tr("cle.qui.n.existe.pas") == "cle.qui.n.existe.pas"


def test_detection_par_environnement(monkeypatch):
    for var in ("LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"):
        monkeypatch.delenv(var, raising=False)
    monkeypatch.setenv("LANG", "fr_FR.UTF-8")
    assert i18n.detecter() == "fr"
    monkeypatch.setenv("LANG", "de_DE.UTF-8")
    assert i18n.detecter() == "en"


def test_option_version():
    sortie = subprocess.run([sys.executable, str(RACINE / "run.py"), "--version"],
                            capture_output=True, text=True, timeout=60)
    assert sortie.returncode == 0 and sortie.stdout.startswith("Cimes ")


# ----------------------------------------------------------------------------- moteur (Godot)
def table_du_moteur() -> dict:
    """Lit la table des textes du moteur (moteur/scripts/textes.gd) sans lancer Godot."""
    source = (RACINE / "banc_coeur" / "scripts" / "textes.gd").read_text(encoding="utf-8")
    debut = source.index("const TABLE: Dictionary = {") + len("const TABLE: Dictionary = ")
    fin = source.index("\n}\n", debut) + 2
    corps = re.sub(r",(\s*[}\]])", r"\1", source[debut:fin])        # virgules finales
    return json.loads(corps)


def test_moteur_toutes_les_cles_dans_les_deux_langues():
    for cle, textes in table_du_moteur().items():
        assert set(textes) == {"fr", "en"}, cle
        assert textes["fr"].strip() and textes["en"].strip(), cle


def test_moteur_chaque_cle_utilisee_existe_et_rien_en_dur():
    table = table_du_moteur()
    for f in sorted((RACINE / "banc_coeur" / "scripts").glob("*.gd")):
        texte = f.read_text(encoding="utf-8")
        for cle in re.findall(r'\btr\("([A-Z_0-9]+)"\)', texte):
            assert cle in table, f"{f.name} : {cle}"
        if f.name == "textes.gd":
            continue
        # un texte affiché ne s'écrit pas en dur : toute affectation de .text passe par tr()
        for ligne in texte.splitlines():
            if re.search(r'\.text\s*=\s*"[^"%]*[A-Za-zÀ-ÿ]{3,}', ligne):
                raise AssertionError(f"{f.name} : texte en dur → {ligne.strip()}")


def test_meme_cle_publique_dans_le_moteur_et_le_lanceur():
    cles = json.loads((RACINE / "cles_paquets.json").read_text(encoding="utf-8"))["cles"]
    import base64
    for c in cles:
        assert base64.b64decode(c["base64"]).hex() == c["hexa"], c["nom"]
    for script in (RACINE / "banc_coeur" / "scripts" / "principal.gd", RACINE / "moteur_cimes" / "porte.gd",
                   RACINE / "moteur" / "cimes" / "porte.gd"):
        dans_le_moteur = set(re.findall(r'"([0-9a-f]{64})"', script.read_text(encoding="utf-8")))
        assert dans_le_moteur == {c["hexa"] for c in cles}, script
