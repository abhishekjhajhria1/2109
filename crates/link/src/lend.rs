//! A connector's copy, sealed so that the host keeping it cannot read it
//! (ADR-0089 §5).
//!
//! An AI app on a reader's phone can only reach a server, and the reader's log
//! lives on the phone. So the phone publishes a copy of what a connector lends
//! (`connect.rs` in the core decides what that is), and a host keeps it until
//! the app asks. This module is every part of that which has to be right
//! whichever side runs it: the phone seals through the C boundary, and the
//! host opens through the WASM one.
//!
//! # One secret, and the host never keeps it
//!
//! Turning a connector on mints 32 random bytes **on the phone**. They are the
//! last part of the address the reader pastes into their AI app, and from them
//! come two values that cannot be turned back into the secret:
//!
//! - the **slot** - where the copy is filed;
//! - the **key** - what seals it (XChaCha20-Poly1305).
//!
//! Both through HKDF-SHA256 with different labels, so knowing where a copy is
//! filed says nothing about how to open it. The host stores `slot -> sealed
//! bytes` and nothing else about the secret. It meets the secret only inside a
//! request from the app, derives the key, opens the copy, answers, and keeps
//! none of it; a copy of the whole store is unreadable without the addresses,
//! which live only on the phone and in the reader's app.
//!
//! # Writing needs a second secret
//!
//! The address lets an app **read**. If it also let one write, anybody the
//! reader gave it to could replace what the reader's assistant is told about
//! them. So the phone keeps a second secret that never leaves it except to
//! publish, and the host keeps only [`write_proof`] of it: the first publish to
//! a slot records the proof, and every later one - and the delete that closes
//! the connector - has to match it.

use crate::{LinkError, KEY_LEN, NONCE_LEN};
use chacha20poly1305::aead::{AeadInPlace, KeyInit};
use chacha20poly1305::{XChaCha20Poly1305, XNonce};
use hkdf::Hkdf;
use sha2::{Digest, Sha256};

/// The construction, in every label. A v2 renames it, so a copy sealed by one
/// version fails to open under the other rather than opening as the wrong
/// thing.
const LEND: &[u8] = b"11x/lend/v1";

/// The two things one connector secret gives: where its copy is filed, and
/// what seals it.
pub struct Lent {
    slot: [u8; KEY_LEN],
    key: [u8; KEY_LEN],
}

impl Lent {
    /// Derives the slot and the key from a connector's secret.
    pub fn from_secret(secret: &[u8; KEY_LEN]) -> Result<Self, LinkError> {
        let hkdf = Hkdf::<Sha256>::new(Some(LEND), secret);
        let derive = |label: &[u8]| -> Result<[u8; KEY_LEN], LinkError> {
            let mut out = [0u8; KEY_LEN];
            hkdf.expand(label, &mut out).map_err(|_| LinkError::WrongLength {
                what: "derived key",
                expected: KEY_LEN,
                found: 0,
            })?;
            Ok(out)
        };
        Ok(Self { slot: derive(b"slot")?, key: derive(b"key")? })
    }

    /// Where this connector's copy is filed. Safe to show the host: it cannot
    /// be turned back into the secret or into the key.
    pub fn slot(&self) -> [u8; KEY_LEN] {
        self.slot
    }

    fn cipher(&self) -> XChaCha20Poly1305 {
        XChaCha20Poly1305::new((&self.key).into())
    }

    /// Seals a copy: the nonce, then the ciphertext and its tag.
    ///
    /// The slot is bound in as associated data, so a copy moved to another
    /// slot on the host refuses to open there rather than being read as that
    /// connector's. `nonce` must be fresh random bytes every time.
    pub fn seal(
        &self,
        nonce: &[u8; NONCE_LEN],
        plaintext: &[u8],
    ) -> Result<Vec<u8>, LinkError> {
        let mut body = plaintext.to_vec();
        self.cipher()
            .encrypt_in_place(XNonce::from_slice(nonce), &self.slot, &mut body)
            .map_err(|_| LinkError::TooLong)?;
        let mut out = Vec::with_capacity(NONCE_LEN + body.len());
        out.extend_from_slice(nonce);
        out.extend_from_slice(&body);
        Ok(out)
    }

    /// Opens a copy, or refuses it whole.
    pub fn open(&self, sealed: &[u8]) -> Result<Vec<u8>, LinkError> {
        if sealed.len() < NONCE_LEN {
            return Err(LinkError::DidNotOpen);
        }
        let (nonce, body) = sealed.split_at(NONCE_LEN);
        let mut plain = body.to_vec();
        self.cipher()
            .decrypt_in_place(XNonce::from_slice(nonce), &self.slot, &mut plain)
            .map_err(|_| LinkError::DidNotOpen)?;
        Ok(plain)
    }
}

/// What the host keeps to recognise the phone's later writes to a slot.
///
/// A hash, so a copy of the host's store cannot be used to write either.
pub fn write_proof(write_secret: &[u8; KEY_LEN]) -> [u8; KEY_LEN] {
    let mut hash = Sha256::new();
    hash.update(LEND);
    hash.update(b"write");
    hash.update(write_secret);
    hash.finalize().into()
}

#[cfg(test)]
mod tests {
    use super::*;

    const SECRET: [u8; KEY_LEN] = [7; KEY_LEN];
    const NONCE: [u8; NONCE_LEN] = [9; NONCE_LEN];

    #[test]
    fn a_sealed_copy_opens_with_its_own_secret() {
        let lent = Lent::from_secret(&SECRET).expect("derives");
        let sealed = lent.seal(&NONCE, b"what was studied").expect("seals");
        assert_eq!(lent.open(&sealed).expect("opens"), b"what was studied");
    }

    #[test]
    fn a_copy_does_not_open_under_another_secret() {
        let sealed = Lent::from_secret(&SECRET).expect("d").seal(&NONCE, b"x").expect("s");
        let other = Lent::from_secret(&[8; KEY_LEN]).expect("d");
        assert_eq!(other.open(&sealed), Err(LinkError::DidNotOpen));
    }

    #[test]
    fn a_copy_that_was_touched_does_not_open() {
        let lent = Lent::from_secret(&SECRET).expect("d");
        let mut sealed = lent.seal(&NONCE, b"what was studied").expect("s");
        let last = sealed.len() - 1;
        sealed[last] ^= 1;
        assert_eq!(lent.open(&sealed), Err(LinkError::DidNotOpen));
    }

    #[test]
    fn the_slot_says_nothing_about_the_key_or_the_secret() {
        let lent = Lent::from_secret(&SECRET).expect("d");
        assert_ne!(
            lent.slot(),
            SECRET,
            "a slot that was the secret would hand the host the key"
        );
        assert_ne!(
            lent.slot(),
            lent.key,
            "and the slot is shown to the host, the key never is"
        );
        assert_eq!(
            lent.slot(),
            Lent::from_secret(&SECRET).expect("d").slot(),
            "the same secret always files the copy in the same place"
        );
    }

    #[test]
    fn a_proof_is_not_the_secret_it_proves() {
        let secret = [3; KEY_LEN];
        assert_ne!(write_proof(&secret), secret);
        assert_eq!(write_proof(&secret), write_proof(&secret));
        assert_ne!(write_proof(&secret), write_proof(&[4; KEY_LEN]));
    }
}
