// The floating island (1 Dec 2026, the owner: "make it more like igloo
// website ... add more n more details ... show me both examples the floating
// one and this desk one"). A small world of your day hangs in the night:
// home, college, the office, the gym, a cafe, a pond, on a slab of rock with
// ice growing under it. Saekhi is the light that moves between the places.
// As you scroll the camera visits each one while the phone in front shows the
// app doing that part of the day.
import * as THREE from "three";
import { RoundedBoxGeometry } from "three/examples/jsm/geometries/RoundedBoxGeometry.js";
import { createStage, makeMotes, startScroll, clamp, sm, lerp, rng } from "./common.js";
import { GROUP_NAME, pickStory, choose } from "./stories.js";

const stage = createStage(document.getElementById("gl"), { fov: 34, exposure: 0.88, env: 0.3, bloom: 0.7, bloomAt: 1.2 });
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
    "  vec3 c = mix(vec3(0.004, 0.006, 0.011), vec3(0.022, 0.032, 0.05), smoothstep(-0.5, 0.6, y));",
    "  c += vec3(0.03, 0.045, 0.07) * exp(-abs(y + 0.05) * 5.0);",
    "  c += vec3(0.035, 0.025, 0.012) * exp(-abs(y + 0.02) * 14.0) * smoothstep(0.2, 1.0, d.x * 0.5 + 0.5);",
    "  vec3 g = floor(d * 340.0); float s = h(g);",
    "  c += vec3(0.85, 0.92, 1.0) * step(0.9982, s) * (0.6 + 0.4 * sin(uTime * 1.2 + s * 90.0)) * 0.7 * smoothstep(-0.15, 0.35, y);",
    "  gl_FragColor = vec4(c, 1.0); }"
  ].join("\n")
})));

