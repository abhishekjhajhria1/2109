// The things in the story (1 Dec 2026, the owner: "Use super High quality
// elements and objects and animations"). The cloud of sugar cubes is Saekhi;
// these are the things of a day it takes care of - messages, a calendar, a
// photo of a notice, a phone, a bell, a lock, a glass of water - built as real
// objects: beveled bodies with a clear coat that catch the sky's light, faces
// drawn as crisp text at 150 pixels a block, glass, gold, a ring that fills.
//
// Each chapter is a scene. Its objects come up from below as the chapter
// arrives and rise away as it leaves (with the scroll, through a spring, so a
// fast flick still settles); once the chapter is on screen its sequence plays
// on the clock - cards fly out of the cloud into place, a button is pressed,
// a meeting runs late - and ends in a still picture that says the chapter in
// one look. Under Reduce Motion every scene is that last picture.
//
// Units: one block (the stage's unit, world.js). x right, y up, z toward you.
// Every behaviour shown is in the beta (src/content/home.ts).
import * as THREE from "three";
import { mergeVertices } from "three/examples/jsm/utils/BufferGeometryUtils.js";
import { RoundedBoxGeometry } from "three/examples/jsm/geometries/RoundedBoxGeometry.js";
import { ICONS } from "./icons.js";

var FONT = '"Instrument Sans Variable", "Instrument Sans", "Helvetica Neue", Arial, sans-serif';
var PX = 150, ANISO = 8;
var INK = "#13202f", INK2 = "#5d6d80", PAPER = "#fffdf9", RULE = "rgba(19,32,47,0.09)";
var C = { gold: "#f2ae2e", sky: "#3d9df2", green: "#2fb27a", peach: "#ff8661", mint: "#1fbfa2", slate: "#34587f", warm: "#ff7448", blue: "#2c7be5", butter: "#f3c93f", lime: "#7cc242", rose: "#f0647a", ice: "#e8f1ff" };
var V3 = THREE.Vector3;

function clamp(x, a, b) { return x < a ? a : x > b ? b : x; }
function sm(a, b, x) { var k = clamp((x - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); }
function back(x) { x = clamp(x, 0, 1); var c = 1.3; return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2); }
function outC(x) { x = clamp(x, 0, 1); return 1 - Math.pow(1 - x, 3); }
function inC(x) { x = clamp(x, 0, 1); return x * x * x; }
// a spring let go at t = 0 seconds: starts at rest, overshoots a little, settles by about 0.8 s
function spring(t) { if (t <= 0) return 0; if (t > 2) return 1; return 1 - Math.exp(-7.5 * t) * (Math.cos(11 * t) + 0.68 * Math.sin(11 * t)); }
function mix(hex, to, k) {
  var a = parseInt(hex.slice(1), 16), b = parseInt(to.slice(1), 16);
  var r = Math.round(((a >> 16) & 255) * (1 - k) + ((b >> 16) & 255) * k), g = Math.round(((a >> 8) & 255) * (1 - k) + ((b >> 8) & 255) * k), bl = Math.round((a & 255) * (1 - k) + (b & 255) * k);
  return "#" + ((1 << 24) | (r << 16) | (g << 8) | bl).toString(16).slice(1);
}

// ---------- drawing a face ----------
var MEAS = null;
function measure(str, size, weight) {
  if (!MEAS) MEAS = document.createElement("canvas").getContext("2d");
  MEAS.font = (weight || 600) + " " + (size * 100).toFixed(1) + "px " + FONT;
  if ("letterSpacing" in MEAS) MEAS.letterSpacing = ((size > 0.45 ? -0.025 : -0.01) * size * 100).toFixed(2) + "px";
  return MEAS.measureText(str).width / 100;
}
// A pen that draws in blocks, not pixels: every number below is in units.
function pen(g) {
  var s = PX;
  function rr(x, y, w, h, r) {
    x *= s; y *= s; w *= s; h *= s; r = Math.min(r * s, w / 2, h / 2);
    g.beginPath(); g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r); g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath();
  }
  function font(size, weight, track) {
    g.font = (weight || 500) + " " + (size * s).toFixed(2) + "px " + FONT;
    if ("letterSpacing" in g) g.letterSpacing = ((track == null ? (size > 0.45 ? -0.025 : -0.01) : track) * size * s).toFixed(2) + "px";
  }
  var p = {
    clear: function () { g.clearRect(0, 0, g.canvas.width, g.canvas.height); },
    fill: function (c) { g.fillStyle = c; g.fillRect(0, 0, g.canvas.width, g.canvas.height); },
    rect: function (x, y, w, h, r, fill, stroke, lw) { rr(x, y, w, h, r); if (fill) { g.fillStyle = fill; g.fill(); } if (stroke) { g.strokeStyle = stroke; g.lineWidth = (lw || 0.02) * s; g.stroke(); } },
    circle: function (x, y, r, fill, stroke, lw) { g.beginPath(); g.arc(x * s, y * s, r * s, 0, Math.PI * 2); if (fill) { g.fillStyle = fill; g.fill(); } if (stroke) { g.strokeStyle = stroke; g.lineWidth = (lw || 0.02) * s; g.stroke(); } },
    line: function (x0, y0, x1, y1, c, lw) { g.beginPath(); g.moveTo(x0 * s, y0 * s); g.lineTo(x1 * s, y1 * s); g.strokeStyle = c; g.lineWidth = (lw || 0.02) * s; g.lineCap = "round"; g.stroke(); },
    poly: function (pts, c, lw, fill) { g.beginPath(); pts.forEach(function (q, i) { if (i) g.lineTo(q[0] * s, q[1] * s); else g.moveTo(q[0] * s, q[1] * s); }); if (fill) { g.fillStyle = fill; g.fill(); } if (c) { g.strokeStyle = c; g.lineWidth = (lw || 0.03) * s; g.lineJoin = "round"; g.lineCap = "round"; g.stroke(); } },
    lg: function (x0, y0, x1, y1, stops) { var gr = g.createLinearGradient(x0 * s, y0 * s, x1 * s, y1 * s); stops.forEach(function (st) { gr.addColorStop(st[0], st[1]); }); return gr; },
    rg: function (x, y, r, stops) { var gr = g.createRadialGradient(x * s, y * s, 0, x * s, y * s, r * s); stops.forEach(function (st) { gr.addColorStop(st[0], st[1]); }); return gr; },
    text: function (str, x, y, size, weight, color, align, maxW, track) {
      font(size, weight, track); g.fillStyle = color; g.textAlign = align || "left"; g.textBaseline = "alphabetic";
      var t = String(str);
      if (maxW && g.measureText(t).width > maxW * s) { while (t.length > 1 && g.measureText(t + "…").width > maxW * s) t = t.slice(0, -1); t = t.replace(/[\s,.:;]+$/, "") + "…"; }
      g.fillText(t, x * s, y * s); return g.measureText(t).width / s;
    },
    wrap: function (str, x, y, size, weight, color, maxW, lh, maxLines) {
      font(size, weight); var words = String(str).split(" "), lines = [], cur = "";
      words.forEach(function (w) { var tryL = cur ? cur + " " + w : w; if (g.measureText(tryL).width > maxW * s && cur) { lines.push(cur); cur = w; } else cur = tryL; });
      if (cur) lines.push(cur);
      if (maxLines && lines.length > maxLines) { lines = lines.slice(0, maxLines); lines[maxLines - 1] += " …"; }
      lines.forEach(function (l, i) { p.text(l, x, y + i * lh, size, weight, color, "left", i === lines.length - 1 ? maxW : 0); });
      return lines.length;
    },
    icon: function (name, x, y, size, color, lw) {
      var d = ICONS[name]; if (!d) return;
      g.save(); g.translate(x * s, y * s); var k = size * s / 24; g.scale(k, k);
      g.lineWidth = lw || 2; g.lineCap = "round"; g.lineJoin = "round"; g.strokeStyle = color; d.split("|").forEach(function (part) { g.stroke(new Path2D(part)); }); g.restore();
    },
    shadow: function (blur, y, a) { g.shadowColor = "rgba(10,30,60," + (a == null ? 0.18 : a) + ")"; g.shadowBlur = blur * s; g.shadowOffsetY = (y || 0) * s; },
    noShadow: function () { g.shadowColor = "transparent"; g.shadowBlur = 0; g.shadowOffsetY = 0; }
  };
  return p;
}
function surface(fw, fh, draw) {
  var c = document.createElement("canvas"); c.width = Math.max(4, Math.round(fw * PX)); c.height = Math.max(4, Math.round(fh * PX));
  var p = pen(c.getContext("2d")), tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = ANISO; tex.minFilter = THREE.LinearMipmapLinearFilter;
  var api = { tex: tex, state: {}, draw: function (st) { if (st) api.state = st; p.clear(); draw(p, api.state); tex.needsUpdate = true; } };
  api.draw({}); return api;
}

// ---------- bodies ----------
function rrShape(w, h, r) {
  var s = new THREE.Shape(), x = -w / 2, y = -h / 2; r = Math.min(r, w / 2 - 1e-4, h / 2 - 1e-4);
  s.moveTo(x + r, y); s.lineTo(x + w - r, y); s.absarc(x + w - r, y + r, r, -Math.PI / 2, 0, false);
  s.lineTo(x + w, y + h - r); s.absarc(x + w - r, y + h - r, r, 0, Math.PI / 2, false);
  s.lineTo(x + r, y + h); s.absarc(x + r, y + h - r, r, Math.PI / 2, Math.PI, false);
  s.lineTo(x, y + r); s.absarc(x + r, y + r, r, Math.PI, Math.PI * 1.5, false);
  return s;
}
var GEO = {};
// A slab with a rounded outline and a soft rounded edge all round, smooth-shaded, centred on z = 0.
function bodyGeo(w, h, r, d, b) {
  var k = [w, h, r, d, b].map(function (v) { return v.toFixed(3); }).join("|");
  if (GEO[k]) return GEO[k];
  var g = new THREE.ExtrudeGeometry(rrShape(w - 2 * b, h - 2 * b, Math.max(0.01, r - b)), { depth: d, bevelEnabled: true, bevelThickness: b, bevelSize: b, bevelSegments: 5, curveSegments: 12 });
  g.translate(0, 0, -d / 2); g.deleteAttribute("uv"); g.deleteAttribute("normal");
  g = mergeVertices(g, 1e-4); g.computeVertexNormals();
  return GEO[k] = g;
}
function faceGeo(w, h, r) {
  var k = "f" + [w, h, r].map(function (v) { return v.toFixed(3); }).join("|");
  if (GEO[k]) return GEO[k];
  var g = new THREE.ShapeGeometry(rrShape(w, h, r), 16), p = g.attributes.position, uv = g.attributes.uv;
  for (var i = 0; i < p.count; i++) uv.setXY(i, p.getX(i) / w + 0.5, p.getY(i) / h + 0.5);
  return GEO[k] = g;
}
var MATS = {}, FACES = [], BODIES = [];
function bodyMat(hex, o) {
  o = o || {}; var k = hex + (o.metal ? "m" : "") + (o.glassy ? "g" : "");
  if (MATS[k]) return MATS[k];
  var m = new THREE.MeshPhysicalMaterial({ color: hex, roughness: o.metal ? 0.24 : 0.38, metalness: o.metal ? 0.92 : 0, clearcoat: o.metal ? 0.4 : 0.7, clearcoatRoughness: 0.14, envMapIntensity: o.metal ? 1.5 : 1 });
  m.userData.base = new THREE.Color(hex); BODIES.push(m);
  return MATS[k] = m;
}
function faceMat(tex, glow) {
  var m = new THREE.MeshPhysicalMaterial({ map: tex, roughness: 0.42, clearcoat: 0.6, clearcoatRoughness: 0.12, emissive: 0xffffff, emissiveMap: tex, emissiveIntensity: 0.18 });
  m.userData.glow = glow || 1; FACES.push(m); return m;
}
function glowMat(r, g, b, o) { return new THREE.MeshBasicMaterial(Object.assign({ color: new THREE.Color(r, g, b), toneMapped: false }, o || {})); }

