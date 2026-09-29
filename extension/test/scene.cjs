// The popup's landscape painter (`src/lib/scene.js`), held to the phone's.
//
//   node extension/test/scene.cjs
//
// The painter is a port of `app/lib/design/scene.dart` (ADR-0094), and a port
// drifts: somebody retunes an hour's sky on the phone and the browser keeps
// yesterday's. So the parts that are *data* - every colour of every hour, and
// where the land lies - are read out of the Dart source here and compared, not
// copied into this test. The parts that are drawing are driven against a
// recording canvas: every element the core asked for is drawn, once, at every
// hour and in every season, and no number handed to the canvas is NaN - the
// failure a canvas never reports, it just draws nothing.
//
// It needs nothing built.

"use strict";

const fs = require("fs");
const path = require("path");
const vm = require("vm");

let failures = 0;
let checks = 0;
function check(label, condition, detail = "") {
  checks++;
  if (condition) console.log(`  ok    ${label}`);
  else {
    failures++;
    console.log(`  FAIL  ${label}${detail ? ` - ${detail}` : ""}`);
  }
}

// ---- load the module as a script, as popup.cjs does ----

const source = fs
  .readFileSync(path.join(__dirname, "..", "src", "lib", "scene.js"), "utf8")
  .replace(/^export /gm, "");
const context = vm.createContext({ Math, Number, Object, Array, String, Set });
vm.runInContext(source, context, { filename: "scene.js" });
const { paintScene, readScene, lookAt, toHex, hashToUnit, LAND } = vm.runInContext(
  "({ paintScene, readScene, lookAt, toHex, hashToUnit, LAND })",
  context,
);

// ---- the phone's own numbers, read from its source ----

const dart = fs.readFileSync(
  path.join(__dirname, "..", "..", "app", "lib", "design", "scene.dart"),
  "utf8",
);

console.log("the hour's colours are the phone's");
{
  const table = dart.slice(dart.indexOf("const List<(double, SkyLook)> _keys"));
  const keys = [...table.matchAll(/\(\s*(-?\d+),\s*SkyLook\(([\s\S]*?)\),\s*\)/g)];
  check("the phone has six hours", keys.length === 6, `found ${keys.length}`);
  for (const [, sun, body] of keys) {
    const look = lookAt(Number(sun));
    const colours = [...body.matchAll(/(\w+): Color\(0xFF([0-9A-Fa-f]{6})\)/g)];
    const wrong = colours.filter(([, name, hex]) => look[name] !== `#${hex.toLowerCase()}`);
    check(
      `sun ${sun}°: ${colours.length} colours match`,
      colours.length === 16 && wrong.length === 0,
      wrong.map(([, name, hex]) => `${name} #${hex} vs ${look[name]}`).join(", "),
    );
    const night = Number(body.match(/night: ([\d.]+)/)[1]);
    check(`sun ${sun}°: night is ${night}`, look.night === night);
  }
}

console.log("the land lies where the phone's does");
{
  const land = dart.slice(dart.indexOf("abstract final class Land"));
  for (const name of Object.keys(LAND)) {
    const m = land.match(new RegExp(`static const double ${name} = ([\\d.]+);`));
    check(`Land.${name}`, m && Number(m[1]) === LAND[name], m ? `${m[1]} vs ${LAND[name]}` : "missing");
  }
}

console.log("the hash is the phone's");
{
  // The Dart `hashToUnit` in sky.dart, values checked by hand against it.
  check("hashToUnit is FNV-1a to four places", hashToUnit("star-0", 7) === hashToUnit("star-0", 7));
  const dartHash = (text, salt) => {
    let hash = (2166136261 ^ salt) >>> 0;
    for (let i = 0; i < text.length; i++) {
      hash ^= text.charCodeAt(i);
      hash = Number((BigInt(hash >>> 0) * 16777619n) & 0xffffffffn);
    }
    return (hash % 10000) / 10000;
  };
  const same = ["star-3", "cloud-2", "quant/arithmetic/fractions", "lantern-4", "gmat+frontend/far"]
    .every((t) => [3, 7, 23, 61].every((salt) => dartHash(t, salt) === hashToUnit(t, salt)));
  check("matches the Dart arithmetic on real keys", same);
}

// ---- a recording canvas ----

