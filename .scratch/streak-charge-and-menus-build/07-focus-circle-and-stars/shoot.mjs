// Staged shot of the Focus circle: node shoot.mjs <staged-url> <out.png> <WxH> [letters] [wordIndex]
// Opens the staged page, waits for the state hook, types the first `letters`
// (default 1) of the Word of the first Enemy with a Power or Comet, shoots, prints the reach.
import { spawn } from "node:child_process";
import { mkdtempSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
const [base, out, size = "1280x720", letters = "1"] = process.argv.slice(2);
const [winW, winH] = size.split("x").map(Number);
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const profile = mkdtempSync(join(tmpdir(), "tw-focus-"));
const port = 9400 + Math.floor(Math.random() * 500);
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--no-first-run", "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const errors = [];
const done = (code, msg) => { console.log(msg); try { chrome.kill(); rmSync(profile, { recursive: true, force: true }); } catch {} process.exit(code); };
setTimeout(() => done(1, "FAIL: timeout (40 s)"), 40000);
let wsUrl;
for (let i = 0; i < 80 && !wsUrl; i++) { try { wsUrl = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.type === "page")?.webSocketDebuggerUrl; } catch {} await sleep(250); }
if (!wsUrl) done(1, "FAIL: Chrome did not start");
const ws = new WebSocket(wsUrl); await new Promise((r) => (ws.onopen = r));
let id = 0; const pend = new Map();
ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { pend.get(d.id)(d); pend.delete(d.id); } else if (d.method === "Runtime.exceptionThrown") errors.push("exception: " + (d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text)); else if (d.method === "Runtime.consoleAPICalled" && d.params.type === "error") errors.push("console.error: " + d.params.args.map((a) => a.value ?? a.description).join(" ")); };
const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pend.set(i, (d) => (d.error ? rej(new Error(JSON.stringify(d.error))) : res(d.result))); ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async (e) => (await send("Runtime.evaluate", { expression: e, returnByValue: true })).result?.value;
const until = async (what, e, ms = 15000) => { const fail = async () => { try { return JSON.stringify((await state()).enemies.map((x) => [x.word, x.power, x.distance])); } catch { return "?"; } }; const t = Date.now(); while (Date.now() - t < ms) { try { const v = await ev(e); if (v) return v; } catch {} await sleep(50); } done(1, `FAIL: timed out waiting for ${what}: ${await fail()}`); };
const press = async (c) => { await send("Input.dispatchKeyEvent", { type: "keyDown", key: c, text: c }); await send("Input.dispatchKeyEvent", { type: "keyUp", key: c }); };
const state = async () => JSON.parse(await ev("JSON.stringify(window.TypeWizardGame.state())"));
await send("Page.enable"); await send("Runtime.enable");
await send("Emulation.setDeviceMetricsOverride", { width: winW, height: winH, deviceScaleFactor: 1, mobile: false });
await send("Page.navigate", { url: base.includes("hook") ? base : base + "&hook" });
await until("the first frame", "window.TypeWizardRenderer && window.TypeWizardRenderer.stats.draws > 0");
await until("a Power Enemy or Comet", "(window.TypeWizardGame.state().enemies || []).some((e) => (e.power || e.comet) && e.distance < 16)", 25000);
const target = (await state()).enemies.find((e) => (e.power || e.comet) && e.distance < 16);
for (const c of target.word.slice(0, Number(letters))) await press(c);
await sleep(1200);
const st = await state();
writeFileSync(out, Buffer.from((await send("Page.captureScreenshot", { format: "png" })).data, "base64"));
if (errors.length) done(1, "FAIL:\n" + errors.join("\n"));
done(0, `PASS ${size} word ${target.word} power ${target.power} comet ${target.comet} focus ${JSON.stringify(st.focus)} reach ${JSON.stringify(st.reach)}`);
