//! Relief : grille régulière de hauteurs, quantifiées sur 16 bits.
//!
//! Le nœud (i, j) est en `x = x0 + i·pas`, `z = z0 + j·pas` ; sa hauteur vaut
//! `base + q·quantum`. À 5 cm de quantum, 16 bits couvrent 3 276 m de dénivelée.

use crate::acceleration::multi_niveau;
use crate::alea::melange;
use crate::binaire::{Ecrivain, Lecteur};
use crate::erreur::{Erreur, Resultat};
use crate::maillage::Maillage;
use crate::parallele;

const MAGIE: [u8; 4] = *b"CIMR";
const VERSION: u16 = 1;
/// Plus grand côté admis, en nœuds.
pub const COTE_MAX: u32 = 16_384;
/// Plus grand nombre de nœuds admis (128 Mio de hauteurs).
pub const NOEUDS_MAX: u64 = 64 << 20;
/// Plus grand côté d'une tuile, en mailles.
pub const TUILE_MAX: u32 = 512;

/// Grille de hauteurs d'une station.
#[derive(Debug, Clone, PartialEq)]
pub struct Relief {
    nx: u32,
    nz: u32,
    x0: f64,
    z0: f64,
    pas: f32,
    base: f32,
    quantum: f32,
    q: Vec<u16>,
}

/// Demande de tuile : un rectangle de `mailles` × `mailles_z` mailles à partir du nœud
/// (`i`, `j`), en ne gardant qu'un nœud sur `saut` (niveau de détail).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Tuile {
    /// Premier nœud en x.
    pub i: u32,
    /// Premier nœud en z.
    pub j: u32,
    /// Mailles en x.
    pub mailles: u32,
    /// Mailles en z.
    pub mailles_z: u32,
    /// Un nœud sur `saut`.
    pub saut: u32,
}

impl Tuile {
    /// Tuile carrée.
    pub fn carree(i: u32, j: u32, mailles: u32, saut: u32) -> Self {
        Self { i, j, mailles, mailles_z: mailles, saut }
    }
}

#[inline(always)]
fn normales_ligne_generique(
    ouest: &[f32],
    est: &[f32],
    nord: &[f32],
    sud: &[f32],
    deux_pas: f32,
    sortie: &mut [[f32; 3]],
) {
    for ((((s, o), e), n), d) in sortie.iter_mut().zip(ouest).zip(est).zip(nord).zip(sud) {
        let (nx, nz) = (o - e, n - d);
        let inv = 1.0 / (nx * nx + deux_pas * deux_pas + nz * nz).sqrt();
        *s = [nx * inv, deux_pas * inv, nz * inv];
    }
}

multi_niveau!(
    /// Normales d'une rangée de nœuds, par différences centrées avec les quatre voisins.
    fn normales_ligne(ouest: &[f32], est: &[f32], nord: &[f32], sud: &[f32], deux_pas: f32, sortie: &mut [[f32; 3]])
        => normales_ligne_generique
);

#[inline(always)]
fn dequantifier_generique(q: &[u16], base: f32, quantum: f32, sortie: &mut [f32]) {
    for (s, v) in sortie.iter_mut().zip(q) {
        *s = base + f32::from(*v) * quantum;
    }
}

multi_niveau!(
    /// Hauteurs en mètres d'une rangée de valeurs quantifiées.
    fn dequantifier(q: &[u16], base: f32, quantum: f32, sortie: &mut [f32]) => dequantifier_generique
);

