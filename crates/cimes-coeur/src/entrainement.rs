//! Entraînement d'un appareil : le véhicule au bout de son câble élastique.
//!
//! Modèle commun à tous les appareils tirés par un câble (funiculaire, téléphérique, 3S…),
//! repris du funiculaire de Tignes, où il a été calé sur l'observation. La poulie motrice
//! impose son mouvement ; le véhicule pend à son brin, ressort de raideur `k = EA / L`
//! (`L` = câble déroulé entre la poulie et le véhicule), et s'en écarte quand elle accélère :
//!
//! ```text
//! m·x'' = −k·x − c·x' − m·a_poulie        c = 2ζ·√(k·m)
//! ```
//!
//! `x` est l'écart du véhicule à la position qu'il aurait au bout d'un câble rigide (m, positif
//! vers la poulie). Le pas de temps est intégré **exactement** (solution de l'oscillateur amorti
//! pour une accélération constante sur le pas) : stable et identique quelle que soit la cadence
//! d'affichage, ce que n'est pas une intégration d'Euler.

use crate::cable::G;
use crate::erreur::{Erreur, Resultat};

/// Longueur de brin en dessous de laquelle le câble est tenu pour rigide (m) : véhicule contre
/// la poulie, la raideur tendrait vers l'infini.
pub const LONGUEUR_MIN: f64 = 1.0;

/// Brin de câble élastique entre la poulie motrice et un véhicule.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Brin {
    ea: f64,
    zeta: f64,
}

/// Écart d'un véhicule à sa position « câble rigide ».
#[derive(Debug, Clone, Copy, PartialEq, Default)]
pub struct Ecart {
    /// Écart (m), positif vers la poulie.
    pub x: f64,
    /// Vitesse de l'écart (m/s).
    pub v: f64,
}

impl Brin {
    /// Brin de rigidité `ea` (N : module × section, câble et machinerie compris) et
    /// d'amortissement réduit `zeta` (sans unité, entre 0 et 1 exclus).
    pub fn nouveau(ea: f64, zeta: f64) -> Resultat<Self> {
        if !(ea.is_finite() && ea > 0.0) {
            return Err(Erreur::valeur("brin.ea", "rigidité nulle, négative ou non finie"));
        }
        if !(zeta.is_finite() && zeta > 0.0 && zeta < 1.0) {
            return Err(Erreur::valeur("brin.zeta", "amortissement hors de ]0 ; 1["));
        }
        Ok(Self { ea, zeta })
    }

    /// Raideur du brin (N/m) pour une longueur déroulée `longueur` (m).
    pub fn raideur(&self, longueur: f64) -> f64 {
        self.ea / longueur.max(LONGUEUR_MIN)
    }

    /// Pulsation propre (rad/s) d'une masse `masse` (kg : véhicule chargé + un tiers du brin).
    pub fn pulsation(&self, masse: f64, longueur: f64) -> Resultat<f64> {
        if !(masse.is_finite() && masse > 0.0) {
            return Err(Erreur::valeur("brin.masse", "masse nulle, négative ou non finie"));
        }
        if !longueur.is_finite() {
            return Err(Erreur::valeur("brin.longueur", "longueur non finie"));
        }
        Ok(libm::sqrt(self.raideur(longueur) / masse))
    }

    /// Période propre (s).
    pub fn periode(&self, masse: f64, longueur: f64) -> Resultat<f64> {
        Ok(2.0 * core::f64::consts::PI / self.pulsation(masse, longueur)?)
    }

    /// Retard établi (m) du véhicule quand la poulie accélère de `a_poulie` (m/s²) : `m·a / k`.
    pub fn retard(&self, masse: f64, longueur: f64, a_poulie: f64) -> Resultat<f64> {
        let w = self.pulsation(masse, longueur)?;
        Ok(a_poulie / (w * w))
    }

    /// Allongement du brin (m) quand la charge augmente de `delta_masse` (kg) sur une pente
    /// d'angle `pente` (rad) : l'affaissement d'une rame à quai pendant l'embarquement.
    pub fn affaissement(&self, delta_masse: f64, pente: f64, longueur: f64) -> f64 {
        delta_masse * G * libm::sin(pente) / self.raideur(longueur)
    }

    /// Temps (s) pour que l'enveloppe d'un rebond d'amplitude `amplitude` passe sous `seuil` :
    /// le délai physique avant d'ouvrir les portes.
    pub fn stabilisation(&self, masse: f64, longueur: f64, amplitude: f64, seuil: f64) -> Resultat<f64> {
        if !(seuil.is_finite() && seuil > 0.0 && amplitude.is_finite()) {
            return Err(Erreur::valeur("brin.seuil", "seuil nul, négatif ou non fini"));
        }
        let w = self.pulsation(masse, longueur)?;
        let rapport = amplitude.abs() / seuil;
        Ok(if rapport <= 1.0 { 0.0 } else { libm::log(rapport) / (self.zeta * w) })
    }

