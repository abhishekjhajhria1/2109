//! Two of one reader's devices trading ops, end to end (ADR-0069, link v2).
//!
//! Both sides go through `brain_wire::link` exactly as the surfaces do: a
//! browser through WASM, a phone through C, and since v2 a phone calling
//! another phone. What is asserted is what the reader would notice - both
//! devices hold the same ops and give the same answers - and the ways an
//! exchange quietly goes wrong: sending something twice, stalling part-way,
//! trusting a device nobody paired, taking an old answer for a new one, two
//! builds of different ages losing each other's fields, and a switch that one
//! device was given crossing to another.
//!
//! Where the other side has to be a build that does not exist - older, newer,
//! or careless - the test seals that side's page itself with `brain_link`,
//! which is all a surface on the other end could ever do.

use brain_core::ids::Seq;
use brain_core::log::OpLog;
use brain_core::op::{Op, OpKind};
use brain_core::session::Session;
use brain_core::SCHEMA_VERSION;
use brain_link::{from_base64, from_hex, to_base64, Channel, Secret, NONCE_LEN};
use brain_wire::link;
use serde_json::{json, Value};

const NOW: f64 = 1_790_000_000_000.0;

fn secret(byte: u8) -> String {
    format!("{byte:02x}").repeat(32)
}

fn nonce(n: usize) -> String {
    format!("{:02x}", n % 256).repeat(24)
}

fn json(reply: Result<String, String>) -> Value {
    serde_json::from_str(&reply.expect("the call succeeds")).expect("the reply is JSON")
}

fn public(secret_hex: &str) -> String {
    json(link::public_key(secret_hex))["public"].as_str().expect("a key").to_owned()
}

fn bytes32(hex: &str) -> [u8; 32] {
    from_hex("key", hex).expect("32 bytes of hex")
}

/// A device that has saved `count` things of its own.
fn device(name: &str, count: u32) -> Session {
    let mut session = Session::new();
    save(&mut session, name, 0, count);
    session
}

/// Saves `count` more things on a device, numbered from `from`.
fn save(session: &mut Session, name: &str, from: u32, count: u32) {
    for n in from..from + count {
        let op = brain_wire::capture_saved_op(
            &format!("op-{name}-{n}"),
            NOW + f64::from(n) * 1_000.0,
            &format!("cap-{name}-{n}"),
            &format!("https://example.test/{name}/{n}"),
            &format!("{name} {n}"),
            "article",
            &format!("hash-{name}-{n}"),
            400,
            None,
        )
        .expect("a capture builds");
        brain_wire::append(session, &op).expect("it records");
    }
}

/// Records an op of any kind, from its JSON.
fn record(session: &mut Session, id: &str, at: f64, kind: Value) {
    let op = json!({ "id": id, "at": at as i64, "kind": kind });
    brain_wire::append(session, &op.to_string()).expect("it records");
}

fn ops_of(session: &Session) -> Vec<Op> {
    let mut ops = Vec::new();
    session.log().read_after(Seq::new(0), &mut ops).expect("reads");
    ops
}

fn holds(session: &Session, id: &str) -> bool {
    ops_of(session).iter().any(|op| op.id.as_str() == id)
}

/// A capture exactly as a schema 1 build wrote it: no word count. Today's
/// build cannot decode it until `migrate` has brought it forward.
fn v1_capture(n: u64) -> Value {
    json!({
        "id": format!("op-old-{n}"),
        "seq": n,
        "at": 1_700_000_000_000i64 + n as i64,
        "kind": {
            "op": "capture_saved",
            "capture": format!("cap-old-{n}"),
            "url": format!("https://example.test/old/{n}"),
            "title": format!("Old {n}"),
            "kind": "article",
            "content_hash": format!("hash-old-{n}")
        }
    })
}

/// A capture as this build writes it, as JSON, with a position.
fn current_capture(n: u64) -> Value {
    json!({
        "id": format!("op-now-{n}"),
        "seq": n,
        "at": 1_700_000_000_000i64 + n as i64,
        "kind": {
            "op": "capture_saved",
            "capture": format!("cap-now-{n}"),
            "url": format!("https://example.test/now/{n}"),
            "title": format!("Now {n}"),
            "kind": "article",
            "content_hash": format!("hash-now-{n}"),
            "words": 300
        }
    })
}