impl Relief {
    /// Construit un relief à partir de hauteurs en mètres (rangées du nord au sud, d'ouest en est).
    /// Les hauteurs sont arrondies au quantum ; celles qui sortent de la plage sont refusées.
    pub fn depuis_hauteurs(
        nx: u32,
        nz: u32,
        x0: f64,
        z0: f64,
        pas: f32,
        quantum: f32,
        h: &[f32],
    ) -> Resultat<Self> {
        verifier_grille(nx, nz, x0, z0, pas, quantum)?;
        if h.len() as u64 != u64::from(nx) * u64::from(nz) {
            return Err(Erreur::valeur("relief", "nombre de hauteurs différent de nx × nz"));
        }
        if h.iter().any(|v| !v.is_finite()) {
            return Err(Erreur::valeur("relief", "hauteur non finie"));
        }
        let mini = h.iter().copied().fold(f32::INFINITY, f32::min);
        let maxi = h.iter().copied().fold(f32::NEG_INFINITY, f32::max);
        let base = (mini / quantum).floor() * quantum;
        if (maxi - base) / quantum > f32::from(u16::MAX) {
            return Err(Erreur::valeur("relief", "dénivelée trop grande pour ce quantum"));
        }
        let q = h.iter().map(|v| ((v - base) / quantum).round() as u16).collect();
        Ok(Self { nx, nz, x0, z0, pas, base, quantum, q })
    }

    /// Relief d'essai : montagne fractale reproductible (bruit de valeur à cinq octaves).
    /// Aucune donnée réelle ; sert à la station de démonstration, aux tests et aux bancs.
    pub fn synthetique(nx: u32, nz: u32, pas: f32, graine: u64) -> Resultat<Self> {
        verifier_grille(nx, nz, 0.0, 0.0, pas, 0.05)?;
        let (x0, z0) = (-f64::from(nx - 1) * f64::from(pas) / 2.0, -f64::from(nz - 1) * f64::from(pas) / 2.0);
        let mut h = vec![0f32; nx as usize * nz as usize];
        parallele::par_tranches(&mut h, nx as usize, |j, rangee| {
            for (i, v) in rangee.iter_mut().enumerate() {
                let (x, z) = (i as f64 * f64::from(pas), j as f64 * f64::from(pas));
                let mut somme = 0.0;
                let (mut amplitude, mut longueur) = (700.0, 6000.0);
                for octave in 0..5u64 {
                    somme += amplitude * bruit(x / longueur, z / longueur, graine.wrapping_add(octave));
                    amplitude *= 0.45;
                    longueur *= 0.5;
                }
                *v = (1500.0 + somme) as f32;
            }
        });
        Self::depuis_hauteurs(nx, nz, x0, z0, pas, 0.05, &h)
    }

    /// Lit un relief encodé par [`Self::encoder`].
    pub fn decoder(octets: &[u8]) -> Resultat<Self> {
        let mut l = Lecteur::nouveau(octets);
        l.entete(MAGIE, VERSION)?;
        let (nx, nz) = (l.u32()?, l.u32()?);
        let (x0, z0) = (l.f64("relief.x0")?, l.f64("relief.z0")?);
        let (pas, base, quantum) = (l.f32("relief.pas")?, l.f32("relief.base")?, l.f32("relief.quantum")?);
        verifier_grille(nx, nz, x0, z0, pas, quantum)?;
        if base.abs() > 20_000.0 {
            return Err(Erreur::valeur("relief.base", "altitude de base hors de ±20 km"));
        }
        let noeuds = nx as usize * nz as usize;
        let brut = l.octets(noeuds * 2)?;
        l.fin()?;
        let q = brut.as_chunks::<2>().0.iter().map(|c| u16::from_le_bytes(*c)).collect();
        Ok(Self { nx, nz, x0, z0, pas, base, quantum, q })
    }

    /// Encode le relief (lu par [`Self::decoder`]).
    pub fn encoder(&self) -> Vec<u8> {
        let mut e = Ecrivain::nouveau();
        e.entete(MAGIE, VERSION);
        e.u32(self.nx);
        e.u32(self.nz);
        e.f64(self.x0);
        e.f64(self.z0);
        e.f32(self.pas);
        e.f32(self.base);
        e.f32(self.quantum);
        let mut o = e.finir();
        o.reserve(self.q.len() * 2);
        for v in &self.q {
            o.extend_from_slice(&v.to_le_bytes());
        }
        o
    }

