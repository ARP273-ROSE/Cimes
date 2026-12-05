//! Liaison entre le cœur de Cimes et Godot.
//!
//! Cette bibliothèque ne calcule rien : elle traduit. Tout ce qui vient du moteur (chemins,
//! indices, tailles) est vérifié par le cœur avant usage ; tout ce qui y retourne est une copie
//! dans un type du moteur. Aucun `unsafe` n'est écrit ici en dehors de la déclaration du point
//! d'entrée, imposée par l'interface des extensions.
// Les fonctions exposées au moteur reçoivent leurs arguments par valeur : c'est l'interface.
#![allow(clippy::needless_pass_by_value)]

use cimes_coeur::Erreur;
use cimes_coeur::entrainement::{Brin as BrinElastique, Ecart};
use cimes_coeur::hote::Hote;
use cimes_coeur::ligne::{self, Brin, Famille};
use cimes_coeur::maillage::{self, Affine, Maillage};
use cimes_coeur::pack::Bordereau;
use cimes_coeur::paquet::{ClePublique, Paquet, Politique};
use cimes_coeur::relief::Tuile;
use cimes_coeur::station::Station;
use godot::classes::FileAccess;
use godot::prelude::*;

/// Point d'entrée de l'extension : seul endroit de la liaison où `unsafe` apparaît.
#[allow(unsafe_code)]
mod entree {
    use godot::prelude::*;

    struct Extension;

    // SAFETY : déclaration exigée telle quelle par godot-rust ; aucune fonction redéfinie,
    // donc aucun invariant supplémentaire à tenir de notre côté.
    #[gdextension]
    unsafe impl ExtensionLibrary for Extension {}
}

fn vecteurs(points: &[[f32; 3]]) -> PackedVector3Array {
    points.iter().map(|p| Vector3::new(p[0], p[1], p[2])).collect()
}

fn vers_godot(m: &Maillage) -> VarArray {
    let indices: PackedInt32Array = m.indices.iter().map(|i| *i as i32).collect();
    varray![&vecteurs(&m.positions).to_variant(), &vecteurs(&m.normales).to_variant(), &indices.to_variant()]
}

fn famille(f: Famille) -> &'static str {
    match f {
        Famille::TelesiegeDebrayable => "telesiege_debrayable",
        Famille::TelesiegeFixe => "telesiege_fixe",
        Famille::Telecabine => "telecabine",
        Famille::Teleski => "teleski",
        Famille::Telepherique => "telepherique",
        Famille::TroisS => "trois_s",
        Famille::Funitel => "funitel",
        Famille::Funiculaire => "funiculaire",
        Famille::Cremaillere => "cremaillere",
        Famille::Tapis => "tapis",
        Famille::Autre => "autre",
    }
}

/// Décode une clé publique en hexadécimal (64 caractères).
fn cle_hexa(texte: &str) -> Option<ClePublique> {
    let t = texte.trim().as_bytes();
    if t.len() != 64 {
        return None;
    }
    let mut cle = [0u8; 32];
    for (o, paire) in cle.iter_mut().zip(t.chunks(2)) {
        *o = u8::from_str_radix(std::str::from_utf8(paire).ok()?, 16).ok()?;
    }
    Some(cle)
}

/// Station chargée depuis un paquet, vue par les scripts du moteur.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
struct CimesStation {
    station: Option<Station>,
    centre: [f64; 3],
    erreur: String,
    signe: bool,
    tampon: Vec<f32>,
    base: Base<RefCounted>,
}

#[godot_api]
impl CimesStation {
    /// Ouvre un paquet de station. `cles` : clés publiques admises, en hexadécimal.
    /// `developpement` accepte un paquet non signé. Rend "" si tout va bien, sinon un code
    /// d'erreur stable (`signature`, `non_signe`, `empreinte`, `format`…) à traduire.
    #[func]
    fn ouvrir(&mut self, chemin: GString, cles: PackedStringArray, developpement: bool) -> GString {
        self.station = None;
        match self.charger(&chemin, &cles, developpement) {
            Ok(()) => {
                self.erreur.clear();
                GString::new()
            }
            Err(e) => {
                self.erreur = e.to_string();
                GString::from(e.code())
            }
        }
    }

