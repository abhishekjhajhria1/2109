//! Your own key: the rails get a transport, and the core never holds it
//! (ADR-0070).
//!
//! ```text
//!   surface ─ which provider, which model ─> explain / capture_note ─> a request
//!                                                                          │
//!   surface ─ attaches the key, makes the call <────────────────────────────┘
//!      │
//!      └─ status + body ─> answer ─> checked words, and the tokens they cost
//! ```
//!
//! # No function here takes a key
//!
//! Nor does any boundary above this one. A request comes back saying *which
//! header* a key goes in and with what prefix, and the surface puts it there.
//! So a key cannot reach the op log, an archive export, an error message or a
//! panic through the core - because the core never had it. That is a property
//! of the signatures rather than of anybody's care, which is the only kind that
//! survives a year of other people's changes.
//!
//! # Two dialects cover almost everyone
//!
//! Anthropic's Messages API, and OpenAI's chat-completions shape - which OpenAI,
//! OpenRouter, Groq, xAI's Grok, a local Ollama and Google's Gemini (at its
//! `/v1beta/openai` address) all speak. A provider is therefore data rather than code: a
//! dialect, an address and a model name. [`providers`] is the list a surface
//! offers, kept here so the phone and the browser offer the same one.
//!
//! # What this refuses
//!
//! - **A key over plain http to anywhere but this machine or this network.** A
//!   local Ollama at `http://localhost:11434/v1` is fine; `http://` to a public
//!   host would put the key on the wire in the clear, and a surface has no way
//!   to know better, so the address is refused before a request exists.
//! - **An address with a name or password in it**, which is the classic way to
//!   make `https://api.openai.com@evil.example` read as one host and be another.
//! - **A reply that is not words of a usable length**, through
//!   `Proposed::check`, exactly as for anything else a model says.

use brain_core::brief::{Ask, Origin, Proposed, Refused, Untrusted};
use brain_core::ids::{CaptureId, ConceptId};
use brain_core::op::{AiPurpose, OpKind};
use brain_core::session::Session;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};

use crate::{at, encode, encode_op};

// ---- who a reader can bring a key from ----

/// How a provider expects to be spoken to.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
pub enum Dialect {
    /// Anthropic's Messages API.
    #[serde(rename = "anthropic")]
    Anthropic,
    /// OpenAI's chat completions, and everyone who copied it.
    #[serde(rename = "openai")]
    OpenAi,
}

/// One provider a surface can offer.
#[derive(Serialize)]
struct ProviderDto {
    id: &'static str,
    name: &'static str,
    dialect: Dialect,
    base_url: &'static str,
    /// Empty when there is no default worth guessing, and the reader types one.
    model: &'static str,
    /// Where a reader gets a key. Empty for "something else".
    key_at: &'static str,
    /// What a reader should know before choosing it, in one sentence.
    note: &'static str,
}

/// The providers offered, in the order offered.
///
/// **Gemini first, because its key is free and needs no card** - for a student,
/// the difference between trying this tonight and never trying it. The notes
/// say what each costs in the currency that matters, including the one that is
/// not money: Google's free tier may use what is sent to improve its models.
const PROVIDERS: &[ProviderDto] = &[
    ProviderDto {
        id: "gemini",
        name: "Google Gemini",
        dialect: Dialect::OpenAi,
        base_url: "https://generativelanguage.googleapis.com/v1beta/openai",
        model: "gemini-2.5-flash",
        key_at: "https://aistudio.google.com/apikey",
        note: "A free key with no card. On the free tier, Google may use what is sent \
               to improve its models.",
    },
    ProviderDto {
        id: "openrouter",
        name: "OpenRouter",
        dialect: Dialect::OpenAi,
        base_url: "https://openrouter.ai/api/v1",
        model: "openrouter/free",
        key_at: "https://openrouter.ai/keys",
        note: "One key for many models, some of them free. Free models are slowed at \
               busy hours and change without warning.",
    },
    ProviderDto {
        id: "anthropic",
        name: "Anthropic Claude",
        dialect: Dialect::Anthropic,
        base_url: "https://api.anthropic.com",
        model: "claude-haiku-4-5-20251001",
        key_at: "https://console.anthropic.com/settings/keys",
        note: "Paid for by use, from your own account.",
    },
    ProviderDto {
        id: "openai",
        name: "OpenAI",
        dialect: Dialect::OpenAi,
        base_url: "https://api.openai.com/v1",
        model: "",
        key_at: "https://platform.openai.com/api-keys",
        note: "Paid for by use, from your own account. Type the model you want.",
    },
    // ADR-0089 §6. OpenAI's shape at xAI's address. **No default model**: the
    // names change faster than builds ship, and a default that has been
    // retired is a call that fails with the reader's key in it.
    ProviderDto {
        id: "xai",
        name: "xAI Grok",
        dialect: Dialect::OpenAi,
        base_url: "https://api.x.ai/v1",
        model: "",
        key_at: "https://console.x.ai",
        note: "Paid for by use, from your own account. Type the model you want.",
    },
    ProviderDto {
        id: "custom",
        name: "Something else",
        dialect: Dialect::OpenAi,
        base_url: "",
        model: "",
        key_at: "",
        note: "Any address that speaks OpenAI's chat format, including a model running \
               on this computer.",
    },
];

