//! Station : son descripteur (`station.json`) et son chargement complet depuis un paquet.

use crate::erreur::{Erreur, Resultat};
use crate::geo::Origine;
use crate::ligne::{self, Ligne, Trace};
use crate::paquet::Paquet;
use crate::relief::Relief;
use serde::{Deserialize, Serialize};

/// Version du format de descripteur comprise par ce cœur.
pub const FORMAT: u32 = 1;
/// Nom de l'entrée du relief principal dans un paquet.
pub const ENTREE_RELIEF: &str = "relief/principal.bin";
/// Nom de l'entrée des lignes dans un paquet.
pub const ENTREE_LIGNES: &str = "lignes.bin";
/// Préfixe des entrées destinées au moteur 3D (données propres au lieu, lues par ses scripts
/// contre leur propre schéma) : le cœur les authentifie avec le paquet et les rend telles quelles.
pub const PREFIXE_MOTEUR: &str = "moteur/";

/// Texte dans les deux langues de l'application.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Bilingue {
    /// Français.
    pub fr: String,
    /// Anglais.
    pub en: String,
}

/// Source de données à créditer.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Credit {
    /// Nom de la source.
    pub source: String,
    /// Licence.
    pub licence: String,
}

/// Descripteur d'une station : tout ce qui, avant, était en dur dans le code.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Descripteur {
    /// Version du format.
    pub format: u32,
    /// Identifiant (`tignes-val-disere`).
    pub id: String,
    /// Nom affiché.
    pub nom: Bilingue,
    /// Code du pays (ISO 3166-1, deux lettres).
    pub pays: String,
    /// Version des données (`2026.12.1`).
    pub version: String,
    /// Origine du repère local.
    pub origine: Origine,
    /// Fuseau horaire (`Europe/Paris`).
    pub fuseau: String,
    /// Heure d'ouverture des remontées, en minutes depuis minuit.
    pub ouverture: u16,
    /// Heure de fermeture, en minutes depuis minuit.
    pub fermeture: u16,
    /// Sources à créditer.
    pub credits: Vec<Credit>,
}

fn texte(champ: &'static str, t: &str, max: usize) -> Resultat<()> {
    if t.is_empty() || t.len() > max || t.chars().any(char::is_control) {
        return Err(Erreur::valeur(
            champ,
            format!("texte vide, de plus de {max} octets ou avec caractère de contrôle"),
        ));
    }
    Ok(())
}

impl Descripteur {
    /// Lit et valide un descripteur. Un champ inconnu est refusé : une faute de frappe ne passe pas.
    pub fn lire(json: &[u8]) -> Resultat<Self> {
        if json.len() > 64 << 10 {
            return Err(Erreur::Limite { quoi: "descripteur", valeur: json.len() as u64, max: 64 << 10 });
        }
        let d: Self = serde_json::from_slice(json)?;
        d.valider()?;
        Ok(d)
    }

    /// Vérifie toutes les bornes.
    pub fn valider(&self) -> Resultat<()> {
        if self.format != FORMAT {
            return Err(Erreur::Format(format!(
                "format de station {} inconnu (attendu {FORMAT})",
                self.format
            )));
        }
        let id_ok = !self.id.is_empty()
            && self.id.len() <= 48
            && self.id.bytes().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == b'-')
            && !self.id.starts_with('-')
            && !self.id.ends_with('-');
        if !id_ok {
            return Err(Erreur::valeur("station.id", "attendu : 1 à 48 caractères parmi a-z, 0-9 et -"));
        }
        texte("station.nom.fr", &self.nom.fr, 80)?;
        texte("station.nom.en", &self.nom.en, 80)?;
        texte("station.fuseau", &self.fuseau, 48)?;
        if self.pays.len() != 2 || !self.pays.bytes().all(|c| c.is_ascii_uppercase()) {
            return Err(Erreur::valeur("station.pays", "attendu : deux majuscules"));
        }
        let version_ok = !self.version.is_empty()
            && self.version.len() <= 24
            && self.version.bytes().all(|c| c.is_ascii_digit() || c == b'.');
        if !version_ok {
            return Err(Erreur::valeur("station.version", "attendu : chiffres et points"));
        }
        self.origine.valider()?;
        if self.ouverture >= 1440 || self.fermeture >= 1440 || self.ouverture >= self.fermeture {
            return Err(Erreur::valeur("station.ouverture", "heures incohérentes"));
        }
        if self.credits.len() > 64 {
            return Err(Erreur::valeur("station.credits", "plus de 64 sources"));
        }
        for c in &self.credits {
            texte("station.credits.source", &c.source, 200)?;
            texte("station.credits.licence", &c.licence, 200)?;
        }
        Ok(())
    }
}

/// Station chargée : prête à être affichée.
#[derive(Debug)]
pub struct Station {
    /// Descripteur.
    pub descripteur: Descripteur,
    /// Relief principal, s'il est dans le paquet.
    pub relief: Option<Relief>,
    /// Lignes tracées.
    pub lignes: Vec<Ligne>,
    /// Tracé de chaque ligne (même rang que `lignes`).
    pub traces: Vec<Trace>,
    /// Lignes présentes dans le paquet mais refusées au tracé : (clé, raison).
    pub refusees: Vec<(String, String)>,
    /// Entrées du moteur (nom sans le préfixe, contenu), authentifiées avec le paquet.
    pub moteur: Vec<(String, Vec<u8>)>,
}

