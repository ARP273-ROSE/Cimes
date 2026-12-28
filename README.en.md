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

Code under the MIT license. Resort data: © OpenStreetMap contributors (ODbL 1.0);
IGN — RGE ALTI and LiDAR HD (Licence Ouverte Etalab 2.0). Source Sans 3, Liberation Sans and Nunito typefaces (SIL OFL 1.1).
High-definition pack, Swiss side: swissALTI3D, swissSURFACE3D Raster and SWISSIMAGE, source: Federal Office of Topography swisstopo ("© swisstopo", open government data OGD, geo.admin.ch terms of use).
High-mountain ski routes (map and signs): © OpenStreetMap contributors (ODbL 1.0; `piste:type=skitour` and `freeride` ways
and relations, `route=ski`), glaciers included; in and around Switzerland, the "Ski routes" layer
(`ch.swisstopo-karto.skitouren`, produced with the Swiss Alpine Club), source: Federal Office of Topography swisstopo
("© swisstopo", [terms of use](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices): use,
distribution, processing and commercial use allowed, source reference mandatory). Routes simplified, joined and partly
estimated for the game: do not use them in the mountains.
Marmot whistles (`moteur/sounds/marmotte_sifflement_*.wav`): excerpts of “Alpine marmot call”, TanguyLoïs,
Wikimedia Commons, CC BY-SA 4.0 (cut, filtered, normalised; same terms).
Modèle 3D de dameuse : auteur cgjoe (2020), commande privée, utilisé avec autorisation.
3D model of the gondola cabin (8 and 10 seats): HOSP Creative Design, purchased licence (modified model, logo removed; file not in the repository, used when present).
3D model of the 4-seat chairlift chair: purchased licence (modified model; author not stated in the file; not in the repository, used when present).
Printable 3D kits of the Aiguille du Midi cable car cabin, the "egg" gondola and the "water drop" chair: Idest Design, purchased files (rescaled to real size, assembled, chair adapted to 2 seats; not in the repository, used when present).
3D models of the Omega V cabin, the 3S cabin and tower (cut into head, lattice module and anchor) and the skis and boots: purchased licences (modified models, brand textures not used; authors not stated; not in the repository, used when present).
Sound recordings of the Gornergrat line (rack-railway rolling at three speeds, downhill electric braking, stopping, standstill auxiliaries, starting, announcement chime; `modeles_prives/sons/`): private commission, used with permission (outside the repository, used when present; otherwise the recordings below and synthesised sounds; trimmed, filtered, looped; `outils/sons_gornergrat_reels.py`).
Aerial tramway sounds (`moteur/sounds/remontees/tph_cabine.wav`, `tph_quai_marche.wav`, `tph_quai_effort.wav`): excerpts of the soundtrack of the video “Meiringen-Reuti”, Gondelbahn Monde channel (https://youtu.be/bahA1ftSevs), used with the author's permission (cut, filtered, looped; `outils/sons_tph_reels.py`).

Rack railway sounds (`moteur/sounds/trains/prises/train_cremaillere.ogg`, `train_cremaillere_tres_lent.ogg`): excerpts of the soundtrack of a cab-ride video, descent from the Jungfraujoch, lorirocks777 channel (https://youtu.be/XgqSIz25HUw), used with the author's permission (cut, looped, brought to the reference speed).
Train traction, starting, braking and whistle sounds (`moteur/sounds/trains/prises/train_traction.ogg`, `train_demarrage.ogg`, `train_freinage.ogg`, `train_sifflet.ogg`): excerpts from the soundtrack of a video of the climb from Kleine Scheidegg to the Jungfraujoch, channel AKSense - Zurich (https://youtu.be/GtSnut0R_DI), used with the author's permission (trimmed, filtered, looped; `outils/sons_jungfrau_reels.py`).
On-board announcement of the tricable gondola from Grindelwald to the Eiger glacier (`moteur/sounds/remontees/3s_annonce_eiger.ogg`): excerpt from the soundtrack of an in-cabin ride video, channel AKSense - Zurich (https://youtu.be/rExb4ZwZ77A), used with the author's permission (trimmed, filtered; same tool).