struct Pair {
    caller_secret: String,
    listener_secret: String,
    /// The caller's two cursors: how far the listener has taken the caller's
    /// log, and how far the caller has taken the listener's. They move only
    /// on a successful take, which is what a surface does.
    mine_after: u64,
    theirs_after: u64,
    rounds: usize,
}

impl Pair {
    /// A browser (the caller) and a phone (the listener).
    fn new() -> Self {
        Self::of(7, 42)
    }

    fn of(caller: u8, listener: u8) -> Self {
        Self {
            caller_secret: secret(caller),
            listener_secret: secret(listener),
            mine_after: 0,
            theirs_after: 0,
            rounds: 0,
        }
    }

    /// The caller's half of the channel, for sealing what a build that does
    /// not exist would send.
    fn calling(&self) -> Channel {
        Channel::caller(
            &Secret::from_bytes(bytes32(&self.caller_secret)),
            &bytes32(&public(&self.listener_secret)),
        )
        .expect("keys")
    }

    fn answering(&self) -> Channel {
        Channel::listener(
            &Secret::from_bytes(bytes32(&self.listener_secret)),
            &bytes32(&public(&self.caller_secret)),
        )
        .expect("keys")
    }

    fn call(&mut self, caller: &Session, limit: usize) -> Value {
        self.rounds += 1;
        json(link::call(
            caller,
            &self.caller_secret,
            &public(&self.listener_secret),
            &nonce(self.rounds),
            self.mine_after,
            self.theirs_after,
            limit,
        ))
    }

    fn answer(&self, listener: &mut Session, call: &Value, limit: usize) -> Value {
        json(link::answer(
            listener,
            &self.listener_secret,
            &public(&self.caller_secret),
            &nonce(self.rounds + 100),
            call["body"].as_str().expect("a body"),
            limit,
        ))
    }

    fn take(
        &mut self,
        caller: &mut Session,
        call: &Value,
        body: &str,
    ) -> Result<Value, String> {
        let took = link::take(
            caller,
            &self.caller_secret,
            &public(&self.listener_secret),
            &call["ticket"].to_string(),
            body,
        )?;
        let took: Value = serde_json::from_str(&took).expect("JSON");
        self.mine_after = took["mine_after"].as_u64().expect("a cursor");
        self.theirs_after = took["theirs_after"].as_u64().expect("a cursor");
        Ok(took)
    }

    /// One call and its answer. Returns (merged on the listener, merged on the
    /// caller, more).
    fn round(
        &mut self,
        caller: &mut Session,
        listener: &mut Session,
        limit: usize,
    ) -> (u64, u64, bool) {
        let call = self.call(caller, limit);
        let answer = self.answer(listener, &call, limit);
        let took = self
            .take(caller, &call, answer["body"].as_str().expect("a body"))
            .expect("the answer is taken");
        assert_eq!(took["held"], Value::Null, "two builds of one schema hold nothing back");
        (
            answer["merged"].as_u64().expect("a count"),
            took["merged"].as_u64().expect("a count"),
            took["more"].as_bool().expect("more"),
        )
    }

    /// Calls until neither side has more. Returns the totals merged each way.
    fn exchange(
        &mut self,
        caller: &mut Session,
        listener: &mut Session,
        limit: usize,
    ) -> (u64, u64) {
        let (mut to_listener, mut to_caller) = (0, 0);
        for _ in 0..100 {
            let (a, b, more) = self.round(caller, listener, limit);
            to_listener += a;
            to_caller += b;
            if !more {
                return (to_listener, to_caller);
            }
        }
        panic!("the exchange never settled");
    }

    /// The call's nonce, from its ticket, for sealing an answer to it.
    fn call_nonce(call: &Value) -> [u8; NONCE_LEN] {
        from_hex("call", call["ticket"]["call"].as_str().expect("a nonce")).expect("hex")
    }