// A card: a slab and a drawn face. o: w, h, r, d, b, bg (face and body colour), edge (body colour), draw(p, state, W, H).
function card(o) {
  var w = o.w, h = o.h, r = o.r == null ? Math.min(0.34, h * 0.3) : o.r, d = o.d == null ? 0.12 : o.d, b = o.b == null ? 0.05 : o.b;
  var g = new THREE.Group(), body = new THREE.Mesh(bodyGeo(w, h, r, d, b), o.mat || bodyMat(o.edge || o.bg || PAPER, o));
  g.add(body);
  var fw = w - 2 * b, fh = h - 2 * b;
  if (o.draw) {
    var sf = surface(fw, fh, function (p, st) { if (o.bg !== false) p.fill(o.bg || PAPER); o.draw(p, st, fw, fh); });
    var face = new THREE.Mesh(faceGeo(fw, fh, Math.max(0.01, r - b)), faceMat(sf.tex, o.glow));
    face.position.z = d / 2 + b + 0.004; g.add(face);
    g.userData.sf = sf;
  }
  g.userData.front = d / 2 + b; g.userData.w = w; g.userData.h = h;
  return g;
}
function redraw(obj, st) { obj.userData.sf.draw(st); }

// A notification: an app's tile, who it is from, what it says.
function note(icon, color, app, title, time, o) {
  o = o || {};
  return card({ w: o.w || 5.2, h: o.h || 1.32, r: 0.36, draw: function (p, st, W, H) {
    var s = 0.66, y0 = o.btns ? 0.22 : (H - s) / 2;
    p.rect(0.2, y0, s, s, 0.18, p.lg(0, y0, 0, y0 + s, [[0, mix(color, "#ffffff", 0.18)], [1, color]]));
    p.icon(icon, 0.33, y0 + 0.13, 0.4, "#fff", 2.3);
    var ty = o.btns ? 0.47 : H / 2 - 0.1;
    p.text(app, 1.04, ty, 0.2, 600, INK2, "left", W - 2.3);
    if (time) p.text(time, W - 0.22, ty, 0.19, 500, INK2, "right");
    p.text(st.title || title, 1.04, ty + 0.36, 0.28, 600, INK, "left", W - 1.28);
    if (o.btns) o.btns.forEach(function (bt, i) {
      var bw = (W - 1.28 - 0.14) / 2, bx = 1.04 + i * (bw + 0.14), on = st.pressed === i;
      p.rect(bx, H - 0.66, bw, 0.46, 0.23, on ? C.green : "rgba(19,32,47,0.07)");
      if (on) p.icon("check", bx + 0.18, H - 0.6, 0.34, "#fff", 2.6);
      p.text(bt, bx + bw / 2 + (on ? 0.12 : 0), H - 0.35, 0.21, 600, on ? "#fff" : INK, "center");
    });
  }});
}
// A pill: an icon in a coloured dot and a few words.
function chip(icon, color, text, o) {
  o = o || {}; var size = o.size || 0.27, h = o.h || 0.78, tw = Math.max.apply(null, (o.fit || [text]).map(function (x) { return measure(x, size, 600); })), w = (icon ? h + 0.02 : 0.32) + tw + 0.4;
  return card({ w: w, h: h, r: h / 2, d: 0.1, bg: o.bg || PAPER, draw: function (p, st, W, H) {
    var x = 0.28;
    if (icon) { p.circle(H / 2, H / 2, H / 2 - 0.09, p.lg(0, 0, 0, H, [[0, mix(color, "#ffffff", 0.15)], [1, color]])); p.icon(icon, H / 2 - 0.16, H / 2 - 0.16, 0.32, "#fff", 2.5); x = H + 0.06; }
    p.text(st.text || text, x, H / 2 + size * 0.36, size, 600, o.ink || INK);
  }});
}
function pill(text, bg, ink) { return chip(null, null, text, { bg: bg, ink: ink || "#fff", size: 0.25, h: 0.62 }); }

// A paper with lines on it: a photo of a notice, a handout.
function paperLines(p, x, y, w, rows, gap, c) { for (var i = 0; i < rows; i++) p.rect(x, y + i * gap, w * (i === rows - 1 ? 0.6 : 0.82 + 0.18 * ((i * 37) % 10) / 10), 0.09, 0.045, c || "rgba(19,32,47,0.12)"); }

// A phone: a graphite body with a soft edge, glass over a screen that is drawn.
function phone(o) {
  var w = o.w || 4.6, h = o.h || 9.2, g = card({ w: w, h: h, r: 0.74, d: 0.3, b: 0.13, edge: "#3a4049", metal: true, bg: "#05070a", glow: 1.6, draw: function (p, st, W, H) {
    p.rect(0.11, 0.11, W - 0.22, H - 0.22, 0.56, o.screen ? o.screen(p, st, W, H) || "#000" : "#0b1a2e");
    if (o.paint) o.paint(p, st, W, H);
    p.rect(W / 2 - 0.56, 0.3, 1.12, 0.33, 0.165, "#000");
  }});
  // the side buttons
  var btn = bodyMat("#3a4049", { metal: true });
  [[w / 2 + 0.02, 1.6, 0.9], [-w / 2 - 0.02, 2.1, 0.55], [-w / 2 - 0.02, 1.2, 0.85]].forEach(function (b) {
    var m = new THREE.Mesh(bodyGeo(0.12, b[2], 0.05, 0.12, 0.04), btn); m.position.set(b[0], b[1], 0); g.add(m);
  });
  return g;
}

// The bell: turned in gold, a clapper, a loop to hang it by; its origin is the loop, so it swings.
function bell() {
  var g = new THREE.Group(), gold = bodyMat("#e9b543", { metal: true }), pts = [];
  var prof = [[0.0, 0.0], [0.16, 0.0], [0.26, -0.05], [0.34, -0.2], [0.4, -0.45], [0.44, -0.75], [0.5, -0.98], [0.62, -1.12], [0.72, -1.2], [0.73, -1.26], [0.66, -1.27], [0.55, -1.2], [0.0, -1.2]];
  prof.forEach(function (q) { pts.push(new THREE.Vector2(q[0], q[1])); });
  var body = new THREE.Mesh(new THREE.LatheGeometry(new THREE.SplineCurve(pts).getPoints(60), 64), gold);
  body.geometry.computeVertexNormals(); g.add(body);
  var loop = new THREE.Mesh(new THREE.TorusGeometry(0.13, 0.04, 12, 32), gold); loop.position.y = 0.1; g.add(loop);
  var clap = new THREE.Mesh(new THREE.SphereGeometry(0.15, 32, 16), gold); clap.position.y = -1.3; g.add(clap);
  g.userData.clap = clap;
  return g;
}
// The padlock: a gold body, a keyhole, a shackle that can be up (open) or down (closed).
function padlock() {
  var g = new THREE.Group(), gold = new THREE.MeshPhysicalMaterial({ color: "#e9b543", metalness: 0.92, roughness: 0.22, clearcoat: 0.5, clearcoatRoughness: 0.1, emissive: "#ffb43a", emissiveIntensity: 0, envMapIntensity: 1.5 });
  var steel = bodyMat("#c9d1db", { metal: true });
  var body = new THREE.Mesh(bodyGeo(1.7, 1.42, 0.36, 0.5, 0.1), gold); g.add(body);
  var hole = new THREE.Mesh(new THREE.CylinderGeometry(0.13, 0.13, 0.08, 32), new THREE.MeshStandardMaterial({ color: "#3a2a10", roughness: 0.6 }));
  hole.rotation.x = Math.PI / 2; hole.position.set(0, 0.08, 0.36); g.add(hole);
  var slot = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.3, 0.08), hole.material); slot.position.set(0, -0.12, 0.36); g.add(slot);
  var sh = new THREE.Group(), arc = new THREE.Mesh(new THREE.TorusGeometry(0.5, 0.13, 20, 48, Math.PI), steel);
  arc.position.y = 0.95; sh.add(arc);
  [-0.5, 0.5].forEach(function (x) { var leg = new THREE.Mesh(new THREE.CylinderGeometry(0.13, 0.13, 0.62, 24), steel); leg.position.set(x, 0.64, 0); sh.add(leg); });
  g.add(sh); g.userData.shackle = sh; g.userData.gold = gold;
  return g;
}
// A ring that fills to a fraction, with rounded ends.
function ring(R, tube, color) {
  var g = new THREE.Group(), arcU = { value: 0 };
  var track = new THREE.Mesh(new THREE.TorusGeometry(R, tube * 0.92, 24, 96), new THREE.MeshPhysicalMaterial({ color: "#ffffff", transparent: true, opacity: 0.28, roughness: 0.3, clearcoat: 0.6, depthWrite: false }));
  g.add(track);
  var mat = new THREE.MeshPhysicalMaterial({ color: color, roughness: 0.28, clearcoat: 0.8, clearcoatRoughness: 0.1, emissive: color, emissiveIntensity: 0.25 });
  mat.onBeforeCompile = function (sh) {
    sh.uniforms.uArc = arcU;
    sh.vertexShader = sh.vertexShader.replace("#include <common>", "#include <common>\nvarying vec3 vLocal;").replace("#include <begin_vertex>", "#include <begin_vertex>\nvLocal = position;");
    sh.fragmentShader = sh.fragmentShader.replace("#include <common>", "#include <common>\nvarying vec3 vLocal;\nuniform float uArc;").replace("void main() {", "void main() {\n  float ang = atan(vLocal.x, vLocal.y); if (ang < 0.0) ang += 6.2831853; if (ang > uArc) discard;");
  };
  var fill = new THREE.Mesh(new THREE.TorusGeometry(R, tube, 24, 128), mat); g.add(fill);
  var capG = new THREE.SphereGeometry(tube, 24, 16), a = new THREE.Mesh(capG, mat.clone()), b = new THREE.Mesh(capG, a.material);
  a.material.onBeforeCompile = function () {}; a.position.set(0, R, 0); g.add(a); g.add(b);
  g.userData.set = function (f) { var an = Math.max(0.0001, f) * Math.PI * 2; arcU.value = an; b.position.set(Math.sin(an) * R, Math.cos(an) * R, 0); a.visible = b.visible = f > 0.005; };
  g.userData.set(0);
  return g;
}
// A stepping stone on a path: a puck with rounded edges.
function stoneGeo() {
  if (GEO.stone) return GEO.stone;
  var R = 0.95, h = 0.36, e = 0.12, pts = [new THREE.Vector2(0, -h / 2)];
  for (var i = 0; i <= 8; i++) { var a = -Math.PI / 2 + i / 8 * Math.PI / 2; pts.push(new THREE.Vector2(R - e + Math.cos(a) * e, -h / 2 + e + Math.sin(a) * e)); }
  for (var j = 0; j <= 8; j++) { var b = j / 8 * Math.PI / 2; pts.push(new THREE.Vector2(R - e + Math.cos(b) * e, h / 2 - e + Math.sin(b) * e)); }
  pts.push(new THREE.Vector2(0, h / 2));
  return GEO.stone = new THREE.LatheGeometry(pts, 64);
}
// A soft glowing line, drawn along a curve as far as you ask.
function thread(points, color) {
  var curve = new THREE.CatmullRomCurve3(points.map(function (q) { return new V3(q[0], q[1], q[2]); }));
  var geo = new THREE.TubeGeometry(curve, 80, 0.035, 8, false), m = new THREE.Mesh(geo, glowMat(color[0], color[1], color[2]));
  var total = geo.index.count; m.userData.set = function (f) { geo.setDrawRange(0, Math.floor(total * clamp(f, 0, 1) / 6) * 6); m.visible = f > 0.01; };
  m.userData.set(0); return m;
}

