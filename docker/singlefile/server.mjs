import http from 'node:http';
import { spawn } from 'node:child_process';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const port = Number(process.env.PORT || 3000);
const command = process.env.SINGLEFILE_COMMAND || 'single-file';
const browserExecutablePath = process.env.SINGLEFILE_BROWSER_EXECUTABLE_PATH || '';
const timeoutMs = Number(process.env.SINGLEFILE_TIMEOUT_MS || 180000);
const maxBuffer = Number(process.env.SINGLEFILE_MAX_BUFFER || 80 * 1024 * 1024);
// 并发信号量：超限排队，队列也满时明确返回背压，避免 N 个 Chromium 同时把内存打爆。
const maxConcurrency = Math.max(1, Number(process.env.SINGLEFILE_MAX_CONCURRENCY || 2));
const maxQueue = Math.max(1, Number(process.env.SINGLEFILE_MAX_QUEUE || 20));

let activeCaptures = 0;
const waitQueue = [];

function acquireSlot() {
  if (activeCaptures < maxConcurrency) {
    activeCaptures += 1;
    return Promise.resolve();
  }
  if (waitQueue.length >= maxQueue) {
    return Promise.reject(Object.assign(new Error('singlefile_busy'), { busy: true }));
  }
  return new Promise((resolve) => {
    waitQueue.push(() => {
      activeCaptures += 1;
      resolve();
    });
  });
}

function releaseSlot() {
  activeCaptures = Math.max(0, activeCaptures - 1);
  const next = waitQueue.shift();
  if (next) next();
}

function writeJson(res, status, payload, extraHeaders = {}) {
  const body = JSON.stringify(payload);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(body),
    ...extraHeaders,
  });
  res.end(body);
}

function readJson(req) {
  return new Promise((resolve, reject) => {
    let body = '';
    req.setEncoding('utf8');
    req.on('data', (chunk) => {
      body += chunk;
      if (body.length > 1024 * 1024) {
        reject(new Error('请求体过大'));
        req.destroy();
      }
    });
    req.on('end', () => {
      try {
        resolve(body ? JSON.parse(body) : {});
      } catch {
        reject(new Error('请求 JSON 格式不正确'));
      }
    });
    req.on('error', reject);
  });
}

function normalizeUrl(rawUrl) {
  if (typeof rawUrl !== 'string' || !rawUrl.trim()) throw new Error('缺少 url');
  const url = new URL(rawUrl.trim());
  if (!['http:', 'https:'].includes(url.protocol)) throw new Error('仅支持 http/https 链接');
  return url.toString();
}

const desktopUserAgent =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

function getSingleFileArgs(url, outputPath, options = {}) {
  const viewport = options.viewport || {};
  const args = [
    url,
    outputPath,
    `--user-agent=${options.userAgent || desktopUserAgent}`,
    '--browser-arg=--disable-blink-features=AutomationControlled',
    '--browser-arg=--no-sandbox',
    '--browser-arg=--disable-dev-shm-usage',
    '--browser-load-max-time=60000',
    '--browser-capture-max-time=60000',
  ];
  if (browserExecutablePath) {
    args.push(`--browser-executable-path=${browserExecutablePath}`);
  }
  if (Number.isFinite(viewport.width) && Number.isFinite(viewport.height)) {
    args.push(`--browser-arg=--window-size=${viewport.width},${viewport.height}`);
  }
  return args;
}

function killProcessGroup(child) {
  if (!child.pid) return;
  try {
    // detached 启动使子进程成为进程组 leader；负 pid 会连 Chromium 子进程一起杀掉。
    process.kill(-child.pid, 'SIGKILL');
  } catch {
    try { child.kill('SIGKILL'); } catch { /* 已退出 */ }
  }
}

function runSingleFile(args, signal) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, {
      env: process.env,
      detached: true,
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    let stdout = '';
    let stderr = '';
    let settled = false;

    const finish = (error, value) => {
      if (settled) return;
      settled = true;
      clearTimeout(timer);
      if (error) reject(error);
      else resolve(value);
    };

    const timer = setTimeout(() => {
      killProcessGroup(child);
      finish(new Error(`SingleFile 抓取超时（${timeoutMs}ms）`));
    }, timeoutMs);

    const abort = () => {
      killProcessGroup(child);
      finish(new Error('客户端已断开，已终止抓取进程'));
    };
    if (signal) {
      if (signal.aborted) abort();
      else signal.addEventListener('abort', abort, { once: true });
    }

    child.stdout.on('data', (chunk) => {
      stdout += chunk;
      if (stdout.length > maxBuffer) {
        killProcessGroup(child);
        finish(new Error('SingleFile 输出超过缓冲上限'));
      }
    });
    child.stderr.on('data', (chunk) => {
      if (stderr.length < 64 * 1024) stderr += chunk;
    });
    child.on('error', (error) => finish(error));
    child.on('close', (code) => {
      if (code === 0) finish(null, stdout);
      else finish(new Error(stderr.trim() || `single-file exited with code ${code}`));
    });
  });
}

async function capturePage(rawUrl, options = {}, signal) {
  const url = normalizeUrl(rawUrl);
  await acquireSlot();
  const dir = await mkdtemp(join(tmpdir(), 'storing-singlefile-')).catch((error) => {
    releaseSlot();
    throw error;
  });
  const outputPath = join(dir, 'page.html');

  try {
    const stdout = await runSingleFile(getSingleFileArgs(url, outputPath, options), signal);
    const html = await readFile(outputPath, 'utf8').catch(() => stdout || '');
    if (!html.trim()) throw new Error('SingleFile 没有返回 HTML 内容');
    return html;
  } finally {
    releaseSlot();
    await rm(dir, { recursive: true, force: true }).catch(() => undefined);
  }
}

const server = http.createServer(async (req, res) => {
  if (req.method === 'GET' && req.url === '/health') {
    writeJson(res, 200, { ok: true, active: activeCaptures, queued: waitQueue.length });
    return;
  }

  if (req.method !== 'POST' || req.url !== '/capture') {
    writeJson(res, 404, { error: 'Not found' });
    return;
  }

  const controller = new AbortController();
  // 客户端超时断开后立即终止对应 Chromium 进程组，避免空跑占用资源。
  // 监听响应流（而非 req）：请求体读完时 req 会先 close，不能据此误杀采集。
  res.on('close', () => {
    if (!res.writableEnded) controller.abort();
  });

  try {
    const body = await readJson(req);
    const html = await capturePage(body.url, {
      userAgent: typeof body.userAgent === 'string' ? body.userAgent : undefined,
      viewport: body.viewport && typeof body.viewport === 'object' ? body.viewport : undefined,
    }, controller.signal);
    writeJson(res, 200, { html });
  } catch (e) {
    const message = e instanceof Error ? e.message : 'SingleFile 抓取失败';
    const busy = Boolean(e && e.busy);
    writeJson(res, busy ? 503 : 500, { error: message }, busy ? { 'Retry-After': '5' } : {});
  }
});

server.listen(port, '0.0.0.0', () => {
  console.log(`SingleFile capture service listening on ${port} (concurrency=${maxConcurrency}, queue=${maxQueue})`);
});

function shutdown(signal) {
  console.log(`SingleFile capture service received ${signal}, shutting down`);
  server.close(() => process.exit(0));
  setTimeout(() => process.exit(0), 5000).unref();
}
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