    /// Seals `reply` as the answer to `call`, the way any listener would.
    fn seal_answer(&self, call: &Value, reply: &Value) -> String {
        let sealed = self
            .answering()
            .seal_answer(
                &Self::call_nonce(call),
                &[0x5a; NONCE_LEN],
                reply.to_string().as_bytes(),
            )
            .expect("seals");
        to_base64(&sealed)
    }

    /// Seals `request` as a call, the way any caller would.
    fn seal_call(&self, call_nonce: [u8; NONCE_LEN], request: &Value) -> String {
        to_base64(
            &self
                .calling()
                .seal_call(&call_nonce, request.to_string().as_bytes())
                .expect("seals"),
        )
    }

    /// Opens what the listener answered to a call sealed with `call_nonce`.
    fn open_answer(&self, call_nonce: [u8; NONCE_LEN], answer: &Value) -> Value {
        let sealed = from_base64(answer["body"].as_str().expect("a body")).expect("base64");
        let plain = self.calling().open_answer(&call_nonce, &sealed).expect("opens");
        serde_json::from_slice(&plain).expect("JSON")
    }
}

fn same_answers(caller: &Session, listener: &Session) {
    assert_eq!(caller.op_count(), listener.op_count(), "both hold every op");
    assert_eq!(
        brain_wire::library(caller).expect("library"),
        brain_wire::library(listener).expect("library"),
        "and the library reads the same on both"
    );
    assert_eq!(
        brain_wire::to_do(caller, NOW + 30.0 * 86_400_000.0, 330).expect("to do"),
        brain_wire::to_do(listener, NOW + 30.0 * 86_400_000.0, 330).expect("to do"),
        "and so does what is waiting on the reader"
    );
}

#[test]
fn a_browser_and_a_phone_end_up_holding_the_same_ops_and_answers() {
    let mut browser = device("browser", 3);
    let mut phone = device("phone", 2);
    let mut pair = Pair::new();

    let (to_phone, to_browser) = pair.exchange(&mut browser, &mut phone, 0);

    assert_eq!((to_phone, to_browser), (3, 2), "each side took exactly what it lacked");
    assert_eq!(browser.op_count(), 5);
    same_answers(&browser, &phone);
}

#[test]
fn two_apps_pair_and_end_up_holding_the_same_ops_either_way_round() {
    let mut first = device("first", 3);
    let mut second = device("second", 4);
    let (first_secret, second_secret) = (secret(11), secret(22));
    let (first_public, second_public) = (public(&first_secret), public(&second_secret));

    // Pairing is the same whichever app shows the code: the listener commits,
    // the caller checks the promise, and both screens show one number.
    let (caller_nonce, listener_nonce) = ("0a".repeat(32), "0b".repeat(32));
    let committed = json(link::commit(&second_secret, &first_public, &listener_nonce));
    let on_listener = json(link::pairing_digits(
        &first_public,
        &second_public,
        &caller_nonce,
        &listener_nonce,
    ));
    let on_caller = json(link::checked_digits(
        committed["commit"].as_str().expect("a commitment"),
        &first_public,
        &second_public,
        &caller_nonce,
        &listener_nonce,
    ));
    assert_eq!(on_listener, on_caller);

    // The first app calls the second.
    let mut first_calls = Pair::of(11, 22);
    assert_eq!(first_calls.exchange(&mut first, &mut second, 2), (3, 4));
    same_answers(&first, &second);

    // Both carry on apart, and this time the second app calls the first, with
    // cursors of its own that have never been used.
    save(&mut first, "first", 3, 2);
    save(&mut second, "second", 4, 1);
    let mut second_calls = Pair::of(22, 11);
    second_calls.exchange(&mut second, &mut first, 2);
    same_answers(&first, &second);
    assert_eq!(first.op_count(), 10, "three and four, then two and one");

    // And the first app's old cursors still carry nothing either way.
    assert_eq!(first_calls.exchange(&mut first, &mut second, 2), (0, 0));
    same_answers(&first, &second);
}

