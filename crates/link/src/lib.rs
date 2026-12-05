//! Two of one reader's devices, talking on the same network (ADR-0069).
//!
//! A browser extension cannot listen on a socket and cannot discover anything
//! on a network, and a phone cannot be reached from the internet. So one device
//! listens - a phone, always, when a browser is one of the two - the other
//! calls, and this crate is every part of that conversation that has to be
//! right whichever surface holds the socket. Since link v2 the caller may be
//! another phone as well as a browser: nothing here knows which.
//!
//! - **Where** - [`Whereabouts`]: an eight-character code carrying the
//!   listener's address, typed once into the caller, with a check that catches
//!   most typos. [`pick_address`] chooses which of the listener's addresses it
//!   carries.
//! - **Who** - pairing by numeric comparison. Both screens show six digits that
//!   only match when nobody sat in the middle, and each side pins the other's
//!   key. Accepting ops from an unpaired device is an injection into somebody's
//!   knowledge log (ADR-0012), so nothing is exchanged before this.
//! - **Sealed** - [`Channel`]: every exchange after pairing is encrypted and
//!   authenticated to the pinned keys, one key per direction, and every answer
//!   is bound to the one call it answers, so an old answer replayed on the
//!   network opens for nothing.
//!
//! **Pure.** No clock, no randomness, no I/O. Secrets and nonces arrive from
//! the surface's own CSPRNG, for the same reason op ids do (ADR-0005), which
//! also makes every function here a plain input-to-output test.

#![cfg_attr(
    not(test),
    deny(
        clippy::unwrap_used,
        clippy::expect_used,
        clippy::panic,
        clippy::todo,
        clippy::unimplemented
    )
)]

pub mod lend;
pub mod party;
pub mod qr;

use chacha20poly1305::aead::{AeadInPlace, KeyInit};
use chacha20poly1305::{XChaCha20Poly1305, XNonce};
use hkdf::Hkdf;
use sha2::{Digest, Sha256};
use std::fmt;
use x25519_dalek::{PublicKey, StaticSecret};

/// Bytes in a secret key, a public key, and a pairing nonce.
pub const KEY_LEN: usize = 32;

/// Bytes in a sealing nonce (XChaCha20).
///
/// 24 rather than 12 so a nonce can simply be random on every message. With a
/// 12-byte nonce two devices would need a shared counter to be safe, and a
/// counter is state that a service worker killed every thirty seconds loses.
pub const NONCE_LEN: usize = 24;

/// The first port the phone tries.
///
/// Unassigned by IANA, above the range operating systems hand out for outgoing
/// connections on Windows, and not a port anything common on a home network
/// uses. [`PORT_SLOTS`] more follow it for when one is taken.
pub const PORT_BASE: u16 = 47_310;

/// How many ports the phone may try, and the code can carry.
pub const PORT_SLOTS: u8 = 8;

/// The protocol, in every pairing label below: the code's check bits, the
/// commitment, the digits, and the salt the two channel keys are derived with.
///
/// **Still `v1` in link v2, on purpose.** Nothing about pairing changed, and
/// renaming this would change every code, every six digits and both keys of
/// every device already paired - a browser paired in September would have to
/// pair again for no reason it could see. What v2 changed is what an exchange
/// is bound to, and that has its own label, [`EXCHANGE`], so a v1 message
/// still fails loudly on a v2 device: it does not open.
const PROTOCOL: &[u8] = b"constellation/link/v1";

/// What every sealed exchange is bound to, as associated data and nowhere else.
///
/// A call is bound to `EXCHANGE/call`; an answer to `EXCHANGE/answer` and the
/// nonce of the call it answers. Under v1 both were bound to [`PROTOCOL`]
/// alone, so any answer the listener ever sealed opened for any later call,
/// and one replayed on the same Wi-Fi made the caller move its cursor past ops
/// the listener had never been sent.
const EXCHANGE: &[u8] = b"constellation/link/v2/exchange";

/// What went wrong.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum LinkError {
    /// A value that should have been hex was not.
    NotHex(&'static str),
    /// A value that should have been base64 was not.
    NotBase64,
    /// A key or nonce of the wrong size.
    WrongLength {
        /// What it was meant to be.
        what: &'static str,
        /// How many bytes it should have had.
        expected: usize,
        /// How many it had.
        found: usize,
    },
    /// An address that is not a dotted IPv4 address.
    NotAnAddress(String),
    /// A code with the wrong characters or the wrong number of them.
    NotACode(String),
    /// A code whose check does not match: almost always one mistyped character.
    Typo,
    /// A public key that would give an all-zero shared secret. Only ever sent on
    /// purpose, by something trying to force a known key.
    WeakKey,
    /// A sealed message that did not open: tampered with, sealed for the other
    /// direction, or from a device this one is not paired with.
    DidNotOpen,
    /// A message too long to seal.
    TooLong,
}

impl fmt::Display for LinkError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            LinkError::NotHex(what) => write!(f, "the {what} is not hex"),
            LinkError::NotBase64 => write!(f, "the sealed message is not base64"),
            LinkError::WrongLength { what, expected, found } => {
                write!(f, "the {what} should be {expected} bytes and is {found}")
            }
            LinkError::NotAnAddress(host) => {
                write!(f, "{host:?} is not an IPv4 address like 192.168.1.20")
            }
            LinkError::NotACode(why) => write!(f, "that is not a device's code: {why}"),
            LinkError::Typo => {
                write!(f, "that code has a typo in it - check it against the other device")
            }
            LinkError::WeakKey => {
                write!(f, "the other device offered a key that cannot be used")
            }
            LinkError::DidNotOpen => write!(
                f,
                "a message did not open: it was changed on the way, or it is from a device \
                 this one is not paired with"
            ),
            LinkError::TooLong => write!(f, "the message is too long to seal"),
        }
    }
}