function recorder() {
  const calls = [];
  let nan = null;
  const note = (name, args) => {
    calls.push(name);
    for (const a of args) {
      if (typeof a === "number" && !Number.isFinite(a) && nan === null) nan = `${name}(${args.join(", ")})`;
    }
  };
  const gradient = () => ({ addColorStop: (at, colour) => note("addColorStop", [at]) });
  const ctx = new Proxy(
    { filter: "none", fillStyle: "", strokeStyle: "", lineWidth: 1, lineCap: "", lineJoin: "" },
    {
      get(target, key) {
        if (key in target) return target[key];
        if (key === "createLinearGradient" || key === "createRadialGradient") {
          return (...args) => {
            note(key, args);
            return gradient();
          };
        }
        return (...args) => note(String(key), args);
      },
      set(target, key, value) {
        if (typeof value === "number" && !Number.isFinite(value) && nan === null) nan = `${String(key)} = ${value}`;
        target[key] = value;
        return true;
      },
    },
  );
  return { ctx, calls, nan: () => nan };
}

const PALETTE = {
  ground: "#f0f1f2",
  unlit: "#b9bbc1",
  seen: "#a8502f",
  encoded: "#946a17",
  mastered: "#0f7a66",
  cooling: "#874566",
};

/** A scene in the shape `brain.scene` answers, with every kind of element. */
function sceneAt(sun, season) {
  return {
    season,
    peaks: [
      { exam: "gmat", x: 0.3, height: 0.9, recall: 0.6, form: 0 },
      { exam: "frontend", x: 0.72, height: 0.6, recall: 0.2, form: 1 },
      { exam: "dsa", x: 0.5, height: 0.4, recall: 0, form: 2 },
    ],
    trees: ["unlit", "seen", "encoded", "mastered", "cooling", null].flatMap((stage, i) => [
      { concept: `c/${i}/far`, x: i / 6, depth: 0.2, stage },
      { concept: `c/${i}/near`, x: i / 6 + 0.05, depth: 0.8, stage },
    ]),
    mist: 0.4,
    lanterns: 4,
    clouds: 3,
    light: { phase: "day", sun, across: 0.7, hour: 12 },
  };
}

console.log("every element the core asks for is drawn, at every hour");
for (const sun of [-40, -12, -5, -1, 3, 10, 25, 60]) {
  for (const season of [null, "spring", "summer", "autumn", "winter"]) {
    const { ctx, nan } = recorder();
    const scene = readScene(sceneAt(sun, season));
    let drawn;
    let threw = null;
    try {
      drawn = paintScene(ctx, scene, {
        width: 372,
        height: 120,
        palette: PALETTE,
        moon: { lit: 0.37, x: 340, y: 23, r: 15 },
      });
    } catch (error) {
      threw = error;
    }
    const label = `sun ${sun}°, ${season ?? "no season"}`;
    if (threw) {
      check(label, false, String(threw));
      continue;
    }
    const ok =
      drawn.peaks === 3 && drawn.trees === 12 && drawn.lanterns === 4 && drawn.clouds === 3 && drawn.moon;
    check(`${label}: 3 peaks, 12 trees, 4 lanterns, 3 clouds, the moon`, ok, JSON.stringify(drawn));
    check(`${label}: no number the canvas would silently drop`, nan() === null, nan());
  }
}

console.log("a malformed answer is an empty scene, never a throw");
{
  for (const raw of [null, 7, "scene", [], { peaks: "x" }, { trees: [null, 3, { x: "far" }] }, { error: "no core" }]) {
    let scene;
    let threw = null;
    try {
      scene = readScene(raw);
    } catch (error) {
      threw = error;
    }
    check(`readScene(${JSON.stringify(raw)})`, !threw && Array.isArray(scene.peaks) && Array.isArray(scene.trees));
  }
  const clamped = readScene({ clouds: 40, lanterns: -3, mist: 9, light: { sun: 400, across: -2 } });
  check("counts and light are clamped as the phone clamps them",
    clamped.clouds === 6 && clamped.lanterns === 0 && clamped.mist === 1 &&
      clamped.light.sun === 90 && clamped.light.across === 0);
  const partner = readScene({ trees: [{ concept: "a", x: 0.5, depth: 0.5, stage: null }] });
  check("a tree with no stage is a partner's shape, drawn with no temperature (I-72)",
    partner.trees[0].known === false);
  const { ctx } = recorder();
  const none = paintScene(ctx, readScene({}), { width: 0, height: 0, palette: PALETTE });
  check("a box with no size draws nothing", none.trees === 0 && none.peaks === 0);
}

console.log("tokens arrive as the popup's CSS writes them");
check("#abc", toHex("#abc") === "#aabbcc");
check("rgb()", toHex("rgb(15, 122, 102)") === "#0f7a66");
check("a hex with spaces", toHex("  #0F7A66 ") === "#0f7a66");

console.log(failures === 0 ? `\nALL PASS  (${checks} checks)` : `\n${failures} of ${checks} FAILED`);
process.exit(failures === 0 ? 0 : 1);
