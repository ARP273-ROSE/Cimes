//! Maillages de triangles : formes de base, transformation, fusion, empreinte.
//!
//! La fusion remplace des centaines de petits objets par un seul : c'est ce qui borne le nombre
//! d'appels de dessin, premier frein mesuré sur carte graphique dédiée.

use crate::erreur::{Erreur, Resultat};
use crate::parallele;
use sha2::{Digest, Sha256};

/// Maillage indexé : un sommet = une position et une normale.
#[derive(Debug, Clone, Default, PartialEq)]
pub struct Maillage {
    /// Positions des sommets (x, y, z) en mètres.
    pub positions: Vec<[f32; 3]>,
    /// Normales unitaires, une par sommet.
    pub normales: Vec<[f32; 3]>,
    /// Triangles, trois indices chacun, face avant dans le sens des aiguilles d'une montre.
    pub indices: Vec<u32>,
}

/// Transformation affine 3 × 4, rangée ligne par ligne :
/// `[xx, yx, zx, ox,  xy, yy, zy, oy,  xz, yz, zz, oz]` (colonnes = axes de la base, puis origine).
/// C'est aussi l'ordre attendu par le tampon d'un `MultiMesh` de Godot.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Affine(pub [f32; 12]);

impl Affine {
    /// Ne change rien.
    pub const IDENTITE: Self = Self([1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0]);

    /// Déplacement pur.
    pub fn translation(t: [f32; 3]) -> Self {
        Self([1.0, 0.0, 0.0, t[0], 0.0, 1.0, 0.0, t[1], 0.0, 0.0, 1.0, t[2]])
    }

    /// Rotation autour de la verticale puis déplacement. `cos` et `sin` sont ceux de l'angle de
    /// lacet : l'axe z local est porté par (sin, 0, cos).
    pub fn lacet(cos: f32, sin: f32, t: [f32; 3]) -> Self {
        Self([cos, 0.0, sin, t[0], 0.0, 1.0, 0.0, t[1], -sin, 0.0, cos, t[2]])
    }

    /// Image d'un point.
    pub fn point(&self, p: [f32; 3]) -> [f32; 3] {
        let m = &self.0;
        [
            m[0] * p[0] + m[1] * p[1] + m[2] * p[2] + m[3],
            m[4] * p[0] + m[5] * p[1] + m[6] * p[2] + m[7],
            m[8] * p[0] + m[9] * p[1] + m[10] * p[2] + m[11],
        ]
    }
}

/// Applique la transformation à une série de points (`deplacer` = vrai) ou de directions (faux).
/// Traite `min(entree.len(), sortie.len())` éléments.
///
/// Volontairement sans variante AVX2 : mesurée 20 à 35 % plus lente que le code de base sur
/// des pièces de quelques dizaines de sommets (banc `fusion_maillages`, Ryzen 5 8500G, 04/12/2026).
pub fn transformer(m: &[f32; 12], entree: &[[f32; 3]], sortie: &mut [[f32; 3]], deplacer: bool) {
    let (ox, oy, oz) = if deplacer { (m[3], m[7], m[11]) } else { (0.0, 0.0, 0.0) };
    for (s, p) in sortie.iter_mut().zip(entree) {
        *s = [
            m[0] * p[0] + m[1] * p[1] + m[2] * p[2] + ox,
            m[4] * p[0] + m[5] * p[1] + m[6] * p[2] + oy,
            m[8] * p[0] + m[9] * p[1] + m[10] * p[2] + oz,
        ];
    }
}

impl Maillage {
    /// Nombre de triangles.
    pub fn triangles(&self) -> usize {
        self.indices.len() / 3
    }

    /// Vérifie la cohérence interne : autant de normales que de positions, indices par trois et
    /// tous dans les bornes, nombres finis.
    pub fn valider(&self) -> Resultat<()> {
        if self.positions.len() != self.normales.len() {
            return Err(Erreur::valeur("maillage", "nombre de normales différent du nombre de sommets"));
        }
        if !self.indices.len().is_multiple_of(3) {
            return Err(Erreur::valeur("maillage", "indices non groupés par trois"));
        }
        let n = self.positions.len();
        if self.indices.iter().any(|&i| i as usize >= n) {
            return Err(Erreur::valeur("maillage", "indice hors des sommets"));
        }
        if self.positions.iter().chain(&self.normales).flatten().any(|v| !v.is_finite()) {
            return Err(Erreur::valeur("maillage", "coordonnée non finie"));
        }
        Ok(())
    }

