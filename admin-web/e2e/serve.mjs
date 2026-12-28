// Builds the site against the LOCAL Supabase stack (keys read from the stack, public ones only) and serves it with `vite preview`.
import { createRequire } from 'node:module';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import path from 'node:path';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.join(here, '..');
const require = createRequire(import.meta.url);
const { localKeys } = require(path.join(root, '..', 'scripts', 'local', 'create_admin_user.js'));
const k = localKeys();
const env = { ...process.env, VITE_SUPABASE_URL: k.url, VITE_SUPABASE_PUBLISHABLE_KEY: k.anon, VITE_ENV_LABEL: 'LOCAL', VITE_CONFIG_NATIVE_IGNORE_WARNING: 'true' };
const vite = path.join(root, 'node_modules', 'vite', 'bin', 'vite.js');
function run(args) {
  return new Promise((resolve, reject) => {
    const p = spawn(process.execPath, [vite, ...args], { cwd: root, env, stdio: 'inherit' });
    p.on('exit', (c) => (c === 0 ? resolve() : reject(new Error('vite ' + args[0] + ' exited ' + c))));
  });
}
await run(['build']);
await run(['preview']);