    /// Nœuds en x et en z.
    pub fn dimensions(&self) -> (u32, u32) {
        (self.nx, self.nz)
    }

    /// Pas de la grille (m).
    pub fn pas(&self) -> f32 {
        self.pas
    }

    /// Emprise : (x mini, z mini, x maxi, z maxi) en mètres.
    pub fn emprise(&self) -> [f64; 4] {
        let p = f64::from(self.pas);
        [self.x0, self.z0, self.x0 + f64::from(self.nx - 1) * p, self.z0 + f64::from(self.nz - 1) * p]
    }

    /// Altitudes extrêmes représentables par les données (mini, maxi) en mètres.
    pub fn altitudes(&self) -> (f32, f32) {
        let mini = self.q.iter().copied().min().unwrap_or(0);
        let maxi = self.q.iter().copied().max().unwrap_or(0);
        (self.base + f32::from(mini) * self.quantum, self.base + f32::from(maxi) * self.quantum)
    }

    fn noeud(&self, i: u32, j: u32) -> f32 {
        let (i, j) = (i.min(self.nx - 1) as usize, j.min(self.nz - 1) as usize);
        self.base + f32::from(self.q[j * self.nx as usize + i]) * self.quantum
    }

    /// Hauteur du sol en (x, z), par interpolation bilinéaire. Hors de la grille, c'est la
    /// hauteur du bord le plus proche.
    pub fn hauteur(&self, x: f64, z: f64) -> f32 {
        let p = f64::from(self.pas);
        let fx = ((x - self.x0) / p).clamp(0.0, f64::from(self.nx - 1));
        let fz = ((z - self.z0) / p).clamp(0.0, f64::from(self.nz - 1));
        let (i, j) = ((fx as u32).min(self.nx - 2), (fz as u32).min(self.nz - 2));
        let (u, v) = ((fx - f64::from(i)) as f32, (fz - f64::from(j)) as f32);
        let haut = self.noeud(i, j) * (1.0 - u) + self.noeud(i + 1, j) * u;
        let bas = self.noeud(i, j + 1) * (1.0 - u) + self.noeud(i + 1, j + 1) * u;
        haut * (1.0 - v) + bas * v
    }

    /// Hauteurs du sol pour une série de points (x, z), calculées sur tous les fils.
    pub fn hauteurs(&self, points: &[[f64; 2]]) -> Vec<f32> {
        let mut sortie = vec![0f32; points.len()];
        parallele::par_tranches(&mut sortie, 4096, |rang, tranche| {
            let debut = rang * 4096;
            for (s, p) in tranche.iter_mut().zip(&points[debut..]) {
                *s = self.hauteur(p[0], p[1]);
            }
        });
        sortie
    }

    /// Vérifie qu'une demande de tuile tient dans la grille.
    pub fn verifier_tuile(&self, t: Tuile) -> Resultat<()> {
        for m in [t.mailles, t.mailles_z] {
            if m == 0 || m > TUILE_MAX {
                return Err(Erreur::Limite {
                    quoi: "mailles par tuile",
                    valeur: u64::from(m),
                    max: u64::from(TUILE_MAX),
                });
            }
        }
        if t.saut == 0 || t.saut > 256 {
            return Err(Erreur::Limite { quoi: "saut de tuile", valeur: u64::from(t.saut), max: 256 });
        }
        let fin_i = u64::from(t.i) + u64::from(t.mailles) * u64::from(t.saut);
        let fin_j = u64::from(t.j) + u64::from(t.mailles_z) * u64::from(t.saut);
        if fin_i >= u64::from(self.nx) || fin_j >= u64::from(self.nz) {
            return Err(Erreur::valeur("tuile", "tuile hors de la grille"));
        }
        Ok(())
    }

