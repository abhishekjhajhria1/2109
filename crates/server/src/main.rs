//! Runs the server.
//!
//! ```text
//! BRAIN_ROOT=./var BRAIN_CONTENT=./content cargo run -p brain-server
//! ```
//!
//! Everything is an environment variable and everything has a default, so the
//! zero-argument form runs. The banner below prints what it actually chose -
//! a server that starts silently is one nobody can tell is misconfigured.

use brain_server::{serve, App};

fn main() -> Result<(), String> {
    let addr = std::env::var("BRAIN_ADDR").unwrap_or_else(|_| "127.0.0.1:8787".to_owned());
    let root = std::env::var("BRAIN_ROOT").unwrap_or_else(|_| "var".to_owned());
    let content = std::env::var("BRAIN_CONTENT").unwrap_or_else(|_| "content".to_owned());
    let threads =
        std::env::var("BRAIN_THREADS").ok().and_then(|value| value.parse().ok()).unwrap_or(8);

    let app = App::new(&root)
        .and_then(|app| app.serving_content(&content))
        .map_err(|error| format!("could not start: {error}"))?;

    let bundles = app.content().len();

    println!("brain-server on http://{addr}");
    println!("  schema   v{}", brain_core::SCHEMA_VERSION);
    println!("  data     {root}/  (logs, blobs, accounts.jsonl)");
    println!("  content  {content}/  {bundles} bundle(s)");
    println!("  threads  {threads}");

    // Said out loud on every start. Something that is quiet about what it is
    // missing is how a gap ends up in production.
    if bundles == 0 {
        println!(
            "  NO CONTENT       nothing at {content}/; clients fall back to what they ship"
        );
    }
    println!("  NO TLS           terminate it in front");
    println!("  NO RATE LIMIT    put something in front of /v1/login too");
    println!("  ONE PROCESS      no file locking; two servers over one root corrupt it");

    serve(app, &addr, threads)
}
