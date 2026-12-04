//! Parallélisme du cœur : une seule porte d'entrée, pour que le reste du code ne sache pas
//! s'il tourne sur douze fils (PC) ou sur un seul (web).
//!
//! Garantie : le résultat ne dépend jamais du nombre de fils. Chaque tâche écrit dans sa propre
//! tranche de sortie ; rien n'est accumulé dans un ordre qui dépendrait de l'ordonnancement.

/// En dessous de ce nombre d'éléments, le travail reste sur le fil appelant (lancer des
/// tâches coûterait plus que le calcul).
pub const SEUIL: usize = 2048;

/// Règle le nombre de fils du cœur. À appeler une fois au démarrage ; `false` si le bassin
/// de fils existait déjà (le réglage précédent reste alors en place).
pub fn configurer(fils: usize) -> bool {
    #[cfg(feature = "parallele")]
    {
        rayon::ThreadPoolBuilder::new()
            .num_threads(fils.max(1))
            .thread_name(|i| format!("cimes-{i}"))
            .build_global()
            .is_ok()
    }
    #[cfg(not(feature = "parallele"))]
    {
        let _ = fils;
        false
    }
}

/// Nombre de fils réellement utilisés par le cœur.
pub fn fils() -> usize {
    #[cfg(feature = "parallele")]
    {
        rayon::current_num_threads()
    }
    #[cfg(not(feature = "parallele"))]
    {
        1
    }
}

/// Exécute `f` avec exactement `n` fils de calcul (bancs de comparaison, diagnostic).
/// Sans le parallélisme compilé, ou si le bassin ne peut pas être créé, `f` tourne sur le fil appelant.
pub fn avec_fils<R: Send>(n: usize, f: impl FnOnce() -> R + Send) -> R {
    #[cfg(feature = "parallele")]
    {
        match rayon::ThreadPoolBuilder::new().num_threads(n.max(1)).build() {
            Ok(bassin) => bassin.install(f),
            Err(_) => f(),
        }
    }
    #[cfg(not(feature = "parallele"))]
    {
        let _ = n;
        f()
    }
}

/// Applique `f` à chaque élément et rend les résultats dans l'ordre des entrées.
pub fn carte<T: Sync, R: Send>(entrees: &[T], f: impl Fn(&T) -> R + Sync + Send) -> Vec<R> {
    #[cfg(feature = "parallele")]
    {
        use rayon::prelude::*;
        if entrees.len() > 1 {
            return entrees.par_iter().map(f).collect();
        }
    }
    entrees.iter().map(f).collect()
}

/// Découpe `sortie` en tranches de `taille` éléments et appelle `f(rang, tranche)` pour chacune.
pub fn par_tranches<T: Send>(sortie: &mut [T], taille: usize, f: impl Fn(usize, &mut [T]) + Sync + Send) {
    let taille = taille.max(1);
    #[cfg(feature = "parallele")]
    {
        use rayon::prelude::*;
        if sortie.len() >= SEUIL && sortie.len() > taille {
            sortie.par_chunks_mut(taille).enumerate().for_each(|(i, t)| f(i, t));
            return;
        }
    }
    sortie.chunks_mut(taille).enumerate().for_each(|(i, t)| f(i, t));
}

/// Découpe `sortie` en morceaux de longueurs données (une par tâche) et appelle
/// `f(rang, morceau)`. La somme des longueurs ne doit pas dépasser `sortie.len()` ;
/// ce qui dépasse est ignoré.
pub fn par_morceaux<T: Send>(
    sortie: &mut [T],
    longueurs: &[usize],
    f: impl Fn(usize, &mut [T]) + Sync + Send,
) {
    let mut morceaux: Vec<(usize, &mut [T])> = Vec::with_capacity(longueurs.len());
    let mut reste = sortie;
    for (i, &n) in longueurs.iter().enumerate() {
        if n > reste.len() {
            break;
        }
        let (tete, queue) = reste.split_at_mut(n);
        morceaux.push((i, tete));
        reste = queue;
    }
    #[cfg(feature = "parallele")]
    {
        use rayon::prelude::*;
        if morceaux.len() > 1 {
            morceaux.into_par_iter().for_each(|(i, m)| f(i, m));
            return;
        }
    }
    for (i, m) in morceaux {
        f(i, m);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ordre_garde() {
        let e: Vec<u32> = (0..10_000).collect();
        let r = carte(&e, |v| v * 2);
        assert!(r.iter().enumerate().all(|(i, v)| *v == i as u32 * 2));
    }

    #[test]
    fn tranches_et_morceaux() {
        let mut s = vec![0usize; 10_000];
        par_tranches(&mut s, 100, |i, t| t.iter_mut().for_each(|v| *v = i));
        assert_eq!(s[0], 0);
        assert_eq!(s[9_999], 99);
        let mut s = vec![0usize; 10];
        par_morceaux(&mut s, &[3, 0, 5, 9], |i, m| m.iter_mut().for_each(|v| *v = i + 1));
        assert_eq!(s, [1, 1, 1, 3, 3, 3, 3, 3, 0, 0]);
    }
}