    /// Raideur (N/m) d'un véhicule tenu des deux côtés : le brin moteur de longueur `longueur`
    /// et, en parallèle, un câble de retour de rigidité `ea_retour` (N) et de longueur
    /// `longueur_retour` (m) — le câble inférieur d'un funiculaire à deux véhicules. Un retour
    /// de rigidité nulle redonne le brin seul.
    pub fn raideur_avec_retour(&self, longueur: f64, ea_retour: f64, longueur_retour: f64) -> Resultat<f64> {
        if !(ea_retour.is_finite() && ea_retour >= 0.0 && longueur.is_finite() && longueur_retour.is_finite())
        {
            return Err(Erreur::valeur("brin.retour", "câble de retour négatif ou non fini"));
        }
        Ok(self.raideur(longueur) + ea_retour / longueur_retour.max(LONGUEUR_MIN))
    }

    /// Avance l'écart d'un pas `dt` (s), la poulie accélérant de `a_poulie` (m/s²) pendant le
    /// pas. Exact pour une accélération constante sur le pas, quel que soit `dt`.
    pub fn avancer(
        &self,
        ecart: Ecart,
        masse: f64,
        longueur: f64,
        a_poulie: f64,
        dt: f64,
    ) -> Resultat<Ecart> {
        if !longueur.is_finite() {
            return Err(Erreur::valeur("brin.longueur", "longueur non finie"));
        }
        self.avancer_raideur(ecart, masse, self.raideur(longueur), a_poulie, dt)
    }

