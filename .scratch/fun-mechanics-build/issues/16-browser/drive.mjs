// usage: node drive.mjs BASE OUTDIR [scenario]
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

if (scenario === "all" || scenario === "start") {
  await resize(1280, 720); await open();
  let st = await state();
  console.log("start page: phase", st.phase, "menu", m(st), "pages", await evalJs(`[...document.querySelectorAll('[data-page]')].map(e=>e.dataset.page).join()`), "buttons", await evalJs(`[...document.querySelectorAll('button')].map(b=>b.textContent).join('|')`));
  await shot("01-start-1280x720");
  await named("Escape", "Escape", 27); await sleep(200); st = await state(); console.log("Escape on start: phase", st.phase);
  await named("Enter", "Enter", 13); await sleep(200); st = await state(); console.log("Enter on start: phase", st.phase, "menu", m(st));
  await key("p"); await key("l"); await sleep(400); st = await state(); console.log("typed pl:", m(st), "heading", st.heading.toFixed(2), "correct", st.correct, "wrong", st.wrong);
  await shot("02-typed-pl");
  await key("x"); await sleep(300); st = await state(); console.log("typed x:", m(st), "wrong", st.wrong, "typos", st.typos); await shot("03-locked");
  await named("Tab", "Tab", 9); await sleep(200); st = await state(); console.log("Tab:", m(st));
  // caps lock on a start page
  await evalJs(`window.dispatchEvent(new KeyboardEvent('keydown', {key:'Shift', modifierCapsLock:true, bubbles:true, cancelable:true})); true`); await sleep(300);
  st = await state(); console.log("caps:", st.capsLock); await shot("04-caps");
  await evalJs(`window.dispatchEvent(new KeyboardEvent('keydown', {key:'Shift', modifierCapsLock:false, bubbles:true, cancelable:true})); true`);
  // reset progress: two clicks
  await evalJs(`localStorage.setItem('typewizard.save', JSON.stringify({version:2,streak:23,bonus:2,bolts:0,hangar:{},comets:[],furthestStage:7,won:false})); true`);
  await send("Page.navigate", { url: base + "/?hook" }); await sleep(3000);
  await shot("05-start-furthest7");
  const rp = toPx(0, -9.2, 18);
  await click(rp.x, rp.y); await sleep(300); st = await state(); console.log("reset click 1: armed", st.menu.armed, "save", await evalJs(`localStorage.getItem('typewizard.save')`)); await shot("06-reset-armed");
  await click(rp.x, rp.y); await sleep(500); st = await state(); console.log("reset click 2: armed", st.menu.armed, "save", await evalJs(`localStorage.getItem('typewizard.save')`)); await shot("07-reset-done");
  // won: gold
  await evalJs(`localStorage.setItem('typewizard.save', JSON.stringify({version:2,streak:5,bonus:0,bolts:0,hangar:{},comets:[],furthestStage:18,won:true})); true`);
  await send("Page.navigate", { url: base + "/?hook" }); await sleep(3000); await shot("08-start-won");
  // narrow
  await resize(420, 820, 2); await sleep(500); await shot("09-start-420x820@2x");
  await resize(600, 400); await sleep(500); await shot("10-start-600x400");
  // click play at 420 wide
  await resize(420, 820);
  await open();
  const pl = toPx(0, -4.5, 18); await click(pl.x, pl.y); await sleep(1500); st = await state(); console.log("click play (narrow, deployed: play at 0,-4.5): phase", st.phase, "stage", st.stage);
  await shot("11-round-narrow");
  // Menu control: click it
  const mc = { x: W / 2 + 4.35 * H / 26, y: H / 2 - (13 - 0.6 - 0.7) * H / 26 };
  await click(mc.x, mc.y); await sleep(500); st = await state(); console.log("click Menu control: phase", st.phase); await shot("12-after-menu-click");
}

if (scenario === "all" || scenario === "round") {
  await resize(1280, 720); await open();
  for (const ch of "play") await key(ch);
  await sleep(1500); let st = await state(); console.log("typed play: phase", st.phase, "stage", st.stage, "menu", m(st));
  await shot("20-round");
  const typeTop = async (e) => { for (const ch of e.word) await key(ch); await sleep(20); };
  // play Stage 1 until the Break
  let t0 = Date.now();
  for (let i = 0; i < 4000; i++) {
    st = await state();
    if (st.stageStatus === "break") break;
    const boss = st.enemies.find((e) => e.mini);
    for (const e of st.enemies.filter((e) => e.distance < 24).sort((a, b) => a.distance - b.distance)) {
      if (e.mini) { if (e.mini.words[0]) await typeTop({ word: e.mini.words[0] }); } else await typeTop(e);
    }
    await sleep(120);
  }
  console.log("break after", ((Date.now() - t0) / 1000).toFixed(1), "s", st.stageStatus, "stage", st.stage, "lives", st.lives, "streak", st.streak);
  await sleep(500); st = await state();
  await shot("21-break");
  const before = st;
  await key("n"); await key("e"); await sleep(300); st = await state();
  console.log("typed ne in Break:", m(st), "correct", st.correct, "(was", before.correct + ") wrong", st.wrong, "typos", st.typos, "streak", st.streak, "(was", before.streak + ") roundTime", st.roundTime, "(was", before.roundTime + ")", "wpm", st.wpm, "(was", before.wpm + ")");
  await shot("22-break-ne");
  await key("z"); await sleep(300); st = await state(); console.log("typed z:", m(st), "typos", st.typos, "streak", st.streak); await shot("23-break-locked");
  await named("Tab", "Tab", 9); await sleep(200); st = await state(); console.log("Tab:", m(st));
  await named("Enter", "Enter", 13); await sleep(300); st = await state(); console.log("Enter in Break: stage", st.stage, "status", st.stageStatus);
  // capital N does not start next
  await key("N"); await sleep(200); st = await state(); console.log("N (capital):", m(st));
  // click next
  const nx = toPx(0, -5, 15); await click(nx.x, nx.y); await sleep(500); st = await state();
  console.log("click next: stage", st.stage, "status", st.stageStatus, "streak", st.streak, "points", st.roundPoints, "enemies", st.enemyCount);
  await shot("24-stage-2");
  // second Break is far; test Escape in a Break by forcing state? Instead: Escape in play leaves.
  await named("Escape", "Escape", 27); await sleep(500); st = await state(); console.log("Escape in play: phase", st.phase, "streak", st.streak);
  await shot("25-after-escape");
  console.log("save", await evalJs(`localStorage.getItem('typewizard.save')`));
}
console.log("errors", JSON.stringify(errors));
chrome.kill(); process.exit(0);