    /// Maillage d'une tuile, positions exprimées par rapport à `centre` (origine flottante :
    /// le moteur travaille en simple précision, les grandes coordonnées restent ici).
    pub fn tuile(&self, t: Tuile, centre: [f64; 3]) -> Resultat<Maillage> {
        self.verifier_tuile(t)?;
        let (n, nz) = (t.mailles as usize + 1, t.mailles_z as usize + 1); // nœuds par côté
        let large = n + 2; // avec une marge d'un nœud pour les normales
        let pas = self.pas * t.saut as f32;
        // hauteurs locales, marge comprise (bords de grille répétés)
        let mut h = vec![0f32; large * (nz + 2)];
        let mut rangee_q = vec![0u16; large];
        for (b, rangee) in h.chunks_exact_mut(large).enumerate() {
            let j = (i64::from(t.j) + (b as i64 - 1) * i64::from(t.saut)).clamp(0, i64::from(self.nz - 1))
                as usize;
            for (a, q) in rangee_q.iter_mut().enumerate() {
                let i = (i64::from(t.i) + (a as i64 - 1) * i64::from(t.saut)).clamp(0, i64::from(self.nx - 1))
                    as usize;
                *q = self.q[j * self.nx as usize + i];
            }
            dequantifier(&rangee_q, self.base, self.quantum, rangee);
        }
        let mut m = Maillage {
            positions: Vec::with_capacity(n * nz),
            normales: vec![[0.0; 3]; n * nz],
            indices: Vec::with_capacity(t.mailles as usize * t.mailles_z as usize * 6),
        };
        let p = f64::from(self.pas);
        let x_tuile = (self.x0 + f64::from(t.i) * p - centre[0]) as f32;
        let z_tuile = (self.z0 + f64::from(t.j) * p - centre[2]) as f32;
        let y_centre = centre[1] as f32;
        for b in 0..nz {
            let ligne = &h[(b + 1) * large..(b + 2) * large];
            for a in 0..n {
                m.positions.push([
                    x_tuile + a as f32 * pas,
                    ligne[a + 1] - y_centre,
                    z_tuile + b as f32 * pas,
                ]);
            }
            let nord = &h[b * large + 1..b * large + 1 + n];
            let sud = &h[(b + 2) * large + 1..(b + 2) * large + 1 + n];
            normales_ligne(
                &ligne[..n],
                &ligne[2..],
                nord,
                sud,
                2.0 * pas,
                &mut m.normales[b * n..(b + 1) * n],
            );
        }
        let n32 = n as u32;
        for b in 0..t.mailles_z {
            for a in 0..t.mailles {
                let s = b * n32 + a;
                m.indices.extend_from_slice(&[s, s + 1, s + n32, s + 1, s + n32 + 1, s + n32]);
            }
        }
        Ok(m)
    }

    /// Plusieurs tuiles d'un coup, une par fil disponible ; même ordre que la demande.
    pub fn tuiles(&self, demandes: &[Tuile], centre: [f64; 3]) -> Resultat<Vec<Maillage>> {
        parallele::carte(demandes, |t| self.tuile(*t, centre)).into_iter().collect()
    }
}

fn verifier_grille(nx: u32, nz: u32, x0: f64, z0: f64, pas: f32, quantum: f32) -> Resultat<()> {
    for (quoi, v) in [("relief.nx", nx), ("relief.nz", nz)] {
        if v < 2 {
            return Err(Erreur::valeur(quoi, "il faut au moins deux nœuds"));
        }
        if v > COTE_MAX {
            return Err(Erreur::Limite { quoi, valeur: u64::from(v), max: u64::from(COTE_MAX) });
        }
    }
    let noeuds = u64::from(nx) * u64::from(nz);
    if noeuds > NOEUDS_MAX {
        return Err(Erreur::Limite { quoi: "nœuds du relief", valeur: noeuds, max: NOEUDS_MAX });
    }
    if !(pas.is_finite() && (0.1..=1000.0).contains(&pas)) {
        return Err(Erreur::valeur("relief.pas", "pas hors de 0,1 à 1 000 m"));
    }
    if !(quantum.is_finite() && (0.001..=10.0).contains(&quantum)) {
        return Err(Erreur::valeur("relief.quantum", "quantum hors de 1 mm à 10 m"));
    }
    if !(x0.is_finite() && z0.is_finite() && x0.abs() <= 1.0e6 && z0.abs() <= 1.0e6) {
        return Err(Erreur::valeur("relief.origine", "coin de grille à plus de 1 000 km de l'origine"));
    }
    Ok(())
}

