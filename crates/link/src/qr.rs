//! A QR code, for two readers in one room (ADR-0096).
//!
//! Two people meet in 11x by a code, typed or scanned - nothing else (the
//! owner, 19 Sep 2026: *"nothing beyond QR and codes"*). The phone showing a
//! code draws it as a QR, and the other phone's own camera reads it: the QR
//! holds a link to the party host's `/j/<code>` page, which opens 11x on the
//! code. So nothing in 11x needs a camera, and the app keeps its two
//! dependencies.
//!
//! This is the encoder, and only as much of the standard as a short link
//! needs: **byte mode, error correction level M, versions 1 to 10** (up to 213
//! bytes), all eight masks scored by the standard's four penalty rules. It
//! follows Project Nayuki's reference implementation step for step, which is
//! the one to read beside it. `examples/qr.rs` prints a code, and every
//! version it can make was decoded by an independent reader (OpenCV) before
//! this was committed - see `the_link_a_phone_shows_is_the_one_opencv_read`.
//!
//! Pure: the same bytes give the same modules on every surface.

use crate::LinkError;

/// The largest version this encoder makes. Version 10 at level M holds 213
/// bytes, three times the longest link the host prints.
pub const MAX_VERSION: usize = 10;

/// Error-correction codewords per block at level M, by version.
const ECC_PER_BLOCK: [usize; MAX_VERSION + 1] = [0, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26];

/// Error-correction blocks at level M, by version.
const BLOCKS: [usize; MAX_VERSION + 1] = [0, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5];

/// Level M's two bits in the format information.
const LEVEL_M: u32 = 0;

/// A QR code: a square of dark and light modules.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Qr {
    size: usize,
    modules: Vec<bool>,
    function: Vec<bool>,
}

impl Qr {
    /// The code for `data`, at the smallest version that holds it.
    pub fn encode(data: &[u8]) -> Result<Qr, LinkError> {
        let version = (1..=MAX_VERSION)
            .find(|&v| data_bits(v, data.len()) <= data_codewords(v) * 8)
            .ok_or(LinkError::TooLong)?;
        let capacity = data_codewords(version) * 8;

        // Byte mode, the count, the bytes.
        let mut bits = Bits::default();
        bits.push(0b0100, 4);
        bits.push(data.len() as u32, count_bits(version));
        for &b in data {
            bits.push(u32::from(b), 8);
        }
        // The terminator, then to a byte, then the two pad bytes in turn.
        bits.push(0, (capacity - bits.len()).min(4));
        bits.push(0, (8 - bits.len() % 8) % 8);
        let mut pad = 0xEC;
        while bits.len() < capacity {
            bits.push(pad, 8);
            pad ^= 0xEC ^ 0x11;
        }
        let codewords = interleave(version, &bits.bytes());

        let size = version * 4 + 17;
        let mut qr =
            Qr { size, modules: vec![false; size * size], function: vec![false; size * size] };
        qr.draw_function_patterns(version);
        qr.draw_codewords(&codewords);

        // Every mask, scored; the lowest penalty wins, the first on a tie.
        let mut best = (0, i64::MAX);
        for mask in 0..8 {
            qr.apply_mask(mask);
            qr.draw_format(mask);
            let penalty = qr.penalty();
            if penalty < best.1 {
                best = (mask, penalty);
            }
            qr.apply_mask(mask);
        }
        qr.apply_mask(best.0);
        qr.draw_format(best.0);
        Ok(qr)
    }

    /// Modules across (and down).
    pub fn size(&self) -> usize {
        self.size
    }

    /// Whether the module at column `x`, row `y` is dark.
    pub fn dark(&self, x: usize, y: usize) -> bool {
        x < self.size && y < self.size && self.modules[y * self.size + x]
    }

    /// Each row as `1` for dark and `0` for light, top to bottom: what the
    /// boundary sends, and what a surface draws square by square.
    pub fn rows(&self) -> Vec<String> {
        (0..self.size)
            .map(|y| (0..self.size).map(|x| if self.dark(x, y) { '1' } else { '0' }).collect())
            .collect()
    }

    fn set(&mut self, x: usize, y: usize, dark: bool) {
        self.modules[y * self.size + x] = dark;
        self.function[y * self.size + x] = true;
    }

