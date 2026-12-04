// usage: node win.mjs BASE OUTDIR  (BASE: a served local build, e.g. http://127.0.0.1:8765/local; plays a Stage 18 Round to the winning screen and the Summary)
import { spawn } from "node:child_process";
import { writeFileSync, mkdirSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
const [base, outdir, scenario = "all"] = process.argv.slice(2);
mkdirSync(outdir, { recursive: true });
const port = 9900 + Math.floor(Math.random() * 90);
const profile = mkdtempSync(join(tmpdir(), "tw-chrome-"));
const chrome = spawn("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", [
  "--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`,
  "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist",
  "--no-first-run", "--no-default-browser-check", "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function targetWs() { for (let i = 0; i < 60; i++) { try { const l = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json(); const p = l.find((t) => t.type === "page"); if (p) return p.webSocketDebuggerUrl; } catch {} await sleep(250); } throw new Error("no chrome"); }
const ws = new WebSocket(await targetWs()); await new Promise((r) => (ws.onopen = r));
let id = 0; const pending = new Map(); const errors = [];
ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pending.has(d.id)) { pending.get(d.id)(d); pending.delete(d.id); } else if (d.method === "Runtime.exceptionThrown") errors.push(JSON.stringify(d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text)); else if (d.method === "Runtime.consoleAPICalled" && d.params.type === "error") errors.push(d.params.args.map((a) => a.value ?? a.description).join(" ")); };
const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pending.set(i, (d) => (d.error ? rej(new Error(JSON.stringify(d.error))) : res(d.result))); ws.send(JSON.stringify({ id: i, method, params })); });
const evalJs = async (e) => { const r = await send("Runtime.evaluate", { expression: e, returnByValue: true, awaitPromise: true }); if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails)); return r.result.value; };
const state = async () => JSON.parse(await evalJs(`JSON.stringify(window.TypeWizardGame.state())`));
const shot = async (name, clip) => { const r = await send("Page.captureScreenshot", { format: "png", ...(clip ? { clip } : {}) }); writeFileSync(join(outdir, name + ".png"), Buffer.from(r.data, "base64")); console.log("shot", name); };
const key = async (ch) => { const up = ch >= "A" && ch <= "Z"; await send("Input.dispatchKeyEvent", { type: "keyDown", key: ch, text: ch, code: "Key" + ch.toUpperCase(), modifiers: up ? 8 : 0 }); await send("Input.dispatchKeyEvent", { type: "keyUp", key: ch, code: "Key" + ch.toUpperCase() }); };
const named = async (k, code, vk = 0) => { await send("Input.dispatchKeyEvent", { type: "keyDown", key: k, code, windowsVirtualKeyCode: vk }); await send("Input.dispatchKeyEvent", { type: "keyUp", key: k, code }); };
const click = async (x, y) => { await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y }); await send("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button: "left", clickCount: 1 }); await send("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button: "left", clickCount: 1 }); };
let W = 1280, H = 720;
const resize = async (w, h, dpr = 1) => { W = w; H = h; await send("Emulation.setDeviceMetricsOverride", { width: w, height: h, deviceScaleFactor: dpr, mobile: false }); };
// a menu point (menu units, +y up) to pixels, at the menu's width
const scaleFor = (menuW) => Math.min(1, (W / H) * 26 / menuW);
const toPx = (x, y, menuW) => { const s = scaleFor(menuW); return { x: W / 2 + x * s * H / 26, y: H / 2 - y * s * H / 26 }; };
const m = (st) => JSON.stringify(st.menu);
await send("Page.enable"); await send("Runtime.enable");
const open = async (settings) => {
  await send("Page.navigate", { url: "about:blank" }); await sleep(200);
  await send("Page.navigate", { url: base + "/?hook" }); await sleep(3000);
  if (settings !== undefined) { await evalJs(`localStorage.setItem('typewizard.save', ${JSON.stringify(settings)}); true`); await send("Page.navigate", { url: base + "/?hook" }); await sleep(3000); }
};