// ---------- lights ----------
scene.add(new THREE.HemisphereLight("#a9bfdc", "#141a22", 0.24));
const moon = new THREE.DirectionalLight("#d6e2f2", 1.3);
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
g2.fillStyle = "#d1cdc5"; g2.fillRect(0, 0, S, S);
// soft variation, like a clay surface
for (let i = 0; i < 1400; i++) { const [x, y] = [R() * S, R() * S]; g2.fillStyle = `rgba(${150 + R() * 60},${140 + R() * 50},${120 + R() * 40},${0.03 + R() * 0.04})`; g2.beginPath(); g2.arc(x, y, 6 + R() * 30, 0, 7); g2.fill(); }
const lawn = (x, z, r, c) => { const [px, py] = P(x, z); const gr = g2.createRadialGradient(px, py, 0, px, py, r / 12 * S); gr.addColorStop(0, c); gr.addColorStop(0.75, c); gr.addColorStop(1, "rgba(184,200,160,0)"); g2.fillStyle = gr; g2.beginPath(); g2.arc(px, py, r / 12 * S, 0, 7); g2.fill(); };
lawn(-0.3, 0.1, 1.9, "#d8d4cc"); lawn(-2.2, -2.7, 1.3, "#d9d5cd");
const ROAD = [PLACES.home, PLACES.cafe, PLACES.office, PLACES.college, PLACES.gym, PLACES.home];
g2.strokeStyle = "#d0cbc2"; g2.lineWidth = 0.3 / 12 * S; g2.lineCap = "round"; g2.lineJoin = "round";
const roadCurve = new THREE.CatmullRomCurve3(ROAD.slice(0, 5).map(([x, z]) => new THREE.Vector3(x, 0.02, z)), true, "centripetal");
g2.beginPath(); roadCurve.getPoints(200).forEach((p, i) => { const [x, y] = P(p.x, p.z); if (i) g2.lineTo(x, y); else g2.moveTo(x, y); }); g2.closePath(); g2.stroke();
g2.strokeStyle = "rgba(0,0,0,.07)"; g2.lineWidth = 2; g2.setLineDash([10, 26]); g2.stroke(); g2.setLineDash([]);
// spokes to the pond
g2.strokeStyle = "#d4cfc6"; g2.lineWidth = 0.14 / 12 * S;
Object.values(PLACES).forEach(([x, z]) => { const [a, b] = P(x, z), [c, d] = P(-0.3, 0.1); g2.beginPath(); g2.moveTo(a, b); g2.quadraticCurveTo((a + c) / 2 + 40, (b + d) / 2 - 30, c, d); g2.stroke(); });
const [px0, py0] = P(-0.3, 0.1); g2.fillStyle = "#d2cdc4"; g2.beginPath(); g2.arc(px0, py0, 0.95 / 12 * S, 0, 7); g2.fill();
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
const CLAY = new THREE.MeshStandardMaterial({ color: "#e2dfd9", roughness: 0.86 });
const CLAY2 = new THREE.MeshStandardMaterial({ color: "#dcd8d0", roughness: 0.88 });
const ROOF = new THREE.MeshStandardMaterial({ color: "#d9d4cb", roughness: 0.86 });
const DARK = new THREE.MeshStandardMaterial({ color: "#1d2229", roughness: 0.6 });
const WIN = new THREE.MeshBasicMaterial({ color: new THREE.Color(2.1, 1.55, 0.95) });
const WIN_DIM = new THREE.MeshStandardMaterial({ color: "#2e353f", roughness: 0.3, metalness: 0.4 });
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
  f.fillStyle = "#151b24"; f.fillRect(0, 0, 256, 512);
  for (let r = 0; r < 24; r++) for (let c = 0; c < 8; c++) { const on = R() < 0.4; f.fillStyle = on ? `rgba(255,${205 + R() * 25},${150 + R() * 40},${0.55 + R() * 0.3})` : "rgba(160,175,195,.1)"; f.fillRect(8 + c * 31, 8 + r * 21, 24, 13); }
  const ft = new THREE.CanvasTexture(fc); ft.colorSpace = THREE.SRGBColorSpace;
  const glass = new THREE.MeshStandardMaterial({ color: "#3a4452", roughness: 0.18, metalness: 0.7, emissive: "#ffffff", emissiveMap: ft, emissiveIntensity: 1.0, map: ft });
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
  const tc = document.createElement("canvas"); tc.width = 512; tc.height = 64; const t = tc.getContext("2d"); t.fillStyle = "#d3cec5"; t.fillRect(0, 0, 512, 64); t.strokeStyle = "rgba(255,255,255,.7)"; t.lineWidth = 2; [16, 32, 48].forEach((y) => { t.beginPath(); t.moveTo(0, y); t.lineTo(512, y); t.stroke(); });
  const tt = new THREE.CanvasTexture(tc); tt.colorSpace = THREE.SRGBColorSpace; tt.wrapS = THREE.RepeatWrapping; tt.repeat.set(8, 1);
  const ring = new THREE.Mesh(new THREE.RingGeometry(0.62, 0.86, 96, 1), new THREE.MeshStandardMaterial({ map: tt, roughness: 0.9 }));
  const uv = ring.geometry.attributes.uv, pp = ring.geometry.attributes.position;
  for (let i = 0; i < uv.count; i++) { const a = Math.atan2(pp.getY(i), pp.getX(i)), r = Math.hypot(pp.getX(i), pp.getY(i)); uv.setXY(i, a / (Math.PI * 2) + 0.5, (r - 0.62) / 0.24); }
  ring.rotation.x = -Math.PI / 2; ring.scale.set(1.45, 1, 1); ring.position.set(x + 0.55, 0.012, z - 1.25); ring.receiveShadow = true; scene.add(ring);
  const field = new THREE.Mesh(new THREE.CircleGeometry(0.62, 64), new THREE.MeshStandardMaterial({ color: "#e4e0d9", roughness: 0.95 }));
  field.rotation.x = -Math.PI / 2; field.scale.set(1.45, 1, 1); field.position.set(x + 0.55, 0.011, z - 1.25); field.receiveShadow = true; scene.add(field);
})();
// cafe: a small house with a striped awning and tables under umbrellas
(function () {
  CUR = "cafe"; const [x, z] = PLACES.cafe;
  box(0.95, 0.55, 0.75, CLAY, x, 0.275, z); box(1.0, 0.06, 0.8, CLAY2, x, 0.57, z);
  windows(x, 0.28, z + 0.376, "z+", 2, 1, 0.36, 0.3, 1);
  const ac = document.createElement("canvas"); ac.width = 256; ac.height = 32; const a = ac.getContext("2d");
  for (let i = 0; i < 16; i++) { a.fillStyle = i % 2 ? "#f4f1ec" : "#d6d1c8"; a.fillRect(i * 16, 0, 16, 32); }
  const at = new THREE.CanvasTexture(ac); at.colorSpace = THREE.SRGBColorSpace;
  const aw = new THREE.Mesh(new THREE.BoxGeometry(1.0, 0.02, 0.3), new THREE.MeshStandardMaterial({ map: at, roughness: 0.8 })); aw.position.set(x, 0.47, z + 0.5); aw.rotation.x = 0.35; aw.castShadow = true; scene.add(aw);
  const umb = new THREE.ConeGeometry(0.2, 0.09, 16), pole = new THREE.CylinderGeometry(0.008, 0.008, 0.28, 6), tab = new THREE.CylinderGeometry(0.08, 0.08, 0.015, 16);
  [[-0.35, 0.95], [0.1, 1.05], [0.5, 0.85]].forEach(([dx, dz], i) => {
    const u = new THREE.Mesh(umb, new THREE.MeshStandardMaterial({ color: "#f4f1ec", roughness: 0.8 })); u.position.set(x + dx, 0.32, z + dz); u.castShadow = true; scene.add(u);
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
  const crownG = new THREE.SphereGeometry(0.19, 24, 16), trunkG = new THREE.CylinderGeometry(0.012, 0.016, 0.24, 6);
  const crowns = new THREE.InstancedMesh(crownG, new THREE.MeshStandardMaterial({ color: "#ffffff", roughness: 0.92 }), 90);
  const trunks = new THREE.InstancedMesh(trunkG, new THREE.MeshStandardMaterial({ color: "#3f444c", roughness: 0.8 }), 90);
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
    p.set(x, 0.32 * sc, z); s.set(sc, sc, sc); q.setFromEuler(new THREE.Euler(0, R() * 6, 0)); m4.compose(p, q, s); crowns.setMatrixAt(n, m4);
    col.setHSL(0.09, 0.08, 0.84 + R() * 0.1); crowns.setColorAt(n, col);
    n++;
  }
  crowns.count = trunks.count = n; scene.add(crowns, trunks);
})();

// ---------- life: cars on the ring road, people on the paths ----------
const carG = new RoundedBoxGeometry(0.17, 0.08, 0.09, 2, 0.025);
const cars = [];
const people = new THREE.InstancedMesh(new THREE.CapsuleGeometry(0.022, 0.06, 2, 6), new THREE.MeshStandardMaterial({ color: "#ffffff", roughness: 0.7 }), 30);
const folk = Array.from({ length: 30 }, () => ({ u: R(), v: (R() < 0.5 ? -1 : 1) * (0.006 + R() * 0.008), off: (R() - 0.5) * 0.22 }));
folk.forEach((f, i) => people.setColorAt(i, new THREE.Color().setHSL(R(), 0.35, 0.55)));
people.count = 0;

// ---------- Saekhi: a small light that moves between the places, leaving a trail ----------
const orb = new THREE.Group();
orb.add(new THREE.Mesh(new THREE.SphereGeometry(0.1, 32, 16), new THREE.MeshBasicMaterial({ color: new THREE.Color(2.2, 2.0, 1.6) })));
const halo = new THREE.Mesh(new THREE.SphereGeometry(0.26, 32, 16), new THREE.MeshBasicMaterial({ color: new THREE.Color(0.9, 0.82, 0.62), transparent: true, opacity: 0.16, blending: THREE.AdditiveBlending, depthWrite: false }));
orb.add(halo);
const orbLight = new THREE.PointLight("#fff1d6", 1.4, 3, 2); orb.add(orbLight); scene.add(orb);
const TRAIL = 70, trailPos = new Float32Array(TRAIL * 3), trailCol = new Float32Array(TRAIL * 3);
const trailG = new THREE.BufferGeometry(); trailG.setAttribute("position", new THREE.BufferAttribute(trailPos, 3)); trailG.setAttribute("color", new THREE.BufferAttribute(trailCol, 3));
const trail = new THREE.Line(trailG, new THREE.LineBasicMaterial({ vertexColors: true, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false })); trail.frustumCulled = false; scene.add(trail);
for (let i = 0; i < TRAIL; i++) { const k = 1 - i / TRAIL; trailCol.set([1.5 * k * k, 1.45 * k * k, 1.3 * k * k], i * 3); }

// ---------- debris and snow in the dark around it ----------
const debris = [];
(function () {
  const rockM = new THREE.MeshStandardMaterial({ color: "#252e3c", roughness: 0.85, flatShading: true });
  for (let i = 0; i < 22; i++) {
    const ice2 = false, m = new THREE.Mesh(new THREE.IcosahedronGeometry(0.06 + R() * 0.22, 0), rockM);
    m.scale.set(1, 0.6 + R() * 0.8, 1);
    const a = R() * Math.PI * 2, r = 7.5 + R() * 4.5; m.userData = { a, r, y: -4 + R() * 6, sp: 0.02 + R() * 0.05, rs: (R() - 0.5) * 0.6 };
    m.castShadow = !ice2; scene.add(m); debris.push(m);
  }
})();
const snow = makeMotes(stage.small ? 220 : 420, [34, 20, 34], "#c9d4e4", 36); snow.userData.u.uK.value = 0.6; scene.add(snow);

// ---------- the people: someone at every building, with too much on their plate ----------
const ENTRY = { college: [1.0, -0.78], office: [2.25, 2.2], gym: [-1.85, -0.72], cafe: [0.98, 3.5], home: [-2.1, 2.8], park: [0.78, 1.02] };
const SKIN = ["#e8b896", "#c68a62", "#8d5a3b", "#f1c9a5", "#b5774f", "#d9a27a"];
function person(c, i) {
  const g = new THREE.Group(), white = new THREE.MeshStandardMaterial({ color: "#f3f0ea", roughness: 0.75 });
  const legG = new THREE.CapsuleGeometry(0.024, 0.13, 3, 8);
  [-0.03, 0.03].forEach((x) => { const l = new THREE.Mesh(legG, white); l.position.set(x, 0.09, 0); g.add(l); });
  const body = new THREE.Mesh(new THREE.CapsuleGeometry(0.052, 0.13, 4, 12), white); body.position.y = 0.26; g.add(body);
  const head = new THREE.Mesh(new THREE.SphereGeometry(0.048, 20, 14), white); head.position.y = 0.41; g.add(head);
  const armG = new THREE.CapsuleGeometry(0.017, 0.12, 3, 8);
  const arms = [-1, 1].map((s2) => { const a = new THREE.Mesh(armG, white); a.position.set(s2 * 0.07, 0.26, 0); a.rotation.z = s2 * 0.1; g.add(a); return a; });
  g.traverse((m) => { if (m.isMesh) m.castShadow = true; });
  g.scale.setScalar(1.5);
  return { g, arms, head };
}
// under each person, how their day is going: an amber pulse while it is too much, a still soft light once Saekhi has helped
function swirl() {
  const g = new THREE.Group();
  const ring = new THREE.Mesh(new THREE.RingGeometry(0.2, 0.235, 64), new THREE.MeshBasicMaterial({ color: new THREE.Color(1, 1, 1), transparent: true, opacity: 0.8, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide }));
  const disc = new THREE.Mesh(new THREE.CircleGeometry(0.2, 48), new THREE.MeshBasicMaterial({ color: new THREE.Color(1, 1, 1), transparent: true, opacity: 0.25, depthWrite: false, blending: THREE.AdditiveBlending }));
  ring.rotation.x = disc.rotation.x = -Math.PI / 2; g.add(ring, disc);
  return { g, ring, disc, cards: [] };
}
const HOT = new THREE.Color(2.2, 0.85, 0.3), CALMC = new THREE.Color(1.1, 1.3, 1.5), cTmp = new THREE.Color();
const folks = {};
const BUILDINGS = ["college", "office", "gym", "cafe", "home", "park"];
BUILDINGS.forEach((k, i) => {
  const [x, z] = ENTRY[k], pp = person(null, i), sw = swirl();
  pp.g.position.set(x, 0, z); pp.g.lookAt(x * 2.2, 0, z * 2.2 + 0.4);
  sw.g.position.set(x, 0.02, z); scene.add(pp.g, sw.g);
  pp.g.traverse((m) => { if (m.isMesh) { m.userData.place = k; PICK.push(m); } });
  folks[k] = { p: pp, s: sw, calm: 0 };
});
function updateFolk(f, t) {
  const c = f.calm, ch = 1 - c, beat = 0.5 + 0.5 * Math.sin(t * (3.2 - 2.2 * c));
  cTmp.copy(HOT).lerp(CALMC, sm(0.2, 0.9, c));
  f.s.ring.material.color.copy(cTmp); f.s.disc.material.color.copy(cTmp);
  f.s.ring.scale.setScalar(1 + ch * beat * 0.5); f.s.ring.material.opacity = 0.35 + 0.45 * (ch ? (1 - beat * 0.6) : 1) * (1 - 0.4 * c);
  f.s.disc.material.opacity = 0.08 + 0.18 * c;
  f.p.head.rotation.y = Math.sin(t * 1.6) * 0.18 * ch;
  f.p.arms.forEach((a, j) => { a.rotation.z = (j ? 1 : -1) * (0.1 + ch * 0.12 * (0.5 + 0.5 * Math.sin(t * 2 + j))); });
}

// ---------- labels: what is wrong, and what Saekhi did ----------
// A tag over a building: a small dark card, so the words read over the white model and the night sky alike.
// The dot (amber for a problem, green once Saekhi has cleared it) is the only colour; the card is as wide as its words.
// Two cuts of each card: two lines (what, and who) on a wide screen, one line on a phone, where the chapter's text below names who.
function card(text, sub, color) {
  const c = document.createElement("canvas"), x = c.getContext("2d"), H = sub ? 150 : 84, F1 = "500 46px Geist, sans-serif", F2 = "400 32px Geist, sans-serif";
  x.font = F1; let w = x.measureText(text).width; x.font = F2; w = Math.max(w, sub ? x.measureText(sub).width : 0);
  c.width = Math.ceil(w + 104); c.height = H;
  const r = 22, W = c.width;
  x.beginPath(); x.moveTo(r, 1); x.arcTo(W - 1, 1, W - 1, H - 1, r); x.arcTo(W - 1, H - 1, 1, H - 1, r); x.arcTo(1, H - 1, 1, 1, r); x.arcTo(1, 1, W - 1, 1, r); x.closePath();
  x.fillStyle = "rgba(11,13,17,.86)"; x.fill(); x.strokeStyle = "rgba(242,241,238,.16)"; x.lineWidth = 2; x.stroke();
  x.fillStyle = color; x.beginPath(); x.arc(40, sub ? 56 : 42, 9, 0, Math.PI * 2); x.fill();
  x.fillStyle = "#f2f1ee"; x.font = F1; x.fillText(text, 66, sub ? 72 : 58);
  if (sub) { x.fillStyle = "#9ba1a9"; x.font = F2; x.fillText(sub, 66, 116); }
  const map = new THREE.CanvasTexture(c); map.colorSpace = THREE.SRGBColorSpace; map.anisotropy = 4;
  return { map, aspect: W / H, h: H / 150, c0: 40 / W }; // c0: where the dot sits, as a share of the width
}
// the dot alone: a problem that is not this chapter's, on a phone, or a card with no room left under the header
function pin(color) {
  const c = document.createElement("canvas"), x = c.getContext("2d"); c.width = c.height = 84;
  x.fillStyle = "rgba(11,13,17,.86)"; x.beginPath(); x.arc(42, 42, 30, 0, Math.PI * 2); x.fill(); x.strokeStyle = "rgba(242,241,238,.16)"; x.lineWidth = 2; x.stroke();
  x.fillStyle = color; x.beginPath(); x.arc(42, 42, 11, 0, Math.PI * 2); x.fill();
  const map = new THREE.CanvasTexture(c); map.colorSpace = THREE.SRGBColorSpace;
  return { map, aspect: 1, h: 84 / 150, c0: 0.5 };
}
function label(text, sub, color) {
  const cuts = [card(text, sub, color), card(text, null, color), pin(color)];
  const sp = new THREE.Sprite(new THREE.SpriteMaterial({ map: cuts[0].map, transparent: true, depthTest: false, toneMapped: false, sizeAttenuation: false }));
  sp.center.set(cuts[0].c0, 0); sp.userData.cuts = cuts; sp.userData.cut = cuts[0]; sp.renderOrder = 10; sp.visible = false; scene.add(sp);
  // the leader line from the roof up to the card, in the dot's colour (its ends are set every frame)
  const lg = new THREE.BufferGeometry().setAttribute("position", new THREE.BufferAttribute(new Float32Array(6), 3));
  const ln = new THREE.Line(lg, new THREE.LineBasicMaterial({ color, transparent: true, depthTest: false, toneMapped: false }));
  ln.renderOrder = 10; ln.visible = false; ln.frustumCulled = false; scene.add(ln);
  sp.userData.line = ln;
  return sp;
}
// ---------- the problems: popping up over every building ----------
// where a problem's label stands over each building (the top of its roof)
const ROOF_AT = { college: 1.45, office: 2.7, gym: 0.95, cafe: 1.05, home: 1.35, park: 0.95 };
const ANCHOR = { college: [1.3, -2.0], office: [3.0, 1.3], gym: [-2.7, -1.4], cafe: [0.4, 2.8], home: [-2.6, 1.9], park: [-0.3, 0.1] };
let SET = [], tags = [];
function makeTags(set) {
  tags = set.map((p, n) => {
    const [x, z] = ANCHOR[p.b], y = ROOF_AT[p.b];
    const a = label(p.was, p.who, "#ff9152"), d = label(p.now, "Cleared by Saekhi", "#5fd39a");
    a.position.set(x, y, z); d.position.set(x, y, z);
    return { p, a, d, n, lift: 0 };
  });
}

// ---------- the effects ----------
const routeM = new THREE.MeshBasicMaterial({ color: new THREE.Color(1.5, 1.55, 1.65), transparent: true, opacity: 0.9 });
function routeTube(pts) { const c = new THREE.CatmullRomCurve3(pts.map(([x, z]) => new THREE.Vector3(x, 0.06, z)), false, "centripetal"); const g = new THREE.TubeGeometry(c, 160, 0.016, 6, false); const m = new THREE.Mesh(g, routeM.clone()); m.userData.n = g.index.count; g.setDrawRange(0, 0); scene.add(m); return m; }
const route = routeTube([PLACES.home, [-0.3, 1.2], PLACES.college, [2.6, -0.4], PLACES.office, [1.6, 2.4], PLACES.cafe, [-1.4, 0.4], PLACES.gym]);
const reroute = routeTube([PLACES.office, [0.6, -0.4], [-1.6, -0.6], PLACES.gym]); reroute.material.color.setRGB(2.2, 1.05, 0.4);
// stays yours: a glass dome closes over the whole island
const dome = new THREE.Mesh(new THREE.SphereGeometry(6.4, 96, 48, 0, Math.PI * 2, 0, Math.PI / 2), new THREE.MeshPhysicalMaterial({ color: "#dfe8f2", transmission: 1, thickness: 0.05, roughness: 0.03, ior: 1.15, iridescence: 0.35, iridescenceIOR: 1.3, transparent: true, opacity: 1, depthWrite: false, emissive: "#6f8aa8", emissiveIntensity: 0.06, side: THREE.DoubleSide }));
dome.position.y = -0.1; dome.scale.setScalar(0.001); scene.add(dome);

// ---------- the camera ----------
const V = (x, y, z) => new THREE.Vector3(x, y, z);
function shotAt(xs) {
  if (!xs.length) return { p: V(9, 8, 14), t: V(0, -0.3, 0) };
  let cx = 0, cz = 0; xs.forEach(([x, z]) => { cx += x; cz += z; }); cx /= xs.length; cz /= xs.length;
  let dx = cx, dz = cz; const l = Math.hypot(dx, dz) || 1; dx /= l; dz /= l; if (l < 1) { dx = 0.5; dz = 0.86; }
  const spread = Math.max(...xs.map(([x, z]) => Math.hypot(x - cx, z - cz)), 0.5);
  const dist = 9 + spread * 1.6;
  return { p: V(cx + dx * dist + dz * 2.5, 5.6 + spread * 0.8, cz + dz * dist - dx * 2.5), t: V(cx, 1.4, cz) }; // aimed above the roofs, so the cards over them have room
}
const WIDE = { p: V(2, 8.5, 18.5), t: V(0, -0.6, 0) }, DOMED = { p: V(-8, 9.5, 15), t: V(0, 0, 0) }, CLOSEW = { p: V(-3, 12, 20), t: V(0, -1.2, 0) };
let SHOTS = [WIDE, WIDE, WIDE, WIDE, WIDE, WIDE, DOMED, CLOSEW];

// the tags are drawn in Geist, so wait for it (a second at most) before drawing them
const fontsIn = Promise.race([Promise.all([document.fonts.load("500 46px Geist"), document.fonts.load("400 32px Geist")]).catch(() => {}), new Promise((r) => setTimeout(r, 1000))]);
Promise.all([pickStory(), fontsIn]).then(([{ who, why, set }]) => {
  SET = set; makeTags(set);
  SHOTS = [WIDE].concat([1, 2, 3, 4, 5].map((ch) => shotAt(set.filter((p) => p.ch === ch).map((p) => ANCHOR[p.b]))), [DOMED, CLOSEW]);
  fillPage(who, why, set);
});

// the words on the page name the same problems
const REASON = { campus: "you seem to be on a campus network", office: "you seem to be on an office network", city: "you're in a city full of offices", chosen: "you chose it", default: "nothing told us more" };
function esc(t) { return String(t).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c])); }
function fillPage(who, why, set) {
  const cast = document.getElementById("cast");
  if (cast) cast.textContent = "Every building on the island has someone with too much on their plate. Scroll, and Saekhi clears it, one thing at a time.";
  const whyEl = document.getElementById("why");
  if (whyEl) {
    whyEl.innerHTML = "These are problems from " + esc(GROUP_NAME[who]) + ", because " + esc(REASON[why] || REASON.default) + ". Nothing about you is kept. Or see ";
    [["student", "a student's"], ["work", "a working"], ["everyone", "anyone's"]].forEach(([k, n]) => { const b = document.createElement("button"); b.type = "button"; b.textContent = n; b.className = k === who ? "on" : ""; b.onclick = () => { choose(k); location.reload(); }; whyEl.appendChild(b); });
  }
  document.querySelectorAll("[data-story]").forEach((el) => {
    const ch = +el.getAttribute("data-story");
    if (ch === 6) { el.innerHTML = '<p class="who">The whole island, cleared</p><p class="help">Everything Saekhi kept for them stays on their phones, offline, with no account.</p>'; return; }
    const mine = set.filter((p) => p.ch === ch); if (!mine.length) { el.innerHTML = ""; return; }
    el.innerHTML = mine.map((p) => '<p class="who">' + esc(p.who) + '</p><p class="prob">' + esc(p.was) + '</p><p class="help">' + esc(p.now) + "</p>").join("");
  });
}

