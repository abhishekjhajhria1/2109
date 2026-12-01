// The world behind every page of saekhi.com's home: one real 3D scene on one
// canvas fixed behind the whole page (1 Dec 2026, the owner: "Please look at
// the orginal ss I gave you make website like that website"). The picture
// they sent is a photographic render of a cloud of sugar cubes floating over a
// sunlit hill of grass and daisies, and what makes it is light: a low sun at
// the left edge of the hill, soft shadows between the blocks, the cloud's
// shadow on the grass, a long lens, haze at the horizon, film grain.
//
// The page opens on that picture (the cloud to the right of the words). As
// you scroll, the camera rises and looks up into the sky, and the words of
// the page sit on that sky; near the end it comes back down to the meadow,
// framed the way the reference is, with the cloud in the middle and the
// links above it. The light follows the visitor's clock (daylight.js) and no
// colour in it is purple (rule-no-purple).
//
// Cost: one WebGL context. While only sky is in view the meadow is not drawn
// and the loop stops, drawing a frame only when the scroll moves; fewer
// blades on a phone; 4x multisampling and up to 2x resolution, stepped down
// on a machine that draws it slowly; a plain sky when WebGL is missing.
import * as THREE from "three";
import { RoundedBoxGeometry } from "three/examples/jsm/geometries/RoundedBoxGeometry.js";
import { EffectComposer } from "three/examples/jsm/postprocessing/EffectComposer.js";
import { RenderPass } from "three/examples/jsm/postprocessing/RenderPass.js";
import { UnrealBloomPass } from "three/examples/jsm/postprocessing/UnrealBloomPass.js";
import { ShaderPass } from "three/examples/jsm/postprocessing/ShaderPass.js";
import { OutputPass } from "three/examples/jsm/postprocessing/OutputPass.js";
import { lightAt, SUNRISE, SUNSET } from "./daylight.js";
import { createProps } from "./props.js";

function lerp(a, b, k) { return a + (b - a) * k; }
function smooth(a, b, x) { var k = Math.min(1, Math.max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k); }
function rng(seed) { return function () { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; }; }
function vnoise(x, y) {
  function h(i, j) { var n = Math.sin(i * 127.1 + j * 311.7) * 43758.5453; return n - Math.floor(n); }
  var i = Math.floor(x), j = Math.floor(y), fx = x - i, fy = y - j, ux = fx * fx * (3 - 2 * fx), uy = fy * fy * (3 - 2 * fy);
  return lerp(lerp(h(i, j), h(i + 1, j), ux), lerp(h(i, j + 1), h(i + 1, j + 1), ux), uy);
}
function lin(c) { return new THREE.Color().setRGB(c[0] / 255, c[1] / 255, c[2] / 255, THREE.SRGBColorSpace); }


// Where the sun (or, at night, the moon) is: a direction into the scene,
// low behind the hill so the grass glows against it; at midday it is far
// above the frame and only its light is seen.
function sunDirAt(h) {
  var day = h >= SUNRISE - 0.5 && h <= SUNSET + 0.5, k, el, az;
  if (day) {
    // Low on the left, just above the hill's far edge, the way the picture
    // the owner chose is lit: a raking light across the grass all day. It
    // climbs a little toward midday and sinks again; the sky's colours, not
    // the sun's height, tell the hour.
    k = Math.min(1, Math.max(0, (h - SUNRISE) / (SUNSET - SUNRISE)));
    el = -0.1 + 0.01 * Math.sin(Math.PI * k);
    az = -0.34 + 0.03 * Math.sin(Math.PI * k);
  } else {
    var hh = h < SUNRISE ? h + 24 : h; k = Math.min(1, Math.max(0, (hh - (SUNSET + 0.5)) / (24 + SUNRISE - 0.5 - (SUNSET + 0.5))));
    el = 0.05 + Math.sin(Math.PI * k) * 0.06; az = lerp(0.4, 0.34, k);
  }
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
  "  vec3 c = mix(uHor, uMid, smoothstep(-0.04, 0.07, y));",
  "  c = mix(c, uHi, smoothstep(0.04, 0.17, y));",
  "  c = mix(c, uTop, smoothstep(0.13, 0.40, y));",
  "  float s = max(dot(d, uSunDir), 0.0);",
  "  float glow = pow(s, 9.0) * 0.12 * (1.0 - smoothstep(-0.05, 0.2, y)) + pow(s, 30.0) * 0.22 * (1.0 - smoothstep(-0.05, 0.12, y)) + pow(s, 14.0) * 0.1 + pow(s, 80.0) * 0.28 + pow(s, 1200.0) * 0.6;",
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
  "  float up = clamp(0.55 - (vWorld.x - uCam.x) * 0.05 * sign(-uSunDir.x), 0.25, 1.0);",
  "  vec3 col = base * (uSky * 0.6 + mix(vec3(1.0), uSun, 0.35) * uSunI * 0.28 * up);",
  "  vec3 V = normalize(vWorld - uCam);",
  "  float back = pow(max(dot(V, uSunDir), 0.0), 5.0) * vT * vT;",
  "  col += uSun * uSunI * back * vec3(0.3, 0.42, 0.1);",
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
  uniforms: { tDiffuse: { value: null }, uTime: { value: 0 }, uGrain: { value: 0.016 }, uVig: { value: 0.18 } },
  vertexShader: "varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }",
  fragmentShader: [
    "uniform sampler2D tDiffuse; uniform float uTime, uGrain, uVig; varying vec2 vUv;",
    "float rand(vec2 co){ return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453); }",
    "void main(){",
    "  vec4 c = texture2D(tDiffuse, vUv);",
    "  c.rgb = mix(c.rgb, c.rgb * c.rgb * (3.0 - 2.0 * c.rgb), 0.16);",
    "  c.rgb *= vec3(1.015, 1.0, 0.985);",
    "  float n = rand(vUv * vec2(1931.0, 1097.0) + fract(uTime) * 7.0) - 0.5;",
    "  c.rgb += n * uGrain * 0.6;",
    "  vec2 q = vUv - 0.5; c.rgb *= 1.0 - dot(q, q) * uVig * 2.0;",
    "  gl_FragColor = c;",
    "}"
  ].join("\n")
};

