'use strict';
// LOCAL ONLY: a pretend Firebase Cloud Messaging server for the push-dispatcher tests. No Firebase project, no real push, no real key.
//   node scripts/local/fake_fcm.js [--port 9099] [--host 127.0.0.1]
// It answers the OAuth token call and the HTTP v1 send call, records every request in memory, and can be told how to treat a token.
//   POST /token                             -> {access_token, expires_in}   (the JWT assertion is recorded; its three parts are checked)
//   POST /v1/projects/<id>/messages:send    -> 200 {name}, or the behaviour set for the message's token
//   GET  /sent                              -> every recorded send (token, message, project, time)
//   GET  /oauth                             -> every recorded token request
//   POST /reset                             -> forget everything (sent list, behaviours)
//   POST /behave {token, mode, times?}      -> mode: ok | unregistered | invalid | 429 | 500 | 401 | timeout ; times = how many sends it applies to (default: always)
// The dispatcher reaches it only when FMW_ENV=local and FCM_API_BASE / FCM_TOKEN_URL point here (a hosted function ignores both).
const http = require('node:http');

function startFakeFcm({ port = 9099, host = '127.0.0.1' } = {}) {
  let sent = [], oauth = [], behave = new Map(), seq = 0;
  const FAKE_ACCESS = 'fake-access-token';
  const readBody = (req) => new Promise((res) => { const c = []; req.on('data', (d) => c.push(d)); req.on('end', () => res(Buffer.concat(c).toString('utf8'))); });
  const send = (res, status, obj) => { const t = obj === undefined ? '' : JSON.stringify(obj); res.writeHead(status, { 'content-type': 'application/json' }); res.end(t); };
  const server = http.createServer(async (req, res) => {
    const url = new URL(req.url, 'http://x');
    try {
      if (req.method === 'GET' && url.pathname === '/health') return send(res, 200, { ok: true });
      if (req.method === 'GET' && url.pathname === '/sent') return send(res, 200, sent);
      if (req.method === 'GET' && url.pathname === '/oauth') return send(res, 200, oauth);
      if (req.method === 'POST' && url.pathname === '/reset') { sent = []; oauth = []; behave = new Map(); return send(res, 200, { ok: true }); }
      if (req.method === 'POST' && url.pathname === '/behave') { const b = JSON.parse(await readBody(req)); behave.set(b.token, { mode: b.mode, times: b.times ?? Infinity }); return send(res, 200, { ok: true }); }
      if (req.method === 'POST' && url.pathname === '/token') {
        const form = new URLSearchParams(await readBody(req));
        const assertion = form.get('assertion') || '';
        oauth.push({ at: Date.now(), grant_type: form.get('grant_type'), assertion, parts: assertion.split('.').length });
        return send(res, 200, { access_token: FAKE_ACCESS, expires_in: 3600, token_type: 'Bearer' });
      }
      const m = /^\/v1\/projects\/([^/]+)\/messages:send$/.exec(url.pathname);
      if (req.method === 'POST' && m) {
        const auth = req.headers.authorization || '';
        const body = JSON.parse(await readBody(req) || '{}');
        const message = body.message || {};
        const b = behave.get(message.token);
        let mode = 'ok';
        if (b && b.times > 0) { mode = b.mode; b.times--; }
        if (auth !== 'Bearer ' + FAKE_ACCESS) mode = '401';
        sent.push({ at: Date.now(), project: m[1], token: message.token, message, mode, auth_ok: auth === 'Bearer ' + FAKE_ACCESS });
        if (mode === 'ok') return send(res, 200, { name: `projects/${m[1]}/messages/${++seq}` });
        if (mode === 'unregistered') return send(res, 404, { error: { code: 404, status: 'NOT_FOUND', details: [{ '@type': 'type.googleapis.com/google.firebase.fcm.v1.FcmError', errorCode: 'UNREGISTERED' }] } });
        if (mode === 'invalid') return send(res, 400, { error: { code: 400, status: 'INVALID_ARGUMENT', message: 'The registration token is not a valid FCM registration token' } });
        if (mode === '429') return send(res, 429, { error: { code: 429, status: 'RESOURCE_EXHAUSTED' } });
        if (mode === '500') return send(res, 500, { error: { code: 500, status: 'INTERNAL' } });
        if (mode === '401') return send(res, 401, { error: { code: 401, status: 'UNAUTHENTICATED' } });
        if (mode === 'timeout') return; // never answers: the dispatcher gives up after its own timeout
      }
      send(res, 404, { error: 'not found' });
    } catch (e) { send(res, 500, { error: String(e && e.message) }); }
  });
  return new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(port, host, () => resolve({
      url: `http://${host}:${server.address().port}`, port: server.address().port, server,
      sent: () => sent, oauth: () => oauth,
      reset: () => { sent = []; oauth = []; behave = new Map(); },
      behave: (token, mode, times) => behave.set(token, { mode, times: times ?? Infinity }),
      close: () => new Promise((r) => { server.closeAllConnections?.(); server.close(() => r()); }),
    }));
  });
}
module.exports = { startFakeFcm };

if (require.main === module) {
  const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i > 0 ? process.argv[i + 1] : d; };
  startFakeFcm({ port: Number(arg('port', 9099)), host: arg('host', '127.0.0.1') }).then((f) => console.log('fake FCM listening on ' + f.url));
}