// ---------- the clock of the page ----------
let story = 0, intro = matchMedia("(prefers-reduced-motion: reduce)").matches ? 1 : 0, popAt = -1;
const pointer = { x: 0, y: 0, tx: 0, ty: 0 };
addEventListener("pointermove", (e) => { pointer.tx = e.clientX / innerWidth * 2 - 1; pointer.ty = e.clientY / innerHeight * 2 - 1; }, { passive: true });
const cp = new THREE.Vector3(), ct = new THREE.Vector3(), orbTarget = V(0, 1.5, 0), tmp = new THREE.Vector3(), FAR_P = V(0, 26, 46), FAR_T = V(0, -3, 0);
const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
const panels = [...document.querySelectorAll(".beat .copy")];

stage.onFrame((t, dt) => {
  skyU.uTime.value = t; snow.userData.u.uTime.value = t;
  pointer.x += (pointer.tx - pointer.x) * 0.05; pointer.y += (pointer.ty - pointer.y) * 0.05;
  const i = Math.min(SHOTS.length - 2, Math.floor(story)), f = story - i, k = f * f * (3 - 2 * f);
  cp.lerpVectors(SHOTS[i].p, SHOTS[i + 1].p, k); ct.lerpVectors(SHOTS[i].t, SHOTS[i + 1].t, k);
  cp.y += Math.sin(Math.PI * k) * 1.5;
  cp.x += Math.sin(t * 0.13) * 0.35 + pointer.x * 0.5; cp.y += Math.cos(t * 0.11) * 0.2 - pointer.y * 0.3;
  if (intro < 1) { intro = Math.min(1, intro + dt / 3.4); const e = 1 - Math.pow(1 - intro, 3); cp.lerpVectors(FAR_P, cp.clone(), e); ct.lerpVectors(FAR_T, ct.clone(), e); }
  camera.position.copy(cp); camera.lookAt(ct);
  const [W, H] = stage.size(), wide = W / H > 1;
  if (wide) camera.setViewOffset(W, H, -W * 0.16, 0, W, H); else camera.setViewOffset(W, H, 0, H * 0.16, W, H);
  // the problems pop up, one after another, once the island has arrived
  // (on the wall clock, not the frame clock, so a slow phone that drops frames still sees them on time)
  const wall = performance.now() / 1000;
  if (popAt < 0 && tags.length && (intro > 0.75 || wall > 4 || story > 0.2)) popAt = wall;
  const ch = Math.round(story);
  // tags keep one size on screen, whatever the distance: on a wide screen the words are about 2% of the height, on a phone about 1.7%
  const P0 = camera.projectionMatrix.elements[0], P5 = camera.projectionMatrix.elements[5], LH = (wide ? 0.065 : 0.054) * 2 / P5;
  const lo = wide ? -0.3 : -0.94, hi = 0.94, ceil = 1 - 2 * 72 / innerHeight, shown = [];
  // on a phone the words sit in a panel over the lower screen: no card stands behind it
  let floor = -1;
  if (!wide) { panels.forEach((el) => { const r = el.getBoundingClientRect(); if (r.bottom > 0 && r.top < innerHeight && r.top > 40) floor = Math.max(floor, Math.min(0.55, 1 - 2 * (r.top - 12) / innerHeight)); }); }
  const size = (cut, k) => [LH * cut.h * cut.aspect * k * P0, LH * cut.h * k * P5]; // width and height on screen, in clip units
  tags.forEach((g) => {
    const born = still ? 1 : (popAt < 0 ? 0 : sm(0, 0.35, wall - popAt - g.n * 0.45));
    const fixAt = g.p.ch, solved = sm(fixAt - 0.3, fixAt - 0.05, story), gone = sm(fixAt + 0.45, fixAt + 0.8, story);
    g.pop = born < 1 ? 1 + Math.sin(born * Math.PI) * 0.12 : 1;
    const ka = born * (1 - solved), kd = solved * (1 - gone);
    g.a.visible = ka > 0.02; g.d.visible = kd > 0.02; g.a.material.opacity = ka; g.d.material.opacity = kd;
    if (!(g.a.visible || g.d.visible)) { g.a.userData.line.visible = g.d.userData.line.visible = false; return; }
    // a wide screen shows every card in full; a phone shows this chapter's as one line and the rest as dots (all of them as cards while they pop up)
    g.want = wide ? 0 : (story < 0.5 || fixAt === ch ? 1 : 2);
    tmp.copy(g.a.position).project(camera); g.ax = tmp.x; g.ay = tmp.y; g.az = tmp.z;
    shown.push(g);
  });
  // no card covers another: from the lowest up, a card that would overlap one already placed stands on top of it,
  // on whichever side of its line lets it stand lower; one with no room left under the header becomes a dot
  shown.sort((p, q) => p.ay - q.ay || p.n - q.n);
  const placed = [];
  const standAt = (g, x0, sw, sh) => {
    let y0 = Math.max(g.ay, floor), moved = true;
    while (moved) { moved = false; for (const q of placed) if (x0 < q.x1 && x0 + sw > q.x0 && y0 < q.y1 && y0 + sh > q.y0) { y0 = q.y1 + sh * 0.12; moved = true; } }
    return y0;
  };
  const ease = still ? 1 : 1 - Math.pow(0.002, dt); // cards glide out of each other's way rather than jump
  shown.forEach((g) => {
    const lead = g.a.material.opacity >= g.d.material.opacity ? g.a : g.d;
    let cutN = g.want, cut = lead.userData.cuts[cutN], [sw, sh] = size(cut, 1), cx = 0.5, y0 = Math.max(g.ay, floor);
    if (cutN < 2) {
      const cmax = Math.max(cut.c0, (g.ax - lo) / sw), cA = clamp(1 - (hi - g.ax) / sw, cut.c0, cmax), cB = clamp(1 - cut.c0, cut.c0, cmax);
      const yA = standAt(g, g.ax - cA * sw, sw, sh), yB = standAt(g, g.ax - cB * sw, sw, sh), left = yB < yA - sh * 0.5;
      cx = left ? cB : cA; y0 = left ? yB : yA;
      if (y0 + sh > ceil) { cutN = 2; cut = lead.userData.cuts[2]; [sw, sh] = size(cut, 1); cx = 0.5; y0 = Math.max(g.ay, floor); }
    }
    if (cutN < 2) { g.x0 = g.ax - cx * sw; g.x1 = g.x0 + sw; g.y0 = y0; g.y1 = y0 + sh; placed.push(g); }
    // swap to the chosen cut, then ease the card to its place
    [g.a, g.d].forEach((sp) => { const c2 = sp.userData.cuts[cutN]; if (sp.userData.cut !== c2) { sp.userData.cut = c2; sp.material.map = c2.map; } });
    if (g.cutN !== cutN) { g.cx = cx; g.cutN = cutN; }
    g.cx += (cx - g.cx) * ease; g.lift += ((y0 - g.ay) / sh - g.lift) * ease;
    // the leader line: from the roof up to the bottom of the card
    const top = tmp.set(g.ax, g.ay + g.lift * sh, g.az).unproject(camera);
    [g.a, g.d].forEach((sp) => {
      const c2 = sp.userData.cut, k = sp === g.a ? g.pop : 1;
      sp.scale.set(LH * c2.h * c2.aspect * k, LH * c2.h * k, 1); sp.center.set(cutN < 2 ? g.cx : 0.5, -g.lift);
      const ln = sp.userData.line, at = ln.geometry.attributes.position;
      at.setXYZ(0, sp.position.x, sp.position.y - 0.6, sp.position.z); at.setXYZ(1, top.x, top.y, top.z); at.needsUpdate = true;
      ln.visible = sp.visible; ln.material.opacity = sp.material.opacity * 0.9;
    });
  });
  // who is calm: a building's person calms once all its problems are cleared
  BUILDINGS.forEach((b) => {
    const mine = SET.filter((p) => p.b === b), last = mine.length ? Math.max(...mine.map((p) => p.ch)) : 0;
    folks[b].calm = mine.length ? sm(last - 0.25, last + 0.15, story) : 1;
    updateFolk(folks[b], t);
  });
  // Saekhi's light: over the island while problems arrive, then to each building whose problem this chapter clears
  const here = SET.filter((p) => p.ch === ch);
  if (story > 0.6 && story < 5.6 && here.length) { const g = here[Math.floor(t / 1.6) % here.length]; const [x, z] = ANCHOR[g.b]; orbTarget.set(x, ROOF_AT[g.b] - 0.2, z); }
  else orbTarget.set(0, 2.2 + Math.sin(t * 0.5) * 0.2, 0);
  tmp.set(Math.cos(t * 1.3) * 0.3, Math.sin(t * 2.1) * 0.1, Math.sin(t * 1.3) * 0.3);
  orb.position.lerp(tmp.add(orbTarget), 1 - Math.pow(0.06, dt));
  halo.scale.setScalar(1 + Math.sin(t * 3) * 0.12);
  for (let n = TRAIL - 1; n > 0; n--) { trailPos[n * 3] = trailPos[(n - 1) * 3]; trailPos[n * 3 + 1] = trailPos[(n - 1) * 3 + 1]; trailPos[n * 3 + 2] = trailPos[(n - 1) * 3 + 2]; }
  trailPos[0] = orb.position.x; trailPos[1] = orb.position.y; trailPos[2] = orb.position.z; trailG.attributes.position.needsUpdate = true;
  debris.forEach((d) => { const u = d.userData; u.a += u.sp * dt; d.position.set(Math.cos(u.a) * u.r, u.y + Math.sin(t * 0.4 + u.r) * 0.25, Math.sin(u.a) * u.r); d.rotation.x += u.rs * dt; d.rotation.y += u.rs * 0.7 * dt; });
  officeBlink.visible = Math.sin(t * 3) > 0.2;
  if (window.__hand) window.__hand.rotation.z = -t * 0.4;
  // the plan draws a route through the day; keeping up re-routes; staying yours closes a dome over everything
  const near = (n) => 1 - sm(0.35, 0.65, Math.abs(story - n));
  const kr = sm(1.6, 2.3, story) * (1 - sm(3.4, 3.8, story));
  route.geometry.setDrawRange(0, Math.floor(route.userData.n * kr / 6) * 6); route.visible = kr > 0.01;
  const kk2 = sm(2.6, 3.2, story) * (1 - sm(3.6, 4.0, story));
  reroute.geometry.setDrawRange(0, Math.floor(reroute.userData.n * kk2 / 6) * 6); reroute.visible = kk2 > 0.01;
  const kd = sm(5.6, 6.2, story) * (1 - sm(6.8, 7.2, story)); dome.scale.setScalar(Math.max(0.001, kd)); dome.visible = kd > 0.01;
  stage.fin.uniforms.uCA.value = 0.0005 + Math.abs(story - Math.round(story)) * 0.0025 + (1 - intro) * 0.004;
});

startScroll((s) => { story = s; document.getElementById("hint").style.opacity = s > 0.15 ? "0" : "1"; });
document.getElementById("wl").addEventListener("submit", (e) => { e.preventDefault(); const n = document.getElementById("wlnote"); n.textContent = "Thanks. This is a look for the site, so nothing was sent."; });
// compile every shader before the first frame, so nothing stutters later (how igloo.inc does it)
try { stage.renderer.compile(scene, camera); } catch (e) {}
setTimeout(() => { document.getElementById("loading").classList.add("done"); }, 900);
