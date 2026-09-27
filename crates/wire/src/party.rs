//! The party across the boundary (ADR-0096).
//!
//! Everything a phone and the party host need to agree on byte for byte: a
//! reader's key, a box sealed for one partner and opened by them, the code two
//! readers meet by and its QR, and a partner's landscape drawn from what they
//! shared. The phone calls these through C and the host through WASM, and
//! `the_c_and_wasm_boundaries_return_identical_bytes` holds the two together.

use brain_core::ids::ConceptId;
use brain_core::projection::Temperature;
use brain_core::session::Session;
use brain_link::party::{self, PartyCode};
use brain_link::qr::Qr;
use brain_link::{from_base64, to_base64, to_hex};
use serde::{Deserialize, Serialize};

use crate::link::{key, sealing_nonce};
use crate::{at, encode};

/// A reader's party key, from its secret. `{"public": hex, "fingerprint":
/// "1234 5678 9012"}`.
///
/// The secret is 32 random bytes the phone made once and keeps; the host is
/// only ever told the public half.
pub fn party_key(secret_hex: &str) -> Result<String, String> {
    let public = party::public_of(&key("party secret", secret_hex)?);
    encode(&KeyDto { public: to_hex(&public), fingerprint: party::fingerprint(&public) })
}

/// Seals `text` - what `brain_wire::shared` answered - for one partner.
/// `{"sealed": base64}`. `nonce_hex` must be 24 fresh random bytes every time.
pub fn party_seal(
    secret_hex: &str,
    their_public_hex: &str,
    nonce_hex: &str,
    text: &str,
) -> Result<String, String> {
    let sealed = party::seal_for(
        &key("party secret", secret_hex)?,
        &key("partner's public key", their_public_hex)?,
        &sealing_nonce(nonce_hex)?,
        text.as_bytes(),
    )
    .map_err(|e| e.to_string())?;
    encode(&SealedDto { sealed: to_base64(&sealed) })
}

/// Opens a box a partner sealed for this reader, answering what they sealed
/// exactly - JSON already, so it is not wrapped again.
pub fn party_open(
    secret_hex: &str,
    their_public_hex: &str,
    sealed_base64: &str,
) -> Result<String, String> {
    let sealed = from_base64(sealed_base64).map_err(|e| e.to_string())?;
    let plain = party::open_from(
        &key("party secret", secret_hex)?,
        &key("partner's public key", their_public_hex)?,
        &sealed,
    )
    .map_err(|e| e.to_string())?;
    String::from_utf8(plain).map_err(|_| "the box opened but is not text".to_owned())
}

/// A code as somebody typed it, read. `{"code": "7K2M9QXD", "shown":
/// "7K2M-9QXD"}`, or an error that says whether it was the wrong shape or a
/// typo.
pub fn party_code(typed: &str) -> Result<String, String> {
    let code = PartyCode::parse(typed).map_err(|e| e.to_string())?;
    encode(&CodeDto { code: code.as_str().to_owned(), shown: code.shown() })
}

/// A new code from five random bytes: the host's, when somebody asks for one.
pub fn party_code_mint(random_hex: &str) -> Result<String, String> {
    let bytes =
        brain_link::from_hex::<5>("random bytes", random_hex).map_err(|e| e.to_string())?;
    let code = PartyCode::mint(&bytes);
    encode(&CodeDto { code: code.as_str().to_owned(), shown: code.shown() })
}

/// A QR code for `text`. `{"size": n, "rows": ["1010…", …]}`, `1` dark, top
/// to bottom. A surface draws it square by square with a four-module quiet
/// zone round it.
pub fn qr(text: &str) -> Result<String, String> {
    let code = Qr::encode(text.as_bytes()).map_err(|e| e.to_string())?;
    encode(&QrDto { size: code.size(), rows: code.rows() })
}

/// A partner's landscape, from the payload they shared (ADR-0096), seen in
/// this reader's light: `brain_scene`'s shape, with no lanterns, no clouds,
/// and at `shape` every tree's `stage` null - no temperature travelled, so
/// none is drawn.
pub fn partner_scene(
    session: &Session,
    shared_json: &str,
    now_ms: f64,
    utc_offset_minutes: i16,
) -> Result<String, String> {
    let shared: Option<SharedInDto> = serde_json::from_str(shared_json)
        .map_err(|e| format!("that is not a shared payload: {e}"))?;
    let Some(shared) = shared else {
        return encode(&Option::<()>::None);
    };
    let met: Vec<(ConceptId, Option<Temperature>)> = shared
        .concepts
        .into_iter()
        .map(|one| {
            (ConceptId::new(one.id), if shared.grain == "warmth" { one.state } else { None })
        })
        .collect();
    let ids: Vec<ConceptId> = met.iter().map(|(c, _)| c.clone()).collect();
    let now = at(now_ms);
    let scene = brain_core::scene::partner(
        &met,
        &brain_core::scene::partner_paths(session, &ids),
        brain_core::season::term_at(now.instant()),
        brain_core::scene::light_at(now, utc_offset_minutes),
    );
    crate::scene_json(&scene)
}

#[derive(Serialize)]
struct KeyDto {
    public: String,
    fingerprint: String,
}

#[derive(Serialize)]
struct SealedDto {
    sealed: String,
}

#[derive(Serialize)]
struct CodeDto {
    code: String,
    shown: String,
}

#[derive(Serialize)]
struct QrDto {
    size: usize,
    rows: Vec<String>,
}

/// `brain_wire::shared`'s answer, read back on the partner's side.
#[derive(Deserialize)]
struct SharedInDto {
    grain: String,
    concepts: Vec<SharedConceptInDto>,
}

#[derive(Deserialize)]
struct SharedConceptInDto {
    id: String,
    /// Absent at `shape`.
    #[serde(default)]
    state: Option<Temperature>,
}
