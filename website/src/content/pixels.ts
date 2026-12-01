/**
 * Saekhi's pixel art (1 Dec 2026, the owner: "add animations pixel arts or
 * other things just like homepage everywhere in site"). The home page's cloud
 * is made of blocks; these are the same idea drawn flat: one small icon per
 * group of what Saekhi does, 12 x 12 cells, two frames that alternate slowly,
 * so each says what its group does in a glance (an arrow drops into a tray, a
 * slot on a calendar fills, a bell rings, a bar grows).
 *
 * Cells: "." empty, "w" the text colour, "s" the text colour half seen, "g"
 * the sun (the accent); drawn with the classes pw, ps and pg (a bare "w"
 * would collide with the page's .w layout class and lose its size). Rendered as crisp SVG rectangles (pixelSVG), animated
 * in CSS (cinema.css, .px), still under Reduce Motion. Used on the home page,
 * the guide, the work page and the contact page.
 */
type Frame = string[];
export const PIXELS: Record<string, [Frame, Frame]> = {
  catch: [
    ["....gg......", "....gg......", "....gg......", "..gggggg....", "...gggg.....", "....gg......", "............", "w..........w", "w..........w", "w..........w", "wwwwwwwwwwww", "............"],
    ["............", "............", "....gg......", "....gg......", "....gg......", "..gggggg....", "...gggg.....", "w...gg.....w", "w..........w", "w..........w", "wwwwwwwwwwww", "............"],
  ],
  read: [
    [".wwwwwwwww..", ".w.......w..", ".w.ggggg.w..", ".w.......w..", ".w.sssss.w..", ".w.......w..", ".w.ssss..w..", ".w.......w..", ".w.sssss.w..", ".w.......w..", ".wwwwwwwww..", "............"],
    [".wwwwwwwww..", ".w.......w..", ".w.sssss.w..", ".w.......w..", ".w.ggggg.w..", ".w.......w..", ".w.ssss..w..", ".w.......w..", ".w.sssss.w..", ".w.......w..", ".wwwwwwwww..", "............"],
  ],
  plan: [
    ["..w.....w...", ".wwwwwwwwww.", ".wwwwwwwwww.", ".w........w.", ".w.ss..ss.w.", ".w.ss..ss.w.", ".w........w.", ".w.ss..gg.w.", ".w.ss..gg.w.", ".w........w.", ".wwwwwwwwww.", "............"],
    ["..w.....w...", ".wwwwwwwwww.", ".wwwwwwwwww.", ".w........w.", ".w.gg..ss.w.", ".w.gg..ss.w.", ".w........w.", ".w.ss..ss.w.", ".w.ss..ss.w.", ".w........w.", ".wwwwwwwwww.", "............"],
  ],
  remind: [
    [".....gg.....", "....wwww....", "...wwwwww...", "...wwwwww...", "...wwwwww...", "...wwwwww...", "..wwwwwwww..", "..wwwwwwww..", "............", ".....ww.....", "............", "............"],
    [".....gg.....", "....wwww....", ".g.wwwwww.g.", "g..wwwwww..g", ".g.wwwwww.g.", "...wwwwww...", "..wwwwwwww..", "..wwwwwwww..", "............", "....ww......", "............", "............"],
  ],
  keep: [
    ["............", "............", ".gggg.......", ".gggg.......", ".gggg.......", "............", "wwwwwwwwwwww", "............", ".ssss..ssss.", ".ssss..ssss.", "............", "............"],
    ["............", "............", ".......gggg.", ".......gggg.", ".......gggg.", "............", "wwwwwwwwwwww", "............", ".ssss..ssss.", ".ssss..ssss.", "............", "............"],
  ],
  remember: [
    [".wwwwwwwwww.", ".w........w.", ".w........w.", ".w.g.s..s.w.", ".w........w.", ".w........w.", ".wwwwwwwwww.", "..ww........", "..w.........", "............", "............", "............"],
    [".wwwwwwwwww.", ".w........w.", ".w........w.", ".w.s.g..s.w.", ".w........w.", ".w........w.", ".wwwwwwwwww.", "..ww........", "..w.........", "............", "............", "............"],
  ],
  grow: [
    ["............", "..........gg", "..........gg", ".......ww.gg", ".......ww.gg", "....ww.ww.gg", "....ww.ww.gg", ".ww.ww.ww.gg", ".ww.ww.ww.gg", ".ww.ww.ww.gg", "wwwwwwwwwwww", "............"],
    ["............", "............", "............", ".......ww...", ".......ww.gg", "....ww.ww.gg", "....ww.ww.gg", ".ww.ww.ww.gg", ".ww.ww.ww.gg", ".ww.ww.ww.gg", "wwwwwwwwwwww", "............"],
  ],
  life: [
    ["............", "..gg....gg..", ".gggg..gggg.", ".gggggggggg.", ".gggggggggg.", "..gggggggg..", "...gggggg...", "....gggg....", ".....gg.....", "............", "............", "............"],
    ["............", "............", "..gg....gg..", "..gggggggg..", "..gggggggg..", "...gggggg...", "....gggg....", ".....gg.....", "............", "............", "............", "............"],
  ],
  yours: [
    ["....wwww....", "...w....w...", "...w....w...", "...w....w...", "..wwwwwwww..", "..wwwwwwww..", "..wwwggwww..", "..wwwggwww..", "..wwwwwwww..", "..wwwwwwww..", "............", "............"],
    ["....wwww....", "...w....w...", "...w....w...", "...w....w...", "..wwwwwwww..", "..wwwwwwww..", "..wwwwwwww..", "..wwwwwwww..", "..wwwwwwww..", "..wwwwwwww..", "............", "............"],
  ],
  phone: [
    ["...wwwwww...", "...w....w...", "...w.gg.w...", "...w....w...", "...w.ss.w...", "...w....w...", "...w.ss.w...", "...w....w...", "...w....w...", "...wwwwww...", "....wwww....", "............"],
    ["...wwwwww...", "...w....w...", "...w.ss.w...", "...w....w...", "...w.gg.w...", "...w....w...", "...w.ss.w...", "...w....w...", "...w....w...", "...wwwwww...", "....wwww....", "............"],
  ],
  idea: [
    ["....wwww....", "...w....w...", "..w..gg..w..", "..w.gggg.w..", "..w..gg..w..", "...w....w...", "....w..w....", "....wwww....", "....wwww....", ".....ww.....", "............", "............"],
    ["g...wwww...g", ".g.w....w.g.", "..w.gggg.w..", "..w.gggg.w..", "..w.gggg.w..", "...w....w...", "....w..w....", "....wwww....", "....wwww....", ".....ww.....", "............", "............"],
  ],
};

function frame(rows: Frame) {
  let out = "";
  rows.forEach((row, y) => {
    for (let x = 0; x < row.length; x++) {
      const c = row[x];
      if (c === ".") continue;
      out += `<rect x="${x}" y="${y}" width="1.02" height="1.02" class="p${c}"/>`;
    }
  });
  return out;
}

/** One icon as an SVG string: two frames, the second shown in turns by CSS. */
export function pixelSVG(name: string): string {
  const p = PIXELS[name];
  if (!p) return "";
  return `<svg viewBox="0 0 12 12" shape-rendering="crispEdges" aria-hidden="true"><g class="f1">${frame(p[0])}</g><g class="f2">${frame(p[1])}</g></svg>`;
}

/** Which icon a group of EVERYTHING wears (by its id). */
export const GROUP_PIXEL: Record<string, string> = { catch: "catch", read: "read", plan: "plan", remind: "remind", keep: "keep", remember: "remember", grow: "grow", life: "life", yours: "yours" };
