//! Câble entre deux appuis : la chaînette.
//!
//! Un câble pesant tendu entre deux points prend la forme `y = a·cosh((x − x₀)/a) + c`, où
//! `a = H / w` est le rapport de la tension horizontale `H` (N) au poids linéique `w` (N/m).
//! Plus `a` est grand, plus le câble est tendu. Les formules sont exactes (pas de parabole).

use crate::erreur::{Erreur, Resultat};

/// Accélération de la pesanteur (m/s²).
pub const G: f64 = 9.81;

/// Rapport portée / paramètre au-delà duquel la chaînette n'a plus de sens physique ici
/// (flèche de plusieurs fois la portée) et où `sinh` perdrait toute précision.
const RAPPORT_MAX: f64 = 8.0;

/// Masse linéique (kg/m) d'un câble à torons de diamètre `d_mm`.
pub fn masse_lineique(d_mm: f64) -> f64 {
    0.0039 * d_mm * d_mm
}

/// Tension horizontale usuelle (N) d'un monocâble de diamètre `d_mm` : 300 kN pour 47 mm.
/// ESTIMÉ : ordre de grandeur relevé à Tignes, pas une note de calcul.
pub fn tension_usuelle(d_mm: f64) -> f64 {
    300_000.0 * (d_mm / 47.0) * (d_mm / 47.0)
}

/// Paramètre `a` (m) d'une portée quand la tension **varie le long de la ligne** : le câble est
/// plus tendu en haut, où il porte tout ce qui pend sous lui. `t_lest` est la tension (N) à
/// l'altitude `y_lest` du dispositif de tension, `w` le poids linéique (N/m), `y_moyen`
/// l'altitude moyenne de la portée et `pente` son angle (rad) : `a = (T_lest + w·Δy)·cos θ / w`.
pub fn parametre_variable(t_lest: f64, w: f64, y_moyen: f64, y_lest: f64, pente: f64) -> Resultat<f64> {
    if !(w.is_finite() && w > 0.0) {
        return Err(Erreur::valeur("cable.w", "poids linéique nul, négatif ou non fini"));
    }
    let tension = t_lest + w * (y_moyen - y_lest);
    let a = tension * libm::cos(pente) / w;
    if !(a.is_finite() && a > 0.0) {
        return Err(Erreur::valeur("cable.tension", "tension nulle ou négative sur cette portée"));
    }
    Ok(a)
}

/// Une portée : câble entre un appui en (0, 0) et un appui en (l, h).
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Portee {
    l: f64,
    h: f64,
    a: f64,
    x0: f64,
    c: f64,
    s0: f64,
}

impl Portee {
    /// Portée de longueur horizontale `l` (m), de dénivelée `h` (m), de paramètre `a` (m).
    pub fn nouvelle(l: f64, h: f64, a: f64) -> Resultat<Self> {
        if !(l.is_finite() && l > 0.0) {
            return Err(Erreur::valeur("portee.l", "longueur nulle, négative ou non finie"));
        }
        if !h.is_finite() {
            return Err(Erreur::valeur("portee.h", "dénivelée non finie"));
        }
        if !(a.is_finite() && a > 0.0) {
            return Err(Erreur::valeur("portee.a", "paramètre nul, négatif ou non fini"));
        }
        if l / a > RAPPORT_MAX {
            return Err(Erreur::valeur("portee.a", "câble trop peu tendu pour cette portée"));
        }
        let x0 = l / 2.0 - a * libm::asinh(h / (2.0 * a * libm::sinh(l / (2.0 * a))));
        let c = -a * libm::cosh(-x0 / a);
        let s0 = libm::sinh(-x0 / a);
        Ok(Self { l, h, a, x0, c, s0 })
    }

    /// Longueur horizontale (m).
    pub fn l(&self) -> f64 {
        self.l
    }

    /// Dénivelée entre les appuis (m).
    pub fn h(&self) -> f64 {
        self.h
    }

    /// Hauteur du câble à l'abscisse horizontale `x`, par rapport au premier appui.
    pub fn y(&self, x: f64) -> f64 {
        self.a * libm::cosh((x - self.x0) / self.a) + self.c
    }

    /// Pente du câble (dy/dx) à l'abscisse `x`.
    pub fn pente(&self, x: f64) -> f64 {
        libm::sinh((x - self.x0) / self.a)
    }

    /// Longueur de câble entre le premier appui et l'abscisse `x`.
    pub fn longueur_jusqua(&self, x: f64) -> f64 {
        self.a * (libm::sinh((x - self.x0) / self.a) - self.s0)
    }

    /// Longueur de câble de la portée.
    pub fn longueur(&self) -> f64 {
        self.longueur_jusqua(self.l)
    }

    /// Abscisse horizontale atteinte après `s` mètres de câble depuis le premier appui
    /// (réciproque exacte de [`Self::longueur_jusqua`]).
    pub fn x_a_longueur(&self, s: f64) -> f64 {
        self.x0 + self.a * libm::asinh(s / self.a + self.s0)
    }

