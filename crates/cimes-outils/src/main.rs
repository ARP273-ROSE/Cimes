//! `cimes` : outil en ligne de commande du projet.
//!
//! Tout ce qu'il affiche sur la sortie standard est du JSON (lu par le lanceur et par les
//! tests) ; les messages d'erreur vont sur la sortie d'erreur. Codes de retour : 0 réussi,
//! 1 refus ou échec, 2 mauvaise ligne de commande.

mod banc;
mod base64;
mod demo;
mod importer;

use cimes_coeur::hote::Hote;
use cimes_coeur::ligne::{self, Ligne};
use cimes_coeur::pack::{Bordereau, ENTREE_BORDEREAU};
use cimes_coeur::paquet::{self, ClePublique, Constructeur, Paquet, Politique};
use cimes_coeur::relief::Relief;
use cimes_coeur::station::{
    Bilingue, Credit, Descripteur, ENTREE_LIGNES, ENTREE_RELIEF, FORMAT, PREFIXE_MOTEUR, Station,
};
use cimes_coeur::{Erreur, Resultat};
use serde_json::{Value, json};
use std::path::Path;
use std::process::ExitCode;

const AIDE: &str = "\
cimes — outil du projet Cimes

  cimes version
  cimes hote                                   machine hôte et réglage de départ
  cimes banc [--leger]                         mesures du cœur sur cette machine
  cimes cle generer FICHIER                    crée une clé privée de signature (jamais écrasée)
  cimes cle publique FICHIER                   affiche la clé publique correspondante
  cimes demo SORTIE.cimes [--cle FICHIER] [--cote N] [--lignes N]
                                               fabrique la station de démonstration
  cimes importer DOSSIER SORTIE.cimes [--cle FICHIER] [--relief F32,NX,NZ,X0,Z0,PAS] [--moteur DOSSIER]
                                               fabrique une station depuis un dossier de relevé
                                               (station.json + un fichier JSON par ligne)
  cimes importer-pn DOSSIER SORTIE.cimes [--cle FICHIER] [--relief F32,NX,NZ,X0,Z0,PAS] [--moteur DOSSIER]
                                               reprend les lignes du simulateur de Tignes
  cimes paquet verifier FICHIER [--cle-publique BASE64]… [--dev]
  cimes paquet joindre FICHIER SORTIE.cimes --moteur DOSSIER [--cle FICHIER] [--cle-publique BASE64]… [--dev]
                                               même paquet, données du moteur remplacées, signé de nouveau
  cimes pack signer DOSSIER BORDEREAU.cimes --station PAQUET.cimes [--cle FICHIER] [--dev]
                                               signe les gros fichiers (.pnhd) d'un pack haute définition
                                               ouvre, authentifie et résume un paquet
";

/// Taille maximale d'un fichier lu en entier par l'outil.
const FICHIER_MAX: u64 = paquet::PAQUET_MAX;

enum Echec {
    Usage(String),
    Refus(Erreur),
}

impl From<Erreur> for Echec {
    fn from(e: Erreur) -> Self {
        Self::Refus(e)
    }
}

impl From<std::io::Error> for Echec {
    fn from(e: std::io::Error) -> Self {
        Self::Refus(e.into())
    }
}

fn usage<T>(message: impl Into<String>) -> Result<T, Echec> {
    Err(Echec::Usage(message.into()))
}

fn lire(chemin: &str) -> Resultat<Vec<u8>> {
    let taille = std::fs::metadata(chemin)?.len();
    if taille > FICHIER_MAX {
        return Err(Erreur::Limite { quoi: "fichier", valeur: taille, max: FICHIER_MAX });
    }
    Ok(std::fs::read(chemin)?)
}

fn lire_cle_privee(chemin: &str) -> Resultat<[u8; 32]> {
    let texte =
        String::from_utf8(lire(chemin)?).map_err(|_| Erreur::valeur("cle", "fichier de clé illisible"))?;
    base64::decoder(&texte)
        .and_then(|o| <[u8; 32]>::try_from(o).ok())
        .ok_or_else(|| Erreur::valeur("cle", "attendu : 32 octets en Base64"))
}

fn cle_publique_b64(texte: &str) -> Resultat<ClePublique> {
    base64::decoder(texte)
        .and_then(|o| <[u8; 32]>::try_from(o).ok())
        .ok_or_else(|| Erreur::valeur("cle-publique", "attendu : 32 octets en Base64"))
}