    fn charger(
        &mut self,
        chemin: &GString,
        cles: &PackedStringArray,
        developpement: bool,
    ) -> Result<(), Erreur> {
        let mut admises = Vec::new();
        for c in cles.as_slice() {
            admises.push(
                cle_hexa(&c.to_string()).ok_or_else(|| Erreur::valeur("cle", "clé publique illisible"))?,
            );
        }
        let politique =
            if developpement { Politique::Developpement(admises) } else { Politique::Signe(admises) };
        let octets = FileAccess::get_file_as_bytes(chemin).to_vec();
        if octets.is_empty() {
            return Err(Erreur::Es(std::io::Error::new(
                std::io::ErrorKind::NotFound,
                "paquet introuvable ou vide",
            )));
        }
        let paquet = Paquet::ouvrir(octets, &politique)?;
        let station = Station::charger(&paquet)?;
        self.signe = paquet.signe();
        self.tampon = vec![0.0; station.vehicules() * 12];
        self.station = Some(station);
        Ok(())
    }

    /// Contenu de l'entrée `moteur/<nom>` du paquet (données propres au lieu, que le script
    /// appelant valide contre son schéma) ; vide si la station ne la porte pas.
    #[func]
    fn donnees_moteur(&self, nom: GString) -> PackedByteArray {
        let nom = nom.to_string();
        self.station
            .as_ref()
            .and_then(|s| s.donnees_moteur(&nom))
            .map_or_else(PackedByteArray::new, PackedByteArray::from)
    }

    /// Vérifie le pack de gros fichiers du dossier `dossier` contre son bordereau signé
    /// `bordereau` : même politique de signature que la station, bordereau au nom de cette
    /// station, chaque fichier présent avec sa taille et son empreinte. Rend "" si tout va
    /// bien, sinon un code d'erreur (`signature`, `empreinte`, `es`, `valeur`…).
    #[func]
    fn verifier_pack(
        &self,
        bordereau: GString,
        dossier: GString,
        cles: PackedStringArray,
        developpement: bool,
    ) -> GString {
        let Some(station) = self.station.as_ref() else { return GString::from("valeur") };
        let verdict = (|| -> Result<(), Erreur> {
            let mut admises = Vec::new();
            for c in cles.as_slice() {
                admises.push(
                    cle_hexa(&c.to_string())
                        .ok_or_else(|| Erreur::valeur("cle", "clé publique illisible"))?,
                );
            }
            let politique =
                if developpement { Politique::Developpement(admises) } else { Politique::Signe(admises) };
            let octets = FileAccess::get_file_as_bytes(&bordereau).to_vec();
            if octets.is_empty() {
                return Err(Erreur::Es(std::io::Error::new(
                    std::io::ErrorKind::NotFound,
                    "bordereau introuvable ou vide",
                )));
            }
            let paquet = Paquet::ouvrir(octets, &politique)?;
            if paquet.descripteur().id != station.descripteur.id {
                return Err(Erreur::valeur("pack", "bordereau d'une autre station"));
            }
            Bordereau::lire(&paquet)?.verifier(std::path::Path::new(&dossier.to_string()))
        })();
        verdict.map_or_else(|e| GString::from(e.code()), |()| GString::new())
    }

    /// Noms des entrées `moteur/` du paquet (sans le préfixe).
    #[func]
    fn noms_moteur(&self) -> PackedStringArray {
        self.station.as_ref().map_or_else(PackedStringArray::new, |s| {
            s.moteur.iter().map(|(n, _)| GString::from(n.as_str())).collect()
        })
    }

    /// Message détaillé (en français) de la dernière erreur, pour le journal.
    #[func]
    fn derniere_erreur(&self) -> GString {
        GString::from(self.erreur.as_str())
    }

    /// Vrai si le paquet ouvert est signé.
    #[func]
    fn est_signe(&self) -> bool {
        self.signe
    }

