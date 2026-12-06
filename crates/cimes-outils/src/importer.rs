//! Lecture d'un dossier de relevé : un fichier JSON par ligne, et les hauteurs de pylônes calculées à
//! part. C'est le format du simulateur de Tignes – Val d'Isère (dossier `data/remontees` de son projet
//! Godot) et celui qu'écrit `outils/releve_station.py` pour n'importe quelle station.

use cimes_coeur::ligne::{Famille, Galets, Ligne, Nature, Pylone};
use cimes_coeur::{Erreur, Resultat};
use serde_json::Value;
use std::collections::BTreeMap;
use std::path::Path;

/// Hauteur posée quand aucune n'a été calculée (m). ESTIMÉ.
const HAUTEUR_DEFAUT: f32 = 10.0;

/// Bilan d'un import.
#[derive(Debug, Default, serde::Serialize)]
pub(crate) struct Bilan {
    /// Lignes reprises.
    pub lignes: usize,
    /// Pylônes repris.
    pub pylones: usize,
    /// Pylônes dont la hauteur est une valeur par défaut.
    pub hauteurs_estimees: usize,
    /// Fichiers écartés : (nom, raison).
    pub ecartes: Vec<(String, String)>,
}

fn famille(cle: &str) -> Famille {
    let prefixe = cle.split('_').next().unwrap_or("");
    match prefixe.trim_end_matches(|c: char| c.is_ascii_digit()) {
        "tsd" => Famille::TelesiegeDebrayable,
        "tsf" => Famille::TelesiegeFixe,
        "tcd" => Famille::Telecabine,
        "tk" | "tke" | "tkd" | "tkf" => Famille::Teleski,
        "tph" => Famille::Telepherique,
        "olympique" | "3s" => Famille::TroisS,
        "ftl" => Famille::Funitel,
        "funi" | "funival" => Famille::Funiculaire,
        "crem" => Famille::Cremaillere,
        "tapis" => Famille::Tapis,
        _ => Famille::Autre,
    }
}

fn nombre(v: &Value, champ: &'static str) -> Resultat<f64> {
    v.get(champ).and_then(Value::as_f64).ok_or_else(|| Erreur::valeur(champ, "nombre absent"))
}

fn texte(v: &Value, champ: &str) -> String {
    v.get(champ).and_then(Value::as_str).unwrap_or("").chars().filter(|c| !c.is_control()).take(120).collect()
}

fn point(v: &Value, champ: &'static str) -> Resultat<[f64; 2]> {
    let t = v
        .get(champ)
        .and_then(Value::as_array)
        .ok_or_else(|| Erreur::valeur(champ, "coordonnées absentes"))?;
    match (t.first().and_then(Value::as_f64), t.get(1).and_then(Value::as_f64)) {
        (Some(lat), Some(lon)) => Ok([lat, lon]),
        _ => Err(Erreur::valeur(champ, "coordonnées illisibles")),
    }
}

fn galets(v: Option<&Value>) -> Vec<Galets> {
    v.and_then(Value::as_array).map_or_default(|t| {
        t.iter()
            .filter_map(|b| {
                let nombre = b.get(0)?.as_u64()?.min(255) as u8;
                let nature = match b.get(1)?.as_str()? {
                    "S" => Nature::Support,
                    "C" => Nature::Compression,
                    _ => Nature::Mixte,
                };
                Some(Galets { nombre, nature })
            })
            .take(8)
            .collect()
    })
}

