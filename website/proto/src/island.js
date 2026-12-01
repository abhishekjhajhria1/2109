// The floating island (1 Dec 2026, the owner: "make it more like igloo
// website ... add more n more details ... show me both examples the floating
// one and this desk one"). A small world of your day hangs in the night:
// home, college, the office, the gym, a cafe, a pond, on a slab of rock with
// ice growing under it. Saekhi is the light that moves between the places.
// As you scroll the camera visits each one while the phone in front shows the
// app doing that part of the day.
import * as THREE from "three";
import { RoundedBoxGeometry } from "three/examples/jsm/geometries/RoundedBoxGeometry.js";
import { createStage, makePhone, makeMotes, startScroll, cursor, scramble, clamp, sm, lerp, rng } from "./common.js";
import { CAST, GROUP_NAME, pickStory, choose } from "./stories.js";

const stage = createStage(document.getElementById("gl"), { fov: 34, exposure: 1.05, env: 0.35, bloom: 0.75, bloomAt: 1.15 });
const { scene, camera, renderer } = stage;
scene.add(camera);
scene.fog = new THREE.FogExp2("#050c18", 0.018);
const R = rng(7);

// ---------- the sky: deep blue, a glow at the horizon, a few stars ----------
const skyU = { uTime: { value: 0 } };
scene.add(new THREE.Mesh(new THREE.SphereGeometry(150, 48, 24), new THREE.ShaderMaterial({
  uniforms: skyU, side: THREE.BackSide, depthWrite: false, fog: false,
  vertexShader: "varying vec3 vD; void main(){ vD = normalize(position); gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }",
  fragmentShader: [
    "uniform float uTime; varying vec3 vD;",
    "float h(vec3 p){ return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }",
    "void main(){ vec3 d = normalize(vD); float y = d.y;",
    "  vec3 c = mix(vec3(0.003, 0.008, 0.02), vec3(0.02, 0.055, 0.12), smoothstep(-0.5, 0.6, y));",
    "  c += vec3(0.04, 0.09, 0.17) * exp(-abs(y + 0.05) * 5.0);",
    "  c += vec3(0.05, 0.03, 0.01) * exp(-abs(y + 0.02) * 14.0) * smoothstep(0.2, 1.0, d.x * 0.5 + 0.5);",
    "  vec3 g = floor(d * 340.0); float s = h(g);",
    "  c += vec3(0.85, 0.92, 1.0) * step(0.9972, s) * (0.55 + 0.45 * sin(uTime * 1.7 + s * 90.0)) * smoothstep(-0.15, 0.35, y);",
    "  gl_FragColor = vec4(c, 1.0); }"
  ].join("\n")
})));

// ---------- lights ----------
scene.add(new THREE.HemisphereLight("#8fb6ff", "#141c2a", 0.32));
const moon = new THREE.DirectionalLight("#cfe0ff", 1.55);
moon.position.set(-7, 11, 6); moon.castShadow = true; moon.shadow.mapSize.set(2048, 2048);
Object.assign(moon.shadow.camera, { left: -7, right: 7, top: 7, bottom: -7, near: 1, far: 30 });
moon.shadow.bias = -0.0005; moon.shadow.normalBias = 0.02; moon.shadow.radius = 3;
scene.add(moon);
const rim = new THREE.DirectionalLight("#ffb46b", 1.1); rim.position.set(8, 3, -7); scene.add(rim);

// ---------- the island's outline ----------
const outline = (a) => 5 + 0.42 * Math.sin(3 * a + 1) + 0.28 * Math.sin(5 * a + 2) + 0.14 * Math.sin(9 * a + 0.5);
const shape = new THREE.Shape();
for (let i = 0; i <= 120; i++) { const a = i / 120 * Math.PI * 2, r = outline(a); const x = Math.cos(a) * r, y = Math.sin(a) * r; if (i) shape.lineTo(x, y); else shape.moveTo(x, y); }

// the ground's face, painted: lawns, paths, the pond's edge
const S = 2048, cv = document.createElement("canvas"); cv.width = cv.height = S;
const g2 = cv.getContext("2d"), P = (x, z) => [(x + 6) / 12 * S, (z + 6) / 12 * S];
const PLACES = {
  home: [-2.6, 1.9], college: [1.5, -2.0], office: [3.0, 1.3], gym: [-2.7, -1.4], cafe: [0.4, 2.8], park: [-0.3, 0.1]
};
g2.fillStyle = "#cfc8b9"; g2.fillRect(0, 0, S, S);
// soft variation, like a clay surface
for (let i = 0; i < 1400; i++) { const [x, y] = [R() * S, R() * S]; g2.fillStyle = `rgba(${150 + R() * 60},${140 + R() * 50},${120 + R() * 40},${0.03 + R() * 0.04})`; g2.beginPath(); g2.arc(x, y, 6 + R() * 30, 0, 7); g2.fill(); }
const lawn = (x, z, r, c) => { const [px, py] = P(x, z); const gr = g2.createRadialGradient(px, py, 0, px, py, r / 12 * S); gr.addColorStop(0, c); gr.addColorStop(0.75, c); gr.addColorStop(1, "rgba(184,200,160,0)"); g2.fillStyle = gr; g2.beginPath(); g2.arc(px, py, r / 12 * S, 0, 7); g2.fill(); };
lawn(-0.3, 0.1, 1.9, "#b4c79c"); lawn(-2.7, 2.2, 1.1, "#bccda5"); lawn(-2.2, -2.7, 1.3, "#adc293"); lawn(3.4, -0.6, 0.9, "#b9caa0"); lawn(-3.9, 0.3, 0.8, "#b3c69b"); lawn(1.9, 3.2, 0.8, "#b8c99f");
const ROAD = [PLACES.home, PLACES.cafe, PLACES.office, PLACES.college, PLACES.gym, PLACES.home];
g2.strokeStyle = "#d4cab7"; g2.lineWidth = 0.34 / 12 * S; g2.lineCap = "round"; g2.lineJoin = "round";
const roadCurve = new THREE.CatmullRomCurve3(ROAD.slice(0, 5).map(([x, z]) => new THREE.Vector3(x, 0.02, z)), true, "centripetal");
g2.beginPath(); roadCurve.getPoints(200).forEach((p, i) => { const [x, y] = P(p.x, p.z); if (i) g2.lineTo(x, y); else g2.moveTo(x, y); }); g2.closePath(); g2.stroke();
g2.strokeStyle = "rgba(255,255,255,.55)"; g2.lineWidth = 3; g2.setLineDash([18, 22]); g2.stroke(); g2.setLineDash([]);
// spokes to the pond
g2.strokeStyle = "#d9d0bf"; g2.lineWidth = 0.18 / 12 * S;
Object.values(PLACES).forEach(([x, z]) => { const [a, b] = P(x, z), [c, d] = P(-0.3, 0.1); g2.beginPath(); g2.moveTo(a, b); g2.quadraticCurveTo((a + c) / 2 + 40, (b + d) / 2 - 30, c, d); g2.stroke(); });
const [px0, py0] = P(-0.3, 0.1); g2.fillStyle = "#cbbfa8"; g2.beginPath(); g2.arc(px0, py0, 0.95 / 12 * S, 0, 7); g2.fill();
const groundTex = new THREE.CanvasTexture(cv); groundTex.colorSpace = THREE.SRGBColorSpace; groundTex.anisotropy = 8;
groundTex.repeat.set(1 / 12, 1 / 12); groundTex.offset.set(0.5, 0.5);