#[test]
fn nothing_is_echoed_back_and_a_second_exchange_carries_nothing() {
    let mut browser = device("browser", 3);
    let mut phone = device("phone", 2);
    let mut pair = Pair::new();
    pair.exchange(&mut browser, &mut phone, 0);

    // The browser's cursor moved past the phone's ops it just took, so the next
    // call sends the phone nothing - not its own ops back.
    assert_eq!(pair.mine_after, browser.head().get());

    let call = pair.call(&browser, 0);
    let (_, opened) = pair
        .answering()
        .open_call(&from_base64(call["body"].as_str().expect("body")).expect("b64"))
        .expect("opens");
    let request: Value = serde_json::from_slice(&opened).expect("json");
    assert_eq!(request["ops"].as_array().expect("ops").len(), 0, "{request}");
    assert_eq!(request["schema"], SCHEMA_VERSION, "and it says which schema it speaks");

    assert_eq!(pair.exchange(&mut browser, &mut phone, 0), (0, 0));
}

#[test]
fn a_long_history_crosses_in_pages_and_a_lost_answer_costs_nothing() {
    let mut browser = device("browser", 23);
    let mut phone = device("phone", 17);
    let mut pair = Pair::new();

    // One round whose answer never reaches the browser: the phone merged, the
    // browser's cursors did not move.
    let before = (pair.mine_after, pair.theirs_after);
    let call = pair.call(&browser, 5);
    pair.answer(&mut phone, &call, 5);
    assert_eq!((pair.mine_after, pair.theirs_after), before);

    let (to_phone, to_browser) = pair.exchange(&mut browser, &mut phone, 5);

    assert_eq!(to_phone + 5, 23, "the five the lost answer carried were not merged twice");
    assert_eq!(to_browser, 17);
    assert!(pair.rounds > 4, "five at a time takes more than one call: {}", pair.rounds);
    same_answers(&browser, &phone);
}

#[test]
fn a_browser_wiped_and_started_again_gets_everything_back() {
    let mut browser = device("browser", 3);
    let mut phone = device("phone", 4);
    let mut pair = Pair::new();
    pair.exchange(&mut browser, &mut phone, 0);

    // The log is gone and the cursors, kept elsewhere, survived it.
    let mut wiped = Session::new();
    let (to_phone, to_browser) = pair.exchange(&mut wiped, &mut phone, 0);

    assert_eq!(to_phone, 0);
    assert_eq!(to_browser, 7, "everything the phone holds, its own and the browser's");
    same_answers(&wiped, &phone);
}

#[test]
fn a_replayed_answer_is_refused_and_moves_no_cursor() {
    let mut browser = device("browser", 3);
    let mut phone = device("phone", 2);
    let mut pair = Pair::new();

    // A round somebody on the same Wi-Fi records.
    let call = pair.call(&browser, 0);
    let recorded = pair.answer(&mut phone, &call, 0)["body"].as_str().expect("body").to_owned();
    pair.take(&mut browser, &call, &recorded).expect("the real answer is taken");
    let settled = (pair.mine_after, pair.theirs_after);
    let held = browser.op_count();

    // The browser keeps two more things and calls; the call is dropped, and the
    // recording is played back as its answer. Under v1 it opened, and the
    // browser moved its cursor past the two the phone never received.
    save(&mut browser, "browser", 3, 2);
    let call = pair.call(&browser, 0);
    assert_eq!(call["sending"], 2);
    let refused = pair.take(&mut browser, &call, &recorded).expect_err("an old answer");
    assert!(refused.contains("did not open"), "{refused}");
    assert_eq!((pair.mine_after, pair.theirs_after), settled, "no cursor moved");
    assert_eq!(browser.op_count(), held + 2, "and nothing was merged");

    // So the next real exchange still carries both.
    assert_eq!(pair.exchange(&mut browser, &mut phone, 0), (2, 0));
    same_answers(&browser, &phone);
}

