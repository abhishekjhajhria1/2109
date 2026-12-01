// The desk (1 Dec 2026, the owner chose "a desk through the day", then asked
// for it "more like igloo ... add more n more details"). A real desk in a
// dark room: light comes through window blinds and lays stripes across the
// wood, the stripes slide and change colour as the day goes on, the lamp
// clicks on at dusk, dust hangs in the light. The phone lifts off the desk
// and stays in front, showing the app's own screens, while the camera visits
// the part of the desk each chapter is about. Models: Poly Haven, CC0.
import * as THREE from "three";
import { GLTFLoader } from "three/examples/jsm/loaders/GLTFLoader.js";
import { RoundedBoxGeometry } from "three/examples/jsm/geometries/RoundedBoxGeometry.js";
import BINS from "./bins.js";
import { createStage, makePhone, makeMotes, startScroll, cursor, scramble, clamp, sm, lerp } from "./common.js";

const stage = createStage(document.getElementById("gl"), { fov: 32, exposure: 1.0, env: 0.18, bloom: 0.6, bloomAt: 1.1 });
const { scene, camera } = stage;
scene.background = new THREE.Color("#04070d");
scene.fog = new THREE.Fog("#04070d", 2.2, 6.5);
const A = "./desk/";

// ---------- the room ----------
const wall = new THREE.Mesh(new THREE.PlaneGeometry(8, 4), new THREE.MeshStandardMaterial({ color: "#2a3342", roughness: 0.95 }));
wall.position.set(0, 1.2, -0.62); wall.receiveShadow = true; scene.add(wall);
const floor = new THREE.Mesh(new THREE.PlaneGeometry(8, 8), new THREE.MeshStandardMaterial({ color: "#0b0f16", roughness: 1 }));
floor.rotation.x = -Math.PI / 2; floor.position.y = -0.75; floor.receiveShadow = true; scene.add(floor);
// the window wall, off to the left: light only comes in through its opening, through the blinds
(function windowWall() {
  const s = new THREE.Shape(); s.moveTo(-4, -2); s.lineTo(4, -2); s.lineTo(4, 3); s.lineTo(-4, 3); s.closePath();
  const hole = new THREE.Path(); hole.moveTo(-0.9, 0.05); hole.lineTo(0.5, 0.05); hole.lineTo(0.5, 1.35); hole.lineTo(-0.9, 1.35); hole.closePath(); s.holes.push(hole);
  const m = new THREE.Mesh(new THREE.ShapeGeometry(s), new THREE.MeshStandardMaterial({ color: "#1b222d", side: THREE.DoubleSide }));
  m.position.set(-1.35, 0, 0); m.rotation.y = Math.PI / 2; m.castShadow = true; scene.add(m);
  const slatG = new THREE.BoxGeometry(0.03, 0.012, 1.4);
  for (let i = 0; i < 22; i++) { const sl = new THREE.Mesh(slatG, new THREE.MeshStandardMaterial({ color: "#dad4c8" })); sl.position.set(-1.33, 0.08 + i * 0.058, -0.2); sl.rotation.z = 0.55; sl.castShadow = true; scene.add(sl); }
})();

// ---------- the desk: oak, with a soft edge ----------
const tl = new THREE.TextureLoader();
const tex = (f, srgb) => { const t = tl.load(A + f); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(1.7, 0.85); t.anisotropy = 8; if (srgb) t.colorSpace = THREE.SRGBColorSpace; return t; };
const oak = new THREE.MeshStandardMaterial({ map: tex("oak_color.webp", true), normalMap: tex("oak_normal.webp"), roughnessMap: tex("oak_rough.webp"), roughness: 0.75, normalScale: new THREE.Vector2(0.6, 0.6) });
const desk = new THREE.Mesh(new RoundedBoxGeometry(1.9, 0.045, 0.95, 4, 0.012), oak);
desk.position.y = -0.0225; desk.receiveShadow = true; desk.castShadow = true; scene.add(desk);
const legG = new THREE.BoxGeometry(0.05, 0.72, 0.05), legM = new THREE.MeshStandardMaterial({ color: "#1d1f24", roughness: 0.5, metalness: 0.6 });
[[-0.88, -0.42], [0.88, -0.42], [-0.88, 0.42], [0.88, 0.42]].forEach(([x, z]) => { const l = new THREE.Mesh(legG, legM); l.position.set(x, -0.405, z); scene.add(l); });

