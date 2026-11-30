// The world behind saekhi.com's opening and its footer: a real 3D scene, not a
// drawing (30 Nov 2026, the owner, after a flat first try: "This is nothing.
// Please analyse that website better"). The picture they sent is a
// photographic render, and what makes it is light: a low sun that glows
// through the grass, soft shadows between the blocks of a floating cloud,
// the cloud's shadow on the hill, a long lens, blurred daisies in front,
// haze where the hill meets the sky, and film grain over everything.
//
// Saekhi's object is its own: a cloud built from the day's blocks. When the
// page opens the blocks lie tumbled in the grass (your day is too much to
// carry); as you scroll they lift and settle into one calm cloud above the
// hill (Saekhi carries it). The light follows the visitor's clock - dawn,
// noon, a gold evening, a deep blue night with stars and a moon - and no
// colour in it is purple (rule-no-purple).
//
// Cost: one WebGL canvas per scene, drawn only while on screen; fewer blades
// and no depth of field on a phone; a plain sky colour when WebGL is missing.
import * as THREE from "three";
import { RoundedBoxGeometry } from "three/examples/jsm/geometries/RoundedBoxGeometry.js";
import { EffectComposer } from "three/examples/jsm/postprocessing/EffectComposer.js";
import { RenderPass } from "three/examples/jsm/postprocessing/RenderPass.js";
import { UnrealBloomPass } from "three/examples/jsm/postprocessing/UnrealBloomPass.js";
import { BokehPass } from "three/examples/jsm/postprocessing/BokehPass.js";
import { ShaderPass } from "three/examples/jsm/postprocessing/ShaderPass.js";
import { OutputPass } from "three/examples/jsm/postprocessing/OutputPass.js";

// The light at each hour. Colours are sRGB [r, g, b].
var KEYS = [
  { h: 0, top: [4, 10, 24], hi: [8, 20, 40], mid: [12, 30, 52], hor: [26, 48, 74], sun: [170, 190, 220], lit: [40, 62, 56], dark: [6, 12, 14], amb: [30, 46, 70], sunI: 0.9, stars: 1, exp: 1.05 },
  { h: 4.8, top: [5, 12, 28], hi: [9, 22, 44], mid: [14, 34, 58], hor: [32, 56, 82], sun: [170, 190, 220], lit: [40, 62, 56], dark: [6, 12, 14], amb: [30, 46, 70], sunI: 0.9, stars: 1, exp: 1.05 },
  { h: 6.2, top: [50, 98, 160], hi: [96, 144, 188], mid: [184, 190, 186], hor: [250, 204, 146], sun: [255, 184, 112], lit: [122, 142, 62], dark: [28, 40, 20], amb: [110, 120, 140], sunI: 2.4, stars: 0.1, exp: 0.95 },
  { h: 8.2, top: [44, 104, 182], hi: [84, 142, 206], mid: [132, 182, 224], hor: [236, 224, 198], sun: [255, 230, 196], lit: [150, 182, 78], dark: [34, 58, 26], amb: [130, 160, 196], sunI: 3.0, stars: 0, exp: 0.9 },
  { h: 12, top: [34, 92, 172], hi: [66, 128, 200], mid: [110, 166, 222], hor: [200, 226, 242], sun: [255, 250, 238], lit: [134, 180, 70], dark: [36, 70, 30], amb: [140, 172, 210], sunI: 3.3, stars: 0, exp: 0.85 },
  { h: 16, top: [42, 100, 176], hi: [80, 138, 204], mid: [128, 176, 220], hor: [238, 218, 180], sun: [255, 228, 172], lit: [124, 168, 62], dark: [30, 54, 24], amb: [130, 156, 188], sunI: 3.0, stars: 0, exp: 0.9 },
  { h: 18.25, top: [36, 90, 160], hi: [92, 142, 186], mid: [196, 188, 170], hor: [250, 196, 128], sun: [255, 192, 112], lit: [92, 138, 56], dark: [22, 40, 18], amb: [120, 110, 120], sunI: 2.6, stars: 0.03, exp: 0.95 },
  { h: 19.3, top: [12, 26, 52], hi: [24, 46, 78], mid: [36, 64, 100], hor: [78, 100, 128], sun: [170, 190, 220], lit: [46, 66, 58], dark: [8, 14, 16], amb: [40, 56, 80], sunI: 0.4, stars: 0.6, exp: 1.0 },
  { h: 24, top: [4, 10, 24], hi: [8, 20, 40], mid: [12, 30, 52], hor: [26, 48, 74], sun: [170, 190, 220], lit: [40, 62, 56], dark: [6, 12, 14], amb: [30, 46, 70], sunI: 0.9, stars: 1, exp: 1.05 }
];
var SUNRISE = 6.0, SUNSET = 18.6;
var COLS = ["top", "hi", "mid", "hor", "sun", "lit", "dark", "amb"];

function lerp(a, b, k) { return a + (b - a) * k; }
function smooth(a, b, x) { var k = Math.min(1, Math.max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k); }
function rng(seed) { return function () { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; }; }
function vnoise(x, y) {
  function h(i, j) { var n = Math.sin(i * 127.1 + j * 311.7) * 43758.5453; return n - Math.floor(n); }
  var i = Math.floor(x), j = Math.floor(y), fx = x - i, fy = y - j, ux = fx * fx * (3 - 2 * fx), uy = fy * fy * (3 - 2 * fy);
  return lerp(lerp(h(i, j), h(i + 1, j), ux), lerp(h(i, j + 1), h(i + 1, j + 1), ux), uy);
}
function lin(c) { return new THREE.Color().setRGB(c[0] / 255, c[1] / 255, c[2] / 255, THREE.SRGBColorSpace); }

