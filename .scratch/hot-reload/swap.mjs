// usage: node swap.mjs [N edits] [play]   -- open page, (optionally play), touch a source file N times, time each swap
import { spawn } from "node:child_process";
import { mkdtempSync, utimesSync, readFileSync, writeFileSync } from "node:fs";
const DBG = "/Users/joaorodrigues/devs/type-wizard/common/src/Game/Debug.hs"; const dbg0 = readFileSync(DBG, "utf8");
import { tmpdir } from "node:os";
import { join } from "node:path";
const N = +(process.argv[2] ?? 3), PLAY = process.argv[3] === "play";
const FILE = "/Users/joaorodrigues/devs/type-wizard/frontend/src/Frontend/Words.hs";
const port = 9400 + Math.floor(Math.random() * 300);
const chrome = spawn("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", [
  "--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${mkdtempSync(join(tmpdir(), "tw-"))}`,
  "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--no-first-run", "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let wsu; for (let i = 0; i < 60 && !wsu; i++) { try { wsu = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.type === "page")?.webSocketDebuggerUrl; } catch {} await sleep(250); }
const ws = new WebSocket(wsu); await new Promise((r) => (ws.onopen = r));
let id = 0; const pend = new Map(); const errs = [];
ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { pend.get(d.id)(d); pend.delete(d.id); } else if (d.method === "Runtime.exceptionThrown") errs.push(d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text); };
const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pend.set(i, (d) => (d.error ? rej(new Error(JSON.stringify(d.error))) : res(d.result))); ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async (e) => { const r = await send("Runtime.evaluate", { expression: e, returnByValue: true }); return r.result?.value; };
const until = async (what, e, ms = 30000) => { const t = Date.now(); while (Date.now() - t < ms) { try { if (await ev(e)) return Date.now() - t; } catch {} await sleep(20); } throw new Error("timeout: " + what); };
setTimeout(() => { console.log("global timeout"); chrome.kill(); process.exit(2); }, 240000);
await send("Page.enable"); await send("Runtime.enable");
await send("Emulation.setDeviceMetricsOverride", { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });
await send("Page.navigate", { url: "http://localhost:3003/?hook" });
console.log("first frame", await until("first frame", "window.TypeWizardRenderer && window.TypeWizardRenderer.stats.draws > 0"), "ms");
const press = (k) => send("Input.dispatchKeyEvent", { type: "keyDown", key: k, text: k }).then(() => send("Input.dispatchKeyEvent", { type: "keyUp", key: k }));
if (PLAY) { for (const c of "play") { await press(c); await sleep(50); } await until("play", "window.TypeWizardGame && JSON.stringify(window.TypeWizardGame.state()).length > 0"); console.log("state", (await ev("JSON.stringify(window.TypeWizardGame.state())")).slice(0, 200)); }
if (PLAY) await sleep(+(process.env.WAIT ?? 8000));
const st = async () => (await ev("JSON.stringify(window.TypeWizardGame.state())"));
for (let k = 1; k <= N; k++) {
  const before = PLAY ? await st() : "";
  const gen0 = await ev("window.__twGen"); const nav0 = await ev("performance.timeOrigin");
  const t0 = Date.now(); const now = new Date(); if (process.env.MARK) { writeFileSync(DBG, dbg0.replace('  , "lives" .= st.lives', `  , "lives" .= st.lives\n  , "mark" .= (${k} :: Int)`)); } else utimesSync(FILE, now, now);
  const tSwap = await until("swap", `window.__twGen > ${gen0}`, 60000); const t1 = Date.now() - t0;
  await until("draw", `document.querySelector('main')||document.querySelector('canvas')`, 10000);
  const d0 = await ev("window.TypeWizardRenderer.stats.draws"); await until("draw after", `window.TypeWizardRenderer.stats.draws > ${d0 + 1}`, 10000);
  const t2 = Date.now() - t0;
  const heap = await ev("Math.round(performance.memory.usedJSHeapSize/1e6)"); const rss = (await import("node:child_process")).execSync("ps -o rss= -p $(pgrep -f 'ghc.*frontend-dev|dist-newstyle/dev' | tail -1) 2>/dev/null || true").toString().trim(); const dr0 = await ev("window.TypeWizardRenderer.stats.draws"); await sleep(1000); const fps = (await ev("window.TypeWizardRenderer.stats.draws")) - dr0;
  console.log(`heapMB ${heap} ghcRSS_KB ${rss} fps ${fps}`);
  console.log(`edit ${k}: swap ${t1} ms, first new draw ${t2} ms, same document: ${(await ev("performance.timeOrigin")) === nav0}`);
  if (PLAY) { await sleep(300); if (process.env.MARK) console.log(" mark in state:", JSON.parse(await st()).mark); const pick = (j) => { const o = JSON.parse(j); return Object.fromEntries(Object.entries(o).filter(([k, v]) => typeof v !== "object" ).slice(0, 400)); }; const b = pick(before), a = pick(await st()); const diff = Object.keys(b).filter((k) => JSON.stringify(b[k]) !== JSON.stringify(a[k])).map((k) => `${k}: ${b[k]} -> ${a[k]}`); console.log(" scalar fields", Object.keys(b).length, "differing:", diff.slice(0, 12)); }
  await sleep(500);
}
if (process.env.MARK) writeFileSync(DBG, dbg0);
console.log("errors:", errs.slice(0, 5));
chrome.kill(); process.exit(0);