const top = new THREE.ExtrudeGeometry(shape, { depth: 0.35, bevelEnabled: true, bevelThickness: 0.12, bevelSize: 0.12, bevelSegments: 4, curveSegments: 120 });
top.translate(0, 0, -0.35); top.rotateX(-Math.PI / 2);
const ground = new THREE.Mesh(top, [new THREE.MeshStandardMaterial({ map: groundTex, roughness: 0.92 }), new THREE.MeshStandardMaterial({ color: "#c9bfae", roughness: 0.95 })]);
ground.receiveShadow = true; ground.position.y = -0.12; scene.add(ground);

// ---------- the rock under it, faceted, darker toward the point ----------
(function rock() {
  const prof = [];
  for (let i = 0; i <= 28; i++) { const t = i / 28, y = -0.4 - t * 4.6, r = 4.95 * Math.pow(1 - t, 0.75) * (1 - 0.12 * Math.sin(t * 9)); prof.push(new THREE.Vector2(Math.max(0.02, r), y)); }
  let gg = new THREE.LatheGeometry(prof, 72);
  gg = gg.toNonIndexed();
  const p = gg.attributes.position, col = new Float32Array(p.count * 3), c = new THREE.Color();
  const key = (x, y, z) => Math.sin(x * 1.7 + z * 0.9) * 0.5 + Math.sin(z * 2.3 - y * 1.1) * 0.35 + Math.sin(x * 4.1 + y * 3.7) * 0.15;
  for (let i = 0; i < p.count; i++) {
    let x = p.getX(i), y = p.getY(i), z = p.getZ(i); const a = Math.atan2(z, x), k = outline(a) / 5;
    const n = key(x, y, z), depth = -y / 5;
    x *= k * (1 + n * 0.12 * depth); z *= k * (1 + n * 0.12 * depth); y += n * 0.25 * depth;
    p.setXYZ(i, x, y, z);
    c.setHSL(0.6, 0.18, 0.13 + 0.06 * n - depth * 0.07); col.set([c.r, c.g, c.b], i * 3);
  }
  gg.setAttribute("color", new THREE.BufferAttribute(col, 3)); gg.computeVertexNormals();
  const m = new THREE.Mesh(gg, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.85, metalness: 0.05, flatShading: true }));
  m.castShadow = true; scene.add(m);
})();

// ---------- ice, growing under the rock and out of its sides ----------
const ice = new THREE.MeshPhysicalMaterial({ color: "#cdeaff", transmission: 1, thickness: 0.8, roughness: 0.06, ior: 1.31, attenuationColor: "#4aa8ff", attenuationDistance: 1.4, specularIntensity: 1, envMapIntensity: 1.6, emissive: "#1d5f8f", emissiveIntensity: 0.35, flatShading: true });
function crystal(len, rad) { const g = new THREE.CylinderGeometry(rad * 0.7, rad, len, 6, 1); const tip = new THREE.ConeGeometry(rad * 0.7, rad * 2.2, 6); tip.translate(0, len / 2 + rad * 1.1, 0); const grp = new THREE.Group(); grp.add(new THREE.Mesh(g, ice), new THREE.Mesh(tip, ice)); return grp; }
for (let i = 0; i < 26; i++) {
  const a = R() * Math.PI * 2, t = 0.25 + R() * 0.7, r = outline(a) * Math.pow(1 - t, 0.75) * 0.9, y = -0.4 - t * 4.6;
  const c = crystal(0.5 + R() * 1.6 * (1 - t * 0.5), 0.09 + R() * 0.16);
  c.position.set(Math.cos(a) * r, y, Math.sin(a) * r);
  c.lookAt(Math.cos(a) * r * 2.2, y - 2.5 - R() * 2, Math.sin(a) * r * 2.2); c.rotateX(Math.PI / 2);
  scene.add(c);
}
for (let i = 0; i < 7; i++) { const c = crystal(1.2 + R() * 1.8, 0.16 + R() * 0.12); c.position.set((R() - 0.5) * 0.8, -4.9 - R() * 0.3, (R() - 0.5) * 0.8); c.rotation.set(Math.PI + (R() - 0.5) * 0.7, R() * 6, (R() - 0.5) * 0.7); scene.add(c); }
const coreLight = new THREE.PointLight("#58b6ff", 6, 7, 2); coreLight.position.set(0, -3.6, 0); scene.add(coreLight);