impl std::error::Error for LinkError {}

// ---- where the phone is ------------------------------------------------------

/// Crockford's base32: no I, L, O or U, so nothing typed can be two letters.
const ALPHABET: &[u8; 32] = b"0123456789ABCDEFGHJKMNPQRSTVWXYZ";

/// Where the phone is listening, as a code a person can type.
///
/// Forty bits in eight characters: the IPv4 address, which of the
/// [`PORT_SLOTS`] ports it bound, and a five-bit check. The check catches all
/// but one in thirty-two mistypes, which turns "it just does not connect" into
/// "that code has a typo in it" - the difference between a person retyping it
/// and a person giving up.
///
/// **Carries no secret.** Anyone who sees the code knows an address on their own
/// network, which they could find anyway. Trust comes from pairing, not from
/// this.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Whereabouts {
    /// The phone's IPv4 address on the local network.
    pub ip: [u8; 4],
    /// Which port, counted from [`PORT_BASE`].
    pub slot: u8,
}

impl Whereabouts {
    /// From a dotted address and a port slot.
    pub fn new(host: &str, slot: u8) -> Result<Self, LinkError> {
        if slot >= PORT_SLOTS {
            return Err(LinkError::NotACode(format!("port slot {slot} is past the last one")));
        }
        let parts: Vec<&str> = host.trim().split('.').collect();
        let mut ip = [0u8; 4];
        if parts.len() != 4 {
            return Err(LinkError::NotAnAddress(host.to_owned()));
        }
        for (byte, part) in ip.iter_mut().zip(&parts) {
            // `u8::from_str` accepts "+1" and "01"; an address does not.
            let plain = !part.is_empty()
                && part.len() <= 3
                && part.bytes().all(|b| b.is_ascii_digit())
                && (part.len() == 1 || !part.starts_with('0'));
            *byte = match (plain, part.parse::<u8>()) {
                (true, Ok(value)) => value,
                _ => return Err(LinkError::NotAnAddress(host.to_owned())),
            };
        }
        Ok(Self { ip, slot })
    }

    /// The dotted address.
    pub fn host(&self) -> String {
        let [a, b, c, d] = self.ip;
        format!("{a}.{b}.{c}.{d}")
    }

    /// The port.
    pub fn port(&self) -> u16 {
        PORT_BASE + u16::from(self.slot)
    }

    /// The code, as the phone shows it: `XXXX-XXXX`.
    pub fn code(&self) -> String {
        let bits = (u64::from(u32::from_be_bytes(self.ip)) << 8)
            | (u64::from(self.slot) << 5)
            | u64::from(check(self.ip, self.slot));

        let mut out = String::with_capacity(9);
        for index in 0..8 {
            if index == 4 {
                out.push('-');
            }
            let shift = 35 - index * 5;
            out.push(char::from(ALPHABET[((bits >> shift) & 31) as usize]));
        }
        out
    }

    /// Reads a code back, forgiving what people actually type.
    ///
    /// Case, spaces and hyphens do not matter, and O, I and L are read as the
    /// digits they are mistaken for - the reason Crockford's alphabet leaves
    /// them out.
    pub fn parse(code: &str) -> Result<Self, LinkError> {
        let mut bits: u64 = 0;
        let mut count = 0;
        for c in code.chars() {
            if c == '-' || c.is_whitespace() {
                continue;
            }
            let c = match c.to_ascii_uppercase() {
                'O' => '0',
                'I' | 'L' => '1',
                other => other,
            };
            let Some(value) = ALPHABET.iter().position(|&a| char::from(a) == c) else {
                return Err(LinkError::NotACode(format!("{c:?} is not a character codes use")));
            };
            count += 1;
            if count > 8 {
                return Err(LinkError::NotACode(
                    "it is longer than eight characters".to_owned(),
                ));
            }
            bits = (bits << 5) | value as u64;
        }
        if count < 8 {
            return Err(LinkError::NotACode(format!("it has {count} characters, not eight")));
        }

        let ip = ((bits >> 8) as u32).to_be_bytes();
        let slot = ((bits >> 5) & 7) as u8;
        if (bits & 31) as u8 != check(ip, slot) {
            return Err(LinkError::Typo);
        }
        Ok(Self { ip, slot })
    }
}

/// Five bits of SHA-256 over the address and slot.
fn check(ip: [u8; 4], slot: u8) -> u8 {
    let digest = Sha256::new()
        .chain_update(PROTOCOL)
        .chain_update(b"/where")
        .chain_update(ip)
        .chain_update([slot])
        .finalize();
    digest[0] >> 3
}

// ---- which address the code carries --------------------------------------------

/// Interfaces whose address the code never carries: the carrier's data
/// connection (`rmnet`, `ccmni`, `pdp`, `wwan`, `ppp`), its IPv6-to-IPv4
/// shims (`v4-`, `clat`), VPN tunnels (`tun`), and placeholders (`dummy`).
///
/// A phone on mobile data often holds a `10.x` address on one of these, which
/// looks private and is the carrier's: a code carrying it points the other
/// device at a network it is not on, and "it just does not connect" is all
/// the reader ever learns.
const NEVER: &[&str] = &["rmnet", "ccmni", "pdp", "ppp", "tun", "v4-", "clat", "dummy", "wwan"];

/// The phone's own hotspot. First, because a phone sharing its hotspot is
/// usually sharing it with the very device that is about to call.
const HOTSPOT: &[&str] = &["ap", "swlan", "softap", "bridge"];