var maxAniso = 8;
function flowerTexture(gold) {
  var c = document.createElement("canvas"); c.width = c.height = 256;
  var g = c.getContext("2d"); g.translate(128, 128); g.scale(2, 2);
  var petals = gold ? 5 : 16;
  for (var i = 0; i < petals; i++) {
    g.rotate(Math.PI * 2 / petals);
    var gr = g.createLinearGradient(0, 0, 58, 0);
    if (gold) { gr.addColorStop(0, "#ffd54a"); gr.addColorStop(1, "#f5b821"); g.fillStyle = gr; g.beginPath(); g.ellipse(26, 0, 24, 19, 0, 0, Math.PI * 2); g.fill(); }
    else { gr.addColorStop(0, "#fffef8"); gr.addColorStop(1, "#f2f0e8"); g.fillStyle = gr; g.beginPath(); g.ellipse(32, 0, 26, 7, 0, 0, Math.PI * 2); g.fill(); }
  }
  var core = g.createRadialGradient(0, 0, 0, 0, 0, 16); core.addColorStop(0, "#ffd34d"); core.addColorStop(1, "#e2a21a");
  g.fillStyle = core; g.beginPath(); g.arc(0, 0, 15, 0, Math.PI * 2); g.fill();
  var t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = maxAniso; return t;
}

// Sugar: a little grain in every block's faces, so a block close up catches
// the light the way a real sugar cube does. Drawn once, a tile of 256 pixels.
function sugarNormal() {
  var n = 256, h = new Float32Array(n * n), R = rng(5);
  for (var k = 0; k < 420; k++) {
    var cx = Math.floor(R() * n), cy = Math.floor(R() * n), r = 5 + R() * 13, a = R() - 0.35, ri = Math.ceil(r);
    for (var y = -ri; y <= ri; y++) for (var x = -ri; x <= ri; x++) {
      var d = (x * x + y * y) / (r * r); if (d >= 1) continue;
      h[((cy + y + n) % n) * n + (cx + x + n) % n] += a * (1 - d);
    }
  }
  var c = document.createElement("canvas"); c.width = c.height = n;
  var g = c.getContext("2d"), img = g.createImageData(n, n);
  for (var yy = 0; yy < n; yy++) for (var xx = 0; xx < n; xx++) {
    var dx = h[yy * n + (xx + 1) % n] - h[yy * n + (xx - 1 + n) % n], dy = h[((yy + 1) % n) * n + xx] - h[((yy - 1 + n) % n) * n + xx];
    var nx = -dx * 0.8, ny = dy * 0.8, l = Math.sqrt(nx * nx + ny * ny + 1), i = (yy * n + xx) * 4;
    img.data[i] = (nx / l * 0.5 + 0.5) * 255; img.data[i + 1] = (ny / l * 0.5 + 0.5) * 255; img.data[i + 2] = (1 / l * 0.5 + 0.5) * 255; img.data[i + 3] = 255;
  }
  g.putImageData(img, 0, 0);
  var t = new THREE.CanvasTexture(c); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.colorSpace = THREE.NoColorSpace; t.anisotropy = maxAniso;
  return t;
}

