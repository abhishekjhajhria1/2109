//! Prints a QR code's rows for the text given, one row per line, `1` dark.
//!
//! ```text
//! cargo run -p brain-link --example qr -- "https://example.test/j/ABCD2345"
//! ```
//!
//! How the encoder was checked against an independent reader: rows printed
//! here, drawn to a PNG with a four-module quiet zone, and read back by
//! OpenCV's `QRCodeDetector` for every version this encoder makes.

fn main() {
    let text = std::env::args().nth(1).unwrap_or_default();
    match brain_link::qr::Qr::encode(text.as_bytes()) {
        Ok(qr) => {
            for row in qr.rows() {
                println!("{row}");
            }
        }
        Err(e) => eprintln!("{e}"),
    }
}