// ---------- the town, in clay ----------
const CLAY = new THREE.MeshStandardMaterial({ color: "#d9d3c8", roughness: 0.8 });
const CLAY2 = new THREE.MeshStandardMaterial({ color: "#c9bfaf", roughness: 0.82 });
const ROOF = new THREE.MeshStandardMaterial({ color: "#d3c2ab", roughness: 0.75 });
const DARK = new THREE.MeshStandardMaterial({ color: "#2b3442", roughness: 0.6 });
const WIN = new THREE.MeshBasicMaterial({ color: new THREE.Color(2.6, 1.9, 1.05) });
const WIN_DIM = new THREE.MeshStandardMaterial({ color: "#3a4a5e", roughness: 0.3, metalness: 0.4 });
let CUR = null; const PICK = [];
function box(w, h, d, mat, x, y, z, r) { const m = new THREE.Mesh(new RoundedBoxGeometry(w, h, d, 3, r == null ? Math.min(w, h, d) * 0.08 : r), mat); m.position.set(x, y, z); m.castShadow = m.receiveShadow = true; if (CUR) { m.userData.place = CUR; PICK.push(m); } scene.add(m); return m; }
function windows(x0, y0, z0, face, cols, rows, gapX, gapY, lit) {
  // face: 'z+' 'x+' etc. small planes just off the wall, some lit
  const geo = new THREE.PlaneGeometry(gapX * 0.55, gapY * 0.55);
  for (let c = 0; c < cols; c++) for (let r = 0; r < rows; r++) {
    const on = R() < (lit == null ? 0.65 : lit), m = new THREE.Mesh(geo, on ? WIN : WIN_DIM);
    const u = (c - (cols - 1) / 2) * gapX, v = y0 + r * gapY;
    if (face === "z+") m.position.set(x0 + u, v, z0 + 0.005);
    if (face === "z-") { m.position.set(x0 + u, v, z0 - 0.005); m.rotation.y = Math.PI; }
    if (face === "x+") { m.position.set(x0 + 0.005, v, z0 + u); m.rotation.y = Math.PI / 2; }
    if (face === "x-") { m.position.set(x0 - 0.005, v, z0 + u); m.rotation.y = -Math.PI / 2; }
    scene.add(m);
  }
}
function prismRoof(w, h, d, x, y, z, ry) {
  const s = new THREE.Shape(); s.moveTo(-w / 2, 0); s.lineTo(w / 2, 0); s.lineTo(0, h); s.closePath();
  const g = new THREE.ExtrudeGeometry(s, { depth: d, bevelEnabled: true, bevelThickness: 0.02, bevelSize: 0.02, bevelSegments: 2 }); g.translate(0, 0, -d / 2);
  const m = new THREE.Mesh(g, ROOF); m.position.set(x, y, z); m.rotation.y = ry || 0; m.castShadow = m.receiveShadow = true; scene.add(m); return m;
}
// home
(function () {
  CUR = "home"; const [x, z] = PLACES.home;
  box(1.05, 0.62, 0.86, CLAY, x, 0.31, z); prismRoof(1.2, 0.46, 0.98, x, 0.62, z, Math.PI / 2);
  box(0.13, 0.32, 0.13, CLAY2, x + 0.25, 0.95, z - 0.2);
  windows(x, 0.32, z + 0.431, "z+", 3, 1, 0.3, 0.3, 1); windows(x + 0.526, 0.32, z, "x+", 2, 1, 0.34, 0.3, 1);
  box(0.16, 0.3, 0.02, DARK, x - 0.35, 0.15, z + 0.44);
  const post = new THREE.BoxGeometry(0.03, 0.12, 0.03);
  for (let i = 0; i < 22; i++) { const a = i / 22 * Math.PI * 1.3 + 0.4, m = new THREE.Mesh(post, CLAY2); m.position.set(x + Math.cos(a) * 1.0, 0.06, z + 0.15 + Math.sin(a) * 0.75); m.castShadow = true; scene.add(m); }
})();
// college: a hall with columns, steps, a clock tower
(function () {
  CUR = "college"; const [x, z] = PLACES.college;
  box(2.2, 0.82, 1.1, CLAY, x, 0.41, z); box(2.36, 0.08, 1.24, CLAY2, x, 0.86, z);
  prismRoof(2.36, 0.34, 0.3, x, 0.9, z + 0.47, 0);
  const colG = new THREE.CylinderGeometry(0.05, 0.055, 0.74, 16);
  for (let i = 0; i < 7; i++) { const m = new THREE.Mesh(colG, CLAY); m.position.set(x - 0.96 + i * 0.32, 0.42, z + 0.7); m.castShadow = true; scene.add(m); }
  for (let i = 0; i < 3; i++) box(2.4 - i * 0.12, 0.05, 0.34 - i * 0.08, CLAY2, x, 0.025 + i * 0.05, z + 0.86 - i * 0.04, 0.01);
  windows(x, 0.42, z + 0.552, "z+", 6, 1, 0.32, 0.3, 0.8);
  box(0.46, 1.7, 0.46, CLAY, x + 1.35, 0.85, z - 0.25);
  const cap = new THREE.Mesh(new THREE.ConeGeometry(0.38, 0.5, 4), ROOF); cap.position.set(x + 1.35, 1.95, z - 0.25); cap.rotation.y = Math.PI / 4; cap.castShadow = true; scene.add(cap);
  const face = new THREE.Mesh(new THREE.CircleGeometry(0.13, 32), new THREE.MeshBasicMaterial({ color: new THREE.Color(2.2, 2.0, 1.6) })); face.position.set(x + 1.35, 1.45, z - 0.019); scene.add(face);
  const hand = new THREE.Mesh(new THREE.BoxGeometry(0.012, 0.1, 0.005), DARK); hand.position.set(x + 1.35, 1.48, z - 0.012); scene.add(hand); hand.userData.clock = true; window.__hand = hand;
})();
// office: two glass towers with lit floors, a blinking light on top
const officeBlink = new THREE.Mesh(new THREE.SphereGeometry(0.035, 12, 8), new THREE.MeshBasicMaterial({ color: new THREE.Color(4, 0.4, 0.3) }));
(function () {
  CUR = "office"; const [x, z] = PLACES.office;
  const fc = document.createElement("canvas"); fc.width = 256; fc.height = 512; const f = fc.getContext("2d");
  f.fillStyle = "#1b2a3d"; f.fillRect(0, 0, 256, 512);
  for (let r = 0; r < 24; r++) for (let c = 0; c < 8; c++) { const on = R() < 0.55; f.fillStyle = on ? `rgba(255,${200 + R() * 40},${130 + R() * 50},${0.75 + R() * 0.25})` : "rgba(120,150,190,.18)"; f.fillRect(8 + c * 31, 8 + r * 21, 24, 13); }
  const ft = new THREE.CanvasTexture(fc); ft.colorSpace = THREE.SRGBColorSpace;
  const glass = new THREE.MeshStandardMaterial({ color: "#7c9ab8", roughness: 0.15, metalness: 0.6, emissive: "#ffffff", emissiveMap: ft, emissiveIntensity: 1.6, map: ft });
  box(0.9, 2.9, 0.9, glass, x, 1.45, z, 0.03); box(0.96, 0.08, 0.96, CLAY, x, 2.92, z, 0.02);
  box(0.7, 1.9, 0.7, glass, x + 0.85, 0.95, z - 0.55, 0.03); box(0.76, 0.06, 0.76, CLAY, x + 0.85, 1.92, z - 0.55, 0.02);
  box(0.2, 0.14, 0.24, CLAY2, x - 0.15, 3.03, z + 0.1);
  const ant = new THREE.Mesh(new THREE.CylinderGeometry(0.008, 0.012, 0.6, 8), DARK); ant.position.set(x + 0.2, 3.25, z - 0.2); scene.add(ant);
  officeBlink.position.set(x + 0.2, 3.56, z - 0.2); scene.add(officeBlink);
  box(1.6, 0.04, 1.0, CLAY2, x + 0.3, 0.02, z - 0.2, 0.01);
})();
// gym: a hall, a running track beside it
(function () {
  CUR = "gym"; const [x, z] = PLACES.gym;
  box(1.3, 0.5, 0.85, CLAY, x, 0.25, z); box(1.36, 0.06, 0.92, CLAY2, x, 0.52, z);
  windows(x + 0.656, 0.28, z, "x+", 3, 1, 0.25, 0.25, 0.9);
  const tc = document.createElement("canvas"); tc.width = 512; tc.height = 64; const t = tc.getContext("2d"); t.fillStyle = "#b8604a"; t.fillRect(0, 0, 512, 64); t.strokeStyle = "rgba(255,255,255,.7)"; t.lineWidth = 2; [16, 32, 48].forEach((y) => { t.beginPath(); t.moveTo(0, y); t.lineTo(512, y); t.stroke(); });
  const tt = new THREE.CanvasTexture(tc); tt.colorSpace = THREE.SRGBColorSpace; tt.wrapS = THREE.RepeatWrapping; tt.repeat.set(8, 1);
  const ring = new THREE.Mesh(new THREE.RingGeometry(0.62, 0.86, 96, 1), new THREE.MeshStandardMaterial({ map: tt, roughness: 0.9 }));
  const uv = ring.geometry.attributes.uv, pp = ring.geometry.attributes.position;
  for (let i = 0; i < uv.count; i++) { const a = Math.atan2(pp.getY(i), pp.getX(i)), r = Math.hypot(pp.getX(i), pp.getY(i)); uv.setXY(i, a / (Math.PI * 2) + 0.5, (r - 0.62) / 0.24); }
  ring.rotation.x = -Math.PI / 2; ring.scale.set(1.45, 1, 1); ring.position.set(x + 0.55, 0.012, z - 1.25); ring.receiveShadow = true; scene.add(ring);
  const field = new THREE.Mesh(new THREE.CircleGeometry(0.62, 64), new THREE.MeshStandardMaterial({ color: "#8fae74", roughness: 0.95 }));
  field.rotation.x = -Math.PI / 2; field.scale.set(1.45, 1, 1); field.position.set(x + 0.55, 0.011, z - 1.25); field.receiveShadow = true; scene.add(field);
})();
// cafe: a small house with a striped awning and tables under umbrellas
(function () {
  CUR = "cafe"; const [x, z] = PLACES.cafe;
  box(0.95, 0.55, 0.75, CLAY, x, 0.275, z); box(1.0, 0.06, 0.8, CLAY2, x, 0.57, z);
  windows(x, 0.28, z + 0.376, "z+", 2, 1, 0.36, 0.3, 1);
  const ac = document.createElement("canvas"); ac.width = 256; ac.height = 32; const a = ac.getContext("2d");
  for (let i = 0; i < 16; i++) { a.fillStyle = i % 2 ? "#f6f0e2" : "#e8a43a"; a.fillRect(i * 16, 0, 16, 32); }
  const at = new THREE.CanvasTexture(ac); at.colorSpace = THREE.SRGBColorSpace;
  const aw = new THREE.Mesh(new THREE.BoxGeometry(1.0, 0.02, 0.3), new THREE.MeshStandardMaterial({ map: at, roughness: 0.8 })); aw.position.set(x, 0.47, z + 0.5); aw.rotation.x = 0.35; aw.castShadow = true; scene.add(aw);
  const umb = new THREE.ConeGeometry(0.2, 0.09, 16), pole = new THREE.CylinderGeometry(0.008, 0.008, 0.28, 6), tab = new THREE.CylinderGeometry(0.08, 0.08, 0.015, 16);
  [[-0.35, 0.95], [0.1, 1.05], [0.5, 0.85]].forEach(([dx, dz], i) => {
    const u = new THREE.Mesh(umb, new THREE.MeshStandardMaterial({ color: i % 2 ? "#f6f0e2" : "#e8a43a", roughness: 0.7 })); u.position.set(x + dx, 0.32, z + dz); u.castShadow = true; scene.add(u);
    const p = new THREE.Mesh(pole, DARK); p.position.set(x + dx, 0.15, z + dz); scene.add(p);
    const tb = new THREE.Mesh(tab, CLAY); tb.position.set(x + dx, 0.12, z + dz); tb.castShadow = true; scene.add(tb);
  });
})();
CUR = null;
// the park: a pond, lamps, benches
const pond = new THREE.Mesh(new THREE.CircleGeometry(0.72, 64), new THREE.MeshPhysicalMaterial({ color: "#0e2a44", roughness: 0.04, metalness: 0.2, clearcoat: 1, envMapIntensity: 2 }));
pond.rotation.x = -Math.PI / 2; pond.position.set(-0.3, 0.014, 0.1); scene.add(pond);
const lampG = new THREE.CylinderGeometry(0.012, 0.016, 0.42, 8), bulbG = new THREE.SphereGeometry(0.035, 12, 8), bulbM = new THREE.MeshBasicMaterial({ color: new THREE.Color(3, 2.3, 1.3) });
for (let i = 0; i < 6; i++) { const a = i / 6 * Math.PI * 2 + 0.3, x = -0.3 + Math.cos(a) * 1.05, z = 0.1 + Math.sin(a) * 1.05; const l = new THREE.Mesh(lampG, DARK); l.position.set(x, 0.21, z); scene.add(l); const b = new THREE.Mesh(bulbG, bulbM); b.position.set(x, 0.44, z); scene.add(b); }
const benchG = new RoundedBoxGeometry(0.28, 0.05, 0.09, 2, 0.015);
for (let i = 0; i < 4; i++) { const a = i / 4 * Math.PI * 2 + 0.8, m = new THREE.Mesh(benchG, ROOF); m.position.set(-0.3 + Math.cos(a) * 1.3, 0.07, 0.1 + Math.sin(a) * 1.3); m.rotation.y = -a + Math.PI / 2; m.castShadow = true; scene.add(m); }

