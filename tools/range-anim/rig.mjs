#!/usr/bin/env node
/*
 * Films tools/range-anim/page.html frame by frame in a headless Brave (method of Beryl's intro rig,
 * Paladium/work/igpu/publication/beryl-intro/outils/rig.mjs): the page draws the requested instant
 * (window.__seek(t)), so every frame is exact whatever the machine's speed.
 *
 *   node rig.mjs frames <page.html> <folder> --times=0.5,2,6 [--query=bg=green&growth=4]
 *   node rig.mjs anim   <page.html> <folder> --fps=24 [--query=...]       (every frame, f00000.png ...)
 *
 * Renders on the processor (SwiftShader), not the graphics card, so PK's game is not disturbed.
 * Run it under `nice -n 19 taskset -c 1-3` (tools/range_anim.py does).
 */

import { spawn, execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { setTimeout as sleep } from 'node:timers/promises';

const [mode, page, out, ...rest] = process.argv.slice(2);
if (!['frames', 'anim'].includes(mode) || !page || !out) {
	console.error('usage: rig.mjs frames|anim <page.html> <folder> [--options]');
	process.exit(2);
}
const opt = Object.fromEntries(rest.map((a) => a.replace(/^--/, '').split(/=(.*)/s).slice(0, 2)));

const profile = mkdtempSync(join(tmpdir(), 'gg-range-brave-'));
const brave = spawn('brave', ['--headless=new', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--enable-webgl',
	'--allow-file-access-from-files', '--no-first-run', '--hide-scrollbars', `--user-data-dir=${profile}`,
	'--remote-debugging-port=0', '--window-size=1280,720', 'about:blank'], { stdio: 'ignore' });
const release = () => {
	brave.kill('SIGKILL');
	try { execFileSync('pkill', ['-KILL', '-f', `--user-data-dir=${profile}`], { stdio: 'ignore' }); } catch {}
	rmSync(profile, { recursive: true, force: true });
};
process.on('exit', release);
for (const signal of ['SIGTERM', 'SIGINT', 'SIGHUP']) process.on(signal, () => process.exit(1));

let port = 0;
for (let i = 0; i < 100 && !port; i++) {
	try { port = Number(readFileSync(join(profile, 'DevToolsActivePort'), 'utf8').split('\n')[0]); } catch { await sleep(100); }
}
if (!port) throw new Error('Brave did not open its port');
let target;
for (let i = 0; i < 80 && !target; i++) {
	target = await fetch(`http://127.0.0.1:${port}/json`).then((r) => r.json()).then((l) => l.find((t) => t.type === 'page')).catch(() => undefined);
	if (!target) await sleep(100);
}
const ws = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((ok, ko) => { ws.onopen = ok; ws.onerror = () => ko(new Error('DevTools socket refused')); });
let id = 0;
const pending = new Map();
ws.onmessage = (event) => {
	const m = JSON.parse(event.data);
	const w = pending.get(m.id);
	if (!w) return;
	pending.delete(m.id);
	if (m.error) w.ko(new Error(`${w.method}: ${m.error.message}`)); else w.ok(m.result);
};
const send = (method, params = {}) => new Promise((ok, ko) => {
	const n = ++id;
	pending.set(n, { ok, ko, method });
	ws.send(JSON.stringify({ id: n, method, params }));
});
const evaluate = async (expression) => {
	const r = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true });
	if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails));
	return r.result?.value;
};
await send('Page.enable');
await send('Runtime.enable');
await send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });

const base = pathToFileURL(resolve(page)).href;
const query = opt.query ? `&${opt.query}` : '';
async function load(t) {
	await send('Page.navigate', { url: `${base}?t=${t}${query}` });
	for (let i = 0; i < 600; i++) {
		if (await evaluate('window.__ready === true').catch(() => false)) return;
		await sleep(100);
	}
	throw new Error(`t=${t}: the page never set window.__ready`);
}
const shoot = async (file) => {
	const r = await send('Page.captureScreenshot', { format: 'png' });
	writeFileSync(file, Buffer.from(r.data, 'base64'));
};
const report = async () => {
	const errors = await evaluate('JSON.stringify(window.__errors ?? [])').catch(() => '[]');
	const gl = await evaluate(`(() => { const c = document.createElement('canvas').getContext('webgl2'); const d = c && c.getExtension('WEBGL_debug_renderer_info'); return d ? c.getParameter(d.UNMASKED_RENDERER_WEBGL) : '?'; })()`).catch(() => '?');
	console.log(`renderer: ${gl}`);
	if (errors !== '[]') { console.log(`PAGE ERRORS: ${errors}`); process.exit(1); }
};

mkdirSync(out, { recursive: true });
if (mode === 'frames') {
	for (const t of (opt.times ?? '0.3,1.2,3,6').split(',').map(Number)) {
		await load(t);
		const file = join(out, `t${String(t).replace('.', '_')}.png`);
		await shoot(file);
		console.log(`t=${t} -> ${file}`);
	}
	await report();
	process.exit(0);
}

const fps = Number(opt.fps ?? 24);
await load(0);
const duration = await evaluate('window.__duration');
const total = Math.round(duration * fps);
for (let i = 0; i < total; i++) {
	await evaluate(`Promise.resolve(window.__seek(${(i / fps).toFixed(4)})).then(() => new Promise((r) => requestAnimationFrame(() => r(1))))`);
	await shoot(join(out, `f${String(i).padStart(5, '0')}.png`));
	if (i % fps === 0) console.log(`${(i / fps).toFixed(1)} s`);
}
await report();
writeFileSync(join(out, 'timing.json'), JSON.stringify({ fps, duration, frames: total }) + '\n');
console.log(`${total} frames, ${duration.toFixed(2)} s at ${fps} fps -> ${resolve(out)}`);
process.exit(0);