    /// Point du repère de la station pris pour origine de tout ce qui est rendu au moteur
    /// (le moteur calcule en simple précision : on lui donne des coordonnées proches de zéro).
    #[func]
    fn definir_centre(&mut self, x: f64, y: f64, z: f64) {
        if x.is_finite() && y.is_finite() && z.is_finite() {
            self.centre = [x, y, z];
        }
    }

    /// Descripteur de la station.
    #[func]
    fn descripteur(&self) -> VarDictionary {
        let Some(s) = &self.station else { return VarDictionary::new() };
        let d = &s.descripteur;
        let credits: VarArray = d
            .credits
            .iter()
            .map(|c| vdict! { "source" => c.source.as_str(), "licence" => c.licence.as_str() }.to_variant())
            .collect();
        vdict! {
            "id" => d.id.as_str(),
            "nom_fr" => d.nom.fr.as_str(),
            "nom_en" => d.nom.en.as_str(),
            "pays" => d.pays.as_str(),
            "version" => d.version.as_str(),
            "fuseau" => d.fuseau.as_str(),
            "latitude" => d.origine.lat,
            "longitude" => d.origine.lon,
            "ouverture" => i64::from(d.ouverture),
            "fermeture" => i64::from(d.fermeture),
            "credits" => &credits,
        }
    }

    /// Emprise du relief : [x mini, z mini, x maxi, z maxi, altitude mini, altitude maxi, pas,
    /// nœuds en x, nœuds en z] ; vide s'il n'y a pas de relief.
    #[func]
    fn relief(&self) -> PackedFloat64Array {
        let Some(r) = self.station.as_ref().and_then(|s| s.relief.as_ref()) else {
            return PackedFloat64Array::new();
        };
        let e = r.emprise();
        let (mini, maxi) = r.altitudes();
        let (nx, nz) = r.dimensions();
        PackedFloat64Array::from(&[
            e[0],
            e[1],
            e[2],
            e[3],
            f64::from(mini),
            f64::from(maxi),
            f64::from(r.pas()),
            f64::from(nx),
            f64::from(nz),
        ])
    }

    /// Hauteur du sol (altitude réelle) en un point du repère de la station.
    #[func]
    fn hauteur(&self, x: f64, z: f64) -> f64 {
        self.station.as_ref().and_then(|s| s.relief.as_ref()).map_or(0.0, |r| f64::from(r.hauteur(x, z)))
    }

    /// Maillages de tuiles de relief, calculés sur tous les fils. `demandes` : cinq entiers par
    /// tuile (premier nœud en x, en z, mailles en x, mailles en z, saut). Rend un tableau par tuile :
    /// [positions, normales, indices], ou un tableau vide si une demande est refusée.
    #[func]
    fn tuiles(&self, demandes: PackedInt32Array) -> VarArray {
        let Some(r) = self.station.as_ref().and_then(|s| s.relief.as_ref()) else { return VarArray::new() };
        let mut liste = Vec::with_capacity(demandes.len() / 5);
        for d in demandes.as_slice().as_chunks::<5>().0 {
            let [Ok(i), Ok(j), Ok(mailles), Ok(mailles_z), Ok(saut)] = d.map(u32::try_from) else {
                return VarArray::new();
            };
            liste.push(Tuile { i, j, mailles, mailles_z, saut });
        }
        match r.tuiles(&liste, self.centre) {
            Ok(maillages) => maillages.iter().map(|m| vers_godot(m).to_variant()).collect(),
            Err(_) => VarArray::new(),
        }
    }

    /// Nombre de lignes tracées.
    #[func]
    fn nombre_lignes(&self) -> i64 {
        self.station.as_ref().map_or(0, |s| s.lignes.len() as i64)
    }

