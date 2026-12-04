//! Paquet de station : un seul fichier, des données seulement, authentifié de bout en bout.
//!
//! ```text
//! "CIMESPK\0"   8 octets
//! version       u16
//! drapeaux      u16   (bit 0 : signé)
//! taille        u32   taille du manifeste
//! manifeste     JSON  { station, entrees: [{ nom, taille, sha256 }] }
//! signature     64 octets Ed25519 sur tout ce qui précède (zéros si non signé)
//! données       entrées mises bout à bout, dans l'ordre du manifeste
//! ```
//!
//! La signature couvre le manifeste, et le manifeste porte l'empreinte SHA-256 de chaque
//! entrée : rien ne peut être modifié, ajouté, retiré ni déplacé sans être vu. Un paquet ne
//! contient aucun code : seulement des données que le cœur décode avec ses propres bornes.
#![deny(clippy::indexing_slicing)]

use crate::erreur::{Erreur, Resultat};
use crate::parallele;
use crate::station::Descripteur;
use ed25519_dalek::{Signature, Signer, SigningKey, VerifyingKey};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

const MAGIE: &[u8; 8] = b"CIMESPK\0";
const VERSION: u16 = 1;
const DRAPEAU_SIGNE: u16 = 1;
const ENTETE: usize = 16;
const SIGNATURE: usize = 64;
/// Taille maximale du manifeste.
pub const MANIFESTE_MAX: usize = 4 << 20;
/// Nombre maximal d'entrées.
pub const ENTREES_MAX: usize = 4_096;
/// Taille maximale d'un paquet lu en mémoire (2 Gio).
pub const PAQUET_MAX: u64 = 2 << 30;

/// Clé publique Ed25519 (32 octets).
pub type ClePublique = [u8; 32];

/// Ce qu'on exige d'un paquet à l'ouverture.
#[derive(Debug, Clone)]
pub enum Politique {
    /// Le paquet doit être signé par l'une de ces clés. C'est le réglage des versions publiées.
    Signe(Vec<ClePublique>),
    /// Paquet local de développement : la signature n'est pas exigée (si elle est présente et
    /// qu'une clé est fournie, elle est tout de même vérifiée). Les empreintes le sont toujours.
    Developpement(Vec<ClePublique>),
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct EntreeManifeste {
    nom: String,
    taille: u64,
    sha256: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct Manifeste {
    station: Descripteur,
    entrees: Vec<EntreeManifeste>,
}

/// Entrée d'un paquet ouvert.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Entree {
    /// Nom (`lignes.bin`, `relief/principal.bin`…).
    pub nom: String,
    /// Taille en octets.
    pub taille: usize,
    /// Empreinte SHA-256 en hexadécimal.
    pub sha256: String,
    debut: usize,
}

/// Paquet ouvert : tout ce qu'il rend a été vérifié.
#[derive(Debug)]
pub struct Paquet {
    octets: Vec<u8>,
    descripteur: Descripteur,
    entrees: Vec<Entree>,
    signe: bool,
}

/// Vérifie un nom d'entrée : chemin relatif simple, sans remontée ni caractère exotique.
pub fn nom_valide(nom: &str) -> bool {
    !nom.is_empty()
        && nom.len() <= 128
        && nom
            .bytes()
            .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || matches!(c, b'_' | b'-' | b'.' | b'/'))
        && nom.split('/').all(|partie| !partie.is_empty() && !partie.starts_with('.'))
}

fn hexa(octets: &[u8]) -> String {
    use std::fmt::Write;
    octets.iter().fold(String::with_capacity(octets.len() * 2), |mut s, o| {
        let _ = write!(s, "{o:02x}");
        s
    })
}

/// Empreinte SHA-256 en hexadécimal.
pub fn sha256_hexa(octets: &[u8]) -> String {
    hexa(&Sha256::digest(octets))
}

/// Comparaison en temps constant (les empreintes ne sont pas secrètes, mais l'habitude est bonne).
fn egal(a: &[u8], b: &[u8]) -> bool {
    a.len() == b.len() && a.iter().zip(b).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
}