/// Options `--nom valeur` et drapeaux `--nom`, séparés des arguments positionnels.
struct Arguments {
    positionnels: Vec<String>,
    options: Vec<(String, Option<String>)>,
}

impl Arguments {
    fn analyser(brut: &[String], avec_valeur: &[&str], drapeaux: &[&str]) -> Result<Self, Echec> {
        let mut a = Self { positionnels: Vec::new(), options: Vec::new() };
        let mut it = brut.iter();
        while let Some(mot) = it.next() {
            if let Some(nom) = mot.strip_prefix("--") {
                if avec_valeur.contains(&nom) {
                    let Some(valeur) = it.next() else { return usage(format!("--{nom} attend une valeur")) };
                    a.options.push((nom.to_owned(), Some(valeur.clone())));
                } else if drapeaux.contains(&nom) {
                    a.options.push((nom.to_owned(), None));
                } else {
                    return usage(format!("option inconnue : --{nom}"));
                }
            } else {
                a.positionnels.push(mot.clone());
            }
        }
        Ok(a)
    }

    fn valeurs<'a>(&'a self, nom: &'a str) -> impl Iterator<Item = &'a str> {
        self.options.iter().filter(move |(n, _)| n == nom).filter_map(|(_, v)| v.as_deref())
    }

    fn valeur(&self, nom: &str) -> Option<&str> {
        self.options.iter().rev().find(|(n, _)| n == nom).and_then(|(_, v)| v.as_deref())
    }

    fn drapeau(&self, nom: &str) -> bool {
        self.options.iter().any(|(n, _)| n == nom)
    }

    fn positionnel(&self, rang: usize, quoi: &str) -> Result<&str, Echec> {
        match self.positionnels.get(rang) {
            Some(v) => Ok(v),
            None => usage(format!("il manque : {quoi}")),
        }
    }

    fn entier(&self, nom: &str, defaut: u32, mini: u32, maxi: u32) -> Result<u32, Echec> {
        match self.valeur(nom) {
            None => Ok(defaut),
            Some(v) => match v.parse::<u32>() {
                Ok(n) if (mini..=maxi).contains(&n) => Ok(n),
                _ => usage(format!("--{nom} : entier attendu entre {mini} et {maxi}")),
            },
        }
    }
}

/// Ajoute au paquet chaque fichier de `dossier`, tel quel, sous `moteur/` (ordre des noms).
fn joindre_moteur(c: &mut Constructeur, dossier: &str) -> Result<usize, Echec> {
    let mut fichiers = Vec::new();
    for f in std::fs::read_dir(dossier)? {
        let f = f?;
        if f.file_type()?.is_file() {
            fichiers.push((f.file_name().to_string_lossy().into_owned(), f.path()));
        }
    }
    fichiers.sort();
    for (nom, chemin) in &fichiers {
        c.ajouter(&format!("{PREFIXE_MOTEUR}{nom}"), std::fs::read(chemin)?)?;
    }
    Ok(fichiers.len())
}

/// Écrit `octets` sous `sortie` : à côté puis renommage, jamais de paquet à moitié écrit.
fn poser(sortie: &str, octets: &[u8]) -> Result<(), Echec> {
    let provisoire = format!("{sortie}.partiel");
    std::fs::write(&provisoire, octets)?;
    std::fs::rename(&provisoire, sortie)?;
    Ok(())
}

fn ecrire_paquet(
    sortie: &str,
    station: Descripteur,
    relief: Option<&Relief>,
    lignes: &[Ligne],
    moteur: Option<&str>,
    cle: Option<&str>,
) -> Result<Value, Echec> {
    let mut c = Constructeur::nouveau(station)?;
    if let Some(r) = relief {
        c.ajouter(ENTREE_RELIEF, r.encoder())?;
    }
    c.ajouter(ENTREE_LIGNES, ligne::encoder(lignes)?)?;
    let annexes = moteur.map(|d| joindre_moteur(&mut c, d)).transpose()?.unwrap_or(0);
    let privee = cle.map(lire_cle_privee).transpose()?;
    let octets = c.ecrire(privee.as_ref())?;
    poser(sortie, &octets)?;
    Ok(json!({
        "fichier": sortie,
        "taille": octets.len(),
        "signe": privee.is_some(),
        "sha256": paquet::sha256_hexa(&octets),
        "lignes": lignes.len(),
        "moteur": annexes,
    }))
}

