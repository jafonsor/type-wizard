// usage: node shoot.mjs BASE_URL OUT.png  (600x400): plays, types the nearest Words steadily
// for ~5 s so the Rhythm is high, then screenshots the Charge.
import { spawn } from "node:child_process";
import { writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
const [base, out] = process.argv.slice(2);
const port = 9700 + Math.floor(Math.random() * 200);
const chrome = spawn("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", [
  "--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${mkdtempSync(join(tmpdir(), "tw-chrome-"))}`,
  "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--no-first-run", "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let wsUrl;
for (let i = 0; i < 60 && !wsUrl; i++) { try { wsUrl = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.type === "page")?.webSocketDebuggerUrl; } catch {} await sleep(250); }
const ws = new WebSocket(wsUrl); await new Promise((r) => (ws.onopen = r));
let id = 0; const pending = new Map();
ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pending.has(d.id)) { pending.get(d.id)(d); pending.delete(d.id); } };
const send = (method, params = {}) => new Promise((res) => { const i = ++id; pending.set(i, (d) => res(d.result)); ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async (e) => (await send("Runtime.evaluate", { expression: e, returnByValue: true })).result.value;
await send("Emulation.setDeviceMetricsOverride", { width: 600, height: 400, deviceScaleFactor: 1, mobile: false });
await send("Page.navigate", { url: base + "/?hook" }); await sleep(3000);
// a short Rhythm fill (3 s instead of 6) so a few seconds of typing in slow headless Chrome reach a high fill
await ev(`localStorage.setItem('typewizard.local.settings', JSON.stringify({rhythmFill: 3})); true`);
await send("Page.navigate", { url: base + "/?hook" }); await sleep(3000);
const key = async (ch) => { await send("Input.dispatchKeyEvent", { type: "keyDown", key: ch, text: ch, code: "Key" + ch.toUpperCase() }); await send("Input.dispatchKeyEvent", { type: "keyUp", key: ch, code: "Key" + ch.toUpperCase() }); };
for (const c of 'play') await key(c);
await sleep(7000);
for (let i = 0; i < 100; i++) { const st = JSON.parse(await ev(`JSON.stringify(window.TypeWizardGame.state())`)); if (st.enemies.some((x) => x.distance < 9.5)) break; await sleep(300); }
const t0 = Date.now();
while (Date.now() - t0 < 6500) {
  const st = JSON.parse(await ev(`JSON.stringify(window.TypeWizardGame.state())`));
  const e = st.enemies.filter((x) => x.word && x.distance < 9.5).sort((a, b) => a.distance - b.distance)[0];
  if (!e) { await sleep(150); continue; }
  for (const c of e.word) { await key(c); await sleep(90); }
}
const st = JSON.parse(await ev(`JSON.stringify(window.TypeWizardGame.state())`));
console.log(JSON.stringify({ phase: st.phase, stage: st.stage, spawned: st.spawned, charge: st.charge, rhythm: st.rhythm, correct: st.correct, focus: st.focus, e: st.enemies.slice(0,2) }));
writeFileSync(out, Buffer.from((await send("Page.captureScreenshot", { format: "png" })).data, "base64"));
chrome.kill(); process.exit(0);