impl Paquet {
    /// Ouvre un paquet : structure, signature selon la politique, puis empreinte de **chaque**
    /// entrée (sur tous les fils). En cas de succès, le contenu est exactement celui qui a été signé.
    pub fn ouvrir(octets: Vec<u8>, politique: &Politique) -> Resultat<Self> {
        if octets.len() as u64 > PAQUET_MAX {
            return Err(Erreur::Limite { quoi: "paquet", valeur: octets.len() as u64, max: PAQUET_MAX });
        }
        let tronque = |attendu| Erreur::Tronque { attendu, reste: octets.len() };
        let entete = octets.get(..ENTETE).ok_or_else(|| tronque(ENTETE))?;
        if entete.get(..8) != Some(MAGIE.as_slice()) {
            return Err(Erreur::Format("ce n'est pas un paquet Cimes".into()));
        }
        let lire16 =
            |a: usize| entete.get(a..a + 2).and_then(|t| <[u8; 2]>::try_from(t).ok()).map(u16::from_le_bytes);
        let version = lire16(8).ok_or_else(|| tronque(ENTETE))?;
        let drapeaux = lire16(10).ok_or_else(|| tronque(ENTETE))?;
        if version != VERSION {
            return Err(Erreur::Format(format!("version de paquet {version} inconnue")));
        }
        if drapeaux & !DRAPEAU_SIGNE != 0 {
            return Err(Erreur::Format("drapeaux inconnus".into()));
        }
        let taille = entete
            .get(12..16)
            .and_then(|t| <[u8; 4]>::try_from(t).ok())
            .map(u32::from_le_bytes)
            .ok_or_else(|| tronque(ENTETE))? as usize;
        if taille > MANIFESTE_MAX {
            return Err(Erreur::Limite {
                quoi: "manifeste",
                valeur: taille as u64,
                max: MANIFESTE_MAX as u64,
            });
        }
        let fin_manifeste = ENTETE + taille;
        let debut_donnees = fin_manifeste + SIGNATURE;
        let signe_sur = octets.get(..fin_manifeste).ok_or_else(|| tronque(fin_manifeste))?;
        let signature = octets.get(fin_manifeste..debut_donnees).ok_or_else(|| tronque(debut_donnees))?;

        // 1. la signature, avant de lire quoi que ce soit du manifeste
        let signe = drapeaux & DRAPEAU_SIGNE != 0;
        let (cles, exigee) = match politique {
            Politique::Signe(c) => (c, true),
            Politique::Developpement(c) => (c, false),
        };
        if signe && (exigee || !cles.is_empty()) {
            let signature = Signature::from_slice(signature).map_err(|_| Erreur::Signature)?;
            let reconnue = cles.iter().any(|c| {
                VerifyingKey::from_bytes(c).is_ok_and(|cle| cle.verify_strict(signe_sur, &signature).is_ok())
            });
            if !reconnue {
                return Err(Erreur::Signature);
            }
        } else if exigee {
            return Err(Erreur::NonSigne);
        }

        // 2. le manifeste
        let manifeste: Manifeste =
            serde_json::from_slice(octets.get(ENTETE..fin_manifeste).unwrap_or_default())?;
        manifeste.station.valider()?;
        if manifeste.entrees.len() > ENTREES_MAX {
            return Err(Erreur::Limite {
                quoi: "entrées",
                valeur: manifeste.entrees.len() as u64,
                max: ENTREES_MAX as u64,
            });
        }
        let mut entrees = Vec::with_capacity(manifeste.entrees.len());
        let mut debut = debut_donnees;
        for e in manifeste.entrees {
            if !nom_valide(&e.nom) {
                return Err(Erreur::valeur("entree.nom", "nom d'entrée refusé"));
            }
            if entrees.iter().any(|autre: &Entree| autre.nom == e.nom) {
                return Err(Erreur::valeur("entree.nom", "nom d'entrée en double"));
            }
            if e.sha256.len() != 64
                || !e.sha256.bytes().all(|c| c.is_ascii_digit() || (b'a'..=b'f').contains(&c))
            {
                return Err(Erreur::valeur("entree.sha256", "empreinte mal formée"));
            }
            let taille = usize::try_from(e.taille)
                .ok()
                .filter(|t| debut.checked_add(*t).is_some_and(|fin| fin <= octets.len()))
                .ok_or(Erreur::Tronque {
                    attendu: e.taille.min(usize::MAX as u64) as usize,
                    reste: octets.len().saturating_sub(debut),
                })?;
            entrees.push(Entree { nom: e.nom, taille, sha256: e.sha256, debut });
            debut += taille;
        }
        if debut != octets.len() {
            return Err(Erreur::Format(format!("{} octets hors manifeste", octets.len() - debut)));
        }

        // 3. chaque entrée contre son empreinte
        let fautives = parallele::carte(&entrees, |e| {
            let contenu = octets.get(e.debut..e.debut + e.taille).unwrap_or_default();
            (!egal(sha256_hexa(contenu).as_bytes(), e.sha256.as_bytes())).then(|| e.nom.clone())
        });
        if let Some(nom) = fautives.into_iter().flatten().next() {
            return Err(Erreur::Empreinte(nom));
        }
        Ok(Self { octets, descripteur: manifeste.station, entrees, signe })
    }