export function lightAt(h) {
  h = ((h % 24) + 24) % 24;
  for (var i = 0; i < KEYS.length - 1; i++) {
    var a = KEYS[i], b = KEYS[i + 1];
    if (h >= a.h && h <= b.h) {
      var k = smooth(0, 1, (h - a.h) / (b.h - a.h)), o = { h: h };
      COLS.forEach(function (n) { o[n] = [lerp(a[n][0], b[n][0], k), lerp(a[n][1], b[n][1], k), lerp(a[n][2], b[n][2], k)]; });
      o.sunI = lerp(a.sunI, b.sunI, k); o.stars = lerp(a.stars, b.stars, k); o.exp = lerp(a.exp, b.exp, k);
      return o;
    }
  }
  return lightAt(0);
}

// Where the sun (or, at night, the moon) is: a direction into the scene,
// low behind the hill so the grass glows against it; at midday it is far
// above the frame and only its light is seen.
function sunDirAt(h) {
  var day = h >= SUNRISE - 0.5 && h <= SUNSET + 0.5, k, el, az;
  if (day) { k = (h - SUNRISE) / (SUNSET - SUNRISE); el = Math.sin(Math.PI * Math.min(1, Math.max(0, k))) * 1.05; }
  else { var hh = h < SUNRISE ? h + 24 : h; k = (hh - (SUNSET + 0.5)) / (24 + SUNRISE - 0.5 - (SUNSET + 0.5)); el = Math.sin(Math.PI * Math.min(1, Math.max(0, k))) * 0.07; }
  k = Math.min(1, Math.max(0, k));
  // Seen only low, near the hill, on the right where no words are, as in the
  // picture; once it is a little way up it leaves the top of the frame. The
  // moon stays low on the right, under the footer's links.
  if (day && el > 0.15) el = 0.15 + (el - 0.15) * 6;
  el += 0.03;
  az = day ? lerp(0.42, 0.3, k) : lerp(0.4, 0.34, k);
  return { dir: new THREE.Vector3(Math.sin(az) * Math.cos(el), Math.sin(el), -Math.cos(az) * Math.cos(el)).normalize(), moon: !day, el: el };
}

var HILL_R = 40;
function hillY(x, z) { return -HILL_R + Math.sqrt(Math.max(0, HILL_R * HILL_R - x * x - z * z)); }

var SKY_VS = "varying vec3 vDir; void main(){ vDir = normalize(position); vec4 p = projectionMatrix * modelViewMatrix * vec4(position,1.0); gl_Position = p.xyww; }";
var SKY_FS = [
  "uniform vec3 uTop, uHi, uMid, uHor, uSun; uniform vec3 uSunDir; uniform float uStars, uMoon, uTime, uDisc;",
  "varying vec3 vDir;",
  "float hash(vec3 p){ p = fract(p*0.3183099 + 0.1); p *= 17.0; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }",
  "void main(){",
  "  vec3 d = normalize(vDir); float y = d.y;",
  "  vec3 c = mix(uHor, uMid, smoothstep(-0.02, 0.10, y));",
  "  c = mix(c, uHi, smoothstep(0.08, 0.26, y));",
  "  c = mix(c, uTop, smoothstep(0.22, 0.62, y));",
  "  float s = max(dot(d, uSunDir), 0.0);",
  "  float glow = pow(s, 10.0) * 0.1 + pow(s, 60.0) * 0.26 + pow(s, 1200.0) * 0.6;",
  "  c += uSun * glow * (1.0 - uMoon * 0.75);",
  "  float disc = smoothstep(1.0 - uDisc * 1.25, 1.0 - uDisc * 0.85, s);",
  "  if (uMoon > 0.5) {",
  "    vec3 off = normalize(uSunDir + vec3(0.012, 0.004, 0.0));",
  "    float cut = smoothstep(1.0 - uDisc * 1.0, 1.0 - uDisc * 0.7, max(dot(d, off), 0.0));",
  "    c = mix(c, vec3(1.6, 1.65, 1.75), disc * (1.0 - cut));",
  "  } else { c += vec3(14.0, 12.5, 10.0) * disc; }",
  "  if (uStars > 0.01 && y > 0.0) {",
  "    vec3 g = floor(d * 420.0); float h = hash(g);",
  "    float star = step(0.9965, h) * (0.6 + 0.4 * sin(uTime * 1.7 + h * 50.0));",
  "    c += vec3(0.9, 0.95, 1.0) * star * uStars * smoothstep(0.0, 0.25, y) * 0.9;",
  "  }",
  "  gl_FragColor = vec4(c, 1.0);",
  "}"
].join("\n");