// ---------- a scene: one chapter's objects ----------
var DIRS = { below: new V3(0, -6, -3), up: new V3(0, 6, -5), left: new V3(-10, 1, -2), right: new V3(10, 1, -2), top: new V3(0, 8, -2), none: new V3() };
function Scene(range, cloud, build) {
  this.g = new THREE.Group(); this.g.visible = false; this.items = []; this.range = range; this.cloud = cloud || [0, 5, -1];
  this.build = build; this.built = false; this.arrive = -1; this.act = null;
}
// p: where it rests. opt: r (rotation), s (scale), d (0..1, how late it comes), from ("below", "cloud", "left", ... or a point), hidden (until the sequence shows it), parent (another object).
Scene.prototype.add = function (o, p, opt) {
  opt = opt || {};
  var it = { o: o, p: new V3().fromArray(p), r: new THREE.Euler().fromArray(opt.r || [0, 0, 0]), s: opt.s || 1, d: opt.d || 0, fs: 0.5, ax: new V3(), ar: new V3(), as: 1, show: 1, show0: opt.hidden ? 0 : 1 };
  var f = opt.from || (opt.parent ? "none" : "below");
  if (Array.isArray(f)) it.from = new V3().fromArray(f);
  else if (f === "cloud") { it.from = new V3().fromArray(this.cloud); it.fs = 0.04; }
  else it.from = it.p.clone().add(DIRS[f]);
  if (f === "none") it.fs = 1;
  it.out = opt.parent ? it.p.clone() : it.p.clone().add(DIRS[opt.out || "up"]);
  it.fixed = !!opt.parent;
  (opt.parent || this.g).add(o); this.items.push(it); return it;
};
var P = new V3(), Q = new V3();
Scene.prototype.update = function (pT, t, still, ready) {
  var r0 = this.range[0], r1 = this.range[1], e = pT < r0 ? pT - r0 : pT > r1 ? pT - r1 : 0;
  if (Math.abs(e) >= 0.999 || (!this.built && !ready)) { this.g.visible = false; this.arrive = -1; return; }
  if (!this.built) { this.built = true; this.build(this); }
  this.g.visible = true;
  if (Math.abs(e) > 0.5) this.arrive = -1; else if (this.arrive < 0 && Math.abs(e) < 0.15) this.arrive = t;
  var a = still ? 99 : this.arrive < 0 ? 0 : t - this.arrive, q = clamp(pT - r0, 0, r1 - r0), i, it;
  for (i = 0; i < this.items.length; i++) { it = this.items[i]; it.ax.set(0, 0, 0); it.ar.set(0, 0, 0); it.as = 1; it.show = it.show0; }
  if (this.act) this.act(a, q, still ? 0 : t, still);
  this.g.position.y = still ? 0 : Math.sin(t * 0.55 + r0 * 1.7) * 0.07;
  for (i = 0; i < this.items.length; i++) {
    it = this.items[i];
    var kin = it.fixed ? 1 : e < 0 ? sm(0, 1, (1 + e - it.d * 0.4) / 0.6) : 1, kout = it.fixed ? 0 : e > 0 ? sm(0, 1, (e - it.d * 0.3) / 0.55) : 0;
    P.copy(it.p).add(it.ax);
    if (kin < 1) { Q.copy(P); P.lerpVectors(it.from, Q, back(kin)); }
    if (kout > 0) P.lerp(it.out, inC(kout));
    var sc = it.s * it.as * it.show * (it.fs + (1 - it.fs) * outC(kin)) * (1 - 0.8 * kout);
    it.o.position.copy(P);
    it.o.rotation.set(it.r.x + it.ar.x + (1 - kin) * 0.5 - kout * 0.3, it.r.y + it.ar.y - (1 - kin) * 0.7 + kout * 0.4, it.r.z + it.ar.z + (1 - kin) * 0.15);
    it.o.scale.setScalar(Math.max(1e-4, sc)); it.o.visible = sc > 0.003;
  }
};

// ---------- the home page ----------
function homeScenes(o) {
  var CL = o.clouds || [];
  return [
    new Scene([0, 0], CL[0], buildStorm),
    new Scene([1, 1], CL[1], buildCatch),
    new Scene([2, 3], CL[2], function (S) { buildWeek(S, WEEK_SCHOOL, true); }),
    new Scene([4, 4], CL[4], buildRead),
    new Scene([5, 5], CL[5], buildSpeak),
    new Scene([6, 6], CL[6], buildAnswer),
    new Scene([7, 7], CL[7], buildImprove),
    new Scene([8, 8], CL[8], buildLife),
    new Scene([9, 9], CL[9], buildYours)
  ];
}

// Your day, in pieces: the things a day throws at you, loose and turning among the cloud's blocks.
function buildStorm(S) {
  var P0 = [[-3.4, 2.7, 0.6], [2.8, 3.5, -1.2], [5.0, 0.7, 0.8], [-1.0, -0.2, 1.7], [1.2, -3.3, 0.3], [-4.6, -2.6, -0.6], [5.6, -2.9, -1.4], [1.6, 1.7, -2.4]];
  var things = [
    note("message-circle", C.green, "Priya", "Can you send the notes?", "now"),
    note("mail", C.sky, "Course office", "Assignment 3 is due Friday", "9:12"),
    note("calendar", C.peach, "Calendar", "Lecture moved to 3 pm", "8:40"),
    card({ w: 2.0, h: 3.4, r: 0.3, bg: "#0e2238", draw: function (p, st, W, H) {
      p.fill(p.lg(0, 0, 0, H, [[0, "#163a5c"], [1, "#0c1f33"]]));
      p.rect(0.2, 0.35, W - 0.4, 0.5, 0.12, "rgba(255,255,255,.14)"); p.text("Screenshot", 0.3, 0.68, 0.2, 600, "#fff");
      for (var i = 0; i < 4; i++) p.rect(0.2, 1.05 + i * 0.5, W - 0.4 - (i % 2) * 0.4, 0.3, 0.1, "rgba(255,255,255," + (0.1 + (i === 1) * 0.16) + ")");
      p.rect(0.2, H - 0.75, W - 0.4, 0.42, 0.21, C.gold); p.text("Pay 450", W / 2, H - 0.47, 0.19, 650, INK, "center");
    }}),
    card({ w: 2.2, h: 2.8, r: 0.22, draw: function (p, st, W, H) {
      p.rect(0.22, 0.25, 0.62, 0.62, 0.14, C.rose); p.icon("file-text", 0.33, 0.36, 0.4, "#fff", 2.3);
      p.text("Syllabus.pdf", 0.22, 1.2, 0.22, 650, INK, "left", W - 0.4);
      paperLines(p, 0.22, 1.45, W - 0.44, 5, 0.22);
    }}),
    note("bell", C.gold, "Reminder", "Pay the hostel fee", "Yesterday"),
    note("mic", C.mint, "Voice note", "Call the bank before 5", "0:12", { w: 4.8 }),
    note("message-circle", C.blue, "Project team", "Standup at 10?", "7:58", { w: 4.6 })
  ];
  var R = [[0.2, 0.5, -0.12], [-0.3, -0.4, 0.1], [0.15, -0.6, 0.18], [-0.2, 0.35, -0.08], [0.3, 0.2, 0.1], [-0.15, 0.7, -0.2], [0.25, -0.5, 0.15], [-0.35, 0.3, 0.05]];
  things.forEach(function (th, i) { S.add(th, P0[i], { r: R[i], s: [0.9, 0.85, 0.82, 0.95, 0.9, 0.8, 0.8, 0.78][i], d: i / 8 }); });
  S.act = function (a, q, t) {
    S.items.forEach(function (it, i) {
      it.ax.set(Math.sin(t * 0.5 + i * 1.7) * 0.35, Math.sin(t * 0.42 + i) * 0.3, Math.cos(t * 0.33 + i) * 0.3);
      it.ar.set(Math.sin(t * 0.3 + i) * 0.16, Math.sin(t * 0.25 + i * 2) * 0.28, Math.sin(t * 0.2 + i) * 0.08);
    });
  };
}

