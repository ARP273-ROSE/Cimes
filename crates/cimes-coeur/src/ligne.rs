//! Lignes de remontées : données, tracé du câble, pose des véhicules.
//!
//! Une [`Ligne`] est une donnée (lue d'un paquet de station). Un [`Trace`] est ce qu'on en
//! calcule une fois : appuis, portées en chaînette, boucle du câble. [`Trace::poser`] place
//! ensuite tous les véhicules de la ligne en un appel par image.

use crate::binaire::{Ecrivain, Lecteur};
use crate::cable::{self, Portee};
use crate::erreur::{Erreur, Resultat};
use crate::geo::Origine;
use crate::maillage::Affine;
use crate::parallele;
use serde::{Deserialize, Serialize};

const MAGIE: [u8; 4] = *b"CIML";
const VERSION: u16 = 1;
/// Plus grand nombre de lignes dans une station.
pub const LIGNES_MAX: u32 = 2_000;
/// Plus grand nombre de pylônes sur une ligne.
pub const PYLONES_MAX: u32 = 500;
/// Plus grand nombre de points d'un profil en long.
pub const PROFIL_MAX: u32 = 20_000;
/// Plus grand nombre de véhicules sur une ligne.
pub const VEHICULES_MAX: usize = 2_000;
/// Hauteur du câble au-dessus du sol en gare (m). ESTIMÉ : valeur unique en attendant les gares.
pub const HAUTEUR_GARE: f64 = 4.0;
const TEXTE_MAX: usize = 200;

/// Famille d'appareil.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Famille {
    /// Télésiège débrayable.
    TelesiegeDebrayable,
    /// Télésiège à pinces fixes.
    TelesiegeFixe,
    /// Télécabine.
    Telecabine,
    /// Téléski.
    Teleski,
    /// Téléphérique à va-et-vient.
    Telepherique,
    /// Téléporté tricâble (3S).
    TroisS,
    /// Funitel.
    Funitel,
    /// Funiculaire.
    Funiculaire,
    /// Chemin de fer à crémaillère.
    Cremaillere,
    /// Tapis roulant.
    Tapis,
    /// Autre appareil.
    Autre,
}

impl Famille {
    const TOUTES: [Self; 11] = [
        Self::TelesiegeDebrayable,
        Self::TelesiegeFixe,
        Self::Telecabine,
        Self::Teleski,
        Self::Telepherique,
        Self::TroisS,
        Self::Funitel,
        Self::Funiculaire,
        Self::Cremaillere,
        Self::Tapis,
        Self::Autre,
    ];

    fn code(self) -> u8 {
        Self::TOUTES.iter().position(|f| *f == self).unwrap_or(10) as u8
    }

    fn depuis_code(c: u8) -> Resultat<Self> {
        Self::TOUTES.get(usize::from(c)).copied().ok_or_else(|| Erreur::valeur("famille", "code inconnu"))
    }

    /// Masse d'un véhicule à moitié chargé (kg). ESTIMÉ : sert seulement à la flèche du câble.
    pub fn masse_vehicule(self, places: u16) -> f64 {
        let p = f64::from(places.clamp(1, 200));
        match self {
            Self::Teleski => 25.0,
            Self::Telecabine | Self::TroisS | Self::Funitel | Self::Telepherique => 150.0 + 130.0 * p,
            _ => 80.0 + 100.0 * p,
        }
    }
}

/// Nature d'une batterie de galets.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Nature {
    /// Le câble repose sur les galets.
    Support,
    /// Les galets retiennent le câble par-dessus.
    Compression,
    /// Batterie mixte (support et compression).
    Mixte,
}

/// Une batterie de galets d'un pylône.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct Galets {
    /// Nombre de galets.
    pub nombre: u8,
    /// Nature.
    pub nature: Nature,
}

/// Un pylône.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Pylone {
    /// Distance horizontale depuis la gare aval (m).
    pub d: f32,
    /// Hauteur du câble au-dessus du sol (m).
    pub hauteur: f32,
    /// Vrai si la hauteur est une estimation et non un relevé ou un calcul.
    pub hauteur_estimee: bool,
    /// Galets du brin montant.
    pub montee: Vec<Galets>,
    /// Galets du brin descendant.
    pub descente: Vec<Galets>,
}

