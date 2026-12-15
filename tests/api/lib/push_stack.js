'use strict';
// LOCAL ONLY test rig for the push-dispatcher: the pretend FCM server (scripts/local/fake_fcm.js) in a throw-away container on the Supabase docker network, and the real
// Edge Function served by `supabase functions serve` with a one-off env file. No Firebase, no real key: the service account is a fresh RSA key made in memory per run.
// The fake runs INSIDE docker (image already present from the Supabase stack, nothing is downloaded) because a Windows firewall can block the container -> host direction.
const { execSync, spawn } = require('node:child_process');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');

const ROOT = path.join(__dirname, '..', '..', '..');
const DOCKER_BIN = process.env.LOCALAPPDATA ? path.join(process.env.LOCALAPPDATA, 'Programs', 'DockerDesktop', 'resources', 'bin') : '';
const ENV = { ...process.env, PATH: DOCKER_BIN + path.delimiter + process.env.PATH, MSYS_NO_PATHCONV: '1' };
const IMAGE = 'public.ecr.aws/supabase/postgres-meta:v0.100.0';       // has node; pulled by `supabase start` already
const NAME = 'fmw_fake_fcm', HOST_PORT = 19099;
const ENV_FILE = path.join(ROOT, 'supabase', '.temp', 'push_fn.env');   // supabase/.temp is git-ignored
const FN_URL = 'http://127.0.0.1:54321/functions/v1/push-dispatcher';
const sh = (cmd) => execSync(cmd, { env: ENV, encoding: 'utf8', stdio: ['pipe', 'pipe', 'pipe'] });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function fj(method, p, body) {
  const r = await fetch('http://127.0.0.1:' + HOST_PORT + p, { method, body: body === undefined ? undefined : JSON.stringify(body) });
  return r.json();
}

async function startFake() {
  try { sh(`docker rm -f ${NAME}`); } catch { /* not there */ }
  sh(`docker run -d --name ${NAME} --network supabase_network_app -p 127.0.0.1:${HOST_PORT}:9099 -v "${path.join(ROOT, 'scripts', 'local')}:/s:ro" --entrypoint node ${IMAGE} /s/fake_fcm.js --host 0.0.0.0 --port 9099`);
  for (let i = 0; i < 40; i++) { try { await fj('GET', '/health'); break; } catch { await sleep(250); } }
  return {
    sent: () => fj('GET', '/sent'), oauth: () => fj('GET', '/oauth'), reset: () => fj('POST', '/reset'),
    behave: (token, mode, times) => fj('POST', '/behave', { token, mode, times }),
    stop: () => { try { sh(`docker rm -f ${NAME}`); } catch { /* ignore */ } },
  };
}

// serve the function with a fresh env file; resolves when it answers with the right key
async function startFunction({ key }) {
  const { privateKey, publicKey } = crypto.generateKeyPairSync('rsa', { modulusLength: 2048, privateKeyEncoding: { type: 'pkcs8', format: 'pem' }, publicKeyEncoding: { type: 'spki', format: 'pem' } });
  const sa = { type: 'service_account', project_id: 'fmw-local-test', client_email: 'fake@fmw-local-test.iam.gserviceaccount.com', private_key: privateKey };
  fs.mkdirSync(path.dirname(ENV_FILE), { recursive: true });
  fs.writeFileSync(ENV_FILE, ['FMW_ENV=local', 'PUSH_FN_KEY=' + key, 'FCM_API_BASE=http://' + NAME + ':9099', 'FCM_TOKEN_URL=http://' + NAME + ':9099/token',
    "FCM_SERVICE_ACCOUNT_JSON='" + JSON.stringify(sa) + "'"].join('\n') + '\n');
  const child = spawn('cmd.exe', ['/c', 'npx', 'supabase', 'functions', 'serve', 'push-dispatcher', '--env-file', ENV_FILE], { cwd: ROOT, env: ENV, stdio: ['ignore', 'pipe', 'pipe'] });
  let log = ''; child.stdout.on('data', (d) => { log += d; }); child.stderr.on('data', (d) => { log += d; });
  const call = (headers) => fetch(FN_URL, { method: 'POST', headers: headers || {} }).then(async (r) => ({ status: r.status, text: await r.text() }));
  let ready = false;
  for (let i = 0; i < 120 && !ready; i++) {
    await sleep(1000);
    try { const r = await call({ authorization: 'Bearer ' + key }); ready = r.status === 200; } catch { /* not up yet */ }
  }
  if (!ready) { child.kill(); throw new Error('the push-dispatcher function did not come up:\n' + log.slice(-1500)); }
  return {
    publicKey, call, log: () => log,
    stop: () => { try { sh(`taskkill /PID ${child.pid} /T /F`); } catch { /* gone */ } try { fs.unlinkSync(ENV_FILE); } catch { /* ignore */ } },
  };
}
module.exports = { startFake, startFunction, FN_URL };