// It catches: a share, a screenshot and a sentence said out loud each arrive,
// wait for Keep, and only then go into the one place things are kept.
function buildCatch(S) {
  var IN = [1.4, -1.55, 0], items = [
    { icon: "share-2", c: C.green, from: "Shared from a chat", t: "Room change: Lab 2 is now B-204" },
    { icon: "image", c: C.sky, from: "Screenshot", t: "Fee receipt, 450, paid 4 Nov" },
    { icon: "mic", c: C.mint, from: "Said out loud", t: "Call the bank before 5" }
  ];
  var box = card({ w: 6.4, h: 6.3, r: 0.5, d: 0.2, draw: function (p, st, W, H) {
    p.rect(0.32, 0.32, 0.7, 0.7, 0.2, p.lg(0, 0.3, 0, 1, [[0, "#ffc95c"], [1, C.gold]])); p.icon("inbox", 0.47, 0.47, 0.4, "#fff", 2.3);
    p.text("Kept", 1.24, 0.82, 0.38, 650, INK);
    var n = st.n || 0; p.text(n ? n + (n === 1 ? " thing" : " things") : "Nothing yet", W - 0.34, 0.8, 0.24, 600, n ? C.green : INK2, "right");
    p.line(0.32, 1.3, W - 0.32, 1.3, RULE, 0.02);
    for (var i = 0; i < 3; i++) p.rect(0.3, 1.55 + i * 1.32, W - 0.6, 1.14, 0.3, "rgba(19,32,47,0.04)");
    p.text("Nothing is kept until you tap Keep.", W / 2, H - 0.34, 0.2, 500, INK2, "center");
  }});
  S.add(box, IN, { r: [0, -0.06, 0] });
  var cards = items.map(function (x, i) {
    return S.add(card({ w: 5.6, h: 1.12, r: 0.3, draw: function (p, st, W, H) {
      p.circle(0.55, H / 2, 0.33, p.lg(0, 0, 0, H, [[0, mix(x.c, "#ffffff", 0.15)], [1, x.c]])); p.icon(x.icon, 0.37, H / 2 - 0.18, 0.36, "#fff", 2.4);
      p.text(x.from, 1.08, 0.42, 0.19, 600, INK2); p.text(x.t, 1.08, 0.8, 0.26, 600, INK, "left", W - 1.3);
    }}), [IN[0], IN[1] + 0.98 - i * 1.32, 0.3], { hidden: true, r: [0, -0.06, 0] });
  });
  var keep = S.add(pill("Keep", C.gold, INK), [-3.3, 1.55, 1.4], { hidden: true });
  var REV = new V3(-3.0, 3.0, 1.3), SRC = [new V3(-8.5, 4.5, 0), new V3(-8.5, 0.5, 1), new V3(-8, -4, 0)];
  var count = -1;
  S.act = function (a) {
    var n = 0;
    cards.forEach(function (it, i) {
      var t0 = 0.3 + i * 2.1, kin = spring(a - t0), kept = spring((a - (t0 + 1.25)) * 1.1);
      if (a < t0) return;
      it.show = 1; if (a > t0 + 1.6) n = i + 1;
      // in from its app, to the review spot, then down into its row once Keep is tapped
      var rx = REV.x - it.p.x, ry = REV.y - it.p.y, rz = REV.z - it.p.z;
      var sx = SRC[i].x - it.p.x, sy = SRC[i].y - it.p.y, sz = SRC[i].z - it.p.z;
      var hx = sx + (rx - sx) * kin, hy = sy + (ry - sy) * kin, hz = sz + (rz - sz) * kin;
      it.ax.set(hx * (1 - kept), hy * (1 - kept) + Math.sin(Math.PI * clamp(kept, 0, 1)) * 0.6, hz * (1 - kept));
      it.ar.set(0, (1 - kin) * -0.6 + (1 - kept) * 0.08, (1 - kin) * 0.2);
      it.as = 1 + (1 - kept) * 0.06;
    });
    var cur = Math.floor((a - 0.3) / 2.1), lt = a - 0.3 - cur * 2.1;
    if (cur >= 0 && cur < 3 && lt > 0.5 && lt < 1.45) { keep.show = spring(lt - 0.5) * (lt > 1.25 ? 1 - sm(1.25, 1.45, lt) : 1); keep.as = lt > 1.0 && lt < 1.2 ? 0.88 : 1; }
    if (n !== count) { count = n; redraw(box, { n: n }); }
  };
}

// It plans and it keeps up: a week around fixed classes, what's due placed
// in the gaps, one thing next; then the 2 pm runs late and the rest moves.
var WEEK_SCHOOL = {
  title: "This week", today: 2, next: ["Next: Gym, 9:00", "Next: Problem set, 4:00"],
  ev: [
    { d: 0, h: 0, t: "Stats lecture", time: "9:00", fixed: 1 }, { d: 0, h: 2, t: "Essay draft", time: "11:00 · 45 min", c: C.gold }, { d: 0, h: 4, t: "Seminar", time: "1:00", fixed: 1 },
    { d: 1, h: 1, t: "Team sync", time: "10:00", fixed: 1 }, { d: 1, h: 3, t: "Read ch. 4", time: "12:00", c: C.green }, { d: 1, h: 5, t: "1:1 with Dev", time: "2:00", fixed: 1 },
    { d: 2, h: 0, t: "Gym", time: "9:00", c: C.mint }, { d: 2, h: 1, n: 2, t: "Lab", time: "10:00 – 12:00", fixed: 1 }, { d: 2, h: 5, t: "Project review", time: "2:00", fixed: 1, id: "review" },
    { d: 2, h: 6, t: "Problem set", time: "3:00", c: C.peach, id: "pset" }, { d: 2, h: 7, t: "Call the bank", time: "4:00", c: C.gold, id: "bank" },
    { d: 3, h: 0, t: "Stats lecture", time: "9:00", fixed: 1 }, { d: 3, h: 2, t: "Revise notes", time: "11:00", c: C.sky },
    { d: 4, h: 1, n: 2, t: "Lab", time: "10:00 – 12:00", fixed: 1 }, { d: 4, h: 6, t: "Groceries", time: "3:00", c: C.butter }
  ]
};
var WEEK_WORK = {
  title: "This week", today: 2, next: ["Next: Write the spec, 11:00"],
  ev: [
    { d: 0, h: 0, t: "Standup", time: "9:00", fixed: 1 }, { d: 0, h: 2, n: 2, t: "Write the spec", time: "11:00 · deep work", c: C.gold }, { d: 0, h: 5, t: "Design review", time: "2:00", fixed: 1 },
    { d: 1, h: 0, t: "Standup", time: "9:00", fixed: 1 }, { d: 1, h: 3, t: "Fix the login bug", time: "12:00", c: C.peach }, { d: 1, h: 6, t: "1:1 with Sam", time: "3:00", fixed: 1 },
    { d: 2, h: 0, t: "Standup", time: "9:00", fixed: 1 }, { d: 2, h: 2, t: "Write the spec", time: "11:00", c: C.gold }, { d: 2, h: 4, t: "Planning", time: "1:00", fixed: 1 }, { d: 2, h: 6, t: "Reply to Sam", time: "3:00", c: C.sky },
    { d: 3, h: 1, n: 2, t: "Deep work", time: "10:00 – 12:00", c: C.green }, { d: 3, h: 5, t: "Customer call", time: "2:00", fixed: 1 },
    { d: 4, h: 0, t: "Standup", time: "9:00", fixed: 1 }, { d: 4, h: 4, t: "Expenses", time: "1:00", c: C.mint }
  ]
};
var DAYS = ["Mon 11", "Tue 12", "Wed 13", "Thu 14", "Fri 15"], HOURS = ["9", "10", "11", "12", "1", "2", "3", "4"];
function buildWeek(S, W8, keeps) {
  var BW = 12.6, BH = 8.4, B = [0.2, -0.6, 0], fw = BW - 0.1, fh = BH - 0.1, gx = 1.05, gy = 1.62, colW = (fw - gx - 0.25) / 5, rowH = (fh - gy - 0.22) / 8;
  var board = card({ w: BW, h: BH, r: 0.5, d: 0.16, draw: function (p, st, W, H) {
    p.text(W8.title, 0.42, 0.72, 0.38, 650, INK);
    p.text("Fixed stays fixed. What's due goes in the gaps.", W - 0.42, 0.7, 0.21, 500, INK2, "right");
    p.rect(gx + W8.today * colW + 0.03, gy - 0.58, colW - 0.06, H - gy + 0.4, 0.2, "rgba(61,157,242,0.08)");
    DAYS.forEach(function (dn, d) { var on = d === W8.today; p.text(dn, gx + (d + 0.5) * colW, gy - 0.2, 0.22, on ? 700 : 600, on ? C.blue : INK2, "center"); });
    for (var h = 0; h < 8; h++) { var y = gy + h * rowH; p.line(gx, y, W - 0.25, y, RULE, 0.016); p.text(HOURS[h], gx - 0.18, y + 0.24, 0.18, 500, INK2, "right"); }
    for (var d = 1; d < 5; d++) p.line(gx + d * colW, gy, gx + d * colW, H - 0.22, "rgba(19,32,47,0.05)", 0.014);
  }});
  S.add(board, B, { r: [0, -0.04, 0] });
  var z = 0.08 + 0.1 + 0.08, ev = {};
  function at(d, h, n) { return [B[0] - fw / 2 + gx + (d + 0.5) * colW, B[1] + fh / 2 - gy - (h + (n || 1) / 2) * rowH, z]; }
  function evCard(e, txt) {
    var w = colW - 0.12, hh = (e.n || 1) * rowH - 0.09, bg = e.fixed ? C.slate : e.late ? mix(C.warm, "#ffffff", 0.78) : mix(e.c, "#ffffff", 0.8);
    return card({ w: w, h: hh, r: 0.14, d: 0.09, b: 0.035, bg: bg, draw: function (p, st, W, H) {
      if (!e.fixed) p.rect(0, 0, 0.08, H, 0, e.late ? C.warm : e.c);
      p.text(st.t || e.t, 0.2, 0.34, 0.22, 650, e.fixed ? "#fff" : INK, "left", W - 0.28);
      p.text(st.time || txt || e.time, 0.2, 0.6, 0.17, 500, e.fixed ? "rgba(255,255,255,0.72)" : INK2, "left", W - 0.28);
    }});
  }
  var tasks = [];
  W8.ev.forEach(function (e, i) {
    var it = S.add(evCard(e), at(e.d, e.h, e.n), { parent: null, from: e.fixed ? "below" : "cloud", d: e.fixed ? (e.d * 0.1 + e.h * 0.03) : 0.6, hidden: !e.fixed });
    it.e = e; if (e.id) ev[e.id] = it; if (!e.fixed) tasks.push(it);
  });
  var next = S.add(chip("arrow-right", C.blue, W8.next[0], { fit: W8.next }), [-3.4, 4.4, 0.5], { hidden: true });
  var late, toast, told;
  if (keeps) {
    late = S.add(evCard({ t: "Running late", time: "till 4:00", late: 1 }), at(2, 5), { hidden: true });
    late.p.z = z - 0.06;
    toast = S.add(chip("repeat", C.sky, "Call the bank moved to Thursday"), [2.8, -5.5, 0.9], { hidden: true });
    told = S.add(chip("send", C.green, "Told Riya: free at 4"), [-3.5, -5.5, 0.9], { hidden: true });
  }
  var last = { next: 0, pset: 0 }, arr3 = -1, clock = 0;
  S.act = function (a, q, t, still) {
    clock = t;
    tasks.forEach(function (it, j) {
      var t0 = 0.45 + j * 0.24, k = still ? 1 : spring(a - t0);
      it.show = a > t0 || still ? 1 : 0;
      var c = new V3().fromArray(S.cloud).sub(it.p).multiplyScalar(1 - k);
      it.ax.copy(c); it.ax.y += Math.sin(Math.PI * clamp(k, 0, 1)) * 0.8; it.as = 0.35 + 0.65 * clamp(k, 0, 1.2);
    });
    next.show = still ? 1 : spring(a - (0.6 + tasks.length * 0.24));
    if (!keeps) return;
    // the 2 pm runs late: an hour slides out under it, what came after moves down, what can wait goes to tomorrow
    var k = sm(0.05, 0.75, q);
    late.show = k > 0.01 ? 1 : 0; late.ax.y = -rowH * k;
    ev.pset.ax.y = -rowH * sm(0.25, 0.85, q);
    var kb = sm(0.35, 0.95, q); ev.bank.ax.x = colW * kb; ev.bank.ax.y = Math.sin(Math.PI * kb) * 1.1; ev.bank.ax.z = Math.sin(Math.PI * kb) * 0.8;
    var st = q > 0.5 ? 1 : 0;
    if (st !== last.next) { last.next = st; redraw(next.o, { text: W8.next[st] }); redraw(ev.pset.o, { time: st ? "4:00" : "3:00" }); }
    if (q > 0.85 && arr3 < 0) arr3 = clock; if (q < 0.5) arr3 = -1;
    var a3 = still ? 99 : arr3 < 0 ? -1 : clock - arr3;
    toast.show = q > 0.85 ? (still ? 1 : spring(a3 - 0.3)) : 0;
    told.show = q > 0.85 ? (still ? 1 : spring(a3 - 1.1)) : 0;
  };
}

