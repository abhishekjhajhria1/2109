// Renders promo/promo.html into a video, frame by frame: node scripts/render-promo.cjs [out.mp4] [--stills t1,t2,...]
// Needs ffmpeg and Playwright's Chromium. Every frame is render(t) at an exact time, so the video is smooth
// however slow the machine is.
const { chromium } = require("playwright");
const { execFileSync } = require("child_process");
const fs = require("fs");
const path = require("path");
(async () => {
  const args = process.argv.slice(2);
  const stillsArg = args.indexOf("--stills");
  const out = path.resolve(args.find((a) => a.endsWith(".mp4")) || "promo/saekhi-promo.mp4");
  const fps = 30;
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 1080, height: 1920 }, deviceScaleFactor: 1 });
  await p.goto("file://" + path.resolve(__dirname, "../promo/promo.html") + "?still", { waitUntil: "load" });
  await p.evaluate(() => document.fonts.ready);
  const stage = await p.$("#stage");
  if (stillsArg >= 0) {
    for (const t of args[stillsArg + 1].split(",").map(Number)) {
      await p.evaluate((t) => window.render(t), t);
      await stage.screenshot({ path: path.resolve(`promo/still-${t}.png`) });
    }
    await b.close();
    return;
  }
  const len = await p.evaluate(() => window.LEN);
  const dir = fs.mkdtempSync(path.join(require("os").tmpdir(), "promo-"));
  const n = Math.round(len * fps);
  for (let i = 0; i < n; i++) {
    await p.evaluate((t) => window.render(t), i / fps);
    await stage.screenshot({ path: path.join(dir, `f${String(i).padStart(4, "0")}.png`) });
    if (i % 60 === 0) process.stdout.write(`${i}/${n} `);
  }
  await b.close();
  execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-framerate", String(fps), "-i", path.join(dir, "f%04d.png"),
    "-c:v", "libx264", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p", "-movflags", "+faststart", out]);
  fs.rmSync(dir, { recursive: true });
  console.log("\nwrote", out);
})();