// The cloud: cells of a grid inside a few soft lobes, flat underneath, only
// the shell kept, each block nudged in or out so the surface steps the way
// stacked blocks do.
function cloudCells(size, seed) {
  var R = rng(seed || 41), K = 1.22;
  var lobes = [[0, 0.38, 0, 1.42], [-1.35, 0.32, 0.05, 1.04], [1.42, 0.36, -0.05, 1.06], [-0.62, 1.12, 0.05, 0.96], [0.68, 1.2, 0.0, 0.9],
    [0.05, 1.72, 0.0, 0.62], [1.7, 0.95, 0.05, 0.66], [-1.78, 0.82, 0.0, 0.6], [-2.25, 0.32, 0.05, 0.66], [2.32, 0.38, 0.0, 0.66],
    [0.2, 0.25, 0.62, 1.0], [-0.2, 0.3, -0.6, 1.0], [-1.15, 0.55, 0.55, 0.8], [1.25, 0.5, 0.5, 0.78], [0.4, 1.0, 0.5, 0.7]];
  if (seed) lobes = lobes.filter(function () { return R() > 0.22; }).map(function (l) { return [l[0] * (0.8 + R() * 0.5), l[1] + (R() - 0.5) * 0.4, l[2], l[3] * (0.75 + R() * 0.4)]; });
  function inside(x, y, z) {
    x /= K; y /= K; z /= K;
    // the underside hangs a little lower in the middle and unevenly, the way a cloud's base does
    var base = -0.7 - 0.2 * vnoise(x * 2.3 + 3.1, z * 2.3 + 1.3) * (1 - Math.min(1, Math.abs(x) / 2.2));
    if (y < base) return false;
    for (var i = 0; i < lobes.length; i++) { var l = lobes[i], dx = x - l[0], dy = (y - l[1]) * 1.08, dz = (z - l[2]) * 1.12; if (dx * dx + dy * dy + dz * dz < l[3] * l[3]) return true; }
    return false;
  }
  var cells = [], n = Math.ceil(3.6 * K / size);
  for (var ix = -n; ix <= n; ix++) for (var iy = -n; iy <= n; iy++) for (var iz = -n; iz <= n; iz++) {
    var x = ix * size, y = iy * size, z = iz * size;
    if (!inside(x, y, z)) continue;
    var open = 0;
    [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]].forEach(function (d) { if (!inside(x + d[0] * size, y + d[1] * size, z + d[2] * size)) open++; });
    // each block on the surface sits a little proud of or sunk into its neighbours, the way a pile of blocks does
    var len = Math.sqrt(x * x + y * y + z * z) || 1, r0 = R(), push = open ? (r0 < 0.12 ? -0.25 : r0 > 0.8 ? 0.4 : (r0 - 0.5) * 0.28) * size : 0;
    var j = function () { return (R() - 0.5) * size * 0.06; };
    cells.push({ x: x + x / len * push + j(), y: y + Math.max(0, y / len) * push + j(), z: z + z / len * push + j(), s: 0.9 + R() * 0.18, out: push / size, open: open });
  }
  return cells;
}

