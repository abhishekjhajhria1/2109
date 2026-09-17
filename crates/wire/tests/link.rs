//! A paired browser and phone trading ops, end to end (ADR-0069).
//!
//! Both sides go through `brain_wire::link` exactly as the two surfaces do: the
//! browser through WASM, the phone through C. What is asserted is what the
//! reader would notice - both devices hold the same ops and give the same
//! answers - and the three ways an exchange quietly goes wrong: sending
//! something twice, stalling part-way, and trusting a device nobody paired.

use brain_core::session::Session;
use brain_link::{from_base64, from_hex, Channel, Direction, Secret};
use brain_wire::link;
use serde_json::Value;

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

/// A device that has saved `count` things of its own.
fn device(name: &str, count: u32) -> Session {
    let mut session = Session::new();
    for n in 0..count {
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
        brain_wire::append(&mut session, &op).expect("it records");
    }
    session
}

struct Pair {
    browser_secret: String,
    phone_secret: String,
    /// The browser's two cursors: how far the phone has taken the browser's log,
    /// and how far the browser has taken the phone's.
    mine_after: u64,
    theirs_after: u64,
    rounds: usize,
}

impl Pair {
    fn new() -> Self {
        Self {
            browser_secret: secret(7),
            phone_secret: secret(42),
            mine_after: 0,
            theirs_after: 0,
            rounds: 0,
        }
    }

    /// One call and its answer. Returns (merged on the phone, merged on the browser, more).
    fn round(
        &mut self,
        browser: &mut Session,
        phone: &mut Session,
        limit: usize,
    ) -> (u64, u64, bool) {
        self.rounds += 1;
        let (browser_public, phone_public) =
            (public(&self.browser_secret), public(&self.phone_secret));

        let call = json(link::call(
            browser,
            &self.browser_secret,
            &phone_public,
            &nonce(self.rounds),
            self.mine_after,
            self.theirs_after,
            limit,
        ));
        let answer = json(link::answer(
            phone,
            &self.phone_secret,
            &browser_public,
            &nonce(self.rounds + 100),
            call["body"].as_str().expect("a body"),
            limit,
        ));
        let took = json(link::take(
            browser,
            &self.browser_secret,
            &phone_public,
            answer["body"].as_str().expect("a body"),
            call["through"].as_u64().expect("through"),
            call["more"].as_bool().expect("more"),
        ));

        self.mine_after = took["mine_after"].as_u64().expect("a cursor");
        self.theirs_after = took["theirs_after"].as_u64().expect("a cursor");
        (
            answer["merged"].as_u64().expect("a count"),
            took["merged"].as_u64().expect("a count"),
            took["more"].as_bool().expect("more"),
        )
    }

    /// Calls until neither side has more. Returns the totals merged each way.
    fn exchange(
        &mut self,
        browser: &mut Session,
        phone: &mut Session,
        limit: usize,
    ) -> (u64, u64) {
        let (mut to_phone, mut to_browser) = (0, 0);
        for _ in 0..100 {
            let (a, b, more) = self.round(browser, phone, limit);
            to_phone += a;
            to_browser += b;
            if !more {
                return (to_phone, to_browser);
            }
        }
        panic!("the exchange never settled");
    }
}

fn same_answers(browser: &Session, phone: &Session) {
    assert_eq!(browser.op_count(), phone.op_count(), "both hold every op");
    assert_eq!(
        brain_wire::library(browser).expect("library"),
        brain_wire::library(phone).expect("library"),
        "and the library reads the same on both"
    );
    assert_eq!(
        brain_wire::to_do(browser, NOW + 30.0 * 86_400_000.0, 330).expect("to do"),
        brain_wire::to_do(phone, NOW + 30.0 * 86_400_000.0, 330).expect("to do"),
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
fn nothing_is_echoed_back_and_a_second_exchange_carries_nothing() {
    let mut browser = device("browser", 3);
    let mut phone = device("phone", 2);
    let mut pair = Pair::new();
    pair.exchange(&mut browser, &mut phone, 0);

    // The browser's cursor moved past the phone's ops it just took, so the next
    // call sends the phone nothing - not its own ops back.
    assert_eq!(pair.mine_after, browser.head().get());

    let call = json(link::call(
        &browser,
        &pair.browser_secret,
        &public(&pair.phone_secret),
        &nonce(9),
        pair.mine_after,
        pair.theirs_after,
        0,
    ));
    let answering = Channel::listener(
        &Secret::from_bytes(from_hex("phone", &pair.phone_secret).expect("hex")),
        &from_hex("browser", &public(&pair.browser_secret)).expect("hex"),
    )
    .expect("keys");
    let opened = answering
        .open(
            Direction::ToListener,
            &from_base64(call["body"].as_str().expect("body")).expect("b64"),
        )
        .expect("opens");
    let request: Value = serde_json::from_slice(&opened).expect("json");
    assert_eq!(request["ops"].as_array().expect("ops").len(), 0, "{request}");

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
    let call = json(link::call(
        &browser,
        &pair.browser_secret,
        &public(&pair.phone_secret),
        &nonce(1),
        0,
        0,
        5,
    ));
    json(link::answer(
        &mut phone,
        &pair.phone_secret,
        &public(&pair.browser_secret),
        &nonce(2),
        call["body"].as_str().expect("body"),
        5,
    ));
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
fn a_device_nobody_paired_can_neither_call_nor_read_an_answer() {
    let browser = device("browser", 2);
    let mut phone = device("phone", 2);
    let pair = Pair::new();
    let stranger = secret(13);

    // The stranger calls the phone as itself; the phone looks up the browser it
    // pinned, so the call is opened with the wrong key and refused.
    let call =
        json(link::call(&browser, &stranger, &public(&pair.phone_secret), &nonce(1), 0, 0, 0));
    let refused = link::answer(
        &mut phone,
        &pair.phone_secret,
        &public(&pair.browser_secret),
        &nonce(2),
        call["body"].as_str().expect("body"),
        0,
    )
    .expect_err("an unpaired call is refused");
    assert!(refused.contains("did not open"), "{refused}");
    assert_eq!(phone.op_count(), 2, "and nothing it carried was merged");

    // A real answer, taken by the stranger, does not open either.
    let call = json(link::call(
        &browser,
        &pair.browser_secret,
        &public(&pair.phone_secret),
        &nonce(3),
        0,
        0,
        0,
    ));
    let answer = json(link::answer(
        &mut phone,
        &pair.phone_secret,
        &public(&pair.browser_secret),
        &nonce(4),
        call["body"].as_str().expect("body"),
        0,
    ));
    let mut eavesdropper = Session::new();
    let unread = link::take(
        &mut eavesdropper,
        &stranger,
        &public(&pair.phone_secret),
        answer["body"].as_str().expect("body"),
        0,
        false,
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
    assert!(why.contains("typo"), "{why}");
}
