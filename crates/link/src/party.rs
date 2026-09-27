//! What one reader lets one other see, sealed so the host carrying it cannot
//! read it (ADR-0096).
//!
//! The party is people, not devices: a reader and the partners they chose,
//! each on their own phone, rarely in the same room. So what a partner may see
//! (`core::shared`, ADR-0077) has to travel through a host. This module makes
//! sure the host carries it and learns nothing from it: **a box is sealed on
//! the sender's phone for exactly one recipient**, and only that recipient's
//! phone can open it.
//!
//! # One key pair per reader, and a key per direction between two of them
//!
//! Each reader's phone makes one X25519 key pair and keeps the secret. The
//! host keeps each reader's public key so a partner can find it. A box from A
//! to B is sealed with a key derived from the X25519 agreement of A's secret
//! and B's public key, through HKDF-SHA256 with **both public keys in sender,
//! recipient order**:
//!
//! - B derives the same key from B's secret and A's public key, so B can open
//!   it and nobody else can;
//! - the key from A to B is not the key from B to A, so a host cannot hand A
//!   their own box back and have it read as B's.
//!
//! XChaCha20-Poly1305 with a fresh random nonce per box, as the rest of this
//! crate seals. The sender's and recipient's public keys are also bound in as
//! associated data.
//!
//! # What this does not protect
//!
//! **Who is studying with whom.** The host has to know which boxes to hand to
//! which reader, so it knows the pairs. It does not know what is in them.
//!
//! **A host that lies about a public key** could read what a reader shares
//! from then on. The code or QR two readers meet by is the place to close that
//! (a key fingerprint in the QR), and it is not closed yet - ADR-0096 says so.

use crate::{LinkError, Secret, KEY_LEN, NONCE_LEN};
use chacha20poly1305::aead::{AeadInPlace, KeyInit};
use chacha20poly1305::{XChaCha20Poly1305, XNonce};
use hkdf::Hkdf;
use sha2::{Digest, Sha256};
use x25519_dalek::PublicKey;

/// The construction, in every label. A v2 renames it, so a box sealed by one
/// version fails to open under the other rather than opening as the wrong
/// thing.
const PARTY: &[u8] = b"11x/party/v1";

/// The key from `sender` to `recipient`, from one side's secret and the other
/// side's public key.
fn key(
    mine: &Secret,
    theirs: &[u8; KEY_LEN],
    sender: &[u8; KEY_LEN],
    recipient: &[u8; KEY_LEN],
) -> Result<[u8; KEY_LEN], LinkError> {
    let shared = mine.0.diffie_hellman(&PublicKey::from(*theirs));
    if !shared.was_contributory() {
        return Err(LinkError::WeakKey);
    }
    let hkdf = Hkdf::<Sha256>::new(Some(PARTY), shared.as_bytes());
    let mut out = [0u8; KEY_LEN];
    hkdf.expand_multi_info(&[b"box", sender, recipient], &mut out).map_err(|_| {
        LinkError::WrongLength { what: "derived key", expected: KEY_LEN, found: 0 }
    })?;
    Ok(out)
}

/// The associated data: who it is from and who it is for.
fn bound(sender: &[u8; KEY_LEN], recipient: &[u8; KEY_LEN]) -> [u8; 2 * KEY_LEN] {
    let mut out = [0u8; 2 * KEY_LEN];
    out[..KEY_LEN].copy_from_slice(sender);
    out[KEY_LEN..].copy_from_slice(recipient);
    out
}

/// Seals `plaintext` from the holder of `mine` for the holder of `theirs`:
/// the nonce, then the ciphertext and its tag.
///
/// `nonce` must be fresh random bytes every time.
pub fn seal_for(
    mine: &[u8; KEY_LEN],
    theirs: &[u8; KEY_LEN],
    nonce: &[u8; NONCE_LEN],
    plaintext: &[u8],
) -> Result<Vec<u8>, LinkError> {
    let secret = Secret::from_bytes(*mine);
    let me = secret.public();
    let k = key(&secret, theirs, &me, theirs)?;
    let mut body = plaintext.to_vec();
    XChaCha20Poly1305::new((&k).into())
        .encrypt_in_place(XNonce::from_slice(nonce), &bound(&me, theirs), &mut body)
        .map_err(|_| LinkError::TooLong)?;
    let mut out = Vec::with_capacity(NONCE_LEN + body.len());
    out.extend_from_slice(nonce);
    out.extend_from_slice(&body);
    Ok(out)
}