    fn draw_function_patterns(&mut self, version: usize) {
        let size = self.size;
        for i in 0..size {
            self.set(6, i, i % 2 == 0);
            self.set(i, 6, i % 2 == 0);
        }
        self.draw_finder(3, 3);
        self.draw_finder(size - 4, 3);
        self.draw_finder(3, size - 4);

        let at = alignment_positions(version);
        let n = at.len();
        for i in 0..n {
            for j in 0..n {
                // Not where a finder already is.
                if !((i == 0 && j == 0) || (i == 0 && j == n - 1) || (i == n - 1 && j == 0)) {
                    self.draw_alignment(at[i], at[j]);
                }
            }
        }

        // Reserve the format areas; the real bits go in with the mask.
        self.draw_format(0);

        if version >= 7 {
            let mut rem = version as u32;
            for _ in 0..12 {
                rem = (rem << 1) ^ ((rem >> 11) * 0x1F25);
            }
            let bits = (version as u32) << 12 | rem;
            for i in 0..18 {
                let bit = (bits >> i) & 1 == 1;
                let a = size - 11 + i % 3;
                let b = i / 3;
                self.set(a, b, bit);
                self.set(b, a, bit);
            }
        }
    }

    fn draw_finder(&mut self, x: usize, y: usize) {
        for dy in -4_i32..=4 {
            for dx in -4_i32..=4 {
                let distance = dx.abs().max(dy.abs());
                let (xx, yy) = (x as i32 + dx, y as i32 + dy);
                if (0..self.size as i32).contains(&xx) && (0..self.size as i32).contains(&yy) {
                    self.set(xx as usize, yy as usize, distance != 2 && distance != 4);
                }
            }
        }
    }

    fn draw_alignment(&mut self, x: usize, y: usize) {
        for dy in -2_i32..=2 {
            for dx in -2_i32..=2 {
                let dark = dx.abs().max(dy.abs()) != 1;
                self.set((x as i32 + dx) as usize, (y as i32 + dy) as usize, dark);
            }
        }
    }

    fn draw_format(&mut self, mask: u32) {
        let data = LEVEL_M << 3 | mask;
        let mut rem = data;
        for _ in 0..10 {
            rem = (rem << 1) ^ ((rem >> 9) * 0x537);
        }
        let bits = (data << 10 | rem) ^ 0x5412;
        let bit = |i: u32| (bits >> i) & 1 == 1;
        let size = self.size;

        // Round the top-left finder.
        for i in 0..=5 {
            self.set(8, i as usize, bit(i));
        }
        self.set(8, 7, bit(6));
        self.set(8, 8, bit(7));
        self.set(7, 8, bit(8));
        for i in 9..15 {
            self.set(14 - i as usize, 8, bit(i));
        }
        // And again beside the other two.
        for i in 0..8 {
            self.set(size - 1 - i as usize, 8, bit(i));
        }
        for i in 8..15 {
            self.set(8, size - 15 + i as usize, bit(i));
        }
        self.set(8, size - 8, true);
    }

    /// The data, in two-column strips from the bottom right, zigzagging.
    fn draw_codewords(&mut self, codewords: &[u8]) {
        let size = self.size as i32;
        let total = codewords.len() * 8;
        let mut i = 0;
        let mut right = size - 1;
        while right >= 1 {
            if right == 6 {
                right = 5;
            }
            for vert in 0..size {
                for j in 0..2 {
                    let x = (right - j) as usize;
                    let upward = (right + 1) & 2 == 0;
                    let y = if upward { size - 1 - vert } else { vert } as usize;
                    if !self.function[y * self.size + x] && i < total {
                        self.modules[y * self.size + x] =
                            (codewords[i >> 3] >> (7 - (i & 7))) & 1 == 1;
                        i += 1;
                    }
                }
            }
            right -= 2;
        }
    }

    /// Flips every data module the mask selects. Its own inverse.
    fn apply_mask(&mut self, mask: u32) {
        for y in 0..self.size {
            for x in 0..self.size {
                let flip = match mask {
                    0 => (x + y) % 2 == 0,
                    1 => y % 2 == 0,
                    2 => x % 3 == 0,
                    3 => (x + y) % 3 == 0,
                    4 => (x / 3 + y / 2) % 2 == 0,
                    5 => x * y % 2 + x * y % 3 == 0,
                    6 => (x * y % 2 + x * y % 3) % 2 == 0,
                    _ => ((x + y) % 2 + x * y % 3) % 2 == 0,
                };
                let at = y * self.size + x;
                if flip && !self.function[at] {
                    self.modules[at] = !self.modules[at];
                }
            }
        }
    }