const sv = (bolts, hangar) => JSON.stringify({ version: 2, streak: 0, bonus: 0, bolts, hangar, comets: [], furthestStage: 3, won: false });
const stored = async () => JSON.parse(await evalJs(`localStorage.getItem('typewizard.save')`));
const st0 = async () => { const s = await state(); return { phase: s.phase, bolts: s.savedBolts, hangar: s.savedHangar, ranks: s.hangarRanks, open: s.hangarOpen, seq: s.hangarSeq, lives: s.lives, maxLives: s.maxLives, menu: s.menu }; };
const words = async (w) => { for (const c of w) await key(c); await sleep(250); };
await resize(1280, 720);
await open(sv(300, { maxLife: { rank: 1, on: true } }));
await sleep(500);
await shot("01-start");
console.log("start", JSON.stringify(await st0()));
await words("hangar");
await shot("02-hangar");
console.log("opened", JSON.stringify(await st0()));
await words("hull"); console.log("bought hull", JSON.stringify(await st0()), JSON.stringify((await stored()).hangar), (await stored()).bolts);
await words("ward"); await words("drag");
console.log("after ward drag", JSON.stringify(await st0()), (await stored()).bolts);
await words("hull"); console.log("hull again (max 2 reached)", (await stored()).bolts, JSON.stringify((await stored()).hangar));
await words("Hull"); console.log("Hull switched", JSON.stringify((await stored()).hangar));
await shot("03-hangar-after");
// click the Ward switch, then the Drag card
const p = (x, y, w = 38) => toPx(x, y, w);
let pt = p(-1.5 * 9.2 + 9.2, 2.1); await click(pt.x, pt.y); await sleep(300);
console.log("ward switch clicked", JSON.stringify((await stored()).hangar));
pt = p(0.5 * 9.2, 6.2 + 1); await click(pt.x, pt.y); await sleep(300);
console.log("drag card clicked", JSON.stringify((await stored()).hangar), (await stored()).bolts);
await shot("04-hangar-clicks");
await named("Escape", "Escape", 27); await sleep(300);
console.log("escape", JSON.stringify(await st0()));
await words("hangar"); await words("back"); console.log("back", JSON.stringify(await st0()));
for (const [w, h, dpr, n] of [[600, 400, 1, "05-small"], [420, 820, 2, "05-tall"], [1920, 1080, 1, "05-big"], [1000, 1000, 1, "05-square"]]) {
  await resize(w, h, dpr); await sleep(400); await words("hangar"); await shot(n + "-hangar"); await words("back"); await shot(n + "-start");
}
await resize(1280, 720);
// a Round with the Hangar's ranks; lose it, see the Summary, open the Hangar from it
await open(sv(300, { maxLife: { rank: 2, on: true }, gracePeriod: { rank: 1, on: false }, morePoints: { rank: 3, on: true } }));
await words("play");
let s; for (let i = 0; i < 20; i++) { await sleep(300); s = await st0(); if (s.phase === "Running") break; }
console.log("round", JSON.stringify(s));
for (let i = 0; i < 100; i++) { await sleep(2000); s = await st0(); if (s.phase === "Over") break; }
console.log("over", JSON.stringify(s));
await shot("06-summary");
await words("hangar"); await shot("07-hangar-from-summary"); console.log("from summary", JSON.stringify(await st0()));
await words("Hull"); await named("Escape", "Escape", 27); await sleep(300);
console.log("escape to summary", JSON.stringify(await st0()));
await shot("08-summary-again");
await words("again");
for (let i = 0; i < 20; i++) { await sleep(300); s = await st0(); if (s.phase === "Running") break; }
console.log("round2 (Hull switched off)", JSON.stringify(s));
console.log("errors", JSON.stringify(errors));
ws.close(); chrome.kill();
process.exit(0);