    /// Flèche maximale : plus grand écart vertical entre la corde et le câble.
    pub fn fleche(&self) -> f64 {
        let x = (self.x0 + self.a * libm::asinh(self.h / self.l)).clamp(0.0, self.l);
        self.h * x / self.l - self.y(x)
    }
}

/// Angle (radians) dont le câble est dévié à un appui, entre la portée qui arrive (pente
/// `pente_avant` à son extrémité) et celle qui repart (pente `pente_apres` à son début).
/// Positif : le câble appuie sur les galets (support) ; négatif : il les soulève (compression).
pub fn deviation(pente_avant: f64, pente_apres: f64) -> f64 {
    libm::atan(pente_avant) - libm::atan(pente_apres)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn tension_variable_le_long_de_la_ligne() {
        // télésiège de 319 m de dénivelée, 378 N/m, lest en bas à 300 kN : +121 kN en haut
        let bas = parametre_variable(300_000.0, 378.0, 2_000.0, 2_000.0, 0.0).unwrap();
        let haut = parametre_variable(300_000.0, 378.0, 2_319.0, 2_000.0, 0.0).unwrap();
        assert!((bas - 793.65).abs() < 0.01);
        assert!(((haut - bas) * 378.0 - 120_582.0).abs() < 1.0);
        // sur une pente, la composante horizontale diminue
        assert!(parametre_variable(300_000.0, 378.0, 2_000.0, 2_000.0, 0.5).unwrap() < bas);
        assert!(parametre_variable(1_000.0, 378.0, 0.0, 2_000.0, 0.0).is_err());
        assert!(parametre_variable(300_000.0, 0.0, 0.0, 0.0, 0.0).is_err());
    }

    #[test]
    fn passe_par_les_appuis() {
        for (l, h, a) in
            [(100.0, 0.0, 2000.0), (250.0, 80.0, 1500.0), (60.0, -25.0, 900.0), (400.0, 300.0, 3000.0)]
        {
            let p = Portee::nouvelle(l, h, a).unwrap();
            assert!(p.y(0.0).abs() < 1e-9, "départ");
            assert!((p.y(l) - h).abs() < 1e-8, "arrivée");
        }
    }

    #[test]
    fn fleche_proche_de_la_parabole() {
        // portée horizontale tendue : flèche ≈ l² / (8a)
        let p = Portee::nouvelle(100.0, 0.0, 2000.0).unwrap();
        assert!((p.fleche() - 100.0 * 100.0 / (8.0 * 2000.0)).abs() < 1e-3);
        // la flèche d'une portée inclinée reste positive et du même ordre
        let q = Portee::nouvelle(100.0, 40.0, 2000.0).unwrap();
        assert!(q.fleche() > 0.6 && q.fleche() < 0.75);
    }

    #[test]
    fn longueur_et_reciproque() {
        let p = Portee::nouvelle(250.0, 80.0, 1500.0).unwrap();
        let corde = (250.0f64 * 250.0 + 80.0 * 80.0).sqrt();
        assert!(p.longueur() > corde && p.longueur() < corde * 1.01);
        for x in [0.0, 1.0, 77.7, 125.0, 249.0, 250.0] {
            let s = p.longueur_jusqua(x);
            assert!((p.x_a_longueur(s) - x).abs() < 1e-7);
        }
    }

    #[test]
    fn pente_coherente_avec_la_hauteur() {
        let p = Portee::nouvelle(180.0, 30.0, 1200.0).unwrap();
        let e = 1e-4;
        for x in [10.0, 90.0, 170.0] {
            let numerique = (p.y(x + e) - p.y(x - e)) / (2.0 * e);
            assert!((p.pente(x) - numerique).abs() < 1e-6);
        }
    }

    #[test]
    fn deviation_signee() {
        let avant = Portee::nouvelle(100.0, 20.0, 2000.0).unwrap();
        let apres = Portee::nouvelle(100.0, 5.0, 2000.0).unwrap();
        // le câble monte puis s'aplatit : il appuie sur le pylône
        assert!(deviation(avant.pente(100.0), apres.pente(0.0)) > 0.0);
        assert!(deviation(apres.pente(100.0), avant.pente(0.0)) < 0.0);
    }

    #[test]
    fn refus() {
        assert!(Portee::nouvelle(0.0, 0.0, 1000.0).is_err());
        assert!(Portee::nouvelle(100.0, f64::NAN, 1000.0).is_err());
        assert!(Portee::nouvelle(100.0, 0.0, 0.0).is_err());
        assert!(Portee::nouvelle(10_000.0, 0.0, 100.0).is_err());
    }

    #[test]
    fn ordres_de_grandeur() {
        assert!((masse_lineique(47.0) - 8.6).abs() < 0.1);
        assert!((tension_usuelle(47.0) - 300_000.0).abs() < 1.0);
    }
}