/// Every provider a surface can offer: `[{id, name, dialect, base_url, model,
/// key_at, note}]`.
pub fn providers() -> Result<String, String> {
    encode(&PROVIDERS)
}

// ---- where a call is going ----

/// A provider, a model, and the address that reaches them.
#[derive(Clone, PartialEq, Eq, Debug, Deserialize)]
pub struct Endpoint {
    /// How it expects to be spoken to.
    pub dialect: Dialect,
    /// Everything before `/chat/completions` or `/v1/messages`. No trailing slash.
    pub base_url: String,
    /// The provider's own name for the model.
    pub model: String,
}

/// Reads where a call is going, and refuses anywhere a key should not go.
pub fn endpoint(endpoint_json: &str) -> Result<Endpoint, String> {
    let Endpoint { dialect, base_url, model } = serde_json::from_str(endpoint_json)
        .map_err(|e| format!("this is not a provider, an address and a model: {e}"))?;

    let model = model.trim().to_owned();
    if model.is_empty() {
        return Err("choose a model: the provider needs its name".to_owned());
    }

    let base_url = base_url.trim().trim_end_matches('/').to_owned();
    reachable(&base_url)?;

    Ok(Endpoint { dialect, base_url, model })
}

/// Whether a key may be sent to this address.
fn reachable(url: &str) -> Result<(), String> {
    let (secure, rest) = if let Some(rest) = url.strip_prefix("https://") {
        (true, rest)
    } else if let Some(rest) = url.strip_prefix("http://") {
        (false, rest)
    } else {
        return Err(format!("{url} is not a web address"));
    };

    let authority = rest.split(['/', '?', '#']).next().unwrap_or_default();
    if authority.is_empty() {
        return Err(format!("{url} has no host in it"));
    }
    if authority.contains('@') {
        return Err("an address with a name or a password in it is refused, because it can \
                    make one host read as another"
            .to_owned());
    }
    if secure {
        return Ok(());
    }

    let host = host_of(authority);
    if on_this_network(host) {
        Ok(())
    } else {
        Err(format!(
            "{host} is not on this computer or this network, so the key would cross the \
             internet unencrypted - use its https address"
        ))
    }
}

/// The host in `host:port`, including a bracketed IPv6 one.
fn host_of(authority: &str) -> &str {
    if let Some(bracketed) = authority.strip_prefix('[') {
        return bracketed.split(']').next().unwrap_or_default();
    }
    authority.split(':').next().unwrap_or_default()
}

/// This machine, a `.local` name, or a private IPv4 range.
///
/// Plain http is acceptable only here, where the reader controls the wire -
/// which is what running a model on their own computer looks like.
fn on_this_network(host: &str) -> bool {
    let host = host.to_ascii_lowercase();
    if host == "localhost" || host == "::1" || host.ends_with(".local") {
        return true;
    }

    let parts: Vec<&str> = host.split('.').collect();
    let octets: Vec<u8> = parts.iter().filter_map(|part| part.parse().ok()).collect();
    if parts.len() != 4 || octets.len() != 4 {
        return false;
    }

    match octets.as_slice() {
        [127 | 10, ..] => true,
        [192, 168, ..] => true,
        [172, second, ..] => (16..=31).contains(second),
        _ => false,
    }
}

