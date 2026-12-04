//! Choix du jeu d'instructions à l'exécution.
//!
//! Le programme distribué est compilé pour le processeur le plus modeste (x86-64 de base,
//! ARM64 avec NEON). Au démarrage, le cœur regarde ce que sait faire la machine et, pour les
//! boucles chaudes, appelle une copie de la même fonction compilée pour AVX2 + FMA quand le
//! processeur les a. C'est la même source Rust des deux côtés : aucune multiplication-addition
//! n'est fusionnée par le compilateur, donc les résultats sont identiques au bit près.
//!
//! Seul module du cœur où `unsafe` est admis : appeler une fonction `#[target_feature]`
//! depuis du code ordinaire l'exige. Chaque appel est précédé du test qui le justifie.

use std::sync::atomic::{AtomicU8, Ordering};

/// Niveau d'instructions utilisé par les boucles chaudes.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub enum Niveau {
    /// Jeu d'instructions de base de la cible de compilation.
    Base = 1,
    /// x86-64-v3 : AVX2 et FMA.
    V3 = 2,
}

impl Niveau {
    /// Nom court, pour les rapports.
    pub fn nom(self) -> &'static str {
        match self {
            Self::Base => "base",
            Self::V3 => "x86-64-v3",
        }
    }
}

static NIVEAU: AtomicU8 = AtomicU8::new(0);

fn detecter() -> Niveau {
    #[cfg(target_arch = "x86_64")]
    if std::arch::is_x86_feature_detected!("avx2") && std::arch::is_x86_feature_detected!("fma") {
        return Niveau::V3;
    }
    Niveau::Base
}

/// Niveau en vigueur (détecté au premier appel).
pub fn niveau() -> Niveau {
    match NIVEAU.load(Ordering::Relaxed) {
        1 => Niveau::Base,
        2 => Niveau::V3,
        _ => {
            let n = detecter();
            NIVEAU.store(n as u8, Ordering::Relaxed);
            n
        }
    }
}

/// Plafonne le niveau (bancs de comparaison, diagnostic). On ne peut jamais dépasser ce que
/// la machine sait faire : la demande est ramenée au niveau détecté.
pub fn plafonner(max: Niveau) -> Niveau {
    let n = detecter().min(max);
    NIVEAU.store(n as u8, Ordering::Relaxed);
    n
}

/// Déclare `$nom` : appelle `$generique` compilée pour le meilleur niveau disponible.
/// `$generique` doit être `#[inline(always)]` pour être recompilée dans la variante rapide.
macro_rules! multi_niveau {
    ($(#[$doc:meta])* $vis:vis fn $nom:ident ( $($arg:ident : $ty:ty),* $(,)? ) $(-> $ret:ty)? => $generique:path) => {
        $(#[$doc])*
        $vis fn $nom($($arg: $ty),*) $(-> $ret)? {
            #[cfg(target_arch = "x86_64")]
            {
                #[target_feature(enable = "avx2,fma")]
                fn v3($($arg: $ty),*) $(-> $ret)? {
                    $generique($($arg),*)
                }
                if $crate::acceleration::niveau() >= $crate::acceleration::Niveau::V3 {
                    // SAFETY : `niveau()` ne rend V3 que si AVX2 et FMA ont été détectés
                    // sur ce processeur (`detecter`), et `plafonner` ne peut que l'abaisser.
                    #[allow(unsafe_code)]
                    return unsafe { v3($($arg),*) };
                }
            }
            $generique($($arg),*)
        }
    };
}
pub(crate) use multi_niveau;

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn plafond_jamais_au_dessus_de_la_machine() {
        let reel = detecter();
        assert_eq!(plafonner(Niveau::Base), Niveau::Base);
        assert_eq!(niveau(), Niveau::Base);
        assert_eq!(plafonner(Niveau::V3), reel);
        assert_eq!(niveau(), reel);
    }
}
