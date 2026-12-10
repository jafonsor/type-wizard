// One-off browser step runner for a staged URL (bounded, fails fast):
//   node tools/shoot-url.mjs '<url>' [--size WxH] [--shot file.png] [--ls key=json]
//        [--click selector] [--key Escape] [--wait ms] [--eval "js expression"] [--gpu-off]
// Opens a blank page of the origin, sets each --ls value in localStorage, loads
// the url, waits (at most 15 s) for the first frame or, with --gpu-off, for the
// page to settle, then runs --click, --key, --eval and --shot in the order given.
// Prints each --eval result and any console error; exit 1 on a miss.
import { spawn } from "node:child_process";
import { mkdtempSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const args = process.argv.slice(2);
const url = args[0];
const CHROME = process.env.CHROME ?? (process.platform === "darwin"
  ? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" : "google-chrome");
const gpuOff = args.includes("--gpu-off");
const profile = mkdtempSync(join(tmpdir(), "tw-shoot-"));
const port = 9400 + Math.floor(Math.random() * 500);
const chrome = spawn(CHROME, [
  "--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`,
  ...(gpuOff ? ["--disable-gpu", "--disable-3d-apis"] : ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"]),
  "--no-first-run", "--no-default-browser-check", "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const errors = [];
const done = (code, msg) => { console.log(msg); try { chrome.kill(); rmSync(profile, { recursive: true, force: true }); } catch {} process.exit(code); };
setTimeout(() => done(1, "FAIL: timeout (60 s)"), 60000);

let wsUrl;
for (let i = 0; i < 80 && !wsUrl; i++) {
  try { wsUrl = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.type === "page")?.webSocketDebuggerUrl; } catch {}
  await sleep(250);
}
if (!wsUrl) done(1, "FAIL: Chrome did not start");
const ws = new WebSocket(wsUrl); await new Promise((r) => (ws.onopen = r));
let id = 0; const pend = new Map();
ws.onmessage = (m) => {
  const d = JSON.parse(m.data);
  if (d.id && pend.has(d.id)) { pend.get(d.id)(d); pend.delete(d.id); }
  else if (d.method === "Runtime.exceptionThrown") errors.push("exception: " + (d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text));
  else if (d.method === "Runtime.consoleAPICalled" && d.params.type === "error") errors.push("console.error: " + d.params.args.map((a) => a.value ?? a.description).join(" "));
};
const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pend.set(i, (d) => (d.error ? rej(new Error(JSON.stringify(d.error))) : res(d.result))); ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async (e) => (await send("Runtime.evaluate", { expression: e, returnByValue: true })).result?.value;
const until = async (what, e, ms) => { const t = Date.now(); while (Date.now() - t < ms) { try { const v = await ev(e); if (v) return v; } catch {} await sleep(50); } done(1, `FAIL: timed out waiting for ${what}` + (errors.length ? "\n" + errors.join("\n") : "")); };

await send("Page.enable"); await send("Runtime.enable");
const sz = args.includes("--size") ? args[args.indexOf("--size") + 1].split("x").map(Number) : [1280, 720];
await send("Emulation.setDeviceMetricsOverride", { width: sz[0], height: sz[1], deviceScaleFactor: 1, mobile: false });
const lses = args.flatMap((a, i) => (args[i - 1] === "--ls" ? [a] : []));
if (lses.length) {
  await send("Page.navigate", { url: new URL(url).origin + "/?blank" });
  await sleep(1500);
  for (const kv of lses) { const k = kv.slice(0, kv.indexOf("=")); const v = kv.slice(kv.indexOf("=") + 1); await ev(`localStorage.setItem(${JSON.stringify(k)}, ${JSON.stringify(v)})`); }
}
await send("Page.navigate", { url });
if (gpuOff) await sleep(4000);
else await until("the first frame", "window.TypeWizardRenderer && window.TypeWizardRenderer.stats.draws > 0", 15000);
await sleep(1200);
for (let i = 1; i < args.length; i++) {
  const a = args[i], v = args[i + 1];
  if (a === "--click") { await until(`${v}`, `!!document.querySelector(${JSON.stringify(v)})`, 2000); await ev(`document.querySelector(${JSON.stringify(v)}).click()`); await sleep(500); }
  else if (a === "--key") { await send("Input.dispatchKeyEvent", { type: "keyDown", key: v, code: v }); await send("Input.dispatchKeyEvent", { type: "keyUp", key: v, code: v }); await sleep(500); }
  else if (a === "--wait") await sleep(Number(v));
  else if (a === "--eval") console.log("eval:", JSON.stringify(await ev(v)));
  else if (a === "--shot") writeFileSync(v, Buffer.from((await send("Page.captureScreenshot", { format: "png" })).data, "base64"));
}
if (errors.length) done(1, "FAIL:\n" + errors.slice(0, 10).join("\n"));
done(0, "PASS");