impl Station {
    /// Charge une station depuis un paquet déjà ouvert (donc déjà authentifié).
    pub fn charger(paquet: &Paquet) -> Resultat<Self> {
        let descripteur = paquet.descripteur().clone();
        let relief = match paquet.entree(ENTREE_RELIEF) {
            Some(o) => Some(Relief::decoder(o)?),
            None => None,
        };
        let toutes = match paquet.entree(ENTREE_LIGNES) {
            Some(o) => ligne::decoder(o)?,
            None => Vec::new(),
        };
        let moteur = paquet
            .entrees()
            .iter()
            .filter_map(|e| {
                let nom = e.nom.strip_prefix(PREFIXE_MOTEUR)?;
                Some((nom.to_owned(), paquet.entree(&e.nom)?.to_vec()))
            })
            .collect();
        let mut station = Self {
            descripteur,
            relief,
            lignes: Vec::new(),
            traces: Vec::new(),
            refusees: Vec::new(),
            moteur,
        };
        let resultats = ligne::tracer(&toutes, &station.descripteur.origine);
        for (l, r) in toutes.into_iter().zip(resultats) {
            match r {
                Ok(t) => {
                    station.lignes.push(l);
                    station.traces.push(t);
                }
                Err(e) => station.refusees.push((l.cle, e.to_string())),
            }
        }
        Ok(station)
    }

    /// Contenu de l'entrée du moteur `nom` (sans le préfixe), si le paquet la porte.
    pub fn donnees_moteur(&self, nom: &str) -> Option<&[u8]> {
        self.moteur.iter().find(|(n, _)| n == nom).map(|(_, o)| o.as_slice())
    }

    /// Nombre total de véhicules.
    pub fn vehicules(&self) -> usize {
        self.traces.iter().map(Trace::vehicules).sum()
    }
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;

    pub(crate) fn descripteur_essai() -> Descripteur {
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
            credits: vec![Credit { source: "Données synthétiques".into(), licence: "CC0".into() }],
        }
    }

    #[test]
    fn les_entrees_du_moteur_sortent_telles_quelles() {
        use crate::paquet::{Constructeur, Paquet, Politique};
        let mut c = Constructeur::nouveau(descripteur_essai()).unwrap();
        c.ajouter("moteur/domaine.json", b"{\"tables\":{}}".to_vec()).unwrap();
        c.ajouter("autre/x.bin", vec![1, 2, 3]).unwrap();
        let paquet = Paquet::ouvrir(c.ecrire(None).unwrap(), &Politique::Developpement(Vec::new())).unwrap();
        let station = Station::charger(&paquet).unwrap();
        assert_eq!(station.donnees_moteur("domaine.json"), Some(&b"{\"tables\":{}}"[..]));
        assert_eq!(station.donnees_moteur("x.bin"), None);
        assert_eq!(station.donnees_moteur("absent"), None);
    }

    #[test]
    fn aller_retour_json() {
        let d = descripteur_essai();
        let json = serde_json::to_vec(&d).unwrap();
        assert_eq!(Descripteur::lire(&json).unwrap(), d);
    }

    #[test]
    fn refus() {
        let d = descripteur_essai();
        for abime in [
            Descripteur { format: 2, ..d.clone() },
            Descripteur { id: "../etc".into(), ..d.clone() },
            Descripteur { id: String::new(), ..d.clone() },
            Descripteur { pays: "fra".into(), ..d.clone() },
            Descripteur { version: "1.0-rc".into(), ..d.clone() },
            Descripteur { ouverture: 1005, fermeture: 525, ..d.clone() },
            Descripteur { fuseau: "a\nb".into(), ..d.clone() },
            Descripteur { origine: Origine { lat: 91.0, lon: 0.0 }, ..d.clone() },
        ] {
            assert!(abime.valider().is_err(), "{abime:?}");
        }
        // champ inconnu : refusé
        let mut v = serde_json::to_value(&d).unwrap();
        v["commande"] = serde_json::json!("rm -rf");
        assert_eq!(Descripteur::lire(v.to_string().as_bytes()).unwrap_err().code(), "json");
        assert_eq!(Descripteur::lire(&vec![b' '; 70_000]).unwrap_err().code(), "limite");
    }

    #[test]
    fn bruit_jamais_de_panique() {
        // Descripteur abîmé au hasard : refusé ou valide, jamais de panique.
        use crate::alea::Alea;
        let bon = serde_json::to_vec(&descripteur_essai()).unwrap();
        let mut alea = Alea::nouveau(2029);
        for _ in 0..200_000 {
            let mut o = bon.clone();
            for _ in 0..=alea.sous(4) {
                let i = alea.sous(o.len());
                o[i] = alea.suivant() as u8;
            }
            if alea.sous(5) == 0 {
                o.truncate(alea.sous(o.len()));
            }
            if alea.sous(7) == 0 {
                o.extend((0..alea.sous(40)).map(|_| alea.suivant() as u8));
            }
            if let Ok(d) = Descripteur::lire(&o) {
                d.valider().unwrap();
            }
        }
    }
}