/// Wi-Fi and wired networks the device joined.
const JOINED: &[&str] = &["wlan", "eth", "en"];

/// Wi-Fi Direct and USB tethering: a network, but rarely the one meant.
const TETHERED: &[&str] = &["p2p", "rndis", "usb"];

/// Which of this device's IPv4 addresses its code should carry, given every
/// interface's name and address. `None` when no address is one another device
/// on the same network could reach.
///
/// **Never** loopback, an address outside the private ranges (public,
/// carrier-grade NAT, unspecified), or an interface in [`NEVER`]. Of the rest:
/// the hotspot ([`HOTSPOT`]), then networks joined ([`JOINED`]), then
/// tethering ([`TETHERED`]), then any interface not named here - and a
/// link-local `169.254` address last of all, whatever it is on, because it
/// means the network handed out no address. Within one of those, `192.168`
/// before `172.16` before `10`, the order home routers, offices and carriers
/// use them in. A tie goes to whichever was listed first.
///
/// Here rather than in the surface because the same choice has to come out of
/// every surface that listens, and an interface name is a fact about Android
/// that Dart has no business ranking.
pub fn pick_address(candidates: &[(&str, [u8; 4])]) -> Option<[u8; 4]> {
    candidates
        .iter()
        .enumerate()
        .filter_map(|(index, (name, ip))| {
            address_rank(name, *ip).map(|rank| (rank, index, *ip))
        })
        .min()
        .map(|(_, _, ip)| ip)
}

/// Lower is shown first; `None` is never shown. (link-local, interface, range).
fn address_rank(name: &str, ip: [u8; 4]) -> Option<(bool, u8, u8)> {
    let name = name.trim().to_ascii_lowercase();
    let named = |prefixes: &[&str]| prefixes.iter().any(|prefix| name.starts_with(prefix));
    if named(NEVER) {
        return None;
    }
    let range = match ip {
        [192, 168, _, _] => 0,
        [172, second, _, _] if (16..=31).contains(&second) => 1,
        [10, _, _, _] => 2,
        [169, 254, _, _] => 3,
        // Loopback, public, carrier-grade NAT (100.64/10), unspecified.
        _ => return None,
    };
    let interface = if named(HOTSPOT) {
        0
    } else if named(JOINED) {
        1
    } else if named(TETHERED) {
        2
    } else {
        3
    };
    Some((range == 3, interface, range))
}

// ---- who is calling ------------------------------------------------------------

/// A device's long-lived key.
///
/// Made from 32 bytes the surface drew from its CSPRNG, once, and kept on the
/// device. Never in the op log: the log is exported and synced, and a secret in
/// it would be a secret in every backup.
pub struct Secret(StaticSecret);

impl Secret {
    /// From the bytes the surface generated.
    pub fn from_bytes(bytes: [u8; KEY_LEN]) -> Self {
        Self(StaticSecret::from(bytes))
    }

    /// The public half, which is what the other device pins.
    pub fn public(&self) -> [u8; KEY_LEN] {
        PublicKey::from(&self.0).to_bytes()
    }
}

impl fmt::Debug for Secret {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        // A secret that prints is a secret in a crash log.
        f.write_str("Secret(..)")
    }
}

/// What the phone commits to before it sees the browser's nonce.
///
/// Numeric comparison, the construction Bluetooth LE Secure Connections pairs
/// with. The phone (the listener) sends this first; the browser (the caller)
/// then reveals its nonce; only then does the phone reveal the one committed
/// to. Somebody in the middle has to fix both halves before learning the
/// phone's nonce, so they can make the two screens agree with a chance of one
/// in a million - and every attempt shows a person two different numbers.
pub fn commitment(
    listener_public: &[u8; KEY_LEN],
    caller_public: &[u8; KEY_LEN],
    listener_nonce: &[u8; KEY_LEN],
) -> [u8; KEY_LEN] {
    Sha256::new()
        .chain_update(PROTOCOL)
        .chain_update(b"/commit")
        .chain_update(listener_public)
        .chain_update(caller_public)
        .chain_update(listener_nonce)
        .finalize()
        .into()
}

/// The six digits both screens show, as a number below a million.
///
/// Every input is fixed-length, so no two different sets of inputs can be
/// concatenated into the same bytes.
pub fn digits(
    caller_public: &[u8; KEY_LEN],
    listener_public: &[u8; KEY_LEN],
    caller_nonce: &[u8; KEY_LEN],
    listener_nonce: &[u8; KEY_LEN],
) -> u32 {
    let digest = Sha256::new()
        .chain_update(PROTOCOL)
        .chain_update(b"/digits")
        .chain_update(caller_public)
        .chain_update(listener_public)
        .chain_update(caller_nonce)
        .chain_update(listener_nonce)
        .finalize();
    // Four bytes modulo a million: a bias below one part in four thousand, which
    // buys an attacker nothing they could use.
    u32::from_be_bytes([digest[0], digest[1], digest[2], digest[3]]) % 1_000_000
}

/// Six digits as a person reads them aloud: `042 917`.
pub fn say_digits(n: u32) -> String {
    let n = n % 1_000_000;
    format!("{:03} {:03}", n / 1000, n % 1000)
}

// ---- sealed --------------------------------------------------------------------

/// Which way a message is going.
///
/// Each direction has its own key, so a call captured on the network cannot
/// be sent back to its caller dressed as an answer. Private since link v2: the
/// four methods on [`Channel`] name the direction for the surface, so no
/// surface can seal a call with the answer's key.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Direction {
    /// From the caller to the listener.
    ToListener,
    /// From the listener back to the caller.
    ToCaller,
}

/// The two keys a paired caller and listener share.
pub struct Channel {
    to_listener: [u8; KEY_LEN],
    to_caller: [u8; KEY_LEN],
}