// It reads it for you: a photo of a notice; a line of light reads it, the date,
// the room and the amount light up and lift out, ready to plan with.
function buildRead(S) {
  var NP = [-2.5, -0.2, 0], NW = 5.0, NH = 6.9, fw = NW - 0.1, fh = NH - 0.1;
  var lines = [{ y: 2.1, t: "Thursday 14 Nov, 10:00 am" }, { y: 2.66, t: "Hall B, second floor" }, { y: 5.3, t: "Exam fee 450, pay by 10 Nov." }];
  var notice = card({ w: NW, h: NH, r: 0.22, bg: "#fbf7ee", draw: function (p, st, W, H) {
    p.text("Department of Physics", 0.42, 0.66, 0.2, 600, INK2);
    p.text("Mid-semester exam", 0.42, 1.34, 0.44, 700, INK);
    lines.forEach(function (l, i) { if (i < 2) p.text(l.t, 0.42, l.y, 0.29, 600, INK); });
    p.text("Bring your college ID.", 0.42, 3.22, 0.25, 500, INK2);
    paperLines(p, 0.42, 3.7, W - 0.84, 5, 0.27);
    p.text(lines[2].t, 0.42, lines[2].y, 0.27, 600, INK);
    p.line(0.42, 5.9, 2.2, 5.9, "rgba(19,32,47,0.25)", 0.02); p.text("Office of the Dean", 0.42, 6.22, 0.18, 500, INK2);
  }});
  var nIt = S.add(notice, NP, { r: [0, 0.14, -0.03] });
  // the highlights and the line of light are part of the notice
  var hl = lines.map(function (l, i) {
    var tw = measure(l.t, i < 2 ? 0.29 : 0.27, 600) + 0.2;
    var m = new THREE.Mesh(new THREE.PlaneGeometry(1, 0.46), new THREE.MeshBasicMaterial({ color: C.gold, transparent: true, opacity: 0.34, depthWrite: false }));
    m.position.set(-fw / 2 + 0.32 + tw / 2, fh / 2 - l.y + 0.1, notice.userData.front + 0.008); m.scale.x = 0.001; m.userData.w = tw; m.userData.y = l.y;
    notice.add(m); return m;
  });
  var bc = document.createElement("canvas"); bc.width = 8; bc.height = 128; var bg = bc.getContext("2d"), gr = bg.createLinearGradient(0, 0, 0, 128);
  gr.addColorStop(0, "rgba(120,220,255,0)"); gr.addColorStop(0.86, "rgba(120,220,255,0.35)"); gr.addColorStop(0.97, "rgba(220,250,255,1)"); gr.addColorStop(1, "rgba(220,250,255,0)");
  bg.fillStyle = gr; bg.fillRect(0, 0, 8, 128);
  var beamTex = new THREE.CanvasTexture(bc);
  var beam = new THREE.Mesh(new THREE.PlaneGeometry(NW + 0.3, 1.1), new THREE.MeshBasicMaterial({ map: beamTex, color: new THREE.Color(1.6, 1.9, 2.2), transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, toneMapped: false }));
  beam.position.z = notice.userData.front + 0.03; notice.add(beam);
  var chips = [chip("calendar", C.sky, "Thu 14 Nov, 10:00"), chip("map-pin", C.peach, "Hall B, second floor"), chip("wallet", C.gold, "Fee 450, due 10 Nov")];
  var cIt = chips.map(function (c, i) { var w = c.userData.w; return S.add(c, [1.3 + w / 2, 1.5 - i * 1.25, 0.9], { hidden: true }); });
  var where = S.add(chip("smartphone", C.slate, "Read on your phone", { bg: C.ice }), [1.3 + 1.9, -2.6, 0.6], { hidden: true });
  where.p.x = 1.3 + where.o.userData.w / 2;
  S.act = function (a, q, t, still) {
    var sweep = still ? 2 : clamp((a - 0.5) / 2.0, 0, 1.08), by = 0.4 + sweep * (fh - 0.2);
    beam.position.y = fh / 2 - by + 0.5; beam.visible = !still && sweep > 0 && sweep < 1.06;
    beam.material.opacity = sm(0, 0.06, sweep) * (1 - sm(0.96, 1.06, sweep));
    hl.forEach(function (m, i) {
      var pass = 0.5 + (m.userData.y - 0.4) / (fh - 0.2) * 2.0, k = still ? 1 : spring((a - pass) * 1.2);
      m.scale.x = Math.max(0.001, m.userData.w * clamp(k, 0, 1.1));
      var c = cIt[i], kc = still ? 1 : spring(a - pass - 0.35);
      c.show = still || a > pass + 0.35 ? 1 : 0;
      // out of the line it was read from, to its place
      var sx = NP[0] - fw / 2 + 0.3 + m.userData.w / 2 - c.p.x, sy = NP[1] + fh / 2 - m.userData.y + 0.1 - c.p.y;
      c.ax.set(sx * (1 - kc), sy * (1 - kc) + Math.sin(Math.PI * clamp(kc, 0, 1)) * 0.5, -0.6 * (1 - kc)); c.as = 0.5 + 0.5 * clamp(kc, 0, 1.1);
    });
    where.show = still ? 1 : spring(a - 3.4);
    nIt.ar.y = still ? 0 : Math.sin(t * 0.3) * 0.03;
  };
}

// It speaks up at the right time: the morning brief, a reminder you answer
// from the notification, the evening look back; a bell rings for each.
function buildSpeak(S) {
  var PP = [-1.9, -0.4, 0], TIMES = [["7:29", 0], ["7:30", 0], ["9:50", 1], ["21:00", 2]];
  var ph = phone({ screen: function (p, st, W, H) {
    var k = st.phase || 0;
    return k === 2 ? p.lg(0, 0, 0, H, [[0, "#060d1c"], [1, "#0f2742"]]) : k === 1 ? p.lg(0, 0, 0, H, [[0, "#1d5f8f"], [1, "#2a9d8f"]]) : p.lg(0, 0, 0, H, [[0, "#244a77"], [0.6, "#d98c5f"], [1, "#f2c27a"]]);
  }, paint: function (p, st, W, H) {
    p.text("Wednesday 13 November", W / 2, 1.28, 0.22, 600, "rgba(255,255,255,0.86)", "center");
    p.text(st.time || "7:29", W / 2, 2.42, 1.08, 600, "#ffffff", "center", 0, -0.04);
  }});
  S.add(ph, PP, { r: [0, 0.16, 0] });
  var notes = [
    note("sun", C.gold, "Morning brief", "3 things today. First: Gym at 9.", "7:30", { w: 4.15 }),
    note("bell", C.peach, "Reminder", "Stats lecture in 10 min, B-204", "9:50", { w: 4.15, h: 1.86, btns: ["Done", "Snooze"] }),
    note("moon", C.blue, "Your day", "5 of 6 done. Tomorrow starts at 9.", "21:00", { w: 4.15 })
  ];
  var front = ph.userData.front + 0.1, AT = [0.6, 2.2, 3.9], HS = [1.32, 1.86, 1.32];
  var nIt = notes.map(function (n, i) { return S.add(n, [0, 0, front], { parent: ph, hidden: true }); });
  var bl = bell(), bIt = S.add(bl, [3.5, 3.0, 0.6], { s: 1.25, d: 0.3 });
  var waves = [0, 1].map(function (i) {
    var m = new THREE.Mesh(new THREE.TorusGeometry(1.0, 0.035, 8, 48, 1.1), glowMat(1.8, 1.4, 0.6, { transparent: true, depthWrite: false, blending: THREE.AdditiveBlending }));
    m.rotation.z = i ? Math.PI - 0.55 : -0.55; m.position.y = -0.7; bl.add(m); return m;
  });
  var shown = -1;
  S.act = function (a, q, t, still) {
    var idx = still ? 3 : a < AT[0] ? 0 : a < AT[1] ? 1 : a < AT[2] ? 2 : 3;
    if (idx !== shown) { shown = idx; redraw(ph, { time: TIMES[idx][0], phase: TIMES[idx][1] }); }
    var sw = 0;
    nIt.forEach(function (it, i) {
      var k = still ? 1 : spring(a - AT[i]); it.show = clamp(k * 1.2, 0, 1.05);
      var y = 1.25 - HS[i] / 2, j;
      for (j = i + 1; j < 3; j++) y -= (still ? 1 : spring(a - AT[j])) * (HS[j] + 0.12);
      it.ax.set(0, y + (1 - clamp(k, 0, 1)) * 1.6, 0);
      var dt = a - AT[i]; if (!still && dt > 0 && dt < 3) sw += Math.exp(-2.6 * dt) * Math.sin(dt * 13) * 0.42;
    });
    // answering from the notification
    var pressed = still || a > AT[1] + 1.0 ? 0 : -1;
    if (nIt[1].o.userData.p !== pressed) { nIt[1].o.userData.p = pressed; redraw(nIt[1].o, { pressed: pressed }); }
    bIt.ar.z = sw; bl.userData.clap.position.x = -sw * 0.35;
    waves.forEach(function (m, i) { var last = AT.filter(function (x) { return a > x; }).pop(), dt = last == null ? 9 : a - last, k = clamp(dt / 1.1, 0, 1); m.scale.setScalar(0.8 + k * 0.9); m.material.opacity = still ? 0 : (1 - k) * (dt < 1.1 ? 1 : 0); m.visible = m.material.opacity > 0.01; });
  };
}

