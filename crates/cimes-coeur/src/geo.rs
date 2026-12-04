//! Repère d'une station : plan tangent local, en mètres, autour d'une origine géographique.
//!
//! Convention (celle du simulateur de Tignes, gardée pour reprendre ses données) :
//! x vers l'est, y vers le haut, z vers le sud.

use crate::erreur::{Erreur, Resultat};
use serde::{Deserialize, Serialize};

/// Mètres par degré de latitude (sphère de référence du projet).
pub const M_PAR_DEGRE: f64 = 111_320.0;

/// Origine géographique du repère local.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Origine {
    /// Latitude en degrés.
    pub lat: f64,
    /// Longitude en degrés.
    pub lon: f64,
}

impl Origine {
    /// Origine vérifiée ; les pôles sont exclus (le plan tangent n'y a plus de sens).
    pub fn nouvelle(lat: f64, lon: f64) -> Resultat<Self> {
        let o = Self { lat, lon };
        o.valider()?;
        Ok(o)
    }

    /// Vérifie les bornes.
    pub fn valider(&self) -> Resultat<()> {
        if !(self.lat.is_finite() && self.lat.abs() <= 85.0) {
            return Err(Erreur::valeur("origine.lat", "latitude hors de ±85°"));
        }
        if !(self.lon.is_finite() && self.lon.abs() <= 180.0) {
            return Err(Erreur::valeur("origine.lon", "longitude hors de ±180°"));
        }
        Ok(())
    }

    fn m_par_degre_lon(&self) -> f64 {
        M_PAR_DEGRE * libm::cos(self.lat.to_radians())
    }

    /// (latitude, longitude) → (x, z) en mètres.
    pub fn vers_local(&self, lat: f64, lon: f64) -> [f64; 2] {
        [(lon - self.lon) * self.m_par_degre_lon(), -(lat - self.lat) * M_PAR_DEGRE]
    }

    /// (x, z) en mètres → (latitude, longitude).
    pub fn vers_geo(&self, x: f64, z: f64) -> [f64; 2] {
        [self.lat - z / M_PAR_DEGRE, self.lon + x / self.m_par_degre_lon()]
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn aller_retour_et_axes() {
        let o = Origine::nouvelle(45.45, 6.9).unwrap();
        let [x, z] = o.vers_local(45.46, 6.91);
        assert!(x > 0.0, "l'est est en x positif");
        assert!(z < 0.0, "le nord est en z négatif");
        assert!((z + 1113.2).abs() < 0.01);
        let [lat, lon] = o.vers_geo(x, z);
        assert!((lat - 45.46).abs() < 1e-12 && (lon - 6.91).abs() < 1e-12);
    }

    #[test]
    fn bornes() {
        assert!(Origine::nouvelle(90.0, 0.0).is_err());
        assert!(Origine::nouvelle(0.0, 181.0).is_err());
        assert!(Origine::nouvelle(f64::NAN, 0.0).is_err());
    }
}