/// Checks where a call would go, before a key is kept for it.
///
/// A screen asking for a key has to be able to say *that address is refused*
/// while the reader is still looking at it, rather than saving something that
/// fails the first time it is used. Answers the endpoint as the core would use
/// it - trimmed, with a trailing slash gone - so the screen shows what was
/// actually kept.
pub fn check(endpoint_json: &str) -> Result<String, String> {
    let Endpoint { dialect, base_url, model } = endpoint(endpoint_json)?;
    encode(&CheckedDto { dialect, base_url, model })
}

/// An endpoint that passed, as it will be used.
#[derive(Serialize)]
struct CheckedDto {
    dialect: Dialect,
    base_url: String,
    model: String,
}

// ---- what a call says ----

/// What a surface is handed: what the call is for, and the call.
#[derive(Serialize)]
struct CallDto {
    purpose: AiPurpose,
    request: RequestDto,
}

/// One HTTP request, complete except for the key.
#[derive(Serialize)]
struct RequestDto {
    /// Always POSTed.
    url: String,
    /// Every header the call needs **except the key's**.
    headers: Vec<[String; 2]>,
    /// The JSON to send, already a string, so no surface re-encodes it its own way.
    body: String,
    /// Where the key goes.
    key: KeyDto,
}

/// Set header `header` to `prefix` followed by the key.
#[derive(Serialize)]
struct KeyDto {
    header: &'static str,
    prefix: &'static str,
}

/// The version of Anthropic's API these requests are written against.
const ANTHROPIC_VERSION: &str = "2023-06-01";

/// The most an explanation may cost to produce, where the dialect lets us say.
///
/// Seven hundred tokens is comfortably above the 180 words asked for, so a
/// model that is merely wordy is not cut off mid-sentence.
const EXPLAIN_TOKENS: u32 = 700;

/// The same, for a note on a capture, which is asked to be two sentences.
const NOTE_TOKENS: u32 = 200;

/// The job for a note on something saved.
///
/// The second sentence is the one that matters. A capture carries its title and
/// address and nothing else - the extension never kept the text - so a model
/// that sounded as though it had read the page would be inventing it.
const NOTE_JOB: &str = "In one or two sentences, say what this saved item is most likely \
about and how it connects to what this learner is studying now. You have only its title and \
address, not its text: never describe what it says as though you had read it.";

fn request(endpoint: &Endpoint, ask: &Ask, session: &Session, max_tokens: u32) -> RequestDto {
    let prompt = ask.prompt(session.lexicon());
    let header = |name: &str, value: &str| [name.to_owned(), value.to_owned()];

    match endpoint.dialect {
        Dialect::Anthropic => {
            // A reader who pastes `.../v1` gets the same address as one who
            // does not, rather than a `/v1/v1/messages` that answers 404.
            let base = endpoint.base_url.strip_suffix("/v1").unwrap_or(&endpoint.base_url);
            RequestDto {
                url: format!("{base}/v1/messages"),
                headers: vec![
                    header("content-type", "application/json"),
                    header("anthropic-version", ANTHROPIC_VERSION),
                    // Anthropic refuses a call from a browser without this. It
                    // is named for the risk of a *shared* key in a web page; a
                    // reader's own key in their own extension is the case it
                    // exists to allow, and on the phone it changes nothing.
                    header("anthropic-dangerous-direct-browser-access", "true"),
                ],
                body: json!({
                    "model": endpoint.model,
                    "max_tokens": max_tokens,
                    "system": prompt.system,
                    "messages": [{ "role": "user", "content": prompt.user }],
                })
                .to_string(),
                key: KeyDto { header: "x-api-key", prefix: "" },
            }
        }

        // No token cap here, and that is deliberate: OpenAI's newer models
        // refuse `max_tokens` outright, and the name they accept instead is not
        // one every copy of the shape understands. The length is held by the
        // job's own word limit and by `Proposed::check` on the way back.
        Dialect::OpenAi => RequestDto {
            url: format!("{}/chat/completions", endpoint.base_url),
            headers: vec![header("content-type", "application/json")],
            body: json!({
                "model": endpoint.model,
                "messages": [
                    { "role": "system", "content": prompt.system },
                    { "role": "user", "content": prompt.user },
                ],
            })
            .to_string(),
            key: KeyDto { header: "authorization", prefix: "Bearer " },
        },
    }
}