    /// Descripteur de la station.
    pub fn descripteur(&self) -> &Descripteur {
        &self.descripteur
    }

    /// Vrai si le paquet porte une signature (vérifiée si la politique fournissait une clé).
    pub fn signe(&self) -> bool {
        self.signe
    }

    /// Liste des entrées.
    pub fn entrees(&self) -> &[Entree] {
        &self.entrees
    }

    /// Contenu d'une entrée, ou `None` si elle n'existe pas.
    pub fn entree(&self, nom: &str) -> Option<&[u8]> {
        let e = self.entrees.iter().find(|e| e.nom == nom)?;
        self.octets.get(e.debut..e.debut + e.taille)
    }

    /// Taille totale du paquet.
    pub fn taille(&self) -> usize {
        self.octets.len()
    }
}

/// Fabrique de paquet.
#[derive(Debug)]
pub struct Constructeur {
    station: Descripteur,
    entrees: Vec<(String, Vec<u8>)>,
}

impl Constructeur {
    /// Paquet vide pour la station décrite.
    pub fn nouveau(station: Descripteur) -> Resultat<Self> {
        station.valider()?;
        Ok(Self { station, entrees: Vec::new() })
    }

    /// Ajoute une entrée.
    pub fn ajouter(&mut self, nom: &str, contenu: Vec<u8>) -> Resultat<()> {
        if !nom_valide(nom) {
            return Err(Erreur::valeur("entree.nom", format!("« {nom} » refusé")));
        }
        if self.entrees.iter().any(|(n, _)| n == nom) {
            return Err(Erreur::valeur("entree.nom", format!("« {nom} » en double")));
        }
        if self.entrees.len() >= ENTREES_MAX {
            return Err(Erreur::Limite {
                quoi: "entrées",
                valeur: self.entrees.len() as u64 + 1,
                max: ENTREES_MAX as u64,
            });
        }
        self.entrees.push((nom.to_owned(), contenu));
        Ok(())
    }

    /// Écrit le paquet, signé si une clé privée (32 octets) est donnée.
    pub fn ecrire(mut self, cle_privee: Option<&[u8; 32]>) -> Resultat<Vec<u8>> {
        // ordre stable : deux constructions des mêmes données donnent le même fichier
        self.entrees.sort_by(|a, b| a.0.cmp(&b.0));
        let manifeste = Manifeste {
            station: self.station,
            entrees: parallele::carte(&self.entrees, |(nom, contenu)| EntreeManifeste {
                nom: nom.clone(),
                taille: contenu.len() as u64,
                sha256: sha256_hexa(contenu),
            }),
        };
        let json = serde_json::to_vec(&manifeste)?;
        if json.len() > MANIFESTE_MAX {
            return Err(Erreur::Limite {
                quoi: "manifeste",
                valeur: json.len() as u64,
                max: MANIFESTE_MAX as u64,
            });
        }
        let total: usize = self.entrees.iter().map(|(_, c)| c.len()).sum();
        let mut o = Vec::with_capacity(ENTETE + json.len() + SIGNATURE + total);
        o.extend_from_slice(MAGIE);
        o.extend_from_slice(&VERSION.to_le_bytes());
        o.extend_from_slice(&(if cle_privee.is_some() { DRAPEAU_SIGNE } else { 0 }).to_le_bytes());
        o.extend_from_slice(&(json.len() as u32).to_le_bytes());
        o.extend_from_slice(&json);
        match cle_privee {
            Some(cle) => o.extend_from_slice(&SigningKey::from_bytes(cle).sign(&o).to_bytes()),
            None => o.extend_from_slice(&[0; SIGNATURE]),
        }
        for (_, contenu) in &self.entrees {
            o.extend_from_slice(contenu);
        }
        if o.len() as u64 > PAQUET_MAX {
            return Err(Erreur::Limite { quoi: "paquet", valeur: o.len() as u64, max: PAQUET_MAX });
        }
        Ok(o)
    }
}

