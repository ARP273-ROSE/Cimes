//! Générateur pseudo-aléatoire déterministe (SplitMix64) : mêmes tirages sur toutes les machines.
//!
//! Sert aux données d'essai et aux tests de robustesse ; jamais à la cryptographie.

/// État du générateur.
#[derive(Debug, Clone)]
pub struct Alea(u64);

impl Alea {
    /// Générateur amorcé par `graine`.
    pub fn nouveau(graine: u64) -> Self {
        Self(graine)
    }

    /// Entier suivant.
    pub fn suivant(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        melange(self.0)
    }

    /// Réel uniforme dans [0, 1[.
    pub fn unite(&mut self) -> f64 {
        (self.suivant() >> 11) as f64 / (1u64 << 53) as f64
    }

    /// Entier uniforme dans [0, n[ (0 si `n` vaut 0).
    pub fn sous(&mut self, n: usize) -> usize {
        if n == 0 { 0 } else { (self.suivant() % n as u64) as usize }
    }
}

/// Mélange d'un entier (fin de SplitMix64) : sert aussi de hachage de coordonnées.
pub fn melange(mut z: u64) -> u64 {
    z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
    z ^ (z >> 31)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn deterministe_et_borne() {
        let mut a = Alea::nouveau(42);
        let mut b = Alea::nouveau(42);
        for _ in 0..1000 {
            let u = a.unite();
            assert!((0.0..1.0).contains(&u));
            assert_eq!(u, b.unite());
        }
        assert_eq!(a.sous(0), 0);
        assert!(a.sous(7) < 7);
    }
}