    /// Fiche d'une ligne ; dictionnaire vide si le rang n'existe pas.
    #[func]
    fn ligne(&self, rang: i64) -> VarDictionary {
        let Some(s) = &self.station else { return VarDictionary::new() };
        let Some((l, t)) =
            usize::try_from(rang).ok().and_then(|i| Some((s.lignes.get(i)?, s.traces.get(i)?)))
        else {
            return VarDictionary::new();
        };
        let [aval, amont] = t.gares();
        let c = self.centre;
        let local =
            |p: [f64; 3]| Vector3::new((p[0] - c[0]) as f32, (p[1] - c[1]) as f32, (p[2] - c[2]) as f32);
        vdict! {
            "cle" => l.cle.as_str(),
            "nom" => l.nom.as_str(),
            "type" => l.type_long.as_str(),
            "famille" => famille(l.famille),
            "constructeur" => l.constructeur.as_str(),
            "secteur" => l.station.as_str(),
            "annee" => i64::from(l.annee),
            "vitesse" => f64::from(l.vitesse),
            "places" => i64::from(l.places),
            "vehicules" => t.vehicules() as i64,
            "longueur" => t.longueur_brin(),
            "pylones" => t.pylones().len() as i64,
            "fleche_max" => t.fleche_max(),
            "aval" => local(aval),
            "amont" => local(amont),
        }
    }

    /// Tracé d'une ligne tel que le paquet le décrit, pour le moteur 3D quand la station ne porte pas de
    /// données faites pour lui : gares en (latitude, longitude), profil en paires (distance, hauteur au-dessus
    /// de la gare aval), pylônes [distance, hauteur du câble, galets montée, galets descente] — galets en
    /// paires [nombre, nature] (« S » support, « C » compression, « SC » mixte). Vide si le rang n'existe pas.
    #[func]
    fn trace_ligne(&self, rang: i64) -> VarDictionary {
        let Some(l) = self.station.as_ref().and_then(|s| s.lignes.get(usize::try_from(rang).ok()?)) else {
            return VarDictionary::new();
        };
        let galets = |g: &[ligne::Galets]| -> VarArray {
            g.iter()
                .map(|b| {
                    let nature = match b.nature {
                        ligne::Nature::Support => "S",
                        ligne::Nature::Compression => "C",
                        ligne::Nature::Mixte => "SC",
                    };
                    varray![i64::from(b.nombre), nature].to_variant()
                })
                .collect()
        };
        let pylones: VarArray = l
            .pylones
            .iter()
            .map(|p| {
                vdict! {
                    "d" => f64::from(p.d),
                    "h" => f64::from(p.hauteur),
                    "h_estimee" => p.hauteur_estimee,
                    "montee" => &galets(&p.montee),
                    "descente" => &galets(&p.descente),
                }
                .to_variant()
            })
            .collect();
        let profil: PackedFloat32Array = l.profil.iter().flatten().copied().collect();
        vdict! {
            "quartier" => l.quartier.as_str(),
            "debit" => f64::from(l.debit),
            "espacement" => f64::from(l.espacement),
            "voie" => f64::from(l.voie),
            "diametre_cable" => f64::from(l.diametre_cable),
            "sens_droite" => l.sens_droite,
            "aval" => &PackedFloat64Array::from(&l.aval),
            "amont" => &PackedFloat64Array::from(&l.amont),
            "altitude_aval" => f64::from(l.altitude_aval),
            "profil" => &profil,
            "pylones" => &pylones,
        }
    }

    /// Hauteurs du sol sur une grille (nx × nz nœuds, ligne par ligne depuis (x0, z0), maille `pas`), calculées
    /// sur tous les fils ; hors du relief, la hauteur du bord le plus proche. Vide si la demande est refusée
    /// (pas de relief, grille vide, de plus de 16 384 nœuds de côté ou plus grosse que le plus gros relief admis,
    /// valeur non finie).
    #[func]
    fn grille_hauteurs(&self, x0: f64, z0: f64, pas: f64, nx: i64, nz: i64) -> PackedFloat32Array {
        let Some(r) = self.station.as_ref().and_then(|s| s.relief.as_ref()) else {
            return PackedFloat32Array::new();
        };
        let cote = 1..=i64::from(cimes_coeur::relief::COTE_MAX);
        if !(cote.contains(&nx)
            && cote.contains(&nz)
            && x0.is_finite()
            && z0.is_finite()
            && pas.is_finite()
            && pas > 0.0)
        {
            return PackedFloat32Array::new();
        }
        if (nx * nz).unsigned_abs() > cimes_coeur::relief::NOEUDS_MAX {
            return PackedFloat32Array::new();
        }
        let points: Vec<[f64; 2]> =
            (0..nz).flat_map(|j| (0..nx).map(move |i| [x0 + i as f64 * pas, z0 + j as f64 * pas])).collect();
        PackedFloat32Array::from(r.hauteurs(&points).as_slice())
    }