// ---------- light ----------
const hemi = new THREE.HemisphereLight("#8fb0e0", "#0a0d12", 0.25); scene.add(hemi);
const sun = new THREE.DirectionalLight("#ffe2b8", 4); sun.castShadow = true;
sun.shadow.mapSize.set(stage.small ? 2048 : 4096, stage.small ? 2048 : 4096);
Object.assign(sun.shadow.camera, { left: -1.6, right: 1.6, top: 1.4, bottom: -1.0, near: 0.5, far: 9 });
sun.shadow.bias = -0.0004; sun.shadow.normalBias = 0.015; sun.shadow.radius = 2.5;
scene.add(sun); scene.add(sun.target); sun.target.position.set(0.1, 0, -0.15);
const lampLight = new THREE.SpotLight("#ffc382", 0, 2.4, 0.75, 0.55, 1.6); lampLight.castShadow = true; lampLight.shadow.mapSize.set(1024, 1024); lampLight.shadow.bias = -0.0008;
scene.add(lampLight); scene.add(lampLight.target);
const lampGlow = new THREE.Mesh(new THREE.SphereGeometry(0.018, 16, 8), new THREE.MeshBasicMaterial({ color: new THREE.Color(0, 0, 0) })); scene.add(lampGlow);

// ---------- things on the desk ----------
const loader = new GLTFLoader();
// a model is its description (.json), its textures (.webp) and its geometry, which lives in bins.js
async function glb(name) {
  const json = await (await fetch(A + "models/" + name + "/" + name + ".json")).json();
  const bin = Uint8Array.from(atob(BINS[name]), (c) => c.charCodeAt(0));
  delete json.buffers[0].uri;
  let js = new TextEncoder().encode(JSON.stringify(json)); const jp = (4 - (js.length % 4)) % 4, bp = (4 - (bin.length % 4)) % 4;
  const total = 12 + 8 + js.length + jp + 8 + bin.length + bp, buf = new ArrayBuffer(total), dv = new DataView(buf), u8 = new Uint8Array(buf);
  dv.setUint32(0, 0x46546c67, true); dv.setUint32(4, 2, true); dv.setUint32(8, total, true);
  dv.setUint32(12, js.length + jp, true); dv.setUint32(16, 0x4e4f534a, true); u8.set(js, 20); u8.fill(0x20, 20 + js.length, 20 + js.length + jp);
  let o = 20 + js.length + jp; dv.setUint32(o, bin.length + bp, true); dv.setUint32(o + 4, 0x004e4942, true); u8.set(bin, o + 8);
  return new Promise((res, rej) => loader.parse(buf, A + "models/" + name + "/", res, rej));
}
function place(name, x, z, ry, s, after) {
  return new Promise((done) => glb(name).then((g) => {
    const o = g.scene; o.scale.setScalar(s || 1); o.rotation.y = ry || 0;
    o.traverse((m) => { if (m.isMesh) { m.castShadow = true; m.receiveShadow = true; if (m.material) m.material.envMapIntensity = 0.8; } });
    const b = new THREE.Box3().setFromObject(o); o.position.set(x, -b.min.y, z);
    scene.add(o); if (after) after(o); done(o);
  }).catch(() => done(null)));
}
let lamp = null;
const loads = [
  place("desk_lamp_arm_01", 0.66, -0.3, -2.2, 1.0, (o) => { lamp = o; }),
  place("potted_plant_04", -0.78, -0.3, 0.6, 1.1),
  place("alarm_clock_01", 0.38, -0.12, -0.45, 0.85),
  place("binder_notebook", -0.62, 0.2, 0.25, 0.85),
  place("ceramic_vase_01", 0.62, 0.12, 0, 0.32)
];
// a mug of coffee, turned on a lathe
(function mug() {
  const pts = [[0, 0], [0.038, 0], [0.041, 0.004], [0.042, 0.09], [0.039, 0.093], [0.036, 0.09], [0.035, 0.008], [0, 0.008]].map(([x, y]) => new THREE.Vector2(x, y));
  const g = new THREE.Group(), cer = new THREE.MeshPhysicalMaterial({ color: "#efe9df", roughness: 0.25, clearcoat: 0.8 });
  const body = new THREE.Mesh(new THREE.LatheGeometry(pts, 48), cer); body.castShadow = body.receiveShadow = true; g.add(body);
  const coffee = new THREE.Mesh(new THREE.CircleGeometry(0.035, 32), new THREE.MeshPhysicalMaterial({ color: "#2b160b", roughness: 0.15, clearcoat: 1 })); coffee.rotation.x = -Math.PI / 2; coffee.position.y = 0.075; g.add(coffee);
  const handle = new THREE.Mesh(new THREE.TorusGeometry(0.022, 0.006, 12, 24, Math.PI * 1.2), cer); handle.position.set(0.045, 0.05, 0); handle.rotation.z = -Math.PI * 0.6; handle.castShadow = true; g.add(handle);
  g.position.set(0.32, 0, 0.26); g.rotation.y = 0.6; scene.add(g);
})();
// a laptop: brushed aluminium, keys, a trackpad, and a screen showing today
(function laptop() {
  const g = new THREE.Group(), alu = new THREE.MeshPhysicalMaterial({ color: "#c3c7cd", metalness: 1, roughness: 0.34, clearcoat: 0.25 });
  const base = new THREE.Mesh(new RoundedBoxGeometry(0.312, 0.011, 0.218, 3, 0.004), alu); base.position.y = 0.0055; base.castShadow = base.receiveShadow = true; g.add(base);
  const kc = document.createElement("canvas"); kc.width = 1024; kc.height = 400; const k = kc.getContext("2d");
  k.fillStyle = "#16181c"; k.fillRect(0, 0, 1024, 400);
  for (let r = 0; r < 6; r++) for (let c = 0; c < 14; c++) { const w = r === 5 && c > 3 && c < 9 ? 0 : 64; if (!w) continue; k.fillStyle = "#26292f"; k.beginPath(); k.roundRect(14 + c * 71.5, 14 + r * 64, 62, 54, 8); k.fill(); }
  k.fillStyle = "#26292f"; k.beginPath(); k.roundRect(14 + 4 * 71.5, 14 + 5 * 64, 62 + 4 * 71.5, 54, 8); k.fill();
  const kt = new THREE.CanvasTexture(kc); kt.colorSpace = THREE.SRGBColorSpace; kt.anisotropy = 8;
  const kb = new THREE.Mesh(new THREE.PlaneGeometry(0.27, 0.105), new THREE.MeshStandardMaterial({ map: kt, roughness: 0.6 })); kb.rotation.x = -Math.PI / 2; kb.position.set(0, 0.0112, -0.035); g.add(kb);
  const pad = new THREE.Mesh(new THREE.PlaneGeometry(0.11, 0.068), new THREE.MeshPhysicalMaterial({ color: "#b4b8be", metalness: 0.9, roughness: 0.22 })); pad.rotation.x = -Math.PI / 2; pad.position.set(0, 0.0113, 0.06); g.add(pad);
  const lid = new THREE.Group(); lid.position.set(0, 0.011, -0.108); lid.rotation.x = -0.3; g.add(lid);
  const shell = new THREE.Mesh(new RoundedBoxGeometry(0.312, 0.212, 0.006, 3, 0.0028), alu); shell.position.set(0, 0.106, 0); shell.castShadow = true; lid.add(shell);
  const sc = document.createElement("canvas"); sc.width = 1280; sc.height = 820; const s = sc.getContext("2d");
  s.fillStyle = "#0b1320"; s.fillRect(0, 0, 1280, 820); s.fillStyle = "#13202f"; s.fillRect(0, 0, 1280, 64);
  s.fillStyle = "#eef3fa"; s.font = "600 34px Geist, sans-serif"; s.fillText("Today", 60, 150); s.fillStyle = "#9fb0c4"; s.font = "400 24px Geist, sans-serif"; s.fillText("Wednesday 13 November", 60, 190);
  [["9:00", "Stats lecture", "#34587f"], ["11:00", "Essay draft · 45 min", "#f2ae2e"], ["14:00", "Project review", "#34587f"], ["16:00", "Problem set", "#ff8661"], ["18:30", "Gym", "#1fbfa2"]].forEach(([tm, w, c], i) => { const y = 250 + i * 104; s.fillStyle = "#6f8297"; s.font = "500 24px 'Geist Mono', monospace"; s.fillText(tm, 60, y + 40); s.fillStyle = c; s.beginPath(); s.roundRect(190, y, 6, 64, 3); s.fill(); s.fillStyle = "#eef3fa"; s.font = "500 30px Geist, sans-serif"; s.fillText(w, 220, y + 42); });
  s.fillStyle = "rgba(242,174,46,.16)"; s.beginPath(); s.roundRect(760, 230, 460, 300, 24); s.fill(); s.fillStyle = "#f2ae2e"; s.font = "600 28px Geist, sans-serif"; s.fillText("Next", 800, 290); s.fillStyle = "#eef3fa"; s.font = "500 40px Geist, sans-serif"; s.fillText("Essay draft", 800, 350); s.fillStyle = "#9fb0c4"; s.font = "400 26px Geist, sans-serif"; s.fillText("in the gap before 14:00", 800, 398);
  const st = new THREE.CanvasTexture(sc); st.colorSpace = THREE.SRGBColorSpace; st.anisotropy = 8;
  const screen = new THREE.Mesh(new THREE.PlaneGeometry(0.29, 0.186), new THREE.MeshBasicMaterial({ map: st, color: new THREE.Color(0.85, 0.85, 0.85), toneMapped: false })); screen.position.set(0, 0.108, 0.0032); lid.add(screen);
  const glow = new THREE.PointLight("#9fc4ff", 0.25, 0.6, 2); glow.position.set(0, 0.1, 0.08); lid.add(glow);
  g.position.set(-0.24, 0, -0.2); g.rotation.y = 0.22; scene.add(g);
})();
// paper: notes that fly into the phone, and a week planner that fills in
function paper(w, h, draw) {
  const c = document.createElement("canvas"); c.width = Math.round(w * 2400); c.height = Math.round(h * 2400); const x = c.getContext("2d");
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8;
  const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshStandardMaterial({ map: t, roughness: 0.85, side: THREE.DoubleSide }));
  m.receiveShadow = true; m.castShadow = true; m.userData.redraw = (st) => { draw(x, c.width, c.height, st || {}); t.needsUpdate = true; }; m.userData.redraw();
  return m;
}
const notes = [
  ["#fff2a8", "Lab moved", "to B-204"], ["#ffffff", "Pay hostel fee", "450 by Friday"], ["#c8f0dc", "Call the bank", "before 5"], ["#ffd9c7", "Essay draft", "due Thursday"]
].map(([col, a, b], i) => {
  const m = paper(0.075, 0.075, (x, W, H) => { x.fillStyle = col; x.fillRect(0, 0, W, H); x.fillStyle = "rgba(0,0,0,.06)"; x.fillRect(0, 0, W, 10); x.fillStyle = "#2a2f3a"; x.font = "600 26px 'Geist', sans-serif"; x.fillText(a, 14, 66); x.font = "400 22px 'Geist', sans-serif"; x.fillText(b, 14, 104); });
  m.rotation.x = -Math.PI / 2; m.rotation.z = (i - 1.5) * 0.25; m.position.set(-0.32 + i * 0.09, 0.0015 + i * 0.0004, 0.36 - (i % 2) * 0.04);
  m.userData.home = m.position.clone(); m.userData.rot = m.rotation.clone(); scene.add(m); return m;
});
const DAYS = ["Mon", "Tue", "Wed", "Thu", "Fri"];
const BLOCKS = [[0, 0, 1, "#34587f"], [0, 2, 1, "#f2ae2e"], [1, 1, 1, "#34587f"], [1, 3, 1, "#2fb27a"], [2, 0, 1, "#1fbfa2"], [2, 1, 2, "#34587f"], [2, 5, 1, "#34587f"], [2, 6, 1, "#ff8661"], [3, 0, 1, "#34587f"], [3, 2, 1, "#3d9df2"], [4, 1, 2, "#34587f"], [4, 6, 1, "#f3c93f"]];
const planner = paper(0.21, 0.15, (x, W, H, st) => {
  x.fillStyle = "#fbf8f1"; x.fillRect(0, 0, W, H);
  x.fillStyle = "#13202f"; x.font = "600 30px 'Geist', sans-serif"; x.fillText("This week", 22, 46);
  const gx = 22, gy = 70, cw = (W - 44) / 5, rh = (H - gy - 18) / 8;
  DAYS.forEach((d, i) => { x.fillStyle = i === 2 ? "#2c7be5" : "#7a8796"; x.font = "500 18px 'Geist Mono', monospace"; x.fillText(d, gx + i * cw + 6, gy - 6); });
  x.strokeStyle = "rgba(19,32,47,.12)"; x.lineWidth = 1.5; for (let r = 0; r <= 8; r++) { x.beginPath(); x.moveTo(gx, gy + r * rh); x.lineTo(W - 22, gy + r * rh); x.stroke(); }
  const n = st.n == null ? BLOCKS.length : st.n;
  BLOCKS.slice(0, n).forEach(([d, h, len, c], i) => { let dd = d, hh = h; if (st.moved && i === 7) { dd = 3; hh = 6; } x.fillStyle = c; x.beginPath(); x.roundRect(gx + dd * cw + 4, gy + hh * rh + 3, cw - 8, len * rh - 6, 6); x.fill(); });
  if (st.moved) { x.fillStyle = "#ff7448"; x.beginPath(); x.roundRect(gx + 2 * cw + 4, gy + 6 * rh + 3, cw - 8, rh - 6, 6); x.globalAlpha = 0.25; x.fill(); x.globalAlpha = 1; }
});
planner.rotation.x = -Math.PI / 2; planner.rotation.z = -0.12; planner.position.set(0.02, 0.0012, 0.25); scene.add(planner);
// a pencil
(function () { const g = new THREE.Group(), b = new THREE.Mesh(new THREE.CylinderGeometry(0.0035, 0.0035, 0.16, 6), new THREE.MeshStandardMaterial({ color: "#f2ae2e", roughness: 0.5 })), tip = new THREE.Mesh(new THREE.ConeGeometry(0.0035, 0.014, 6), new THREE.MeshStandardMaterial({ color: "#d9b38c" })); tip.position.y = 0.087; g.add(b, tip); g.rotation.set(0, 0.4, Math.PI / 2); g.position.set(0.16, 0.004, 0.33); b.castShadow = true; scene.add(g); })();