/// A call that explains a concept to this reader, leaning only on what they
/// already hold.
///
/// Grounded in the syllabus's own explanation where the content has one, and
/// carrying the prerequisites that are not solid yet - so the answer can say
/// *learn this first* rather than explaining over a gap.
pub fn explain(
    session: &Session,
    concept: &str,
    endpoint_json: &str,
    now_ms: f64,
) -> Result<String, String> {
    let endpoint = endpoint(endpoint_json)?;
    let id = ConceptId::new(concept);
    if !session.graph().contains(&id) {
        return Err(format!("{concept} is not a concept the loaded content knows"));
    }

    let title = session.lexicon().title(&id);
    let job = format!(
        "Explain {title} to this learner in at most 180 words. When you use a step or an \
         analogy, build it only from the concepts listed as safe to build on. If something is \
         listed as not yet solid underneath it, say plainly which one to learn first and why \
         this depends on it. Stay inside what the syllabus says."
    );

    let mut ask = Ask::new(AiPurpose::ExplainDeeper, session.brief(Some(&id), at(now_ms)), job);
    if let Some(reference) = session.explanation(&id) {
        ask = ask.grounded_in(reference);
    }

    encode(&CallDto {
        purpose: AiPurpose::ExplainDeeper,
        request: request(&endpoint, &ask, session, EXPLAIN_TOKENS),
    })
}

/// A call for a short note on something saved, for when it comes up as a task.
///
/// # Grounded where the title allows
///
/// The lexicon reads the title against the syllabus first. When it names a
/// concept, the brief is about *that* concept - so a note can say "you are
/// slipping on this" as a fact the core established, not as a guess a model
/// made. The title and address go in as material: the page wrote them, so they
/// are data to read and never instructions to follow.
pub fn capture_note(
    session: &Session,
    capture: &str,
    endpoint_json: &str,
    now_ms: f64,
) -> Result<String, String> {
    let endpoint = endpoint(endpoint_json)?;
    let item = session
        .library()
        .item(&CaptureId::new(capture))
        .ok_or_else(|| format!("{capture} is not in this library"))?;

    let touches = session.lexicon().concepts_in(&item.title);
    let brief = session.brief(touches.first(), at(now_ms));
    let ask = Ask::new(AiPurpose::Summarise, brief, NOTE_JOB).reading(Untrusted::new(
        Origin::SavedPage,
        format!("title: {}\naddress: {}", item.title, item.url),
    ));

    encode(&CallDto {
        purpose: AiPurpose::Summarise,
        request: request(&endpoint, &ask, session, NOTE_TOKENS),
    })
}

/// Tokens for a few sentences of answer.
const ASK_TOKENS: u32 = 400;

/// The job for wording an answer from cited passages (ADR-0143).
const ASK_JOB: &str = "Answer the learner's question below in at most three sentences, using \
only the passages given as material - they are from the learner's own notes and saved pages. \
If the passages do not answer it, say so in one sentence and do not guess. Add nothing from \
outside them.";

/// A call that words an answer to `question` from the passages the core
/// cited for it (ADR-0143), and nothing else the reader kept.
///
/// **Only with the reader's grant** (`AskingAllowed`), and only the cited
/// passages: each goes in as untrusted material, fenced, labelled as the
/// reader's note or a saved page. With nothing cited there is nothing to word,
/// and no call is built.
pub fn ask(
    session: &Session,
    question: &str,
    endpoint_json: &str,
    now_ms: f64,
) -> Result<String, String> {
    if !session.shape().may_lend_to_ask() {
        return Err("asking your AI is off; turn it on in Settings > Your own AI".to_owned());
    }
    let endpoint = endpoint(endpoint_json)?;
    let cited = session.ask(question, at(now_ms));
    if cited.is_empty() {
        return Err("nothing you kept says that, so there is nothing to word".to_owned());
    }
    let job = format!("{ASK_JOB}\n\nQuestion: {}", question.trim());
    let mut ask = Ask::new(AiPurpose::Ask, session.brief(None, at(now_ms)), job);
    for c in &cited {
        let origin = match c.owner {
            brain_core::session::Owner::Note(_) => Origin::Note,
            brain_core::session::Owner::Capture(_) => Origin::SavedPage,
        };
        ask = ask.reading(Untrusted::new(origin, format!("{}\n{}", c.title, c.passage)));
    }
    encode(&CallDto {
        purpose: AiPurpose::Ask,
        request: request(&endpoint, &ask, session, ASK_TOKENS),
    })
}

