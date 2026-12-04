//! Lecture et écriture binaires bornées (petit-boutiste).
//!
//! Le lecteur ne fait confiance à rien : chaque accès vérifie ce qui reste, chaque compte est
//! comparé à une borne avant toute allocation, les nombres à virgule doivent être finis.
#![deny(clippy::indexing_slicing)]

use crate::erreur::{Erreur, Resultat};

/// Lecteur séquentiel sur une tranche d'octets.
#[derive(Debug, Clone)]
pub struct Lecteur<'a> {
    donnees: &'a [u8],
    pos: usize,
}

macro_rules! lire_nombre {
    ($(#[$doc:meta])* $nom:ident, $ty:ty) => {
        $(#[$doc])*
        pub fn $nom(&mut self) -> Resultat<$ty> {
            Ok(<$ty>::from_le_bytes(self.tableau()?))
        }
    };
}

impl<'a> Lecteur<'a> {
    /// Lecteur placé au début de `donnees`.
    pub fn nouveau(donnees: &'a [u8]) -> Self {
        Self { donnees, pos: 0 }
    }

    /// Octets non encore lus.
    pub fn reste(&self) -> usize {
        self.donnees.len().saturating_sub(self.pos)
    }

    /// Position courante.
    pub fn position(&self) -> usize {
        self.pos
    }

    /// Les `n` octets suivants.
    pub fn octets(&mut self, n: usize) -> Resultat<&'a [u8]> {
        let tronque = Erreur::Tronque { attendu: n, reste: self.reste() };
        let Some(fin) = self.pos.checked_add(n) else { return Err(tronque) };
        let Some(tranche) = self.donnees.get(self.pos..fin) else { return Err(tronque) };
        self.pos = fin;
        Ok(tranche)
    }

    fn tableau<const N: usize>(&mut self) -> Resultat<[u8; N]> {
        let tranche = self.octets(N)?;
        <[u8; N]>::try_from(tranche).map_err(|_| Erreur::Tronque { attendu: N, reste: 0 })
    }

    lire_nombre!(
        /// Entier non signé sur 8 bits.
        u8,
        u8
    );
    lire_nombre!(
        /// Entier non signé sur 16 bits.
        u16,
        u16
    );
    lire_nombre!(
        /// Entier non signé sur 32 bits.
        u32,
        u32
    );
    lire_nombre!(
        /// Entier non signé sur 64 bits.
        u64,
        u64
    );

    /// Flottant simple, refusé s'il n'est pas fini.
    pub fn f32(&mut self, champ: &'static str) -> Resultat<f32> {
        let v = f32::from_le_bytes(self.tableau()?);
        if v.is_finite() { Ok(v) } else { Err(Erreur::valeur(champ, "nombre non fini")) }
    }

    /// Flottant double, refusé s'il n'est pas fini.
    pub fn f64(&mut self, champ: &'static str) -> Resultat<f64> {
        let v = f64::from_le_bytes(self.tableau()?);
        if v.is_finite() { Ok(v) } else { Err(Erreur::valeur(champ, "nombre non fini")) }
    }

    /// Compte sur 32 bits, comparé à `max` avant d'être rendu.
    pub fn compte(&mut self, quoi: &'static str, max: u32) -> Resultat<usize> {
        let n = self.u32()?;
        if n > max {
            return Err(Erreur::Limite { quoi, valeur: u64::from(n), max: u64::from(max) });
        }
        Ok(n as usize)
    }

    /// Texte UTF-8 précédé de sa longueur sur 16 bits, borné à `max` octets.
    pub fn chaine(&mut self, quoi: &'static str, max: usize) -> Resultat<&'a str> {
        let n = usize::from(self.u16()?);
        if n > max {
            return Err(Erreur::Limite { quoi, valeur: n as u64, max: max as u64 });
        }
        std::str::from_utf8(self.octets(n)?).map_err(|_| Erreur::valeur(quoi, "texte non UTF-8"))
    }

    /// Vérifie la signature de fichier (quatre octets) puis rend la version.
    pub fn entete(&mut self, magie: [u8; 4], version_max: u16) -> Resultat<u16> {
        if self.octets(4)? != magie {
            return Err(Erreur::Format(format!(
                "signature « {} » attendue",
                String::from_utf8_lossy(&magie)
            )));
        }
        let version = self.u16()?;
        if version == 0 || version > version_max {
            return Err(Erreur::Format(format!("version {version} inconnue (maximum {version_max})")));
        }
        Ok(version)
    }

    /// Exige que tout ait été lu : des octets en trop sont une anomalie.
    pub fn fin(&self) -> Resultat<()> {
        if self.reste() == 0 {
            Ok(())
        } else {
            Err(Erreur::Format(format!("{} octets en trop", self.reste())))
        }
    }
}

/// Écrivain binaire (petit-boutiste), pendant du [`Lecteur`].
#[derive(Debug, Default, Clone)]
pub struct Ecrivain {
    tampon: Vec<u8>,
}

impl Ecrivain {
    /// Écrivain vide.
    pub fn nouveau() -> Self {
        Self::default()
    }

    /// Signature de fichier et version.
    pub fn entete(&mut self, magie: [u8; 4], version: u16) {
        self.octets(&magie);
        self.u16(version);
    }

    /// Octets bruts.
    pub fn octets(&mut self, o: &[u8]) {
        self.tampon.extend_from_slice(o);
    }

    /// Entier sur 8 bits.
    pub fn u8(&mut self, v: u8) {
        self.tampon.push(v);
    }

    /// Entier sur 16 bits.
    pub fn u16(&mut self, v: u16) {
        self.octets(&v.to_le_bytes());
    }

    /// Entier sur 32 bits.
    pub fn u32(&mut self, v: u32) {
        self.octets(&v.to_le_bytes());
    }

    /// Entier sur 64 bits.
    pub fn u64(&mut self, v: u64) {
        self.octets(&v.to_le_bytes());
    }

    /// Flottant simple.
    pub fn f32(&mut self, v: f32) {
        self.octets(&v.to_le_bytes());
    }

    /// Flottant double.
    pub fn f64(&mut self, v: f64) {
        self.octets(&v.to_le_bytes());
    }

    /// Compte sur 32 bits ; refuse ce qui ne tient pas.
    pub fn compte(&mut self, quoi: &'static str, n: usize) -> Resultat<()> {
        let v = u32::try_from(n).map_err(|_| Erreur::Limite {
            quoi,
            valeur: n as u64,
            max: u64::from(u32::MAX),
        })?;
        self.u32(v);
        Ok(())
    }

    /// Texte précédé de sa longueur sur 16 bits.
    pub fn chaine(&mut self, quoi: &'static str, s: &str) -> Resultat<()> {
        let n = u16::try_from(s.len()).map_err(|_| Erreur::Limite {
            quoi,
            valeur: s.len() as u64,
            max: u64::from(u16::MAX),
        })?;
        self.u16(n);
        self.octets(s.as_bytes());
        Ok(())
    }

    /// Rend les octets écrits.
    pub fn finir(self) -> Vec<u8> {
        self.tampon
    }
}

#[cfg(test)]
#[allow(clippy::indexing_slicing)]
mod tests {
    use super::*;

    #[test]
    fn aller_retour() {
        let mut e = Ecrivain::nouveau();
        e.entete(*b"TEST", 1);
        e.u8(7);
        e.u64(1 << 40);
        e.f32(1.5);
        e.f64(-2.25);
        e.compte("n", 3).unwrap();
        e.chaine("nom", "Télésiège").unwrap();
        let o = e.finir();
        let mut l = Lecteur::nouveau(&o);
        assert_eq!(l.entete(*b"TEST", 1).unwrap(), 1);
        assert_eq!(l.u8().unwrap(), 7);
        assert_eq!(l.u64().unwrap(), 1 << 40);
        assert_eq!(l.f32("a").unwrap(), 1.5);
        assert_eq!(l.f64("b").unwrap(), -2.25);
        assert_eq!(l.compte("n", 3).unwrap(), 3);
        assert_eq!(l.chaine("nom", 64).unwrap(), "Télésiège");
        l.fin().unwrap();
    }

    #[test]
    fn refus() {
        let mut l = Lecteur::nouveau(&[1, 2, 3]);
        assert_eq!(l.u32().unwrap_err().code(), "tronque");
        let nan = f32::NAN.to_le_bytes();
        assert_eq!(Lecteur::nouveau(&nan).f32("x").unwrap_err().code(), "valeur");
        let gros = 1000u32.to_le_bytes();
        assert_eq!(Lecteur::nouveau(&gros).compte("n", 10).unwrap_err().code(), "limite");
        assert_eq!(Lecteur::nouveau(b"XXXX\x01\x00").entete(*b"TEST", 1).unwrap_err().code(), "format");
        assert_eq!(Lecteur::nouveau(b"TEST\x09\x00").entete(*b"TEST", 1).unwrap_err().code(), "format");
        // longueur de texte annoncée plus grande que le reste
        assert_eq!(Lecteur::nouveau(&[5, 0, b'a']).chaine("s", 64).unwrap_err().code(), "tronque");
        assert_eq!(Lecteur::nouveau(&[2, 0, 0xff, 0xfe]).chaine("s", 64).unwrap_err().code(), "valeur");
        assert_eq!(Lecteur::nouveau(&[0]).fin().unwrap_err().code(), "format");
    }
}