// dust in the light
const dust = makeMotes(stage.small ? 260 : 520, [2.2, 1.3, 1.4], "#ffe6c4", 7); dust.position.set(-0.2, 0.55, -0.05); scene.add(dust);

// ---------- the phone ----------
const phone = makePhone(A + "screens/");
scene.add(phone.group);
const SCREENS = ["today", "capture", "plan", "todo", "today", "path", "you", "today"];

// ---------- the day: where the light comes from and what colour it is, chapter by chapter ----------
const DAY = [
  { c: "#a9c6ff", i: 3.2, az: -0.55, el: 0.32, lamp: 0, wall: 0.6, label: "06:40" },
  { c: "#ffe4bf", i: 3.6, az: -0.35, el: 0.55, lamp: 0, wall: 1.0, label: "08:30" },
  { c: "#fff3df", i: 3.4, az: -0.15, el: 0.75, lamp: 0, wall: 1.1, label: "10:00" },
  { c: "#ffdcaa", i: 3.5, az: 0.12, el: 0.62, lamp: 0, wall: 1.0, label: "14:40" },
  { c: "#ffa75a", i: 4.0, az: 0.38, el: 0.28, lamp: 0.15, wall: 0.85, label: "18:10" },
  { c: "#6f8fd0", i: 0.9, az: 0.5, el: 0.2, lamp: 1, wall: 0.45, label: "20:30" },
  { c: "#88a6e6", i: 0.7, az: -0.4, el: 0.45, lamp: 1, wall: 0.35, label: "23:00" },
  { c: "#88a6e6", i: 0.6, az: -0.4, el: 0.45, lamp: 1, wall: 0.3, label: "23:30" }
];
const V = (x, y, z) => new THREE.Vector3(x, y, z);
const SHOTS = [
  { p: V(0.42, 1.0, 1.85), t: V(0.12, 0.08, -0.12) },
  { p: V(-0.12, 0.42, 0.82), t: V(-0.2, 0.0, 0.2) },
  { p: V(0.12, 0.66, 0.64), t: V(0.02, 0.0, 0.2) },
  { p: V(0.66, 0.3, 0.52), t: V(0.36, 0.07, -0.08) },
  { p: V(-0.55, 0.2, 0.62), t: V(0.1, 0.1, -0.1) },
  { p: V(0.05, 0.42, 0.58), t: V(-0.2, 0.16, -0.22) },
  { p: V(0.66, 0.55, 0.95), t: V(0.0, 0.06, -0.1) },
  { p: V(0.2, 1.45, 0.95), t: V(0.08, 0.0, -0.02) }
];
const c1 = new THREE.Color(), c2 = new THREE.Color(), cp = new THREE.Vector3(), ct = new THREE.Vector3();
const deskPose = { p: V(0.13, 0.0042, 0.34), q: new THREE.Quaternion().setFromEuler(new THREE.Euler(-Math.PI / 2, 0, 0.35)) };
const showP = new THREE.Vector3(), showQ = new THREE.Quaternion(), tmpM = new THREE.Matrix4();
const pointer = { x: 0, y: 0, tx: 0, ty: 0 };
addEventListener("pointermove", (e) => { pointer.tx = e.clientX / innerWidth * 2 - 1; pointer.ty = e.clientY / innerHeight * 2 - 1; }, { passive: true });
let story = 0, lastBeat = -1, beatAt = [], plannerState = "";
const clockEl = document.getElementById("clock");