fn ligne(v: &Value, hauteurs: Option<&BTreeMap<u64, f32>>, bilan: &mut Bilan) -> Resultat<Ligne> {
    let cle = texte(v, "cle");
    let mut profil: Vec<[f32; 2]> = v.get("profil").and_then(Value::as_array).map_or_default(|t| {
        t.iter().filter_map(|p| Some([p.get(0)?.as_f64()? as f32, p.get(1)?.as_f64()? as f32])).collect()
    });
    profil.dedup_by(|b, a| b[0] <= a[0]);
    let mut pylones = Vec::new();
    for (k, p) in v.get("pylones").and_then(Value::as_array).into_iter().flatten().enumerate() {
        let Some(d) = p.get("d").and_then(Value::as_f64) else { continue };
        let calculee = hauteurs.and_then(|h| h.get(&(k as u64))).copied();
        if calculee.is_none() {
            bilan.hauteurs_estimees += 1;
        }
        pylones.push(Pylone {
            d: d as f32,
            hauteur: calculee.unwrap_or(HAUTEUR_DEFAUT).clamp(0.5, 200.0),
            hauteur_estimee: calculee.is_none(),
            montee: galets(p.get("montee")),
            descente: galets(p.get("descente")),
        });
    }
    pylones.sort_by(|a, b| a.d.total_cmp(&b.d));
    pylones.dedup_by(|b, a| b.d <= a.d);
    pylones.retain(|p| p.d > 0.0);
    // (famille écrite en toutes lettres par le relevé, sinon déduite du préfixe de la clé)
    let dite = v.get("famille").cloned().and_then(|f| serde_json::from_value::<Famille>(f).ok());
    let l = Ligne {
        famille: dite.unwrap_or_else(|| famille(&cle)),
        cle,
        nom: texte(v, "nom"),
        type_long: texte(v, "type"),
        constructeur: texte(v, "constructeur"),
        station: texte(v, "station"),
        quartier: texte(v, "quartier"),
        annee: v.get("annee").and_then(Value::as_u64).unwrap_or(0).min(9999) as u16,
        vitesse: nombre(v, "vitesse")? as f32,
        places: nombre(v, "places")?.clamp(0.0, 60_000.0) as u16,
        debit: nombre(v, "debit").unwrap_or(0.0) as f32,
        espacement: nombre(v, "espacement")? as f32,
        voie: nombre(v, "voie")? as f32,
        diametre_cable: nombre(v, "diametre_cable")? as f32,
        sens_droite: v.get("sens_droite").and_then(Value::as_bool).unwrap_or(true),
        aval: point(v, "aval")?,
        amont: point(v, "amont")?,
        altitude_aval: nombre(v, "altitude_aval")? as f32,
        profil,
        pylones,
    };
    l.valider()?;
    Ok(l)
}

/// Lit le dossier et rend les lignes valides, triées par clé.
pub(crate) fn importer(dossier: &Path) -> Resultat<(Vec<Ligne>, Bilan)> {
    let mut fichiers: Vec<_> = std::fs::read_dir(dossier)?
        .filter_map(Result::ok)
        .map(|e| e.path())
        .filter(|p| p.extension().is_some_and(|x| x == "json"))
        .collect();
    fichiers.sort();
    let lire = |p: &Path| -> Resultat<Value> {
        let taille = std::fs::metadata(p)?.len();
        if taille > 32 << 20 {
            return Err(Erreur::Limite { quoi: "fichier JSON", valeur: taille, max: 32 << 20 });
        }
        Ok(serde_json::from_slice(&std::fs::read(p)?)?)
    };
    let nom = |p: &Path| p.file_name().map_or_default(|n| n.to_string_lossy().into_owned());
    // hauteurs calculées : clé de ligne → rang du pylône → hauteur ; `geometrie_fin.json`
    // (relief fin) passe après les autres, donc l'emporte
    let mut hauteurs: BTreeMap<String, BTreeMap<u64, f32>> = BTreeMap::new();
    let (fin, autres): (Vec<_>, Vec<_>) = fichiers
        .iter()
        .filter(|p| nom(p).starts_with("geometrie"))
        .partition(|p| nom(p) == "geometrie_fin.json");
    for p in autres.into_iter().chain(fin) {
        let Ok(Value::Object(table)) = lire(p) else { continue };
        for (cle, liste) in table {
            for h in liste.as_array().into_iter().flatten() {
                if let (Some(k), Some(v)) =
                    (h.get("k").and_then(Value::as_u64), h.get("h").and_then(Value::as_f64))
                {
                    hauteurs.entry(cle.clone()).or_default().insert(k, v as f32);
                }
            }
        }
    }
    let mut bilan = Bilan::default();
    let mut lignes = Vec::new();
    for p in fichiers.iter().filter(|p| !nom(p).starts_with("geometrie")) {
        let v = match lire(p) {
            Ok(v) if v.get("cle").is_some() => v,
            Ok(_) => continue, // autre fichier de données (fiches, etc.)
            Err(e) => {
                bilan.ecartes.push((nom(p), e.to_string()));
                continue;
            }
        };
        let cle = texte(&v, "cle");
        match ligne(&v, hauteurs.get(&cle), &mut bilan) {
            Ok(l) => {
                bilan.pylones += l.pylones.len();
                lignes.push(l);
            }
            Err(e) => bilan.ecartes.push((nom(p), e.to_string())),
        }
    }
    lignes.sort_by(|a, b| a.cle.cmp(&b.cle));
    lignes.dedup_by(|b, a| b.cle == a.cle);
    bilan.lignes = lignes.len();
    Ok((lignes, bilan))
}
