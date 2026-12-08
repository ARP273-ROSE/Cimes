#!/usr/bin/env python3
"""Page d'accueil des pages web du jeu : le choix de la station.

    page_choix_web.py SORTIE dossier=Titre[=note] [dossier=Titre[=note] ...]

Chaque station est une page à part (outils/exporter_web.sh stations/X.cimes SORTIE/dossier) ; celle-ci les liste.
Écrit SORTIE/index.html et SORTIE/index.service.worker.js : ce dernier remplace le service du navigateur qu'une
ancienne page de jeu aurait installé à cette adresse, vide ses caches et se retire, pour que le choix s'affiche.
"""
import html
import sys
from pathlib import Path

PAGE = """<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex, nofollow">
<title>Cimes — choisir une station</title>
<style>
  :root {{ color-scheme: dark; }}
  body {{ margin: 0; min-height: 100vh; background: #111a24; color: #e8eef4; font: 17px/1.45 system-ui, sans-serif;
         display: flex; flex-direction: column; align-items: center; }}
  h1 {{ font-weight: 600; margin: 2.2rem 1rem 0.2rem; }}
  p.sous {{ margin: 0 1rem 1.6rem; color: #9fb1c2; text-align: center; }}
  ul {{ list-style: none; padding: 0; margin: 0 1rem 2rem; width: min(40rem, calc(100% - 2rem)); }}
  li {{ margin: 0.7rem 0; }}
  a {{ display: block; padding: 1rem 1.2rem; border-radius: 0.8rem; background: #1c2a3a; color: inherit;
       text-decoration: none; border: 1px solid #2c3f55; }}
  a:hover, a:focus {{ background: #25384d; border-color: #5d8fc0; outline: none; }}
  a strong {{ display: block; font-size: 1.15rem; font-weight: 600; }}
  a span {{ color: #9fb1c2; font-size: 0.92rem; }}
</style>
</head>
<body>
<h1>Cimes</h1>
<p class="sous">Choisissez une station. Le premier chargement prend une à deux minutes.</p>
<ul>
{liste}
</ul>
<script>
  if ("serviceWorker" in navigator) {{
    navigator.serviceWorker.getRegistrations().then(function (rs) {{
      rs.forEach(function (r) {{ if (new URL(r.scope).pathname === new URL(".", location.href).pathname) r.unregister(); }});
    }});
  }}
</script>
</body>
</html>
"""

SERVICE = """// Remplace le service installé par une ancienne page de jeu à cette adresse : vide ses caches, se retire.
self.addEventListener("install", function () { self.skipWaiting(); });
self.addEventListener("activate", function (e) {
  e.waitUntil(caches.keys().then(function (ks) { return Promise.all(ks.map(function (k) { return caches.delete(k); })); })
    .then(function () { return self.registration.unregister(); })
    .then(function () { return self.clients.matchAll({ type: "window" }); })
    .then(function (cs) { cs.forEach(function (c) { c.navigate(c.url); }); }));
});
"""


def main() -> None:
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    sortie = Path(sys.argv[1])
    lignes = []
    for a in sys.argv[2:]:
        dossier, _, reste = a.partition("=")
        titre, _, note = reste.partition("=")
        if not dossier.replace("-", "").isalnum() or not titre:
            raise SystemExit(f"entrée mal formée : {a}")
        note = f"<span>{html.escape(note)}</span>" if note else ""
        lignes.append(f'<li><a href="{dossier}/"><strong>{html.escape(titre)}</strong>{note}</a></li>')
    sortie.mkdir(parents=True, exist_ok=True)
    (sortie / "index.html").write_text(PAGE.format(liste="\n".join(lignes)), encoding="utf-8")
    (sortie / "index.service.worker.js").write_text(SERVICE, encoding="utf-8")


if __name__ == "__main__":
    main()
