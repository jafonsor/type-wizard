// usage: node timing.mjs [base-url=http://localhost:8000] [loads=13]
// For each load (fresh Chrome profile, 1280x720, wasm page, ?hook only to read the
// Enemies): the longest rAF gap in the 4 s after the first frame (the Start page
// must stay responsive while the Words are built), then ms from the typed `play`
// to the first frame with an Enemy in the first Round, and the same in a second
// Round of the same page (Escape, play). Each step is bounded; fails with exit 1.
import { spawn } from "node:child_process";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
const base = process.argv[2] ?? "http://localhost:8000";
const loads = Number(process.argv[3] ?? 13);
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function one() {
  const profile = mkdtempSync(join(tmpdir(), "tw-timing-"));
  const port = 9400 + Math.floor(Math.random() * 500);
  const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--no-first-run", "about:blank"], { stdio: "ignore" });
  const fin = () => { try { chrome.kill(); rmSync(profile, { recursive: true, force: true }); } catch {} };
  try {
    let wsUrl; for (let i = 0; i < 80 && !wsUrl; i++) { try { wsUrl = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.type === "page")?.webSocketDebuggerUrl; } catch {} await sleep(250); }
    const ws = new WebSocket(wsUrl); await new Promise((r) => (ws.onopen = r));
    let id = 0; const pend = new Map();
    ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { pend.get(d.id)(d); pend.delete(d.id); } };
    const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pend.set(i, (d) => (d.error ? rej(new Error(JSON.stringify(d.error))) : res(d.result))); ws.send(JSON.stringify({ id: i, method, params })); });
    const ev = async (e, p = false) => (await send("Runtime.evaluate", { expression: e, returnByValue: true, awaitPromise: p })).result?.value;
    const press = async (c) => { await send("Input.dispatchKeyEvent", { type: "keyDown", key: c, ...(c.length === 1 ? { text: c } : {}) }); await send("Input.dispatchKeyEvent", { type: "keyUp", key: c }); };
    await send("Page.enable"); await send("Runtime.enable");
    await send("Emulation.setDeviceMetricsOverride", { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });
    await send("Page.addScriptToEvaluateOnNewDocument", { source: `window.__gaps=[];window.__last=0;(function t(n){if(window.__last)window.__gaps.push(n-window.__last);window.__last=n;requestAnimationFrame(t)})(performance.now())` });
    await send("Page.navigate", { url: base + "/?hook" });
    for (let i = 0; i < 200 && !(await ev("window.TypeWizardRenderer && window.TypeWizardRenderer.stats.draws > 0")); i++) await sleep(100);
    await ev("window.__gaps.length=0");
    await sleep(4000);
    const maxGap = await ev("Math.max(...window.__gaps)");
    const measure = async () => {
      // arm a promise in the page, then type play, and wait for it
      await ev(`window.__p=new Promise((res)=>{window.__arm=()=>{const t0=performance.now();const w=()=>{const s=window.TypeWizardGame.state();if(s&&s.enemies&&s.enemies.length>0)res(performance.now()-t0);else requestAnimationFrame(w)};requestAnimationFrame(w)}})`);
      await ev("window.__arm()");
      for (const c of "play") await press(c);
      return await ev("Promise.race([window.__p,new Promise((r)=>setTimeout(()=>r(-1),8000))])", true);
    };
    const first = await measure();
    await press("Escape"); await sleep(1500);
    const second = await measure();
    return { maxGap, first, second };
  } finally { fin(); }
}
const med = (a) => [...a].sort((x, y) => x - y)[Math.floor(a.length / 2)];
const rows = [];
for (let i = 0; i < loads; i++) { const r = await one(); console.log(i + 1, JSON.stringify(r)); rows.push(r); }
const f = rows.map((r) => r.first), s = rows.map((r) => r.second), g = rows.map((r) => r.maxGap);
console.log(`first Round ms: ${Math.min(...f).toFixed(0)}-${Math.max(...f).toFixed(0)} median ${med(f).toFixed(0)}`);
console.log(`later Round ms: ${Math.min(...s).toFixed(0)}-${Math.max(...s).toFixed(0)} median ${med(s).toFixed(0)}`);
console.log(`first minus later (median of differences): ${med(rows.map((r) => r.first - r.second)).toFixed(0)} ms`);
console.log(`longest rAF gap while the Start page shows: ${Math.min(...g).toFixed(0)}-${Math.max(...g).toFixed(0)} median ${med(g).toFixed(0)} ms`);
if (rows.some((r) => r.first < 0 || r.second < 0)) { console.log("FAIL: a Round showed no Enemy within 8 s"); process.exit(1); }
