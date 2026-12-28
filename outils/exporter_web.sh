#!/bin/sh
# Page web du jeu (essai) : une station, cuite dans la page.
#   outils/exporter_web.sh stations/demo.cimes [dossier de sortie, défaut build/web]
# La station est d'abord ouverte et authentifiée avec la liaison native (cimes/cuire_web.gd) : une station non signée
# est refusée. La page ne porte ni la liaison ni le module de calcul (le navigateur ne les charge pas) : la porte y
# recontrôle l'empreinte de chaque fichier, et le moteur calcule avec ses scripts.
# L'export se fait dans une copie du moteur (target/moteur_web) : rien n'est retiré du dossier de travail.
set -eu
ici=$(cd "$(dirname "$0")/.." && pwd)
station=$(realpath "${1:?paquet de station (.cimes)}")
sortie=${2:-$ici/build/web}
copie=$ici/target/moteur_web
mkdir -p "$copie" "$sortie"
sortie=$(realpath "$sortie")
# (seule la ligne de réussite « CUIRE_WEB {…} » fait foi : un refus s'annonce aussi par « CUIRE_WEB refus », et une
# station cuite restée d'un essai interrompu ne doit jamais tenir lieu de celle-ci)
rm -f "$copie.station.cuit"
godot --headless --path "$ici/moteur" -s res://cimes/cuire_web.gd -- --station="$station" \
    --sortie="$copie.station.cuit" 2>&1 | grep -E "^CUIRE_WEB \{" || { echo "station refusée" >&2; exit 3; }
[ -s "$copie.station.cuit" ] || { echo "station refusée" >&2; exit 3; }
python3 - "$ici/moteur" "$copie" <<'PY'
import shutil, sys
src, dst = sys.argv[1], sys.argv[2]
shutil.rmtree(dst, ignore_errors=True)
def hors(dossier, noms):
    rel = dossier[len(src):].strip('/')
    return [n for n in noms if n.endswith(('.gdextension', '.gdextension.uid')) or n == 'station_web.cuit'
            or (rel == '' and n == 'bin') or (rel == 'data' and n == 'station') or (rel == '.godot' and n == 'exported')]
shutil.copytree(src, dst, ignore=hors, symlinks=True)
PY
mv "$copie.station.cuit" "$copie/station_web.cuit"
rm -f "$copie/.godot/extension_list.cfg"
# Module de calcul compilé pour le navigateur (outils/construire_module_web.sh) : joint s'il est là, sinon le moteur
# calcule avec ses scripts (plus lent). La liaison Rust, elle, ne va jamais dans la page.
module=$ici/moteur_cpp/bin_local/libperce_neige.web.template_release.wasm32.nothreads.wasm
avec_module=false
if [ -f "$module" ] && [ "${CIMES_WEB_SANS_MODULE:-0}" != "1" ]; then
    mkdir -p "$copie/bin"
    cp "$module" "$ici/moteur/bin/perce_neige.gdextension" "$copie/bin/"
    avec_module=true
fi
echo "module de calcul dans la page : $avec_module"
python3 - "$copie/export_presets.cfg" "$sortie/index.html" "$avec_module" <<'PY'
import re, sys
p, sortie, module = sys.argv[1], sys.argv[2], sys.argv[3] == "true"
s = open(p, newline='').read()
a = s.index('name="Web"'); b = s.index('[preset.3]')
bloc = s[a:b]
inc = re.search(r'include_filter="([^"]*)"', bloc).group(1).split(',')
inc = [x for x in inc if not x.startswith('data/station/')] + ['station_web.cuit']
bloc = re.sub(r'include_filter="[^"]*"', 'include_filter="%s"' % ','.join(inc), bloc)
exc = re.search(r'exclude_filter="([^"]*)"', bloc).group(1).split(',')
exc = [x for x in exc if not x.startswith('data/station/')] + ['data/station/*', 'bench_*', 'cimes/banc_*']
bloc = re.sub(r'exclude_filter="[^"]*"', 'exclude_filter="%s"' % ','.join(exc), bloc)
bloc = re.sub(r'export_path="[^"]*"', 'export_path="%s"' % sortie, bloc)
bloc = re.sub(r'variant/extensions_support=\w+', 'variant/extensions_support=%s' % ('true' if module else 'false'), bloc)
open(p, 'w', newline='').write(s[:a] + bloc + s[b:])
PY
godot --headless --path "$copie" --import >/dev/null 2>&1 || true
godot --headless --path "$copie" --export-release "Web" 2>&1 | grep -E "ERROR|error" | grep -viE "fontconfig|system_font" | head -5 || true
test -f "$sortie/index.wasm" || { echo "export web échoué" >&2; exit 1; }
# (pas de ligne de commande dans un navigateur : les réglages de lancement sont inscrits dans la page)
python3 - "$sortie/index.html" "$ici/outils/attente_web.jpg" <<'PY'
import html, os, sys
p = sys.argv[1]
s = open(p).read()
assert s.count('"args":[]') == 1, "réglages de lancement introuvables dans la page"
s = s.replace('"args":[]', '"args":["--","--depart=domaine","--langue=fr","--heure-jeu=2026-02-15T11:00"]')
# Avant le moteur (téléchargement) : le même paysage que l'écran de chargement du jeu, et sa barre — pas le logo du moteur.
import shutil
shutil.copyfile(sys.argv[2], os.path.join(os.path.dirname(p), 'attente.jpg'))
assert s.count('</head>') == 1 and s.count('id="status-splash"') == 1
s = s.replace('</head>', """<style>
#status { background: #0b1230 url(attente.jpg) 50% 100% / cover no-repeat; }
#status::before { content: ""; position: absolute; inset: 60% 0 0 0; background: linear-gradient(rgba(5,8,23,0), rgba(5,8,23,.8)); }
#status-splash { display: none !important; }
#status-progress { appearance: none; -webkit-appearance: none; left: 6%; right: 6%; bottom: max(8vmin, 56px); width: 88%; height: max(.68vmin, 4px);
  margin: 0; border: 0; border-radius: 9px; overflow: hidden; background: rgba(204,219,255,.2); }
#status-progress::-webkit-progress-bar { background: transparent; }
#status-progress::-webkit-progress-value { background: rgba(214,226,255,.75); border-radius: 9px; }
#status-progress::-moz-progress-bar { background: rgba(214,226,255,.75); border-radius: 9px; }
</style>
</head>""")
# CIMES_WEB_RETOUR=../ : un lien discret vers la page du choix des stations (outils/page_choix_web.py)
retour = os.environ.get('CIMES_WEB_RETOUR', '')
if retour:
    assert s.count('</body>') == 1
    s = s.replace('</body>', '<a href="%s" style="position:fixed;left:8px;bottom:8px;z-index:20;padding:6px 10px;border-radius:8px;'
                  'background:rgba(20,30,42,.72);color:#e8eef4;font:14px system-ui,sans-serif;text-decoration:none">'
                  '&#8592; Stations</a></body>' % html.escape(retour, quote=True))
open(p, 'w').write(s)
PY
du -sh "$sortie" | cut -f1