// trees: a wood of soft low-poly crowns around the edge, never on a building
(function () {
  const crownG = new THREE.IcosahedronGeometry(0.22, 1), trunkG = new THREE.CylinderGeometry(0.025, 0.035, 0.22, 6);
  const crowns = new THREE.InstancedMesh(crownG, new THREE.MeshStandardMaterial({ color: "#ffffff", roughness: 0.85, flatShading: true }), 90);
  const trunks = new THREE.InstancedMesh(trunkG, new THREE.MeshStandardMaterial({ color: "#7a5b45", roughness: 0.9 }), 90);
  crowns.castShadow = trunks.castShadow = true; crowns.receiveShadow = true;
  const keep = Object.values(PLACES).map(([x, z]) => [x, z]).concat([[PLACES.gym[0] + 0.55, PLACES.gym[1] - 1.25], [PLACES.office[0] + 0.85, PLACES.office[1] - 0.55], [PLACES.college[0] + 1.35, PLACES.college[1] - 0.25]]);
  const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), s = new THREE.Vector3(), p = new THREE.Vector3(), col = new THREE.Color();
  let n = 0;
  for (let tries = 0; tries < 2000 && n < 90; tries++) {
    const a = R() * Math.PI * 2, rr = Math.sqrt(R()) * (outline(a) - 0.45), x = Math.cos(a) * rr, z = Math.sin(a) * rr;
    if (keep.some(([kx, kz]) => Math.hypot(x - kx, z - kz) < 1.05)) continue;
    let nearRoad = false; for (let k = 0; k < 60; k++) { const q2 = roadCurve.getPoint(k / 60); if (Math.hypot(q2.x - x, q2.z - z) < 0.3) { nearRoad = true; break; } }
    if (nearRoad) continue;
    const sc = 0.7 + R() * 0.75;
    p.set(x, 0.11 * sc, z); s.set(sc, sc, sc); m4.compose(p, q, s); trunks.setMatrixAt(n, m4);
    p.set(x, 0.3 * sc, z); s.set(sc, sc * (1.1 + R() * 0.4), sc); q.setFromEuler(new THREE.Euler(0, R() * 6, 0)); m4.compose(p, q, s); crowns.setMatrixAt(n, m4);
    col.setHSL(0.22 + R() * 0.08, 0.28 + R() * 0.15, 0.36 + R() * 0.14); crowns.setColorAt(n, col);
    n++;
  }
  crowns.count = trunks.count = n; scene.add(crowns, trunks);
})();

// ---------- life: cars on the ring road, people on the paths ----------
const carG = new RoundedBoxGeometry(0.17, 0.08, 0.09, 2, 0.025);
const cars = Array.from({ length: 7 }, (_, i) => { const m = new THREE.Mesh(carG, new THREE.MeshStandardMaterial({ color: ["#e8a43a", "#f2eee6", "#5f88b4", "#c4553f", "#f2eee6", "#3d4f66", "#8fb38a"][i], roughness: 0.4, metalness: 0.2 })); m.castShadow = true; scene.add(m); m.userData.u = i / 7; m.userData.v = 0.018 + R() * 0.012; return m; });
const people = new THREE.InstancedMesh(new THREE.CapsuleGeometry(0.022, 0.06, 2, 6), new THREE.MeshStandardMaterial({ color: "#ffffff", roughness: 0.7 }), 30);
const folk = Array.from({ length: 30 }, () => ({ u: R(), v: (R() < 0.5 ? -1 : 1) * (0.006 + R() * 0.008), off: (R() - 0.5) * 0.22 }));
folk.forEach((f, i) => people.setColorAt(i, new THREE.Color().setHSL(R(), 0.35, 0.55)));
people.castShadow = true; scene.add(people);