impl fmt::Debug for Channel {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("Channel(..)")
    }
}

impl Channel {
    /// The calling device's side, talking to a pinned listener.
    pub fn caller(mine: &Secret, listener_public: &[u8; KEY_LEN]) -> Result<Self, LinkError> {
        Self::derive(mine, listener_public, &mine.public(), listener_public)
    }

    /// The listening device's side, answering a pinned caller.
    pub fn listener(mine: &Secret, caller_public: &[u8; KEY_LEN]) -> Result<Self, LinkError> {
        Self::derive(mine, caller_public, caller_public, &mine.public())
    }

    fn derive(
        mine: &Secret,
        theirs: &[u8; KEY_LEN],
        caller_public: &[u8; KEY_LEN],
        listener_public: &[u8; KEY_LEN],
    ) -> Result<Self, LinkError> {
        let shared = mine.0.diffie_hellman(&PublicKey::from(*theirs));
        if !shared.was_contributory() {
            return Err(LinkError::WeakKey);
        }

        // HKDF (RFC 5869). Both public keys go into every key, so a key agreed
        // with one device can never be the key for another.
        let hkdf = Hkdf::<Sha256>::new(Some(PROTOCOL), shared.as_bytes());
        let key = |label: &[u8]| -> Result<[u8; KEY_LEN], LinkError> {
            let mut out = [0u8; KEY_LEN];
            hkdf.expand_multi_info(&[label, caller_public, listener_public], &mut out)
                .map_err(|_| LinkError::WrongLength {
                    what: "derived key",
                    expected: KEY_LEN,
                    found: 0,
                })?;
            Ok(out)
        };

        Ok(Self { to_listener: key(b"to-listener")?, to_caller: key(b"to-caller")? })
    }

    fn cipher(&self, direction: Direction) -> XChaCha20Poly1305 {
        let key = match direction {
            Direction::ToListener => &self.to_listener,
            Direction::ToCaller => &self.to_caller,
        };
        XChaCha20Poly1305::new(key.into())
    }

    /// Seals a call for the listener: the nonce, then the ciphertext and its
    /// tag.
    ///
    /// `nonce` must be fresh random bytes for every call. Nothing here can
    /// check that, which is why it is a parameter a surface has to think about
    /// rather than a default it can forget. It is also what the answer will be
    /// bound to, so the caller keeps it until the answer arrives.
    pub fn seal_call(
        &self,
        nonce: &[u8; NONCE_LEN],
        plaintext: &[u8],
    ) -> Result<Vec<u8>, LinkError> {
        self.seal(Direction::ToListener, nonce, &call_ad(), plaintext)
    }

    /// Opens a call on the listener, or refuses it whole. Returns the call's
    /// nonce with what it carried: the answer has to be sealed to that nonce.
    pub fn open_call(&self, sealed: &[u8]) -> Result<([u8; NONCE_LEN], Vec<u8>), LinkError> {
        let plain = self.open(Direction::ToListener, &call_ad(), sealed)?;
        let mut nonce = [0u8; NONCE_LEN];
        // `open` refused anything shorter than a nonce, so this always fits.
        nonce.copy_from_slice(sealed.get(..NONCE_LEN).ok_or(LinkError::DidNotOpen)?);
        Ok((nonce, plain))
    }

    /// Seals the listener's answer to one call, bound to that call's nonce.
    ///
    /// `nonce` is this answer's own fresh nonce; `call_nonce` is the one
    /// [`Channel::open_call`] returned. An answer opens only for the call it
    /// answers, so one recorded on the network and replayed against a later
    /// call is refused rather than taken as that call's answer.
    pub fn seal_answer(
        &self,
        call_nonce: &[u8; NONCE_LEN],
        nonce: &[u8; NONCE_LEN],
        plaintext: &[u8],
    ) -> Result<Vec<u8>, LinkError> {
        self.seal(Direction::ToCaller, nonce, &answer_ad(call_nonce), plaintext)
    }

    /// Opens the answer to the call sealed with `call_nonce`, or refuses it
    /// whole - tampered with, from a device this one is not paired with, or
    /// the answer to some other call.
    pub fn open_answer(
        &self,
        call_nonce: &[u8; NONCE_LEN],
        sealed: &[u8],
    ) -> Result<Vec<u8>, LinkError> {
        self.open(Direction::ToCaller, &answer_ad(call_nonce), sealed)
    }

    /// The nonce, then the ciphertext and its tag, bound to `ad`.
    fn seal(
        &self,
        direction: Direction,
        nonce: &[u8; NONCE_LEN],
        ad: &[u8],
        plaintext: &[u8],
    ) -> Result<Vec<u8>, LinkError> {
        let mut body = plaintext.to_vec();
        self.cipher(direction)
            .encrypt_in_place(XNonce::from_slice(nonce), ad, &mut body)
            .map_err(|_| LinkError::TooLong)?;
        let mut out = Vec::with_capacity(NONCE_LEN + body.len());
        out.extend_from_slice(nonce);
        out.extend_from_slice(&body);
        Ok(out)
    }

    /// Opens what [`Channel::seal`] sealed with the same `ad`, or refuses it whole.
    fn open(
        &self,
        direction: Direction,
        ad: &[u8],
        sealed: &[u8],
    ) -> Result<Vec<u8>, LinkError> {
        if sealed.len() < NONCE_LEN {
            return Err(LinkError::DidNotOpen);
        }
        let (nonce, body) = sealed.split_at(NONCE_LEN);
        let mut plain = body.to_vec();
        self.cipher(direction)
            .decrypt_in_place(XNonce::from_slice(nonce), ad, &mut plain)
            .map_err(|_| LinkError::DidNotOpen)?;
        Ok(plain)
    }
}