/// Bruit de valeur lissé dans [-1, 1], reproductible.
fn bruit(x: f64, z: f64, graine: u64) -> f64 {
    let (ix, iz) = (x.floor(), z.floor());
    let (u, v) = (x - ix, z - iz);
    let (u, v) = (u * u * (3.0 - 2.0 * u), v * v * (3.0 - 2.0 * v));
    let coin = |dx: i64, dz: i64| {
        let cle =
            (ix as i64 + dx) as u64 ^ ((iz as i64 + dz) as u64).rotate_left(32) ^ graine.rotate_left(17);
        (melange(cle) >> 11) as f64 / (1u64 << 52) as f64 - 1.0
    };
    let haut = coin(0, 0) * (1.0 - u) + coin(1, 0) * u;
    let bas = coin(0, 1) * (1.0 - u) + coin(1, 1) * u;
    haut * (1.0 - v) + bas * v
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::acceleration::{Niveau, plafonner};

    fn plan_incline() -> Relief {
        // hauteur = 1000 + 0,5·x + 0,25·z sur une grille de 10 m
        let (nx, nz) = (21u32, 11u32);
        let h: Vec<f32> =
            (0..nz).flat_map(|j| (0..nx).map(move |i| 1000.0 + 5.0 * i as f32 + 2.5 * j as f32)).collect();
        Relief::depuis_hauteurs(nx, nz, 0.0, 0.0, 10.0, 0.05, &h).unwrap()
    }

    #[test]
    fn bilineaire_exacte_sur_un_plan() {
        let r = plan_incline();
        assert!((r.hauteur(0.0, 0.0) - 1000.0).abs() < 0.03);
        assert!((r.hauteur(55.0, 25.0) - (1000.0 + 27.5 + 6.25)).abs() < 0.03);
        // hors grille : bord le plus proche
        assert!((r.hauteur(-500.0, -500.0) - 1000.0).abs() < 0.03);
        assert!((r.hauteur(1e9, 1e9) - (1000.0 + 100.0 + 25.0)).abs() < 0.03);
        let lot = r.hauteurs(&[[55.0, 25.0], [0.0, 0.0]]);
        assert_eq!(lot, vec![r.hauteur(55.0, 25.0), r.hauteur(0.0, 0.0)]);
    }

    #[test]
    fn aller_retour_binaire() {
        let r = Relief::synthetique(65, 33, 25.0, 7).unwrap();
        let o = r.encoder();
        assert_eq!(Relief::decoder(&o).unwrap(), r);
        assert_eq!(Relief::decoder(&o[..o.len() - 1]).unwrap_err().code(), "tronque");
        let mut trop = o.clone();
        trop.push(0);
        assert_eq!(Relief::decoder(&trop).unwrap_err().code(), "format");
    }

    #[test]
    fn dimensions_folles_refusees_avant_allocation() {
        let mut e = Ecrivain::nouveau();
        e.entete(MAGIE, VERSION);
        e.u32(u32::MAX);
        e.u32(u32::MAX);
        e.f64(0.0);
        e.f64(0.0);
        e.f32(25.0);
        e.f32(0.0);
        e.f32(0.05);
        assert_eq!(Relief::decoder(&e.finir()).unwrap_err().code(), "limite");
    }

    #[test]
    fn tuile_sur_un_plan() {
        let r = plan_incline();
        let m = r.tuile(Tuile::carree(2, 1, 4, 2), [0.0, 1000.0, 0.0]).unwrap();
        m.valider().unwrap();
        assert_eq!(m.positions.len(), 25);
        assert_eq!(m.triangles(), 32);
        assert_eq!(m.positions[0], [20.0, 10.0 + 2.5, 10.0]);
        // normale d'un plan : proportionnelle à (−0,5 ; 1 ; −0,25)
        let n = m.normales[12];
        let attendu = {
            let l = (0.25f32 + 1.0 + 0.0625).sqrt();
            [-0.5 / l, 1.0 / l, -0.25 / l]
        };
        assert!(n.iter().zip(attendu).all(|(a, b)| (a - b).abs() < 1e-3), "{n:?}");
        // face avant vers le haut : (b − a) × (c − a) pointe vers le bas pour un triangle
        // décrit dans le sens des aiguilles d'une montre vu du dessus
        let (a, b, c) = (
            m.positions[m.indices[0] as usize],
            m.positions[m.indices[1] as usize],
            m.positions[m.indices[2] as usize],
        );
        let y = (b[2] - a[2]) * (c[0] - a[0]) - (b[0] - a[0]) * (c[2] - a[2]);
        assert!(y < 0.0);
    }

    #[test]
    fn tuiles_identiques_a_tous_les_niveaux_et_en_parallele() {
        let r = Relief::synthetique(257, 257, 25.0, 3).unwrap();
        let demandes: Vec<Tuile> =
            (0..4).flat_map(|j| (0..4).map(move |i| Tuile::carree(i * 64, j * 64, 63, 1))).collect();
        let reel = plafonner(Niveau::V3);
        let rapide: Vec<_> = r.tuiles(&demandes, [0.0; 3]).unwrap().iter().map(Maillage::empreinte).collect();
        plafonner(Niveau::Base);
        let base: Vec<_> = demandes.iter().map(|t| r.tuile(*t, [0.0; 3]).unwrap().empreinte()).collect();
        plafonner(reel);
        assert_eq!(rapide, base);
    }

    #[test]
    fn tuile_rectangulaire() {
        let r = plan_incline();
        let m = r.tuile(Tuile { i: 0, j: 0, mailles: 20, mailles_z: 10, saut: 1 }, [0.0; 3]).unwrap();
        m.valider().unwrap();
        assert_eq!(m.positions.len(), 21 * 11);
        assert_eq!(m.triangles(), 20 * 10 * 2);
        assert_eq!(m.positions[21 * 11 - 1], [200.0, 1000.0 + 100.0 + 25.0, 100.0]);
    }

    #[test]
    fn tuile_hors_grille_refusee() {
        let r = plan_incline();
        assert!(r.tuile(Tuile::carree(0, 0, 10, 1), [0.0; 3]).is_ok());
        assert!(r.tuile(Tuile::carree(0, 1, 10, 1), [0.0; 3]).is_err());
        assert!(r.tuile(Tuile::carree(0, 0, 0, 1), [0.0; 3]).is_err());
        assert!(r.tuile(Tuile::carree(u32::MAX, 0, 4, 200), [0.0; 3]).is_err());
    }

    #[test]
    fn synthetique_reproductible() {
        let a = Relief::synthetique(64, 64, 25.0, 11).unwrap();
        assert_eq!(a, Relief::synthetique(64, 64, 25.0, 11).unwrap());
        assert_ne!(a, Relief::synthetique(64, 64, 25.0, 12).unwrap());
        let (mini, maxi) = a.altitudes();
        assert!(maxi > mini);
    }

    #[test]
    fn bruit_jamais_de_panique() {
        // Octets abîmés donnés au lecteur du relief sans le contrôle d'empreinte du paquet : erreur ou relief
        // utilisable (une hauteur demandée ne tombe pas), jamais de panique.
        use crate::alea::Alea;
        let bon = Relief::synthetique(33, 17, 25.0, 7).unwrap().encoder();
        let mut alea = Alea::nouveau(2028);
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
            if let Ok(r) = Relief::decoder(&o) {
                let _ = r.hauteur(100.0, 50.0);
                let _ = r.hauteur(-1e12, 1e12);
                let _ = r.hauteurs(&[[0.0, 0.0], [f64::NAN, f64::INFINITY]]);
            }
        }
    }
}