/// Une remontée, telle que décrite dans le paquet de station.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Ligne {
    /// Identifiant stable (`tsd6_marmottes_express`).
    pub cle: String,
    /// Nom officiel.
    pub nom: String,
    /// Type en clair (« télésiège débrayable 6 places »).
    pub type_long: String,
    /// Constructeur.
    pub constructeur: String,
    /// Commune ou station.
    pub station: String,
    /// Secteur.
    pub quartier: String,
    /// Famille d'appareil.
    pub famille: Famille,
    /// Année de l'appareil actuel (0 si inconnue).
    pub annee: u16,
    /// Vitesse en ligne (m/s).
    pub vitesse: f32,
    /// Places par véhicule.
    pub places: u16,
    /// Débit (personnes par heure).
    pub debit: f32,
    /// Écart entre véhicules (m).
    pub espacement: f32,
    /// Écart entre les deux brins (m).
    pub voie: f32,
    /// Diamètre du câble (mm).
    pub diametre_cable: f32,
    /// Vrai si l'on monte par le brin de droite (vu de l'aval).
    pub sens_droite: bool,
    /// Gare aval : (latitude, longitude).
    pub aval: [f64; 2],
    /// Gare amont : (latitude, longitude).
    pub amont: [f64; 2],
    /// Altitude du sol à la gare aval (m).
    pub altitude_aval: f32,
    /// Profil du sol sous la ligne : (distance, hauteur au-dessus de l'aval), en mètres.
    pub profil: Vec<[f32; 2]>,
    /// Pylônes, de l'aval vers l'amont.
    pub pylones: Vec<Pylone>,
}

fn dans(champ: &'static str, v: f32, mini: f32, maxi: f32) -> Resultat<()> {
    if v.is_finite() && (mini..=maxi).contains(&v) {
        Ok(())
    } else {
        Err(Erreur::valeur(champ, format!("{v} hors de {mini} à {maxi}")))
    }
}

impl Ligne {
    /// Vérifie toutes les bornes : une ligne valide peut être tracée sans surprise.
    pub fn valider(&self) -> Resultat<()> {
        let cle_ok = !self.cle.is_empty()
            && self.cle.len() <= 64
            && self.cle.bytes().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == b'_');
        if !cle_ok {
            return Err(Erreur::valeur("ligne.cle", "attendu : 1 à 64 caractères parmi a-z, 0-9 et _"));
        }
        for (champ, texte) in [
            ("ligne.nom", &self.nom),
            ("ligne.type_long", &self.type_long),
            ("ligne.constructeur", &self.constructeur),
            ("ligne.station", &self.station),
            ("ligne.quartier", &self.quartier),
        ] {
            if texte.len() > TEXTE_MAX || texte.chars().any(char::is_control) {
                return Err(Erreur::valeur(champ, "texte trop long ou caractère de contrôle"));
            }
        }
        dans("ligne.vitesse", self.vitesse, 0.1, 20.0)?;
        dans("ligne.debit", self.debit, 0.0, 20_000.0)?;
        dans("ligne.espacement", self.espacement, 1.0, 30_000.0)?;
        dans("ligne.voie", self.voie, 0.0, 30.0)?;
        dans("ligne.diametre_cable", self.diametre_cable, 5.0, 120.0)?;
        dans("ligne.altitude_aval", self.altitude_aval, -500.0, 9_000.0)?;
        if self.places == 0 || self.places > 500 {
            return Err(Erreur::valeur("ligne.places", "hors de 1 à 500"));
        }
        for (champ, p) in [("ligne.aval", self.aval), ("ligne.amont", self.amont)] {
            Origine { lat: p[0], lon: p[1] }
                .valider()
                .map_err(|_| Erreur::valeur(champ, "coordonnées refusées"))?;
        }
        if self.profil.len() < 2 || self.profil.len() > PROFIL_MAX as usize {
            return Err(Erreur::valeur("ligne.profil", "il faut 2 à 20 000 points"));
        }
        let mut precedent = -1.0f32;
        for p in &self.profil {
            dans("ligne.profil.d", p[0], 0.0, 30_000.0)?;
            dans("ligne.profil.h", p[1], -5_000.0, 5_000.0)?;
            if p[0] <= precedent {
                return Err(Erreur::valeur("ligne.profil", "distances non croissantes"));
            }
            precedent = p[0];
        }
        if self.pylones.len() > PYLONES_MAX as usize {
            return Err(Erreur::valeur("ligne.pylones", "trop de pylônes"));
        }
        let mut precedent = 0.0f32;
        for p in &self.pylones {
            dans("pylone.d", p.d, 0.0, 30_000.0)?;
            dans("pylone.hauteur", p.hauteur, 0.5, 200.0)?;
            if p.d <= precedent {
                return Err(Erreur::valeur("ligne.pylones", "distances non croissantes"));
            }
            if p.montee.len() > 8 || p.descente.len() > 8 {
                return Err(Erreur::valeur("pylone.galets", "plus de 8 batteries sur un brin"));
            }
            precedent = p.d;
        }
        Ok(())
    }

    /// Hauteur du sol au-dessus de la gare aval, à la distance `d`, d'après le profil.
    pub fn sol(&self, d: f64) -> f64 {
        let k = self.profil.partition_point(|p| f64::from(p[0]) <= d);
        match (k.checked_sub(1).and_then(|i| self.profil.get(i)), self.profil.get(k)) {
            (Some(a), Some(b)) => {
                let u = (d - f64::from(a[0])) / f64::from(b[0] - a[0]);
                f64::from(a[1]) + u * f64::from(b[1] - a[1])
            }
            (Some(a), None) | (None, Some(a)) => f64::from(a[1]),
            (None, None) => 0.0,
        }
    }
}

