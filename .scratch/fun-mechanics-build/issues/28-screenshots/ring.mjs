// usage: node ring.mjs OUTDIR  (page on http://localhost:3003, tools/dev.sh)
// Plays Stage 1 (short) to its Break, screenshots the Trader Outpost at four sizes,
// then the Hangar from the start page; also shoots a Shot in flight.
import { spawn } from "node:child_process";
import { writeFileSync, mkdirSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
const outdir = process.argv[2]; mkdirSync(outdir, { recursive: true });
const base = process.env.BASE ?? "http://localhost:3003";
const port = 9400 + Math.floor(Math.random() * 400);
const profile = mkdtempSync(join(tmpdir(), "tw-ring-"));
const chrome = spawn("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", ["--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--no-first-run", "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const fin = (c, m) => { console.log(m); try { chrome.kill(); rmSync(profile, { recursive: true, force: true }); } catch {} process.exit(c); };
setTimeout(() => fin(1, "timeout"), 400000);
let wsUrl; for (let i = 0; i < 80 && !wsUrl; i++) { try { wsUrl = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.type === "page")?.webSocketDebuggerUrl; } catch {} await sleep(250); }
const ws = new WebSocket(wsUrl); await new Promise((r) => (ws.onopen = r));
let id = 0; const pend = new Map(); const errors = [];
ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { pend.get(d.id)(d); pend.delete(d.id); } else if (d.method === "Runtime.consoleAPICalled" && d.params.type === "error") errors.push(d.params.args.map((a) => a.value ?? a.description).join(" ")); else if (d.method === "Runtime.exceptionThrown") errors.push("exception " + JSON.stringify(d.params.exceptionDetails.exception?.description)); };
const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pend.set(i, (d) => (d.error ? rej(new Error(JSON.stringify(d.error))) : res(d.result))); ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async (e) => (await send("Runtime.evaluate", { expression: e, returnByValue: true })).result?.value;
const press = async (c) => { await send("Input.dispatchKeyEvent", { type: "keyDown", key: c, text: c }); await send("Input.dispatchKeyEvent", { type: "keyUp", key: c }); };
const state = async () => JSON.parse(await ev("JSON.stringify(window.TypeWizardGame.state())"));
const shot = async (name) => writeFileSync(join(outdir, name), Buffer.from((await send("Page.captureScreenshot", { format: "png" })).data, "base64"));
const size = (w, h) => send("Emulation.setDeviceMetricsOverride", { width: w, height: h, deviceScaleFactor: 1, mobile: false });
await send("Page.enable"); await send("Runtime.enable");
await size(1280, 720);
await send("Page.navigate", { url: base + "/?hook" });
await sleep(2000);
await ev(`localStorage.setItem('typewizard.local.settings', JSON.stringify({stage1Length: 3, stage1Minis: 0, startingLives: 60, gracePeriod: 0.1}))`);
await send("Page.navigate", { url: base + "/?hook" });
for (let i = 0; i < 100 && !(await ev("window.TypeWizardRenderer && window.TypeWizardRenderer.stats.draws > 0")); i++) await sleep(100);
// the Hangar first, from the start page
if (!process.env.SKIPH) {console.log("hangar"); for (const c of "hangar") await press(c);
await sleep(600);
for (const [w, h] of [[1280, 720], [900, 500], [600, 400], [420, 820]]) { await size(w, h); await sleep(1200); await shot(`hangar-${w}x${h}.png`); }
await size(1280, 720);
console.log("shots done"); for (const c of "back") await press(c); console.log("back typed");}
await sleep(500);
console.log("play"); for (const c of "play") await press(c);
for (let i = 0; i < 100; i++) { const s = await state().catch(() => null); if (s && s.enemies !== undefined) break; await sleep(100); }
const t0 = Date.now();
while (Date.now() - t0 < 300000) {
  const s = await state();

  if (s.stageStatus === "break") break;
  if (Date.now() - (globalThis.lastLog||0) > 4000) { globalThis.lastLog = Date.now(); console.log(JSON.stringify({st: s.stageStatus, n: (s.enemies||[]).length, lives: s.lives, boss: s.bossSpawned, focus: s.focus, phase: s.phase, w: (s.enemies||[]).slice(0,3).map(e=>e.word+':'+e.distance.toFixed(1))})); }
  const es = (s.enemies || []).filter((e) => e.distance < 9.5).slice().sort((a, b) => a.distance - b.distance);
  if (es.length) { const k0 = s.kills; for (const c of es[0].word) await press(c); for (let i = 0; i < 60; i++) { await sleep(100); const t = await state(); if (t.kills > k0 || t.stageStatus === "break") break; } }
  else await sleep(150);
}
const s = await state(); console.log("stageStatus", s.stageStatus, "points", s.roundPoints);
await sleep(500);
for (const [w, h] of [[1280, 720], [900, 500], [600, 400], [420, 820]]) { await size(w, h); await sleep(1200); await shot(`outpost-${w}x${h}.png`); }
await size(1280, 720); await sleep(300);
console.log("outposts shot");
await size(1280, 720); await sleep(500);
for (const c of "next") await press(c);
for (let i = 0; i < 6; i++) { await shot(`shot-in-flight-${i}.png`); const t = await state(); console.log(i, t.stageStatus, t.currentStage); await sleep(300); }
fin(errors.length ? 1 : 0, errors.length ? "errors: " + errors.join("\n") : "done");
