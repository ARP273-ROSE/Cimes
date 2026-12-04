//! Erreurs du cœur : une donnée refusée dit pourquoi, sans jamais arrêter le programme.

use std::fmt;

/// Résultat d'une opération du cœur.
pub type Resultat<T> = Result<T, Erreur>;

/// Raison d'un refus.
#[derive(Debug)]
pub enum Erreur {
    /// Les données s'arrêtent avant la fin annoncée.
    Tronque {
        /// Octets demandés.
        attendu: usize,
        /// Octets restants.
        reste: usize,
    },
    /// Structure non reconnue (signature de fichier, version, champ incohérent).
    Format(String),
    /// Une taille ou un nombre dépasse la borne admise.
    Limite {
        /// Grandeur concernée.
        quoi: &'static str,
        /// Valeur lue.
        valeur: u64,
        /// Borne.
        max: u64,
    },
    /// Le contenu d'une entrée de paquet ne correspond pas à son empreinte.
    Empreinte(String),
    /// Signature absente alors qu'elle est exigée.
    NonSigne,
    /// Signature présente mais fausse, ou clé inconnue.
    Signature,
    /// Valeur hors du domaine admis.
    Valeur {
        /// Champ concerné.
        champ: &'static str,
        /// Explication.
        raison: String,
    },
    /// JSON illisible.
    Json(String),
    /// Erreur de lecture ou d'écriture.
    Es(std::io::Error),
}

impl Erreur {
    /// Raccourci pour une valeur refusée.
    pub fn valeur(champ: &'static str, raison: impl Into<String>) -> Self {
        Self::Valeur { champ, raison: raison.into() }
    }

    /// Code stable, sans texte : sert aux interfaces (traduction côté appelant) et aux tests.
    pub fn code(&self) -> &'static str {
        match self {
            Self::Tronque { .. } => "tronque",
            Self::Format(_) => "format",
            Self::Limite { .. } => "limite",
            Self::Empreinte(_) => "empreinte",
            Self::NonSigne => "non_signe",
            Self::Signature => "signature",
            Self::Valeur { .. } => "valeur",
            Self::Json(_) => "json",
            Self::Es(_) => "es",
        }
    }
}

impl fmt::Display for Erreur {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Tronque { attendu, reste } => {
                write!(f, "données tronquées : {attendu} octets attendus, {reste} restants")
            }
            Self::Format(m) => write!(f, "format non reconnu : {m}"),
            Self::Limite { quoi, valeur, max } => write!(f, "{quoi} : {valeur} dépasse la borne {max}"),
            Self::Empreinte(n) => write!(f, "empreinte fausse pour « {n} »"),
            Self::NonSigne => write!(f, "paquet non signé"),
            Self::Signature => write!(f, "signature refusée"),
            Self::Valeur { champ, raison } => write!(f, "valeur refusée pour « {champ} » : {raison}"),
            Self::Json(m) => write!(f, "JSON illisible : {m}"),
            Self::Es(e) => write!(f, "lecture ou écriture : {e}"),
        }
    }
}

impl std::error::Error for Erreur {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Es(e) => Some(e),
            _ => None,
        }
    }
}

impl From<std::io::Error> for Erreur {
    fn from(e: std::io::Error) -> Self {
        Self::Es(e)
    }
}

impl From<serde_json::Error> for Erreur {
    fn from(e: serde_json::Error) -> Self {
        Self::Json(e.to_string())
    }
}
