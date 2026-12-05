'use strict';
// The sentinel scanner used by the seeker-side API tests (S3-43 to S3-49). Every response body (success or error) is passed to scan(); at the end report() says which
// sentinels, if any, were found. selfTest() plants each sentinel in a fake body and proves the scanner finds it, so a clean result is not a blind scanner.
//   const s = makeScanner(); s.addSentinel('address note', 'ZZ-SENTINEL-12'); ... s.scan('feed page 1', bodyText); s.report()
// Built-in patterns: +91, wa.me, tel:, and any run of 8 or more digits that is not part of a uuid, an ISO date or a decimal number.
function makeScanner() {
  const sentinels = []; const bodies = []; let bytes = 0;
  const PATTERNS = [['country code', /\+91/], ['wa.me', /wa\.me/i], ['tel:', /tel:/i]];
  const stripped = (t) => t.replace(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/gi, '').replace(/[0-9]*\.[0-9]+/g, '').replace(/[0-9]{4}-[0-9]{2}-[0-9]{2}(T[0-9:.+Z-]*)?/g, '');
  function findIn(text) {
    const hits = [];
    for (const s of sentinels) if (text.includes(s.value)) hits.push(s.label);
    for (const [label, re] of PATTERNS) if (re.test(text)) hits.push(label);
    if (/[0-9]{8,}/.test(stripped(text))) hits.push('run of 8 or more digits');
    return hits;
  }
  return {
    addSentinel(label, value) { if (value) sentinels.push({ label, value: String(value) }); },
    scan(label, text) { const t = typeof text === 'string' ? text : JSON.stringify(text); bodies.push({ label, t }); bytes += t.length; return findIn(t); },
    count() { return bodies.length; }, bytes() { return bytes; },
    report() { const out = []; for (const b of bodies) { const h = findIn(b.t); if (h.length) out.push(b.label + ': ' + h.join(', ')); } return out; },
    // each sentinel and each built-in pattern is found when planted
    selfTest() {
      const missed = [];
      for (const s of sentinels) if (!findIn('{"x":"before ' + s.value + ' after"}').includes(s.label)) missed.push(s.label);
      for (const planted of ['+91 98765 43210', 'https://wa.me/919876543210', 'tel:+919876543210', '{"n":"919876543210"}']) if (!findIn(planted).length) missed.push('pattern for ' + planted);
      if (findIn('{"id":"0a1b2c3d-1111-4222-8333-444455556666","at":"2026-12-05T10:00:00+00:00","lat":9.57035490894548}').length) missed.push('false positive on uuid/date/decimal');
      return missed;
    },
  };
}
module.exports = { makeScanner };