stage.onFrame((t, dt) => {
  pointer.x += (pointer.tx - pointer.x) * 0.05; pointer.y += (pointer.ty - pointer.y) * 0.05;
  const i = Math.min(SHOTS.length - 2, Math.floor(story)), f = story - i, k = f * f * (3 - 2 * f);
  // camera
  cp.lerpVectors(SHOTS[i].p, SHOTS[i + 1].p, k); ct.lerpVectors(SHOTS[i].t, SHOTS[i + 1].t, k);
  cp.y += Math.sin(Math.PI * k) * 0.12;
  cp.x += Math.sin(t * 0.17) * 0.02 + pointer.x * 0.04; cp.y += Math.cos(t * 0.13) * 0.012 - pointer.y * 0.025;
  camera.position.copy(cp); camera.lookAt(ct); camera.updateMatrixWorld();
  const [W, H] = stage.size(), wide = W / H > 1;
  if (wide) camera.setViewOffset(W, H, -W * 0.11, 0, W, H); else camera.setViewOffset(W, H, 0, H * 0.16, W, H);
  // the light of the hour
  const a = DAY[i], b = DAY[i + 1];
  c1.set(a.c); c2.set(b.c); sun.color.copy(c1).lerp(c2, k); sun.intensity = lerp(a.i, b.i, k);
  const az = lerp(a.az, b.az, k) + (i === 2 ? 0 : 0), el = lerp(a.el, b.el, k);
  sun.position.set(-3.2, 0.4 + Math.sin(el) * 3.2, Math.sin(az) * 2.6 + 0.2);
  const lampK = lerp(a.lamp, b.lamp, k); lampLight.intensity = lampK * 3.2; lampGlow.material.color.setRGB(3 * lampK, 2.2 * lampK, 1.2 * lampK);
  wall.material.color.setRGB(0.16 * lerp(a.wall, b.wall, k) + 0.02, 0.19 * lerp(a.wall, b.wall, k) + 0.025, 0.25 * lerp(a.wall, b.wall, k) + 0.035);
  hemi.intensity = 0.12 + 0.18 * (1 - lampK);
  dust.userData.u.uTime.value = t; dust.userData.u.uColor.value.copy(sun.color).lerp(new THREE.Color("#ffc382"), lampK * 0.7); dust.userData.u.uK.value = 0.35 + 0.65 * (sun.intensity / 4.8);
  if (lamp) { const head = new THREE.Vector3(0, 0.62, 0.26).applyMatrix4(lamp.matrixWorld); lampLight.position.copy(head); lampGlow.position.copy(head); lampLight.target.position.set(0.15, 0, 0.1); }
  if (clockEl) clockEl.textContent = (k < 0.5 ? a : b).label;
  // the phone: on the desk at the start and the end, in front of you between
  const b0 = Math.round(story), up = sm(0.15, 0.85, story) * (1 - sm(6.25, 6.85, story));
  tmpM.compose(V(wide ? 0.068 : 0.07, (wide ? -0.004 : 0.1) + Math.sin(t * 0.9) * 0.002, wide ? -0.4 : -0.7), new THREE.Quaternion().setFromEuler(new THREE.Euler(0.04 + pointer.y * 0.06, -0.3 + pointer.x * 0.1, 0.02)), V(1, 1, 1));
  tmpM.premultiply(camera.matrixWorld); tmpM.decompose(showP, showQ, V());
  phone.group.position.lerpVectors(deskPose.p, showP, up); phone.group.quaternion.copy(deskPose.q).slerp(showQ, up);
  phone.group.position.y += Math.sin(Math.PI * up) * 0.08;
  if (b0 !== lastBeat) { lastBeat = b0; beatAt[b0] = t; }
  const since = t - (beatAt[b0] || t);
  phone.setScreen(SCREENS[b0] || "today");
  const ban = b0 === 4 ? sm(0, 0.5, since - 0.4) : 0; phone.setBanner(ban, ["Saekhi · now", "Leave for Stats, 10 min walk"]);
  if (b0 === 4 && since > 0.4 && since < 1.0) phone.group.position.x += Math.sin(t * 90) * 0.0012;
  phone.update(dt);
  // 1 catches: the notes lift off the desk and fly into the phone
  notes.forEach((n, j) => {
    const fly = b0 === 1 ? clamp((since - 0.5 - j * 0.35) / 0.9, 0, 1) : story > 1.5 ? 1 : 0, e = fly * fly * (3 - 2 * fly);
    n.position.lerpVectors(n.userData.home, phone.group.position, e); n.position.y += Math.sin(Math.PI * e) * 0.12;
    n.rotation.set(n.userData.rot.x * (1 - e), n.userData.rot.y + e * 2, n.userData.rot.z * (1 - e));
    n.scale.setScalar(Math.max(0.001, 1 - e * 0.85)); n.visible = e < 0.98;
  });
  // 2 plans and 3 keeps up: the week fills in, then one thing moves to tomorrow
  const n = story < 1.6 ? 0 : b0 === 2 ? Math.min(BLOCKS.length, Math.floor((since - 0.3) / 0.18)) : BLOCKS.length;
  const moved = story > 2.6 && (b0 > 3 || (b0 === 3 && since > 0.9));
  const ps = n + (moved ? "m" : "");
  if (ps !== plannerState) { plannerState = ps; planner.userData.redraw({ n: Math.max(0, n), moved }); }
  stage.fin.uniforms.uCA.value = 0.001 + Math.abs(story - Math.round(story)) * 0.005;
});

startScroll((s) => { story = s; document.getElementById("hint").style.opacity = s > 0.15 ? "0" : "1"; });
cursor();
document.getElementById("wl").addEventListener("submit", (e) => { e.preventDefault(); document.getElementById("wlnote").textContent = "Thanks. This is a look for the site, so nothing was sent."; });
scramble(document.querySelector("#loading [data-scramble]"));
Promise.all(loads).then(() => setTimeout(() => document.getElementById("loading").classList.add("done"), 400));