fn ecrire_galets(e: &mut Ecrivain, g: &[Galets]) {
    e.u8(g.len() as u8);
    for b in g {
        e.u8(b.nombre);
        e.u8(match b.nature {
            Nature::Support => 0,
            Nature::Compression => 1,
            Nature::Mixte => 2,
        });
    }
}

fn lire_galets(l: &mut Lecteur<'_>) -> Resultat<Vec<Galets>> {
    let n = l.u8()?;
    if n > 8 {
        return Err(Erreur::Limite { quoi: "batteries de galets", valeur: u64::from(n), max: 8 });
    }
    (0..n)
        .map(|_| {
            let nombre = l.u8()?;
            let nature = match l.u8()? {
                0 => Nature::Support,
                1 => Nature::Compression,
                2 => Nature::Mixte,
                _ => return Err(Erreur::valeur("galets.nature", "code inconnu")),
            };
            Ok(Galets { nombre, nature })
        })
        .collect()
}

/// Encode les lignes d'une station (lu par [`decoder`]). Chaque ligne est validée avant d'être écrite.
pub fn encoder(lignes: &[Ligne]) -> Resultat<Vec<u8>> {
    let mut e = Ecrivain::nouveau();
    e.entete(MAGIE, VERSION);
    if lignes.len() > LIGNES_MAX as usize {
        return Err(Erreur::Limite {
            quoi: "lignes",
            valeur: lignes.len() as u64,
            max: u64::from(LIGNES_MAX),
        });
    }
    e.compte("lignes", lignes.len())?;
    for l in lignes {
        l.valider()?;
        for (champ, t) in [
            ("cle", &l.cle),
            ("nom", &l.nom),
            ("type_long", &l.type_long),
            ("constructeur", &l.constructeur),
            ("station", &l.station),
            ("quartier", &l.quartier),
        ] {
            e.chaine(champ, t)?;
        }
        e.u8(l.famille.code());
        e.u16(l.annee);
        e.f32(l.vitesse);
        e.u16(l.places);
        e.f32(l.debit);
        e.f32(l.espacement);
        e.f32(l.voie);
        e.f32(l.diametre_cable);
        e.u8(u8::from(l.sens_droite));
        for v in l.aval.iter().chain(&l.amont) {
            e.f64(*v);
        }
        e.f32(l.altitude_aval);
        e.compte("profil", l.profil.len())?;
        for p in &l.profil {
            e.f32(p[0]);
            e.f32(p[1]);
        }
        e.compte("pylones", l.pylones.len())?;
        for p in &l.pylones {
            e.f32(p.d);
            e.f32(p.hauteur);
            e.u8(u8::from(p.hauteur_estimee));
            ecrire_galets(&mut e, &p.montee);
            ecrire_galets(&mut e, &p.descente);
        }
    }
    Ok(e.finir())
}