fn commande_cle(args: &[String]) -> Result<Value, Echec> {
    let a = Arguments::analyser(args, &[], &[])?;
    let fichier = a.positionnel(1, "le fichier de clé")?;
    match a.positionnel(0, "generer ou publique")? {
        "generer" => {
            let mut privee = [0u8; 32];
            getrandom::getrandom(&mut privee)
                .map_err(|e| Erreur::valeur("cle", format!("pas de source d'aléa : {e}")))?;
            let mut options = std::fs::OpenOptions::new();
            options.write(true).create_new(true);
            #[cfg(unix)]
            {
                use std::os::unix::fs::OpenOptionsExt;
                options.mode(0o600);
            }
            let mut f = options.open(fichier)?;
            std::io::Write::write_all(&mut f, format!("{}\n", base64::encoder(&privee)).as_bytes())?;
            Ok(json!({ "fichier": fichier, "cle_publique": base64::encoder(&paquet::cle_publique(&privee)) }))
        }
        "publique" => {
            Ok(json!({ "cle_publique": base64::encoder(&paquet::cle_publique(&lire_cle_privee(fichier)?)) }))
        }
        autre => usage(format!("cle {autre} : inconnu")),
    }
}

fn commande_demo(args: &[String]) -> Result<Value, Echec> {
    let a = Arguments::analyser(args, &["cle", "cote", "lignes"], &[])?;
    let sortie = a.positionnel(0, "le fichier de sortie")?;
    let cote = a.entier("cote", 1025, 65, 4097)?;
    let n = a.entier("lignes", 24, 1, 500)? as usize;
    let (relief, lignes) = demo::fabriquer(cote, n, 2026)?;
    ecrire_paquet(sortie, demo::descripteur(), Some(&relief), &lignes, None, a.valeur("cle"))
}

fn relief_brut(description: &str) -> Result<Relief, Echec> {
    let p: Vec<&str> = description.split(',').collect();
    let [fichier, nx, nz, x0, z0, pas] = p.as_slice() else {
        return usage("--relief attend F32,NX,NZ,X0,Z0,PAS");
    };
    let (Ok(nx), Ok(nz), Ok(x0), Ok(z0), Ok(pas)) =
        (nx.parse::<u32>(), nz.parse::<u32>(), x0.parse::<f64>(), z0.parse::<f64>(), pas.parse::<f32>())
    else {
        return usage("--relief : nombres illisibles");
    };
    let octets = lire(fichier)?;
    if octets.len() as u64 != u64::from(nx) * u64::from(nz) * 4 {
        return Err(Erreur::valeur("relief", "taille du fichier différente de nx × nz × 4 octets").into());
    }
    let h: Vec<f32> = octets.as_chunks::<4>().0.iter().map(|c| f32::from_le_bytes(*c)).collect();
    // (5 cm tant que la dénivelée tient sur 16 bits, soit 3 276 m ; au-delà — massif de haute montagne — 10 cm)
    let (mini, maxi) = h.iter().fold((f32::INFINITY, f32::NEG_INFINITY), |(a, b), v| (a.min(*v), b.max(*v)));
    let quantum = if maxi - mini < 3200.0 { 0.05 } else { 0.1 };
    Ok(Relief::depuis_hauteurs(nx, nz, x0, z0, pas, quantum, &h)?)
}

fn commande_importer_pn(args: &[String]) -> Result<Value, Echec> {
    let a = Arguments::analyser(args, &["cle", "relief", "moteur"], &[])?;
    let dossier = a.positionnel(0, "le dossier data/remontees")?;
    let sortie = a.positionnel(1, "le fichier de sortie")?;
    let (lignes, bilan) = importer::importer(Path::new(dossier))?;
    let relief = a.valeur("relief").map(relief_brut).transpose()?;
    let station = Descripteur {
        format: FORMAT,
        id: "tignes-val-disere".into(),
        nom: Bilingue { fr: "Tignes – Val d'Isère".into(), en: "Tignes – Val d'Isère".into() },
        pays: "FR".into(),
        version: "2026.12.1".into(),
        // pied de la voie du funiculaire : origine historique du simulateur, gardée pour ses données
        origine: cimes_coeur::geo::Origine { lat: 45.451_885_91, lon: 6.898_981_36 },
        fuseau: "Europe/Paris".into(),
        ouverture: 525,
        fermeture: 1005,
        credits: vec![
            Credit { source: "© les contributeurs d'OpenStreetMap".into(), licence: "ODbL 1.0".into() },
            Credit { source: "IGN — RGE ALTI".into(), licence: "Licence Ouverte Etalab 2.0".into() },
        ],
    };
    let mut resume =
        ecrire_paquet(sortie, station, relief.as_ref(), &lignes, a.valeur("moteur"), a.valeur("cle"))?;
    resume["import"] = serde_json::to_value(&bilan).map_err(Erreur::from)?;
    Ok(resume)
}

