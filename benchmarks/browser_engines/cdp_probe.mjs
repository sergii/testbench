import assert from "node:assert/strict";
import http from "node:http";
import { writeFile, readFile, readlink } from "node:fs/promises";
import { createHash } from "node:crypto";

const endpoint = new URL(process.env.TESTBENCH_CDP_URL || "http://127.0.0.1:9222");
assert.equal(endpoint.protocol, "http:");
assert.equal(endpoint.hostname, "127.0.0.1");
assert.ok(!endpoint.username && !endpoint.password);
const expected = process.env.TESTBENCH_CDP_ENGINE;
assert.ok(["obscura", "moli", "lightpanda", "chrome"].includes(expected), "Set TESTBENCH_CDP_ENGINE");
const visual = process.env.TESTBENCH_CDP_VISUAL === "1";
const fixture = http.createServer((_req, res) => {
  res.setHeader("Content-Type", "text/html");
  res.end('<!doctype html><title>Browser lab</title><div id="probe" style="position:fixed;left:17px;top:23px;width:123px;height:47px;background:red">probe</div>');
});
await new Promise((resolve, reject) => {
  fixture.once("error", reject);
  fixture.listen(0, "127.0.0.1", resolve);
});
let ws, targetId, sessionId;
const pending = new Map();
let id = 0;
const evidence = { expected, visual, checks: [], status: "failed" };
function command(method, params = {}, session) {
  return new Promise((resolve, reject) => {
    const key = ++id;
    const timer = setTimeout(() => {
      pending.delete(key);
      reject(new Error(method + " timed out"));
    }, 10000);
    pending.set(key, { resolve, reject, timer });
    ws.send(JSON.stringify({ id: key, method, params, ...(session ? { sessionId: session } : {}) }));
  });
}
try {
  const response = await fetch(new URL("/json/version", endpoint), { signal: AbortSignal.timeout(5000) });
  assert.ok(response.ok, "CDP discovery failed");
  const version = await response.json();
  evidence.discovery = version;
  const socket = new URL(version.webSocketDebuggerUrl);
  assert.ok(["ws:", "wss:"].includes(socket.protocol) && socket.hostname === endpoint.hostname && socket.port === endpoint.port);
  ws = new WebSocket(socket);
  await new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error("CDP connect timeout")), 5000);
    ws.addEventListener("open", () => { clearTimeout(timer); resolve(); }, { once: true });
    ws.addEventListener("error", () => { clearTimeout(timer); reject(new Error("CDP connection failed")); }, { once: true });
  });
  ws.addEventListener("message", event => {
    const msg = JSON.parse(event.data);
    const entry = pending.get(msg.id);
    if (!entry) return;
    pending.delete(msg.id);
    clearTimeout(entry.timer);
    if (msg.error) entry.reject(new Error(JSON.stringify(msg.error)));
    else entry.resolve(msg.result);
  });
  const info = await command("Browser.getVersion");
  evidence.version = info;
  const identity = [version.Browser, version["Moli-Version"] && "moli", info.product].filter(Boolean).join(" ").toLowerCase();
  if (!identity.includes(expected)) {
    assert.equal(expected, "obscura", "Unverified engine identity: " + identity);
    assert.ok(identity.includes("chrome/"), "Unexpected compatibility identity");
    const pid = process.env.TESTBENCH_CDP_PID;
    assert.match(pid || "", /^[0-9]+$/);
    const exe = await readlink("/proc/" + pid + "/exe");
    assert.equal(exe, process.env.BROWSER_BINARY);
    const hash = createHash("sha256").update(await readFile("/proc/" + pid + "/exe")).digest("hex");
    assert.equal(hash, process.env.TESTBENCH_CDP_BINARY_SHA256);
    const argv = (await readFile("/proc/" + pid + "/cmdline", "utf8")).split(String.fromCharCode(0)).filter(Boolean);
    assert.ok(argv.includes("serve") && argv.includes("9222"));
    evidence.identity = { source: "verified-local-process", pid, exe, hash, argv, reported: identity };
  } else {
    evidence.identity = { source: "protocol", reported: identity };
  }
  evidence.checks.push("identity");
  ({ targetId } = await command("Target.createTarget", { url: "about:blank" }));
  ({ sessionId } = await command("Target.attachToTarget", { targetId, flatten: true }));
  const nav = await command("Page.navigate", { url: "http://127.0.0.1:" + fixture.address().port }, sessionId);
  assert.ok(!nav.errorText, nav.errorText);
  async function evaluate(expression) {
    const result = await command("Runtime.evaluate", { expression, returnByValue: true }, sessionId);
    assert.ok(!result.exceptionDetails, "JavaScript exception");
    return result.result.value;
  }
  let loaded = false;
  for (let attempt = 0; attempt < 40; attempt++) {
    if (await evaluate("document.title === 'Browser lab' && !!document.getElementById('probe')")) {
      loaded = true;
      break;
    }
    await new Promise(resolve => setTimeout(resolve, 100));
  }
  assert.ok(loaded, "Fixture did not load");
  assert.equal(await evaluate("document.querySelector('#probe').textContent"), "probe");
  assert.equal(await evaluate("1 + 2"), 3);
  evidence.checks.push("navigation", "DOM", "JavaScript");
  if (visual) {
    const rect = await evaluate("(() => { const r = document.querySelector('#probe').getBoundingClientRect(); return [r.x,r.y,r.width,r.height] })()");
    assert.deepEqual(rect, [17, 23, 123, 47]);
    await evaluate("document.querySelector('#probe').style.width = '191px'");
    assert.equal(await evaluate("document.querySelector('#probe').getBoundingClientRect().width"), 191);
    const result = await command("Page.captureScreenshot", { format: "png" }, sessionId);
    const png = Buffer.from(result.data, "base64");
    assert.equal(png.subarray(0, 8).toString("hex"), "89504e470d0a1a0a");
    assert.ok(png.readUInt32BE(16) > 0 && png.readUInt32BE(20) > 0);
    if (process.env.TESTBENCH_CDP_PNG) await writeFile(process.env.TESTBENCH_CDP_PNG, png);
    evidence.checks.push("geometry", "geometry freshness", "PNG structure");
  }
  evidence.status = "passed";
} catch (error) {
  evidence.error = String(error);
  process.exitCode = 1;
} finally {
  try {
    if (targetId && ws?.readyState === WebSocket.OPEN) await command("Target.closeTarget", { targetId });
  } catch (error) {
    evidence.cleanupError = String(error);
    evidence.status = "failed";
    process.exitCode = 1;
  }
  ws?.close();
  fixture.closeAllConnections();
  await new Promise(resolve => fixture.close(resolve));
  console.log(JSON.stringify(evidence, null, 2));
}