/// Lit les lignes d'une station. Tout est borné et validé : ce qui sort peut être tracé.
pub fn decoder(octets: &[u8]) -> Resultat<Vec<Ligne>> {
    let mut l = Lecteur::nouveau(octets);
    l.entete(MAGIE, VERSION)?;
    let n = l.compte("lignes", LIGNES_MAX)?;
    let mut lignes = Vec::with_capacity(n.min(256));
    for _ in 0..n {
        let texte = |l: &mut Lecteur<'_>, champ| l.chaine(champ, TEXTE_MAX).map(str::to_owned);
        let cle = texte(&mut l, "cle")?;
        let nom = texte(&mut l, "nom")?;
        let type_long = texte(&mut l, "type_long")?;
        let constructeur = texte(&mut l, "constructeur")?;
        let station = texte(&mut l, "station")?;
        let quartier = texte(&mut l, "quartier")?;
        let famille = Famille::depuis_code(l.u8()?)?;
        let annee = l.u16()?;
        let vitesse = l.f32("vitesse")?;
        let places = l.u16()?;
        let debit = l.f32("debit")?;
        let espacement = l.f32("espacement")?;
        let voie = l.f32("voie")?;
        let diametre_cable = l.f32("diametre_cable")?;
        let sens_droite = l.u8()? != 0;
        let aval = [l.f64("aval")?, l.f64("aval")?];
        let amont = [l.f64("amont")?, l.f64("amont")?];
        let altitude_aval = l.f32("altitude_aval")?;
        let n_profil = l.compte("profil", PROFIL_MAX)?;
        if l.reste() < n_profil * 8 {
            return Err(Erreur::Tronque { attendu: n_profil * 8, reste: l.reste() });
        }
        let mut profil = Vec::with_capacity(n_profil);
        for _ in 0..n_profil {
            profil.push([l.f32("profil")?, l.f32("profil")?]);
        }
        let n_pylones = l.compte("pylones", PYLONES_MAX)?;
        let mut pylones = Vec::with_capacity(n_pylones);
        for _ in 0..n_pylones {
            let d = l.f32("pylone.d")?;
            let hauteur = l.f32("pylone.hauteur")?;
            let hauteur_estimee = l.u8()? != 0;
            let montee = lire_galets(&mut l)?;
            let descente = lire_galets(&mut l)?;
            pylones.push(Pylone { d, hauteur, hauteur_estimee, montee, descente });
        }
        let ligne = Ligne {
            cle,
            nom,
            type_long,
            constructeur,
            station,
            quartier,
            famille,
            annee,
            vitesse,
            places,
            debit,
            espacement,
            voie,
            diametre_cable,
            sens_droite,
            aval,
            amont,
            altitude_aval,
            profil,
            pylones,
        };
        ligne.valider()?;
        lignes.push(ligne);
    }
    l.fin()?;
    Ok(lignes)
}

/// Brin du câble.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Brin {
    /// De l'aval vers l'amont.
    Montee,
    /// De l'amont vers l'aval.
    Descente,
}

/// Pylône placé dans le repère de la station.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct PylonePose {
    /// Pied du pylône, sur l'axe de la ligne.
    pub pied: [f64; 3],
    /// Hauteur du câble au-dessus du pied (m).
    pub hauteur: f64,
    /// Déviation du câble (degrés) : positive si le câble appuie, négative s'il soulève.
    pub deviation: f64,
}

/// Géométrie calculée d'une ligne.
#[derive(Debug, Clone)]
pub struct Trace {
    depart: [f64; 3],
    dir: [f64; 2],
    cote: [f64; 2],
    demi_voie: f64,
    appuis_d: Vec<f64>,
    appuis_y: Vec<f64>,
    sol: Vec<f64>,
    portees: Vec<Portee>,
    cumul: Vec<f64>,
    contour: f64,
    vitesse: f64,
    vehicules: usize,
}