var GRASS_VS = [
  "uniform float uTime; uniform float uWind; uniform vec3 uCursor; uniform float uCursorK;",
  "attribute vec3 aOffset; attribute vec4 aParams;",
  "varying float vT; varying float vVar; varying vec3 vWorld; varying float vGust;",
  "void main(){",
  "  vec3 p = position; float t = p.y; vT = t; vVar = aParams.w;",
  "  float h = aParams.x;",
  "  p.y *= h; p.x *= (0.55 + h * 2.2);",
  "  float gust = pow(0.5 + 0.5 * sin(dot(aOffset.xz, vec2(0.42, 0.23)) - uTime * 1.5), 4.0) * uWind; vGust = gust;",
  "  float wind = sin(uTime * 1.25 + aOffset.x * 0.55 + aOffset.z * 0.8) * 0.6 + sin(uTime * 2.9 + aOffset.x * 1.9 + aOffset.z * 0.4) * 0.25;",
  "  float bend = (aParams.z + (wind * 0.35 + gust * 0.9) * uWind) * t * t;",
  "  p.z += bend * h * 1.4; p.y -= bend * bend * h * 0.35;",
  "  float c = cos(aParams.y), s = sin(aParams.y);",
  "  p = vec3(c * p.x + s * p.z, p.y, -s * p.x + c * p.z);",
  "  vec3 w = aOffset + p;",
  "  vec2 away = aOffset.xz - uCursor.xz; float dc = length(away);",
  "  float part = (1.0 - smoothstep(0.0, 1.1, dc)) * uCursorK;",
  "  w.xz += (away / max(dc, 0.001)) * part * t * t * h * 1.6; w.y -= part * t * t * h * 0.5;",
  "  vWorld = w;",
  "  gl_Position = projectionMatrix * viewMatrix * vec4(w, 1.0);",
  "}"
].join("\n");
var GRASS_FS = [
  "uniform vec3 uLit, uDark, uSun, uSky, uFog, uSunDir, uCam; uniform float uSunI; uniform vec4 uShadow; uniform float uShadowK;",
  "varying float vT; varying float vVar; varying vec3 vWorld; varying float vGust;",
  "void main(){",
  "  vec3 base = mix(uDark, uLit, clamp(vT * 0.9 + vVar * 0.45 - 0.18 + vGust * 0.22 * vT, 0.0, 1.0));",
  "  float up = clamp(uSunDir.y * 1.6 + 0.25, 0.0, 1.0);",
  "  vec3 col = base * (uSky * 0.6 + mix(vec3(1.0), uSun, 0.35) * uSunI * 0.28 * up);",
  "  vec3 V = normalize(vWorld - uCam);",
  "  float back = pow(max(dot(V, uSunDir), 0.0), 5.0) * vT * vT;",
  "  col += uSun * uSunI * back * vec3(0.32, 0.5, 0.12) * (1.0 - smoothstep(0.35, 0.9, uSunDir.y));",
  "  vec2 sd = (vWorld.xz - uShadow.xy) / uShadow.zw;",
  "  col *= 1.0 - (1.0 - smoothstep(0.15, 1.0, length(sd))) * uShadowK;",
  "  col *= mix(0.35, 1.0, smoothstep(0.0, 0.7, vT));",
  "  float dist = length(vWorld - uCam);",
  "  col = mix(col, uFog, smoothstep(15.0, 30.0, dist) * 0.5);",
  "  gl_FragColor = vec4(col, 1.0);",
  "}"
].join("\n");

// Grain, a soft vignette, and a little warmth in the shadows - the film.
var FILM = {
  uniforms: { tDiffuse: { value: null }, uTime: { value: 0 }, uGrain: { value: 0.045 }, uVig: { value: 0.22 } },
  vertexShader: "varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }",
  fragmentShader: [
    "uniform sampler2D tDiffuse; uniform float uTime, uGrain, uVig; varying vec2 vUv;",
    "float rand(vec2 co){ return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453); }",
    "void main(){",
    "  vec4 c = texture2D(tDiffuse, vUv);",
    "  float n = rand(vUv * vec2(1931.0, 1097.0) + fract(uTime) * 7.0) - 0.5;",
    "  c.rgb += n * uGrain * (0.35 + c.rgb);",
    "  vec2 q = vUv - 0.5; c.rgb *= 1.0 - dot(q, q) * uVig * 2.0;",
    "  gl_FragColor = c;",
    "}"
  ].join("\n")
};

function daisyTexture() {
  var c = document.createElement("canvas"); c.width = c.height = 128;
  var g = c.getContext("2d"); g.translate(64, 64);
  for (var i = 0; i < 16; i++) {
    g.rotate(Math.PI * 2 / 16);
    var gr = g.createLinearGradient(0, 0, 58, 0); gr.addColorStop(0, "#fffef8"); gr.addColorStop(1, "#f2f0e8");
    g.fillStyle = gr; g.beginPath(); g.ellipse(32, 0, 26, 7, 0, 0, Math.PI * 2); g.fill();
  }
  var core = g.createRadialGradient(0, 0, 0, 0, 0, 16); core.addColorStop(0, "#ffd34d"); core.addColorStop(1, "#e2a21a");
  g.fillStyle = core; g.beginPath(); g.arc(0, 0, 15, 0, Math.PI * 2); g.fill();
  var t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; return t;
}