// ---------- Saekhi: a small light that moves between the places, leaving a trail ----------
const orb = new THREE.Group();
orb.add(new THREE.Mesh(new THREE.SphereGeometry(0.1, 32, 16), new THREE.MeshBasicMaterial({ color: new THREE.Color(2.4, 1.9, 1.0) })));
const halo = new THREE.Mesh(new THREE.SphereGeometry(0.26, 32, 16), new THREE.MeshBasicMaterial({ color: new THREE.Color(1.2, 0.85, 0.35), transparent: true, opacity: 0.25, blending: THREE.AdditiveBlending, depthWrite: false }));
orb.add(halo);
const orbLight = new THREE.PointLight("#ffd28a", 2.2, 3, 2); orb.add(orbLight); scene.add(orb);
const TRAIL = 70, trailPos = new Float32Array(TRAIL * 3), trailCol = new Float32Array(TRAIL * 3);
const trailG = new THREE.BufferGeometry(); trailG.setAttribute("position", new THREE.BufferAttribute(trailPos, 3)); trailG.setAttribute("color", new THREE.BufferAttribute(trailCol, 3));
const trail = new THREE.Line(trailG, new THREE.LineBasicMaterial({ vertexColors: true, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false })); trail.frustumCulled = false; scene.add(trail);
for (let i = 0; i < TRAIL; i++) { const k = 1 - i / TRAIL; trailCol.set([2.6 * k * k, 1.9 * k * k, 0.9 * k * k], i * 3); }

// ---------- debris and snow in the dark around it ----------
const debris = [];
(function () {
  const rockM = new THREE.MeshStandardMaterial({ color: "#252e3c", roughness: 0.85, flatShading: true });
  for (let i = 0; i < 46; i++) {
    const ice2 = R() < 0.25, m = new THREE.Mesh(new THREE.IcosahedronGeometry(0.08 + R() * 0.32, 0), ice2 ? ice : rockM);
    m.scale.set(1, 0.6 + R() * 0.8, 1);
    const a = R() * Math.PI * 2, r = 6 + R() * 4.5; m.userData = { a, r, y: -4 + R() * 6, sp: 0.02 + R() * 0.05, rs: (R() - 0.5) * 0.6 };
    m.castShadow = !ice2; scene.add(m); debris.push(m);
  }
})();
const snow = makeMotes(stage.small ? 350 : 700, [34, 20, 34], "#a9d8ff", 46); scene.add(snow);

// ---------- the people: someone at every building, with too much on their plate ----------
const ENTRY = { college: [1.0, -0.78], office: [2.25, 2.2], gym: [-1.85, -0.72], cafe: [0.98, 3.5], home: [-2.1, 2.8], park: [0.78, 1.02] };
const SKIN = ["#e8b896", "#c68a62", "#8d5a3b", "#f1c9a5", "#b5774f", "#d9a27a"];
function person(c, i) {
  const g = new THREE.Group(), cloth = new THREE.MeshStandardMaterial({ color: c.shirt, roughness: 0.7 }), dark = new THREE.MeshStandardMaterial({ color: "#26303d", roughness: 0.7 }), sk = new THREE.MeshStandardMaterial({ color: SKIN[i % 6], roughness: 0.6 });
  const legG = new THREE.CapsuleGeometry(0.028, 0.12, 3, 8);
  [-0.035, 0.035].forEach((x) => { const l = new THREE.Mesh(legG, dark); l.position.set(x, 0.09, 0); g.add(l); });
  const body = new THREE.Mesh(new THREE.CapsuleGeometry(0.06, 0.12, 4, 12), cloth); body.position.y = 0.26; g.add(body);
  const head = new THREE.Mesh(new THREE.SphereGeometry(0.055, 20, 14), sk); head.position.y = 0.42; g.add(head);
  const hair = new THREE.Mesh(new THREE.SphereGeometry(0.059, 20, 10, 0, Math.PI * 2, 0, Math.PI * 0.55), dark); hair.position.y = 0.426; g.add(hair);
  const armG = new THREE.CapsuleGeometry(0.02, 0.11, 3, 8);
  const arms = [-1, 1].map((s) => { const a = new THREE.Mesh(armG, cloth); a.position.set(s * 0.08, 0.27, 0); a.rotation.z = s * 0.15; g.add(a); return a; });
  if (c.bag === "pack") { const b = new THREE.Mesh(new RoundedBoxGeometry(0.09, 0.11, 0.05, 2, 0.015), new THREE.MeshStandardMaterial({ color: "#34587f", roughness: 0.7 })); b.position.set(0, 0.27, -0.065); g.add(b); }
  if (c.bag === "brief") { const b = new THREE.Mesh(new RoundedBoxGeometry(0.1, 0.07, 0.025, 2, 0.01), new THREE.MeshStandardMaterial({ color: "#5b3a24", roughness: 0.6 })); b.position.set(0.11, 0.13, 0); g.add(b); }
  g.traverse((m) => { if (m.isMesh) m.castShadow = true; });
  g.scale.setScalar(1.75);
  return { g, arms, head };
}
// above each head, their day in pieces, whirling; after Saekhi's visit, a neat stack and a green ring
function swirl() {
  const g = new THREE.Group(), cards = [];
  for (let i = 0; i < 6; i++) { const m = new THREE.Mesh(new RoundedBoxGeometry(0.085, 0.056, 0.01, 2, 0.008), new THREE.MeshStandardMaterial({ color: "#ffffff", emissive: "#ff7448", emissiveIntensity: 1.3, roughness: 0.5 })); g.add(m); cards.push(m); }
  const ring = new THREE.Mesh(new THREE.TorusGeometry(0.17, 0.007, 8, 48), new THREE.MeshBasicMaterial({ color: new THREE.Color(0.5, 2.2, 1.3), transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false }));
  ring.rotation.x = Math.PI / 2; g.add(ring);
  return { g, cards, ring };
}
const HOT = new THREE.Color("#ff7448"), CALMC = new THREE.Color("#2fb27a"), cTmp = new THREE.Color();
const folks = {};
Object.keys(CAST).forEach((k, i) => {
  const [x, z] = ENTRY[k], pp = person(CAST[k], i), sw = swirl();
  pp.g.position.set(x, 0, z); pp.g.lookAt(x * 2.2, 0, z * 2.2 + 0.4);
  sw.g.position.set(x, 1.08, z); scene.add(pp.g, sw.g);
  pp.g.traverse((m) => { if (m.isMesh) { m.userData.place = k; PICK.push(m); } });
  folks[k] = { p: pp, s: sw, calm: 0 };
});
function updateFolk(f, t) {
  const c = f.calm, ch = 1 - c;
  f.s.cards.forEach((m, j) => {
    const a = j / 6 * Math.PI * 2 + t * (0.6 + 2.2 * ch) * (j % 2 ? 1 : -1);
    const r = 0.18 * ch;
    m.position.set(Math.cos(a) * r, Math.sin(t * 3 + j) * 0.05 * ch + c * (j * 0.013 - 0.035), Math.sin(a) * r);
    m.rotation.set(lerp(t * 2 + j, -Math.PI / 2, c), ch * (t * 1.5 + j * 2), ch * j);
    cTmp.copy(HOT).lerp(CALMC, sm(j / 8, j / 8 + 0.35, c)); m.material.emissive.copy(cTmp); m.material.emissiveIntensity = 1.3 - 0.5 * c;
  });
  f.s.ring.material.opacity = sm(0.85, 1, c) * (0.55 + 0.45 * Math.sin(t * 2.2));
  f.s.ring.scale.setScalar(1 + 0.08 * Math.sin(t * 2.2));
  f.p.head.rotation.y = Math.sin(t * 6) * 0.3 * ch;
  f.p.arms.forEach((a, j) => { a.rotation.z = (j ? 1 : -1) * (0.15 + ch * (0.55 + 0.35 * Math.sin(t * 5 + j * 2))); });
}