/// Station quelconque depuis un dossier de relevé : `station.json` (le descripteur) et un fichier
/// JSON par ligne, tels que les écrit `outils/releve_station.py`.
fn commande_importer(args: &[String]) -> Result<Value, Echec> {
    let a = Arguments::analyser(args, &["cle", "relief", "moteur"], &[])?;
    let dossier = a.positionnel(0, "le dossier de relevé")?;
    let sortie = a.positionnel(1, "le fichier de sortie")?;
    let station: Descripteur =
        serde_json::from_slice(&lire(&format!("{dossier}/station.json"))?).map_err(Erreur::from)?;
    let (lignes, bilan) = importer::importer(Path::new(dossier))?;
    let relief = a.valeur("relief").map(relief_brut).transpose()?;
    let mut resume =
        ecrire_paquet(sortie, station, relief.as_ref(), &lignes, a.valeur("moteur"), a.valeur("cle"))?;
    resume["import"] = serde_json::to_value(&bilan).map_err(Erreur::from)?;
    Ok(resume)
}

/// Signe le pack de gros fichiers d'une station : un bordereau (noms, tailles, empreintes) dans
/// un petit paquet au nom de la station, signé de la même clé.
fn commande_pack(args: &[String]) -> Result<Value, Echec> {
    let a = Arguments::analyser(args, &["station", "cle", "cle-publique"], &["dev"])?;
    if a.positionnel(0, "signer")? != "signer" {
        return usage("pack : seule la commande signer existe");
    }
    let dossier = a.positionnel(1, "le dossier du pack")?;
    let sortie = a.positionnel(2, "le fichier du bordereau")?;
    let station = a.valeur("station").ok_or_else(|| Erreur::valeur("station", "paquet --station attendu"))?;
    let cles = a.valeurs("cle-publique").map(cle_publique_b64).collect::<Resultat<Vec<_>>>()?;
    let politique = if a.drapeau("dev") { Politique::Developpement(cles) } else { Politique::Signe(cles) };
    let descripteur = Paquet::ouvrir(lire(station)?, &politique)?.descripteur().clone();
    let mut noms = Vec::new();
    for f in std::fs::read_dir(dossier)? {
        let f = f?;
        let nom = f.file_name().to_string_lossy().into_owned();
        if f.file_type()?.is_file() && Path::new(&nom).extension().is_some_and(|e| e == "pnhd") {
            noms.push(nom);
        }
    }
    let bordereau = Bordereau::dresser(Path::new(dossier), &noms)?;
    let mut c = Constructeur::nouveau(descripteur)?;
    c.ajouter(ENTREE_BORDEREAU, bordereau.encoder()?)?;
    let privee = a.valeur("cle").map(lire_cle_privee).transpose()?;
    let octets = c.ecrire(privee.as_ref())?;
    poser(sortie, &octets)?;
    Ok(json!({ "fichier": sortie, "signe": privee.is_some(), "fichiers": bordereau.fichiers }))
}