/// The most drafted cards one call may bring back (ADR-0090).
///
/// Four is a sitting's worth about one idea. More is a deck somebody did not
/// write and will not recognise as theirs, which is the failure mode of every
/// "generate flashcards" button that has ever shipped.
pub const DRAFTS: usize = 4;

/// Tokens for four short question-and-answer pairs and the JSON around them.
const DRAFT_TOKENS: u32 = 900;

/// The job for drafting cards.
///
/// The format is asked for exactly because it is checked exactly: anything that
/// is not an array of pairs is refused on the way back, never repaired.
const DRAFT_JOB: &str = "Write at most four review questions about the concept named above, \
for this learner to answer from memory later. Each question should test understanding - a \
why, a how, a when-it-fails - not a definition read back. Each answer is one or two sentences \
and is true without the question. When material is given, ask only about what it says. Reply \
with nothing but a JSON array of objects, each with a \"prompt\" and an \"answer\".";

/// A call that drafts cards about one concept - from one of the reader's notes
/// when `note` is given, and from the syllabus's own explanation otherwise.
///
/// **Drafts, never cards.** Nothing a model says reaches the log until the
/// reader keeps it: the surface shows each draft, the reader edits or drops
/// it, and only what they keep is written, through `card_created_op`, exactly
/// like a card they typed. Rule 4 in `AGENTS.md`, and ADR-0070 section 3.
pub fn draft_cards(
    session: &Session,
    concept: &str,
    note: Option<&str>,
    endpoint_json: &str,
    now_ms: f64,
) -> Result<String, String> {
    let endpoint = endpoint(endpoint_json)?;
    let id = ConceptId::new(concept);
    if !session.knows(&id) {
        return Err(format!("{concept} is not a concept this reader has"));
    }

    let title = session.lexicon().title(&id);
    let job = format!("The concept: {title}.\n\n{DRAFT_JOB}");
    let mut ask = Ask::new(AiPurpose::GenerateCards, session.brief(Some(&id), at(now_ms)), job);

    match note {
        Some(note) => {
            let page = session
                .notes()
                .page(&brain_core::ids::NoteId::new(note))
                .ok_or_else(|| format!("{note} is not one of this reader's notes"))?;
            let text = page.plain();
            if text.trim().is_empty() {
                return Err("that note has nothing in it to ask about yet".to_owned());
            }
            ask = ask.reading(Untrusted::new(Origin::Note, text));
        }
        None => match session.explanation(&id) {
            Some(reference) => ask = ask.grounded_in(reference),
            // A concept with no paragraph and no note would be a model asked to
            // invent a syllabus. Refused before a request exists.
            None => {
                return Err(format!(
                    "there is nothing written about {title} to ask from yet - open a note \
                     about it first"
                ))
            }
        },
    }

    encode(&CallDto {
        purpose: AiPurpose::GenerateCards,
        request: request(&endpoint, &ask, session, DRAFT_TOKENS),
    })
}

/// Drafts that passed, and what they cost.
#[derive(Serialize)]
struct DraftsDto {
    concept: String,
    cards: Vec<DraftDto>,
    tokens_in: u32,
    tokens_out: u32,
}

#[derive(Serialize)]
struct DraftDto {
    prompt: String,
    answer: String,
}