// The cloud: cells of a grid inside a few soft lobes, flat underneath, only
// the shell kept, each block nudged in or out so the surface steps the way
// stacked blocks do.
function cloudCells(size) {
  var R = rng(41);
  var lobes = [[0, 0.2, 0, 1.4], [-1.25, -0.05, 0.1, 1.15], [1.35, 0.0, -0.05, 1.2], [0.5, 1.05, 0.05, 1.0], [-0.75, 0.9, 0.15, 0.95], [1.55, 0.75, 0.0, 0.8],
    [2.4, -0.35, 0.05, 0.8], [-2.35, -0.35, 0.1, 0.82], [0.15, -0.2, 0.7, 1.0], [-0.2, -0.1, -0.65, 1.0], [-1.8, 0.55, -0.1, 0.7], [-0.1, 1.55, 0.0, 0.6]];
  function inside(x, y, z) {
    if (y < -0.75) return false;
    for (var i = 0; i < lobes.length; i++) { var l = lobes[i], dx = x - l[0], dy = (y - l[1]) * 1.05, dz = (z - l[2]) * 1.3; if (dx * dx + dy * dy + dz * dz < l[3] * l[3]) return true; }
    return false;
  }
  var cells = [], n = Math.ceil(3.4 / size);
  for (var ix = -n; ix <= n; ix++) for (var iy = -n; iy <= n; iy++) for (var iz = -n; iz <= n; iz++) {
    var x = ix * size, y = iy * size, z = iz * size;
    if (!inside(x, y, z)) continue;
    var open = 0;
    [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]].forEach(function (d) { if (!inside(x + d[0] * size, y + d[1] * size, z + d[2] * size)) open++; });
    if (!open && R() < 0.6) continue;
    // each block on the surface sits a little proud of or sunk into its neighbours, the way a pile of blocks does
    var len = Math.sqrt(x * x + y * y + z * z) || 1, r0 = R(), push = open ? (r0 < 0.18 ? -0.45 : r0 > 0.78 ? 0.55 : (r0 - 0.5) * 0.4) * size : 0;
    var j = function () { return (R() - 0.5) * size * 0.08; };
    cells.push({ x: x + x / len * push + j(), y: y + Math.max(0, y / len) * push + j(), z: z + z / len * push + j(), s: 0.9 + R() * 0.18, out: push / size, open: open });
  }
  return cells;
}