    /// Empreinte SHA-256 du contenu : deux maillages identiques au bit près ont la même.
    pub fn empreinte(&self) -> [u8; 32] {
        let mut h = Sha256::new();
        for v in self.positions.iter().chain(&self.normales).flatten() {
            h.update(v.to_le_bytes());
        }
        for i in &self.indices {
            h.update(i.to_le_bytes());
        }
        h.finalize().into()
    }

    /// Cylindre vertical ouvert en bas, fermé en haut, pied à l'origine (fût de pylône).
    pub fn cylindre(rayon: f32, hauteur: f32, cotes: u32) -> Self {
        let cotes = cotes.clamp(3, 64);
        let mut m = Self::default();
        for k in 0..=cotes {
            let a = std::f64::consts::TAU * f64::from(k) / f64::from(cotes);
            let (c, s) = (libm::cos(a) as f32, libm::sin(a) as f32);
            m.positions.push([rayon * c, 0.0, rayon * s]);
            m.positions.push([rayon * c, hauteur, rayon * s]);
            m.normales.push([c, 0.0, s]);
            m.normales.push([c, 0.0, s]);
        }
        for k in 0..cotes {
            let b = 2 * k;
            m.indices.extend_from_slice(&[b, b + 1, b + 2, b + 2, b + 1, b + 3]);
        }
        // couvercle
        let centre = m.positions.len() as u32;
        m.positions.push([0.0, hauteur, 0.0]);
        m.normales.push([0.0, 1.0, 0.0]);
        for k in 0..cotes {
            let a = std::f64::consts::TAU * f64::from(k) / f64::from(cotes);
            m.positions.push([rayon * libm::cos(a) as f32, hauteur, rayon * libm::sin(a) as f32]);
            m.normales.push([0.0, 1.0, 0.0]);
        }
        for k in 0..cotes {
            m.indices.extend_from_slice(&[centre, centre + 1 + (k + 1) % cotes, centre + 1 + k]);
        }
        m
    }

    /// Tube le long d'une suite de points (câble). Les points confondus sont ignorés ; il faut au
    /// moins deux points distincts, sinon le maillage est vide.
    pub fn tube(points: &[[f32; 3]], rayon: f32, cotes: u32) -> Self {
        let cotes = cotes.clamp(3, 32);
        let mut m = Self::default();
        let mut axe: Vec<[f32; 3]> = Vec::with_capacity(points.len());
        for p in points {
            if axe.last().is_none_or(|q| distance2(*q, *p) > 1e-8) {
                axe.push(*p);
            }
        }
        if axe.len() < 2 {
            return m;
        }
        let dernier = axe.len() - 1;
        for (i, p) in axe.iter().enumerate() {
            let avant = axe[i.saturating_sub(1)];
            let apres = axe[(i + 1).min(dernier)];
            let t = normer([apres[0] - avant[0], apres[1] - avant[1], apres[2] - avant[2]]);
            // repère autour de la tangente ; un câble n'est jamais vertical, sinon on prend x
            let appui = if t[1].abs() < 0.99 { [0.0, 1.0, 0.0] } else { [1.0, 0.0, 0.0] };
            let u = normer(vectoriel(appui, t));
            let v = vectoriel(t, u);
            for k in 0..cotes {
                let a = std::f64::consts::TAU * f64::from(k) / f64::from(cotes);
                let (c, s) = (libm::cos(a) as f32, libm::sin(a) as f32);
                let n = [u[0] * c + v[0] * s, u[1] * c + v[1] * s, u[2] * c + v[2] * s];
                m.positions.push([p[0] + rayon * n[0], p[1] + rayon * n[1], p[2] + rayon * n[2]]);
                m.normales.push(n);
            }
        }
        for i in 0..dernier as u32 {
            for k in 0..cotes {
                let a = i * cotes + k;
                let b = i * cotes + (k + 1) % cotes;
                let (c, d) = (a + cotes, b + cotes);
                m.indices.extend_from_slice(&[a, c, b, b, c, d]);
            }
        }
        m
    }
}