#[test]
fn an_older_device_gives_its_ops_and_waits_for_the_newer_ones() {
    // An older build calls: schema 1, whose capture this build cannot decode
    // until it is brought forward. The listener brings it forward and takes it,
    // and sends none of its own back - the older build might drop what they say.
    let mut phone = device("phone", 4);
    let pair = Pair::new();
    let call_nonce = [0x31; NONCE_LEN];
    let request = json!({ "schema": 1, "after": 2, "ops": [v1_capture(1), v1_capture(2)] });
    let call = json!({ "body": pair.seal_call(call_nonce, &request) });
    let answer = pair.answer(&mut phone, &call, 0);

    assert_eq!(answer["merged"], 2, "{answer}");
    assert_eq!(answer["taken"][0]["kind"]["words"], 0, "unmeasured, not invented");
    assert!(holds(&phone, "op-old-2"));
    let reply = pair.open_answer(call_nonce, &answer);
    assert_eq!(reply["schema"], SCHEMA_VERSION);
    assert_eq!(reply["took"], true);
    assert_eq!(reply["ops"], json!([]), "nothing goes back to an older build");
    assert_eq!(reply["through"], 2, "and its cursor into this log stays where it was");
    assert_eq!(reply["more"], false);

    // This build is the older one when a newer build calls it. It takes none of
    // the newer ops - not the one of a kind it has never heard of, and not the
    // capture it *could* decode, whose new field it would drop for good - and
    // still sends its own page.
    let mut capture_with_more = current_capture(2);
    capture_with_more["kind"]["read_aloud"] = json!(true);
    let call_nonce = [0x32; NONCE_LEN];
    let request = json!({
        "schema": SCHEMA_VERSION + 1,
        "after": 0,
        "ops": [{ "id": "op-hologram", "seq": 1, "at": 1, "kind": { "op": "hologram_kept" } },
                capture_with_more],
    });
    let call = json!({ "body": pair.seal_call(call_nonce, &request) });
    let before = phone.op_count();
    let answer = pair.answer(&mut phone, &call, 0);
    assert_eq!(answer["merged"], 0);
    assert_eq!(phone.op_count(), before);
    assert!(!holds(&phone, "op-now-2"), "a field the newer build wrote is not dropped here");
    let reply = pair.open_answer(call_nonce, &answer);
    assert_eq!(reply["took"], false, "and says so, so the newer build keeps its cursor");
    assert_eq!(reply["ops"].as_array().expect("ops").len(), before);
    assert_eq!(reply["through"], phone.head().get());

    // And as the caller: a newer listener takes this build's ops and sends none
    // back. The cursor into its own log moves; the one into the listener's
    // does not, whatever the answer claims it covered.
    let mut browser = device("browser", 3);
    let mut pair = Pair::new();
    pair.theirs_after = 1;
    let call = pair.call(&browser, 0);
    let body = pair.seal_answer(
        &call,
        &json!({ "schema": SCHEMA_VERSION + 1, "took": true, "ops": [], "through": 999, "more": false }),
    );
    let took = pair.take(&mut browser, &call, &body).expect("an answer with nothing in it");
    assert_eq!(took["merged"], 0);
    assert_eq!(took["mine_after"], 3, "the newer build took this one's three");
    assert_eq!(took["theirs_after"], 1, "and nothing of its own came, so this stays");
    assert_eq!(took["held"], "theirs");
    let say = took["say"].as_str().expect("a sentence");
    assert!(say.contains("Update Saekhi on this device"), "{say}");
    assert!(!say.contains("phone") && !say.contains("browser"), "{say}");
}