impl Trace {
    /// Trace la ligne dans le repère de la station.
    pub fn construire(ligne: &Ligne, origine: &Origine) -> Resultat<Self> {
        ligne.valider()?;
        let aval = origine.vers_local(ligne.aval[0], ligne.aval[1]);
        let amont = origine.vers_local(ligne.amont[0], ligne.amont[1]);
        let (dx, dz) = (amont[0] - aval[0], amont[1] - aval[1]);
        let longueur = libm::sqrt(dx * dx + dz * dz);
        if !(10.0..=30_000.0).contains(&longueur) {
            return Err(Erreur::valeur("ligne", "gares à moins de 10 m ou à plus de 30 km"));
        }
        if aval.iter().chain(&amont).any(|v| v.abs() > 1.0e6) {
            return Err(Erreur::valeur("ligne", "gare à plus de 1 000 km de l'origine de la station"));
        }
        let dir = [dx / longueur, dz / longueur];
        let droite = [-dir[1], dir[0]];
        let signe = if ligne.sens_droite { 1.0 } else { -1.0 };
        let altitude = f64::from(ligne.altitude_aval);

        let mut appuis_d = vec![0.0];
        let mut sol = vec![altitude + ligne.sol(0.0)];
        let mut appuis_y = vec![sol[0] + HAUTEUR_GARE];
        for p in &ligne.pylones {
            let d = f64::from(p.d);
            // un pylône collé à une gare ou au précédent ne porte pas de portée à lui seul
            if d - appuis_d.last().copied().unwrap_or(0.0) < 1.0 || longueur - d < 1.0 {
                continue;
            }
            let s = altitude + ligne.sol(d);
            appuis_d.push(d);
            sol.push(s);
            appuis_y.push(s + f64::from(p.hauteur));
        }
        appuis_d.push(longueur);
        sol.push(altitude + ligne.sol(longueur));
        appuis_y.push(sol[sol.len() - 1] + HAUTEUR_GARE);

        let diametre = f64::from(ligne.diametre_cable);
        let lineique = cable::masse_lineique(diametre)
            + ligne.famille.masse_vehicule(ligne.places) / f64::from(ligne.espacement);
        let a = cable::tension_usuelle(diametre) / (lineique * cable::G);
        let mut portees = Vec::with_capacity(appuis_d.len() - 1);
        let mut cumul = vec![0.0];
        for k in 0..appuis_d.len() - 1 {
            let p = Portee::nouvelle(appuis_d[k + 1] - appuis_d[k], appuis_y[k + 1] - appuis_y[k], a)?;
            cumul.push(cumul[k] + p.longueur());
            portees.push(p);
        }
        let demi_voie = f64::from(ligne.voie) / 2.0;
        let contour = std::f64::consts::PI * demi_voie;
        let boucle = 2.0 * cumul[cumul.len() - 1] + 2.0 * contour;
        let vehicules = ((boucle / f64::from(ligne.espacement)) as usize).clamp(1, VEHICULES_MAX);
        Ok(Self {
            depart: [aval[0], altitude, aval[1]],
            dir,
            cote: [droite[0] * signe, droite[1] * signe],
            demi_voie,
            appuis_d,
            appuis_y,
            sol,
            portees,
            cumul,
            contour,
            vitesse: f64::from(ligne.vitesse),
            vehicules,
        })
    }

    /// Longueur de câble d'un brin, de gare à gare (m).
    pub fn longueur_brin(&self) -> f64 {
        self.cumul[self.cumul.len() - 1]
    }

    /// Longueur de la boucle complète (m).
    pub fn boucle(&self) -> f64 {
        2.0 * self.longueur_brin() + 2.0 * self.contour
    }

    /// Nombre de véhicules sur la ligne.
    pub fn vehicules(&self) -> usize {
        self.vehicules
    }

    /// Nombre de portées.
    pub fn portees(&self) -> usize {
        self.portees.len()
    }

    /// Plus grande flèche de la ligne (m).
    pub fn fleche_max(&self) -> f64 {
        self.portees.iter().map(Portee::fleche).fold(0.0, f64::max)
    }

    fn point(&self, d: f64, y: f64, lateral: f64) -> [f64; 3] {
        [
            self.depart[0] + self.dir[0] * d + self.cote[0] * lateral,
            y,
            self.depart[2] + self.dir[1] * d + self.cote[1] * lateral,
        ]
    }

    /// (distance horizontale, altitude) du câble après `s` mètres de câble depuis l'aval.
    fn sur_brin(&self, s: f64) -> (f64, f64) {
        let dernier = self.portees.len() - 1;
        let k = self.cumul.partition_point(|c| *c <= s).saturating_sub(1).min(dernier);
        let p = &self.portees[k];
        let x = p.x_a_longueur(s - self.cumul[k]).clamp(0.0, p.l());
        (self.appuis_d[k] + x, self.appuis_y[k] + p.y(x))
    }

    /// Position et direction d'avance (unitaire, horizontale) à l'abscisse `s` de la boucle.
    fn sur_boucle(&self, s: f64) -> ([f64; 3], [f64; 2]) {
        let brin = self.longueur_brin();
        let n = self.appuis_y.len() - 1;
        let longueur_h = self.appuis_d[n];
        if s < brin {
            let (d, y) = self.sur_brin(s);
            return (self.point(d, y, self.demi_voie), self.dir);
        }
        let s = s - brin;
        if s < self.contour {
            let phi = if self.contour > 0.0 { s / self.contour * std::f64::consts::PI } else { 0.0 };
            let (c, si) = (libm::cos(phi), libm::sin(phi));
            let p = self.point(longueur_h + self.demi_voie * si, self.appuis_y[n], self.demi_voie * c);
            return (p, [c * self.dir[0] - si * self.cote[0], c * self.dir[1] - si * self.cote[1]]);
        }
        let s = s - self.contour;
        if s < brin {
            let (d, y) = self.sur_brin(brin - s);
            return (self.point(d, y, -self.demi_voie), [-self.dir[0], -self.dir[1]]);
        }
        let s = (s - brin).min(self.contour);
        let phi = if self.contour > 0.0 { s / self.contour * std::f64::consts::PI } else { 0.0 };
        let (c, si) = (libm::cos(phi), libm::sin(phi));
        let p = self.point(-self.demi_voie * si, self.appuis_y[0], -self.demi_voie * c);
        (p, [si * self.cote[0] - c * self.dir[0], si * self.cote[1] - c * self.dir[1]])
    }