// It answers from what you kept: a question in plain words, the answer and
// where it came from, and the sentence made a reminder in one tap.
function buildAnswer(S) {
  var PN = [0.4, -0.4, 0], PW = 7.6, PH = 7.4;
  var panel = card({ w: PW, h: PH, r: 0.55, d: 0.18, draw: function (p, st, W, H) {
    p.rect(0.34, 0.34, 0.7, 0.7, 0.2, p.lg(0, 0.3, 0, 1, [[0, "#ffd36e"], [1, C.gold]])); p.icon("sparkles", 0.49, 0.49, 0.4, "#fff", 2.3);
    p.text("Ask Saekhi", 1.26, 0.84, 0.36, 650, INK); p.text("from your notes, on your phone", W - 0.36, 0.82, 0.2, 500, INK2, "right");
    p.line(0.34, 1.32, W - 0.34, 1.32, RULE, 0.02);
    p.rect(0.34, H - 1.0, W - 0.68, 0.66, 0.33, "rgba(19,32,47,0.05)"); p.text("Ask about your day", 0.7, H - 0.58, 0.23, 500, INK2); p.icon("mic", W - 0.98, H - 0.88, 0.42, INK2, 2);
  }});
  S.add(panel, PN, { r: [0, -0.08, 0] });
  var Z = 0.36;
  var qb = S.add(card({ w: 5.5, h: 0.96, r: 0.42, bg: C.blue, draw: function (p, st, W, H) { p.text("When is the chem lab report due?", W / 2, H / 2 + 0.1, 0.27, 600, "#fff", "center"); } }), [PN[0] + PW / 2 - 0.36 - 2.75, 1.15, Z], { hidden: true });
  var dots = new THREE.Group(), dotB = card({ w: 1.15, h: 0.62, r: 0.31 }); dots.add(dotB);
  var dm = [0, 1, 2].map(function (i) { var m = new THREE.Mesh(new THREE.SphereGeometry(0.08, 20, 12), new THREE.MeshStandardMaterial({ color: "#8796a8", roughness: 0.5 })); m.position.set(-0.26 + i * 0.26, 0, 0.12); dots.add(m); return m; });
  var dIt = S.add(dots, [PN[0] - PW / 2 + 0.36 + 0.58, 0.12, Z], { hidden: true });
  var ans = card({ w: 6.3, h: 2.72, r: 0.42, draw: function (p, st, W, H) {
    p.text("Friday, 5 pm.", 0.34, 0.7, 0.44, 700, INK);
    p.text("From your photo of the lab handout, kept 12 Oct.", 0.34, 1.12, 0.21, 500, INK2, "left", W - 0.6);
    p.rect(0.34, 1.5, 2.7, 0.66, 0.2, C.ice); p.icon("image", 0.48, 1.62, 0.42, C.blue, 2); p.text("Lab handout.jpg", 1.02, 1.92, 0.21, 600, INK);
    var on = st.on; p.rect(W - 2.44, 1.5, 2.1, 0.66, 0.33, on ? C.green : C.gold);
    p.icon(on ? "check" : "bell", W - 2.26, 1.62, 0.42, on ? "#fff" : INK, 2.3); p.text(on ? "Reminder set" : "Remind me", W - 1.29, 1.93, 0.22, 650, on ? "#fff" : INK, "center");
  }});
  var aIt = S.add(ans, [PN[0] - PW / 2 + 0.36 + 3.15, -1.4, Z], { hidden: true });
  var src = card({ w: 2.3, h: 2.9, r: 0.18, bg: "#fbf7ee", draw: function (p, st, W, H) { p.rect(0.2, 0.22, W - 0.4, 0.34, 0.08, "rgba(61,157,242,0.25)"); p.text("Lab handout", 0.22, 0.86, 0.2, 650, INK); paperLines(p, 0.22, 1.1, W - 0.44, 6, 0.24); p.rect(0.2, 2.15, 1.3, 0.24, 0.06, "rgba(242,174,46,0.5)"); } });
  var sIt = S.add(src, [-5.6, -2.7, -0.4], { r: [0, 0.32, -0.08], hidden: true });
  var th = thread([[-1.3, -2.3, Z + 0.15], [-2.4, -3.3, Z + 0.3], [-3.6, -3.2, 0.2], [-4.4, -2.8, -0.2]], [1.9, 1.5, 0.7]);
  S.add(th, [0, 0, 0], { d: 0.5 });
  var rem = S.add(chip("bell", C.gold, "Reminder: Thursday 6 pm, lab report"), [1.2, -4.75, 0.9], { hidden: true });
  var on = -1;
  S.act = function (a, q, t, still) {
    qb.show = still ? 1 : spring(a - 0.3); qb.ax.x = (1 - clamp(qb.show, 0, 1)) * 1.2;
    var typing = !still && a > 0.9 && a < 1.9; dIt.show = typing ? spring(a - 0.9) : 0;
    dm.forEach(function (m, i) { m.position.y = typing ? Math.max(0, Math.sin(a * 9 - i * 0.9)) * 0.1 : 0; });
    aIt.show = still ? 1 : spring(a - 1.9); aIt.ax.y = (1 - clamp(aIt.show, 0, 1)) * -0.6;
    sIt.show = still ? 1 : spring(a - 2.6); th.userData.set(still ? 1 : sm(2.7, 3.3, a));
    var o2 = still || a > 3.5 ? 1 : 0; if (o2 !== on) { on = o2; redraw(ans, { on: !!o2 }); }
    rem.show = still ? 1 : spring(a - 3.75);
  };
}

// It helps you improve: a roadmap for your field, a step at a time, the next
// step lit; what you learned comes back just before you'd forget it.
function buildImprove(S) {
  var stones = [[-5.4, -3.6, 0], [-2.9, -2.3, 0.5], [-0.4, -1.0, 0], [2.1, 0.3, 0.5], [4.6, 1.6, 0]], names = ["Arithmetic", "Algebra", "Data sufficiency", "Timed sets", "Mock test"];
  var gold = new THREE.MeshPhysicalMaterial({ color: C.gold, roughness: 0.3, clearcoat: 0.8, emissive: "#ffb43a", emissiveIntensity: 0.2 });
  var future = new THREE.MeshPhysicalMaterial({ color: "#ffffff", roughness: 0.25, clearcoat: 0.8, transparent: true, opacity: 0.55, depthWrite: false });
  var sIt = stones.map(function (s, i) {
    var m = new THREE.Mesh(stoneGeo(), i < 2 ? bodyMat(C.green) : i === 2 ? gold : future);
    return S.add(m, s, { r: [0.42, 0, 0], d: i * 0.12 });
  });
  var labels = names.map(function (n, i) {
    var c = i < 2 ? chip("check", C.green, n) : i === 2 ? chip("target", C.gold, n) : chip(null, null, n, { bg: "#eef3fa", ink: INK2 });
    return S.add(c, [stones[i][0], stones[i][1] + 1.05, stones[i][2] + 0.2], { d: i * 0.12 + 0.1 });
  });
  var orb = new THREE.Mesh(new THREE.SphereGeometry(0.26, 32, 16), glowMat(2.4, 2.0, 1.2)), oIt = S.add(orb, [stones[2][0], stones[2][1] + 0.48, stones[2][2]], { hidden: true });
  var pulse = new THREE.Mesh(new THREE.TorusGeometry(1.0, 0.03, 8, 64), glowMat(2.0, 1.6, 0.7, { transparent: true, depthWrite: false, blending: THREE.AdditiveBlending }));
  var pIt = S.add(pulse, [stones[2][0], stones[2][1] + 0.05, stones[2][2]], { r: [Math.PI / 2 + 0.42, 0, 0], hidden: true });
  var review = card({ w: 4.7, h: 2.5, r: 0.4, draw: function (p, st, W, H) {
    p.text("3 to review today", 0.32, 0.6, 0.3, 650, INK); p.text("Each comes back just before you'd forget it.", 0.32, 0.94, 0.19, 500, INK2, "left", W - 0.6);
    var x0 = 0.34, x1 = W - 0.34, y0 = 1.25, y1 = H - 0.28, pts = [], reviews = [0.22, 0.5, 0.82];
    p.line(x0, y1, x1, y1, RULE, 0.02);
    var v = 1, last = 0;
    for (var i = 0; i <= 80; i++) {
      var u = i / 80, gap = 1 + reviews.filter(function (r) { return r <= u; }).length * 1.4;
      if (reviews.some(function (r) { return u >= r && last < r; })) v = 1; else v *= Math.exp(-(1 / 80) * 6 / gap);
      last = u; pts.push([x0 + u * (x1 - x0), y1 - v * (y1 - y0)]);
    }
    p.poly(pts, C.green, 0.045);
    reviews.forEach(function (r) { p.circle(x0 + r * (x1 - x0), y0, 0.08, C.green); });
  }});
  var rIt = S.add(review, [3.7, -3.0, 1.0], { hidden: true });
  var goal = S.add(chip("calendar-clock", C.sky, "This week: 4 h, sized to your free time"), [-2.8, 3.5, 0.6], { hidden: true });
  S.act = function (a, q, t, still) {
    // the marker steps from what you finished to what's next
    var k = still ? 1 : sm(0.6, 1.3, a), from = stones[1], to = stones[2];
    oIt.show = still || a > 0.5 ? 1 : 0;
    oIt.ax.set((from[0] - to[0]) * (1 - k), (from[1] - to[1]) * (1 - k) + Math.sin(Math.PI * k) * 1.2 + (still ? 0 : Math.sin(t * 2.2) * 0.06), (from[2] - to[2]) * (1 - k));
    var pk = still ? 0.4 : ((a - 1.3) % 1.6) / 1.6; pIt.show = !still && a > 1.3 ? 1 : 0; pIt.as = 0.9 + pk * 0.9; pulse.material.opacity = 1 - pk;
    gold.emissiveIntensity = 0.2 + (still ? 0.2 : (0.5 + 0.5 * Math.sin(t * 2.4)) * 0.35) * sm(1.1, 1.5, a + (still ? 9 : 0));
    rIt.show = still ? 1 : spring(a - 1.6);
    goal.show = still ? 1 : spring(a - 2.2);
  };
}

