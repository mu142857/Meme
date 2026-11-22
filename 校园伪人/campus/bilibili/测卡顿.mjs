// 测卡顿：无界面 Chrome 打开网页版，CPU 降速、装成安卓手机，把控制台输出（HITCH / FPS / bot:）存成文件。
// 配合 Scenes/playthrough.gd（机器人试玩）和 Scenes/hitch_check.gd（每帧量时间）用，做法见《Bilibili Toy 使用手册》第七节。
//   node bilibili/测卡顿.mjs <网址> <CPU 降速倍数> <秒> <输出文件>
//   node bilibili/测卡顿.mjs http://localhost:8766/index.html 6 200 x6.log
// 为什么不用应用内浏览器 / 自己的 Chrome 标签：窗口被挡住或在后台时浏览器会把帧率压到 1 帧/秒，量出来全是假的 1000ms 卡顿。
import { spawn } from 'node:child_process';
import { writeFileSync, appendFileSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const [url, rate = '1', secs = '300', out = 'cdp.log'] = process.argv.slice(2);
const port = 9333 + Math.floor(Math.random() * 500);
const prof = mkdtempSync(join(process.env.TMPDIR || tmpdir(), 'chr-'));
const chrome = spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', [
  '--headless=new', `--remote-debugging-port=${port}`, `--user-data-dir=${prof}`,
  '--no-first-run', '--no-default-browser-check', '--disable-background-timer-throttling',
  '--disable-renderer-backgrounding', '--disable-backgrounding-occluded-windows',
  '--autoplay-policy=no-user-gesture-required', '--enable-unsafe-swiftshader', '--use-angle=metal',
  'about:blank'], { stdio: 'ignore' });
// 退出时删掉这次的临时 Chrome 配置：每个约 150M，以前不删，一个月在系统临时文件夹里攒了 70G。
// 正常跑完、超时 process.exit、Ctrl-C、被外面 kill 都会走到这里。
const cleanTmp = () => { try { chrome.kill('SIGKILL'); } catch (e) {} for (const d of [prof]) try { rmSync(d, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 }); } catch (e) {} };
process.on('exit', cleanTmp);
for (const s of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.on(s, () => process.exit(130));

writeFileSync(out, `# ${url} cpu x${rate} ${secs}s\n`);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let targets;
for (let i = 0; i < 50; i++) {
  try { targets = await (await fetch(`http://127.0.0.1:${port}/json`)).json(); break; } catch { await sleep(200); }
}
const page = targets.find((t) => t.type === 'page');
const ws = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((r) => ws.addEventListener('open', r));
let id = 0;
const pending = new Map();
const send = (method, params = {}) => new Promise((res) => { const i = ++id; pending.set(i, res); ws.send(JSON.stringify({ id: i, method, params })); });
const t0 = Date.now();
ws.addEventListener('message', (ev) => {
  const m = JSON.parse(ev.data);
  if (m.id && pending.has(m.id)) { pending.get(m.id)(m.result); pending.delete(m.id); return; }
  if (m.method === 'Runtime.consoleAPICalled') {
    const text = m.params.args.map((a) => a.value ?? a.description ?? '').join(' ');
    appendFileSync(out, `[${((Date.now() - t0) / 1000).toFixed(1)}s] ${text}\n`);
  } else if (m.method === 'Runtime.exceptionThrown') {
    appendFileSync(out, `[EXC] ${JSON.stringify(m.params.exceptionDetails).slice(0, 300)}\n`);
  }
});
await send('Runtime.enable');
await send('Page.enable');
await send('Emulation.setUserAgentOverride', { userAgent: 'Mozilla/5.0 (Linux; Android 12; Phone) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36' });
await send('Emulation.setDeviceMetricsOverride', { width: 740, height: 360, deviceScaleFactor: 3, mobile: true });
await send('Emulation.setCPUThrottlingRate', { rate: Number(rate) });
await send('Page.navigate', { url });
await sleep(Number(secs) * 1000);
appendFileSync(out, '# done\n');
ws.close();
chrome.kill();
process.exit(0);