/// What a call is bound to.
fn call_ad() -> Vec<u8> {
    [EXCHANGE, b"/call"].concat()
}

/// What an answer is bound to: the call it answers.
fn answer_ad(call_nonce: &[u8; NONCE_LEN]) -> Vec<u8> {
    [EXCHANGE, b"/answer", call_nonce].concat()
}

// ---- text, for boundaries that only carry strings -----------------------------

/// Lower-case hex.
pub fn to_hex(bytes: &[u8]) -> String {
    const DIGITS: &[u8; 16] = b"0123456789abcdef";
    let mut out = String::with_capacity(bytes.len() * 2);
    for byte in bytes {
        out.push(char::from(DIGITS[usize::from(byte >> 4)]));
        out.push(char::from(DIGITS[usize::from(byte & 15)]));
    }
    out
}

/// Exactly `N` bytes from hex, naming what was being read when it is not.
pub fn from_hex<const N: usize>(what: &'static str, hex: &str) -> Result<[u8; N], LinkError> {
    let hex = hex.trim();
    if hex.len() != N * 2 {
        return Err(LinkError::WrongLength { what, expected: N, found: hex.len() / 2 });
    }
    let nibble = |c: u8| -> Result<u8, LinkError> {
        match c {
            b'0'..=b'9' => Ok(c - b'0'),
            b'a'..=b'f' => Ok(c - b'a' + 10),
            b'A'..=b'F' => Ok(c - b'A' + 10),
            _ => Err(LinkError::NotHex(what)),
        }
    };
    let mut out = [0u8; N];
    for (byte, pair) in out.iter_mut().zip(hex.as_bytes().chunks_exact(2)) {
        *byte = (nibble(pair[0])? << 4) | nibble(pair[1])?;
    }
    Ok(out)
}

const BASE64: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

/// Standard base64 with padding (RFC 4648 §4).
pub fn to_base64(bytes: &[u8]) -> String {
    let mut out = String::with_capacity(bytes.len().div_ceil(3) * 4);
    for chunk in bytes.chunks(3) {
        let b = [chunk[0], *chunk.get(1).unwrap_or(&0), *chunk.get(2).unwrap_or(&0)];
        let n = (u32::from(b[0]) << 16) | (u32::from(b[1]) << 8) | u32::from(b[2]);
        for index in 0..4 {
            if index <= chunk.len() {
                out.push(char::from(BASE64[((n >> (18 - 6 * index)) & 63) as usize]));
            } else {
                out.push('=');
            }
        }
    }
    out
}