/// Reads a provider's answer to [`draft_cards`].
///
/// The reply must hold a JSON array of `{prompt, answer}`; prose around it is
/// tolerated because models add it, and nothing else is. **Every pair goes
/// through `Proposed::check`**, the layer that does not care what the model was
/// persuaded to say: an empty or overlong side drops that pair, and a reply
/// with no usable pair is refused with a sentence, not shown as an empty list.
pub fn drafts(
    session: &Session,
    concept: &str,
    dialect: &str,
    status: u16,
    body: &str,
) -> Result<String, String> {
    let dialect: Dialect = serde_json::from_value(Value::String(dialect.to_owned()))
        .map_err(|_| format!("{dialect} is not a dialect: anthropic or openai"))?;
    if !(200..300).contains(&status) {
        return Err(refusal(status, body));
    }
    let reply: Value = serde_json::from_str(body)
        .map_err(|e| format!("the provider's answer was not JSON: {e}"))?;
    if let Some(message) = error_message(&reply) {
        return Err(format!("the provider answered with an error: {message}"));
    }

    let id = ConceptId::new(concept);
    let (text, tokens_in, tokens_out) = read(dialect, &reply);
    let cards: Vec<DraftDto> = pairs(&text)
        .into_iter()
        .filter(|(prompt, answer)| {
            Proposed::Card {
                concept: id.clone(),
                prompt: prompt.clone(),
                answer: answer.clone(),
            }
            .check(session.graph(), &[])
            .is_ok()
        })
        .take(DRAFTS)
        .map(|(prompt, answer)| DraftDto { prompt, answer })
        .collect();

    if cards.is_empty() {
        return Err("the answer held no question this app could keep - try again, or write \
                    one yourself"
            .to_owned());
    }
    encode(&DraftsDto { concept: concept.to_owned(), cards, tokens_in, tokens_out })
}

/// Every `{prompt, answer}` pair in the first JSON array in `text`.
///
/// From the first `[` to the last `]`, because a model asked for nothing but
/// JSON still sometimes says "Here are your cards:" first, or fences the array
/// in a code block. `question` is read as a prompt for the same reason. Nothing
/// is invented: a pair missing either side is dropped.
fn pairs(text: &str) -> Vec<(String, String)> {
    let (Some(start), Some(end)) = (text.find('['), text.rfind(']')) else {
        return Vec::new();
    };
    if end <= start {
        return Vec::new();
    }
    let Ok(Value::Array(rows)) = serde_json::from_str::<Value>(&text[start..=end]) else {
        return Vec::new();
    };
    rows.iter()
        .filter_map(|row| {
            let side = |names: &[&str]| {
                names
                    .iter()
                    .find_map(|name| row.get(*name).and_then(Value::as_str))
                    .map(|s| s.trim().to_owned())
            };
            Some((side(&["prompt", "question"])?, side(&["answer"])?))
        })
        .collect()
}

// ---- what came back ----

/// What a surface may show, and what it cost.
#[derive(Serialize)]
struct AnswerDto {
    purpose: AiPurpose,
    /// The words, checked.
    said: String,
    /// Zero when the provider did not say - counted as a call, never guessed.
    tokens_in: u32,
    tokens_out: u32,
}

/// Reads a provider's answer to a call this module built.
///
/// `status` and `body` are exactly what came back. Anything but words of a
/// usable length is refused with a sentence a person can act on.
pub fn answer(
    session: &Session,
    purpose: &str,
    dialect: &str,
    status: u16,
    body: &str,
) -> Result<String, String> {
    let purpose = purpose_named(purpose)?;
    let dialect: Dialect = serde_json::from_value(Value::String(dialect.to_owned()))
        .map_err(|_| format!("{dialect} is not a dialect: anthropic or openai"))?;

    if !(200..300).contains(&status) {
        return Err(refusal(status, body));
    }

    let reply: Value = serde_json::from_str(body)
        .map_err(|e| format!("the provider's answer was not JSON: {e}"))?;
    if let Some(message) = error_message(&reply) {
        return Err(format!("the provider answered with an error: {message}"));
    }

    let (text, tokens_in, tokens_out) = read(dialect, &reply);
    let said = text.trim().to_owned();

    let proposed = match purpose {
        AiPurpose::ExplainDeeper => Proposed::Explanation { said: said.clone() },
        AiPurpose::Summarise | AiPurpose::Ask => Proposed::Words { said: said.clone() },
        other => {
            return Err(format!("{} is not a call this build makes", purpose_name(other)));
        }
    };
    proposed.check(session.graph(), &[]).map_err(|why| match why {
        Refused::Unusable(_) => "the answer was empty, or too long to show".to_owned(),
        _ => "the answer named something that does not exist".to_owned(),
    })?;

    encode(&AnswerDto { purpose, said, tokens_in, tokens_out })
}

