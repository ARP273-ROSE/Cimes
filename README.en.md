# Cimes

*[Version française](README.md)*

Ski resort simulator. Ski on the real terrain, ride the lifts, drive the groomer, by day or by night, alone or with
others.

![Skiing down](docs/captures/ski.jpg)

## Play

- **Windows**: download `Cimes-Setup.exe` from the [releases page](https://github.com/ARP273-ROSE/Cimes/releases/latest).
- **Linux** (x86_64): the `Cimes-…-linux-x86_64.tar.gz` archive, on the same page.
- **Browser**, computer or tablet, nothing to install: <https://cimes.giff.re> (simpler picture).

Latest version: see [Releases](https://github.com/ARP273-ROSE/Cimes/releases). What's new: [changelog](JOURNAL.md) (in
French).

**[Player's manual](docs/MANUAL.en.md)**: installing, controls, lifts, groomer, playing together, troubleshooting.

## Six resorts

Tignes – Val d'Isère · Les 3 Vallées · Les Portes du Soleil · Vallée de Chamonix · Zermatt – Cervinia ·
Praz de Lys – Sommand

Lifts and runs are in their real places, from OpenStreetMap. What the data lacks (some towers, chairs or speeds) is
estimated. Optional high-definition scenery can be downloaded from the launcher.

![The launcher, resorts sorted by country and range](docs/captures/lanceur.en.jpg)

| | |
|---|---|
| ![Chairlift with a large bail](docs/captures/telesiege.jpg) | ![Gondola at night](docs/captures/cabine_nuit.jpg) |
| ![Groomer at night](docs/captures/dameuse.jpg) | ![Underground funicular](docs/captures/funiculaire.jpg) |

## For developers

One shared engine, one package per resort:

- **Computing core in Rust** (`crates/`): terrain, cables, lifts, meshes, reading and verifying packages.
- **3D engine** (`moteur/`, Godot 4.6): terrain, lifts, physics, sounds, and a C++ module (`moteur_cpp/`).
- **Launcher** (`cimes_lanceur/`, PyQt6), in French and English: it verifies every resort before starting it.
- **Resorts**: `.cimes` files, data only, signed.
- **Multiplayer**: relay in `reseau/relais/`.

In `docs/` (in French): [decisions](docs/DECISIONS.md), [adding a resort](docs/NOUVELLE_STATION.md),
[measured performance](docs/PERFORMANCES.md), [security](docs/SECURITE.md).

### Try from source

```sh
docker build -t cimes-rust -f outils/Dockerfile.rust outils   # pinned Rust toolchain (or rustup)
outils/construire_moteur.sh                                    # tool + Godot binding
# engine C++ module: see moteur_cpp/ (SCons, godot-cpp), library goes to moteur/bin/
godot --headless --path moteur --import                        # once
pip install -r requirements.txt
python run.py                                                  # launcher
```

Godot 4.6 must be installed (`godot` on the path).

### Checks

```sh
outils/cargo.sh test --workspace
outils/cargo.sh clippy --workspace --all-targets -- -D warnings
outils/cargo.sh deny check && outils/cargo.sh audit
python -m pytest tests
```

## License and data

Code under the MIT license. Maps, terrain and buildings: © OpenStreetMap contributors (ODbL), IGN (Licence Ouverte
Etalab 2.0), © swisstopo, Swiss Federal Statistical Office, Regione Autonoma Valle d'Aosta and Regione Piemonte (CC BY 4.0),
modified data. Thanks to remontees-mecaniques.net and to the channels Gondelbahn Monde, lorirocks777 and AKSense - Zurich.

Full list of sources, sounds, typefaces and licences (in French): [docs/CREDITS.md](docs/CREDITS.md).