#[test]
fn a_newer_device_takes_the_older_ones_and_keeps_its_own() {
    // This build calls an older one, which cannot take what it sends and says
    // so, and sends its own page from schema 1.
    let mut browser = device("browser", 3);
    let mut pair = Pair::new();
    let call = pair.call(&browser, 2);
    assert_eq!(call["ticket"]["more"], true, "the call's own page stopped short");

    let body = pair.seal_answer(
        &call,
        &json!({ "schema": 1, "took": false, "ops": [v1_capture(1), v1_capture(2)],
                 "through": 2, "more": false }),
    );
    let took = pair.take(&mut browser, &call, &body).expect("an older page is taken");

    assert_eq!(took["merged"], 2, "{took}");
    assert_eq!(took["taken"][1]["kind"]["words"], 0, "brought forward, not invented");
    assert!(holds(&browser, "op-old-1") && holds(&browser, "op-old-2"));
    assert_eq!(took["mine_after"], 0, "none of its own was taken, so its cursor stays");
    assert_eq!(took["theirs_after"], 2);
    assert_eq!(
        took["more"], false,
        "only the older device's pages are worth calling again for, not this one's"
    );
    assert_eq!(took["held"], "mine");
    let say = took["say"].as_str().expect("a sentence");
    assert!(say.contains("older Saekhi") && say.contains("other device"), "{say}");
    assert!(!say.contains("phone") && !say.contains("browser"), "{say}");

    // An older build that claims it took them anyway is not believed: it could
    // not have read them without losing something.
    let call = pair.call(&browser, 0);
    let body = pair.seal_answer(
        &call,
        &json!({ "schema": 1, "took": true, "ops": [], "through": 2, "more": false }),
    );
    let took = pair.take(&mut browser, &call, &body).expect("taken");
    assert_eq!(took["mine_after"], 0);
    assert_eq!(took["held"], "mine");
}

#[test]
fn an_answer_from_the_future_carrying_ops_is_refused_whole() {
    let mut browser = device("browser", 3);
    let mut pair = Pair::new();

    // A capture this build decodes perfectly well. What refuses it is the
    // number: a newer build's op may carry a field this one would drop.
    let future = json!({ "schema": SCHEMA_VERSION + 1, "took": true,
                         "ops": [current_capture(1), current_capture(2)],
                         "through": 2, "more": false });
    let call = pair.call(&browser, 0);
    let refused = pair
        .take(&mut browser, &call, &pair.seal_answer(&call, &future))
        .expect_err("ops from a newer schema");
    assert!(refused.contains("newer Saekhi") && refused.contains("this device"), "{refused}");
    assert!(!refused.contains("phone") && !refused.contains("browser"), "{refused}");
    assert_eq!(browser.op_count(), 3, "neither op was merged");
    assert_eq!((pair.mine_after, pair.theirs_after), (0, 0), "no cursor moved");

    // The same page at this build's schema is taken, so it was never the ops.
    let mut same = future;
    same["schema"] = json!(SCHEMA_VERSION);
    let call = pair.call(&browser, 0);
    let took = pair.take(&mut browser, &call, &pair.seal_answer(&call, &same)).expect("taken");
    assert_eq!(took["merged"], 2);
}