    /// Lignes du paquet refusées au tracé : « clé : raison ».
    #[func]
    fn lignes_refusees(&self) -> PackedStringArray {
        let Some(s) = &self.station else { return PackedStringArray::new() };
        s.refusees.iter().map(|(cle, raison)| GString::from(format!("{cle} : {raison}").as_str())).collect()
    }

    /// Un seul maillage pour tous les câbles de la station : [positions, normales, indices].
    #[func]
    fn maillage_cables(&self, rayon: f64, pas: f64, cotes: i64) -> VarArray {
        let Some(s) = &self.station else { return VarArray::new() };
        let cotes = cotes.clamp(3, 16) as u32;
        let rayon = rayon.clamp(0.005, 1.0) as f32;
        let brins: Vec<(usize, Brin)> =
            (0..s.traces.len()).flat_map(|i| [(i, Brin::Montee), (i, Brin::Descente)]).collect();
        let centre = self.centre;
        let tubes = cimes_coeur::parallele::carte(&brins, |(i, brin)| {
            Maillage::tube(&s.traces[*i].cable(*brin, pas, centre), rayon, cotes)
        });
        let pieces: Vec<(&Maillage, Affine)> = tubes.iter().map(|t| (t, Affine::IDENTITE)).collect();
        maillage::fusionner(&pieces).map_or_else(|_| VarArray::new(), |m| vers_godot(&m))
    }

    /// Un seul maillage pour tous les fûts de pylônes : [positions, normales, indices].
    #[func]
    fn maillage_pylones(&self, rayon: f64, cotes: i64) -> VarArray {
        let Some(s) = &self.station else { return VarArray::new() };
        let c = self.centre;
        let mut futs = Vec::new();
        for t in &s.traces {
            for p in t.pylones() {
                let fut = Maillage::cylindre(
                    rayon.clamp(0.05, 3.0) as f32,
                    p.hauteur as f32,
                    cotes.clamp(3, 32) as u32,
                );
                let pied = [(p.pied[0] - c[0]) as f32, (p.pied[1] - c[1]) as f32, (p.pied[2] - c[2]) as f32];
                futs.push((fut, Affine::translation(pied)));
            }
        }
        let pieces: Vec<(&Maillage, Affine)> = futs.iter().map(|(m, a)| (m, *a)).collect();
        maillage::fusionner(&pieces).map_or_else(|_| VarArray::new(), |m| vers_godot(&m))
    }

    /// Nombre total de véhicules.
    #[func]
    fn nombre_vehicules(&self) -> i64 {
        self.station.as_ref().map_or(0, |s| s.vehicules() as i64)
    }

    /// Pose tous les véhicules de la station à l'instant `t` (secondes), en un appel.
    /// Rend 12 nombres par véhicule, dans l'ordre attendu par `MultiMesh.buffer`.
    #[func]
    fn poser_vehicules(&mut self, t: f64) -> PackedFloat32Array {
        let Some(s) = &self.station else { return PackedFloat32Array::new() };
        if !t.is_finite() {
            return PackedFloat32Array::new();
        }
        ligne::poser_tout(&s.traces, t, self.centre, &mut self.tampon);
        PackedFloat32Array::from(self.tampon.as_slice())
    }
}

/// Machine hôte, vue par les scripts du moteur.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
struct CimesHote {
    base: Base<RefCounted>,
}

