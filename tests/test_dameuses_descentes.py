"""Dameuses garées de la station du dépôt : ni une place ni une place de rechange à moins de 9 m d'une descente rejouée
par les skieurs fantômes (fantomes.bin) ; elles seraient traversées."""
import json
import sys
from pathlib import Path

import pytest

np = pytest.importorskip("numpy")
zstandard = pytest.importorskip("zstandard")
pytest.importorskip("scipy")
pytest.importorskip("PIL")
RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "outils"))
import placer_dameuses as P  # noqa: E402


def test_dameuses_loin_des_descentes():
    d = RACINE / "moteur/data/station"
    v = P.variante(zstandard.ZstdDecompressor().decompress((d / "fantomes.bin").read_bytes()[4:]))[0]
    seg = np.concatenate([np.hstack([t[:-1], t[1:]]) for t in (np.array(q[1], float).reshape(-1, 2) for q in v)])
    b = json.loads((d / "dameuses.json").read_text(encoding="utf-8"))
    places = [(q["x"], q["z"]) for q in b["places"]] + [q[:2] for g in b["groupes"] for q in g.get("rechange", [])]
    assert len(places) > 100
    pres = [c for c in places if P.Lieu._pied(seg, np.array(c))[1] < P.DEMI_PISTE]
    assert not pres, "%d places trop près, ex. %s" % (len(pres), pres[:3])