#[test]
fn a_switch_that_reads_or_acts_never_crosses_the_link() {
    let mut browser = device("browser", 1);
    let mut phone = device("phone", 1);
    let at = NOW + 60_000.0;

    // What each device was given, in front of what that device can do.
    let switches = [
        json!({ "op": "watching_allowed", "granted": true }),
        json!({ "op": "catching_allowed", "source": "clipboard", "granted": true }),
        json!({ "op": "signal_allowed", "signal": "messages", "allowed": true }),
        json!({ "op": "acting_allowed", "act": "busy_replies", "allowed": true }),
        json!({ "op": "focus_allowed", "granted": true }),
        json!({ "op": "connector_allowed", "connector": "studied", "granted": true }),
        json!({ "op": "drifting_allowed", "granted": true, "places": ["youtube.com"],
                "minutes": 20 }),
    ];
    // Settings about the reader, which carry over.
    let settings = [
        json!({ "op": "observing_allowed", "granted": true }),
        json!({ "op": "adapting_allowed", "granted": false }),
        json!({ "op": "asking_allowed", "granted": true }),
        json!({ "op": "sharing_allowed", "grain": "shape" }),
    ];
    for (n, kind) in settings.iter().enumerate() {
        record(&mut phone, &format!("phone-setting-{n}"), at + n as f64, kind.clone());
    }
    // The switches last, so the phone's head is one that never crosses.
    for (n, kind) in switches.iter().enumerate() {
        record(&mut phone, &format!("phone-switch-{n}"), at + 10.0 + n as f64, kind.clone());
    }
    record(&mut browser, "browser-switch-watch", at, switches[0].clone());
    record(&mut browser, "browser-switch-drift", at + 1.0, switches[6].clone());

    // Not sent at all, in either direction: what crosses the network is a
    // page without them, not a page the other side throws them out of.
    let mut look = Pair::new();
    let call = look.call(&browser, 0);
    let (call_nonce, sent) = look
        .answering()
        .open_call(&from_base64(call["body"].as_str().expect("body")).expect("b64"))
        .expect("opens");
    let sent: Value = serde_json::from_slice(&sent).expect("JSON");
    let mut copy = Session::new();
    copy.merge(ops_of(&phone)).expect("a copy of the phone");
    let answer = look.answer(&mut copy, &call, 0);
    let answered = look.open_answer(call_nonce, &answer);
    for page in [&sent, &answered] {
        let ops = page["ops"].as_array().expect("ops");
        assert!(!ops.is_empty(), "the captures and settings cross: {page}");
        for op in ops {
            assert!(!op["id"].as_str().expect("an id").contains("switch"), "{op}");
        }
    }

    let mut pair = Pair::new();
    let (to_phone, to_browser) = pair.exchange(&mut browser, &mut phone, 3);
    assert_eq!(
        (to_phone, to_browser),
        (1, 5),
        "a capture one way; a capture and four settings back"
    );

    for op in ops_of(&browser) {
        assert!(!op.id.as_str().starts_with("phone-switch"), "{op:?}");
    }
    for op in ops_of(&phone) {
        assert!(!op.id.as_str().starts_with("browser-switch"), "{op:?}");
    }
    for n in 0..settings.len() {
        assert!(holds(&browser, &format!("phone-setting-{n}")));
    }
    // Each switch still stands where it was turned on.
    assert!(holds(&phone, "phone-switch-0") && holds(&browser, "browser-switch-watch"));

    // Both cursors moved past what was left out, so nothing waits on it.
    assert_eq!(pair.theirs_after, phone.head().get());
    assert_eq!(pair.mine_after, browser.head().get());
    assert_eq!(pair.exchange(&mut browser, &mut phone, 3), (0, 0));

    // And a build that did send one - an older one, or a careless one - is not
    // taken from, on either side.
    let call_nonce = [0x44; NONCE_LEN];
    let mut sent_switch = current_capture(1);
    sent_switch["id"] = json!("sent-switch");
    sent_switch["kind"] = json!({ "op": "focus_allowed", "granted": true });
    let request = json!({ "schema": SCHEMA_VERSION, "after": phone.head().get(),
                          "ops": [sent_switch, current_capture(1)] });
    let answer =
        pair.answer(&mut phone, &json!({ "body": pair.seal_call(call_nonce, &request) }), 0);
    assert_eq!(answer["merged"], 1, "the capture, and not the switch: {answer}");
    assert!(!holds(&phone, "sent-switch"));

    let call = pair.call(&browser, 0);
    let mut answered_switch = current_capture(9);
    answered_switch["id"] = json!("answered-switch");
    answered_switch["kind"] =
        json!({ "op": "signal_allowed", "signal": "apps", "allowed": true });
    let body = pair.seal_answer(
        &call,
        &json!({ "schema": SCHEMA_VERSION, "took": true,
                 "ops": [answered_switch, current_capture(2)], "through": 99, "more": false }),
    );
    let took = pair.take(&mut browser, &call, &body).expect("taken");
    assert_eq!(took["merged"], 1, "the capture, and not the switch: {took}");
    assert!(!holds(&browser, "answered-switch"));
    assert!(ops_of(&browser)
        .iter()
        .filter(|op| op.id.as_str().starts_with("phone"))
        .all(|op| !OpKind::stays_on_device(&op.kind)));
}

