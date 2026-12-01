// Shared by the two looks (island.js, desk.js): the renderer and its film
// (bloom, a touch of chromatic aberration, grain, vignette), the phone that
// shows the real app's screens, drifting motes, the scroll clock, and the
// small labels that scramble into place the way igloo.inc's do.
import * as THREE from "three";
import { EffectComposer } from "three/examples/jsm/postprocessing/EffectComposer.js";
import { RenderPass } from "three/examples/jsm/postprocessing/RenderPass.js";
import { UnrealBloomPass } from "three/examples/jsm/postprocessing/UnrealBloomPass.js";
import { OutputPass } from "three/examples/jsm/postprocessing/OutputPass.js";
import { ShaderPass } from "three/examples/jsm/postprocessing/ShaderPass.js";
import { RoomEnvironment } from "three/examples/jsm/environments/RoomEnvironment.js";
import Lenis from "lenis";

export const clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
export const sm = (a, b, x) => { const k = clamp((x - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); };
export const lerp = (a, b, k) => a + (b - a) * k;
export const ease = (x) => { x = clamp(x, 0, 1); return x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2; };
export function rng(seed) { return () => { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; }; }

const FINAL = {
  uniforms: { tDiffuse: { value: null }, uTime: { value: 0 }, uCA: { value: 0.0015 }, uGrain: { value: 0.035 }, uVig: { value: 0.32 } },
  vertexShader: "varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }",
  fragmentShader: [
    "uniform sampler2D tDiffuse; uniform float uTime, uCA, uGrain, uVig; varying vec2 vUv;",
    "float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }",
    "void main(){",
    "  vec2 d = vUv - 0.5; float r = dot(d, d);",
    "  vec2 o = d * r * uCA * 6.0;",
    "  vec3 c = vec3(texture2D(tDiffuse, vUv + o).r, texture2D(tDiffuse, vUv).g, texture2D(tDiffuse, vUv - o).b);",
    "  c *= 1.0 - r * uVig * 1.6;",
    "  c += (h(vUv * vec2(1733.0, 977.0) + fract(uTime * 3.7)) - 0.5) * uGrain;",
    "  gl_FragColor = vec4(c, 1.0);",
    "}"
  ].join("\n")
};

export function createStage(canvas, opt) {
  opt = opt || {};
  const small = Math.min(innerWidth, innerHeight) < 700;
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: "high-performance" });
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = opt.exposure || 1;
  renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(opt.fov || 35, 1, 0.01, 400);
  const pmrem = new THREE.PMREMGenerator(renderer);
  scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
  scene.environmentIntensity = opt.env == null ? 0.6 : opt.env;
  const composer = new EffectComposer(renderer, new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, samples: small ? 2 : 4 }));
  composer.addPass(new RenderPass(scene, camera));
  const bloom = new UnrealBloomPass(new THREE.Vector2(256, 256), opt.bloom == null ? 0.7 : opt.bloom, 0.55, opt.bloomAt == null ? 0.92 : opt.bloomAt);
  composer.addPass(bloom); composer.addPass(new OutputPass());
  const fin = new ShaderPass(FINAL); composer.addPass(fin);
  let W = 1, H = 1, cap = small ? 1.5 : 1.75, slow = 0, frames = 0, last = 0;
  function resize() {
    W = innerWidth; H = innerHeight;
    const dpr = Math.min(devicePixelRatio || 1, cap);
    renderer.setPixelRatio(dpr); renderer.setSize(W, H, false); composer.setPixelRatio(dpr); composer.setSize(W, H);
    bloom.resolution.set(W / 2, H / 2); camera.aspect = W / H; camera.fov = W / H < 1 ? (opt.fovTall || 54) : (opt.fov || 35); camera.updateProjectionMatrix();
  }
  addEventListener("resize", resize); resize();
  const subs = [];
  let t = 0;
  function frame(now) {
    const dt = last ? Math.min(0.1, (now - last) / 1000) : 1 / 60; last = now; t += dt;
    // a machine that draws it slowly gets fewer pixels, measured, never guessed
    frames++; if (dt > 0.034) slow++;
    if (frames >= 90) { if (slow > 50 && cap > 0.75) { cap = Math.max(0.75, cap - 0.35); resize(); } frames = 0; slow = 0; }
    subs.forEach((f) => f(t, dt));
    fin.uniforms.uTime.value = t;
    composer.render();
    requestAnimationFrame(frame);
  }
  requestAnimationFrame(frame);
  return { renderer, scene, camera, composer, bloom, fin, small, onFrame: (f) => subs.push(f), size: () => [W, H] };
}