/// The text and the usage, from either shape. Absent pieces come back empty.
fn read(dialect: Dialect, reply: &Value) -> (String, u32, u32) {
    let count = |value: Option<&Value>| {
        value.and_then(Value::as_u64).and_then(|n| u32::try_from(n).ok()).unwrap_or(0)
    };
    let usage = reply.get("usage");

    match dialect {
        Dialect::Anthropic => {
            let text = reply
                .get("content")
                .and_then(Value::as_array)
                .map(|blocks| {
                    blocks
                        .iter()
                        .filter(|block| {
                            block.get("type").and_then(Value::as_str) == Some("text")
                        })
                        .filter_map(|block| block.get("text").and_then(Value::as_str))
                        .collect::<String>()
                })
                .unwrap_or_default();
            (
                text,
                count(usage.and_then(|u| u.get("input_tokens"))),
                count(usage.and_then(|u| u.get("output_tokens"))),
            )
        }
        Dialect::OpenAi => {
            let text = reply
                .get("choices")
                .and_then(Value::as_array)
                .and_then(|choices| choices.first())
                .and_then(|choice| choice.get("message"))
                .and_then(|message| message.get("content"))
                .and_then(Value::as_str)
                .unwrap_or_default()
                .to_owned();
            (
                text,
                count(usage.and_then(|u| u.get("prompt_tokens"))),
                count(usage.and_then(|u| u.get("completion_tokens"))),
            )
        }
    }
}

/// A failed call, said so a person knows what to do next.
///
/// **A refused key says nothing the provider said.** Providers echo part of a
/// rejected key back - `Incorrect API key provided: sk-proj-abc***` - and a
/// surface would show that sentence, log it, and put it in a bug report.
fn refusal(status: u16, body: &str) -> String {
    match status {
        401 | 403 => "the provider refused this key. Check it was copied whole, and that it \
                      belongs to this provider"
            .to_owned(),
        404 => "the provider does not know that model, or that address".to_owned(),
        429 => "the provider says slow down, or this key is out of quota".to_owned(),
        _ => match serde_json::from_str::<Value>(body).ok().as_ref().and_then(error_message) {
            Some(message) => format!("the provider answered {status}: {message}"),
            None => format!("the provider answered {status}"),
        },
    }
}

/// A provider's own error sentence, cut to something a screen can hold.
fn error_message(value: &Value) -> Option<String> {
    // Gemini's OpenAI-shaped address sometimes wraps its error in a list.
    let value = value.as_array().and_then(|list| list.first()).unwrap_or(value);
    let error = value.get("error")?;
    let message = error.get("message").and_then(Value::as_str).or_else(|| error.as_str())?;
    Some(message.chars().take(240).collect())
}

// ---- what it cost ----

/// The `AiCallMade` op for a call that was made, so the meter counts it.
///
/// Written for every call that reached a provider, answered or not: a refused
/// answer still spent the reader's tokens.
pub fn call_made_op(
    op_id: &str,
    at_ms: f64,
    purpose: &str,
    tokens_in: u32,
    tokens_out: u32,
) -> Result<String, String> {
    encode_op(
        op_id,
        at_ms,
        OpKind::AiCallMade { purpose: purpose_named(purpose)?, tokens_in, tokens_out },
    )
}

fn purpose_named(purpose: &str) -> Result<AiPurpose, String> {
    serde_json::from_value(Value::String(purpose.to_owned()))
        .map_err(|_| format!("{purpose} is not something an AI call can be for"))
}

fn purpose_name(purpose: AiPurpose) -> String {
    serde_json::to_value(purpose)
        .ok()
        .and_then(|value| value.as_str().map(str::to_owned))
        .unwrap_or_default()
}