#[test]
fn a_device_nobody_paired_can_neither_call_nor_read_an_answer() {
    let browser = device("browser", 2);
    let mut phone = device("phone", 2);
    let pair = Pair::new();
    let stranger = secret(13);

    // The stranger calls the phone as itself; the phone looks up the browser it
    // pinned, so the call is opened with the wrong key and refused.
    let call = json(link::call(
        &browser,
        &stranger,
        &public(&pair.listener_secret),
        &nonce(1),
        0,
        0,
        0,
    ));
    let refused = link::answer(
        &mut phone,
        &pair.listener_secret,
        &public(&pair.caller_secret),
        &nonce(2),
        call["body"].as_str().expect("body"),
        0,
    )
    .expect_err("an unpaired call is refused");
    assert!(refused.contains("did not open"), "{refused}");
    assert_eq!(phone.op_count(), 2, "and nothing it carried was merged");

    // A real answer, taken by the stranger with the real call's ticket, does
    // not open either.
    let call = json(link::call(
        &browser,
        &pair.caller_secret,
        &public(&pair.listener_secret),
        &nonce(3),
        0,
        0,
        0,
    ));
    let answer = json(link::answer(
        &mut phone,
        &pair.listener_secret,
        &public(&pair.caller_secret),
        &nonce(4),
        call["body"].as_str().expect("body"),
        0,
    ));
    let mut eavesdropper = Session::new();
    let unread = link::take(
        &mut eavesdropper,
        &stranger,
        &public(&pair.listener_secret),
        &call["ticket"].to_string(),
        answer["body"].as_str().expect("body"),
    )
    .expect_err("an answer sealed for the browser");
    assert!(unread.contains("did not open"), "{unread}");
    assert_eq!(eavesdropper.op_count(), 0);
}

#[test]
fn both_screens_show_the_same_digits_and_a_broken_promise_is_refused() {
    let (browser, phone) = (public(&secret(7)), public(&secret(42)));
    let (browser_nonce, phone_nonce) = ("01".repeat(32), "02".repeat(32));

    let committed = json(link::commit(&secret(42), &browser, &phone_nonce));
    assert_eq!(committed["public"], phone);
    let commit = committed["commit"].as_str().expect("a commitment");

    let on_phone = json(link::pairing_digits(&browser, &phone, &browser_nonce, &phone_nonce));
    let on_browser =
        json(link::checked_digits(commit, &browser, &phone, &browser_nonce, &phone_nonce));
    assert_eq!(on_phone, on_browser);
    let digits = on_phone["digits"].as_str().expect("digits");
    assert!(digits.len() == 7 && digits.as_bytes()[3] == b' ', "{digits}");

    let broken =
        link::checked_digits(commit, &browser, &phone, &browser_nonce, &"03".repeat(32))
            .expect_err("a nonce other than the one promised");
    assert!(broken.contains("promised"), "{broken}");
    assert!(broken.contains("the other device"), "{broken}");
}

#[test]
fn a_code_points_at_the_phone_and_a_typo_is_called_one() {
    let code =
        json(link::where_code("192.168.1.20", 2))["code"].as_str().expect("code").to_owned();
    let found = json(link::find(&code.to_lowercase()));
    assert_eq!(found["host"], "192.168.1.20");
    assert_eq!(found["port"], 47_312);

    let mut typo = code.clone();
    let last = typo.pop().expect("a character");
    typo.push(if last == '0' { '1' } else { '0' });
    let why = link::find(&typo).expect_err("one character wrong");
    assert!(why.contains("typo") && why.contains("the other device"), "{why}");
}

#[test]
fn the_core_picks_the_address_a_code_carries_from_everything_the_surface_found() {
    let picked = json(link::pick(
        r#"[{"name":"rmnet_data0","address":"10.72.18.5"},
            {"name":"wlan0","address":"fe80::1c2a:3bff:fe4d:5e6f"},
            {"name":"lo","address":"127.0.0.1"},
            {"name":"wlan0","address":"192.168.1.20"},
            {"name":"swlan0","address":"192.168.43.1"}]"#,
    ));
    assert_eq!(picked, json!({ "address": "192.168.43.1" }));

    let none = json(link::pick(r#"[{"name":"tun0","address":"10.8.0.2"}]"#));
    assert_eq!(none, json!({ "address": null }));
    assert_eq!(json(link::pick("[]")), json!({ "address": null }));

    let refused = link::pick(r#"{"wlan0":"192.168.1.20"}"#).expect_err("not a list");
    assert!(refused.contains("name"), "{refused}");
}