// ---------- labels: what is wrong, and what Saekhi did ----------
function label(text, sub, color) {
  const c = document.createElement("canvas"); c.width = 720; c.height = 170; const x = c.getContext("2d");
  x.font = "600 50px Geist, sans-serif"; const w = Math.min(708, Math.max(x.measureText(text).width, (sub ? (x.font = "500 34px 'Geist Mono', monospace", x.measureText(sub).width) : 0)) + 170);
  x.fillStyle = "rgba(6,14,28,.82)"; x.beginPath(); x.roundRect(6, 6, w, 158, 79); x.fill();
  x.strokeStyle = "rgba(170,215,255,.35)"; x.lineWidth = 3; x.stroke();
  x.fillStyle = color || "#9ad7ff"; x.beginPath(); x.arc(84, 85, 22, 0, 7); x.fill();
  x.fillStyle = "#eef3fa"; x.font = "600 50px Geist, sans-serif"; x.fillText(text, 130, sub ? 76 : 102);
  if (sub) { x.fillStyle = "#9fb0c4"; x.font = "500 34px 'Geist Mono', monospace"; x.fillText(sub, 130, 128); }
  const tx = new THREE.CanvasTexture(c); tx.colorSpace = THREE.SRGBColorSpace;
  const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: tx, transparent: true, depthTest: false, toneMapped: false }));
  s.center.set(0.12, 0); s.scale.set(1.35, 0.32, 1); s.renderOrder = 10; s.visible = false; scene.add(s); return s;
}
const hoverL = {};
Object.keys(CAST).forEach((k) => {
  const c = CAST[k], [x, z] = ENTRY[k];
  hoverL[k] = [label(c.name + " · " + c.role, c.trouble, "#ff7448"), label(c.name + " · " + c.role, c.calm, "#2fb27a")];
  hoverL[k].forEach((s) => s.position.set(x, 1.4, z));
});

// ---------- the story's effects ----------
const routeM = new THREE.MeshBasicMaterial({ color: new THREE.Color(0.8, 1.9, 3.0), transparent: true, opacity: 0.95 });
function routeTube(pts) { const c = new THREE.CatmullRomCurve3(pts.map(([x, z]) => new THREE.Vector3(x, 0.06, z)), false, "centripetal"); const g = new THREE.TubeGeometry(c, 160, 0.03, 8, false); const m = new THREE.Mesh(g, routeM.clone()); m.userData.n = g.index.count; g.setDrawRange(0, 0); scene.add(m); return m; }
const route = routeTube([PLACES.home, [-0.3, 1.2], PLACES.college, [2.6, -0.4], PLACES.office, [1.6, 2.4], PLACES.cafe, [-1.4, 0.4], PLACES.gym]);
const reroute = routeTube([PLACES.office, [0.6, -0.4], [-1.6, -0.6], PLACES.gym]); reroute.material.color.setRGB(3.0, 1.2, 0.5);
const rings = [0, 1, 2].map(() => { const m = new THREE.Mesh(new THREE.RingGeometry(0.9, 0.95, 96), new THREE.MeshBasicMaterial({ color: new THREE.Color(2.6, 1.8, 0.8), transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending })); m.rotation.x = -Math.PI / 2; m.visible = false; scene.add(m); return m; });
const steps = Array.from({ length: 6 }, (_, i) => { const m = new THREE.Mesh(new RoundedBoxGeometry(0.34, 0.08, 0.34, 2, 0.02), new THREE.MeshBasicMaterial({ color: i === 5 ? new THREE.Color(3, 2.2, 0.9) : new THREE.Color(0.7, 1.5, 2.4) })); m.position.set(PLACES.college[0] - 1.7 + i * 0.36, 0.2 + i * 0.26, PLACES.college[1] + 1.0 - i * 0.08); m.visible = false; scene.add(m); return m; });
const dome = new THREE.Mesh(new THREE.SphereGeometry(1.35, 64, 32, 0, Math.PI * 2, 0, Math.PI / 2), new THREE.MeshPhysicalMaterial({ color: "#bfe6ff", transmission: 1, thickness: 0.05, roughness: 0.02, ior: 1.2, iridescence: 0.6, iridescenceIOR: 1.3, transparent: true, opacity: 1, depthWrite: false, emissive: "#3a8fd0", emissiveIntensity: 0.15, side: THREE.DoubleSide }));
dome.scale.setScalar(0.001); scene.add(dome);
const bits = Array.from({ length: 14 }, (_, i) => { const m = new THREE.Mesh(new RoundedBoxGeometry(0.24, 0.15, 0.012, 2, 0.02), new THREE.MeshStandardMaterial({ color: "#ffffff", emissive: ["#2fb27a", "#3d9df2", "#1fbfa2", "#f2ae2e"][i % 4], emissiveIntensity: 0.9, roughness: 0.4 })); m.userData = { a: R() * Math.PI * 2, r: 5 + R() * 4, y: 1 + R() * 3, ph: R() }; m.visible = false; scene.add(m); return m; });

// the person the story follows stands in a soft pool of light
const marker = new THREE.Mesh(new THREE.RingGeometry(0.18, 0.34, 64), new THREE.MeshBasicMaterial({ color: new THREE.Color(2.4, 1.7, 0.7), transparent: true, opacity: 0.6, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide }));
marker.rotation.x = -Math.PI / 2; marker.visible = false; scene.add(marker);
const markerLight = new THREE.PointLight("#ffd28a", 1.6, 1.6, 2); marker.add(markerLight); markerLight.position.set(0, 0, 0.6);
// ---------- the phone, in front ----------
const phone = makePhone("./desk/screens/");
camera.add(phone.group);