#[godot_api]
impl CimesHote {
    /// Relevé de la machine et réglage de départ. `memoire_mio` : mémoire vive connue du moteur
    /// (0 si inconnue).
    #[func]
    fn profil(memoire_mio: i64) -> VarDictionary {
        let h = Hote::detecter();
        let r = h.reglage(u64::try_from(memoire_mio).ok().filter(|m| *m > 0));
        let instructions: PackedStringArray = h.instructions.iter().map(|i| GString::from(*i)).collect();
        vdict! {
            "systeme" => h.systeme,
            "architecture" => h.architecture,
            "fils_disponibles" => h.fils_disponibles as i64,
            "instructions" => &instructions,
            "niveau" => h.niveau,
            "fils_calcul" => r.fils_calcul as i64,
            "tuiles_en_parallele" => r.tuiles_en_parallele as i64,
            "classe" => i64::from(r.classe),
            "coeur" => cimes_coeur::VERSION,
        }
    }

    /// Règle le nombre de fils du cœur (une fois, au démarrage). Rend le nombre en vigueur.
    #[func]
    fn configurer_fils(fils: i64) -> i64 {
        cimes_coeur::parallele::configurer(fils.clamp(1, 64) as usize);
        cimes_coeur::parallele::fils() as i64
    }
}

/// Entraînement par câble élastique d'un appareil : un écart par véhicule, tenu ici en double
/// précision ; les scripts donnent la masse, les longueurs de câble et l'accélération de la poulie.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
struct CimesEntrainement {
    brin: Option<BrinElastique>,
    ea_retour: f64,
    ecarts: Vec<Ecart>,
    base: Base<RefCounted>,
}

/// Nombre de véhicules au-delà duquel un réglage est refusé (aucun appareil n'en approche).
const VEHICULES_MAX: i64 = 4096;

#[godot_api]
impl CimesEntrainement {
    /// Règle le câble : rigidité `ea` (N), amortissement réduit `zeta`, rigidité du câble de
    /// retour `ea_retour` (N, 0 = aucun), nombre de véhicules. Faux si une valeur est refusée.
    #[func]
    fn regler(&mut self, ea: f64, zeta: f64, ea_retour: f64, vehicules: i64) -> bool {
        self.brin = None;
        self.ecarts.clear();
        let Ok(brin) = BrinElastique::nouveau(ea, zeta) else { return false };
        if !(ea_retour.is_finite() && ea_retour >= 0.0 && (1..=VEHICULES_MAX).contains(&vehicules)) {
            return false;
        }
        self.brin = Some(brin);
        self.ea_retour = ea_retour;
        self.ecarts = vec![Ecart::default(); usize::try_from(vehicules).unwrap_or(1)];
        true
    }

    /// Avance le véhicule `i` de `dt` secondes et rend son écart (m, positif vers la poulie).
    /// Une valeur refusée laisse l'écart tel quel.
    #[func]
    fn avancer(
        &mut self,
        i: i64,
        masse: f64,
        longueur: f64,
        longueur_retour: f64,
        a_poulie: f64,
        dt: f64,
    ) -> f64 {
        let Some(brin) = self.brin else { return 0.0 };
        let Some(ecart) = usize::try_from(i).ok().and_then(|i| self.ecarts.get_mut(i)) else { return 0.0 };
        let suivant = brin
            .raideur_avec_retour(longueur, self.ea_retour, longueur_retour)
            .and_then(|k| brin.avancer_raideur(*ecart, masse, k, a_poulie, dt));
        if let Ok(e) = suivant {
            *ecart = e;
        }
        ecart.x
    }

    /// Écart courant du véhicule `i` (m).
    #[func]
    fn ecart(&self, i: i64) -> f64 {
        usize::try_from(i).ok().and_then(|i| self.ecarts.get(i)).map_or(0.0, |e| e.x)
    }

    /// Remet tous les véhicules au repos (appareil déplacé d'un bloc, état reçu du réseau).
    #[func]
    fn reposer(&mut self) {
        self.ecarts.fill(Ecart::default());
    }

    /// Période propre (s) d'un véhicule ; 0 si les valeurs sont refusées.
    #[func]
    fn periode(&self, masse: f64, longueur: f64) -> f64 {
        self.brin.and_then(|b| b.periode(masse, longueur).ok()).unwrap_or(0.0)
    }
}
