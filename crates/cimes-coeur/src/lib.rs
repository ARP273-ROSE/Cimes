//! Cœur de calcul de Cimes.
//!
//! Tout ce qui se calcule sans moteur 3D : description d'une station, relief, câbles (chaînette),
//! lignes de remontées et pose des véhicules, maillages, paquets de station signés.
//!
//! Règles du cœur :
//! - aucune donnée lue n'est crue : tailles bornées, nombres finis, empreintes et signature vérifiées ;
//! - aucun `panic` sur une donnée abîmée : tout passe par [`erreur::Erreur`] ;
//! - `unsafe` interdit, sauf dans [`acceleration`] (choix du jeu d'instructions à l'exécution) ;
//! - mêmes résultats sur toutes les machines : fonctions transcendantes de `libm`, pas de
//!   multiplication-addition fusionnée, le nombre de fils ne change jamais un résultat.
#![cfg_attr(test, allow(clippy::unwrap_used, clippy::expect_used, clippy::panic, clippy::float_cmp))]

pub mod acceleration;
pub mod alea;
pub mod binaire;
pub mod cable;
pub mod entrainement;
pub mod erreur;
pub mod geo;
pub mod hote;
pub mod ligne;
pub mod maillage;
pub mod pack;
pub mod paquet;
pub mod parallele;
pub mod relief;
pub mod station;

pub use erreur::{Erreur, Resultat};

/// Version du cœur (celle du paquet Cargo).
pub const VERSION: &str = env!("CARGO_PKG_VERSION");