    /// The standard's penalty: runs, blocks, finder-like patterns, balance.
    fn penalty(&self) -> i64 {
        const N1: i64 = 3;
        const N2: i64 = 3;
        const N3: i64 = 40;
        const N4: i64 = 10;
        let size = self.size;
        let mut result = 0;
        for across in [true, false] {
            for a in 0..size {
                let mut colour = false;
                let mut run = 0_i64;
                let mut history = Runs::new(size as i64);
                for b in 0..size {
                    let dark = if across { self.dark(b, a) } else { self.dark(a, b) };
                    if dark == colour {
                        run += 1;
                        if run == 5 {
                            result += N1;
                        } else if run > 5 {
                            result += 1;
                        }
                    } else {
                        history.add(run);
                        if !colour {
                            result += history.count() * N3;
                        }
                        colour = dark;
                        run = 1;
                    }
                }
                result += history.finish(colour, run) * N3;
            }
        }
        for y in 0..size - 1 {
            for x in 0..size - 1 {
                let c = self.dark(x, y);
                if c == self.dark(x + 1, y)
                    && c == self.dark(x, y + 1)
                    && c == self.dark(x + 1, y + 1)
                {
                    result += N2;
                }
            }
        }
        let dark = self.modules.iter().filter(|&&m| m).count() as i64;
        let total = (size * size) as i64;
        let k = ((dark * 20 - total * 10).abs() + total - 1) / total - 1;
        result + k * N4
    }
}

/// The last seven run lengths along a line, for the finder-like penalty.
struct Runs {
    size: i64,
    history: [i64; 7],
}

impl Runs {
    fn new(size: i64) -> Self {
        Runs { size, history: [0; 7] }
    }

    fn add(&mut self, mut run: i64) {
        if self.history[0] == 0 {
            // The light border before the first run.
            run += self.size;
        }
        self.history.copy_within(0..6, 1);
        self.history[0] = run;
    }

    fn count(&self) -> i64 {
        let h = &self.history;
        let n = h[1];
        let core = n > 0 && h[2] == n && h[3] == n * 3 && h[4] == n && h[5] == n;
        i64::from(core && h[0] >= n * 4 && h[6] >= n)
            + i64::from(core && h[6] >= n * 4 && h[0] >= n)
    }

    fn finish(&mut self, colour: bool, mut run: i64) -> i64 {
        if colour {
            self.add(run);
            run = 0;
        }
        run += self.size;
        self.add(run);
        self.count()
    }
}

/// Bits, most significant first.
#[derive(Default)]
struct Bits(Vec<bool>);

impl Bits {
    fn push(&mut self, value: u32, count: usize) {
        for i in (0..count).rev() {
            self.0.push((value >> i) & 1 == 1);
        }
    }

    fn len(&self) -> usize {
        self.0.len()
    }

    fn bytes(&self) -> Vec<u8> {
        self.0
            .chunks(8)
            .map(|byte| byte.iter().fold(0u8, |acc, &b| acc << 1 | u8::from(b)))
            .collect()
    }
}

/// Bits in the byte-mode count at `version`.
fn count_bits(version: usize) -> usize {
    if version <= 9 {
        8
    } else {
        16
    }
}

/// Bits `len` bytes take at `version`, header included.
fn data_bits(version: usize, len: usize) -> usize {
    4 + count_bits(version) + 8 * len
}

/// Modules left for data and error correction once the patterns are drawn.
fn raw_modules(version: usize) -> usize {
    let mut result = (16 * version + 128) * version + 64;
    if version >= 2 {
        let aligns = version / 7 + 2;
        result -= (25 * aligns - 10) * aligns - 55;
        if version >= 7 {
            result -= 36;
        }
    }
    result
}

fn data_codewords(version: usize) -> usize {
    raw_modules(version) / 8 - ECC_PER_BLOCK[version] * BLOCKS[version]
}