/// Reads standard base64, refusing anything that is not exactly that.
pub fn from_base64(text: &str) -> Result<Vec<u8>, LinkError> {
    let text = text.trim().as_bytes();
    if text.len() % 4 != 0 {
        return Err(LinkError::NotBase64);
    }
    let value = |c: u8| BASE64.iter().position(|&b| b == c).map(|v| v as u32);

    let mut out = Vec::with_capacity(text.len() / 4 * 3);
    let blocks = text.len() / 4;
    for (index, block) in text.chunks_exact(4).enumerate() {
        let last = index + 1 == blocks;
        let padding = block.iter().rev().take_while(|&&c| c == b'=').count();
        if padding > 2 || (padding > 0 && !last) {
            return Err(LinkError::NotBase64);
        }
        let mut n = 0u32;
        for &c in &block[..4 - padding] {
            n = (n << 6) | value(c).ok_or(LinkError::NotBase64)?;
        }
        n <<= 6 * padding as u32;
        let bytes = n.to_be_bytes();
        out.extend_from_slice(&bytes[1..4 - padding]);
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn key(hex: &str) -> [u8; KEY_LEN] {
        from_hex("key", hex).expect("a 32-byte hex key")
    }

    // ---- the primitives are the published ones ----

    #[test]
    fn key_agreement_matches_rfc_7748() {
        // §6.1. If this fails, nothing else here means anything.
        let alice = Secret::from_bytes(key(
            "77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a",
        ));
        let bob = Secret::from_bytes(key(
            "5dab087e624a8a4b79e17f8b83800ee66f3bb1292618b6fd1c2f8b27ff88e0eb",
        ));

        assert_eq!(
            to_hex(&alice.public()),
            "8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98eaa9b4e6a"
        );
        assert_eq!(
            to_hex(&bob.public()),
            "de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e146f882b4f"
        );
        let shared = alice.0.diffie_hellman(&PublicKey::from(bob.public()));
        assert_eq!(
            to_hex(shared.as_bytes()),
            "4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742"
        );
    }

    #[test]
    fn base64_matches_rfc_4648() {
        for (plain, encoded) in [
            ("", ""),
            ("f", "Zg=="),
            ("fo", "Zm8="),
            ("foo", "Zm9v"),
            ("foob", "Zm9vYg=="),
            ("fooba", "Zm9vYmE="),
            ("foobar", "Zm9vYmFy"),
        ] {
            assert_eq!(to_base64(plain.as_bytes()), encoded);
            assert_eq!(from_base64(encoded).expect("decodes"), plain.as_bytes());
        }
    }

    #[test]
    fn base64_refuses_what_is_not_exactly_base64() {
        for bad in ["Zg=", "Z===", "Zg==Zm8=", "Zm9*", "Zm9vYg=a"] {
            assert_eq!(from_base64(bad), Err(LinkError::NotBase64), "{bad}");
        }
    }

    #[test]
    fn every_byte_value_survives_both_text_forms() {
        let bytes: Vec<u8> = (0..=255).collect();
        assert_eq!(from_base64(&to_base64(&bytes)).expect("decodes"), bytes);
        for len in 0..5 {
            assert_eq!(from_base64(&to_base64(&bytes[..len])).expect("decodes"), &bytes[..len]);
        }
        let array: [u8; 4] = from_hex("four", &to_hex(&[0, 127, 128, 255])).expect("hex");
        assert_eq!(array, [0, 127, 128, 255]);
    }

    #[test]
    fn hex_of_the_wrong_size_says_what_it_was_for() {
        let error = from_hex::<32>("phone's key", "abcd").expect_err("too short");
        assert_eq!(error.to_string(), "the phone's key should be 32 bytes and is 2");
        assert_eq!(from_hex::<2>("nonce", "zz00"), Err(LinkError::NotHex("nonce")));
    }

    // ---- where ----

    #[test]
    fn a_code_carries_the_address_and_port_and_reads_back() {
        for (host, slot) in
            [("192.168.1.20", 0), ("10.0.0.2", 7), ("172.31.255.254", 3), ("0.0.0.0", 0)]
        {
            let here = Whereabouts::new(host, slot).expect("an address");
            let code = here.code();
            assert_eq!(code.len(), 9, "{code}");
            assert_eq!(&code[4..5], "-");
            let back = Whereabouts::parse(&code).expect("reads back");
            assert_eq!(back, here);
            assert_eq!(back.host(), host);
            assert_eq!(back.port(), PORT_BASE + u16::from(slot));
        }
    }

    #[test]
    fn a_code_is_read_the_way_people_actually_type_it() {
        let here = Whereabouts::new("192.168.1.20", 2).expect("an address");
        let code = here.code();
        let sloppy = format!(
            " {} ",
            code.to_lowercase().replace('-', " ").replace('0', "o").replace('1', "l")
        );
        assert_eq!(Whereabouts::parse(&sloppy).expect("forgiving"), here);
    }

    #[test]
    fn a_mistyped_character_is_called_a_typo_rather_than_a_different_phone() {
        let here = Whereabouts::new("192.168.1.20", 2).expect("an address");
        let code = here.code();

        // Every substitution in the last character changes only the check, so
        // every one of them is caught.
        let mut caught = 0;
        let prefix = &code[..8];
        for &c in ALPHABET.iter() {
            let typed = format!("{prefix}{}", char::from(c));
            if typed == code {
                continue;
            }
            assert_eq!(Whereabouts::parse(&typed), Err(LinkError::Typo), "{typed}");
            caught += 1;
        }
        assert_eq!(caught, 31);
    }

    #[test]
    fn what_is_not_a_code_or_an_address_is_refused_by_name() {
        assert!(matches!(Whereabouts::parse("ABC"), Err(LinkError::NotACode(_))));
        assert!(matches!(Whereabouts::parse("ABCD-EFGH-J"), Err(LinkError::NotACode(_))));
        assert!(matches!(Whereabouts::parse("ABCD-EFGU"), Err(LinkError::NotACode(_))));
        for host in ["192.168.1", "192.168.1.256", "192.168.01.2", "a.b.c.d", "+1.2.3.4", ""] {
            assert!(
                matches!(Whereabouts::new(host, 0), Err(LinkError::NotAnAddress(_))),
                "{host}"
            );
        }
        assert!(Whereabouts::new("192.168.1.2", PORT_SLOTS).is_err());
    }

    // ---- who ----

    fn devices() -> (Secret, Secret) {
        (Secret::from_bytes([7; KEY_LEN]), Secret::from_bytes([42; KEY_LEN]))
    }

    #[test]
    fn both_screens_show_the_same_digits_when_nobody_is_in_the_middle() {
        let (browser, phone) = devices();
        let (caller_nonce, listener_nonce) = ([1; KEY_LEN], [2; KEY_LEN]);

        let promised = commitment(&phone.public(), &browser.public(), &listener_nonce);
        // The browser checks what the phone committed to once it is revealed.
        assert_eq!(commitment(&phone.public(), &browser.public(), &listener_nonce), promised);

        let on_browser =
            digits(&browser.public(), &phone.public(), &caller_nonce, &listener_nonce);
        let on_phone =
            digits(&browser.public(), &phone.public(), &caller_nonce, &listener_nonce);
        assert_eq!(on_browser, on_phone);
        assert!(on_browser < 1_000_000);
    }

    #[test]
    fn somebody_in_the_middle_puts_different_digits_on_the_two_screens() {
        let (browser, phone) = devices();
        let middle = Secret::from_bytes([99; KEY_LEN]);
        let (caller_nonce, listener_nonce) = ([1; KEY_LEN], [2; KEY_LEN]);

        // The browser believes the middle is the phone; the phone believes the
        // middle is the browser.
        let on_browser =
            digits(&browser.public(), &middle.public(), &caller_nonce, &listener_nonce);
        let on_phone =
            digits(&middle.public(), &phone.public(), &caller_nonce, &listener_nonce);
        assert_ne!(on_browser, on_phone);
    }

    #[test]
    fn a_nonce_other_than_the_one_committed_to_is_caught() {
        let (browser, phone) = devices();
        let promised = commitment(&phone.public(), &browser.public(), &[2; KEY_LEN]);
        assert_ne!(commitment(&phone.public(), &browser.public(), &[3; KEY_LEN]), promised);
    }

    #[test]
    fn digits_are_said_in_two_groups_of_three_with_their_zeros() {
        assert_eq!(say_digits(42_917), "042 917");
        assert_eq!(say_digits(7), "000 007");
        assert_eq!(say_digits(999_999), "999 999");
    }

    // ---- sealed ----

    #[test]
    fn a_request_sealed_by_the_browser_opens_on_the_phone_and_nowhere_else() {
        let (browser, phone) = devices();
        let calling = Channel::caller(&browser, &phone.public()).expect("keys");
        let answering = Channel::listener(&phone, &browser.public()).expect("keys");

        let sealed = calling.seal_call(&[5; NONCE_LEN], b"ops").expect("seals");
        let (call_nonce, plain) = answering.open_call(&sealed).expect("opens");
        assert_eq!(plain, b"ops");
        assert_eq!(call_nonce, [5; NONCE_LEN], "the call's own nonce, for its answer");

        // Sent back to its caller dressed as an answer, it does not open.
        assert_eq!(calling.open_answer(&call_nonce, &sealed), Err(LinkError::DidNotOpen));

        // Nor on a phone the browser never paired with.
        let stranger = Secret::from_bytes([13; KEY_LEN]);
        let elsewhere = Channel::listener(&stranger, &browser.public()).expect("keys");
        assert_eq!(elsewhere.open_call(&sealed), Err(LinkError::DidNotOpen));
    }

    #[test]
    fn a_reply_sealed_by_the_phone_opens_on_the_browser() {
        let (browser, phone) = devices();
        let calling = Channel::caller(&browser, &phone.public()).expect("keys");
        let answering = Channel::listener(&phone, &browser.public()).expect("keys");

        let call = calling.seal_call(&[5; NONCE_LEN], b"ops").expect("seals");
        let (call_nonce, _) = answering.open_call(&call).expect("opens");
        let sealed =
            answering.seal_answer(&call_nonce, &[6; NONCE_LEN], b"theirs").expect("seals");
        assert_eq!(calling.open_answer(&[5; NONCE_LEN], &sealed).expect("opens"), b"theirs");

        // An answer is not a call, on either device.
        assert_eq!(answering.open_call(&sealed), Err(LinkError::DidNotOpen));
        assert_eq!(calling.open_call(&sealed), Err(LinkError::DidNotOpen));
    }

    #[test]
    fn a_reply_opens_only_for_the_call_it_answers() {
        let (browser, phone) = devices();
        let calling = Channel::caller(&browser, &phone.public()).expect("keys");
        let answering = Channel::listener(&phone, &browser.public()).expect("keys");

        // The first call is answered; the answer is recorded by somebody on the
        // same Wi-Fi.
        let first = calling.seal_call(&[1; NONCE_LEN], b"ops after 0").expect("seals");
        let (first_nonce, _) = answering.open_call(&first).expect("opens");
        let recorded =
            answering.seal_answer(&first_nonce, &[2; NONCE_LEN], b"through 9").expect("seals");

        // The second call never reaches the phone; the recording is played back
        // in its place. Under v1 it opened, and the browser moved its cursor
        // past ops the phone was never sent.
        let second_nonce = [3; NONCE_LEN];
        let _second = calling.seal_call(&second_nonce, b"ops after 9").expect("seals");
        assert_eq!(calling.open_answer(&second_nonce, &recorded), Err(LinkError::DidNotOpen));

        // It still opens for the one call it answered, and only that one.
        assert_eq!(calling.open_answer(&first_nonce, &recorded).expect("opens"), b"through 9");
    }

    #[test]
    fn a_v1_message_does_not_open_on_a_v2_device() {
        // Loudly, as a refusal, rather than as a page that reads as empty.
        let (browser, phone) = devices();
        let calling = Channel::caller(&browser, &phone.public()).expect("keys");
        let answering = Channel::listener(&phone, &browser.public()).expect("keys");

        let v1_call = calling
            .seal(Direction::ToListener, &[5; NONCE_LEN], PROTOCOL, b"ops")
            .expect("seals");
        assert_eq!(answering.open_call(&v1_call), Err(LinkError::DidNotOpen));

        let v1_answer = answering
            .seal(Direction::ToCaller, &[6; NONCE_LEN], PROTOCOL, b"x")
            .expect("seals");
        assert_eq!(
            calling.open_answer(&[5; NONCE_LEN], &v1_answer),
            Err(LinkError::DidNotOpen)
        );
    }

    #[test]
    fn what_was_paired_before_v2_still_reads_and_keeps_its_keys() {
        // Pinned from the v1 construction, worked out independently of this
        // code. If `PROTOCOL` were renamed for v2, every code shown and every
        // browser already paired would break, and this is the test that says so.
        let here = Whereabouts::new("192.168.1.20", 2).expect("an address");
        assert_eq!(here.code(), "R2M0-252X");
        assert_eq!(
            to_hex(&commitment(&[1; KEY_LEN], &[2; KEY_LEN], &[3; KEY_LEN])),
            "4531bf7e8e6017993c6306b155b364938540870f4567361e4d27149f0925db59"
        );

        // RFC 7748's pair, the first as the caller: both directions' keys.
        let alice = Secret::from_bytes(key(
            "77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a",
        ));
        let bob = Secret::from_bytes(key(
            "5dab087e624a8a4b79e17f8b83800ee66f3bb1292618b6fd1c2f8b27ff88e0eb",
        ));
        let calling = Channel::caller(&alice, &bob.public()).expect("keys");
        let answering = Channel::listener(&bob, &alice.public()).expect("keys");
        for channel in [&calling, &answering] {
            assert_eq!(
                to_hex(&channel.to_listener),
                "f13a54a2a1f86b42af134afacc30cb9b2e6ac28c556e79268c752e1eb8c1d828"
            );
            assert_eq!(
                to_hex(&channel.to_caller),
                "a968e7a28b85d9805e2a326b2ee67a896f7cd4b89062f61781c0d9f5052cc7df"
            );
        }
    }

    #[test]
    fn one_changed_byte_and_the_whole_message_is_refused() {
        let (browser, phone) = devices();
        let calling = Channel::caller(&browser, &phone.public()).expect("keys");
        let answering = Channel::listener(&phone, &browser.public()).expect("keys");
        let sealed = calling.seal_call(&[5; NONCE_LEN], b"ops").expect("seals");
        let answer =
            answering.seal_answer(&[5; NONCE_LEN], &[6; NONCE_LEN], b"theirs").expect("seals");

        for index in 0..sealed.len() {
            let mut bent = sealed.clone();
            bent[index] ^= 1;
            assert_eq!(answering.open_call(&bent), Err(LinkError::DidNotOpen));
        }
        for index in 0..answer.len() {
            let mut bent = answer.clone();
            bent[index] ^= 1;
            assert_eq!(calling.open_answer(&[5; NONCE_LEN], &bent), Err(LinkError::DidNotOpen));
        }
        assert_eq!(answering.open_call(&sealed[..10]), Err(LinkError::DidNotOpen));
        assert_eq!(
            calling.open_answer(&[5; NONCE_LEN], &answer[..10]),
            Err(LinkError::DidNotOpen)
        );
    }

    // ---- which address ----

    #[test]
    fn the_hotspot_address_is_shown_before_the_carriers() {
        // A phone sharing its hotspot while on mobile data: the carrier's 10.x
        // looks private, and is listed first.
        assert_eq!(
            pick_address(&[("rmnet_data2", [10, 72, 18, 5]), ("swlan0", [192, 168, 43, 1])]),
            Some([192, 168, 43, 1])
        );
        assert_eq!(
            pick_address(&[("ccmni1", [10, 0, 0, 7]), ("ap0", [10, 41, 2, 1])]),
            Some([10, 41, 2, 1])
        );

        // The hotspot before a Wi-Fi network joined at the same time, then
        // joined before tethered, then anything unnamed, and link-local last
        // of all whatever it is on.
        assert_eq!(
            pick_address(&[("wlan0", [192, 168, 1, 20]), ("softap0", [10, 0, 0, 1])]),
            Some([10, 0, 0, 1])
        );
        assert_eq!(
            pick_address(&[("rndis0", [192, 168, 42, 129]), ("wlan0", [10, 1, 1, 9])]),
            Some([10, 1, 1, 9])
        );
        assert_eq!(
            pick_address(&[("oem_net7", [192, 168, 9, 9]), ("usb0", [172, 20, 0, 2])]),
            Some([172, 20, 0, 2])
        );
        assert_eq!(
            pick_address(&[("ap0", [169, 254, 7, 1]), ("oem_net7", [10, 9, 9, 9])]),
            Some([10, 9, 9, 9])
        );
        assert_eq!(pick_address(&[("wlan0", [169, 254, 7, 1])]), Some([169, 254, 7, 1]));

        // Within one kind: 192.168, then 172.16, then 10; a tie keeps the order
        // the surface listed them in.
        assert_eq!(
            pick_address(&[
                ("wlan1", [10, 0, 0, 2]),
                ("wlan0", [172, 16, 4, 2]),
                ("eth0", [192, 168, 0, 10]),
            ]),
            Some([192, 168, 0, 10])
        );
        assert_eq!(
            pick_address(&[("wlan0", [10, 0, 0, 2]), ("wlan1", [172, 31, 4, 2])]),
            Some([172, 31, 4, 2])
        );
        assert_eq!(
            pick_address(&[("wlan0", [192, 168, 1, 2]), ("wlan1", [192, 168, 1, 3])]),
            Some([192, 168, 1, 2])
        );
        assert_eq!(pick_address(&[("WLAN0", [192, 168, 1, 2])]), Some([192, 168, 1, 2]));
    }

    #[test]
    fn a_carrier_vpn_or_loopback_address_is_never_shown() {
        for name in [
            "rmnet0",
            "rmnet_data1",
            "ccmni0",
            "pdp0",
            "ppp0",
            "tun0",
            "v4-rmnet_data0",
            "clat4",
            "dummy0",
            "wwan0",
        ] {
            assert_eq!(pick_address(&[(name, [192, 168, 1, 20])]), None, "{name}");
            assert_eq!(pick_address(&[(name, [10, 20, 30, 40])]), None, "{name}");
        }
        for ip in [
            [127, 0, 0, 1],
            [8, 8, 8, 8],
            [100, 64, 1, 1],
            [0, 0, 0, 0],
            [172, 15, 0, 1],
            [172, 32, 0, 1],
            [192, 169, 0, 1],
            [224, 0, 0, 251],
        ] {
            assert_eq!(pick_address(&[("wlan0", ip)]), None, "{ip:?}");
        }
        assert_eq!(pick_address(&[("lo", [127, 0, 0, 1])]), None);
        assert_eq!(pick_address(&[]), None);

        // And never in preference to one that can be reached.
        assert_eq!(
            pick_address(&[
                ("tun0", [192, 168, 0, 1]),
                ("lo", [127, 0, 0, 1]),
                ("wlan0", [8, 8, 4, 4]),
                ("wlan0", [10, 0, 0, 5]),
            ]),
            Some([10, 0, 0, 5])
        );
    }

    #[test]
    fn a_key_that_forces_a_known_secret_is_refused() {
        let (browser, _) = devices();
        assert_eq!(Channel::caller(&browser, &[0; KEY_LEN]).err(), Some(LinkError::WeakKey));
    }

    #[test]
    fn a_secret_never_prints() {
        let (browser, phone) = devices();
        let channel = Channel::caller(&browser, &phone.public()).expect("keys");
        assert_eq!(format!("{browser:?} {channel:?}"), "Secret(..) Channel(..)");
    }
}
