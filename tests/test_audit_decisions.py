"""Décisions de l'audit du 14/12/2026 (I4, I8) : à ne pas défaire sans le vouloir."""
import re
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent


def test_page_web_n_envoie_aucun_rapport():
    s = (RACINE / "moteur" / "export_presets.cfg").read_text(encoding="utf-8")
    tete = "".join(re.findall(r'html/head_include="(.*)"', s))
    assert "fetch(" not in tete and "sendBeacon" not in tete and "XMLHttpRequest" not in tete


def test_jeu_exporte_ignore_dev():
    for d in ("moteur_cimes", "moteur/cimes"):
        t = (RACINE / d / "porte.gd").read_text(encoding="utf-8")
        assert "developpement = developpement and not exporte" in t


def test_lanceur_publie_sans_mode_developpement():
    t = (RACINE / "cimes_lanceur" / "fenetre.py").read_text(encoding="utf-8")
    assert '_DEV_PERMIS = not getattr(_sys, "frozen", False)' in t
    assert "return _DEV_PERMIS and" in t
