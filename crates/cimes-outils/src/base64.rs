//! Base64 standard (RFC 4648, avec remplissage) : quelques lignes valent mieux qu'une dépendance.

const ALPHABET: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

/// Encode des octets.
pub(crate) fn encoder(octets: &[u8]) -> String {
    let mut s = String::with_capacity(octets.len().div_ceil(3) * 4);
    for bloc in octets.chunks(3) {
        let b = [bloc[0], bloc.get(1).copied().unwrap_or(0), bloc.get(2).copied().unwrap_or(0)];
        let n = u32::from(b[0]) << 16 | u32::from(b[1]) << 8 | u32::from(b[2]);
        for k in 0..4 {
            if k <= bloc.len() {
                s.push(char::from(ALPHABET[(n >> (18 - 6 * k) & 63) as usize]));
            } else {
                s.push('=');
            }
        }
    }
    s
}

/// Décode un texte ; `None` s'il n'est pas du Base64 strict.
pub(crate) fn decoder(texte: &str) -> Option<Vec<u8>> {
    let t = texte.trim().as_bytes();
    if !t.len().is_multiple_of(4) {
        return None;
    }
    let mut o = Vec::with_capacity(t.len() / 4 * 3);
    for (rang, bloc) in t.chunks(4).enumerate() {
        let dernier = rang == t.len() / 4 - 1;
        let remplissage = bloc.iter().rev().take_while(|c| **c == b'=').count();
        if remplissage > 2 || (remplissage > 0 && !dernier) {
            return None;
        }
        let mut n = 0u32;
        for c in &bloc[..4 - remplissage] {
            n = n << 6 | ALPHABET.iter().position(|a| a == c)? as u32;
        }
        n <<= 6 * remplissage as u32;
        o.extend_from_slice(&n.to_be_bytes()[1..4 - remplissage]);
    }
    Some(o)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn vecteurs_de_la_rfc() {
        for (clair, code) in
            [("", ""), ("f", "Zg=="), ("fo", "Zm8="), ("foo", "Zm9v"), ("foobar", "Zm9vYmFy")]
        {
            assert_eq!(encoder(clair.as_bytes()), code);
            assert_eq!(decoder(code).as_deref(), Some(clair.as_bytes()));
        }
        for faux in ["Zg=", "Z===", "Zg==Zm9v", "Zm9*", "=Zm9"] {
            assert!(decoder(faux).is_none(), "{faux}");
        }
    }
}