// It looks after the rest: what you spent, the water you drank, the run your watch counted.
function buildLife(S) {
  var spend = card({ w: 4.6, h: 4.1, r: 0.45, d: 0.16, draw: function (p, st, W, H) {
    p.rect(0.3, 0.3, 0.64, 0.64, 0.18, p.lg(0, 0.3, 0, 1, [[0, "#ffd36e"], [1, C.gold]])); p.icon("wallet", 0.42, 0.42, 0.4, "#fff", 2.3);
    p.text("Spent today", 1.12, 0.74, 0.27, 650, INK);
    p.text(String(st.amt == null ? 420 : st.amt), 0.32, 1.72, 0.72, 650, INK, "left", 0, -0.03);
    p.text("Lunch 120  ·  Books 300", 0.32, 2.14, 0.2, 500, INK2);
    ["M", "T", "W", "T", "F"].forEach(function (d, i) { p.text(d, 0.62 + i * 0.84, H - 0.22, 0.17, 600, i === 2 ? INK : INK2, "center"); });
  }});
  var SP = [-4.5, 0.3, 0];
  S.add(spend, SP, { r: [0, 0.18, 0] });
  var hs = [0.55, 0.85, 1.05, 0.4, 0.7], barG = new RoundedBoxGeometry(0.42, 1, 0.3, 3, 0.07);
  barG.translate(0, 0.5, 0);
  var bars = hs.map(function (h, i) {
    var holder = new THREE.Group(), m = new THREE.Mesh(barG, bodyMat(i === 2 ? C.gold : mix(C.gold, "#ffffff", 0.55)));
    holder.add(m); m.scale.y = 0.001;
    var it = S.add(holder, [-4.5 / 2 + 0.62 + i * 0.84, -4.0 / 2 + 0.5, 0.3], { parent: spend, hidden: true });
    it.m = m; it.h = h; return it;
  });
  // water: a glass, the water in it rising a glass at a time
  var glass = new THREE.Group(), prof = [];
  [[0.0, 0.0], [0.74, 0.0], [0.8, 0.06], [0.96, 2.6], [0.9, 2.6], [0.74, 0.12], [0.0, 0.12]].forEach(function (q) { prof.push(new THREE.Vector2(q[0], q[1])); });
  var gm = new THREE.Mesh(new THREE.LatheGeometry(prof, 64), new THREE.MeshPhysicalMaterial({ color: "#eaf6ff", roughness: 0.04, metalness: 0, transparent: true, opacity: 0.3, clearcoat: 1, clearcoatRoughness: 0.03, envMapIntensity: 1.8, depthWrite: false, side: THREE.DoubleSide }));
  gm.renderOrder = 2; glass.add(gm);
  var wg = new THREE.CylinderGeometry(1, 0.94, 1, 64); wg.translate(0, 0.5, 0);
  var water = new THREE.Mesh(wg, new THREE.MeshPhysicalMaterial({ color: "#3ea6ff", roughness: 0.08, transparent: true, opacity: 0.78, clearcoat: 1, emissive: "#1f7fd6", emissiveIntensity: 0.25 }));
  water.position.y = 0.12; glass.add(water);
  S.add(glass, [0.3, -1.55, 0.6], { s: 1.15, d: 0.15 });
  var wchip = S.add(chip("droplet", C.sky, "5 of 8 glasses"), [0.3, -2.75, 1.2], { d: 0.2 });
  var plus = S.add(pill("+1", C.sky), [1.95, 0.3, 1.4], { hidden: true });
  var rg = ring(1.4, 0.26, C.green), rIt = S.add(rg, [4.4, 0.85, 0.2], { d: 0.25 });
  var rcard = S.add(card({ w: 3.9, h: 1.32, r: 0.36, draw: function (p, st, W, H) {
    p.circle(0.6, H / 2, 0.36, p.lg(0, 0, 0, H, [[0, "#5fd39c"], [1, C.green]])); p.icon("dumbbell", 0.4, H / 2 - 0.2, 0.4, "#fff", 2.3);
    p.text("Run, 32 min", 1.14, 0.56, 0.27, 650, INK); p.text("From your watch, counted", 1.14, 0.9, 0.19, 500, INK2);
  }}), [4.4, -1.55, 0.7], { d: 0.3 });
  var lastN = -1, lastAmt = -1;
  S.act = function (a, q, t, still) {
    bars.forEach(function (b, i) { var k = still ? 1 : spring(a - 0.3 - i * 0.1); b.show = k > 0.001 ? 1 : 0; b.m.scale.y = Math.max(0.001, b.h * k); });
    var amt = still ? 420 : Math.round(420 * sm(0.2, 1.2, a) / 10) * 10; if (amt !== lastAmt) { lastAmt = amt; redraw(spend, { amt: amt }); }
    var f1 = still ? 1 : sm(0.4, 1.3, a), f2 = still ? 1 : spring(a - 1.9), fill = (4 * f1 + clamp(f2, 0, 1.1)) / 8;
    var wh = Math.max(0.001, fill * 2.3), wr = (0.74 + 0.16 * wh / 2.48) * 0.97; water.scale.set(wr, wh, wr); water.visible = fill > 0.01;
    var n = still || a > 1.9 ? 5 : 4; if (n !== lastN) { lastN = n; redraw(wchip.o, { text: n + " of 8 glasses" }); }
    plus.show = still ? 0 : (a > 1.3 && a < 2.4 ? spring(a - 1.3) * (1 - sm(2.1, 2.4, a)) : 0); plus.as = a > 1.75 && a < 1.95 ? 0.86 : 1;
    rg.userData.set(still ? 0.78 : 0.78 * clamp(spring((a - 0.6) * 0.8), 0, 1.04));
    rIt.ar.z = 0; rIt.ar.y = still ? 0 : Math.sin(t * 0.4) * 0.12;
  };
}

// It stays yours: a phone that keeps it all, every signal off until you turn
// one on, the lock that clicks shut, no account, no connection needed.
function buildYours(S, opt) {
  opt = opt || {};
  var rows = ["Calendar", "Messages", "Location", "Sleep", "Screen time"], PP = opt.at || [-1.3, -0.3, 0];
  var ph = phone({ screen: function (p, st, W, H) { return p.lg(0, 0, 0, H, [[0, "#0d2440"], [1, "#123b60"]]); }, paint: function (p, st, W, H) {
    p.icon("shield-check", 0.42, 1.0, 0.48, "#7fe0b8", 2.2);
    p.text("On this phone", 1.04, 1.38, 0.36, 650, "#fff");
    p.text("Every signal starts off.", 0.42, 1.9, 0.22, 500, "rgba(255,255,255,0.7)");
    rows.forEach(function (r, i) { var y = 2.85 + i * 0.95; p.text(r, 0.42, y, 0.27, 600, "#fff"); p.line(0.42, y + 0.36, W - 0.42, y + 0.36, "rgba(255,255,255,0.1)", 0.016); });
    p.text("No account. Works offline.", W / 2, H - 0.62, 0.2, 500, "rgba(255,255,255,0.6)", "center");
  }});
  S.add(ph, PP, { r: [0, 0.14, 0] });
  var H = 9.2 - 0.26, front = ph.userData.front;
  var tracks = rows.map(function (r, i) {
    var m = new THREE.MeshPhysicalMaterial({ color: "#56657a", roughness: 0.35, clearcoat: 0.6 });
    var g = new THREE.Group(), tr = new THREE.Mesh(bodyGeo(0.86, 0.48, 0.24, 0.06, 0.03), m); g.add(tr);
    var kn = new THREE.Mesh(new THREE.SphereGeometry(0.18, 32, 16), bodyMat("#ffffff")); kn.position.set(-0.2, 0, 0.1); g.add(kn);
    g.userData = { m: m, kn: kn };
    return S.add(g, [4.6 / 2 - 0.13 - 0.85, H / 2 - (2.85 + i * 0.95) + 0.12, front + 0.05], { parent: ph });
  });
  var lk = padlock(), lIt = S.add(lk, opt.lock || [3.1, -2.7, 1.5], { s: 1.25, r: [0.05, -0.32, 0], d: 0.3 });
  var c1 = S.add(chip("user-x", C.slate, "No account"), opt.c1 || [3.6, 2.5, 0.5], { hidden: true });
  var c2 = S.add(chip("wifi-off", C.mint, "Works offline"), opt.c2 || [3.9, 1.25, 0.9], { hidden: true });
  var off = new THREE.Color("#56657a"), on = new THREE.Color(C.green);
  S.act = function (a, q, t, still) {
    // the lock: open as it comes, then shut
    var k = still ? 1 : spring(a - 0.7);
    lk.userData.shackle.position.y = 0.48 * (1 - clamp(k, 0, 1.08));
    lk.userData.gold.emissiveIntensity = still ? 0.12 : 0.6 * Math.exp(-3 * Math.max(0, a - 0.85)) * (a > 0.85 ? 1 : 0) + 0.06;
    // one signal turned on, by you
    tracks.forEach(function (it, i) { var kk = i === 0 ? (still ? 1 : spring(a - 1.7)) : 0; it.o.userData.kn.position.x = -0.2 + 0.4 * kk; it.o.userData.m.color.copy(off).lerp(on, clamp(kk, 0, 1)); });
    c1.show = still ? 1 : spring(a - 1.1); c2.show = still ? 1 : spring(a - 1.4);
  };
}

