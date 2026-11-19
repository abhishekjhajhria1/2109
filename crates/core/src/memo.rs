//! A memo (ADR-0160): what a query read out of a text, kept until the text
//! changes, so a screen that asks again does not pay to read it again.
//!
//! Finding the dates in a note or in a kept page means tokenising every line
//! of it. A refresh asks for those dates half a dozen times (what is coming
//! up, the day, the go-ahead list, your things), and on a year of notes and
//! kept pages that reading was almost the whole cost of a refresh - a third
//! of a second on a fast machine. The text of nearly every note and page is
//! the same from one refresh to the next, so each is read once.
//!
//! # Why this is not derived state, and cannot go stale
//!
//! - **It is a pure function's result, keyed by its whole input.** Every
//!   entry is stored with a fingerprint of the text it was read from (and the
//!   offset and anchor it was read with). A different text is a different
//!   fingerprint, so an old reading is never handed back for a new text; no
//!   op has to remember to clear anything.
//! - **Answers are the same with or without it.** A session that replays the
//!   log from nothing gives byte-identical answers to one whose memo is warm;
//!   `a_warm_memo_answers_as_a_fresh_replay_does` in `things.rs` holds that.
//! - **It is never written anywhere.** Cloning a projection drops it,
//!   comparing ignores it, and a rebuild starts without it.
//!
//! Interior mutability is used so that reading stays `&self`: a query does
//! not change what the log says, and nothing a reader can see depends on
//! whether the memo was warm.

use std::cell::RefCell;
use std::collections::BTreeMap;

/// A fingerprint of some text: FNV-1a over its bytes. Not a secret and not a
/// checksum against tampering - only a cheap way to tell one text from the
/// next, with a 64-bit space that a phone's worth of notes will not collide
/// in.
pub fn print(parts: &[&[u8]]) -> u64 {
    let mut hash: u64 = 0xcbf2_9ce4_8422_2325;
    for part in parts {
        for byte in *part {
            hash ^= u64::from(*byte);
            hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
        }
        // A separator, so ("ab", "c") and ("a", "bc") differ.
        hash ^= 0xff;
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    hash
}

/// What was read from each keyed text, with the fingerprint it was read at.
pub struct Memo<K, V> {
    held: RefCell<BTreeMap<K, (u64, V)>>,
}

impl<K: Ord, V: Clone> Memo<K, V> {
    /// The reading for `key` at this `fingerprint`, made by `read` only when
    /// the memo holds none for exactly that fingerprint.
    pub fn get(&self, key: K, fingerprint: u64, read: impl FnOnce() -> V) -> V {
        if let Some((at, value)) = self.held.borrow().get(&key) {
            if *at == fingerprint {
                return value.clone();
            }
        }
        let value = read();
        self.held.borrow_mut().insert(key, (fingerprint, value.clone()));
        value
    }

    /// How many readings are held.
    pub fn len(&self) -> usize {
        self.held.borrow().len()
    }

    /// Whether nothing is held.
    pub fn is_empty(&self) -> bool {
        self.held.borrow().is_empty()
    }
}

impl<K, V> Default for Memo<K, V> {
    fn default() -> Self {
        Self { held: RefCell::new(BTreeMap::new()) }
    }
}

/// A clone starts with nothing remembered: the memo is not part of what a
/// projection *is*.
impl<K, V> Clone for Memo<K, V> {
    fn clone(&self) -> Self {
        Self::default()
    }
}

impl<K, V> std::fmt::Debug for Memo<K, V> {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "Memo({} held)", self.held.borrow().len())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_text_is_read_once_until_it_changes() {
        let memo: Memo<&str, usize> = Memo::default();
        let mut reads = 0;
        let mut read = |text: &str| {
            let at = print(&[text.as_bytes()]);
            memo.get("note", at, || {
                reads += 1;
                text.len()
            })
        };
        assert_eq!(read("due 12 Dec"), 10);
        assert_eq!(read("due 12 Dec"), 10);
        assert_eq!(read("due 13 Dec, room 4"), 18);
        assert_eq!(reads, 2, "the same text was read once");
    }

    #[test]
    fn where_a_part_ends_is_part_of_the_fingerprint() {
        assert_ne!(print(&[b"ab", b"c"]), print(&[b"a", b"bc"]));
        assert_eq!(print(&[b"ab", b"c"]), print(&[b"ab", b"c"]));
    }

    #[test]
    fn a_clone_remembers_nothing() {
        let memo: Memo<u8, u8> = Memo::default();
        memo.get(1, 7, || 9);
        assert_eq!(memo.len(), 1);
        assert!(memo.clone().is_empty());
    }
}
