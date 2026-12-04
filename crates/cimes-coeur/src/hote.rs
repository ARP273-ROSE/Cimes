//! Machine hôte : ce qu'elle sait faire, et le réglage de départ qui en découle.
//!
//! Le réglage n'est qu'un point de départ : le régulateur du moteur l'ajuste ensuite d'après
//! les temps d'image mesurés. Il évite seulement de démarrer trop haut sur une petite machine.

use crate::acceleration;
use serde::Serialize;

/// Ce que le cœur a relevé sur la machine.
#[derive(Debug, Clone, Serialize)]
pub struct Hote {
    /// Système (`linux`, `windows`, `macos`…).
    pub systeme: &'static str,
    /// Architecture (`x86_64`, `aarch64`, `wasm32`…).
    pub architecture: &'static str,
    /// Fils d'exécution disponibles pour ce processus (tient compte des limites posées par le système).
    pub fils_disponibles: usize,
    /// Mémoire vive totale en Mio, si le système la donne.
    pub memoire_mio: Option<u64>,
    /// Jeux d'instructions détectés.
    pub instructions: Vec<&'static str>,
    /// Niveau retenu pour les boucles chaudes.
    pub niveau: &'static str,
}

/// Réglage de départ déduit de la machine.
#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
pub struct Reglage {
    /// Fils de calcul du cœur (un fil est laissé au moteur et au système).
    pub fils_calcul: usize,
    /// Tuiles de relief préparées en même temps.
    pub tuiles_en_parallele: usize,
    /// Classe de machine : 0 modeste, 1 moyenne, 2 forte.
    pub classe: u8,
}

impl Hote {
    /// Relève la machine courante.
    pub fn detecter() -> Self {
        let fils_disponibles = std::thread::available_parallelism().map_or(1, std::num::NonZero::get);
        Self {
            systeme: std::env::consts::OS,
            architecture: std::env::consts::ARCH,
            fils_disponibles,
            memoire_mio: memoire_mio(),
            instructions: instructions(),
            niveau: acceleration::niveau().nom(),
        }
    }

    /// Réglage de départ. `memoire_mio` connue par ailleurs (le moteur 3D la donne sur tous les
    /// systèmes) remplace celle du relevé.
    pub fn reglage(&self, memoire_mio: Option<u64>) -> Reglage {
        let memoire = memoire_mio.or(self.memoire_mio);
        let fils_calcul = self.fils_disponibles.saturating_sub(1).clamp(1, 32);
        let classe = match (self.fils_disponibles, memoire) {
            (..=2, _) | (_, Some(..=3_500)) => 0,
            (..=6, _) | (_, Some(..=12_000)) => 1,
            _ => 2,
        };
        Reglage { fils_calcul, tuiles_en_parallele: fils_calcul.min(8), classe }
    }
}

fn memoire_mio() -> Option<u64> {
    #[cfg(target_os = "linux")]
    {
        let texte = std::fs::read_to_string("/proc/meminfo").ok()?;
        let ligne = texte.lines().find(|l| l.starts_with("MemTotal:"))?;
        let ko: u64 = ligne.split_whitespace().nth(1)?.parse().ok()?;
        Some(ko / 1024)
    }
    #[cfg(not(target_os = "linux"))]
    {
        None
    }
}

fn instructions() -> Vec<&'static str> {
    #[allow(unused_mut)]
    let mut v = Vec::new();
    #[cfg(target_arch = "x86_64")]
    {
        macro_rules! relever {
            ($($nom:tt),*) => { $( if std::arch::is_x86_feature_detected!($nom) { v.push($nom); } )* };
        }
        relever!("sse4.2", "avx", "avx2", "fma", "avx512f", "sha");
    }
    #[cfg(target_arch = "aarch64")]
    {
        v.push("neon");
        if std::arch::is_aarch64_feature_detected!("sha2") {
            v.push("sha2");
        }
    }
    #[cfg(all(target_arch = "wasm32", target_feature = "simd128"))]
    v.push("simd128");
    v
}

#[cfg(test)]
mod tests {
    use super::*;

    fn hote(fils: usize, memoire: Option<u64>) -> Hote {
        Hote {
            systeme: "essai",
            architecture: "essai",
            fils_disponibles: fils,
            memoire_mio: memoire,
            instructions: vec![],
            niveau: "base",
        }
    }

    #[test]
    fn releve_plausible() {
        let h = Hote::detecter();
        assert!(h.fils_disponibles >= 1);
        assert!(h.reglage(None).fils_calcul >= 1);
    }

    #[test]
    fn classes() {
        assert_eq!(
            hote(1, None).reglage(None),
            Reglage { fils_calcul: 1, tuiles_en_parallele: 1, classe: 0 }
        );
        assert_eq!(hote(4, Some(8_000)).reglage(None).classe, 1);
        assert_eq!(hote(12, Some(32_000)).reglage(None).classe, 2);
        // beaucoup de fils mais peu de mémoire : machine modeste
        assert_eq!(hote(12, Some(32_000)).reglage(Some(3_000)).classe, 0);
        assert_eq!(hote(128, None).reglage(None).fils_calcul, 32);
    }
}