export function createWorld(canvas, opts) {
  opts = opts || {};
  var still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  var renderer;
  try { renderer = new THREE.WebGLRenderer({ canvas: canvas, antialias: false, powerPreference: "high-performance" }); }
  catch (e) { return { setLift: function () {}, setHour: function () {}, ok: false }; }
  var small = Math.min(innerWidth, innerHeight) < 700 || innerWidth < 700;
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap; renderer.shadowMap.autoUpdate = false;

  var scene = new THREE.Scene();
  var camera = new THREE.PerspectiveCamera(28, 1, 0.1, 400);

  // sky
  var skyU = { uTop: { value: new THREE.Color() }, uHi: { value: new THREE.Color() }, uMid: { value: new THREE.Color() }, uHor: { value: new THREE.Color() }, uSun: { value: new THREE.Color() }, uSunDir: { value: new THREE.Vector3(0, 0.2, -1) }, uStars: { value: 0 }, uMoon: { value: 0 }, uTime: { value: 0 }, uDisc: { value: 0.0009 } };
  var sky = new THREE.Mesh(new THREE.SphereGeometry(300, 48, 24), new THREE.ShaderMaterial({ uniforms: skyU, vertexShader: SKY_VS, fragmentShader: SKY_FS, side: THREE.BackSide, depthWrite: false }));
  sky.renderOrder = -1; scene.add(sky);

  // lights
  var sunL = new THREE.DirectionalLight(0xffffff, 3);
  sunL.castShadow = true; sunL.shadow.mapSize.set(small ? 1024 : 2048, small ? 1024 : 2048);
  var sc = sunL.shadow.camera; sc.left = -4; sc.right = 4; sc.top = 4; sc.bottom = -4; sc.near = 1; sc.far = 40;
  sunL.shadow.bias = -0.0004; sunL.shadow.normalBias = 0.02; sunL.shadow.radius = 4;
  scene.add(sunL); scene.add(sunL.target);
  var hemi = new THREE.HemisphereLight(0xbcd8f0, 0x3a5a2a, 0.35); scene.add(hemi);
  var pmrem = new THREE.PMREMGenerator(renderer), envScene = new THREE.Scene(), envRT = null;
  envScene.add(new THREE.Mesh(sky.geometry, sky.material));
  // the grass below lights the blocks from underneath with green
  var envGround = new THREE.Mesh(new THREE.CircleGeometry(250, 32), new THREE.MeshBasicMaterial({ color: 0x2a4020, side: THREE.DoubleSide }));
  envGround.rotation.x = -Math.PI / 2; envGround.position.y = -2; envScene.add(envGround);

  // the hill under the grass
  var ground = new THREE.Mesh(new THREE.SphereGeometry(HILL_R, 160, 80, 0, Math.PI * 2, 0, 0.6), new THREE.MeshLambertMaterial({ color: 0x1d3016 }));
  ground.position.y = -HILL_R; scene.add(ground);

  // grass
  var blade = new THREE.InstancedBufferGeometry();
  (function () {
    var seg = 5, pos = [], idx = [];
    for (var i = 0; i < seg; i++) { var t = i / seg, w = 0.012 * Math.pow(1 - t, 0.7); pos.push(-w, t, 0, w, t, 0); }
    pos.push(0, 1, 0);
    for (var j = 0; j < seg - 1; j++) { var a = j * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
    var last = (seg - 1) * 2; idx.push(last, last + 1, seg * 2);
    blade.setAttribute("position", new THREE.Float32BufferAttribute(pos, 3)); blade.setIndex(idx);
  })();
  var count = small ? 70000 : 200000, R = rng(97);
  var offs = new Float32Array(count * 3), pars = new Float32Array(count * 4);
  for (var i = 0; i < count; i++) {
    // denser toward the camera, across the whole visible slope and the crest
    var z = lerp(-6, 11, Math.pow(R(), 0.85)), span = 6 + (z + 6) * 0.75, x = (R() * 2 - 1) * span;
    offs[i * 3] = x; offs[i * 3 + 1] = hillY(x, z) - 0.01; offs[i * 3 + 2] = z;
    var patch = vnoise(x * 0.9, z * 0.9) * 0.65 + vnoise(x * 3.1, z * 3.1) * 0.35, crest = 1 - Math.min(1, Math.abs(z) / 3);
    pars[i * 4] = (0.12 + R() * 0.16) * (0.7 + patch * 0.7) * (1 + crest * 0.35); pars[i * 4 + 1] = R() * Math.PI * 2; pars[i * 4 + 2] = (R() - 0.5) * 0.9; pars[i * 4 + 3] = Math.min(1, patch * 0.8 + R() * 0.4);
  }
  blade.setAttribute("aOffset", new THREE.InstancedBufferAttribute(offs, 3));
  blade.setAttribute("aParams", new THREE.InstancedBufferAttribute(pars, 4));
  blade.instanceCount = count;
  var grassU = { uTime: { value: 0 }, uWind: { value: still ? 0 : 1 }, uCursor: { value: new THREE.Vector3(0, -99, 0) }, uCursorK: { value: 0 }, uLit: { value: new THREE.Color() }, uDark: { value: new THREE.Color() }, uSun: { value: new THREE.Color() }, uSky: { value: new THREE.Color() }, uFog: { value: new THREE.Color() }, uSunDir: { value: new THREE.Vector3() }, uCam: { value: new THREE.Vector3() }, uSunI: { value: 1 }, uShadow: { value: new THREE.Vector4(0, 0, 2, 1) }, uShadowK: { value: 0 } };
  var grass = new THREE.Mesh(blade, new THREE.ShaderMaterial({ uniforms: grassU, vertexShader: GRASS_VS, fragmentShader: GRASS_FS, side: THREE.DoubleSide }));
  grass.frustumCulled = false; scene.add(grass);

  // daisies
  var dCount = small ? 260 : 650, daisies = new THREE.InstancedMesh(new THREE.CircleGeometry(0.5, 20), new THREE.MeshBasicMaterial({ map: daisyTexture(), alphaTest: 0.5, side: THREE.DoubleSide }), dCount);
  (function () {
    var m = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler(), s = new THREE.Vector3(), p = new THREE.Vector3(), Rd = rng(311);
    for (var i = 0; i < dCount; i++) {
      var z = lerp(1.5, 12, Math.pow(Rd(), 0.55)), x = (Rd() * 2 - 1) * (4 + (z + 3) * 0.55);
      var sz = (0.08 + Rd() * 0.05) * (0.8 + (z - 1.5) / 10 * 0.5);
      p.set(x, hillY(x, z) + 0.2 + Rd() * 0.14, z);
      e.set(-Math.PI / 2 + 0.55 + Rd() * 0.5, (Rd() - 0.5) * 0.6, Rd() * 6.28); q.setFromEuler(e); s.set(sz, sz, sz);
      m.compose(p, q, s); daisies.setMatrixAt(i, m);
    }
  })();
  scene.add(daisies);

  // motes of light in the air: pollen lit by a low sun by day, warm fireflies by night
  var MOTES = small ? 140 : 320, mPos = new Float32Array(MOTES * 3), mSeed = new Float32Array(MOTES), Rm = rng(77);
  for (var mi = 0; mi < MOTES; mi++) { mPos[mi * 3] = (Rm() * 2 - 1) * 8; mPos[mi * 3 + 1] = 0.1 + Rm() * 4.2; mPos[mi * 3 + 2] = -3 + Rm() * 11; mSeed[mi] = Rm(); }
  var moteGeo = new THREE.BufferGeometry(); moteGeo.setAttribute("position", new THREE.BufferAttribute(mPos, 3)); moteGeo.setAttribute("aSeed", new THREE.BufferAttribute(mSeed, 1));
  var moteU = { uTime: { value: 0 }, uColor: { value: new THREE.Color(1, 1, 1) }, uK: { value: 0.6 }, uSunDir: { value: new THREE.Vector3() }, uPx: { value: 1 }, uNight: { value: 0 } };
  var motes = new THREE.Points(moteGeo, new THREE.ShaderMaterial({
    uniforms: moteU, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
    vertexShader: "uniform float uTime, uPx, uNight; attribute float aSeed; varying float vA; varying float vS; void main(){ vec3 p = position; float t = uTime * (0.15 + aSeed * 0.2); p.x += sin(t + aSeed * 40.0) * 0.6; p.y += sin(t * 1.3 + aSeed * 17.0) * 0.35; p.z += cos(t * 0.9 + aSeed * 9.0) * 0.4; vec4 mv = modelViewMatrix * vec4(p, 1.0); gl_Position = projectionMatrix * mv; float blink = mix(1.0, 0.5 + 0.5 * sin(uTime * (1.5 + aSeed * 2.0) + aSeed * 60.0), uNight); vA = blink; vS = aSeed; gl_PointSize = (uNight > 0.5 ? 80.0 : 26.0) * (0.5 + aSeed) * uPx / -mv.z; }",
    fragmentShader: "uniform vec3 uColor; uniform float uK; varying float vA; varying float vS; void main(){ vec2 c = gl_PointCoord - 0.5; float d = length(c); float a = smoothstep(0.5, 0.0, d); a = a * a; gl_FragColor = vec4(uColor * a * vA * uK * (0.6 + vS * 0.6), 1.0); }"
  }));
  motes.frustumCulled = false; scene.add(motes);

  // the blocks
  var SIZE = 0.36, cells = cloudCells(SIZE), N = cells.length;
  var blockMat = new THREE.MeshStandardMaterial({ color: 0xfcf9f3, roughness: 0.75, metalness: 0, envMapIntensity: 1.1 });
  // light passing a little way into the blocks: shadowed faces keep a warm glow, like sugar or chalk
  blockMat.onBeforeCompile = function (sh) {
    sh.uniforms.uGlow = glowU;
    sh.fragmentShader = "uniform vec3 uGlow;\n" + sh.fragmentShader.replace("#include <emissivemap_fragment>", "#include <emissivemap_fragment>\n totalEmissiveRadiance += uGlow * (0.6 + 0.4 * vNormal.y);");
  };
  var glowU = { value: new THREE.Color(0, 0, 0) };
  var blocks = new THREE.InstancedMesh(new RoundedBoxGeometry(SIZE, SIZE, SIZE, 4, SIZE * 0.13), blockMat, N);
  blocks.castShadow = true; blocks.receiveShadow = true; blocks.frustumCulled = false; scene.add(blocks);
  (function () {
    var col = new THREE.Color();
    for (var i = 0; i < N; i++) {
      var c = cells[i], v = 0.8 + c.out * 0.28 + Math.min(c.open, 3) * 0.04 + Math.max(-0.12, Math.min(0.08, c.y * 0.06));
      col.setScalar(Math.min(1, Math.max(0.55, v))); blocks.setColorAt(i, col);
    }
    blocks.instanceColor.needsUpdate = true;
  })();
  var Rb = rng(7), lying = [];
  for (var b = 0; b < N; b++) {
    // tumbled in the grass: heaps near the crest, a few strays toward you
    var heap = Rb() < 0.75, ang = Rb() * 6.28, rad = heap ? Math.pow(Rb(), 0.6) * 2.8 : 1.5 + Rb() * 4.5;
    var gx = Math.cos(ang) * rad * 1.6, gz = Math.sin(ang) * rad * 0.7 + (heap ? 0.4 : 1.6);
    var pile = heap ? Math.floor(Rb() * 2.2) : 0;
    lying.push({ x: gx, z: gz, y: hillY(gx, gz) + SIZE * 0.42 + pile * SIZE * 0.92, rx: (Rb() - 0.5) * 0.6, ry: Rb() * 6.28, rz: (Rb() - 0.5) * 0.6, delay: Rb() * 0.35 + (cells[b].y + 1) * 0.08, ph: Rb() * 6.28 });
  }

  // post: bloom on the sun, a long lens's blur in front, film
  var composer = new EffectComposer(renderer);
  composer.addPass(new RenderPass(scene, camera));
  var bloom = new UnrealBloomPass(new THREE.Vector2(256, 256), 0.18, 0.3, 0.97); composer.addPass(bloom);
  var bokeh = null;
  if (!small && !opts.noBlur) { bokeh = new BokehPass(scene, camera, { focus: 16.5, aperture: 0.0005, maxblur: 0.004 }); composer.addPass(bokeh); }
  var film = new ShaderPass(FILM); composer.addPass(film);
  composer.addPass(new OutputPass());

  var W = 0, H = 0, lift = opts.lift == null ? 0 : opts.lift, L = lightAt(12), sun = sunDirAt(12), t = 0, running = false, visible = true, raf = 0;
  var cloudC = new THREE.Vector3(0, 2.45, 0);

  var camA = { pos: new THREE.Vector3(), look: new THREE.Vector3(), fov: 30 }, camB = { pos: new THREE.Vector3(), look: new THREE.Vector3(), fov: 28 };
  var lean = { x: 0, y: 0, tx: 0, ty: 0 }, intro = still ? 1 : 0, look = new THREE.Vector3();
  function frameCamera() {
    var aspect = W / H;
    if (aspect >= 1.1) {
      camB.fov = 28; camB.pos.set(0, 0.95, 17); camB.look.set(0, 2.2, 0);
      camA.fov = 30; camA.pos.set(0.6, 0.5, 9.8); camA.look.set(0.2, 0.75, 0);
      cloudC.set(opts.cloudX == null ? 0.7 : opts.cloudX, opts.cloudY || 1.85, 0);
    } else {
      var hf = 34 * Math.PI / 180, f = Math.min(64, 2 * Math.atan(Math.tan(hf / 2) / aspect) * 180 / Math.PI);
      camB.fov = f; camB.pos.set(0, 1.0, 15.5); camB.look.set(0, opts.lookSmall || 3.1, 0);
      camA.fov = f; camA.pos.set(0.2, 0.55, 9.2); camA.look.set(0, 1.5, 0);
      cloudC.set(0, opts.cloudYSmall || 2.4, 0);
    }
    camera.aspect = aspect; placeCamera();
  }
  function placeCamera() {
    // the scroll story runs only on the opening's world; the footer stays on the floating cloud
    var e = opts.fixed ? 1 : smooth(0.05, 0.9, lift);
    camera.position.lerpVectors(camA.pos, camB.pos, e); look.lerpVectors(camA.look, camB.look, e);
    camera.fov = lerp(camA.fov, camB.fov, e);
    var ik = 1 - intro, ie = ik * ik * ik;
    camera.position.y += ie * 0.9; camera.position.z += ie * 2.2; look.y += ie * 0.6;
    camera.position.x += lean.x * 0.45; camera.position.y += lean.y * 0.18;
    camera.lookAt(look); camera.updateProjectionMatrix();
    if (bokeh) bokeh.uniforms.focus.value = camera.position.distanceTo(e < 0.5 ? new THREE.Vector3(0, 0.4, 0.8) : cloudC);
  }
  function resize() {
    var r = canvas.getBoundingClientRect(); W = Math.max(1, Math.round(r.width)); H = Math.max(1, Math.round(r.height));
    var dpr = Math.min(window.devicePixelRatio || 1, small ? 1.5 : (W * H > 1500000 ? 1.25 : 1.5)) * dprCap;
    renderer.setPixelRatio(dpr); renderer.setSize(W, H, false); composer.setPixelRatio(dpr); composer.setSize(W, H);
    bloom.resolution.set(W / 2, H / 2); moteU.uPx.value = H * dpr / 900;
    frameCamera(); render();
  }

  function applyLight() {
    sun = sunDirAt(L.h);
    skyU.uTop.value.copy(lin(L.top)); skyU.uHi.value.copy(lin(L.hi)); skyU.uMid.value.copy(lin(L.mid)); skyU.uHor.value.copy(lin(L.hor)); skyU.uSun.value.copy(lin(L.sun));
    skyU.uSunDir.value.copy(sun.dir); skyU.uStars.value = L.stars; skyU.uMoon.value = sun.moon ? 1 : 0; skyU.uDisc.value = sun.moon ? 0.00028 : 0.00016;
    sunL.color.copy(lin(L.sun)); sunL.intensity = L.sunI * (sun.moon ? 0.5 : 1) * smooth(-0.02, 0.12, sun.el);
    var key = new THREE.Vector3(sun.dir.x >= 0 ? 0.62 : -0.62, Math.max(sun.dir.y, 0.7), 0.42).normalize();
    sunL.position.copy(cloudC).addScaledVector(key, 20); sunL.target.position.copy(cloudC);
    hemi.color.copy(lin(L.mid)).lerp(lin(L.amb), 0.4); hemi.groundColor.copy(lin(L.lit)).multiplyScalar(0.5); hemi.intensity = sun.moon ? 0.9 : 1.15;
    grassU.uLit.value.copy(lin(L.lit)); grassU.uDark.value.copy(lin(L.dark)); grassU.uSun.value.copy(lin(L.sun)); grassU.uSky.value.copy(lin(L.amb)).lerp(lin(L.mid), 0.3);
    grassU.uFog.value.copy(lin(L.hor)); grassU.uSunDir.value.copy(sun.dir); grassU.uSunI.value = sunL.intensity;
    glowU.value.copy(lin(L.sun)).multiplyScalar(sun.moon ? 0.035 : 0.05 * smooth(0, 0.3, sun.el));
    ground.material.color.copy(lin(L.dark)).multiplyScalar(0.8);
    daisies.material.color.setScalar(sun.moon ? 0.16 : 0.55 + 0.35 * smooth(0, 0.4, sun.el));
    renderer.toneMappingExposure = L.exp;
    moteU.uNight.value = sun.moon ? 1 : 0;
    if (sun.moon) { moteU.uColor.value.setRGB(1.0, 0.78, 0.36); moteU.uK.value = 1.4; }
    else { moteU.uColor.value.copy(lin(L.sun)); moteU.uK.value = 0.35 + 0.5 * (1 - smooth(0.05, 0.6, sun.el)); }
    var disc = skyU.uDisc.value; skyU.uDisc.value = 0;
    envGround.material.color.copy(lin(L.lit)).lerp(lin(L.hor), 0.5).multiplyScalar(0.25);
    if (envRT) envRT.dispose(); envRT = pmrem.fromScene(envScene, 0.04); scene.environment = envRT.texture;
    skyU.uDisc.value = disc;
    film.uniforms.uGrain.value = sun.moon ? 0.06 : 0.045;
  }

  var pointer = new THREE.Vector2(9, 9), hasPointer = false, ray = new THREE.Raycaster(), offs3 = new Float32Array(N * 3), cursorK = 0;
  window.addEventListener("pointermove", function (ev) {
    var r = canvas.getBoundingClientRect();
    if (ev.clientY < r.top || ev.clientY > r.bottom) { hasPointer = false; return; }
    pointer.set((ev.clientX - r.left) / r.width * 2 - 1, -((ev.clientY - r.top) / r.height) * 2 + 1); hasPointer = true;
    lean.tx = pointer.x; lean.ty = pointer.y;
  }, { passive: true });
  document.addEventListener("pointerleave", function () { hasPointer = false; lean.tx = lean.ty = 0; });
  function cursorOnHill() {
    if (!hasPointer || still) { cursorK += (0 - cursorK) * 0.06; grassU.uCursorK.value = cursorK; return; }
    ray.setFromCamera(pointer, camera);
    var o = ray.ray.origin, d = ray.ray.direction, cx = o.x, cy = o.y + HILL_R, cz = o.z;
    var b = cx * d.x + cy * d.y + cz * d.z, c = cx * cx + cy * cy + cz * cz - HILL_R * HILL_R, disc = b * b - c;
    if (disc > 0) { var tt = -b - Math.sqrt(disc); if (tt > 0) { grassU.uCursor.value.set(o.x + d.x * tt, o.y + d.y * tt, o.z + d.z * tt); cursorK += (1 - cursorK) * 0.08; } }
    else cursorK += (0 - cursorK) * 0.06;
    grassU.uCursorK.value = cursorK;
  }
  var m4 = new THREE.Matrix4(), qa = new THREE.Quaternion(), qb = new THREE.Quaternion(), eu = new THREE.Euler(), pv = new THREE.Vector3(), sv = new THREE.Vector3();
  function placeBlocks() {
    var bob = still ? 0 : Math.sin(t * 0.5) * 0.06, sway = still ? 0 : Math.sin(t * 0.17) * 0.05;
    var cy = cloudC.y + bob * smooth(0.7, 1, lift);
    var cs = Math.cos(sway * smooth(0.7, 1, lift)), sn = Math.sin(sway * smooth(0.7, 1, lift));
    for (var i = 0; i < N; i++) {
      var c = cells[i], g = lying[i], k = smooth(g.delay, g.delay + 0.55, lift), e = k * k * (3 - 2 * k);
      var ex = c.x * cs + c.z * sn, ez = -c.x * sn + c.z * cs;
      var arc = Math.sin(Math.PI * e) * 0.9;
      pv.set(lerp(g.x, cloudC.x + ex, e), lerp(g.y, cy + c.y, e) + arc, lerp(g.z, cloudC.z + ez, e));
      eu.set(g.rx, g.ry, g.rz); qa.setFromEuler(eu); qb.set(0, Math.sin(sway * 0.5), 0, Math.cos(sway * 0.5)); qa.slerp(qb, e);
      var s = lerp(1, c.s, e); sv.set(s, s, s);
      // blocks near the cursor's line of sight drift aside, and settle back when it leaves
      var tx = 0, ty = 0, tz = 0;
      if (hasPointer && !still && e > 0.95) {
        var ro = ray.ray.origin, rd = ray.ray.direction, wx = pv.x - ro.x, wy = pv.y - ro.y, wz = pv.z - ro.z, pr = wx * rd.x + wy * rd.y + wz * rd.z;
        var qx = wx - rd.x * pr, qy = wy - rd.y * pr, qz = wz - rd.z * pr, qd = Math.sqrt(qx * qx + qy * qy + qz * qz) || 1, f = Math.max(0, 1 - qd / 0.85);
        f = f * f * 0.42; tx = qx / qd * f; ty = qy / qd * f; tz = qz / qd * f + f * 0.3;
      }
      offs3[i * 3] += (tx - offs3[i * 3]) * 0.1; offs3[i * 3 + 1] += (ty - offs3[i * 3 + 1]) * 0.1; offs3[i * 3 + 2] += (tz - offs3[i * 3 + 2]) * 0.1;
      pv.x += offs3[i * 3]; pv.y += offs3[i * 3 + 1]; pv.z += offs3[i * 3 + 2];
      m4.compose(pv, qa, sv); blocks.setMatrixAt(i, m4);
    }
    blocks.instanceMatrix.needsUpdate = true;
    // the cloud's shadow on the hill, along the sun, softer when higher
    var k2 = smooth(0.35, 1, lift), dir = sun.dir, tt = dir.y > 0.05 ? (cy - 0.2) / dir.y : 30;
    var sx = cloudC.x - dir.x * Math.min(tt, 8), sz = cloudC.z - dir.z * Math.min(tt, 8);
    grassU.uShadow.value.set(sx, sz, 2.9, 1.4);
    grassU.uShadowK.value = k2 * (sun.moon ? 0.25 : 0.55) * smooth(0.05, 0.25, dir.y + 0.15);
  }

  function render() {
    if (!W) return;
    if (!still) { lean.x += (lean.tx - lean.x) * 0.04; lean.y += (lean.ty - lean.y) * 0.04; intro = Math.min(1, intro + 1 / 150); }
    placeCamera(); cursorOnHill();
    grassU.uCam.value.copy(camera.position); grassU.uTime.value = t; skyU.uTime.value = t; film.uniforms.uTime.value = t; moteU.uTime.value = t;
    placeBlocks();
    renderer.shadowMap.needsUpdate = (Math.round(t * 60) % 2 === 0) || still;
    composer.render();
  }
  // If this machine draws it slowly, step down quietly: the blur first, then
  // the resolution, then half the grass. Measured, never guessed.
  var last = 0, frames = 0, slow = 0, level = 0, dprCap = 1;
  function adapt(now) {
    if (last) { var dt = now - last; if (dt < 200) { frames++; if (dt > 24) slow++; } }
    last = now;
    if (frames >= 90) {
      if (slow > 45 && level < 3) {
        level++;
        if (level === 1 && bokeh) bokeh.enabled = false;
        else if (level === 2) { dprCap = 0.75; resize(); }
        else if (level === 3) { blade.instanceCount = Math.floor(count / 2); }
        if (level === 1 && !bokeh) level = 2, dprCap = 0.75, resize();
      }
      frames = 0; slow = 0;
    }
  }
  function loop(now) {
    raf = 0; if (!running || !visible) { last = 0; return; }
    t += 1 / 60; adapt(now); render();
    if (!still) raf = requestAnimationFrame(loop);
  }
  function kick() { if (!raf && running && visible) raf = requestAnimationFrame(loop); }
  new ResizeObserver(resize).observe(canvas);
  new IntersectionObserver(function (e) { running = e[0].isIntersecting; kick(); }).observe(canvas);
  document.addEventListener("visibilitychange", function () { visible = !document.hidden; kick(); });
  applyLight(); resize();

  return {
    ok: true,
    setLift: function (p) { lift = Math.min(1, Math.max(0, p)); if (still || !raf) render(); },
    setHour: function (h) { L = lightAt(h); applyLight(); render(); }
  };
}