// ---------- the other pages ----------
var GROUP_ICON = { catch: "inbox", read: "file-text", plan: "calendar", remind: "bell-ring", keep: "list-checks", remember: "brain", grow: "trending-up", life: "heart-pulse", yours: "shield-check" };
var GROUP_COL = [C.gold, C.sky, C.green, C.peach, C.mint, C.butter, C.lime, C.rose, C.slate];
function pageScenes(o) {
  var page = o.page, cl = o.cloud;
  if (page === "guide") {
    var list = [new Scene([1, 1], cl, function (S) { buildGrid(S, o.groups || []); })];
    if (o.wide) (o.groups || []).forEach(function (g, i) { list.push(new Scene([2 + i, 2 + i], cl, function (S) { buildGroup(S, g, i); })); });
    return list;
  }
  if (page === "work") return [new Scene([1, 1], cl, function (S) { buildWeek(S, WEEK_WORK, false); })];
  if (page === "privacy") return [new Scene([1, 1], cl, function (S) { buildYours(S, { at: [-1.6, -0.3, 0], lock: [2.4, -2.7, 1.5], c1: [2.9, 2.5, 0.5], c2: [3.2, 1.25, 0.9] }); })];
  if (page === "contact") return [new Scene([1, 1], cl, buildLetter)];
  return [new Scene([1, 1], cl, buildQuestion)];
}
function groupTile(g, i, size) {
  var col = GROUP_COL[i % 9];
  return card({ w: size, h: size, r: size * 0.24, d: 0.32, b: 0.08, edge: col, bg: col, draw: function (p, st, W, H) {
    p.fill(p.lg(0, 0, W * 0.4, H, [[0, mix(col, "#ffffff", 0.28)], [1, mix(col, "#000000", 0.06)]]));
    p.rect(0, 0, W, H * 0.5, 0, p.lg(0, 0, 0, H * 0.5, [[0, "rgba(255,255,255,0.22)"], [1, "rgba(255,255,255,0)"]]));
    var s = W * 0.46; p.icon(GROUP_ICON[g.id] || "sparkles", (W - s) / 2, (H - s) / 2 - W * 0.04, s, "#fff", 1.9);
    p.text(String(g.items.length), W - W * 0.12, H - W * 0.1, W * 0.16, 700, "rgba(255,255,255,0.92)", "right");
  }});
}
// The guide: everything Saekhi does, in nine groups, one tile a group.
function buildGrid(S, groups) {
  var tiles = groups.slice(0, 9).map(function (g, i) {
    var x = (i % 3 - 1) * 2.55, y = (1 - Math.floor(i / 3)) * 2.55;
    return S.add(groupTile(g, i, 2.2), [x + 0.3, y - 0.4, 0], { d: i / 9, r: [0, -0.1, 0] });
  });
  S.act = function (a, q, t, still) { tiles.forEach(function (it, i) { it.ax.z = still ? 0 : Math.sin(t * 1.1 - (i % 3) * 0.6 - Math.floor(i / 3) * 0.6) * 0.18; it.ar.x = still ? 0 : Math.sin(t * 1.1 - i * 0.5) * 0.04; }); };
}
// The guide, one group at a time: its tile, its name and a few of the things in it.
function buildGroup(S, g, i) {
  var col = GROUP_COL[i % 9], tile = S.add(groupTile(g, i, 2.4), [-2.2, 2.0, 1.0], { r: [0.05, 0.2, -0.04], d: 0.2 });
  var list = card({ w: 6.6, h: 6.4, r: 0.5, d: 0.16, draw: function (p, st, W, H) {
    p.wrap(g.title, 0.46, 2.0, 0.4, 650, INK, W - 0.9, 0.48, 2);
    p.text(g.items.length + " things in the beta", 0.46, 2.92, 0.22, 600, col === C.butter ? "#b38600" : col);
    var y = 3.6;
    g.items.slice(0, 4).forEach(function (it) {
      p.circle(0.62, y - 0.08, 0.17, mix(col, "#ffffff", 0.75)); p.icon("check", 0.5, y - 0.2, 0.24, col === C.butter ? "#b38600" : col, 3);
      var n = p.wrap(it.replace(/\s*\(.*?\)\s*/g, " ").trim(), 0.98, y, 0.22, 500, INK, W - 1.4, 0.3, 2); y += n * 0.3 + 0.26;
    });
  }});
  S.add(list, [0.6, -0.9, 0], { r: [0, -0.08, 0] });
  S.act = function (a, q, t, still) { S.items[0].ar.y = still ? 0.2 : 0.2 + Math.sin(t * 0.6) * 0.08; };
}
// Contact: a letter, opened, the address on it.
function buildLetter(S) {
  var g = new THREE.Group(), W = 6.4, H = 4.2, paper = "#fffaf0";
  var backP = new THREE.Mesh(bodyGeo(W, H, 0.3, 0.06, 0.03), bodyMat("#f1e6cf")); backP.position.z = -0.15; g.add(backP);
  var letter = card({ w: W - 0.7, h: H - 0.4, r: 0.18, d: 0.04, b: 0.02, bg: paper, draw: function (p, st, Wd, Hd) {
    p.text("Write to a person.", 0.4, 0.7, 0.3, 650, INK); p.text("hello@saekhi.com", 0.4, 1.34, 0.42, 650, C.blue); paperLines(p, 0.4, 1.8, Wd - 0.8, 3, 0.3);
  }});
  letter.position.z = -0.05; g.add(letter);
  var pocket = new THREE.Shape(); pocket.moveTo(-W / 2, -H / 2); pocket.lineTo(W / 2, -H / 2); pocket.lineTo(W / 2, H / 2 - 0.2); pocket.lineTo(0, -0.2); pocket.lineTo(-W / 2, H / 2 - 0.2); pocket.closePath();
  var pg = new THREE.ExtrudeGeometry(pocket, { depth: 0.06, bevelEnabled: true, bevelThickness: 0.03, bevelSize: 0.03, bevelSegments: 3 });
  var pk = new THREE.Mesh(pg, bodyMat("#f7eedb")); pk.position.z = 0.08; g.add(pk);
  var flapS = new THREE.Shape(); flapS.moveTo(-W / 2, 0); flapS.lineTo(W / 2, 0); flapS.lineTo(0, -2.4); flapS.closePath();
  var flap = new THREE.Group(), fm = new THREE.Mesh(new THREE.ExtrudeGeometry(flapS, { depth: 0.04, bevelEnabled: true, bevelThickness: 0.02, bevelSize: 0.02, bevelSegments: 2 }), bodyMat("#efe2c6"));
  flap.add(fm); flap.position.set(0, H / 2, 0.16); g.add(flap);
  var seal = new THREE.Mesh(new THREE.CylinderGeometry(0.34, 0.34, 0.1, 40), new THREE.MeshPhysicalMaterial({ color: C.gold, metalness: 0.6, roughness: 0.3, clearcoat: 0.6 }));
  seal.rotation.x = Math.PI / 2; seal.position.set(0, -2.2, 0.1); flap.add(seal);
  S.add(g, [0.2, 0.4, 0], { r: [0.08, -0.22, 0] });
  var c = S.add(chip("send", C.blue, "A person reads every one"), [-3.4, -1.3, 1.2], { hidden: true });
  S.act = function (a, q, t, still) {
    var k = still ? 1 : spring(a - 0.5), up = still ? 1 : spring(a - 1.1);
    flap.rotation.x = -Math.PI * 1.03 * clamp(k, 0, 1.02); flap.position.z = 0.16 - 0.3 * clamp(k, 0, 1);
    letter.position.y = 1.9 * clamp(up, 0, 1.05);
    c.show = still ? 1 : spring(a - 1.7);
  };
}
// Not found: a question mark, turned in gold.
function buildQuestion(S) {
  var curve = new THREE.CatmullRomCurve3([new V3(-1.15, 1.5, 0), new V3(-0.9, 2.35, 0), new V3(0, 2.75, 0), new V3(0.95, 2.4, 0), new V3(1.15, 1.55, 0), new V3(0.6, 0.85, 0), new V3(0.05, 0.4, 0), new V3(0, -0.4, 0)]);
  var gold = new THREE.MeshPhysicalMaterial({ color: "#e9b543", metalness: 0.9, roughness: 0.22, clearcoat: 0.6, envMapIntensity: 1.6 });
  var g = new THREE.Group(), tube = new THREE.Mesh(new THREE.TubeGeometry(curve, 120, 0.42, 32, false), gold); g.add(tube);
  [curve.getPoint(0), curve.getPoint(1)].forEach(function (pt) { var cap = new THREE.Mesh(new THREE.SphereGeometry(0.42, 32, 16), gold); cap.position.copy(pt); g.add(cap); });
  var dot = new THREE.Mesh(new THREE.SphereGeometry(0.5, 40, 20), gold); dot.position.set(0, -1.7, 0); g.add(dot);
  var it = S.add(g, [0.4, -0.6, 0], { s: 1.15 });
  S.act = function (a, q, t, still) { it.ar.y = still ? -0.3 : Math.sin(t * 0.5) * 0.5 - 0.2; it.ax.y = still ? 0 : Math.sin(t * 0.8) * 0.12; };
}

// ---------- the set ----------
// o: { page: "home" | "guide" | ..., clouds (home), cloud (a page), groups, wide, small, aniso }
export function createProps(o) {
  PX = o.small ? 120 : 150; ANISO = o.aniso || 8;
  var root = new THREE.Group(); root.visible = false;
  var scenes = o.page === "home" ? homeScenes(o) : pageScenes(o);
  scenes.forEach(function (S) { root.add(S.g); });
  var pT = 0, pv = 0, night = 0, ready = false;
  function applyNight() {
    FACES.forEach(function (m) { m.emissiveIntensity = (0.1 + 0.55 * night) * m.userData.glow; });
    BODIES.forEach(function (m) { m.emissive.copy(m.userData.base).multiplyScalar(0.03 + 0.12 * night); });
  }
  // The faces are drawn in the page's own type, so they wait for it; then the
  // scenes are built ahead of the scroll, one at a time while the page is idle.
  var fonts = document.fonts && document.fonts.load ? Promise.all(["400", "500", "600", "650", "700"].map(function (w) { return document.fonts.load(w + ' 40px "Instrument Sans Variable"'); })) : Promise.resolve();
  Promise.race([fonts, new Promise(function (r) { setTimeout(r, 2500); })]).then(function () {
    ready = true;
    var idle = window.requestIdleCallback || function (f) { return setTimeout(f, 60); }, i = 0;
    (function next() { while (i < scenes.length && scenes[i].built) i++; if (i >= scenes.length) return; scenes[i].built = true; scenes[i].build(scenes[i]); applyNight(); idle(next); })();
  });
  var lq = new THREE.Quaternion(), le = new THREE.Euler();
  return {
    root: root,
    // where the stage hangs this frame (world.js), how far up the camera is (0..1), and where the pointer leans
    place: function (org, quat, U, k, leanX, leanY) {
      root.visible = k > 0.01; if (!root.visible) return;
      le.set(-leanY * 0.05, leanX * 0.08, 0); lq.setFromEuler(le);
      root.position.copy(org); root.quaternion.copy(quat).multiply(lq); root.scale.setScalar(U);
    },
    // the story's place (the same number the blocks follow), through a spring so a fast scroll still settles
    update: function (storyT, gate, t, dt, still) {
      if (!root.visible) return;
      if (still) { pT = storyT; pv = 0; }
      else {
        var K = 120, D = 2 * Math.sqrt(K) * 0.82, n = Math.ceil(dt / 0.012), h = dt / n;
        for (var k = 0; k < n; k++) { pv += ((storyT - pT) * K - pv * D) * h; pT += pv * h; }
        if (Math.abs(storyT - pT) > 1.5) { pT = storyT; pv = 0; }
      }
      var g = sm(0.3, 1, gate), at = pT < 1 ? pT - (1 - g) : pT;
      for (var i = 0; i < scenes.length; i++) scenes[i].update(at, t, still, ready);
      applyNight();
    },
    setNight: function (n) { night = n; applyNight(); }
  };
}
