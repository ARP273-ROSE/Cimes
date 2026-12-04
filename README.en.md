# Cimes

Ski resort simulator: **one shared engine, one package per resort**.

*[Version française](README.md)*

- **Computing core in Rust**: terrain, cables, lifts, meshes; parallel, no `unsafe`.
- **Rendering by Godot 4.6**, bound to the core through a thin layer.
- **Launcher** (PyQt6) in French and English: every resort is verified before it starts.
- **Resorts**: `.cimes` files, data only, signed.

Status: 0.1.0 foundation, not released. See `docs/` (in French).

## Try from source

```sh
docker build -t cimes-rust -f outils/Dockerfile.rust outils   # pinned Rust toolchain (or rustup)
outils/construire_moteur.sh                                    # tool + Godot binding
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
IGN — RGE ALTI (Licence Ouverte Etalab 2.0). Source Sans 3 typeface (SIL OFL 1.1).