/// Opens a box the holder of `theirs` sealed for the holder of `mine`, or
/// refuses it whole.
pub fn open_from(
    mine: &[u8; KEY_LEN],
    theirs: &[u8; KEY_LEN],
    sealed: &[u8],
) -> Result<Vec<u8>, LinkError> {
    if sealed.len() < NONCE_LEN {
        return Err(LinkError::DidNotOpen);
    }
    let secret = Secret::from_bytes(*mine);
    let me = secret.public();
    let k = key(&secret, theirs, theirs, &me)?;
    let (nonce, body) = sealed.split_at(NONCE_LEN);
    let mut plain = body.to_vec();
    XChaCha20Poly1305::new((&k).into())
        .decrypt_in_place(XNonce::from_slice(nonce), &bound(theirs, &me), &mut plain)
        .map_err(|_| LinkError::DidNotOpen)?;
    Ok(plain)
}

/// The public half of a reader's party key.
pub fn public_of(mine: &[u8; KEY_LEN]) -> [u8; KEY_LEN] {
    Secret::from_bytes(*mine).public()
}

/// A short fingerprint of a public key: twelve digits in three groups, for
/// two readers to compare by eye (ADR-0096 names this as the way to close a
/// host that lies about a key).
pub fn fingerprint(public: &[u8; KEY_LEN]) -> String {
    let mut hash = Sha256::new();
    hash.update(PARTY);
    hash.update(b"fingerprint");
    hash.update(public);
    let digest: [u8; 32] = hash.finalize().into();
    let n =
        u64::from_be_bytes([0, 0, 0, digest[0], digest[1], digest[2], digest[3], digest[4]])
            % 1_000_000_000_000;
    let digits = format!("{n:012}");
    format!("{} {} {}", &digits[0..4], &digits[4..8], &digits[8..12])
}

/// The alphabet a party code is written in: Crockford's base 32, which has no
/// I, L, O or U, so nothing in it can be read as something else.
const ALPHABET: &[u8; 32] = b"0123456789ABCDEFGHJKMNPQRSTVWXYZ";

/// Characters in a party code, the last of them a check.
pub const CODE_LEN: usize = 8;

/// The code two readers meet by (ADR-0096): seven characters from 35 random
/// bits, and a check character, so a mistyped code is caught on the phone
/// before the host is asked about it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct PartyCode(String);

impl PartyCode {
    /// A new code from five random bytes (the host's CSPRNG, never a clock).
    pub fn mint(random: &[u8; 5]) -> PartyCode {
        let mut bits = random.iter().fold(0u64, |acc, &b| acc << 8 | u64::from(b));
        let mut values = [0u8; CODE_LEN - 1];
        for v in values.iter_mut().rev() {
            *v = (bits & 31) as u8;
            bits >>= 5;
        }
        let mut code: String = values.iter().map(|&v| ALPHABET[v as usize] as char).collect();
        code.push(ALPHABET[check(&values) as usize] as char);
        PartyCode(code)
    }

    /// A code as somebody typed it: any case, with or without the dash or
    /// spaces, and O read as 0 and I or L as 1, as Crockford reads them.
    pub fn parse(typed: &str) -> Result<PartyCode, LinkError> {
        let mut values = Vec::with_capacity(CODE_LEN);
        for ch in typed.chars() {
            if ch == '-' || ch.is_whitespace() {
                continue;
            }
            let ch = match ch.to_ascii_uppercase() {
                'O' => '0',
                'I' | 'L' => '1',
                other => other,
            };
            let at = ALPHABET
                .iter()
                .position(|&a| a as char == ch)
                .ok_or_else(|| LinkError::NotACode(typed.to_owned()))?;
            values.push(at as u8);
        }
        if values.len() != CODE_LEN {
            return Err(LinkError::NotACode(typed.to_owned()));
        }
        if check(&values[..CODE_LEN - 1]) != values[CODE_LEN - 1] {
            return Err(LinkError::Typo);
        }
        Ok(PartyCode(values.iter().map(|&v| ALPHABET[v as usize] as char).collect()))
    }

    /// The code as the host files it: eight characters, no dash.
    pub fn as_str(&self) -> &str {
        &self.0
    }

    /// The code as a person reads it: four, a dash, four.
    pub fn shown(&self) -> String {
        format!("{}-{}", &self.0[..4], &self.0[4..])
    }
}

/// The check character: a weighted sum modulo 31, a prime, so any single
/// changed character and any two swapped neighbours change it - except a 0
/// and a Z, which are 31 apart and read nothing alike.
fn check(values: &[u8]) -> u8 {
    let sum: u32 = values.iter().enumerate().map(|(i, &v)| (i as u32 + 1) * u32::from(v)).sum();
    (sum % 31) as u8
}