    /// Pose tous les véhicules à l'instant `t` (s), par rapport à `centre`.
    ///
    /// `sortie` reçoit 12 nombres par véhicule (voir [`Affine`]) ; l'axe −z du véhicule regarde
    /// dans le sens de la marche. Seuls les véhicules qui tiennent dans `sortie` sont écrits.
    pub fn poser(&self, t: f64, centre: [f64; 3], sortie: &mut [f32]) {
        let boucle = self.boucle();
        let ecart = boucle / self.vehicules as f64;
        let avance = (self.vitesse * t).rem_euclid(boucle);
        for (i, m) in sortie.as_chunks_mut::<12>().0.iter_mut().take(self.vehicules).enumerate() {
            let s = (avance + i as f64 * ecart).rem_euclid(boucle);
            let (p, cap) = self.sur_boucle(s);
            let pose = Affine::lacet(
                -cap[1] as f32,
                -cap[0] as f32,
                [(p[0] - centre[0]) as f32, (p[1] - centre[1]) as f32, (p[2] - centre[2]) as f32],
            );
            *m = pose.0;
        }
    }

    /// Points du câble d'un brin, un tous les `pas` mètres au plus, appuis compris.
    pub fn cable(&self, brin: Brin, pas: f64, centre: [f64; 3]) -> Vec<[f32; 3]> {
        let pas = pas.clamp(0.5, 500.0);
        let lateral = if brin == Brin::Montee { self.demi_voie } else { -self.demi_voie };
        let mut points = Vec::new();
        for (k, p) in self.portees.iter().enumerate() {
            let n = (libm::ceil(p.l() / pas) as usize).clamp(1, 4096);
            for i in 0..n {
                let x = p.l() * i as f64 / n as f64;
                let q = self.point(self.appuis_d[k] + x, self.appuis_y[k] + p.y(x), lateral);
                points.push([
                    (q[0] - centre[0]) as f32,
                    (q[1] - centre[1]) as f32,
                    (q[2] - centre[2]) as f32,
                ]);
            }
        }
        let n = self.appuis_d.len() - 1;
        let q = self.point(self.appuis_d[n], self.appuis_y[n], lateral);
        points.push([(q[0] - centre[0]) as f32, (q[1] - centre[1]) as f32, (q[2] - centre[2]) as f32]);
        points
    }

    /// Pylônes placés, avec la déviation du câble à chacun.
    pub fn pylones(&self) -> Vec<PylonePose> {
        (1..self.appuis_d.len() - 1)
            .map(|k| {
                let (avant, apres) = (&self.portees[k - 1], &self.portees[k]);
                PylonePose {
                    pied: self.point(self.appuis_d[k], self.sol[k], 0.0),
                    hauteur: self.appuis_y[k] - self.sol[k],
                    deviation: cable::deviation(avant.pente(avant.l()), apres.pente(0.0)).to_degrees(),
                }
            })
            .collect()
    }

    /// Positions des gares : (aval, amont), au sol.
    pub fn gares(&self) -> [[f64; 3]; 2] {
        let n = self.appuis_d.len() - 1;
        [self.point(0.0, self.sol[0], 0.0), self.point(self.appuis_d[n], self.sol[n], 0.0)]
    }
}

/// Trace toutes les lignes, sur tous les fils. Une ligne refusée n'empêche pas les autres :
/// son erreur est rendue à sa place.
pub fn tracer(lignes: &[Ligne], origine: &Origine) -> Vec<Resultat<Trace>> {
    parallele::carte(lignes, |l| Trace::construire(l, origine))
}

