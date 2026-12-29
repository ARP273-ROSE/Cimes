"""Sous Windows, un changement de thème rend aux listes et aux menus la police du système : la feuille de style la fixe."""
import re

from cimes_lanceur import style


def test_la_feuille_fixe_la_police_des_listes_et_des_menus():
    for couleurs in style.THEMES.values():
        regle = re.search(r'([^{}]*)\{ font-family: "Source Sans 3"; font-size: 10\.5pt; \}', style.feuille(couleurs))
        assert regle, "règle de police absente"
        for classe in ("QAbstractItemView", "QMenuBar", "QMenu"):
            assert classe in regle.group(1)
