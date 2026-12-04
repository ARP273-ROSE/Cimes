//! Station de démonstration : relief et lignes entièrement synthétiques, reproductibles.
//! Aucune donnée réelle : elle peut être publiée, testée et mesurée partout.

use cimes_coeur::Resultat;
use cimes_coeur::alea::Alea;
use cimes_coeur::geo::Origine;
use cimes_coeur::ligne::{Famille, Galets, Ligne, Nature, Pylone};
use cimes_coeur::relief::Relief;
use cimes_coeur::station::{Bilingue, Credit, Descripteur, FORMAT};

/// Descripteur de la station de démonstration.
pub(crate) fn descripteur() -> Descripteur {
    Descripteur {
        format: FORMAT,
        id: "demo".into(),
        nom: Bilingue { fr: "Station de démonstration".into(), en: "Demo resort".into() },
        pays: "FR".into(),
        version: "2026.12.1".into(),
        origine: Origine { lat: 45.0, lon: 6.0 },
        fuseau: "Europe/Paris".into(),
        ouverture: 525,
        fermeture: 1005,
        credits: vec![Credit {
            source: "Données synthétiques produites par Cimes".into(),
            licence: "CC0-1.0".into(),
        }],
    }
}

/// Relief (côté en nœuds, pas de 25 m) et `n` lignes posées dessus.
pub(crate) fn fabriquer(cote: u32, n: usize, graine: u64) -> Resultat<(Relief, Vec<Ligne>)> {
    let relief = Relief::synthetique(cote, cote, 25.0, graine)?;
    let origine = descripteur().origine;
    let [x0, z0, x1, z1] = relief.emprise();
    let marge = 0.12 * (x1 - x0);
    let mut alea = Alea::nouveau(graine ^ 0xC1E5);
    let mut lignes = Vec::with_capacity(n);
    let mut essais = 0;
    while lignes.len() < n && essais < n * 50 {
        essais += 1;
        let a = [
            x0 + marge + alea.unite() * (x1 - x0 - 2.0 * marge),
            z0 + marge + alea.unite() * (z1 - z0 - 2.0 * marge),
        ];
        let cap = alea.unite() * std::f64::consts::TAU;
        let longueur = 600.0 + alea.unite() * 1900.0;
        let b = [a[0] + longueur * libm::cos(cap), a[1] + longueur * libm::sin(cap)];
        if b[0] < x0 + marge || b[0] > x1 - marge || b[1] < z0 + marge || b[1] > z1 - marge {
            continue;
        }
        let (h_a, h_b) = (relief.hauteur(a[0], a[1]), relief.hauteur(b[0], b[1]));
        // une remontée monte : on garde le bas en aval, et il faut un vrai dénivelé
        let (aval, amont, h_aval) = if h_a <= h_b { (a, b, h_a) } else { (b, a, h_b) };
        if (h_a - h_b).abs() < 120.0 {
            continue;
        }
        let points = (longueur / 25.0).ceil() as usize;
        let profil: Vec<[f32; 2]> = (0..=points)
            .map(|k| {
                let u = k as f64 / points as f64;
                let (x, z) = (aval[0] + u * (amont[0] - aval[0]), aval[1] + u * (amont[1] - aval[1]));
                [(u * longueur) as f32, relief.hauteur(x, z) - h_aval]
            })
            .collect();
        let rang = lignes.len();
        let (famille, places, vitesse, prefixe, type_long) = match rang % 4 {
            0 => (Famille::TelesiegeDebrayable, 6, 5.0, "tsd6", "télésiège débrayable 6 places"),
            1 => (Famille::Telecabine, 10, 6.0, "tcd10", "télécabine 10 places"),
            2 => (Famille::TelesiegeFixe, 4, 2.3, "tsf4", "télésiège fixe 4 places"),
            _ => (Famille::Teleski, 1, 3.0, "tk", "téléski"),
        };
        let travee = 110.0 + alea.unite() * 60.0;
        let pylones = (1..500u32)
            .map(|k| f64::from(k) * travee)
            .take_while(|d| *d < longueur - 40.0)
            .map(|d| Pylone {
                d: d as f32,
                hauteur: if famille == Famille::Teleski { 7.0 } else { 11.0 + (alea.unite() * 6.0) as f32 },
                hauteur_estimee: true,
                montee: vec![Galets { nombre: 8, nature: Nature::Support }],
                descente: vec![Galets { nombre: 6, nature: Nature::Support }],
            })
            .collect();
        let geo = |p: [f64; 2]| origine.vers_geo(p[0], p[1]);
        lignes.push(Ligne {
            cle: format!("{prefixe}_demo_{rang:03}"),
            nom: format!("Démo {}", rang + 1),
            type_long: type_long.into(),
            constructeur: "Cimes".into(),
            station: "Démonstration".into(),
            quartier: String::new(),
            famille,
            annee: 2026,
            vitesse,
            places,
            debit: 2400.0,
            espacement: if famille == Famille::Teleski { 18.0 } else { 36.0 },
            voie: if famille == Famille::Teleski { 3.0 } else { 6.0 },
            diametre_cable: if famille == Famille::Teleski { 18.0 } else { 46.0 },
            sens_droite: rang % 2 == 0,
            aval: geo(aval),
            amont: geo(amont),
            altitude_aval: h_aval,
            profil,
            pylones,
        });
    }
    Ok((relief, lignes))
}