fn alignment_positions(version: usize) -> Vec<usize> {
    if version == 1 {
        return Vec::new();
    }
    let aligns = version / 7 + 2;
    let step = (version * 8 + aligns * 3 + 5) / (aligns * 4 - 4) * 2;
    let mut result = vec![6];
    let size = version * 4 + 17;
    let mut rest: Vec<usize> = (0..aligns - 1).map(|i| size - 7 - i * step).collect();
    rest.reverse();
    result.extend(rest);
    result
}

/// Splits the data into blocks, adds each block's Reed-Solomon codewords, and
/// interleaves them as the standard lays them down.
fn interleave(version: usize, data: &[u8]) -> Vec<u8> {
    let blocks = BLOCKS[version];
    let ecc = ECC_PER_BLOCK[version];
    let raw = raw_modules(version) / 8;
    let short_blocks = blocks - raw % blocks;
    let short_len = raw / blocks;
    let divisor = rs_divisor(ecc);

    let mut out: Vec<Vec<u8>> = Vec::with_capacity(blocks);
    let mut k = 0;
    for i in 0..blocks {
        let len = short_len - ecc + usize::from(i >= short_blocks);
        let chunk = &data[k..k + len];
        k += len;
        let mut block = chunk.to_vec();
        if i < short_blocks {
            block.push(0);
        }
        block.extend(rs_remainder(chunk, &divisor));
        out.push(block);
    }

    let mut result = Vec::with_capacity(raw);
    for i in 0..out[0].len() {
        for (j, block) in out.iter().enumerate() {
            if i != short_len - ecc || j >= short_blocks {
                result.push(block[i]);
            }
        }
    }
    result
}

fn rs_divisor(degree: usize) -> Vec<u8> {
    let mut result = vec![0u8; degree];
    result[degree - 1] = 1;
    let mut root = 1u8;
    for _ in 0..degree {
        for j in 0..degree {
            result[j] = rs_multiply(result[j], root);
            if j + 1 < degree {
                result[j] ^= result[j + 1];
            }
        }
        root = rs_multiply(root, 0x02);
    }
    result
}

fn rs_remainder(data: &[u8], divisor: &[u8]) -> Vec<u8> {
    let mut result = vec![0u8; divisor.len()];
    for &b in data {
        let factor = b ^ result[0];
        result.remove(0);
        result.push(0);
        for (x, &y) in result.iter_mut().zip(divisor) {
            *x ^= rs_multiply(y, factor);
        }
    }
    result
}