#[cfg(test)]
mod tests {
    use super::*;

    const ASHA: [u8; KEY_LEN] = [3; KEY_LEN];
    const BILAL: [u8; KEY_LEN] = [5; KEY_LEN];
    const CHEN: [u8; KEY_LEN] = [11; KEY_LEN];
    const NONCE: [u8; NONCE_LEN] = [9; NONCE_LEN];

    #[test]
    fn a_box_opens_for_the_one_it_was_sealed_for() {
        let sealed = seal_for(&ASHA, &public_of(&BILAL), &NONCE, b"the shape").expect("seals");
        assert_eq!(open_from(&BILAL, &public_of(&ASHA), &sealed).expect("opens"), b"the shape");
    }

    #[test]
    fn nobody_else_opens_it_not_even_its_sender() {
        let sealed = seal_for(&ASHA, &public_of(&BILAL), &NONCE, b"the shape").expect("seals");
        assert_eq!(
            open_from(&CHEN, &public_of(&ASHA), &sealed).err(),
            Some(LinkError::DidNotOpen),
            "a third reader"
        );
        assert_eq!(
            open_from(&ASHA, &public_of(&BILAL), &sealed).err(),
            Some(LinkError::DidNotOpen),
            "handed back to its sender as if it were the other's"
        );
    }

    #[test]
    fn a_box_named_as_from_somebody_else_does_not_open() {
        let sealed = seal_for(&ASHA, &public_of(&BILAL), &NONCE, b"the shape").expect("seals");
        assert_eq!(
            open_from(&BILAL, &public_of(&CHEN), &sealed).err(),
            Some(LinkError::DidNotOpen)
        );
    }

    #[test]
    fn a_changed_byte_is_refused_whole() {
        let mut sealed =
            seal_for(&ASHA, &public_of(&BILAL), &NONCE, b"the shape").expect("seals");
        let last = sealed.len() - 1;
        sealed[last] ^= 1;
        assert_eq!(
            open_from(&BILAL, &public_of(&ASHA), &sealed).err(),
            Some(LinkError::DidNotOpen)
        );
        assert_eq!(
            open_from(&BILAL, &public_of(&ASHA), &[1, 2]).err(),
            Some(LinkError::DidNotOpen)
        );
    }

    #[test]
    fn a_key_that_forces_a_known_secret_is_refused() {
        assert_eq!(
            seal_for(&ASHA, &[0; KEY_LEN], &NONCE, b"x").err(),
            Some(LinkError::WeakKey)
        );
    }

    #[test]
    fn a_fingerprint_is_twelve_digits_and_the_keys_own() {
        let a = fingerprint(&public_of(&ASHA));
        assert_eq!(a.len(), 14);
        assert!(a.chars().all(|c| c.is_ascii_digit() || c == ' '));
        assert_ne!(a, fingerprint(&public_of(&BILAL)));
        assert_eq!(a, fingerprint(&public_of(&ASHA)));
    }

    #[test]
    fn a_minted_code_reads_back_however_it_is_typed() {
        let code = PartyCode::mint(&[0x5A, 0x13, 0xC7, 0x02, 0xFF]);
        assert_eq!(code.as_str().len(), CODE_LEN);
        let shown = code.shown();
        assert_eq!(PartyCode::parse(&shown).expect("as shown"), code);
        assert_eq!(PartyCode::parse(&shown.to_lowercase()).expect("lower case"), code);
        assert_eq!(PartyCode::parse(&shown.replace('-', " ")).expect("a space"), code);
        let with_o = code.as_str().replace('0', "O");
        assert_eq!(PartyCode::parse(&with_o).expect("O for 0"), code);
    }

    #[test]
    fn a_typo_is_caught_before_the_host_is_asked() {
        let code = PartyCode::mint(&[1, 2, 3, 4, 5]);
        let s = code.as_str();
        let mut caught = 0;
        let mut tried = 0;
        for i in 0..CODE_LEN {
            for &a in ALPHABET.iter() {
                if a as char == s.as_bytes()[i] as char {
                    continue;
                }
                let mut typo = s.as_bytes().to_vec();
                typo[i] = a;
                tried += 1;
                if PartyCode::parse(std::str::from_utf8(&typo).expect("ascii")).is_err() {
                    caught += 1;
                }
            }
        }
        // Every single-character typo but the 0-for-Z one in each place.
        assert!(caught * 100 / tried >= 96, "{caught} of {tried}");
        assert_eq!(PartyCode::parse("ABC").err(), Some(LinkError::NotACode("ABC".into())));
        assert!(PartyCode::parse("UUUU-UUUU").is_err(), "U is not in the alphabet");
    }
}