// ---- the phone: a titanium frame, glass, and the app's own screenshots ----
function rrShape(w, h, r) {
  const s = new THREE.Shape(), x = -w / 2, y = -h / 2;
  s.moveTo(x + r, y); s.lineTo(x + w - r, y); s.absarc(x + w - r, y + r, r, -Math.PI / 2, 0, false);
  s.lineTo(x + w, y + h - r); s.absarc(x + w - r, y + h - r, r, 0, Math.PI / 2, false);
  s.lineTo(x + r, y + h); s.absarc(x + r, y + h - r, r, Math.PI / 2, Math.PI, false);
  s.lineTo(x, y + r); s.absarc(x + r, y + r, r, Math.PI, Math.PI * 1.5, false);
  return s;
}
export function makePhone(base) {
  const W = 0.0715, H = 0.1469, R = 0.0105, D = 0.0062, B = 0.0009;
  const g = new THREE.Group();
  const frame = new THREE.MeshPhysicalMaterial({ color: "#aeb4bb", metalness: 1, roughness: 0.3, clearcoat: 0.4, clearcoatRoughness: 0.2 });
  const bodyG = new THREE.ExtrudeGeometry(rrShape(W - 2 * B, H - 2 * B, R - B), { depth: D, bevelEnabled: true, bevelThickness: B, bevelSize: B, bevelSegments: 4, curveSegments: 24 });
  bodyG.translate(0, 0, -D / 2);
  g.add(new THREE.Mesh(bodyG, frame));
  // the screen: a canvas that crossfades between screenshots and can carry a banner
  const cv = document.createElement("canvas"); cv.width = 720; cv.height = 1480;
  const cx = cv.getContext("2d"), tex = new THREE.CanvasTexture(cv);
  tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 8;
  const sw = W - 0.0034, sh = H - 0.0034;
  const sg = new THREE.ShapeGeometry(rrShape(sw, sh, R - 0.0017), 24), pos = sg.attributes.position, uv = sg.attributes.uv;
  for (let i = 0; i < pos.count; i++) uv.setXY(i, pos.getX(i) / sw + 0.5, pos.getY(i) / sh + 0.5);
  const screen = new THREE.Mesh(sg, new THREE.MeshBasicMaterial({ map: tex, toneMapped: false, color: new THREE.Color(0.8, 0.8, 0.8), fog: false }));
  screen.position.z = D / 2 + B + 0.0002; g.add(screen);
  const glass = new THREE.Mesh(sg, new THREE.MeshPhysicalMaterial({ color: "#000000", roughness: 0.04, metalness: 0, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, envMapIntensity: 1.4 }));
  glass.position.z = D / 2 + B + 0.0005; g.add(glass);
  const btnG = new THREE.BoxGeometry(0.0012, 0.012, 0.0028);
  [[W / 2 + 0.0004, 0.025], [-W / 2 - 0.0004, 0.032], [-W / 2 - 0.0004, 0.014]].forEach(([x, y]) => { const m = new THREE.Mesh(btnG, frame); m.position.set(x, y, 0); g.add(m); });
  const imgs = {}, keys = ["today", "capture", "plan", "todo", "path", "you", "ask", "todaynight"];
  keys.forEach((k) => { const im = new Image(); im.src = base + k + ".webp"; im.onload = () => { if (k === cur) draw(); }; imgs[k] = im; });
  let cur = "today", prev = null, fade = 1, banner = 0, bannerText = null, dirty = true;
  function paint(k, a) {
    const im = imgs[k]; if (!im || !im.complete || !im.naturalWidth) return;
    cx.globalAlpha = a; const s = cv.width / im.naturalWidth; cx.drawImage(im, 0, 0, im.naturalWidth, Math.min(im.naturalHeight, cv.height / s), 0, 0, cv.width, Math.min(cv.height, im.naturalHeight * s)); cx.globalAlpha = 1;
  }
  function draw() {
    cx.fillStyle = "#f6f7fb"; cx.fillRect(0, 0, cv.width, cv.height);
    if (prev && fade < 1) paint(prev, 1);
    paint(cur, prev ? fade : 1);
    // the island at the top of the screen
    cx.fillStyle = "#000"; const iw = 210, ih = 58; cx.beginPath(); cx.roundRect((cv.width - iw) / 2, 22, iw, ih, 29); cx.fill();
    if (banner > 0.001 && bannerText) {
      const y = -150 + banner * 190, x = 28, w = cv.width - 56, h = 132;
      cx.save(); cx.shadowColor = "rgba(0,0,0,.25)"; cx.shadowBlur = 30; cx.shadowOffsetY = 10; cx.fillStyle = "rgba(252,252,250,.97)"; cx.beginPath(); cx.roundRect(x, y, w, h, 34); cx.fill(); cx.restore();
      cx.fillStyle = "#f2ae2e"; cx.beginPath(); cx.roundRect(x + 26, y + 30, 72, 72, 18); cx.fill();
      cx.fillStyle = "#5d6d80"; cx.font = "600 24px Geist, sans-serif"; cx.fillText(bannerText[0], x + 122, y + 56);
      cx.fillStyle = "#13202f"; cx.font = "600 30px Geist, sans-serif"; cx.fillText(bannerText[1], x + 122, y + 96);
    }
    tex.needsUpdate = true; dirty = false;
  }
  draw();
  return {
    group: g,
    setScreen(k) { if (k === cur) return; prev = cur; cur = k; fade = 0; dirty = true; },
    setBanner(k, text) { if (text) bannerText = text; if (Math.abs(k - banner) > 0.002) { banner = k; dirty = true; } },
    update(dt) { if (fade < 1) { fade = Math.min(1, fade + dt * 3.2); dirty = true; } if (dirty) draw(); }
  };
}

