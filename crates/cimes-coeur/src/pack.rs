//! Pack de gros fichiers d'une station (relief au mètre, photo aérienne pleine définition…).
//!
//! Ces fichiers pèsent des centaines de mégaoctets : ils ne tiennent pas dans un paquet, lu en
//! entier en mémoire. Ils restent à côté, et un petit paquet signé — le **bordereau** — porte la
//! liste de leurs noms, tailles et empreintes SHA-256. Le bordereau s'ouvre comme tout paquet
//! (même signature, même station) ; chaque fichier est ensuite lu en flux et comparé.

use crate::erreur::{Erreur, Resultat};
use crate::paquet::{self, Paquet};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::fmt::Write as _;
use std::io::Read;
use std::path::Path;

/// Entrée du bordereau dans son paquet.
pub const ENTREE_BORDEREAU: &str = "pack/empreintes.json";
/// Extension des fichiers de pack que le moteur lit par leur nom (relief, photo, arbres).
pub const EXTENSION_PACK: &str = "pnhd";
/// Nombre de fichiers au-delà duquel un bordereau est refusé.
pub const FICHIERS_MAX: usize = 256;
/// Taille au-delà de laquelle un fichier de pack est refusé (octets).
pub const FICHIER_MAX: u64 = 64 << 30;

/// Un fichier du pack.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Fichier {
    /// Nom dans le dossier du pack (sans sous-dossier).
    pub nom: String,
    /// Taille (octets).
    pub taille: u64,
    /// Empreinte SHA-256, en hexadécimal.
    pub sha256: String,
}

/// Liste des fichiers d'un pack.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Bordereau {
    /// Fichiers, dans l'ordre des noms.
    pub fichiers: Vec<Fichier>,
}

fn nom_de_fichier(nom: &str) -> bool {
    paquet::nom_valide(nom) && !nom.contains('/')
}

/// Taille et empreinte SHA-256 d'un fichier, lu par blocs (jamais en entier en mémoire).
pub fn empreinte(chemin: &Path) -> Resultat<(u64, String)> {
    let mut f = std::fs::File::open(chemin)?;
    let mut h = Sha256::new();
    let mut bloc = vec![0u8; 1 << 20];
    let mut taille = 0u64;
    loop {
        let n = f.read(&mut bloc)?;
        if n == 0 {
            break;
        }
        h.update(bloc.get(..n).unwrap_or_default());
        taille += n as u64;
        if taille > FICHIER_MAX {
            return Err(Erreur::Limite { quoi: "fichier de pack", valeur: taille, max: FICHIER_MAX });
        }
    }
    let hexa = h.finalize().iter().fold(String::with_capacity(64), |mut s, o| {
        let _ = write!(s, "{o:02x}");
        s
    });
    Ok((taille, hexa))
}

impl Bordereau {
    /// Dresse le bordereau des fichiers `noms` du dossier `dossier`.
    pub fn dresser(dossier: &Path, noms: &[String]) -> Resultat<Self> {
        if noms.is_empty() || noms.len() > FICHIERS_MAX {
            return Err(Erreur::valeur("pack", "aucun fichier, ou trop de fichiers"));
        }
        let mut tries: Vec<&String> = noms.iter().collect();
        tries.sort();
        tries.dedup();
        let mut fichiers = Vec::with_capacity(tries.len());
        for nom in tries {
            if !nom_de_fichier(nom) {
                return Err(Erreur::valeur("pack", "nom de fichier refusé"));
            }
            let (taille, sha256) = empreinte(&dossier.join(nom))?;
            fichiers.push(Fichier { nom: nom.clone(), taille, sha256 });
        }
        Ok(Self { fichiers })
    }

    /// Bordereau en JSON, pour l'entrée [`ENTREE_BORDEREAU`].
    pub fn encoder(&self) -> Resultat<Vec<u8>> {
        Ok(serde_json::to_vec(self)?)
    }