/// Pose les véhicules de toutes les lignes en un appel : `sortie` est la suite des tampons de
/// chaque ligne (12 nombres par véhicule, dans l'ordre des tracés). Rend le nombre de véhicules posés.
pub fn poser_tout(traces: &[Trace], t: f64, centre: [f64; 3], sortie: &mut [f32]) -> usize {
    let longueurs: Vec<usize> = traces.iter().map(|tr| tr.vehicules() * 12).collect();
    let total: usize = longueurs.iter().sum();
    parallele::par_morceaux(sortie, &longueurs, |i, m| traces[i].poser(t, centre, m));
    total.min(sortie.len()) / 12
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;

    pub(crate) fn ligne_essai() -> Ligne {
        Ligne {
            cle: "tsd6_essai".into(),
            nom: "TSD6 Essai".into(),
            type_long: "télésiège débrayable 6 places".into(),
            constructeur: "essai".into(),
            station: "Démo".into(),
            quartier: String::new(),
            famille: Famille::TelesiegeDebrayable,
            annee: 2020,
            vitesse: 5.0,
            places: 6,
            debit: 3000.0,
            espacement: 36.0,
            voie: 6.0,
            diametre_cable: 46.0,
            sens_droite: true,
            aval: [45.0, 6.0],
            amont: [45.009, 6.0],
            altitude_aval: 1800.0,
            profil: vec![[0.0, 0.0], [300.0, 90.0], [700.0, 180.0], [1001.9, 300.0]],
            pylones: [150.0f32, 300.0, 480.0, 700.0, 880.0]
                .iter()
                .map(|d| Pylone {
                    d: *d,
                    hauteur: 12.0,
                    hauteur_estimee: true,
                    montee: vec![Galets { nombre: 8, nature: Nature::Support }],
                    descente: vec![Galets { nombre: 8, nature: Nature::Support }],
                })
                .collect(),
        }
    }

    fn origine() -> Origine {
        Origine { lat: 45.0, lon: 6.0 }
    }

    #[test]
    fn aller_retour_binaire() {
        let lignes =
            vec![ligne_essai(), Ligne { cle: "tk_autre".into(), famille: Famille::Teleski, ..ligne_essai() }];
        let o = encoder(&lignes).unwrap();
        assert_eq!(decoder(&o).unwrap(), lignes);
        assert_eq!(decoder(&o[..o.len() - 3]).unwrap_err().code(), "tronque");
    }

    #[test]
    fn validation() {
        assert!(ligne_essai().valider().is_ok());
        for abime in [
            Ligne { cle: "Pas Valide".into(), ..ligne_essai() },
            Ligne { vitesse: f32::NAN, ..ligne_essai() },
            Ligne { espacement: 0.0, ..ligne_essai() },
            Ligne { places: 0, ..ligne_essai() },
            Ligne { aval: [95.0, 0.0], ..ligne_essai() },
            Ligne { profil: vec![[0.0, 0.0]], ..ligne_essai() },
            Ligne { profil: vec![[0.0, 0.0], [0.0, 1.0]], ..ligne_essai() },
            Ligne { nom: "a\u{7}b".into(), ..ligne_essai() },
        ] {
            assert!(abime.valider().is_err(), "{abime:?}");
            assert!(encoder(&[abime]).is_err());
        }
    }

    #[test]
    fn trace_coherent() {
        let t = Trace::construire(&ligne_essai(), &origine()).unwrap();
        assert_eq!(t.portees(), 6);
        assert!(t.longueur_brin() > 1045.0 && t.longueur_brin() < 1060.0, "{}", t.longueur_brin());
        assert!(t.fleche_max() > 0.3 && t.fleche_max() < 6.0, "{}", t.fleche_max());
        assert_eq!(t.vehicules(), (t.boucle() / 36.0) as usize);
        let p = t.pylones();
        assert_eq!(p.len(), 5);
        assert!((p[0].hauteur - 12.0).abs() < 1e-9);
        assert!(p.iter().all(|q| q.deviation.abs() < 25.0));
        // la gare amont est au nord (z négatif), 300 m plus haut
        let [aval, amont] = t.gares();
        assert!((aval[1] - 1800.0).abs() < 1e-6 && (amont[1] - 2100.0).abs() < 0.05);
        assert!(amont[2] < -1000.0);
    }

    #[test]
    fn boucle_continue_et_cap_tangent() {
        let t = Trace::construire(&ligne_essai(), &origine()).unwrap();
        let boucle = t.boucle();
        let pas = 0.25;
        let mut s = 0.0;
        let (mut precedent, _) = t.sur_boucle(0.0);
        while s < boucle {
            s += pas;
            let (p, cap) = t.sur_boucle(s.rem_euclid(boucle));
            let d = [p[0] - precedent[0], p[1] - precedent[1], p[2] - precedent[2]];
            let saut = (d[0] * d[0] + d[1] * d[1] + d[2] * d[2]).sqrt();
            assert!(saut < pas * 1.05 + 1e-6, "saut de {saut} m à s = {s}");
            // le cap suit le déplacement horizontal
            let h = (d[0] * d[0] + d[2] * d[2]).sqrt();
            if h > pas * 0.5 {
                assert!((d[0] * cap[0] + d[2] * cap[1]) / h > 0.9, "cap à s = {s}");
            }
            assert!((cap[0] * cap[0] + cap[1] * cap[1] - 1.0).abs() < 1e-9);
            precedent = p;
        }
    }

    #[test]
    fn montee_a_droite_ou_a_gauche() {
        // la ligne part vers le nord : la droite est à l'est (x positif)
        let t = Trace::construire(&ligne_essai(), &origine()).unwrap();
        assert!(t.sur_boucle(100.0).0[0] > 2.9);
        let g = Trace::construire(&Ligne { sens_droite: false, ..ligne_essai() }, &origine()).unwrap();
        assert!(g.sur_boucle(100.0).0[0] < -2.9);
    }

    #[test]
    fn pose_des_vehicules() {
        let t = Trace::construire(&ligne_essai(), &origine()).unwrap();
        let mut a = vec![0f32; t.vehicules() * 12];
        t.poser(0.0, [0.0, 1800.0, 0.0], &mut a);
        // premier véhicule : gare aval, brin de droite, regarde vers le nord (−z)
        assert!(
            (a[3] - 3.0).abs() < 1e-3 && (a[7] - 4.0).abs() < 1e-3 && a[11].abs() < 1e-3,
            "{:?}",
            &a[..12]
        );
        assert!((a[0] - 1.0).abs() < 1e-6 && (a[10] - 1.0).abs() < 1e-6);
        // après un tour complet, tout le monde est revenu à sa place
        let mut b = vec![0f32; a.len()];
        t.poser(t.boucle() / 5.0, [0.0, 1800.0, 0.0], &mut b);
        assert!(a.iter().zip(&b).all(|(x, y)| (x - y).abs() < 2e-3));
        // tampon trop court : rien n'est écrit au-delà
        let mut court = vec![7f32; 30];
        t.poser(0.0, [0.0; 3], &mut court);
        assert_eq!(&court[24..], &[7.0; 6]);
    }

    #[test]
    fn tout_poser_egal_un_par_un() {
        let o = origine();
        let lignes: Vec<Ligne> = (0..20)
            .map(|i| Ligne {
                cle: format!("l{i}"),
                vitesse: 2.0 + i as f32 * 0.2,
                sens_droite: i % 2 == 0,
                ..ligne_essai()
            })
            .collect();
        let traces: Vec<Trace> = tracer(&lignes, &o).into_iter().map(Result::unwrap).collect();
        let total: usize = traces.iter().map(Trace::vehicules).sum();
        let mut ensemble = vec![0f32; total * 12];
        assert_eq!(poser_tout(&traces, 123.4, [10.0, 1900.0, -500.0], &mut ensemble), total);
        let mut un_par_un = Vec::new();
        for t in &traces {
            let mut m = vec![0f32; t.vehicules() * 12];
            t.poser(123.4, [10.0, 1900.0, -500.0], &mut m);
            un_par_un.extend(m);
        }
        assert_eq!(ensemble, un_par_un);
    }

    #[test]
    fn cable_passe_par_les_tetes() {
        let t = Trace::construire(&ligne_essai(), &origine()).unwrap();
        let c = t.cable(Brin::Montee, 10.0, [0.0; 3]);
        assert!(c.len() > 100);
        let fin = c[c.len() - 1];
        assert!((f64::from(fin[1]) - 2104.0).abs() < 0.05);
        assert!(c.windows(2).all(|w| w[1][2] < w[0][2]), "le câble avance vers le nord");
    }

    #[test]
    fn trace_refuse() {
        let o = origine();
        assert!(Trace::construire(&Ligne { amont: [45.0, 6.0], ..ligne_essai() }, &o).is_err());
        assert!(Trace::construire(&Ligne { amont: [46.0, 6.0], ..ligne_essai() }, &o).is_err());
    }

    #[test]
    fn bruit_jamais_de_panique() {
        // Le lecteur des lignes reçoit ici des octets abîmés SANS le contrôle d'empreinte du paquet (qui les
        // arrête d'ordinaire avant lui) : il doit rendre une erreur ou des lignes valides, jamais tomber.
        use crate::alea::Alea;
        let bon = encoder(&[ligne_essai(), ligne_essai()]).unwrap();
        let mut alea = Alea::nouveau(2027);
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
            if let Ok(lignes) = decoder(&o) {
                // ce qui passe le lecteur se réécrit sans erreur
                let _ = encoder(&lignes);
            }
        }
    }
}