/// Clé publique correspondant à une clé privée.
pub fn cle_publique(cle_privee: &[u8; 32]) -> ClePublique {
    SigningKey::from_bytes(cle_privee).verifying_key().to_bytes()
}

#[cfg(test)]
#[allow(clippy::indexing_slicing)]
mod tests {
    use super::*;
    use crate::alea::Alea;
    use crate::station::tests::descripteur_essai;

    const PRIVEE: [u8; 32] = [7; 32];

    fn paquet(signe: bool) -> Vec<u8> {
        let mut c = Constructeur::nouveau(descripteur_essai()).unwrap();
        c.ajouter("lignes.bin", vec![1, 2, 3, 4, 5]).unwrap();
        c.ajouter("relief/principal.bin", vec![9; 3000]).unwrap();
        c.ajouter("vide.bin", vec![]).unwrap();
        c.ecrire(signe.then_some(&PRIVEE)).unwrap()
    }

    fn cles() -> Vec<ClePublique> {
        vec![cle_publique(&PRIVEE)]
    }

    #[test]
    fn signe_et_relu() {
        let p = Paquet::ouvrir(paquet(true), &Politique::Signe(cles())).unwrap();
        assert!(p.signe());
        assert_eq!(p.descripteur().id, "demo");
        assert_eq!(p.entree("lignes.bin").unwrap(), [1, 2, 3, 4, 5]);
        assert_eq!(p.entree("relief/principal.bin").unwrap().len(), 3000);
        assert_eq!(p.entree("vide.bin").unwrap().len(), 0);
        assert!(p.entree("absent").is_none());
        assert_eq!(p.entrees().len(), 3);
    }

    #[test]
    fn construction_reproductible() {
        assert_eq!(paquet(true), paquet(true));
    }

    #[test]
    fn politique() {
        // non signé : refusé en publication, accepté en développement
        assert_eq!(Paquet::ouvrir(paquet(false), &Politique::Signe(cles())).unwrap_err().code(), "non_signe");
        assert!(Paquet::ouvrir(paquet(false), &Politique::Developpement(vec![])).is_ok());
        // signé par une autre clé
        let autre = vec![cle_publique(&[8; 32])];
        assert_eq!(
            Paquet::ouvrir(paquet(true), &Politique::Signe(autre.clone())).unwrap_err().code(),
            "signature"
        );
        assert_eq!(
            Paquet::ouvrir(paquet(true), &Politique::Developpement(autre)).unwrap_err().code(),
            "signature"
        );
        assert_eq!(Paquet::ouvrir(paquet(true), &Politique::Signe(vec![])).unwrap_err().code(), "signature");
        // retirer le drapeau « signé » ne suffit pas à passer en publication
        let mut o = paquet(true);
        o[10] = 0;
        assert_eq!(Paquet::ouvrir(o, &Politique::Signe(cles())).unwrap_err().code(), "non_signe");
    }

    #[test]
    fn chaque_octet_compte() {
        // Un octet changé n'importe où doit faire refuser le paquet signé. On les essaie tous.
        let bon = paquet(true);
        let politique = Politique::Signe(cles());
        for i in 0..bon.len() {
            let mut o = bon.clone();
            o[i] ^= 0x01;
            assert!(Paquet::ouvrir(o, &politique).is_err(), "octet {i} modifié sans être vu");
        }
    }

    #[test]
    fn troncature_et_ajout() {
        let bon = paquet(true);
        let politique = Politique::Signe(cles());
        for n in [0, 7, 15, 16, 100, bon.len() - 1] {
            assert!(Paquet::ouvrir(bon[..n].to_vec(), &politique).is_err(), "tronqué à {n}");
        }
        let mut trop = bon.clone();
        trop.push(0);
        assert_eq!(Paquet::ouvrir(trop, &politique).unwrap_err().code(), "format");
    }