fn commande_paquet(args: &[String]) -> Result<Value, Echec> {
    let a = Arguments::analyser(args, &["cle-publique", "moteur", "cle"], &["dev"])?;
    let commande = a.positionnel(0, "verifier ou joindre")?;
    if commande != "verifier" && commande != "joindre" {
        return usage("paquet : commandes verifier et joindre");
    }
    let fichier = a.positionnel(1, "le fichier du paquet")?;
    let cles = a.valeurs("cle-publique").map(cle_publique_b64).collect::<Resultat<Vec<_>>>()?;
    let politique = if a.drapeau("dev") { Politique::Developpement(cles) } else { Politique::Signe(cles) };
    let p = Paquet::ouvrir(lire(fichier)?, &politique)?;
    if commande == "joindre" {
        // même station, mêmes entrées ; celles du moteur sont remplacées par le dossier donné
        let sortie = a.positionnel(2, "le fichier de sortie")?;
        let dossier =
            a.valeur("moteur").ok_or_else(|| Erreur::valeur("moteur", "dossier --moteur attendu"))?;
        let mut c = Constructeur::nouveau(p.descripteur().clone())?;
        for e in p.entrees().iter().filter(|e| !e.nom.starts_with(PREFIXE_MOTEUR)) {
            if let Some(o) = p.entree(&e.nom) {
                c.ajouter(&e.nom, o.to_vec())?;
            }
        }
        let jointes = joindre_moteur(&mut c, dossier)?;
        let privee = a.valeur("cle").map(lire_cle_privee).transpose()?;
        let octets = c.ecrire(privee.as_ref())?;
        poser(sortie, &octets)?;
        return Ok(json!({ "fichier": sortie, "taille": octets.len(), "signe": privee.is_some(),
                          "sha256": paquet::sha256_hexa(&octets), "moteur": jointes }));
    }
    let s = Station::charger(&p)?;
    let d = &s.descripteur;
    let pylones: usize = s.traces.iter().map(|t| t.pylones().len()).sum();
    let deviation_max = s
        .traces
        .iter()
        .flat_map(cimes_coeur::ligne::Trace::pylones)
        .map(|q| q.deviation.abs())
        .fold(0.0, f64::max);
    Ok(json!({
        "ok": true,
        "signe": p.signe(),
        "taille": p.taille(),
        "station": { "id": d.id, "nom": d.nom, "pays": d.pays, "version": d.version, "origine": d.origine,
                     "fuseau": d.fuseau, "credits": d.credits },
        "entrees": p.entrees().iter().map(|e| json!({ "nom": e.nom, "taille": e.taille, "sha256": e.sha256 })).collect::<Vec<_>>(),
        "relief": s.relief.as_ref().map(|r| {
            let (nx, nz) = r.dimensions();
            let (mini, maxi) = r.altitudes();
            json!({ "nx": nx, "nz": nz, "pas": r.pas(), "altitude_min": mini, "altitude_max": maxi })
        }),
        "lignes": s.lignes.len(),
        "pylones": pylones,
        "vehicules": s.vehicules(),
        "deviation_max_deg": (deviation_max * 10.0).round() / 10.0,
        "refusees": s.refusees,
    }))
}

fn executer(args: &[String]) -> Result<Value, Echec> {
    let Some((commande, reste)) = args.split_first() else { return usage("aucune commande") };
    match commande.as_str() {
        "version" => Ok(json!({ "cimes": cimes_coeur::VERSION })),
        "hote" => {
            let h = Hote::detecter();
            let reglage = h.reglage(None);
            Ok(json!({ "hote": h, "reglage": reglage }))
        }
        "banc" => {
            let a = Arguments::analyser(reste, &[], &["leger"])?;
            Ok(serde_json::to_value(banc::lancer(a.drapeau("leger"))?).map_err(Erreur::from)?)
        }
        "cle" => commande_cle(reste),
        "demo" => commande_demo(reste),
        "importer" => commande_importer(reste),
        "importer-pn" => commande_importer_pn(reste),
        "paquet" => commande_paquet(reste),
        "pack" => commande_pack(reste),
        autre => usage(format!("commande inconnue : {autre}")),
    }
}

/// Écrit sur la sortie standard sans jamais tomber si le lecteur a fermé le tube.
fn sortir(texte: &str) {
    use std::io::Write;
    let _ = writeln!(std::io::stdout().lock(), "{texte}");
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.first().is_none_or(|a| a == "--help" || a == "-h" || a == "aide") {
        sortir(AIDE.trim_end());
        return ExitCode::SUCCESS;
    }
    match executer(&args) {
        Ok(v) => {
            sortir(&serde_json::to_string_pretty(&v).unwrap_or_else(|_| "{}".into()));
            ExitCode::SUCCESS
        }
        Err(Echec::Usage(m)) => {
            eprintln!("cimes : {m}\n\n{AIDE}");
            ExitCode::from(2)
        }
        Err(Echec::Refus(e)) => {
            // le refus est aussi rendu en JSON : le lanceur le traduit d'après le code
            sortir(&json!({ "ok": false, "code": e.code(), "message": e.to_string() }).to_string());
            eprintln!("cimes : {e}");
            ExitCode::FAILURE
        }
    }
}
