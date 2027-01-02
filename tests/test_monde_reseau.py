"""L'état du monde envoyé en réseau tient dans les bornes du relais (un nombre de plus de 100 000 fait couper la connexion :
la météo réglée à la main partait en un seul nombre de plusieurs milliards, essai à deux du 02/01/2027)."""
import json
import re
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RACINE / "reseau" / "relais"))
import salons as S  # noqa: E402


def test_meteo_reglee_dans_les_bornes_du_relais():
    meteo = (RACINE / "moteur" / "scripts" / "meteo.gd").read_text(encoding="utf-8")
    table = json.loads(re.search(r"const BORNES: Dictionary = (\{.*?\})", meteo, re.S).group(1))
    plus_grand = 1
    for lo, hi, pas in table.values():
        plus_grand *= round((hi - lo) / pas) + 1
    q = plus_grand - 1
    x = [20455.0, 86399.99, 60.0, 3.0, 32767.0, q % 100000, q // 100000 % 100000, q // 10**10 + 64 * 1023]
    m = S.valider(json.dumps({"t": "lignes", "d": [["monde", 3.0, 0.0, 0.0, 0, 0, 0.0, x]], "tc": 1.0}))
    recu = m["d"][0][7]
    assert int(recu[5]) + 100000 * int(recu[6]) + 10**10 * (int(recu[7]) % 64) == q and recu[7] // 64 == 1023
    reseau = (RACINE / "moteur" / "scripts" / "reseau_client.gd").read_text(encoding="utf-8")
    envoi = reseau.split("func _monde_local() -> Array:")[1].split("\nfunc ")[0]
    assert "float(c % 4)" in envoi and "q / 10000000000" in envoi
