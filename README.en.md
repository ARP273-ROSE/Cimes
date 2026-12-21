# Cimes

Ski resort simulator: **one shared engine, one package per resort**.

*[Version française](README.md)*

- **Computing core in Rust**: terrain, cables, lifts, meshes; parallel, no `unsafe`.
- **3D engine** (`moteur/`, Godot 4.6): the Tignes – Val d'Isère simulator's engine, taken over
  whole — high-definition terrain, detailed lifts, physics, sounds, C++ module (`moteur_cpp/`).
- **Launcher** (PyQt6) in French and English: every resort is verified before it starts.
- **Resorts**: `.cimes` files, data only, signed.

Status: 0.1.0 foundation, not released. See `docs/` (in French).

## Try from source

```sh
docker build -t cimes-rust -f outils/Dockerfile.rust outils   # pinned Rust toolchain (or rustup)
outils/construire_moteur.sh                                    # tool + Godot binding
# engine C++ module: see moteur_cpp/ (SCons, godot-cpp), library goes to moteur/bin/
godot --headless --path moteur --import                        # once
pip install -r requirements.txt
python run.py                                                  # launcher
```

Godot 4.6 must be installed (`godot` on the path).

## Checks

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
Marmot whistles (`moteur/sounds/marmotte_sifflement_*.wav`): excerpts of “Alpine marmot call”, TanguyLoïs,
Wikimedia Commons, CC BY-SA 4.0 (cut, filtered, normalised; same terms).
Modèle 3D de dameuse : auteur cgjoe (2020), commande privée, utilisé avec autorisation.
3D model of the gondola cabin (8 and 10 seats): HOSP Creative Design, purchased licence (modified model, logo removed; file not in the repository, used when present).
3D model of the 4-seat chairlift chair: purchased licence (modified model; author not stated in the file; not in the repository, used when present).
Printable 3D kits of the Aiguille du Midi cable car cabin, the "egg" gondola and the "water drop" chair: Idest Design, purchased files (rescaled to real size, assembled, chair adapted to 2 seats; not in the repository, used when present).
3D models of the Omega V cabin, the 3S cabin and tower (cut into head, lattice module and anchor) and the skis and boots: purchased licences (modified models, brand textures not used; authors not stated; not in the repository, used when present).
Sound recordings of the Gornergrat line (rack-railway rolling at three speeds, stop; `modeles_prives/sons/`): private commission, used with permission (outside the repository, used when present; synthesised sounds otherwise).
Aerial tramway sounds (`moteur/sounds/remontees/tph_cabine.wav`, `tph_quai_marche.wav`, `tph_quai_effort.wav`): excerpts of the soundtrack of the video “Meiringen-Reuti”, Gondelbahn Monde channel (https://youtu.be/bahA1ftSevs), used with the author's permission (cut, filtered, looped; `outils/sons_tph_reels.py`).