export function createWorld(canvas, opts) {
  opts = opts || {};
  var still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  var renderer;
  try { renderer = new THREE.WebGLRenderer({ canvas: canvas, antialias: false, powerPreference: "high-performance" }); }
  catch (e) { return { ok: false }; }
  var small = Math.min(innerWidth, innerHeight) < 700 || innerWidth < 700;
  maxAniso = renderer.capabilities.getMaxAnisotropy();
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap; renderer.shadowMap.autoUpdate = false;

  var scene = new THREE.Scene();
  var camera = new THREE.PerspectiveCamera(28, 1, 0.1, 900);

  // sky
  var skyU = { uTop: { value: new THREE.Color() }, uHi: { value: new THREE.Color() }, uMid: { value: new THREE.Color() }, uHor: { value: new THREE.Color() }, uSun: { value: new THREE.Color() }, uSunDir: { value: new THREE.Vector3(0, 0.2, -1) }, uStars: { value: 0 }, uMoon: { value: 0 }, uTime: { value: 0 }, uDisc: { value: 0.0009 } };
  var sky = new THREE.Mesh(new THREE.SphereGeometry(700, 48, 24), new THREE.ShaderMaterial({ uniforms: skyU, vertexShader: SKY_VS, fragmentShader: SKY_FS, side: THREE.BackSide, depthWrite: false }));
  sky.renderOrder = -1; scene.add(sky);

  // lights
  var sunL = new THREE.DirectionalLight(0xffffff, 3);
  sunL.castShadow = true; sunL.shadow.mapSize.set(small ? 2048 : 4096, small ? 2048 : 4096);
  var sc = sunL.shadow.camera; sc.left = -5; sc.right = 5; sc.top = 5; sc.bottom = -5; sc.near = 1; sc.far = 40;
  sunL.shadow.bias = -0.0004; sunL.shadow.normalBias = 0.02; sunL.shadow.radius = 4; sunL.shadow.blurSamples = 12;
  scene.add(sunL); scene.add(sunL.target);
  var hemi = new THREE.HemisphereLight(0xbcd8f0, 0x3a5a2a, 0.35); scene.add(hemi);
  // Up in the sky the low sun is behind what the story shows, so the stage has
  // its own soft key light from over your left shoulder; on the meadow it is off.
  var stageKey = new THREE.DirectionalLight(0xffffff, 0); scene.add(stageKey); scene.add(stageKey.target);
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
  var dCount = small ? 260 : 650, daisies = new THREE.InstancedMesh(new THREE.CircleGeometry(0.5, 20), new THREE.MeshBasicMaterial({ map: flowerTexture(false), alphaTest: 0.5, side: THREE.DoubleSide }), dCount);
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
  var cupsN = small ? 160 : 420, cups = new THREE.InstancedMesh(new THREE.CircleGeometry(0.5, 16), new THREE.MeshBasicMaterial({ map: flowerTexture(true), alphaTest: 0.5, side: THREE.DoubleSide }), cupsN);
  (function () {
    var m = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler(), sv2 = new THREE.Vector3(), p = new THREE.Vector3(), Rc = rng(613);
    for (var i = 0; i < cupsN; i++) {
      var z = lerp(1.5, 12, Math.pow(Rc(), 0.6)), x = (Rc() * 2 - 1) * (4 + (z + 3) * 0.55), sz = (0.05 + Rc() * 0.03) * (0.8 + (z - 1.5) / 10 * 0.5);
      p.set(x, hillY(x, z) + 0.22 + Rc() * 0.14, z); e.set(-Math.PI / 2 + 0.5 + Rc() * 0.5, (Rc() - 0.5) * 0.6, Rc() * 6.28); q.setFromEuler(e); sv2.set(sz, sz, sz);
      m.compose(p, q, sv2); cups.setMatrixAt(i, m);
    }
  })();
  scene.add(cups);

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
  var SIZE = 0.47, cells = cloudCells(SIZE), N = cells.length, baseCol = new Float32Array(N * 3);
  var blockMat = new THREE.MeshStandardMaterial({ color: 0xfffaf2, roughness: 0.78, metalness: 0, envMapIntensity: 1.1, normalMap: sugarNormal(), normalScale: new THREE.Vector2(0.45, 0.45) });
  // light passing a little way into the blocks: shadowed faces keep a warm glow, like sugar or chalk
  // at night, up on the stage, the blocks light themselves a little, like lanterns, so a chapter reads against the dark sky
  var selfU = { value: 0 };
  blockMat.onBeforeCompile = function (sh) {
    sh.uniforms.uGlow = glowU; sh.uniforms.uSelf = selfU;
    sh.fragmentShader = "uniform vec3 uGlow;\nuniform float uSelf;\n" + sh.fragmentShader.replace("#include <emissivemap_fragment>", "#include <emissivemap_fragment>\n totalEmissiveRadiance += uGlow * (0.6 + 0.4 * vNormal.y) + diffuseColor.rgb * uSelf * (0.75 + 0.25 * vNormal.y);");
  };
  var glowU = { value: new THREE.Color(0, 0, 0) };
  var blocks = new THREE.InstancedMesh(new RoundedBoxGeometry(SIZE, SIZE, SIZE, 4, SIZE * 0.08), blockMat, N);
  blocks.castShadow = true; blocks.receiveShadow = true; blocks.frustumCulled = false; scene.add(blocks);
  (function () {
    var col = new THREE.Color();
    for (var i = 0; i < N; i++) {
      var c = cells[i], v = 0.9 + c.out * 0.18 + Math.min(c.open, 3) * 0.025 + Math.max(-0.08, Math.min(0.06, c.y * 0.05));
      col.setScalar(Math.min(1, Math.max(0.74, v))); blocks.setColorAt(i, col); baseCol[i * 3] = baseCol[i * 3 + 1] = baseCol[i * 3 + 2] = col.r;
    }
    blocks.instanceColor.needsUpdate = true;
  })();
  // The story (story.js): formations the blocks fly through as the page scrolls,
  // on a stage that hangs in front of the camera once it has looked up into the sky.
  var forms = (opts.story || []).map(function (f) { return f(N, cells); }), storyT = 0;
  var stage = { D: 16, U: 0.4, ox: 6, oy: 0.5 };
  // The things the story is about (props.js), on the same stage as the blocks.
  var props = opts.props ? createProps(Object.assign({ small: small, aniso: maxAniso }, opts.props)) : null;
  if (props) scene.add(props.root);
  // each block's turn when the cloud gathers itself again after a scatter
  var Rb = rng(7), delay = [];
  for (var b = 0; b < N; b++) delay.push(Rb() * 0.35 + (cells[b].y + 1) * 0.08);

  // post: bloom on the sun, then film
  // Sharp, not soft (1 Dec 2026, the owner: "Make everything super sharp crisp
  // and extra High quality"): the scene is drawn into a 4x multisampled,
  // half-float buffer, so cube edges and grass blades are clean and the sky's
  // gradient does not band; the long lens's blur is gone; the grain is light.
  var msaa = 4, composer = new EffectComposer(renderer, new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, samples: msaa }));
  composer.addPass(new RenderPass(scene, camera));
  // only what is brighter than white glows: the sun, the line of light, the marker - never a white card
  var bloom = new UnrealBloomPass(new THREE.Vector2(256, 256), 0.22, 0.4, 1.15); composer.addPass(bloom);
  composer.addPass(new OutputPass());
  var film = new ShaderPass(FILM); composer.addPass(film);

  var W = 0, H = 0, lift = 0, view = 0, L = lightAt(12), sun = sunDirAt(12), t = 0, running = false, visible = true, raf = 0;
  var cloudC = new THREE.Vector3(0, 1.7, 0), cloudS = 0.62;
  // The storm: the cloud's blocks whirling loose, for a tap.
  var storm = [];
  (function () {
    var Rs = rng(19);
    for (var i = 0; i < N; i++) storm.push({ r: 1.2 + Math.pow(Rs(), 0.7) * 3.8, a: Rs() * 6.283, h: 0.15 + Rs() * 2.5, sp: 0.25 + Rs() * 0.45, ph: Rs() * 6.283, tx: Rs() * 6.283, ty: Rs() * 6.283, tr: 0.6 + Rs() * 1.6 });
  })();
  var scatterAt = -99;

  // Two framings of the same meadow, both held to the owner's reference: the
  // opening (the cloud to the right of the words) and the footer (the cloud
  // in the middle, the links above it, exactly as the picture is laid out).
  function frame() { return { pos: new THREE.Vector3(), look: new THREE.Vector3(), fov: 28, cloud: new THREE.Vector3(), s: 0.62 }; }
  var frames = [frame(), frame()];
  var lean = { x: 0, y: 0, tx: 0, ty: 0 }, intro = still ? 1 : 0, look = new THREE.Vector3();
  function frameCamera() {
    var aspect = W / H, A = frames[0], B = frames[1];
    if (aspect >= 1.1) {
      A.fov = B.fov = 28;
      A.pos.set(0, 0.9, 17); A.look.set(0, 2.7, 0); A.cloud.set(Math.min(3.0, 1.0 + aspect * 0.95), 2.0, 0); A.s = 0.68;
      B.pos.set(0, 0.95, 17); B.look.set(0, 2.3, 0); B.cloud.set(0, 1.85, 0); B.s = 0.72;
    } else {
      var hf = 34 * Math.PI / 180, f = Math.min(64, 2 * Math.atan(Math.tan(hf / 2) / aspect) * 180 / Math.PI);
      A.fov = B.fov = f;
      A.pos.set(0, 1.0, 15.5); A.look.set(0, 6.6, 0); A.cloud.set(0, 2.2, 0); A.s = 0.8;
      B.pos.set(0, 1.0, 15.5); B.look.set(0, 7.0, 0); B.cloud.set(0, 2.1, 0); B.s = 0.78;
    }
    if (aspect >= 1.1) { stage.U = 0.46 * Math.min(1, Math.max(0.8, aspect / 1.6)); stage.ox = aspect > 1.45 ? 5.4 : 5.0; stage.oy = 0.5; }
    else { stage.U = opts.phoneU || 0.42; stage.ox = opts.phoneOx || 0; stage.oy = opts.phoneOy == null ? 8 : opts.phoneOy; }
    if (aspect >= 1.1 && opts.deskOx != null) stage.ox = opts.deskOx;
    camera.aspect = aspect; placeCamera(); aimSun();
  }
  // Lift: 0 on the meadow, 1 looking up into the sky (45 degrees), where the
  // page's words sit. The rise is a little higher than the cloud, so it slides
  // out of the bottom of the frame on the way up.
  var lastFrame = -1;
  function placeCamera() {
    var F = frames[view], e = lift * lift * (3 - 2 * lift);
    camera.position.copy(F.pos); camera.position.y += e * 2.6;
    look.copy(F.look); look.y = lerp(F.look.y, camera.position.y + 12, e);
    camera.fov = F.fov;
    var ik = 1 - intro, ie = ik * ik * ik;
    camera.position.y += ie * 0.9; camera.position.z += ie * 2.2; look.y += ie * 0.6;
    camera.position.x += lean.x * 0.45 * (1 - e); camera.position.y += lean.y * 0.18 * (1 - e);
    camera.lookAt(look); camera.updateProjectionMatrix();
    cloudC.copy(F.cloud); cloudS = F.s;
    if (lastFrame !== view) { lastFrame = view; aimSun(); }
  }
  // the key light follows the cloud, wherever this framing puts it
  function aimSun() {
    var key = new THREE.Vector3(sun.dir.x >= 0 ? 0.62 : -0.62, sun.moon ? 0.7 : 0.48, 0.78).normalize();
    sunL.position.copy(cloudC).addScaledVector(key, 20); sunL.target.position.copy(cloudC); renderer.shadowMap.needsUpdate = true;
  }
  function resize() {
    var r = canvas.getBoundingClientRect(); W = Math.max(1, Math.round(r.width)); H = Math.max(1, Math.round(r.height));
    var dpr = Math.min(window.devicePixelRatio || 1, W * H > 2600000 ? 1.25 : W * H > 1700000 ? 1.5 : 2) * dprCap;
    renderer.setPixelRatio(dpr); renderer.setSize(W, H, false); composer.setPixelRatio(dpr); composer.setSize(W, H);
    bloom.resolution.set(W / 2, H / 2); moteU.uPx.value = H * dpr / 900;
    frameCamera(); render();
  }

  function applyLight() {
    sun = sunDirAt(L.h);
    skyU.uTop.value.copy(lin(L.top)); skyU.uHi.value.copy(lin(L.hi)); skyU.uMid.value.copy(lin(L.mid)); skyU.uHor.value.copy(lin(L.hor)); skyU.uSun.value.copy(lin(L.sun));
    skyU.uSunDir.value.copy(sun.dir); skyU.uStars.value = L.stars; skyU.uMoon.value = sun.moon ? 1 : 0; skyU.uDisc.value = sun.moon ? 0.00028 : 0.00016;
    sunL.color.copy(lin(L.sun)); sunL.intensity = L.sunI * (sun.moon ? 0.5 : 1.05);
    aimSun();
    hemi.color.copy(lin(L.mid)).lerp(lin(L.amb), 0.4); hemi.groundColor.copy(lin(L.lit)).multiplyScalar(0.5); hemi.intensity = sun.moon ? 0.9 : 0.8;
    grassU.uLit.value.copy(lin(L.lit)); grassU.uDark.value.copy(lin(L.dark)); grassU.uSun.value.copy(lin(L.sun)); grassU.uSky.value.copy(lin(L.amb)).lerp(lin(L.mid), 0.3);
    grassU.uFog.value.copy(lin(L.hor)); grassU.uSunDir.value.copy(sun.dir); grassU.uSunI.value = sunL.intensity;
    glowU.value.copy(lin(L.sun)).multiplyScalar(sun.moon ? 0.035 : 0.22);
    ground.material.color.copy(lin(L.dark)).multiplyScalar(0.8);
    daisies.material.color.setScalar(sun.moon ? 0.16 : 0.95); cups.material.color.copy(daisies.material.color);
    renderer.toneMappingExposure = L.exp;
    moteU.uNight.value = sun.moon ? 1 : 0;
    if (sun.moon) { moteU.uColor.value.setRGB(1.0, 0.78, 0.36); moteU.uK.value = 1.4; }
    else { moteU.uColor.value.copy(lin(L.sun)); moteU.uK.value = 0.6; }
    var disc = skyU.uDisc.value; skyU.uDisc.value = 0;
    envGround.material.color.copy(lin(L.lit)).lerp(lin(L.hor), 0.5).multiplyScalar(0.25);
    if (envRT) envRT.dispose(); envRT = pmrem.fromScene(envScene, 0.04); scene.environment = envRT.texture;
    skyU.uDisc.value = disc;
    film.uniforms.uGrain.value = sun.moon ? 0.026 : 0.016;
    if (props) props.setNight(sun.moon ? 1 : 0);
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
  var m4 = new THREE.Matrix4(), qa = new THREE.Quaternion(), qc = new THREE.Quaternion(), eu = new THREE.Euler(), pv = new THREE.Vector3(), pa = new THREE.Vector3(), sv = new THREE.Vector3();
  function stormPos(i, out, q) {
    var st = storm[i], ang = st.a + t * st.sp * (still ? 0 : 1), S = cloudS * 1.25;
    out.set(cloudC.x + Math.cos(ang) * st.r * S, cloudC.y - 0.6 * S + st.h * S + Math.sin(t * 1.1 + st.ph) * 0.25, cloudC.z + Math.sin(ang) * st.r * 0.55 * S);
    eu.set(st.tx + t * st.tr * 0.6, st.ty + t * st.tr * 0.4, 0); q.setFromEuler(eu);
  }
  // How far the scatter has gone for block i: out fast, held, then gathered back one by one.
  function scatterK(i) {
    var dt = t - scatterAt; if (dt < 0 || dt > 5) return 0;
    var out = smooth(0, 0.7, dt), back = smooth(2.0 + delay[i] * 2.2, 3.1 + delay[i] * 2.2, dt);
    return out * (1 - back);
  }
  // The cloud: every block in its cell, the whole turned a little so its sides
  // show, bobbing slowly; a tap whirls it apart and it gathers itself again.
  var fwd = new THREE.Vector3(), rgt = new THREE.Vector3(), upv = new THREE.Vector3(), org = new THREE.Vector3(), qs = new THREE.Quaternion(), qt = new THREE.Quaternion(), ev = new THREE.Euler(), lp = new THREE.Vector3(), ta = [0, 0, 0], tb = [0, 0, 0], colTmp = new THREE.Color();
  function placeBlocks() {
    var bob = still ? 0 : Math.sin(t * 0.5) * 0.06, sway = still ? 0 : Math.sin(t * 0.17) * 0.05;
    var yaw = 0.42 + sway, cs = Math.cos(yaw), sn = Math.sin(yaw), S = cloudS;
    var qr = new THREE.Quaternion(0, Math.sin(yaw / 2), 0, Math.cos(yaw / 2));
    // the stage: in front of the camera, turned a little so the blocks show their sides
    var stageK = forms.length ? smooth(0.06, 0.8, lift) : 0, A = null, B = null, f = 0;
    if (stageK > 0) {
      camera.updateMatrixWorld();
      fwd.set(0, 0, -1).applyQuaternion(camera.quaternion); rgt.set(1, 0, 0).applyQuaternion(camera.quaternion); upv.set(0, 1, 0).applyQuaternion(camera.quaternion);
      org.copy(camera.position).addScaledVector(fwd, stage.D).addScaledVector(rgt, stage.ox * stage.U).addScaledVector(upv, stage.oy * stage.U);
      ev.set(0.1, -0.24 + (still ? 0 : Math.sin(t * 0.23) * 0.05), 0, "YXZ"); qt.setFromEuler(ev); qs.copy(camera.quaternion).multiply(qt);
      var T = Math.min(forms.length - 1, Math.max(0, storyT)), ai = Math.floor(T); A = forms[ai]; B = forms[Math.min(forms.length - 1, ai + 1)]; f = T - ai;
    }
    for (var i = 0; i < N; i++) {
      var c = cells[i], x = c.x * S, y = c.y * S, z = c.z * S;
      pv.set(cloudC.x + x * cs + z * sn, cloudC.y + y + bob, cloudC.z - x * sn + z * cs); qa.copy(qr);
      var sk = scatterK(i);
      if (sk > 0) { stormPos(i, pa, qc); pv.lerp(pa, sk); qa.slerp(qc, sk); }
      // blocks near the cursor's line of sight drift aside, and settle back when it leaves
      var tx = 0, ty = 0, tz = 0;
      if (hasPointer && !still && lift < 0.3 && sk < 0.05) {
        var ro = ray.ray.origin, rd = ray.ray.direction, wx = pv.x - ro.x, wy = pv.y - ro.y, wz = pv.z - ro.z, pr = wx * rd.x + wy * rd.y + wz * rd.z;
        var qx = wx - rd.x * pr, qy = wy - rd.y * pr, qz = wz - rd.z * pr, qd = Math.sqrt(qx * qx + qy * qy + qz * qz) || 1, ff = Math.max(0, 1 - qd / (0.85 * S / 0.62));
        ff = ff * ff * 0.42 * S / 0.62; tx = qx / qd * ff; ty = qy / qd * ff; tz = qz / qd * ff + ff * 0.3;
      }
      offs3[i * 3] += (tx - offs3[i * 3]) * 0.1; offs3[i * 3 + 1] += (ty - offs3[i * 3 + 1]) * 0.1; offs3[i * 3 + 2] += (tz - offs3[i * 3 + 2]) * 0.1;
      pv.x += offs3[i * 3]; pv.y += offs3[i * 3 + 1]; pv.z += offs3[i * 3 + 2];
      var s1 = S * (0.975 + (c.s - 0.99) * 0.3), cr = baseCol[i * 3], cg = cr, cb = cr;
      if (stageK > 0) {
        // each block leaves a little after the one before it, and arcs as it flies
        var d = delay[i] / 0.65, fi = smooth(0, 1, (f - d * 0.32) / 0.68), ki = smooth(0, 1, (stageK - d * 0.3) / 0.7);
        ta[0] = A.pos[i * 3]; ta[1] = A.pos[i * 3 + 1]; ta[2] = A.pos[i * 3 + 2]; if (A.dyn && !still) A.dyn(i, t, ta);
        tb[0] = B.pos[i * 3]; tb[1] = B.pos[i * 3 + 1]; tb[2] = B.pos[i * 3 + 2]; if (B.dyn && !still) B.dyn(i, t, tb);
        var arc = Math.sin(Math.PI * fi);
        lp.set(ta[0] + (tb[0] - ta[0]) * fi, ta[1] + (tb[1] - ta[1]) * fi + arc * (0.6 + (i % 5) * 0.25) + (still ? 0 : Math.sin(t * 0.9 + i * 0.37) * 0.06), ta[2] + (tb[2] - ta[2]) * fi + arc * 2.2);
        lp.multiplyScalar(stage.U).applyQuaternion(qs).add(org);
        var spin = A.spin[i] * (1 - fi) + B.spin[i] * fi + arc * 0.8;
        if (spin > 0.01 && !still) { ev.set(t * 0.7 * spin + i, t * 0.5 * spin + i * 0.3, 0); qc.setFromEuler(ev); qt.copy(qs).slerp(qc.premultiply(qs), Math.min(1, spin)); } else qt.copy(qs);
        var ss = (A.scl[i] + (B.scl[i] - A.scl[i]) * fi) * stage.U / SIZE;
        pv.lerp(lp, ki); qa.slerp(qt, ki); s1 = s1 + (ss - s1) * ki;
        var r2 = A.col[i * 3] + (B.col[i * 3] - A.col[i * 3]) * fi, g2 = A.col[i * 3 + 1] + (B.col[i * 3 + 1] - A.col[i * 3 + 1]) * fi, b2 = A.col[i * 3 + 2] + (B.col[i * 3 + 2] - A.col[i * 3 + 2]) * fi;
        colTmp.setRGB(r2, g2, b2, THREE.SRGBColorSpace);
        cr += (colTmp.r - cr) * ki; cg += (colTmp.g - cg) * ki; cb += (colTmp.b - cb) * ki;
      }
      sv.set(s1, s1, s1);
      m4.compose(pv, qa, sv); blocks.setMatrixAt(i, m4);
      if (forms.length) { colTmp.setRGB(cr, cg, cb); blocks.setColorAt(i, colTmp); }
    }
    blocks.instanceMatrix.needsUpdate = true; if (forms.length) blocks.instanceColor.needsUpdate = true;
    // the cloud's shadow on the hill, a little toward you and away from the sun
    grassU.uShadow.value.set(cloudC.x + (sun.dir.x < 0 ? 1.0 : -1.0) * S, cloudC.z - 0.4, 4.6 * S, 2.2 * S);
    grassU.uShadowK.value = (sun.moon ? 0.25 : 0.6) * (1 - scatterK(0) * 0.8) * (1 - stageK);
    selfU.value = (sun.moon ? 0.42 : 0.0) * stageK;
    if (stageK > 0) {
      stageKey.position.copy(org).addScaledVector(rgt, -7).addScaledVector(upv, 9).addScaledVector(fwd, -12); stageKey.target.position.copy(org);
      stageKey.intensity = stageK * (sun.moon ? 0.5 : 1.9); stageKey.color.copy(lin(L.sun)).lerp(new THREE.Color(1, 1, 1), 0.7);
    } else stageKey.intensity = 0;
    if (props) {
      if (stageK > 0) props.place(org, qs, stage.U * (opts.props.scale || 1), stageK, lean.x, lean.y); else props.root.visible = false;
      props.update(storyT, stageK, t, frameDt, still);
    }
  }

  // Up in the sky only the sky is drawn: the meadow and the motes
  // are switched off, and the cloud once it has slid out of the frame.
  function render() {
    if (!W) return;
    if (!still) { lean.x += (lean.tx - lean.x) * 0.04; lean.y += (lean.ty - lean.y) * 0.04; intro = Math.min(1, intro + 1 / 150); }
    placeCamera();
    var meadow = lift < 0.97, cloudSeen = lift < 0.9 || forms.length > 0;
    grass.visible = daisies.visible = cups.visible = ground.visible = motes.visible = meadow; blocks.visible = cloudSeen;
    if (lift < 0.5) cursorOnHill();
    skyU.uStars.value = L.stars * (1 - 0.45 * lift);
    grassU.uCam.value.copy(camera.position); grassU.uTime.value = t; skyU.uTime.value = t; film.uniforms.uTime.value = t; moteU.uTime.value = t;
    if (cloudSeen) { placeBlocks(); renderer.shadowMap.needsUpdate = renderer.shadowMap.needsUpdate || (lift < 0.9 && ((Math.round(t * 60) % 2 === 0) || still)); }
    composer.render();
    renderer.shadowMap.needsUpdate = false;
  }
  // If this machine draws it slowly, step down quietly: the multisampling
  // first, then the resolution, then half the grass. Measured, never guessed.
  var last = 0, frames2 = 0, slow = 0, level = 0, dprCap = 1;
  function adapt(now) {
    if (last) { var dt = now - last; if (dt < 200) { frames2++; if (dt > 24) slow++; } }
    last = now;
    if (frames2 >= 90) {
      if (slow > 45 && level < 3) {
        level++;
        if (level === 1) { composer.renderTarget1.samples = composer.renderTarget2.samples = 0; composer.renderTarget1.dispose(); composer.renderTarget2.dispose(); }
        else if (level === 2) { dprCap = 0.75; resize(); }
        else if (level === 3) { blade.instanceCount = Math.floor(count / 2); }
        canvas.setAttribute("data-quality", String(3 - level));
      }
      frames2 = 0; slow = 0;
    }
  }
  function inSky() { return lift >= 0.999 && !forms.length; }
  // the clock runs on real time, so a sequence takes as long on a slow phone as on a fast one
  var lastNow = 0, frameDt = 1 / 60;
  function loop(now) {
    raf = 0; if (!running || !visible) { last = 0; lastNow = 0; return; }
    frameDt = lastNow ? Math.min(0.2, Math.max(0.001, (now - lastNow) / 1000)) : 1 / 60; lastNow = now;
    t += frameDt; if (!inSky()) adapt(now); render();
    if (!still && !inSky()) raf = requestAnimationFrame(loop); else { last = 0; lastNow = 0; }
  }
  function kick() { if (!raf && running && visible && !still && !inSky()) raf = requestAnimationFrame(loop); }
  new ResizeObserver(resize).observe(canvas);
  new IntersectionObserver(function (e) { running = e[0].isIntersecting; kick(); }).observe(canvas);
  document.addEventListener("visibilitychange", function () { visible = !document.hidden; kick(); });
  applyLight(); resize();

  return {
    ok: true,
    // 0 on the meadow, 1 up in the sky; in the sky a frame is drawn only when this changes
    setLift: function (p) { lift = Math.min(1, Math.max(0, p)); if (raf) return; if (inSky() || still) render(); else kick(); },
    // 0 the opening's framing, 1 the footer's
    setView: function (v) { v = v ? 1 : 0; if (v !== view) { view = v; if (!raf) render(); } },
    setHour: function (h) { L = lightAt(h); applyLight(); if (!raf) render(); },
    scatter: function () { if (still || lift > 0.3) return; if (t - scatterAt > 4.5) { scatterAt = t; kick(); } },
    // where the story is: 0 the first formation ... the last; between two, the blocks are on their way
    setStory: function (v) { if (Math.abs(v - storyT) < 0.0005) return; storyT = v; if (!raf) { if (still || inSky()) render(); else kick(); } }
  };
}