    /// Comme [`Brin::avancer`], la raideur (N/m) étant donnée — brin seul ou avec retour.
    pub fn avancer_raideur(
        &self,
        ecart: Ecart,
        masse: f64,
        raideur: f64,
        a_poulie: f64,
        dt: f64,
    ) -> Resultat<Ecart> {
        if !(dt.is_finite() && dt >= 0.0) {
            return Err(Erreur::valeur("brin.dt", "pas de temps négatif ou non fini"));
        }
        if !(a_poulie.is_finite() && ecart.x.is_finite() && ecart.v.is_finite()) {
            return Err(Erreur::valeur("brin.etat", "état ou accélération non finis"));
        }
        if !(masse.is_finite() && masse > 0.0 && raideur.is_finite() && raideur > 0.0) {
            return Err(Erreur::valeur("brin.masse", "masse ou raideur nulle, négative ou non finie"));
        }
        let w = libm::sqrt(raideur / masse);
        // équilibre sous l'accélération du pas, puis oscillation libre amortie autour de lui
        let equilibre = -a_poulie / (w * w);
        let y = ecart.x - equilibre;
        let amorti = self.zeta * w;
        let wd = w * libm::sqrt(1.0 - self.zeta * self.zeta);
        let (sinus, cosinus) = (libm::sin(wd * dt), libm::cos(wd * dt));
        let enveloppe = libm::exp(-amorti * dt);
        let b = (ecart.v + amorti * y) / wd;
        let x = equilibre + enveloppe * (y * cosinus + b * sinus);
        let v = enveloppe * (ecart.v * cosinus - (w * w * y + amorti * ecart.v) / wd * sinus);
        Ok(Ecart { x, v })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Valeurs du funiculaire de Tignes : EA effectif 7e7 N, ζ 0,15.
    fn brin() -> Brin {
        Brin::nouveau(7.0e7, 0.15).unwrap()
    }

    #[test]
    fn periode_et_retard_du_funiculaire_en_gare_basse() {
        // rame pleine + un tiers du brin, 3,4 km de câble : 8,7 s et 58 cm à 0,30 m/s² (relevés)
        let (masse, longueur) = (39_800.0, 3_400.0);
        assert!((brin().periode(masse, longueur).unwrap() - 8.74).abs() < 0.05);
        assert!((brin().retard(masse, longueur, 0.30).unwrap() - 0.58).abs() < 0.01);
        // en gare haute (25 m de câble) : quelques millimètres
        assert!(brin().retard(masse, 25.0, 0.30).unwrap() < 0.005);
    }

    #[test]
    fn ordre_de_grandeur_d_un_second_funiculaire() {
        // 35 t au bout de 2,3 km, raideur 56 kN/m : période ≈ 5 s, recul ≈ 0,9 m à 1,5 m/s²
        let b = Brin::nouveau(56_000.0 * 2_300.0, 0.15).unwrap();
        assert!((b.periode(35_000.0, 2_300.0).unwrap() - 4.97).abs() < 0.05);
        assert!((b.retard(35_000.0, 2_300.0, 1.5).unwrap() - 0.94).abs() < 0.01);
    }

    #[test]
    fn affaissement_a_l_embarquement() {
        // passager de 80 kg en gare basse (3,45 km, pente 8,8 %) : 3,4 mm avec EA = 7e7 N
        // (le commentaire du moteur d'origine cite 1,6 mm, d'une raideur antérieure au calage)
        let par_passager = brin().affaissement(80.0, libm::atan(0.088), 3_450.0);
        assert!((par_passager - 0.0034).abs() < 0.0005, "{par_passager}");
        assert!(brin().affaissement(80.0, libm::atan(0.088), 17.0) < 2e-5);
    }

    #[test]
    fn le_pas_de_temps_ne_change_pas_le_resultat() {
        let (masse, longueur) = (39_800.0, 3_400.0);
        let un_pas = brin().avancer(Ecart::default(), masse, longueur, 0.3, 4.0).unwrap();
        let mut fin = Ecart::default();
        for _ in 0..4_000 {
            fin = brin().avancer(fin, masse, longueur, 0.3, 0.001).unwrap();
        }
        assert!((un_pas.x - fin.x).abs() < 1e-9 && (un_pas.v - fin.v).abs() < 1e-9);
    }

    #[test]
    fn tend_vers_le_retard_puis_rebondit_a_l_arret() {
        let (masse, longueur) = (39_800.0, 3_400.0);
        let mut e = Ecart::default();
        for _ in 0..6_000 {
            e = brin().avancer(e, masse, longueur, 0.3, 0.01).unwrap();
        }
        assert!((e.x + 0.58).abs() < 0.01, "retard établi : {}", e.x);
        // la poulie cesse d'accélérer : le véhicule revient en oscillant, l'enveloppe décroît
        let mut maxi = 0.0_f64;
        for i in 0..6_000 {
            e = brin().avancer(e, masse, longueur, 0.0, 0.01).unwrap();
            if i > 3_000 {
                maxi = maxi.max(e.x.abs());
            }
        }
        assert!(maxi < 0.03, "rebond non amorti : {maxi}");
        let attente = brin().stabilisation(masse, longueur, 0.58, 0.02).unwrap();
        assert!((25.0..40.0).contains(&attente), "{attente}");
    }

    #[test]
    fn refus() {
        assert!(Brin::nouveau(0.0, 0.1).is_err());
        assert!(Brin::nouveau(1e7, 1.0).is_err());
        assert!(Brin::nouveau(f64::NAN, 0.1).is_err());
        let b = brin();
        assert!(b.avancer(Ecart::default(), 0.0, 100.0, 0.0, 0.1).is_err());
        assert!(b.avancer(Ecart::default(), 1e4, 100.0, 0.0, -0.1).is_err());
        assert!(b.avancer(Ecart { x: f64::INFINITY, v: 0.0 }, 1e4, 100.0, 0.0, 0.1).is_err());
        assert!(b.avancer(Ecart::default(), 1e4, f64::NAN, 0.0, 0.1).is_err());
        assert!(b.stabilisation(1e4, 100.0, 1.0, 0.0).is_err());
        assert!(b.raideur_avec_retour(100.0, -1.0, 100.0).is_err());
        assert!(b.avancer_raideur(Ecart::default(), 1e4, 0.0, 0.0, 0.1).is_err());
    }

    #[test]
    fn le_cable_de_retour_raidit() {
        let b = brin();
        assert!((b.raideur_avec_retour(2_000.0, 0.0, 2_000.0).unwrap() - b.raideur(2_000.0)).abs() < 1e-9);
        let k = b.raideur_avec_retour(2_000.0, 3.5e7, 2_000.0).unwrap();
        assert!((k / b.raideur(2_000.0) - 1.5).abs() < 1e-9);
    }

    #[test]
    fn une_rampe_douce_ne_laisse_pas_de_rebond() {
        // accélération montée puis redescendue en 4 s chacune (à-coup borné), bien plus lent
        // que la demi-période : le véhicule suit, et ne rebondit presque pas une fois lancé
        let b = Brin::nouveau(1.2e8, 0.15).unwrap();
        let (masse, longueur, dt) = (35_000.0, 2_300.0, 0.01);
        let mut e = Ecart::default();
        for i in 0..800 {
            let t = f64::from(i) * dt;
            let a = 0.18 * if t < 4.0 { t / 4.0 } else { 2.0 - t / 4.0 };
            e = b.avancer(e, masse, longueur, a, dt).unwrap();
        }
        let mut maxi = 0.0_f64;
        for _ in 0..2_000 {
            e = b.avancer(e, masse, longueur, 0.0, dt).unwrap();
            maxi = maxi.max(e.x.abs());
        }
        assert!(maxi < 0.03, "rebond résiduel : {maxi}");
    }
}
