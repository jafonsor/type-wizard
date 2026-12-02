// usage: node shoot.mjs BASE_URL OUTDIR PREFIX [local]
// Drives headless Chrome over CDP: for each (width, height, dpr) opens the page,
// presses Play, waits for Enemies, types two letters of the closest Word and
// takes a screenshot; logs canvas size, the hook's state and console errors.
import { spawn } from "node:child_process";
import { writeFileSync, mkdirSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const [base, outdir, prefix, localFlag] = process.argv.slice(2);
mkdirSync(outdir, { recursive: true });
const port = 9400 + Math.floor(Math.random() * 300);
const profile = mkdtempSync(join(tmpdir(), "tw-chrome-"));
const chrome = spawn("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", [
  "--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`,
  "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist",
  "--no-first-run", "--no-default-browser-check", "about:blank",
], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function targetWs() {
  for (let i = 0; i < 60; i++) {
    try {
      const l = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
      const p = l.find((t) => t.type === "page");
      if (p) return p.webSocketDebuggerUrl;
    } catch {}
    await sleep(250);
  }
  throw new Error("no chrome");
}

const ws = new WebSocket(await targetWs());
await new Promise((r) => (ws.onopen = r));
let id = 0;
const pending = new Map();
const errors = [];
ws.onmessage = (m) => {
  const d = JSON.parse(m.data);
  if (d.id && pending.has(d.id)) { pending.get(d.id)(d); pending.delete(d.id); }
  else if (d.method === "Runtime.exceptionThrown") errors.push(JSON.stringify(d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text));
  else if (d.method === "Runtime.consoleAPICalled" && d.params.type === "error") errors.push(d.params.args.map((a) => a.value ?? a.description).join(" "));
};
const send = (method, params = {}) => new Promise((res, rej) => {
  const i = ++id;
  pending.set(i, (d) => (d.error ? rej(new Error(JSON.stringify(d.error))) : res(d.result)));
  ws.send(JSON.stringify({ id: i, method, params }));
});
const evalJs = async (expression) => {
  const r = await send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true });
  if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails));
  return r.result.value;
};
await send("Page.enable"); await send("Runtime.enable");

const configs = JSON.parse(process.env.CONFIGS ?? '[{"w":1280,"h":720,"dpr":1}]');
const settings = process.env.SETTINGS ?? "";
for (const { w, h, dpr, tag } of configs) {
  await send("Emulation.setDeviceMetricsOverride", { width: w, height: h, deviceScaleFactor: dpr, mobile: false });
  await send("Page.navigate", { url: "about:blank" });
  await sleep(200);
  await send("Page.navigate", { url: base + "/?hook" });
  await sleep(2500);
  if (settings) {
    await evalJs(`localStorage.setItem('typewizard.local.settings', ${JSON.stringify(settings)}); true`);
    await send("Page.navigate", { url: base + "/?hook" });
    await sleep(2500);
  }
  await evalJs(`[...document.querySelectorAll('button')].find(b => b.textContent.trim() === 'Play').click(); true`);
  await sleep(Number(process.env.WAIT ?? 9000));
  const st = await evalJs(`JSON.stringify(window.TypeWizardGame.state())`).then(JSON.parse);
  // Type the first two letters of the closest Enemy's Word, if any.
  const near = (st.enemies ?? []).slice().sort((a, b) => a.distance - b.distance)[0];
  if (near && process.env.TYPE !== "0") {
    for (const ch of near.word.slice(0, 2)) {
      await send("Input.dispatchKeyEvent", { type: "keyDown", key: ch, text: ch, code: "Key" + ch.toUpperCase() });
      await send("Input.dispatchKeyEvent", { type: "keyUp", key: ch, code: "Key" + ch.toUpperCase() });
    }
    await sleep(500);
  }
  const info = await evalJs(`JSON.stringify({dpr: devicePixelRatio, iw: innerWidth, ih: innerHeight, canvas: (c => c && [c.width, c.height, c.clientWidth, c.clientHeight])(document.querySelector('canvas')), stats: window.TypeWizardRenderer.stats, state: window.TypeWizardGame.state()})`).then(JSON.parse);
  const shot = await send("Page.captureScreenshot", { format: "png" });
  const name = `${prefix}-${tag ?? `${w}x${h}@${dpr}x`}.png`;
  writeFileSync(join(outdir, name), Buffer.from(shot.data, "base64"));
  console.log(JSON.stringify({ name, dpr: info.dpr, canvas: info.canvas, frames: info.stats.frames, errors: info.stats.errors,
    enemies: info.state.enemies.map((e) => [e.word, +e.x.toFixed(1), +e.y.toFixed(1)]), focus: info.state.focus, lives: info.state.lives }));
}
console.log("console errors:", JSON.stringify(errors));
ws.close();
chrome.kill();
process.exit(0);