    #[test]
    fn noms_d_entree() {
        for bon in ["lignes.bin", "relief/principal.bin", "lod/tsd6_a-b.cuit"] {
            assert!(nom_valide(bon), "{bon}");
        }
        for mauvais in [
            "",
            "/etc/passwd",
            "../x",
            "a/../b",
            "a//b",
            "a/",
            ".cache",
            "a/.b",
            "A.bin",
            "a b",
            "a\\b",
            "c:x",
            "é",
        ] {
            assert!(!nom_valide(mauvais), "{mauvais}");
        }
        let mut c = Constructeur::nouveau(descripteur_essai()).unwrap();
        assert!(c.ajouter("../x", vec![]).is_err());
        c.ajouter("a.bin", vec![]).unwrap();
        assert!(c.ajouter("a.bin", vec![]).is_err());
    }

    #[test]
    fn manifeste_hostile() {
        // Manifestes fabriqués à la main, signés avec la bonne clé : la signature ne dispense
        // pas des bornes (une clé peut fuir, un outil peut se tromper).
        let fabriquer = |manifeste: serde_json::Value, donnees: &[u8]| {
            let json = serde_json::to_vec(&manifeste).unwrap();
            let mut o = Vec::new();
            o.extend_from_slice(MAGIE);
            o.extend_from_slice(&VERSION.to_le_bytes());
            o.extend_from_slice(&DRAPEAU_SIGNE.to_le_bytes());
            o.extend_from_slice(&(json.len() as u32).to_le_bytes());
            o.extend_from_slice(&json);
            let s = SigningKey::from_bytes(&PRIVEE).sign(&o).to_bytes();
            o.extend_from_slice(&s);
            o.extend_from_slice(donnees);
            Paquet::ouvrir(o, &Politique::Signe(cles())).map(|_| ()).map_err(|e| e.code())
        };
        let station = serde_json::to_value(descripteur_essai()).unwrap();
        let vide = sha256_hexa(b"");
        let entree = |nom: &str, taille: u64, sha: &str| serde_json::json!({ "nom": nom, "taille": taille, "sha256": sha });
        let m =
            |entrees: Vec<serde_json::Value>| serde_json::json!({ "station": station, "entrees": entrees });
        assert_eq!(fabriquer(m(vec![entree("a.bin", 0, &vide)]), b""), Ok(()));
        assert_eq!(fabriquer(m(vec![entree("../a", 0, &vide)]), b""), Err("valeur"));
        assert_eq!(
            fabriquer(m(vec![entree("a.bin", 0, &vide), entree("a.bin", 0, &vide)]), b""),
            Err("valeur")
        );
        assert_eq!(fabriquer(m(vec![entree("a.bin", u64::MAX, &vide)]), b""), Err("tronque"));
        assert_eq!(fabriquer(m(vec![entree("a.bin", 10, &vide)]), b"abc"), Err("tronque"));
        assert_eq!(fabriquer(m(vec![entree("a.bin", 3, &vide)]), b"abc"), Err("empreinte"));
        assert_eq!(fabriquer(m(vec![entree("a.bin", 0, "zz")]), b""), Err("valeur"));
        assert_eq!(fabriquer(m(vec![entree("a.bin", 0, &vide)]), b"reste"), Err("format"));
        assert_eq!(
            fabriquer(serde_json::json!({ "station": station, "entrees": [], "script": "x" }), b""),
            Err("json")
        );
    }

    #[test]
    fn bruit_jamais_de_panique() {
        // Robustesse : des milliers de paquets abîmés au hasard (octets changés, coupés,
        // rallongés) ne doivent jamais faire tomber le programme, seulement rendre une erreur.
        let bon = paquet(false);
        let politique = Politique::Developpement(vec![]);
        let mut alea = Alea::nouveau(2026);
        for _ in 0..4000 {
            let mut o = bon.clone();
            for _ in 0..=alea.sous(4) {
                let i = alea.sous(o.len());
                o[i] = alea.suivant() as u8;
            }
            if alea.sous(5) == 0 {
                o.truncate(alea.sous(o.len()));
            }
            if alea.sous(7) == 0 {
                o.extend((0..alea.sous(40)).map(|_| 0xAA));
            }
            let _ = Paquet::ouvrir(o, &politique);
        }
    }
}