/// Fusionne des pièces, chacune placée par sa transformation (rotation et déplacement : pas de
/// miroir ni d'échelle, les normales sont tournées telles quelles).
pub fn fusionner(pieces: &[(&Maillage, Affine)]) -> Resultat<Maillage> {
    let mut sommets = 0usize;
    let mut indices = 0usize;
    let mut bases = Vec::with_capacity(pieces.len());
    for (m, _) in pieces {
        if m.positions.len() != m.normales.len() {
            return Err(Erreur::valeur("maillage", "nombre de normales différent du nombre de sommets"));
        }
        bases.push(sommets as u32);
        sommets += m.positions.len();
        indices += m.indices.len();
    }
    if u32::try_from(sommets).is_err() {
        return Err(Erreur::Limite {
            quoi: "sommets fusionnés",
            valeur: sommets as u64,
            max: u64::from(u32::MAX),
        });
    }
    let l_sommets: Vec<usize> = pieces.iter().map(|(m, _)| m.positions.len()).collect();
    let l_indices: Vec<usize> = pieces.iter().map(|(m, _)| m.indices.len()).collect();
    let mut sortie = Maillage {
        positions: vec![[0.0; 3]; sommets],
        normales: vec![[0.0; 3]; sommets],
        indices: vec![0; indices],
    };
    parallele::par_morceaux(&mut sortie.positions, &l_sommets, |i, s| {
        let (m, a) = &pieces[i];
        transformer(&a.0, &m.positions, s, true);
    });
    parallele::par_morceaux(&mut sortie.normales, &l_sommets, |i, s| {
        let (m, a) = &pieces[i];
        transformer(&a.0, &m.normales, s, false);
    });
    parallele::par_morceaux(&mut sortie.indices, &l_indices, |i, s| {
        let base = bases[i];
        for (d, o) in s.iter_mut().zip(&pieces[i].0.indices) {
            *d = o + base;
        }
    });
    Ok(sortie)
}

fn distance2(a: [f32; 3], b: [f32; 3]) -> f32 {
    let d = [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
    d[0] * d[0] + d[1] * d[1] + d[2] * d[2]
}

fn vectoriel(a: [f32; 3], b: [f32; 3]) -> [f32; 3] {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}

fn normer(v: [f32; 3]) -> [f32; 3] {
    let n = (v[0] * v[0] + v[1] * v[1] + v[2] * v[2]).sqrt();
    if n > 1e-12 { [v[0] / n, v[1] / n, v[2] / n] } else { [0.0, 1.0, 0.0] }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::acceleration::{Niveau, plafonner};

    #[test]
    fn formes_valides() {
        let c = Maillage::cylindre(0.4, 12.0, 12);
        c.valider().unwrap();
        assert_eq!(c.triangles(), 36);
        let t =
            Maillage::tube(&[[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [10.0, 1.0, 0.0], [20.0, 1.5, 0.0]], 0.03, 6);
        t.valider().unwrap();
        assert_eq!(t.positions.len(), 18, "le point doublé est ignoré");
        assert_eq!(t.triangles(), 24);
        assert_eq!(Maillage::tube(&[[1.0; 3]], 0.03, 6).triangles(), 0);
    }

    #[test]
    fn fusion_place_et_renumerote() {
        let c = Maillage::cylindre(1.0, 2.0, 8);
        let f = fusionner(&[(&c, Affine::IDENTITE), (&c, Affine::translation([10.0, 0.0, 0.0]))]).unwrap();
        f.valider().unwrap();
        assert_eq!(f.positions.len(), 2 * c.positions.len());
        assert_eq!(f.triangles(), 2 * c.triangles());
        let n = c.positions.len();
        assert_eq!(f.positions[n][0], c.positions[0][0] + 10.0);
        assert_eq!(f.normales[n], c.normales[0], "une normale ne se déplace pas");
        assert_eq!(f.indices[c.indices.len()], c.indices[0] + n as u32);
    }

    #[test]
    fn lacet_quart_de_tour() {
        // cos 0, sin 1 : l'axe z local part vers +x
        let a = Affine::lacet(0.0, 1.0, [0.0; 3]);
        assert_eq!(a.point([0.0, 0.0, 1.0]), [1.0, 0.0, 0.0]);
    }

    #[test]
    fn meme_empreinte_a_tous_les_niveaux() {
        let c = Maillage::cylindre(0.37, 11.3, 24);
        let pieces: Vec<(&Maillage, Affine)> =
            (0..300).map(|i| (&c, Affine::lacet(0.6, 0.8, [i as f32 * 1.7, 0.3, -2.1]))).collect();
        let reel = plafonner(Niveau::V3);
        let rapide = fusionner(&pieces).unwrap().empreinte();
        plafonner(Niveau::Base);
        let base = fusionner(&pieces).unwrap().empreinte();
        plafonner(reel);
        assert_eq!(rapide, base);
    }

    #[test]
    fn incoherence_refusee() {
        let mut c = Maillage::cylindre(1.0, 1.0, 6);
        c.indices[0] = 9999;
        assert!(c.valider().is_err());
        c.normales.pop();
        assert!(fusionner(&[(&c, Affine::IDENTITE)]).is_err());
    }
}