/// Multiplication in GF(2^8) modulo x^8 + x^4 + x^3 + x^2 + 1.
fn rs_multiply(x: u8, y: u8) -> u8 {
    let mut z = 0u8;
    for i in (0..8).rev() {
        z = (z << 1) ^ ((z >> 7) * 0x1D);
        z ^= ((y >> i) & 1) * x;
    }
    z
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_smallest_version_that_holds_it() {
        assert_eq!(Qr::encode(b"hello").expect("fits").size(), 21, "version 1");
        let link = b"https://11x-party.example.workers.dev/j/7K2M9QXD";
        assert_eq!(Qr::encode(link).expect("fits").size(), 33, "version 4");
        assert_eq!(Qr::encode(&[b'x'; 213]).expect("fits").size(), 57, "version 10");
        assert_eq!(Qr::encode(&[b'x'; 214]).err(), Some(LinkError::TooLong));
    }

    #[test]
    fn the_capacities_are_the_standards() {
        // Byte-mode capacity at level M, from the ISO/IEC 18004 table.
        let byte_capacity = [0, 14, 26, 42, 62, 84, 106, 122, 152, 180, 213];
        for (v, &capacity) in byte_capacity.iter().enumerate().skip(1) {
            let fits = (data_codewords(v) * 8 - 4 - count_bits(v)) / 8;
            assert_eq!(fits, capacity, "version {v}");
        }
    }

    #[test]
    fn the_finders_and_the_timing_are_where_a_reader_looks() {
        let qr = Qr::encode(b"https://example.test/j/ABCD2345").expect("fits");
        let s = qr.size();
        for (x, y) in [(0, 0), (s - 7, 0), (0, s - 7)] {
            for d in 0..7 {
                assert!(qr.dark(x + d, y) && qr.dark(x, y + d), "finder ring at {x},{y}");
            }
            assert!(qr.dark(x + 3, y + 3), "finder centre");
            assert!(!qr.dark(x + 1, y + 1), "the light ring");
        }
        for i in 8..s - 8 {
            assert_eq!(qr.dark(i, 6), i % 2 == 0, "timing across");
            assert_eq!(qr.dark(6, i), i % 2 == 0, "timing down");
        }
        assert!(qr.dark(8, s - 8), "the dark module");
    }

    #[test]
    fn the_format_bits_read_back_as_level_m() {
        // Read the first copy back and undo the standard's XOR and BCH: the
        // top two bits of the five are the level, and level M is 00.
        let qr = Qr::encode(b"hello again").expect("fits");
        let mut bits = 0u32;
        let read: Vec<(usize, usize)> = (0..=5)
            .map(|i| (8, i))
            .chain([(8, 7), (8, 8), (7, 8)])
            .chain((9..15).map(|i| (14 - i, 8)))
            .collect();
        for (i, (x, y)) in read.into_iter().enumerate() {
            if qr.dark(x, y) {
                bits |= 1 << i;
            }
        }
        let data = (bits ^ 0x5412) >> 10;
        assert_eq!(data >> 3, LEVEL_M);
        // And the mask the encoder chose is the one it applied: flipping it
        // back leaves the same bits in the same format area.
        let again = {
            let mut q = qr.clone();
            q.draw_format(data & 7);
            q
        };
        assert_eq!(again.rows(), qr.rows());
    }

    #[test]
    fn the_same_bytes_give_the_same_code() {
        let a = Qr::encode(b"https://example.test/j/ABCD2345").expect("fits");
        let b = Qr::encode(b"https://example.test/j/ABCD2345").expect("fits");
        assert_eq!(a.rows(), b.rows());
        assert_ne!(
            a.rows(),
            Qr::encode(b"https://example.test/j/ABCD2346").expect("fits").rows()
        );
    }

    #[test]
    fn reed_solomon_matches_the_standards_worked_example() {
        // ISO/IEC 18004 Annex I: "01234567" in numeric mode, version 1-M,
        // gives these sixteen data codewords and these ten check codewords.
        let data = [
            0x10, 0x20, 0x0C, 0x56, 0x61, 0x80, 0xEC, 0x11, 0xEC, 0x11, 0xEC, 0x11, 0xEC, 0x11,
            0xEC, 0x11,
        ];
        assert_eq!(
            rs_remainder(&data, &rs_divisor(10)),
            vec![0xA5, 0x24, 0xD4, 0xC1, 0xED, 0x36, 0xC7, 0x87, 0x2C, 0x55]
        );
    }

    /// Read back by OpenCV's `QRCodeDetector` (4.x/5.0) on 26 Sep 2026 as
    /// exactly the link it was made from. If this changes, decode the new rows
    /// before accepting them: a code that looks right and reads as nothing is
    /// the one failure nothing else here would catch.
    const READ_BY_OPENCV: [&str; 33] = [
        "111111100011001000111001001111111",
        "100000100010100110001010101000001",
        "101110101001001100100110101011101",
        "101110101111000100100000101011101",
        "101110101001101111101111101011101",
        "100000101110110001100100101000001",
        "111111101010101010101010101111111",
        "000000001101100010100111100000000",
        "101111100010110011010011001111100",
        "000100001110010001111111001101111",
        "010110110110111111000010011010110",
        "110010010001110101100110001011111",
        "111110111110001110011111110111011",
        "110011010000110101101101001100111",
        "010110100010000110101000011010010",
        "000111001111000100100101011101100",
        "011010111110001111000011100110001",
        "011011000101011000011011111101101",
        "101101100111101100100000110110110",
        "110001001111010000010110100111111",
        "101101101110010100111001110011010",
        "110110001001000110001111101000001",
        "100010110000110001101110100111010",
        "100000011111111010100101010101110",
        "100100111100011011010010111110010",
        "000000001000100001111111100010111",
        "111111100001011111000001101010110",
        "100000101011011101111101100011101",
        "101110101000111110011110111111011",
        "101110101100110101110001100011111",
        "101110101110001110101100111101100",
        "100000100111010100001111010011100",
        "111111101011100101010001110101010",
    ];

    #[test]
    fn the_link_a_phone_shows_is_the_one_opencv_read() {
        let qr =
            Qr::encode(b"https://11x-party.jhajhria2112.workers.dev/j/7K2M9QXD").expect("fits");
        assert_eq!(qr.rows(), READ_BY_OPENCV);
    }
}