    /// Lit le bordereau d'un paquet déjà ouvert (donc déjà authentifié) et en contrôle la forme.
    pub fn lire(paquet: &Paquet) -> Resultat<Self> {
        let json = paquet
            .entree(ENTREE_BORDEREAU)
            .ok_or_else(|| Erreur::Format("bordereau de pack absent du paquet".into()))?;
        let b: Self = serde_json::from_slice(json)?;
        if b.fichiers.is_empty() || b.fichiers.len() > FICHIERS_MAX {
            return Err(Erreur::valeur("pack", "aucun fichier, ou trop de fichiers"));
        }
        for f in &b.fichiers {
            let hexa = f.sha256.len() == 64 && f.sha256.bytes().all(|c| c.is_ascii_hexdigit());
            if !nom_de_fichier(&f.nom) || !hexa || f.taille > FICHIER_MAX {
                return Err(Erreur::valeur("pack", "entrée de bordereau refusée"));
            }
        }
        Ok(b)
    }

    /// Vérifie chaque fichier du dossier contre le bordereau : présent, même taille, même
    /// empreinte. La taille est comparée d'abord (un fichier tronqué est refusé sans le lire).
    pub fn verifier(&self, dossier: &Path) -> Resultat<()> {
        // Les tailles d'abord, toutes ; puis chaque fichier dans son fil. Le verdict rend la première
        // erreur dans l'ordre des noms, comme en série.
        for f in &self.fichiers {
            if std::fs::metadata(dossier.join(&f.nom))?.len() != f.taille {
                return Err(Erreur::Empreinte(f.nom.clone()));
            }
        }
        let controler = |f: &Fichier| -> Resultat<()> {
            let (taille, sha256) = empreinte(&dossier.join(&f.nom))?;
            if taille != f.taille || !sha256.eq_ignore_ascii_case(&f.sha256) {
                return Err(Erreur::Empreinte(f.nom.clone()));
            }
            Ok(())
        };
        #[cfg(feature = "parallele")]
        let verdicts: Vec<Resultat<()>> = {
            use rayon::prelude::*;
            self.fichiers.par_iter().map(controler).collect()
        };
        #[cfg(not(feature = "parallele"))]
        let verdicts: Vec<Resultat<()>> = self.fichiers.iter().map(controler).collect();
        verdicts.into_iter().collect::<Resultat<()>>()?;
        // Un fichier de pack posé dans le dossier sans figurer au bordereau n'a été contrôlé par
        // personne, et le moteur lit ces fichiers par leur nom : le pack entier est refusé.
        for entree in std::fs::read_dir(dossier)? {
            let nom = entree?.file_name().to_string_lossy().into_owned();
            let de_pack = Path::new(&nom).extension().is_some_and(|e| e.eq_ignore_ascii_case(EXTENSION_PACK));
            if de_pack && !self.fichiers.iter().any(|f| f.nom == nom) {
                return Err(Erreur::Empreinte(nom));
            }
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::paquet::{Constructeur, Politique};
    use crate::station::tests::descripteur_essai;

    fn dossier(nom: &str) -> std::path::PathBuf {
        let d = std::env::temp_dir().join(format!("cimes-pack-{nom}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&d);
        std::fs::create_dir_all(&d).unwrap();
        d
    }

    fn paquet_du(b: &Bordereau) -> Paquet {
        let mut c = Constructeur::nouveau(descripteur_essai()).unwrap();
        c.ajouter(ENTREE_BORDEREAU, b.encoder().unwrap()).unwrap();
        Paquet::ouvrir(c.ecrire(None).unwrap(), &Politique::Developpement(Vec::new())).unwrap()
    }

    /// Mesure sur un vrai pack : `CIMES_PACK=dossier cargo test --release -- --ignored --nocapture duree_pack`.
    #[test]
    #[ignore = "mesure, sur un pack désigné par CIMES_PACK"]
    fn duree_pack() {
        let dossier = std::path::PathBuf::from(std::env::var("CIMES_PACK").unwrap());
        let noms: Vec<String> = ["arbres.pnhd", "ortho.pnhd", "relief.pnhd"].map(String::from).to_vec();
        for _ in 0..3 {
            let t = std::time::Instant::now();
            let b = Bordereau::dresser(&dossier, &noms).unwrap();
            let serie = t.elapsed();
            let t = std::time::Instant::now();
            b.verifier(&dossier).unwrap();
            println!("un par un {serie:?}, ensemble {:?}", t.elapsed());
        }
    }

    #[test]
    fn empreinte_connue() {
        let d = dossier("abc");
        std::fs::write(d.join("a.bin"), b"abc").unwrap();
        let (taille, h) = empreinte(&d.join("a.bin")).unwrap();
        assert_eq!(taille, 3);
        assert_eq!(h, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
        std::fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn aller_retour_puis_un_octet_change() {
        let d = dossier("tour");
        std::fs::write(d.join("relief.pnhd"), vec![7u8; 3_000_000]).unwrap();
        std::fs::write(d.join("ortho.pnhd"), b"photo").unwrap();
        let b = Bordereau::dresser(&d, &["relief.pnhd".into(), "ortho.pnhd".into()]).unwrap();
        assert_eq!(b.fichiers[0].nom, "ortho.pnhd");
        let lu = Bordereau::lire(&paquet_du(&b)).unwrap();
        assert_eq!(lu, b);
        lu.verifier(&d).unwrap();
        // un octet changé, même taille
        let mut o = std::fs::read(d.join("relief.pnhd")).unwrap();
        o[1_500_000] ^= 1;
        std::fs::write(d.join("relief.pnhd"), &o).unwrap();
        assert!(matches!(lu.verifier(&d), Err(Erreur::Empreinte(n)) if n == "relief.pnhd"));
        std::fs::write(d.join("relief.pnhd"), vec![7u8; 3_000_000]).unwrap();
        lu.verifier(&d).unwrap();
        // un fichier de pack de plus, absent du bordereau : refusé ; un fichier d'une autre sorte : ignoré
        std::fs::write(d.join("lisez-moi.txt"), b"note").unwrap();
        lu.verifier(&d).unwrap();
        std::fs::write(d.join("arbres.PNHD"), b"non signe").unwrap();
        assert!(matches!(lu.verifier(&d), Err(Erreur::Empreinte(n)) if n == "arbres.PNHD"));
        std::fs::remove_file(d.join("arbres.PNHD")).unwrap();
        // tronqué, puis absent
        std::fs::write(d.join("relief.pnhd"), b"court").unwrap();
        assert!(matches!(lu.verifier(&d), Err(Erreur::Empreinte(_))));
        std::fs::remove_file(d.join("relief.pnhd")).unwrap();
        assert!(matches!(lu.verifier(&d), Err(Erreur::Es(_))));
        std::fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn refus() {
        let d = dossier("refus");
        std::fs::write(d.join("a.bin"), b"x").unwrap();
        assert!(Bordereau::dresser(&d, &[]).is_err());
        assert!(Bordereau::dresser(&d, &["../a.bin".into()]).is_err());
        assert!(Bordereau::dresser(&d, &["sous/a.bin".into()]).is_err());
        assert!(Bordereau::dresser(&d, &["absent.bin".into()]).is_err());
        // bordereau fabriqué à la main : nom qui sort du dossier, empreinte mal formée
        for mauvais in [
            Fichier { nom: "../a.bin".into(), taille: 1, sha256: "0".repeat(64) },
            Fichier { nom: "a.bin".into(), taille: 1, sha256: "zz".into() },
        ] {
            let p = paquet_du(&Bordereau { fichiers: vec![mauvais] });
            assert!(Bordereau::lire(&p).is_err());
        }
        // paquet sans bordereau
        let c = Constructeur::nouveau(descripteur_essai()).unwrap();
        let p = Paquet::ouvrir(c.ecrire(None).unwrap(), &Politique::Developpement(Vec::new())).unwrap();
        assert!(Bordereau::lire(&p).is_err());
        std::fs::remove_dir_all(d).unwrap();
    }
}