// ---- motes: dust in the light, snow in the dark ----
export function makeMotes(n, box, color, size) {
  const pos = new Float32Array(n * 3), seed = new Float32Array(n), R = rng(91);
  for (let i = 0; i < n; i++) { pos[i * 3] = (R() - 0.5) * box[0]; pos[i * 3 + 1] = (R() - 0.5) * box[1]; pos[i * 3 + 2] = (R() - 0.5) * box[2]; seed[i] = R(); }
  const g = new THREE.BufferGeometry(); g.setAttribute("position", new THREE.BufferAttribute(pos, 3)); g.setAttribute("aSeed", new THREE.BufferAttribute(seed, 1));
  const u = { uTime: { value: 0 }, uColor: { value: new THREE.Color(color) }, uSize: { value: size || 30 }, uBox: { value: new THREE.Vector3().fromArray(box) }, uK: { value: 1 } };
  const m = new THREE.Points(g, new THREE.ShaderMaterial({
    uniforms: u, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
    vertexShader: "uniform float uTime, uSize; uniform vec3 uBox; attribute float aSeed; varying float vA; void main(){ vec3 p = position; p.y = mod(p.y + uBox.y * 0.5 - uTime * (0.02 + aSeed * 0.05) * uBox.y * 0.1, uBox.y) - uBox.y * 0.5; p.x += sin(uTime * 0.3 + aSeed * 30.0) * 0.08 * uBox.x * 0.1; vec4 mv = modelViewMatrix * vec4(p, 1.0); gl_Position = projectionMatrix * mv; gl_PointSize = uSize * (0.4 + aSeed) / -mv.z; vA = 0.35 + 0.65 * fract(aSeed * 7.0); }",
    fragmentShader: "uniform vec3 uColor; uniform float uK; varying float vA; void main(){ float d = length(gl_PointCoord - 0.5); float a = smoothstep(0.5, 0.0, d); gl_FragColor = vec4(uColor * a * a * vA * uK, 1.0); }"
  }));
  m.frustumCulled = false; m.userData.u = u;
  return m;
}

// ---- the scroll: which beat we are in, as a number (2.4 = 40% of the way from beat 2 to 3) ----
export function startScroll(onBeat) {
  const beats = Array.from(document.querySelectorAll("[data-beat]")), still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  let centers = [], cur = -1;
  const measure = () => { centers = beats.map((b) => { const r = b.getBoundingClientRect(); return r.top + scrollY + r.height / 2; }); };
  addEventListener("resize", measure); addEventListener("load", measure); measure();
  const idx = document.getElementById("idx"), bar = document.getElementById("bar");
  function at() {
    const v = scrollY + innerHeight / 2;
    if (!centers.length || v <= centers[0]) return 0;
    for (let i = 0; i < centers.length - 1; i++) if (v < centers[i + 1]) return i + sm(0.25, 0.75, (v - centers[i]) / (centers[i + 1] - centers[i]));
    return centers.length - 1;
  }
  function tick() {
    const s = at(), b = Math.round(s);
    if (b !== cur) {
      cur = b; beats.forEach((el, i) => el.classList.toggle("on", i === b));
      const lab = beats[b] && beats[b].querySelector("[data-scramble]"); if (lab) scramble(lab);
      if (idx) idx.textContent = String(Math.min(6, b)).padStart(2, "0");
    }
    if (bar) bar.style.transform = "scaleY(" + clamp(s / (beats.length - 1), 0, 1) + ")";
    onBeat(s);
  }
  if (!still) { const lenis = new Lenis({ lerp: 0.085 }); lenis.on("scroll", tick); (function raf(t) { lenis.raf(t); requestAnimationFrame(raf); })(performance.now()); }
  addEventListener("scroll", tick, { passive: true }); tick();
}
const GLYPHS = "abcdefghijklmnopqrstuvwxyz0123456789·/";
export function scramble(el) {
  const final = el.getAttribute("data-text") || el.textContent; el.setAttribute("data-text", final);
  let f = 0; const n = 18;
  (function step() {
    f++; el.textContent = final.split("").map((c, i) => (c === " " || i < (f / n) * final.length) ? c : GLYPHS[(Math.random() * GLYPHS.length) | 0]).join("");
    if (f < n) requestAnimationFrame(step); else el.textContent = final;
  })();
}
// a soft ring that follows the pointer and opens over links
export function cursor() {
  if (matchMedia("(pointer: coarse)").matches) return;
  const r = document.createElement("i"); r.className = "cur"; document.body.appendChild(r);
  let x = innerWidth / 2, y = innerHeight / 2, tx = x, ty = y;
  addEventListener("pointermove", (e) => { tx = e.clientX; ty = e.clientY; r.classList.toggle("big", !!e.target.closest("a,button,input")); });
  (function f() { x += (tx - x) * 0.2; y += (ty - y) * 0.2; r.style.transform = `translate(${x}px,${y}px)`; requestAnimationFrame(f); })();
}
