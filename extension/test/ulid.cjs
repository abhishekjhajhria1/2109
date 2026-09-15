// Op ids minted in one millisecond come out in the order they were minted.
//
//   node extension/test/ulid.cjs
//
// Ops that share a millisecond fold by id (ADR-0067). With a fresh random part
// per id, a reminder the worker set and then cleared in one millisecond folded
// in whichever order the random characters fell - `worker.cjs` caught it, as a
// check that failed on some runs and not others. Needs no build.

"use strict";

const path = require("path");
const { pathToFileURL } = require("url");

globalThis.crypto ??= require("crypto").webcrypto;

let failures = 0;
let checks = 0;
function check(label, condition, detail = "") {
  checks++;
  if (condition) console.log(`  ok    ${label}`);
  else {
    console.log(`  FAIL  ${label} ${detail}`);
    failures++;
  }
}

const CROCKFORD = /^[0-9A-HJKMNP-TV-Z]{26}$/;

(async () => {
  const src = path.join(__dirname, "..", "src", "lib", "ulid.js");
  const { ulid, id } = await import(pathToFileURL(src).href);

  console.log("op ids keep the order they were minted in\n");

  const at = 1_790_000_000_000;
  const same = Array.from({ length: 2000 }, () => ulid(at));

  const rising = same.every((value, i) => i === 0 || same[i - 1] < value);
  check("two thousand ids in one millisecond rise in the order they were made", rising);
  check("so every one is different", new Set(same).size === same.length);
  check("and each is 26 characters of Crockford base32", same.every((v) => CROCKFORD.test(v)),
    same.find((v) => !CROCKFORD.test(v)));
  check("with the millisecond in the first ten",
    same.every((v) => v.slice(0, 10) === same[0].slice(0, 10)));

  const next = ulid(at + 1);
  check("the next millisecond sorts after all of them", same.every((v) => v < next));

  const earlier = ulid(at - 1);
  check("and an earlier one sorts before them, whatever was minted last",
    same.every((v) => earlier < v));

  const [first, second] = [id("op", 7), id("op", 7)];
  check("prefixed ids keep the order too", first < second, `${first} ${second}`);

  // Two workers are two sequences. Nothing here promises order across them,
  // and nothing needs it: a worker takes longer than a millisecond to start.
  check("the time part reads back as the instant", ulid(0).startsWith("0000000000"));

  console.log(failures ? `\n${failures} of ${checks} FAILED` : `\n${checks} checks\n\nALL PASS`);
  process.exit(failures ? 1 : 0);
})();
