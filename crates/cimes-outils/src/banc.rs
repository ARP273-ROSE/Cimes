//! Bancs de mesure du cœur sur la machine hôte : temps réels, un fil contre tous les fils,
//! instructions de base contre le meilleur niveau. Rien n'est annoncé sans être mesuré ici.

use crate::demo;
use cimes_coeur::acceleration::{self, Niveau};
use cimes_coeur::hote::Hote;
use cimes_coeur::ligne::{self, Trace};
use cimes_coeur::maillage::{self, Affine, Maillage};
use cimes_coeur::paquet::{Constructeur, Paquet, Politique};
use cimes_coeur::relief::Tuile;
use cimes_coeur::{Resultat, parallele};
use serde::Serialize;
use std::hint::black_box;
use std::time::Instant;

/// Une mesure.
#[derive(Debug, Serialize)]
pub(crate) struct Mesure {
    /// Nom du banc.
    pub banc: &'static str,
    /// Ce qui est traité à chaque passe.
    pub charge: String,
    /// Meilleur temps sur un fil, instructions de base (ms).
    pub ms_1_fil_base: f64,
    /// Meilleur temps sur un fil, meilleur niveau (ms).
    pub ms_1_fil: f64,
    /// Meilleur temps sur tous les fils, meilleur niveau (ms).
    pub ms_tous_fils: f64,
    /// Gain du niveau d'instructions (× sur un fil).
    pub gain_instructions: f64,
    /// Gain du parallélisme (×).
    pub gain_fils: f64,
}

/// Rapport complet.
#[derive(Debug, Serialize)]
pub(crate) struct Rapport {
    /// Machine.
    pub hote: Hote,
    /// Fils utilisés pour la colonne « tous les fils ».
    pub fils: usize,
    /// Mesures.
    pub mesures: Vec<Mesure>,
}

fn meilleur(passes: u32, mut f: impl FnMut()) -> f64 {
    let mut mini = f64::INFINITY;
    for _ in 0..passes {
        let t = Instant::now();
        f();
        mini = mini.min(t.elapsed().as_secs_f64() * 1e3);
    }
    mini
}

fn mesurer(banc: &'static str, charge: String, passes: u32, fils: usize, f: impl Fn() + Sync) -> Mesure {
    let reel = acceleration::niveau();
    acceleration::plafonner(Niveau::Base);
    let ms_1_fil_base = parallele::avec_fils(1, || meilleur(passes, &f));
    acceleration::plafonner(reel);
    let ms_1_fil = parallele::avec_fils(1, || meilleur(passes, &f));
    let ms_tous_fils = parallele::avec_fils(fils, || meilleur(passes, &f));
    Mesure {
        banc,
        charge,
        ms_1_fil_base,
        ms_1_fil,
        ms_tous_fils,
        gain_instructions: ms_1_fil_base / ms_1_fil,
        gain_fils: ms_1_fil / ms_tous_fils,
    }
}

/// Lance tous les bancs. `leger` réduit les charges (essai rapide, CI).
pub(crate) fn lancer(leger: bool) -> Resultat<Rapport> {
    let hote = Hote::detecter();
    let fils = hote.reglage(None).fils_calcul;
    let passes = if leger { 3 } else { 7 };
    let (cote, n_lignes) = if leger { (513, 40) } else { (2049, 200) };
    let (relief, lignes) = demo::fabriquer(cote, n_lignes, 2026)?;
    let origine = demo::descripteur().origine;
    let mut mesures = Vec::new();

    let par_cote = (cote - 1) / 128;
    let tuiles: Vec<Tuile> = (0..par_cote)
        .flat_map(|j| (0..par_cote).map(move |i| Tuile::carree(i * 128, j * 128, 127, 1)))
        .collect();
    mesures.push(mesurer(
        "relief_tuiles",
        format!("{} tuiles de 127 × 127 mailles", tuiles.len()),
        passes,
        fils,
        || {
            black_box(relief.tuiles(&tuiles, [0.0; 3]).map_or(0, |t| t.len()));
        },
    ));

    let points: Vec<[f64; 2]> = {
        let [x0, z0, x1, z1] = relief.emprise();
        let mut alea = cimes_coeur::alea::Alea::nouveau(5);
        (0..if leger { 200_000 } else { 2_000_000 })
            .map(|_| [x0 + alea.unite() * (x1 - x0), z0 + alea.unite() * (z1 - z0)])
            .collect()
    };
    mesures.push(mesurer(
        "relief_hauteurs",
        format!("{} points au hasard", points.len()),
        passes,
        fils,
        || {
            black_box(relief.hauteurs(&points).len());
        },
    ));

    let fut = Maillage::cylindre(0.4, 12.0, 24);
    let n_pieces = if leger { 2_000 } else { 20_000 };
    let pieces: Vec<(&Maillage, Affine)> = (0..n_pieces)
        .map(|i| (&fut, Affine::lacet(0.6, 0.8, [i as f32 * 1.5, 0.0, (i % 97) as f32])))
        .collect();
    mesures.push(mesurer(
        "fusion_maillages",
        format!("{n_pieces} pièces de {} sommets", fut.positions.len()),
        passes,
        fils,
        || {
            black_box(maillage::fusionner(&pieces).map_or(0, |m| m.indices.len()));
        },
    ));

    mesures.push(mesurer("tracer_lignes", format!("{} lignes", lignes.len()), passes, fils, || {
        black_box(ligne::tracer(&lignes, &origine).len());
    }));

    let traces: Vec<Trace> = ligne::tracer(&lignes, &origine).into_iter().filter_map(Result::ok).collect();
    let vehicules: usize = traces.iter().map(Trace::vehicules).sum();
    let mut tampon = vec![0f32; vehicules * 12];
    let cellule = std::sync::Mutex::new(&mut tampon);
    mesures.push(mesurer(
        "poser_vehicules",
        format!("{vehicules} véhicules sur {} lignes (une image)", traces.len()),
        passes * 5,
        fils,
        || {
            if let Ok(mut t) = cellule.lock() {
                black_box(ligne::poser_tout(&traces, 1234.5, [0.0; 3], &mut t));
            }
        },
    ));

    let mut constructeur = Constructeur::nouveau(demo::descripteur())?;
    let bloc = relief.encoder();
    for k in 0..16 {
        constructeur.ajouter(&format!("relief/bloc_{k:02}.bin"), bloc.clone())?;
    }
    let octets = constructeur.ecrire(Some(&[3; 32]))?;
    let politique = Politique::Signe(vec![cimes_coeur::paquet::cle_publique(&[3; 32])]);
    mesures.push(mesurer(
        "ouvrir_paquet",
        format!("{:.1} Mio signés, 16 entrées (copie comprise)", octets.len() as f64 / 1_048_576.0),
        passes,
        fils,
        || {
            black_box(Paquet::ouvrir(octets.clone(), &politique).map_or(0, |p| p.taille()));
        },
    ));

    Ok(Rapport { hote, fils, mesures })
}