// ---------- the camera: shots worked out from where the story's person is ----------
const V = (x, y, z) => new THREE.Vector3(x, y, z);
function around(place, turn, dist, height, look) {
  const [x, z] = ENTRY[place] || PLACES[place]; let ox = x, oz = z; const l = Math.hypot(ox, oz) || 1; ox /= l; oz /= l;
  if (l < 1.3) { ox = 0.45; oz = 0.9; }
  const c = Math.cos(turn), s = Math.sin(turn), dx = ox * c - oz * s, dz = ox * s + oz * c;
  return { p: V(x + dx * dist, height, z + dz * dist), t: V(x, look == null ? 0.55 : look, z) };
}
const WIDE = { p: V(2, 7.5, 17), t: V(0, -1.0, 0) }, PLANW = { p: V(10.5, 8.2, 9.5), t: V(0.3, -0.2, 0.2) }, GROW = { p: V(-2.6, 9.6, -10.6), t: V(0.8, 0.4, -1.4) }, CLOSEW = { p: V(-3, 11, 19), t: V(0, -1.6, 0) };
const shotsFor = (pl) => [WIDE, around(pl, 0.25, 7.6, 4.4), PLANW, around(pl, 1.0, 8.4, 5.0), around(pl, -0.55, 5.6, 2.6, 0.7), GROW, around(pl, -1.3, 9.0, 5.6), CLOSEW];
let SHOTS = shotsFor("college");
let F = "college", ORDER = ["office", "gym", "cafe", "home", "park"], BEATS = [], beatL = [];

pickStory().then(({ who, why, story }) => {
  F = story.place; ORDER = Object.keys(CAST).filter((k) => k !== F);
  // the building's person is the story's person
  CAST[F] = Object.assign({}, CAST[F], { name: story.who, role: story.role, trouble: story.beats[0].tag, calm: story.beats[5].done });
  hoverL[F].forEach((sp) => { scene.remove(sp); });
  hoverL[F] = [label(CAST[F].name + " · " + CAST[F].role, CAST[F].trouble, "#ff7448"), label(CAST[F].name + " · " + CAST[F].role, CAST[F].calm, "#2fb27a")];
  hoverL[F].forEach((sp) => sp.position.set(ENTRY[F][0], 1.4, ENTRY[F][1]));
  BEATS = story.beats;
  SHOTS = shotsFor(F);
  const [fx, fz] = ENTRY[F];
  marker.position.set(fx, 0.03, fz); marker.visible = true;
  rings.forEach((m) => m.position.set(fx, 0.05, fz));
  dome.position.set(PLACES[F] ? PLACES[F][0] : fx, 0, PLACES[F] ? PLACES[F][1] : fz);
  beatL = BEATS.map((b) => { const a = label(b.tag, CAST[F].name, "#ff7448"), d = label(b.done, "Saekhi", "#2fb27a"); a.position.set(fx, 1.4, fz); d.position.set(fx, 1.4, fz); return [a, d]; });
  fillPage(who, why, story);
});

// the words on the page follow the same person
const REASON = { campus: "you seem to be on a campus network", office: "you seem to be on an office network", city: "you're in a city full of offices", chosen: "you chose it", default: "nothing told us more, so it's anyone's day" };
function esc(t) { return String(t).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c])); }
function fillPage(who, why, story) {
  const c = CAST[story.place], others = Object.values(CAST).map((x) => x.name);
  const cast = document.getElementById("cast");
  if (cast) cast.innerHTML = "On the island today: " + esc(others.join(", ")) + ", each with too much on their plate. Follow <b>" + esc(c.name) + "</b>: " + esc(story.intro);
  const whyEl = document.getElementById("why");
  if (whyEl) {
    whyEl.innerHTML = "Showing " + esc(GROUP_NAME[who]) + " because " + esc(REASON[why] || REASON.default) + ". Nothing about you is kept. Show: ";
    [["student", "a student"], ["work", "someone at work"], ["everyone", "anyone"]].forEach(([k, n]) => { const b = document.createElement("button"); b.type = "button"; b.textContent = n; b.className = k === who ? "on" : ""; b.onclick = () => { choose(k); location.reload(); }; whyEl.appendChild(b); });
  }
  document.querySelectorAll("[data-story]").forEach((el) => {
    const b = story.beats[+el.getAttribute("data-story") - 1]; if (!b) return;
    el.innerHTML = '<p class="who"><i>' + esc(c.name[0]) + "</i>" + esc(c.name) + " · " + esc(c.role) + '</p><p class="prob">' + esc(b.problem) + '</p><p class="help">' + esc(b.help) + "</p>";
  });
}

// ---------- hovering a building shows who is inside ----------
const ray = new THREE.Raycaster(), ndc = new THREE.Vector2(9, 9);
let hoverPlace = null, moved = false;
addEventListener("pointermove", (e) => { ndc.set(e.clientX / innerWidth * 2 - 1, -(e.clientY / innerHeight) * 2 + 1); moved = true; }, { passive: true });

let story = 0, beatAt = [], lastBeat = -1, intro = matchMedia("(prefers-reduced-motion: reduce)").matches ? 1 : 0;
const pointer = { x: 0, y: 0, tx: 0, ty: 0 };
addEventListener("pointermove", (e) => { pointer.tx = e.clientX / innerWidth * 2 - 1; pointer.ty = e.clientY / innerHeight * 2 - 1; }, { passive: true });
const cp = new THREE.Vector3(), ct = new THREE.Vector3(), orbTarget = V(0, 1.5, 0), tmp = new THREE.Vector3(), FAR_P = V(0, 26, 46), FAR_T = V(0, -3, 0);
const head = (k) => { const [x, z] = ENTRY[k]; return V(x, 1.35, z); };

stage.onFrame((t, dt) => {
  skyU.uTime.value = t; snow.userData.u.uTime.value = t;
  pointer.x += (pointer.tx - pointer.x) * 0.05; pointer.y += (pointer.ty - pointer.y) * 0.05;
  const i = Math.min(SHOTS.length - 2, Math.floor(story)), f = story - i, k = f * f * (3 - 2 * f);
  cp.lerpVectors(SHOTS[i].p, SHOTS[i + 1].p, k); ct.lerpVectors(SHOTS[i].t, SHOTS[i + 1].t, k);
  cp.y += Math.sin(Math.PI * k) * 2.0;
  cp.x += Math.sin(t * 0.13) * 0.35 + pointer.x * 0.5; cp.y += Math.cos(t * 0.11) * 0.2 - pointer.y * 0.3;
  // the way in: from far above, down to the island, once
  if (intro < 1) { intro = Math.min(1, intro + dt / 3.4); const e = 1 - Math.pow(1 - intro, 3); cp.lerpVectors(FAR_P, cp.clone(), e); ct.lerpVectors(FAR_T, ct.clone(), e); }
  camera.position.copy(cp); camera.lookAt(ct);
  const [W, H] = stage.size(), wide = W / H > 1;
  if (wide) camera.setViewOffset(W, H, -W * 0.16, 0, W, H); else camera.setViewOffset(W, H, 0, H * 0.14, W, H);
  // the phone
  const b = Math.round(story), show = sm(0.15, 0.85, story);
  phone.group.position.set(0.07, (wide ? -0.004 : 0.1) + Math.sin(t * 0.9) * 0.003 - (1 - show) * 0.25, wide ? -0.4 : -0.7);
  phone.group.rotation.set(0.04 + pointer.y * 0.06, -0.32 + pointer.x * 0.1 + (1 - show) * 0.8, 0.02);
  if (b !== lastBeat) { lastBeat = b; beatAt[b] = t; }
  const since = t - (beatAt[b] || t), beat = BEATS[b - 1];
  phone.setScreen(beat ? beat.screen : "today");
  phone.setBanner(b === 4 && beat ? sm(0, 0.6, since - 0.3) : 0, ["Saekhi · now", beat ? beat.tag : ""]);
  phone.update(dt);
  // who is calm: the story's person a little more each chapter, the others one by one between chapters
  folks[F].calm = sm(0.6, 6.0, story);
  ORDER.forEach((kk, j) => { folks[kk].calm = sm(j + 1.35, j + 1.75, story); });
  Object.values(folks).forEach((fo) => updateFolk(fo, t));
  // Saekhi's light: with the story's person, darting to each other building as it is helped
  const fr = story - Math.floor(story), between = Math.floor(story) - 1;
  const goOther = story > 1 && story < 6 && fr > 0.3 && fr < 0.8 && ORDER[between];
  orbTarget.copy(story < 0.5 || story > 6.5 ? V(0, 1.9 + Math.sin(t * 0.5) * 0.2, 0) : head(goOther ? ORDER[between] : F)).add(V(0, 0.35, 0));
  tmp.set(Math.cos(t * 1.3) * 0.3, Math.sin(t * 2.1) * 0.1, Math.sin(t * 1.3) * 0.3);
  orb.position.lerp(tmp.add(orbTarget), 1 - Math.pow(0.08, dt));
  halo.scale.setScalar(1 + Math.sin(t * 3) * 0.12);
  marker.scale.setScalar(1 + Math.sin(t * 2) * 0.08); marker.material.opacity = 0.35 + 0.25 * Math.sin(t * 2) + 0.2 * sm(0.5, 1.2, story) * (1 - sm(6.4, 7, story));
  for (let n = TRAIL - 1; n > 0; n--) { trailPos[n * 3] = trailPos[(n - 1) * 3]; trailPos[n * 3 + 1] = trailPos[(n - 1) * 3 + 1]; trailPos[n * 3 + 2] = trailPos[(n - 1) * 3 + 2]; }
  trailPos[0] = orb.position.x; trailPos[1] = orb.position.y; trailPos[2] = orb.position.z; trailG.attributes.position.needsUpdate = true;
  // life on the island
  cars.forEach((c) => { c.userData.u = (c.userData.u + c.userData.v * dt) % 1; const p = roadCurve.getPointAt(c.userData.u), q = roadCurve.getTangentAt(c.userData.u); c.position.set(p.x, 0.06, p.z); c.rotation.y = Math.atan2(-q.z, q.x); });
  const m4 = new THREE.Matrix4(); folk.forEach((fo, n) => { fo.u = (fo.u + fo.v * dt + 1) % 1; const p = roadCurve.getPointAt(fo.u), q = roadCurve.getTangentAt(fo.u); m4.makeTranslation(p.x - q.z * fo.off, 0.06 + Math.abs(Math.sin(t * 8 + n)) * 0.012, p.z + q.x * fo.off); people.setMatrixAt(n, m4); }); people.instanceMatrix.needsUpdate = true;
  debris.forEach((d) => { const u = d.userData; u.a += u.sp * dt; d.position.set(Math.cos(u.a) * u.r, u.y + Math.sin(t * 0.4 + u.r) * 0.25, Math.sin(u.a) * u.r); d.rotation.x += u.rs * dt; d.rotation.y += u.rs * 0.7 * dt; });
  officeBlink.visible = Math.sin(t * 3) > 0.2;
  if (window.__hand) window.__hand.rotation.z = -t * 0.4;
  // the chapter's labels over the story's person: the trouble, then what Saekhi did
  const near = (n) => 1 - sm(0.35, 0.65, Math.abs(story - n));
  beatL.forEach(([a, d], j) => {
    const n = j + 1, on = near(n), k1 = sm(0.2, 0.6, since) * (1 - sm(1.6, 2.0, since)) * on, k2 = sm(1.8, 2.2, since) * on;
    const vis = b === n; a.visible = vis && k1 > 0.02; d.visible = vis && k2 > 0.02; a.material.opacity = k1; d.material.opacity = k2;
  });
  // hover: who is in this building
  if (moved && story < 7.3) { moved = false; ray.setFromCamera(ndc, camera); const hit = ray.intersectObjects(PICK, false)[0]; hoverPlace = hit ? hit.object.userData.place : null; document.body.classList.toggle("hovering", !!hoverPlace); }
  Object.keys(hoverL).forEach((kk) => { const on = hoverPlace === kk && !(beatL.length && kk === F && b >= 1 && b <= 6); const calm = folks[kk].calm > 0.5; hoverL[kk][0].visible = on && !calm; hoverL[kk][1].visible = on && calm; hoverL[kk].forEach((s) => (s.material.opacity = 1)); });
  // the effects
  bits.forEach((m) => { const u = m.userData, k2 = near(1); m.visible = k2 > 0.02; if (!m.visible) return; const ph = ((t * 0.22 + u.ph) % 1); const r = u.r * (1 - ph); m.position.set(orb.position.x + Math.cos(u.a + ph * 3) * r, orb.position.y + u.y * (1 - ph), orb.position.z + Math.sin(u.a + ph * 3) * r); m.scale.setScalar(Math.max(0.01, (1 - ph * ph) * k2)); m.lookAt(camera.position); });
  const kr = clamp(since / 2.2, 0, 1) * near(2) + (story > 2.5 && story < 3.5 ? 1 : 0);
  route.geometry.setDrawRange(0, Math.floor(route.userData.n * clamp(kr, 0, 1) / 6) * 6); route.visible = kr > 0.01;
  const kk2 = near(3) * clamp((since - 0.4) / 1.6, 0, 1);
  reroute.geometry.setDrawRange(0, Math.floor(reroute.userData.n * kk2 / 6) * 6); reroute.visible = kk2 > 0.01;
  rings.forEach((m, j) => { const ph = ((t * 0.7 + j / 3) % 1), on = near(4); m.visible = on > 0.02; m.scale.setScalar(0.3 + ph * 2.2); m.material.opacity = (1 - ph) * on; });
  steps.forEach((m, j) => { const k2 = near(5) * sm(0, 0.35, since - 0.3 - j * 0.22); m.visible = k2 > 0.02; m.scale.set(1, Math.max(0.01, k2), 1); });
  const kd = near(6) * sm(0, 1.1, since - 0.2); dome.scale.setScalar(Math.max(0.001, kd)); dome.visible = kd > 0.01;
  stage.fin.uniforms.uCA.value = 0.0012 + Math.abs(story - Math.round(story)) * 0.006 + (1 - intro) * 0.01;
});

startScroll((s) => { story = s; document.getElementById("hint").style.opacity = s > 0.15 ? "0" : "1"; });
cursor();
document.getElementById("wl").addEventListener("submit", (e) => { e.preventDefault(); const n = document.getElementById("wlnote"); n.textContent = "Thanks. This is a look for the site, so nothing was sent."; });
// compile every shader before the first frame, so nothing stutters later (how igloo.inc does it)
try { stage.renderer.compile(scene, camera); } catch (e) {}
setTimeout(() => { document.getElementById("loading").classList.add("done"); }, 900);
scramble(document.querySelector("#loading [data-scramble]"));
